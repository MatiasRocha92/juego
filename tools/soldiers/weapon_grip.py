"""Agarre de las nueve armas (JUG-345): apoya la palma, cierra los dedos hasta tocar y lleva el índice al disparador.
blender -b soldier_anims.blend --python-exit-code 1 --python tools/soldiers/weapon_grip.py [-- arma,arma]  -> source/weapons.json"""
import json
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hold as K  # noqa: E402

src = os.path.dirname(bpy.data.filepath)
rig = bpy.data.objects["Armature_Soldier"]
glove = bpy.data.objects["body_gloves"]
guns = K.load(src)
R, L = K.Hand(rig, "_R", glove), K.Hand(rig, "_L", glove)
rows = lambda m: [[round(x, 6) for x in r] for r in m]
out = {}
for n, g in guns.items():
    s = K.solve(n, g, R, L)
    print("AGARRE %-12s índice a %.1f mm del disparador" % (n, s["error_mm"]))
    out[n] = {k: rows(v) if isinstance(v, Matrix) else v for k, v in s.items()}
# dónde lleva el arma la captura de movimiento: en apuntar quieto, el fusil va de la palma derecha a la izquierda
body = K.Body(rig).read(bpy.data.actions["idle_aiming"], 10)
PALM = Vector((.5869, -.0307, .9878))                                       # centro de la palma en el reposo (socket_hand_*); no leer el socket: el archivo puede traer una pose puesta
sock = {s: body.world["hand" + s] @ rig.data.bones["hand" + s].matrix_local.inverted() @ Matrix.Translation((PALM.x * k, PALM.y, PALM.z)) for s, k in (("_R", -1), ("_L", 1))}
r, l = (sock[s].to_translation() for s in ("_R", "_L"))
barrel = (Vector((0, -.300, .035)).normalized().rotation_difference((l - r).normalized())).to_matrix() @ Vector((0, -1, 0))
up = Vector((0, 0, 1)); up = (up - barrel * up.dot(barrel)).normalized()
W = Matrix.Translation(r) @ Matrix(((-barrel).cross(up), -barrel, up)).transposed().to_4x4()
if W.to_3x3().determinant() < 0:
    raise SystemExit("ejes del arma al revés")
soldiers = {"blue_regular": ("ak74m", "rpg7", "pkm", "ak74m"), "red_regular": ("ak74m", "rpg7", "pkm", "ak74m"), "blue_sof": ("mk18", "carl_gustaf", "m249", "mk18"), "red_sof": ("ak105", "rpg7v2", "pkp", "ak105")}
json.dump({"weapons": out, "mocap_gun": rows(body.world["hand_R"].inverted() @ W), "mocap_left": rows(W.inverted() @ body.world["hand_L"]),
           "soldiers": {"%s_%s" % (k, q): w for k, v in soldiers.items() for q, w in zip(("rifleman", "antitank", "gunner", "medic"), v)}}, open(os.path.join(src, "weapons.json"), "w"), indent=1)
