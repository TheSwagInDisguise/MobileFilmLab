// FOLD//DECK - clamshell cyberdeck for a Keychron K3 (Version 2)
// and an unfolded Samsung Galaxy Z Fold 5 in landscape.
//
// Every dimension is a parameter. Measure your own keyboard and phone
// (calipers!) and adjust before printing.
//
// Render one part at a time:  openscad -D 'part="base_left"' -o base_left.stl fold_deck.scad
// Parts: assembly, base_left, base_right, lid_left, lid_right, top_bar, bowtie

part = "assembly";
open_angle = 105;          // lid angle in the assembly preview (0 = closed)

/* ---------- Keychron K3 v2 ---------- */
kb_w      = 306.5;         // published 306 mm; +0.5 for real-world variation
kb_d      = 116;
kb_h_rear = 22;            // to top of rear keycaps
kb_h_front= 17;            // to top of front keycaps
kb_clear  = 0.75;          // per side
// left-edge cut-out for USB-C + the two slide switches (measured from rear of pocket)
kb_port_from_rear = 3;
kb_port_len       = 55;

/* ---------- Galaxy Z Fold 5, unfolded, landscape (hinge runs left-right) ---------- */
ph_w  = 154.9;             // landscape width
ph_h  = 129.9;             // landscape height
ph_t  = 6.1;
ph_clear = 0.4;            // per side
ph_lip   = 2.5;            // how far the front lip overlaps the screen bezel
pen_d    = 5.6;            // S Pen Fold Edition body (measure yours)
pen_len  = 134;

/* ---------- Shell ---------- */
wall       = 3;
front_wall = 7;            // thick enough for 6x3 mm magnets
spine      = 17;           // rear spine: hinge mount + cable trough
floor_t    = 3;
front_cut_h= 12;           // front wall lowered so palms clear it
corner_r   = 6;

mag_d = 6.2; mag_h = 3.2;  // 6x3 mm neodymium discs

/* ---------- Hinge ---------- */
k_r   = 6.5;               // knuckle radius
k_len = 13;                // each knuckle
k_gap = 0.5;
bolt_d = 4.4;              // M4 clearance
bolt_head_d = 8.6; bolt_head_h = 3;
hinge_inset = 30;          // hinge centre from each side

/* ---------- Derived ---------- */
W  = kb_w + 2*kb_clear + 2*wall;                 // 314
D  = front_wall + kb_d + 2*kb_clear + spine;     // 141.5
H  = floor_t + kb_h_rear + 1.5;                  // 26.5 (base height)
pk_w = ph_w + 2*ph_clear;
pk_h = ph_h + 2*ph_clear;
pk_t = ph_t + 0.4;
lip_t  = 2.2;
back_t = 2.3;
LT = lip_t + pk_t + back_t;                      // lid thickness, 11
px0 = (W - pk_w)/2;
py0 = front_wall;                                // pocket starts behind the top bar
hx  = [hinge_inset, W - hinge_inset];
seam = W/2;
pen_x = px0 - 18;

echo(str("Footprint ", W, " x ", D, " mm; closed height ", H+LT, " mm"));
assert(py0 + pk_h + 3 <= D, "Lid too shallow for the phone: increase spine");

$fn = 48;
eps = 0.01;

/* ---------- helpers ---------- */
module rbox(s, r) {               // box with rounded vertical edges
  hull() for (x=[r, s.x-r], y=[r, s.y-r]) translate([x,y,0]) cylinder(r=r, h=s.z);
}
module rrect(x0,y0,x1,y1,h,r=3) { translate([x0,y0,0]) rbox([x1-x0, y1-y0, h], r); }
module xcyl(r, x0, x1) { translate([x0,0,0]) rotate([0,90,0]) cylinder(r=r, h=x1-x0); }
module at_axis() { translate([0, D, 0]) children(); }   // hinge axis lies on y=D

// knuckle x-ranges per hinge: [base, lid, base]
function base_k(c) = [[c-1.5*k_len-k_gap, c-0.5*k_len-k_gap], [c+0.5*k_len+k_gap, c+1.5*k_len+k_gap]];
function lid_k(c)  = [c-0.5*k_len, c+0.5*k_len];

module bowtie_shape(h, grow=0) {
  linear_extrude(h) offset(delta=grow)
    polygon([[-6,-4],[0,-2],[6,-4],[6,4],[0,2],[-6,4]]);
}
module bowtie_pocket(depth) { bowtie_shape(depth + eps, 0.15); }

module honeycomb(x0,y0,x1,y1,h, cell=8, web=2.2) {
  dx = cell + web; dy = dx*sqrt(3)/2;
  intersection() {
    translate([x0,y0,-1]) cube([x1-x0, y1-y0, h+2]);
    for (j=[0:ceil((y1-y0)/dy)], i=[0:ceil((x1-x0)/dx)])
      translate([x0 + i*dx + (j%2)*dx/2, y0 + j*dy, -1])
        if (x0 + i*dx + (j%2)*dx/2 + cell/2 < x1 && y0 + j*dy + cell/2 < y1)
          cylinder(d=cell/cos(30), h=h+2, $fn=6);
  }
}

/* ================= BASE ================= */
module base() {
  pk_y1 = front_wall + kb_d + 2*kb_clear;
  difference() {
    union() {
      rbox([W, D, H], corner_r);
      for (c = hx, r = base_k(c))      // base knuckles + gusset
        hull() {
          translate([0, D, H]) xcyl(k_r, r[0], r[1]);
          translate([r[0], D-1, H-k_r-10]) cube([r[1]-r[0], 1, 1]);
        }
    }
    // keyboard pocket
    translate([wall, front_wall, floor_t]) rbox([kb_w+2*kb_clear, kb_d+2*kb_clear, H], 4);
    // lowered front wall, corner posts stay full height for the lid + magnets
    translate([wall+20, -1, front_cut_h]) cube([W-2*wall-40, front_wall+2, H]);
    // thumb scoop to lift the lid
    translate([W/2, -2, H]) scale([1,0.5,0.55]) sphere(r=22);
    // left-edge port / switch window
    translate([-1, pk_y1 - kb_port_from_rear - kb_port_len, floor_t + 2])
      cube([wall + 2, kb_port_len, H]);
    // cable / accessory trough in the spine (covered by the lid when closed)
    rrect(hx[0] + 2*k_len, pk_y1 + 1.5, hx[1] - 2*k_len, D - wall, H, 2);
    translate([0,0,floor_t]) rrect(hx[0] + 2*k_len, pk_y1 + 1.5, hx[1] - 2*k_len, D - wall, H, 2);
    // clearance for the lid knuckles
    for (c = hx) translate([0, D, H]) xcyl(k_r + 0.6, lid_k(c)[0] - k_gap, lid_k(c)[1] + k_gap);
    // hinge bolt bores + head/nut recesses
    for (c = hx) {
      ends = base_k(c);
      translate([0, D, H]) xcyl(bolt_d/2, ends[0][0] - 1, ends[1][1] + 1);
      translate([0, D, H]) xcyl(bolt_head_d/2, ends[0][0] - 1, ends[0][0] + bolt_head_h);
      translate([ends[1][1] - bolt_head_h, D, H]) rotate([0,90,0]) cylinder(d=8.1, h=bolt_head_h+1, $fn=6); // M4 nyloc
    }
    // magnets in the front corner posts
    for (x = [11.5, W-11.5]) translate([x, front_wall/2, H - mag_h]) cylinder(d=mag_d, h=mag_h+1);
    // floor lightening slots (leave a solid band at the seam for the bowties)
    for (s = [-1, 1]) for (i = [0:3]) for (j = [0:2]) {
      x0 = s < 0 ? 22 + i*31 : seam + 14 + i*31;
      y0 = front_wall + 14 + j*31;
      translate([0,0,-1]) rrect(x0, y0, x0 + 22, y0 + 22, floor_t + 2, 4);
    }
    // rubber feet recesses (10 mm bumpers)
    for (x = [16, W-16], y = [14, D-14]) translate([x, y, -eps]) cylinder(d=10.4, h=1);
    // seam bowties: underside + top of the front wall
    for (y = [front_wall + 18, front_wall + 60, front_wall + 102]) translate([seam, y, -eps]) bowtie_pocket(2);
    translate([seam, front_wall/2, front_cut_h - 2]) bowtie_pocket(2);
    translate([seam, D - wall/2 - 0.2, H - 2]) rotate(0) scale([1,0.3,1]) bowtie_pocket(2);
  }
}

/* ================= LID =================
   Local frame: screen face at z=0 (faces the keys when closed), back at z=LT.
   Hinge axis at y=D, z=0. */
module lid_body(with_bar_slot=true) {
  difference() {
    union() {
      rbox([W, D, LT], corner_r);
      for (c = hx) hull() {
        translate([0, D, 0]) xcyl(k_r, lid_k(c)[0], lid_k(c)[1]);
        translate([lid_k(c)[0], D-1, LT-1]) cube([k_len, 1, 1]);
      }
    }
    // phone pocket with a 45-degree chamfer under the lip
    translate([px0, py0 - 10, lip_t + 1.2]) cube([pk_w, pk_h + 10, pk_t - 1.2]);
    hull() {
      translate([px0 + ph_lip, py0 - 10 + ph_lip, lip_t - eps]) cube([pk_w - 2*ph_lip, pk_h + 10 - 2*ph_lip, eps]);
      translate([px0 + 1.3, py0 - 10 + 1.3, lip_t + 1.2]) cube([pk_w - 2.6, pk_h + 10 - 2.6, eps]);
    }
    // screen window
    translate([0,0,-1]) rrect(px0 + ph_lip, py0 + ph_lip, px0 + pk_w - ph_lip, py0 + pk_h - ph_lip, lip_t + 2, 3);
    // back windows (clear the rear camera + cover screen), centre rib carries the seam
    translate([0,0,lip_t]) rrect(px0 + 5, py0 + 5, seam - 7, py0 + pk_h - 5, LT, 4);
    translate([0,0,lip_t]) rrect(seam + 7, py0 + 5, px0 + pk_w - 5, py0 + pk_h - 5, LT, 4);
    // slot for the removable top bar (phone slides in from the top edge)
    if (with_bar_slot) {
      translate([px0, -1, -1]) cube([pk_w, py0 + 1 + eps, LT + 2]);
      translate([px0 - 12, -1, LT/2]) cube([pk_w + 24, py0 + 1, LT]);
      for (x = [px0 - 6, px0 + pk_w + 6]) translate([x, py0/2, LT/2 - 4.5]) cylinder(d=4.0, h=5); // M3 heat-set
    }
    // side openings for USB-C, power key, volume and speakers
    for (x = [px0 - 4, px0 + pk_w - 1]) translate([x, py0 + 18, lip_t]) cube([5, pk_h - 36, pk_t]);
    // S Pen snap channel on the screen face
    translate([pen_x, 2, pen_d/2 + 0.6]) rotate([-90,0,0]) cylinder(d=pen_d + 0.4, h=pen_len);
    translate([pen_x - pen_d*0.4, 2, -1]) cube([pen_d*0.8, pen_len, pen_d/2 + 1.6]);
    translate([pen_x, -1, -1]) scale([1,1,0.8]) rotate([-90,0,0]) cylinder(r=7, h=12);  // finger scoop
    // lighten the wings
    honeycomb(9,  16, pen_x - 7, D - 22, LT);
    honeycomb(px0 + pk_w + 10, 16, W - 9, D - 22, LT);
    // clearance for the base knuckles
    for (c = hx, r = base_k(c)) translate([0, D, 0]) xcyl(k_r + 0.6, r[0] - k_gap, r[1] + k_gap);
    for (c = hx) translate([0, D, 0]) xcyl(bolt_d/2, lid_k(c)[0] - 1, lid_k(c)[1] + 1);
    // magnets
    for (x = [11.5, W-11.5]) translate([x, front_wall/2, -eps]) cylinder(d=mag_d, h=mag_h);
    // seam bowties on the back of the centre rib
    for (y = [py0 + 25, py0 + 65, py0 + 105]) translate([seam, y, LT - 1.6]) bowtie_pocket(1.6);
  }
}

module top_bar() {
  difference() {
    union() {
      translate([px0 + 0.2, 0, 0]) cube([pk_w - 0.4, py0 - 0.2, LT]);              // fills the slot
      translate([px0 - 12 + 0.2, 0, LT/2 + 0.2]) cube([pk_w + 24 - 0.4, py0 - 0.2, LT/2 - 0.2]); // tabs
      translate([px0 + 0.2, py0 - 0.2, 0]) cube([pk_w - 0.4, ph_lip, lip_t]);       // lip
    }
    for (x = [px0 - 6, px0 + pk_w + 6]) {
      translate([x, py0/2, 0]) cylinder(d=3.4, h=LT + 1);
      translate([x, py0/2, LT - 1.8]) cylinder(d1=3.4, d2=6.4, h=1.81);
    }
    translate([W/2, -2, -2]) scale([1,0.4,0.55]) sphere(r=16);   // thumb notch to push the phone out
  }
}

module bowtie() { bowtie_shape(1.8); }

/* ---------- placement ---------- */
module lid_closed() { translate([0, 0, H]) children(); }
module lid_open(a) { translate([0, D, H]) rotate([-a, 0, 0]) translate([0, -D, -H]) children(); }

module half(left) {
  intersection() {
    children();
    translate([left ? -50 : seam, -50, -50]) cube([left ? seam + 50 : W, D + 100, 200]);
  }
}
module lid_print() { translate([0, 0, LT]) mirror([0,0,1]) children(); }   // back face on the bed

module dummies() {
  color("#2b2b2b") translate([wall + kb_clear, front_wall + kb_clear, floor_t])
    hull() { cube([kb_w, kb_d, 9]); translate([0, kb_d - 1, 0]) cube([kb_w, 1, kb_h_rear - 4]); }
  color("#555") for (i = [0:14], j = [0:5]) if (i < 14 || j < 5)
    translate([wall + 5 + i*20.3, front_wall + 8 + j*18, floor_t + 9 + j*0.9]) cube([17, 15, 3]);
}
module phone() {
  color("#111") translate([px0 + ph_clear, py0 + ph_clear, lip_t]) cube([ph_w, ph_h, ph_t]);
  color("#3a6ea5") translate([px0 + 4, py0 + 4, lip_t - 0.05]) cube([ph_w - 8, ph_h - 8, 0.1]);
}

if (part == "assembly") {
  color("#c9ced6") base();
  dummies();
  translate([0, 0, 0]) lid_open(open_angle) lid_closed() {
    color("#e1e4ea") lid_body();
    color("#f28c28") top_bar();
    phone();
  }
}
if (part == "base_left")  half(true)  base();
if (part == "base_right") translate([-seam, 0, 0]) half(false) base();
if (part == "lid_left")   lid_print() half(true)  lid_body();
if (part == "lid_right")  translate([-seam, 0, 0]) lid_print() half(false) lid_body();
if (part == "top_bar")    translate([-px0 + 15, 0, LT]) mirror([0,0,1]) top_bar();
if (part == "bowtie")     for (i = [0:7]) translate([i*15, 0, 0]) bowtie();
