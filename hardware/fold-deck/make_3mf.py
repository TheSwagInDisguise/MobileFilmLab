#!/usr/bin/env python3
"""Pack the per-colour STLs into Bambu Studio-ready 3MF files.

Each 3MF holds ONE object made of several parts (one per colour), with the AMS
filament slot already set on every part through Metadata/model_settings.config,
the file Bambu Studio reads for per-part settings.

    AMS 1 = BODY PLA, 2 = ACCENT PLA, 3 = DETAIL PLA, 4 = PETG

Usage: python3 make_3mf.py   (run after exporting the STLs into stl/)
"""
import os, struct, zipfile
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
STL, OUT = os.path.join(HERE, "stl"), os.path.join(HERE, "print")
BODY, ACCENT, DETAIL, PETG = 1, 2, 3, 4

PRINTS = {
    "FD5_lid_left":   [("lid_left_body", BODY), ("lid_left_accent", ACCENT), ("lid_left_detail", DETAIL)],
    "FD5_lid_right":  [("lid_right_body", BODY), ("lid_right_accent", ACCENT), ("lid_right_detail", DETAIL)],
    "FD5_base_left":  [("base_left", BODY)],
    "FD5_base_right": [("base_right", BODY)],
    "FD5_nameplate":  [("nameplate_detail", DETAIL), ("nameplate_accent", ACCENT)],
    "FD5_petg_kit":   [("petg_kit", PETG)],
}

def read_stl(path):
    data = open(path, "rb").read()
    tris = []
    if data[:5] == b"solid" and b"facet" in data[:400]:
        v = []
        for line in data.decode().splitlines():
            line = line.strip()
            if line.startswith("vertex"):
                v.append(tuple(float(x) for x in line.split()[1:4]))
                if len(v) == 3:
                    tris.append(v); v = []
    else:
        n = struct.unpack("<I", data[80:84])[0]
        for i in range(n):
            f = struct.unpack("<12f", data[84 + 50*i: 84 + 50*i + 48])
            tris.append([f[3:6], f[6:9], f[9:12]])
    verts, index, faces = [], {}, []
    for t in tris:
        ids = []
        for p in t:
            k = tuple(round(c, 5) for c in p)
            if k not in index:
                index[k] = len(verts); verts.append(k)
            ids.append(index[k])
        if len(set(ids)) == 3:
            faces.append(ids)
    return verts, faces

def mesh_xml(oid, name, verts, faces):
    out = [f'  <object id="{oid}" name="{escape(name)}" type="model">\n   <mesh>\n    <vertices>\n']
    out += [f'     <vertex x="{x:.5f}" y="{y:.5f}" z="{z:.5f}"/>\n' for x, y, z in verts]
    out.append('    </vertices>\n    <triangles>\n')
    out += [f'     <triangle v1="{a}" v2="{b}" v3="{c}"/>\n' for a, b, c in faces]
    out.append('    </triangles>\n   </mesh>\n  </object>\n')
    return "".join(out)

def write_3mf(name, model, cfg):
    ct = ('<?xml version="1.0" encoding="UTF-8"?>\n<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">\n'
          ' <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>\n'
          ' <Default Extension="model" ContentType="application/vnd.ms-package.3dmanufacturing-3dmodel+xml"/>\n'
          ' <Default Extension="config" ContentType="text/xml"/>\n</Types>\n')
    rels = ('<?xml version="1.0" encoding="UTF-8"?>\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\n'
            ' <Relationship Target="/3D/3dmodel.model" Id="rel-1" Type="http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel"/>\n</Relationships>\n')
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".3mf")
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("[Content_Types].xml", ct)
        z.writestr("_rels/.rels", rels)
        z.writestr("3D/3dmodel.model", model)
        z.writestr("Metadata/model_settings.config", cfg)

def build(name, parts):
    meshes = [(n, ext, *read_stl(os.path.join(STL, n + ".stl"))) for n, ext in parts]
    xs = [v[0] for m in meshes for v in m[2]]; ys = [v[1] for m in meshes for v in m[2]]
    cx, cy = (min(xs) + max(xs))/2, (min(ys) + max(ys))/2     # centre on the P1S bed
    asm_id = len(meshes) + 1
    model = ['<?xml version="1.0" encoding="UTF-8"?>\n',
             '<model unit="millimeter" xml:lang="en-US" xmlns="http://schemas.microsoft.com/3dmanufacturing/core/2015/02">\n',
             ' <metadata name="Title">%s</metadata>\n <metadata name="Designer">FOLD//DECK</metadata>\n <resources>\n' % name]
    for i, (n, ext, v, f) in enumerate(meshes, 1):
        model.append(mesh_xml(i, n, v, f))
    model.append(f'  <object id="{asm_id}" name="{name}" type="model">\n   <components>\n')
    model += [f'    <component objectid="{i}"/>\n' for i in range(1, asm_id)]
    model.append('   </components>\n  </object>\n </resources>\n <build>\n')
    model.append(f'  <item objectid="{asm_id}" transform="1 0 0 0 1 0 0 0 1 {128 - cx:.3f} {128 - cy:.3f} 0"/>\n </build>\n</model>\n')

    cfg = ['<?xml version="1.0" encoding="UTF-8"?>\n<config>\n',
           f'  <object id="{asm_id}">\n    <metadata key="name" value="{name}"/>\n    <metadata key="extruder" value="{parts[0][1]}"/>\n']
    for i, (n, ext, v, f) in enumerate(meshes, 1):
        cfg.append(f'    <part id="{i}" subtype="normal_part">\n      <metadata key="name" value="{n}"/>\n'
                   f'      <metadata key="extruder" value="{ext}"/>\n    </part>\n')
    cfg.append('  </object>\n</config>\n')

    write_3mf(name, "".join(model), "".join(cfg))
    path = os.path.join(OUT, name + ".3mf")
    print(f"{path}: " + ", ".join(f"{n}->AMS{e}" for n, e in parts))

# Fit-test plates: several separate objects per plate, single filament (any PLA, AMS 1).
FIT_PLATES = {
    "FIT_A_keyboard_left_gauge_pen": [("fit_kb_left", BODY, (0, 0)), ("fit_height", BODY, (6, 152)), ("fit_pen", BODY, (166, 0))],
    "FIT_B_keyboard_right":          [("fit_kb_right", BODY, (0, 0))],
    "FIT_C_phone_pocket":            [("fit_phone", BODY, (0, 0))],
    "FIT_D_hinge_optional":          [("fit_hinge_base", BODY, (0, 0)), ("fit_hinge_lid", BODY, (0, 30))],
}

def build_plate(name, items):
    meshes = []
    for n, ext, (dx, dy) in items:
        v, f = read_stl(os.path.join(STL, n + ".stl"))
        meshes.append((n, ext, [(x + dx, y + dy, z) for x, y, z in v], f))
    xs = [v[0] for m in meshes for v in m[2]]; ys = [v[1] for m in meshes for v in m[2]]
    cx, cy = (min(xs) + max(xs))/2, (min(ys) + max(ys))/2
    assert max(xs) - min(xs) < 250 and max(ys) - min(ys) < 250, name + " does not fit the P1S bed"
    model = ['<?xml version="1.0" encoding="UTF-8"?>\n',
             '<model unit="millimeter" xml:lang="en-US" xmlns="http://schemas.microsoft.com/3dmanufacturing/core/2015/02">\n',
             ' <metadata name="Title">%s</metadata>\n <resources>\n' % name]
    cfg = ['<?xml version="1.0" encoding="UTF-8"?>\n<config>\n']
    build_items = []
    for i, (n, ext, v, f) in enumerate(meshes):
        mid, oid = 2*i + 1, 2*i + 2
        model.append(mesh_xml(mid, n, v, f))
        model.append(f'  <object id="{oid}" name="{n}" type="model">\n   <components>\n    <component objectid="{mid}"/>\n   </components>\n  </object>\n')
        build_items.append(f'  <item objectid="{oid}" transform="1 0 0 0 1 0 0 0 1 {128 - cx:.3f} {128 - cy:.3f} 0"/>\n')
        cfg.append(f'  <object id="{oid}">\n    <metadata key="name" value="{n}"/>\n    <metadata key="extruder" value="{ext}"/>\n'
                   f'    <part id="{mid}" subtype="normal_part">\n      <metadata key="name" value="{n}"/>\n    </part>\n  </object>\n')
    model.append(' </resources>\n <build>\n' + "".join(build_items) + ' </build>\n</model>\n')
    cfg.append('</config>\n')
    write_3mf(name, "".join(model), "".join(cfg))
    print(f"{os.path.join(OUT, name)}.3mf: " + ", ".join(n for n, *_ in items))

if __name__ == "__main__":
    for name, parts in PRINTS.items():
        build(name, parts)
    for name, items in FIT_PLATES.items():
        build_plate(name, items)
