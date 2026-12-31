"""Dónde cuelga cada arma en la espalda del antitanque (JUG-350): busca la posición más pegada que no toca mochila, cohetes, chaleco ni casco.
blender -b source/soldier_gear.blend --python-exit-code 1 --python tools/soldiers/sling_slots.py   -> source/slings.json (arma -> modelo en reposo)"""
import json, math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hold as K
SRC = os.path.dirname(bpy.data.filepath)
load = json.load(open(os.path.join(SRC, "loadouts.json"))); guns = K.load(SRC)
rig = bpy.data.objects["Armature_Soldier"]; rig.data.pose_position = "REST"
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
ROLES = {"rpg7": ["blue_regular_antitank", "red_regular_antitank", "red_sof_antitank"], "carl_gustaf": ["blue_sof_antitank"], "ak74m": ["blue_regular_antitank", "red_regular_antitank"], "ak105": ["red_sof_antitank"], "mk18": ["blue_sof_antitank"]}
ARM = ("upperarm", "forearm", "hand", "thumb", "index", "middle", "ring", "pinky")


def soldier(role):
    vs, fs = [], []
    for n in load[role]:
        o = bpy.data.objects[n]
        if o.type != "MESH":
            continue
        e = o.evaluated_get(dg); m = e.to_mesh(); M = o.matrix_world; k = len(vs)
        names = {g.index: g.name for g in o.vertex_groups}
        arm = [any(g.weight > .5 and names.get(g.group, "").startswith(ARM) for g in v.groups) for v in m.vertices]
        vs += [M @ v.co for v in m.vertices]; fs += [[i + k for i in p.vertices] for p in m.polygons if not arm[p.vertices[0]]]
        e.to_mesh_clear()
    return BVHTree.FromPolygons(vs, fs)


trees = {}
out = {}
for name, roles in ROLES.items():
    for r in roles:
        trees.setdefault(r, soldier(r))
    gun = guns[name]; pts = []
    for o in [gun] + [c for c in gun.children if c.type == "MESH" and c.name.split(".")[-1] not in ("case", "belt")]:
        off = V() if o is gun else o.location
        q = np.array([v.co + off for v in o.data.vertices]); key = np.round(q / .012).astype(int)      # una muestra cada 12 mm
        pts.append(q[np.unique(key, axis=0, return_index=True)[1]])
    P = np.concatenate(pts)
    side = -1 if name in ("rpg7", "carl_gustaf") else 1
    best = None
    for roll in range(0, 360, 30):
        for lean in (0, 5, 10):                                             # la boca se abre hacia afuera de la cabeza
            R = Matrix.Rotation(math.radians(side * lean), 3, "Y") @ Matrix.Rotation(math.radians(roll), 3, "Z") @ Matrix.Rotation(math.radians(-90), 3, "X")      # cañón hacia arriba
            Q0 = P @ np.array(R).T
            low = Q0[:, 2].min()
            z = max(1.34, .64 - low) if side < 0 else 1.20
            for x in np.arange(.08 if side < 0 else .16, .21, .02):
                Q = Q0 + np.array([side * x, 0, z])
                arm = np.maximum(0, side * Q[:, 0] - .235)[(Q[:, 2] > .95) & (Q[:, 2] < 1.5)]
                far = .45                                                    # viene desde atrás hasta quedar a 6 mm del equipo
                hit = 9.
                for r in roles:
                    t = trees[r]
                    for q in Q[::2]:
                        h = t.ray_cast(V((q[0], q[1] + far, q[2])), V((0, -1, 0)), 1.2)
                        if h[0]:
                            hit = min(hit, h[3])
                y = max(.12, far - hit + .006) if hit < 9 else 9.
                c = y + Q0[:, 1].max() * .5 + (arm.max() * 3 if len(arm) else 0) + lean * .002
                if best is None or c < best[0]:
                    best = (c, roll, lean, x, y, z, R.copy())
    c, roll, lean, x, y, z, R = best
    S = Matrix.Translation((side * x, y, z)) @ R.to_4x4()
    near = min(t.find_nearest(S @ V(q))[3] for r in roles for t in [trees[r]] for q in P[::3])
    out[name] = [round(v, 5) for row in S[:3] for v in row]
    print("COLGADA %-12s giro %d apertura %d x %.2f y %.2f z %.2f, roce %.0f mm, sobresale hasta y %.2f, alto %.2f a %.2f" % (name, roll, lean, side * x, y, z, near * 1000, y + (P @ np.array(R).T)[:, 1].max(), z + (P @ np.array(R).T)[:, 2].min(), z + (P @ np.array(R).T)[:, 2].max()))
json.dump(out, open(os.path.join(SRC, "slings.json"), "w"), indent=1)
