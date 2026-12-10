# FOLD//DECK: Keychron K3 v2 + Galaxy Z Fold 5 cyberdeck

A 3D-printed clamshell. The **Keychron K3 (Version 2)** sits in the base tray.
An **unfolded Z Fold 5 in landscape** (hinge crease running left to right) sits in a
friction-hinged lid, so it opens and closes like a small laptop.

![open](renders/hero.png)
![closed](renders/closed.png)

| | |
|---|---|
| Footprint | 314 × 141.5 mm (+6.5 mm knuckles at the rear) |
| Closed height | 37.5 mm |
| Largest printed part | 157 × 148 × 33 mm, fits any 180 mm+ bed |
| Screen clearance when closed | ~4 mm above the rear keycaps |

Everything comes from `fold_deck.scad`, and every dimension in it is a parameter.

## Features
- **Keyboard tray.** 0.75 mm clearance around the K3. The front wall drops to 12 mm across
  the middle so your palms clear it. There's a window in the left wall for the USB-C port and
  the two slide switches, and a thumb scoop at the front for lifting the lid.
- **Phone lid.** The Fold slides in from the top edge and is held by a 2.5 mm lip with a
  45° chamfer around the screen. An orange top bar closes the opening with 2× M3 screws.
  The back is open in two windows, so the rear camera and cover screen are clear and heat can
  escape. Side cut-outs leave the USB-C port, power key, volume buttons and speakers usable.
- **S Pen.** A snap-in channel on the lid face, left of the screen, with a finger scoop.
- **Hinge.** Two 3-knuckle friction hinges on M4 bolts and nyloc nuts. Tighten them until
  the lid holds its angle. Opening is limited to about 120–135° by the knuckle gussets.
- **Latch.** 4 × 6×3 mm magnets in the front corners.
- **Spine trough.** A channel behind the keyboard for a short USB-C cable, which the lid
  covers when closed.
- **Rubber feet.** Recesses for 4 × 10 mm stick-on bumpers.

## Parts to print
`stl/` contains ready exports with the defaults. Regenerate them after changing parameters:
```sh
for p in base_left base_right lid_left lid_right top_bar bowtie; do
  openscad -D "part=\"$p\"" -o stl/$p.stl fold_deck.scad
done
```
| File | Qty | Orientation |
|---|---|---|
| base_left / base_right | 1 each | floor on the bed |
| lid_left / lid_right | 1 each | back (window side) on the bed |
| top_bar | 1 | as exported |
| bowtie | 8 (one plate) | flat |

**Suggested settings:** PETG, or PLA+ if it won't sit in a hot car. 0.2 mm layers,
4 perimeters, 20% gyroid infill. No supports are needed apart from the hinge bolt bores,
which bridge fine at 4.4 mm.

## Bill of materials
- 2 × M4×45 socket-head bolts + 2 × M4 nyloc nuts + 4 × M4 washers
  (a felt or rubber washer between knuckles adds friction)
- 2 × M3×8 countersunk screws + 2 × M3×4 heat-set inserts (top bar)
- 4 × 6×3 mm neodymium disc magnets. **Check the polarity before gluing.**
- 4 × 10 mm rubber bumper feet
- CA glue or 5-minute epoxy for the seam
- Optional: a short 90° USB-C cable for wired keyboard use

## Assembly
1. Dry-fit the two base halves. Glue the seam faces, then press bowties into the underside,
   front-wall and spine pockets. Do the same for the lid halves, with bowties in the back
   of the centre rib. Clamp both and let them cure.
2. Press the heat-set inserts into the two holes beside the lid's phone opening.
3. Glue the magnets into the base corner posts and the lid corners, in opposite polarity.
4. Line up the knuckles and push the M4 bolts through, adding friction washers if you like.
   Tighten the nylocs until the lid holds the Fold at any angle.
5. Slide the Fold in from the top, screen facing the keys, then screw on the top bar.
   Drop the K3 into the tray.

## Measure before you print
The phone and keyboard numbers come from published specs. Check these on your hardware:
- **K3 v2:** 306 × 116 mm, 22 mm rear / 17 mm front height (`kb_*`). Check that your
  USB-C port and switches line up with `kb_port_from_rear` / `kb_port_len` on the left edge.
- **Z Fold 5 unfolded:** 154.9 × 129.9 × 6.1 mm (`ph_*`). If you use a skin or film,
  raise `ph_clear` and the pocket depth.
- **S Pen Fold Edition:** `pen_d` / `pen_len` are estimates. Measure your pen.
- **Rear camera:** it should sit inside a back window (5 mm ledge). If it doesn't, flip the
  phone or enlarge the windows.
- **Test fit first:** print a thin slice of one lid half and one base corner
  (e.g. `intersection()` with a slab) before committing ~600 g of filament.
