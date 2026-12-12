# FOLD//DECK FD-5: retro-futurist K3 v2 + Z Fold 5 cyberdeck

A 3D-printed clamshell in an 80s "personal terminal" style. The **Keychron K3 (Version 2)**
sits in the base tray. An **unfolded Galaxy Z Fold 5 in landscape** sits in a friction-hinged
lid. It's tuned for a **Bambu Lab P1S + AMS with 3 PLA colours and 1 PETG**.

![open](renders/open_front.png)
![back](renders/open_back.png)
![closed](renders/closed_lid.png)

| | |
|---|---|
| Footprint | 314 × 143 mm (+6.5 mm hinge knuckles at the rear) |
| Closed height | 37.5 mm |
| Largest print | 157 × 150 × 33 mm, well inside the P1S's 256 mm bed |
| Screen clearance when closed | ~4 mm above the rear keycaps |

## Look
- **Angular shell.** 8 mm chamfered corners and 1.5 mm edge bevels. When closed, the lid and
  base form a V-groove seam.
- **Base.** Louvred side vents, a two-tone **FOLD//DECK** nameplate across the front that also
  bridges the glue seam, and a spec plate engraved on the underside.
- **Lid back.** Tapering 60° racing stripes in orange and charcoal, a **FOLD//DECK / TERMINAL
  FD-5** logo that reads from behind when the lid is open, and an orange frame around the
  camera windows.
- **Lid face.** A charcoal bezel around the screen, three orange "status LED" bars and an
  orange guide line beside the S Pen.
- **Ribbed PETG corner bumpers.** They stack into one guard when the lid is closed.
- **Speaker-style slotted vents** low in both wings.

## AMS setup
| Slot | Filament | Role | Suggested colour |
|---|---|---|---|
| 1 | PLA | BODY | ivory / beige ("computer beige") |
| 2 | PLA | ACCENT | orange |
| 3 | PLA | DETAIL | charcoal / black |
| 4 | PETG | functional parts | black or grey |

Other palettes that work: grey + amber + black (terminal), white + cyan + navy (90s lab
gear), olive + orange + black (field kit).

**Colour only lives in the first or last 0.6 mm of a print** (3 layers at 0.2 mm). The lid
prints back-down, so the stripes and logo go down first, and the bezel and LEDs go on in the
final layers. Everything in between is single-colour, which keeps purge waste low.
PETG parts print on their own plate and are never mixed with PLA in one part, because the two
don't bond.

## Files
`print/` has ready **Bambu Studio 3MFs**: one object per print, with every colour already
assigned to its AMS slot.

| File | Filaments | Notes |
|---|---|---|
| FD5_base_left / FD5_base_right | 1 | floor on the bed |
| FD5_lid_left / FD5_lid_right | 1, 2, 3 | back on the bed; colour in the first and last 3 layers |
| FD5_nameplate | 3, 2 | charcoal plate with raised orange lettering |
| FD5_petg_kit | 4 | top bar, 4 corner bumpers (2 base, 2 lid, mirrored pairs), 8 bowtie keys, 4 friction washers |

Open a 3MF in Bambu Studio (File → Import) and check that each part shows the right
filament. If your slicer ignores the assignments, import the matching files from `stl/`
together, answer **Yes** to *"Load as a single object with multiple parts?"*, then set each
part's filament in the object list.

**Suggested settings:** Bambu PLA Basic / PETG HF profiles, 0.20 mm Standard, 4 walls, 20%
gyroid, textured PEI plate, no supports. Turn on *Flush into object's infill* to cut purge
waste. Turn on *Prime tower* for the lid and nameplate prints.

## Hardware
- 2 × M4×45 socket-head bolts, 2 × M4 nyloc nuts, 4 × M4 washers (hinges)
- 2 × M3×8 countersunk screws + 2 × M3×4 heat-set inserts (phone top bar)
- 4 × 6×3 mm neodymium magnets. **Check the polarity before gluing.**
- 4 × 10 mm rubber bumper feet
- CA glue or 5-minute epoxy (seams, nameplate, bumpers)

## Assembly
1. Glue each pair of halves, base and lid, along the seam. Press PETG bowties into the
   pockets: under the base, on top of the front wall, and on the back of the lid rib.
   Glue the nameplate into its front recess so it bridges the base seam.
2. Melt the heat-set inserts into the two holes beside the lid's phone opening.
3. Glue the magnets into the base corner posts and the lid corners, in opposite polarity.
4. Glue the PETG bumpers into the corner recesses. The tall pair goes on the base, the
   short pair on the lid.
5. Assemble each hinge: base knuckle, PETG washer, lid knuckle, PETG washer, base knuckle.
   Push the M4 bolt through and tighten the nyloc until the lid holds the Fold at any angle.
6. Slide the Fold in from the top, screen facing the keys, then screw on the PETG top bar.
   Drop in the K3.

## Changing the design
Everything comes from `fold_deck.scad`. Colours, dimensions and artwork are parameters,
and the lettering uses the free **DejaVu Sans Mono Bold** font. After editing:
```sh
for p in lid_left lid_right; do for c in body accent detail; do
  openscad -D "part=\"$p\"" -D "col=\"$c\"" -o stl/${p}_$c.stl fold_deck.scad; done; done
for p in base_left base_right petg_kit; do openscad -D "part=\"$p\"" -o stl/$p.stl fold_deck.scad; done
for c in detail accent; do openscad -D 'part="nameplate"' -D "col=\"$c\"" -o stl/nameplate_$c.stl fold_deck.scad; done
python3 make_3mf.py
```

## Measure before you print
The phone and keyboard numbers come from published specs. Check these with calipers:
- **K3 v2:** 306 × 116 mm, 22 / 17 mm tall at the rear / front keycaps (`kb_*`). Check
  where the USB-C port and switches sit on the left edge (`kb_port_*`).
- **Z Fold 5 unfolded:** 154.9 × 129.9 × 6.1 mm (`ph_*`). Add clearance if you use a skin.
- **S Pen Fold Edition:** `pen_d` / `pen_len` are estimates.
- **Rear camera:** it should land inside a back window.
- **Test fit first:** print a thin slice of one corner before the full ~650 g build.
