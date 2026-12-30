"""Láminas de armas. blender -b weapons_X.blend --python tools/soldiers/preview_weapons.py -- salida.png arma[,arma] [vistas: d derecha, i izquierda, p perspectiva, q perspectiva izquierda] [ancho m] [centro y,z] [px]"""
import math, sys, bpy
from mathutils import Matrix, Vector
a = sys.argv[sys.argv.index("--") + 1:]
out, who = a[0], a[1].split(","); views = a[2] if len(a) > 2 else "dp"; span = float(a[3]) if len(a) > 3 else 1.05
cy, cz = map(float, a[4].split(",")) if len(a) > 4 else (None, None); W = int(a[5]) if len(a) > 5 else 1800
S = bpy.context.scene; cells = []
row = span * (.40 if len(a) <= 4 else .5)
for g in who:
    for v in views: cells.append((g, v))
orig = list(S.objects)
for i, (g, v) in enumerate(cells):
    r = bpy.data.objects[g]; obs = [r] + [c for c in r.children if c.type == "MESH"]
    P = [o.matrix_world @ w.co for o in obs for w in o.data.vertices]
    c = Vector((0, (min(p.y for p in P) + max(p.y for p in P)) / 2, (min(p.z for p in P) + max(p.z for p in P)) / 2)) if cy is None else Vector((0, cy, cz))
    R = {"d": Matrix.Rotation(math.radians(90), 4, "Z"), "i": Matrix.Rotation(math.radians(-90), 4, "Z"), "p": Matrix.Rotation(math.radians(24), 4, "X") @ Matrix.Rotation(math.radians(128), 4, "Z"), "q": Matrix.Rotation(math.radians(24), 4, "X") @ Matrix.Rotation(math.radians(-128), 4, "Z")}[v]
    for o in obs:
        n = o.copy(); n.parent = None; S.collection.objects.link(n)
        n.matrix_world = Matrix.Translation((0, 0, -i * row)) @ R @ Matrix.Translation(-c) @ o.matrix_world
for o in orig: o.hide_render = True
w = bpy.data.worlds.new("w"); S.world = w
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.62, .66, .72, 1); bg.inputs[1].default_value = .6
H = row * len(cells)
for pos, size, e in (((-1.2, -2.2, .9), 1.2, 38), ((1.6, -1.6, .4), .8, 14), ((0, -.6, 2.2), 1.6, 24)):
    for k in range(len(cells)):
        l = bpy.data.lights.new("s", "AREA"); l.size = size; l.energy = e / len(cells) * 1.3; o = bpy.data.objects.new("s", l); S.collection.objects.link(o); l.use_shadow = True
        o.location = Vector(pos) + Vector((0, 0, -k * row)); o.rotation_euler = (Vector((0, 0, -k * row)) - o.location).to_track_quat("-Z", "Y").to_euler()
c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = max(span, H); co = bpy.data.objects.new("c", c); S.collection.objects.link(co); S.camera = co
co.location = (0, -5, -(len(cells) - 1) * row / 2); co.rotation_euler = (math.radians(90), 0, 0)
S.render.resolution_x, S.render.resolution_y = W, int(W * H / span)
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = True; S.view_settings.view_transform = "Standard"
S.render.filepath = out; bpy.ops.render.render(write_still=True)
