// FOLD//DECK FD-5 - retro-futurist clamshell cyberdeck
// Keychron K3 (Version 2) + Samsung Galaxy Z Fold 5 (unfolded, landscape)
// Styled for a Bambu Lab P1S + AMS: 3 PLA colours + 1 PETG.
//
//   AMS slot 1  BODY    PLA  (e.g. computer beige / ivory)
//   AMS slot 2  ACCENT  PLA  (e.g. safety orange)
//   AMS slot 3  DETAIL  PLA  (e.g. charcoal / black)
//   AMS slot 4  PETG         functional parts: bumpers, washers, top bar, bowtie keys
//
// Colour inlays live only in the first or last 0.6 mm of a part, so the AMS
// only swaps filament for a handful of layers.
//
// Export one colour of one part:
//   openscad -D 'part="lid_left"' -D 'col="accent"' -o lid_left_accent.stl fold_deck.scad
// part: assembly | base_left | base_right | lid_left | lid_right | nameplate | petg_kit
//       fit_kb_left | fit_kb_right | fit_phone | fit_pen | fit_height | fit_hinge_base | fit_hinge_lid
// col : all | body | accent | detail   (ignored for single-material parts)
// Needs the "DejaVu Sans Mono" font (free) for the lettering.

part = "assembly";
col  = "all";
open_angle = 105;

/* ---------- Keychron K3 v2 ---------- */
kb_w = 306.5; kb_d = 116; kb_h_rear = 22; kb_h_front = 17; kb_clear = 0.75;
kb_port_from_rear = 3; kb_port_len = 55;    // left-edge USB-C + switch window

/* ---------- Galaxy Z Fold 5 (landscape, hinge left-right) ---------- */
ph_w = 154.9; ph_h = 129.9; ph_t = 6.1; ph_clear = 0.4; ph_lip = 2.5;
pen_d = 5.6; pen_len = 134;                  // S Pen Fold Edition - measure yours

/* ---------- Shell ---------- */
wall = 3; front_wall = 8.5; spine = 17; floor_t = 3; front_cut_h = 12;
cc = 8;          // corner chamfer (plan view)
ec = 1.5;        // edge chamfer (top / bottom)
mag_d = 6.2; mag_h = 3.2;
inlay = 0.6;     // colour inlay depth = 3 layers at 0.2 mm
bump_t = 1.5;    // how far PETG bumpers stand proud
bump_rec = 1.2;  // recess depth for bumpers
bump_len = 22;

/* ---------- Hinge ---------- */
k_r = 6.5; k_len = 13; k_gap = 1.0;          // gap holds a 0.8 mm PETG friction washer
bolt_d = 4.4; bolt_head_d = 8.6; bolt_head_h = 3;
hinge_inset = 30;

FONT = "DejaVu Sans Mono:style=Bold";

/* ---------- Derived ---------- */
W = kb_w + 2*kb_clear + 2*wall;
D = front_wall + kb_d + 2*kb_clear + spine;
H = floor_t + kb_h_rear + 1.5;
pk_w = ph_w + 2*ph_clear; pk_h = ph_h + 2*ph_clear; pk_t = ph_t + 0.4;
lip_t = 2.2; back_t = 2.3; LT = lip_t + pk_t + back_t;
px0 = (W - pk_w)/2; py0 = front_wall;
hx = [hinge_inset, W - hinge_inset];
seam = W/2;
pen_x = px0 - 18;
pk_y1 = front_wall + kb_d + 2*kb_clear;

echo(str("FD-5 footprint ", W, " x ", D, " mm, closed ", H+LT, " mm"));
assert(py0 + pk_h + 3 <= D, "Lid too shallow for the phone");

$fn = 48; eps = 0.01;

C_BODY = "#e9e2cf"; C_ACCENT = "#ff6a13"; C_DETAIL = "#2a2d34"; C_PETG = "#5a6270";

/* ================= helpers ================= */
module outline2d() polygon([[cc,0],[W-cc,0],[W,cc],[W,D-cc],[W-cc,D],[cc,D],[0,D-cc],[0,cc]]);
module chamfer_slab(h) hull() {
  linear_extrude(eps) offset(delta=-ec) outline2d();
  translate([0,0,ec]) linear_extrude(h-2*ec) outline2d();
  translate([0,0,h-eps]) linear_extrude(eps) offset(delta=-ec) outline2d();
}
module rbox(s, r) hull() for (x=[r, s.x-r], y=[r, s.y-r]) translate([x,y,0]) cylinder(r=r, h=s.z);
module rrect(x0,y0,x1,y1,h,r=3) translate([x0,y0,0]) rbox([x1-x0, y1-y0, h], r);
module xcyl(r, x0, x1) translate([x0,0,0]) rotate([0,90,0]) cylinder(r=r, h=x1-x0);
function base_k(c) = [[c-1.5*k_len-k_gap, c-0.5*k_len-k_gap], [c+0.5*k_len+k_gap, c+1.5*k_len+k_gap]];
function lid_k(c)  = [c-0.5*k_len, c+0.5*k_len];
module bowtie2d(g=0) offset(delta=g) polygon([[-6,-4],[0,-2],[6,-4],[6,4],[0,2],[-6,4]]);
module bowtie_pocket(depth) linear_extrude(depth + eps) bowtie2d(0.15);
module both_corners() { children(); translate([W,0,0]) mirror([1,0,0]) children(); }
module corner_box2d() translate([-5,-5]) square(bump_len + 5);
module bumper_recess(z0, z1) both_corners() translate([0,0,z0])
  linear_extrude(z1 - z0) intersection() { corner_box2d(); difference() { outline2d(); offset(delta=-bump_rec) outline2d(); } }
module slots(x0, x1, y0, y1, w=2.2, pitch=4.6, h=50) for (y = [y0 : pitch : y1 - w]) translate([0,0,-1]) rrect(x0, y, x1, y + w, h, w/2 - 0.01);
module chevrons2d(n=2, s=4) for (i=[0:n-1]) translate([i*s*0.9, 0]) polygon([[0,0],[s*0.45,s/2],[0,s],[s*0.35,s],[s*0.8,s/2],[s*0.35,0]]);

/* ================= BASE (single colour: BODY) ================= */
module base() {
  difference() {
    union() {
      chamfer_slab(H);
      for (c = hx, r = base_k(c)) hull() {
        translate([0, D, H]) xcyl(k_r, r[0], r[1]);
        translate([r[0], D-1, H-k_r-10]) cube([r[1]-r[0], 1, 1]);
      }
    }
    translate([wall, front_wall, floor_t]) rbox([kb_w+2*kb_clear, kb_d+2*kb_clear, H], 4);
    translate([wall+20, -1, front_cut_h]) cube([W-2*wall-40, front_wall+2, H]);
    translate([wall+20, front_wall-eps, front_cut_h]) rotate([45,0,0]) cube([W-2*wall-40, 3, 3]); // soft palm edge
    translate([-1, pk_y1 - kb_port_from_rear - kb_port_len, floor_t + 2]) cube([wall + 2, kb_port_len, H]);
    translate([0,0,floor_t]) rrect(hx[0] + 2*k_len, pk_y1 + 1.5, hx[1] - 2*k_len, D - wall, H, 2);
    for (c = hx) translate([0, D, H]) xcyl(k_r + 0.6, lid_k(c)[0] - k_gap, lid_k(c)[1] + k_gap);
    for (c = hx) {
      e = base_k(c);
      translate([0, D, H]) xcyl(bolt_d/2, e[0][0] - 1, e[1][1] + 1);
      translate([0, D, H]) xcyl(bolt_head_d/2, e[0][0] - 1, e[0][0] + bolt_head_h);
      translate([e[1][1] - bolt_head_h, D, H]) rotate([0,90,0]) cylinder(d=8.1, h=bolt_head_h+1, $fn=6);
    }
    for (x = [11.5, W-11.5]) translate([x, front_wall/2, H - mag_h]) cylinder(d=mag_d, h=mag_h+1);
    // --- retro styling ---
    // louvred side vents
    for (z = [6 : 3.6 : H - 7]) {
      translate([W - 1, cc + 6, z]) cube([2, D - 2*cc - 30, 1.6]);
      translate([-1, cc + 6, z]) cube([2, pk_y1 - kb_port_from_rear - kb_port_len - cc - 12, 1.6]);
    }
    // nameplate recess across the front (bridges the seam)
    translate([seam - 65.2, -eps, 2.3]) cube([130.4, bump_rec + eps, 8.4]);
    // PETG corner bumper recesses
    bumper_recess(3, H - 4.5);
    // floor lightening (keeps a solid band at the seam)
    for (s = [-1, 1]) for (i = [0:3]) for (j = [0:2]) {
      x0 = s < 0 ? 22 + i*31 : seam + 14 + i*31;
      y0 = front_wall + 14 + j*31;
      translate([0,0,-1]) rrect(x0, y0, x0 + 22, y0 + 22, floor_t + 2, 4);
    }
    for (x = [16, W-16], y = [14, D-14]) translate([x, y, -eps]) cylinder(d=10.4, h=1);
    for (y = [front_wall + 18, front_wall + 60, front_wall + 102]) translate([seam, y, -eps]) bowtie_pocket(2);
    translate([seam, front_wall/2, front_cut_h - 2]) bowtie_pocket(2);
    // engraved spec plate on the underside (mirrored so it reads from below)
    translate([seam, 9.5, -eps]) linear_extrude(0.6) mirror([1,0,0]) {
      translate([0, 2.6]) text("FOLD//DECK  MODEL FD-5", size=3.6, font=FONT, halign="center", valign="center");
      translate([0, -2.6]) text("K3v2 + Z FOLD 5  //  P1S-AMS", size=3.0, font=FONT, halign="center", valign="center");
    }
  }
}

/* ================= LID ================= */
// Local frame: screen face z=0 (faces the keys when closed), back z=LT, hinge axis y=D z=0.
module lid_geom() {
  difference() {
    union() {
      chamfer_slab(LT);
      for (c = hx) hull() {
        translate([0, D, 0]) xcyl(k_r, lid_k(c)[0], lid_k(c)[1]);
        translate([lid_k(c)[0], D-1, LT-1]) cube([k_len, 1, 1]);
      }
    }
    translate([px0, py0 - 10, lip_t + 1.2]) cube([pk_w, pk_h + 10, pk_t - 1.2]);
    hull() {
      translate([px0 + ph_lip, py0 - 10 + ph_lip, lip_t - eps]) cube([pk_w - 2*ph_lip, pk_h + 10 - 2*ph_lip, eps]);
      translate([px0 + 1.3, py0 - 10 + 1.3, lip_t + 1.2]) cube([pk_w - 2.6, pk_h + 10 - 2.6, eps]);
    }
    translate([0,0,-1]) rrect(px0 + ph_lip, py0 + ph_lip, px0 + pk_w - ph_lip, py0 + pk_h - ph_lip, lip_t + 2, 3);
    translate([0,0,lip_t]) rrect(px0 + 5, py0 + 5, seam - 7, py0 + pk_h - 5, LT, 4);
    translate([0,0,lip_t]) rrect(seam + 7, py0 + 5, px0 + pk_w - 5, py0 + pk_h - 5, LT, 4);
    translate([px0, -1, -1]) cube([pk_w, py0 + 1 + eps, LT + 2]);
    translate([px0 - 12, -1, LT/2]) cube([pk_w + 24, py0 + 1, LT]);
    for (x = [px0 - 6, px0 + pk_w + 6]) translate([x, py0/2, LT/2 - 4.5]) cylinder(d=4.0, h=5);
    for (x = [px0 - 4, px0 + pk_w - 1]) translate([x, py0 + 18, lip_t]) cube([5, pk_h - 36, pk_t]);
    translate([pen_x, 2, pen_d/2 + 0.6]) rotate([-90,0,0]) cylinder(d=pen_d + 0.4, h=pen_len);
    translate([pen_x - pen_d*0.4, 2, -1]) cube([pen_d*0.8, pen_len, pen_d/2 + 1.6]);
    translate([pen_x, -1, -1]) scale([1,1,0.8]) rotate([-90,0,0]) cylinder(r=7, h=12);
    // speaker-style vent slots low in each wing
    slots(10, pen_x - 8, D - 64, D - 20);
    slots(px0 + pk_w + 10, W - 10, D - 64, D - 20);
    for (c = hx, r = base_k(c)) translate([0, D, 0]) xcyl(k_r + 0.6, r[0] - k_gap, r[1] + k_gap);
    for (c = hx) translate([0, D, 0]) xcyl(bolt_d/2, lid_k(c)[0] - 1, lid_k(c)[1] + 1);
    for (x = [11.5, W-11.5]) translate([x, front_wall/2, -eps]) cylinder(d=mag_d, h=mag_h);
    for (y = [py0 + 25, py0 + 65, py0 + 105]) translate([seam, y, LT - 1.6]) bowtie_pocket(1.6);
    bumper_recess(3.6, LT - 1.5);
  }
}

// --- lid artwork (2D), placed on the faces as 0.6 mm inlays ---
module stripes2d(x0, y0, x1, y1) {
  // tapering 80s racing stripes at 60 degrees: [offset, width, colour]
  intersection() {
    polygon([[x0, y0], [x1, y0], [x1, y1 - 14], [x1 - 14, y1], [x0, y1]]);
    for (s = stripe_set) translate([(x0 + x1)/2 + s[0], (y0 + y1)/2]) rotate(-30) square([s[1], 400], center=true);
  }
}
module stripes_col2d(which, x0, y0, x1, y1) intersection() {
  polygon([[x0, y0], [x1, y0], [x1, y1 - 14], [x1 - 14, y1], [x0, y1]]);
  for (s = stripe_set) if (s[2] == which) translate([(x0 + x1)/2 + s[0], (y0 + y1)/2]) rotate(-30) square([s[1], 400], center=true);
}
stripe_set = [[-12, 6, "accent"], [-5.5, 3.5, "accent"], [0.5, 6, "detail"], [7, 3.5, "detail"], [12, 2, "accent"]];

module window_frame2d() difference() {
  offset(delta=3.4) translate([px0 + 5, py0 + 5]) square([pk_w - 10, pk_h - 10]);
  offset(delta=2.4) translate([px0 + 5, py0 + 5]) square([pk_w - 10, pk_h - 10]);
}
module logo2d() {        // rotated 180 so it reads from behind when the lid is open
  cx = (8 + px0 - 4)/2;
  translate([cx, 30]) rotate(180) text("FOLD//DECK", size=6, font=FONT, halign="center", valign="center");
  translate([cx, 20]) rotate(180) text("TERMINAL FD-5", size=3.6, font=FONT, halign="center", valign="center");
}
module logo_bar2d() { cx = (8 + px0 - 4)/2; translate([cx - 19, 36.5]) square([38, 1.2]); translate([cx + 21, 36.5]) chevrons2d(2, 3); }
module bezel2d() difference() {
  translate([px0 - 3.5, py0 - 3.5]) square([pk_w + 7, D - 2 - (py0 - 3.5)]);
  translate([px0 + ph_lip, py0 + ph_lip]) square([pk_w - 2*ph_lip, pk_h - 2*ph_lip]);
}
module leds2d() for (i = [0:2]) translate([W - 34 + i*7, 6.5]) square([4.5, 1.6]);
module pen_tick2d() translate([pen_x + 6, 14]) square([1.2, pen_len - 22]);

module lid_art(which) {
  back = LT - inlay;
  if (which == "accent") {
    translate([0,0,back]) linear_extrude(inlay + eps) { stripes_col2d("accent", px0 + pk_w + 4, 8, W - 6, D - 72); window_frame2d(); logo_bar2d(); }
    translate([0,0,-eps]) linear_extrude(inlay + eps) { leds2d(); pen_tick2d(); }
  }
  if (which == "detail") {
    translate([0,0,back]) linear_extrude(inlay + eps) { stripes_col2d("detail", px0 + pk_w + 4, 8, W - 6, D - 72); logo2d(); }
    translate([0,0,-eps]) linear_extrude(inlay + eps) difference() { bezel2d(); leds2d(); }
  }
}
module lid_colour(c) {
  if (c == "body" || c == "all") color(C_BODY) difference() { lid_geom(); lid_art("accent"); lid_art("detail"); }
  if (c == "accent" || c == "all") color(C_ACCENT) intersection() { lid_geom(); lid_art("accent"); }
  if (c == "detail" || c == "all") color(C_DETAIL) intersection() { lid_geom(); difference() { lid_art("detail"); lid_art("accent"); } }
}

/* ================= NAMEPLATE (DETAIL plate, ACCENT raised lettering) ================= */
np_w = 130; np_h = 8.0; np_t = bump_rec;
module nameplate_art2d() {
  translate([4, np_h/2 - 2]) chevrons2d(3, 4);
  translate([np_w/2 - 2, np_h/2]) text("FOLD//DECK", size=4.6, font=FONT, halign="center", valign="center");
  translate([np_w - 5, np_h/2]) text("FD-5", size=3.4, font=FONT, halign="right", valign="center");
}
module nameplate(c) {
  if (c == "detail" || c == "all") color(C_DETAIL) rrect(0, 0, np_w, np_h, np_t, 1);
  if (c == "accent" || c == "all") color(C_ACCENT) translate([0,0,np_t - eps]) linear_extrude(inlay) nameplate_art2d();
}

/* ================= PETG parts ================= */
module bumper2d() intersection() {
  corner_box2d();
  difference() { offset(delta=bump_t) outline2d(); offset(delta=-bump_rec + 0.15) outline2d(); }
}
module bumper(h) difference() {        // ribbed corner guard, left-front corner, standing upright
  linear_extrude(h) bumper2d();
  for (z = [2.5 : 3.6 : h - 2.5]) translate([0,0,z]) linear_extrude(1.2) difference() {
    offset(delta=bump_t + 1) outline2d(); offset(delta=bump_t - 0.6) outline2d();
  }
}
module top_bar() difference() {
  union() {
    translate([px0 + 0.2, 0, 0]) cube([pk_w - 0.4, py0 - 0.2, LT]);
    translate([px0 - 12 + 0.2, 0, LT/2 + 0.2]) cube([pk_w + 24 - 0.4, py0 - 0.2, LT/2 - 0.2]);
    translate([px0 + 0.2, py0 - 0.2, 0]) cube([pk_w - 0.4, ph_lip, lip_t]);
  }
  for (x = [px0 - 6, px0 + pk_w + 6]) {
    translate([x, py0/2, 0]) cylinder(d=3.4, h=LT + 1);
    translate([x, py0/2, LT - 1.8]) cylinder(d1=3.4, d2=6.4, h=1.81);
  }
  translate([W/2, -2, -2]) scale([1,0.4,0.55]) sphere(r=16);
  for (i = [-6:6]) translate([W/2 + i*9, -eps, 3]) cube([1.2, 0.6, LT - 6]);   // grip ribs
}
module washer() difference() { cylinder(d=12, h=0.8); translate([0,0,-1]) cylinder(d=4.6, h=3); }
module bowtie() linear_extrude(1.8) bowtie2d();

module petg_kit() {
  translate([-px0 + 10, 4, LT]) mirror([0,0,1]) top_bar();                   // top bar, face down
  for (i = [0:1]) translate([10 + i*40, 40, 0]) bumper(H - 4.5 - 3 - 0.3);  // base bumpers
  for (i = [0:1]) translate([100 + i*40, 40, 0]) mirror([1,0,0]) translate([-30, 0, 0]) bumper(H - 4.5 - 3 - 0.3);
  for (i = [0:1]) translate([10 + i*40, 80, 0]) bumper(LT - 1.5 - 3.6 - 0.3); // lid bumpers
  for (i = [0:1]) translate([100 + i*40, 80, 0]) mirror([1,0,0]) translate([-30, 0, 0]) bumper(LT - 1.5 - 3.6 - 0.3);
  for (i = [0:7]) translate([18 + i*16, 125, 0]) bowtie();
  for (i = [0:3]) translate([18 + i*16, 145, 0]) washer();
}


/* ================= FIT-TEST KIT (print these first, ~60 g total) =================
   Every piece is cut from the real base/lid geometry, so if these fit, the full print fits. */
ring_h = 6;
module fit_kb_ring() {          // walls of the keyboard tray, floor removed, plus full-height port window
  translate([0,0,-floor_t - 0.2]) difference() {
    intersection() {
      base();
      union() {
        translate([-10, -10, floor_t + 0.2]) cube([W + 20, D + 20, ring_h]);
        translate([-10, pk_y1 - kb_port_from_rear - kb_port_len - 12, floor_t + 0.2]) cube([wall + 13, kb_port_len + 24, H - floor_t]);
      }
    }
    translate([seam, front_wall/2, floor_t + 0.2 + ring_h - 1.5]) bowtie_pocket(1.5);
  }
}
module fit_phone() {            // the phone pocket ring with its lip, open at the back
  intersection() {
    lid_geom();
    linear_extrude(lip_t + pk_t) difference() {
      translate([px0 - 3, py0 - 3]) square([pk_w + 6, pk_h + 6]);
      translate([px0 + ph_lip + 1, py0 + ph_lip + 1]) square([pk_w - 2*ph_lip - 2, pk_h - 2*ph_lip - 2]);
    }
  }
}
module fit_pen() lid_print() intersection() { lid_geom(); translate([pen_x - 8, -1, -1]) cube([16, 42, LT + 2]); }
module fit_height() {           // go/no-go gauge: slide it along the K3; it must clear every key
  in_w = kb_d + 2*kb_clear; in_h = H - floor_t;
  difference() {
    linear_extrude(10) difference() {
      translate([-6, 0]) square([in_w + 12, in_h + 4]);
      square([in_w, in_h]);
    }
    translate([in_w/2, in_h + 2, 10 - 0.6]) linear_extrude(1) text("FD-5 K3 GAUGE", size=2.6, font=FONT, halign="center", valign="center");
  }
}
module fit_hinge_base() translate([0, 0, -(H - 17)]) intersection() { base(); translate([hx[0] - 26, D - 14, H - 17]) cube([52, 30, 40]); }
module fit_hinge_lid() lid_print() intersection() { lid_geom(); translate([hx[0] - 26, D - 14, -20]) cube([52, 30, 60]); }

/* ================= placement ================= */
module lid_closed() translate([0, 0, H]) children();
module lid_open(a) translate([0, D, H]) rotate([-a, 0, 0]) translate([0, -D, -H]) children();
module half(left) intersection() { children(); translate([left ? -50 : seam, -50, -50]) cube([left ? seam + 50 : W, D + 100, 200]); }
module lid_print() translate([0, 0, LT]) mirror([0,0,1]) children();   // back face on the bed

module assembled_bumpers() {
  color(C_PETG) both_corners() {
    translate([0,0,3.15]) bumper(H - 4.5 - 3 - 0.3);
  }
}
module dummies() {
  color("#1d1f23") translate([wall + kb_clear, front_wall + kb_clear, floor_t])
    hull() { cube([kb_w, kb_d, 9]); translate([0, kb_d - 1, 0]) cube([kb_w, 1, kb_h_rear - 4]); }
  for (i = [0:14], j = [0:5]) if (i < 14 || j < 5)
    color((i == 0 && j == 1) || (i == 13 && j == 3) ? C_ACCENT : "#3b3f46")
      translate([wall + 5 + i*20.3, front_wall + 8 + j*18, floor_t + 9 + j*0.9]) cube([17, 15, 3]);
}
module phone() {
  color("#111") translate([px0 + ph_clear, py0 + ph_clear, lip_t]) cube([ph_w, ph_h, ph_t]);
  color("#123c4a") translate([px0 + 4, py0 + 4, lip_t - 0.05]) cube([ph_w - 8, ph_h - 8, 0.1]);
  color("#33ffcc") for (i = [0:5]) translate([px0 + 14, py0 + 18 + i*7, lip_t - 0.1]) cube([30 + (i*37)%60, 2.4, 0.1]);
}

if (part == "assembly") {
  color(C_BODY) base();
  assembled_bumpers();
  translate([seam - np_w/2, -0.05, 2.5]) rotate([90,0,0]) translate([0,0,-np_t]) nameplate("all");
  dummies();
  lid_open(open_angle) lid_closed() {
    lid_colour("all");
    color(C_PETG) top_bar();
    color(C_PETG) both_corners() translate([0,0,3.75]) bumper(LT - 1.5 - 3.6 - 0.3);
    phone();
  }
}
if (part == "base_left")  half(true) base();
if (part == "base_right") translate([-seam, 0, 0]) half(false) base();
if (part == "lid_left")   lid_print() half(true) lid_colour(col);
if (part == "lid_right")  translate([-seam, 0, 0]) lid_print() half(false) lid_colour(col);
if (part == "nameplate")  nameplate(col);
if (part == "petg_kit")   petg_kit();
if (part == "fit_kb_left")    half(true) fit_kb_ring();
if (part == "fit_kb_right")   translate([-seam, 0, 0]) half(false) fit_kb_ring();
if (part == "fit_phone")      translate([-px0 + 3, -py0 + 3, 0]) fit_phone();
if (part == "fit_pen")        translate([-pen_x + 8, 1, 0]) fit_pen();
if (part == "fit_height")     fit_height();
if (part == "fit_hinge_base") translate([-hx[0] + 26, -D + 14, 0]) fit_hinge_base();
if (part == "fit_hinge_lid")  translate([-hx[0] + 26, -D + 14, 0]) fit_hinge_lid();
if (part == "lid_full")   lid_colour(col);   // whole lid, local frame (for renders)
