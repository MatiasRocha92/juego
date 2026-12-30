"""Comprueba las armas (JUG-344): hijos, puntos, boca del cañón y piezas sin área nula. blender -b --factory-startup --python-exit-code 1 --python check_weapons.py -- carpeta"""
import os
import sys

import bpy

src, bad = sys.argv[-1], 0
NEED = {"rifles": (("ak74m", "ak105", "mk18"), {"mag", "bolt", "muzzle_point"}), "mg": (("pkm", "pkp", "m249"), {"ammo_box", "belt", "bipod", "bolt", "muzzle_point"}), "at": (("rpg7", "rpg7v2", "carl_gustaf"), {"warhead", "muzzle_point", "backblast_point"})}
EXTRA = {"carl_gustaf": {"breech", "case"}, "pkm": {"cover"}, "pkp": {"cover"}, "m249": {"cover"}}
for f, (names, need) in NEED.items():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(src, "weapons_%s.blend" % f))
    for n in names:
        g = bpy.data.objects[n]; kids = {c.name.replace(n, "", 1).strip("._"): c for c in g.children}
        miss = (need | EXTRA.get(n, set())) - set(kids); m = kids.get("muzzle_point")
        thin = sum(p.area < 1e-12 for o in [g] + [c for c in g.children if c.type == "MESH"] for p in o.data.polygons)
        nomat = sum(1 for o in [g] + [c for c in g.children if c.type == "MESH"] if not o.data.materials or None in o.data.materials[:])
        front = m and m.matrix_world.translation.y < 0
        ok = not miss and front and not nomat and g.matrix_world.translation.length < 1e-6
        bad += not ok
        print("REVISION %-12s %s faltan=%s boca_y=%.3f caras_nulas=%d hijos=%s" % (n, "OK" if ok else "MAL", miss, m.matrix_world.translation.y if m else 0, thin, sorted(kids)))
sys.exit(1 if bad else 0)
