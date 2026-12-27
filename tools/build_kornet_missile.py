"""JUG-295: misil 9M133 Kornet para el BMP-2M, hecho desde cero (modelo propio, sin partes de terceros).

    blender --background --factory-startup --python-exit-code 1 --python tools/build_kornet_missile.py

Sale assets/vehicles/red/kornet_9m133/kornet_9m133.glb (metros; adelante −Z de Godot; origen en el centro del cuerpo).
Largo 1,20 m y diámetro 0,152 m. Nodos que mueve MissileVisual: Body, Wing_1..4 (alas de la cola, en X) y Fin_1..2
(timones de la nariz). Cada hoja tiene la bisagra en su origen, gira sobre su X local y está ABIERTA en reposo.
"""
import bmesh
import bpy
import math
import os
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "vehicles", "red", "kornet_9m133")
R, H, SEG = 0.076, 0.60, 24

bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, rough, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


M = [material("kornet_green", (0.055, 0.075, 0.035), 0.55), material("kornet_nose", (0.16, 0.15, 0.12), 0.4, 0.3),
     material("kornet_dark", (0.012, 0.012, 0.012), 0.7), material("kornet_blade", (0.20, 0.20, 0.19), 0.45, 0.4)]


def lathe(bm, profile, seg=SEG):
    rings = [[bm.verts.new((r * math.cos(math.tau * k / seg), y, r * math.sin(math.tau * k / seg))) for k in range(seg if r > 1e-5 else 1)]
             for y, r, _ in profile]
    for a, b, (_, _, mat) in zip(rings, rings[1:], profile[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            vs = list(dict.fromkeys([a[k % len(a)], a[j % len(a)], b[j % len(b)], b[k % len(b)]]))
            if len(vs) >= 3:
                f = bm.faces.new(vs)
                f.material_index, f.smooth = mat, True


def link(name, bm, parent=None):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    for m in M:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.parent = parent
    return o


bm = bmesh.new()
lathe(bm, [(H, 0.0, 1), (H - 0.004, 0.018, 1), (H - 0.03, 0.036, 1), (H - 0.09, 0.058, 1), (H - 0.16, 0.070, 1), (H - 0.20, R, 1),
           (H - 0.205, R - 0.003, 2), (H - 0.212, R - 0.003, 2), (H - 0.216, R, 0), (H - 0.50, R, 0), (H - 0.505, R - 0.003, 2),
           (H - 0.512, R - 0.003, 2), (H - 0.516, R, 0), (H - 0.86, R, 0), (H - 0.865, R - 0.003, 2), (H - 0.872, R - 0.003, 2),
           (H - 0.876, R, 0), (-H + 0.01, R, 0), (-H, R - 0.008, 2), (-H + 0.03, R - 0.016, 2), (-H + 0.03, 0.0, 2)])
for side in (-1, 1):                              # las dos toberas del costado
    n = bmesh.new()
    lathe(n, [(0.03, 0.017, 2), (0.0, 0.021, 2), (-0.032, 0.021, 2), (-0.032, 0.015, 2), (-0.01, 0.0, 2)], 12)
    n.transform(Matrix.Translation((side * (R - 0.006), H - 0.80, 0.0)) @ Matrix.Rotation(side * math.radians(28), 4, "Z"))
    t = bpy.data.meshes.new("t")
    n.to_mesh(t)
    bm.from_mesh(t)
body = link("Body", bm)


def blade(name, angle, y, reach, root, tip, sweep):
    bm = bmesh.new()
    pairs = [(bm.verts.new((t, a, b)), bm.verts.new((-t, a, b)))
             for a, b, t in ((-root / 2, 0.0, 0.003), (root / 2, 0.0, 0.003), (sweep + tip / 2, reach, 0.0012), (sweep - tip / 2, reach, 0.0012))]
    bm.faces.new([p[0] for p in pairs])
    bm.faces.new([p[1] for p in reversed(pairs)])
    for a in range(4):
        b = (a + 1) % 4
        bm.faces.new([pairs[a][0], pairs[a][1], pairs[b][1], pairs[b][0]])
    for f in bm.faces:
        f.material_index = 3
    o = link(name, bm, body)
    o.matrix_local = Matrix.Rotation(angle, 4, "Y") @ Matrix.Translation((0, y, R - 0.004))


for k in range(4):
    blade("Wing_%d" % (k + 1), math.pi / 4 + k * math.pi / 2, -H + 0.09, 0.155, 0.10, 0.075, -0.02)
for k in range(2):
    blade("Fin_%d" % (k + 1), math.pi / 2 + k * math.pi, H - 0.24, 0.085, 0.05, 0.035, -0.01)
os.makedirs(OUT, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "kornet_9m133.glb"), export_format="GLB", export_yup=True)
print("[JUG-295] triángulos:", sum(len(p.vertices) - 2 for o in bpy.data.objects for p in o.data.polygons))
