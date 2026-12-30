"""Retratos de las caras generadas. blender -b soldier_gear.blend --python tools/soldiers/preview_faces.py -- salida.png grupo|semillas(1,2,3) [giro] [casco 0|1] [columnas]"""
import json, math, os, sys, bpy
from mathutils import Matrix, Vector
a = sys.argv[sys.argv.index("--") + 1:]
out, who = a[0], a[1]; spin = float(a[2]) if len(a) > 2 else 25; gear = a[3] == "1" if len(a) > 3 else True; cols = int(a[4]) if len(a) > 4 else 4
S = bpy.context.scene
pools = json.load(open(os.path.join(os.path.dirname(bpy.data.filepath), "faces.json")))
people = [(p, k) for k, v in pools.items() for p in v if k == who or str(p["seed"]) in who.split(",")]
orig = list(S.objects)
KIT = {"blue_regular": "BR", "red_regular": "RR", "blue_sof": "BS", "red_sof": "RS"}
for i, (p, pool) in enumerate(people):
    k = KIT[pool]
    names = p["parts"] + ["jacket_" + k] + (["helmet_" + k] + (["headset_" + k] if k[1] == "S" else []) if gear else [])
    M = Matrix.Translation(((i % cols) * .50, 0, -(i // cols) * .46)) @ Matrix.Translation((0, .0, 0)) @ Matrix.Rotation(math.radians(spin), 4, "Z")
    for n in names:
        s = bpy.data.objects[n]; c = bpy.data.objects.new(n + "_c", s.data); S.collection.objects.link(c)
        if n.startswith("jacket"):                       # solo el cuello
            me = s.data.copy(); c.data = me
            import bmesh
            bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 1.455 or abs(v.co.x) > .17], context="VERTS"); bm.to_mesh(me); bm.free()
        c.matrix_world = M
for o in orig: o.hide_render = True
w = bpy.data.worlds.new("w"); S.world = w
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.42, .47, .54, 1); bg.inputs[1].default_value = .85
for rot, e, ang in [((52, 0, -40), 3.2, 8), ((60, 0, 120), 1.2, 20)]:
    l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.angle = math.radians(ang); o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(q) for q in rot]; S.collection.objects.link(o)
rows = (len(people) + cols - 1) // cols
c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = max(cols * .50, rows * .46); co = bpy.data.objects.new("c", c); S.collection.objects.link(co); S.camera = co
co.location = ((cols - 1) * .25, -6, 1.655 - (rows - 1) * .23); co.rotation_euler = (math.radians(90), 0, 0)
S.render.resolution_x, S.render.resolution_y = int(1800), int(1800 * rows * .46 / (cols * .50))
if S.render.resolution_y > S.render.resolution_x: c.ortho_scale = rows * .46
S.render.engine = "CYCLES"; S.cycles.samples = 20; S.cycles.use_denoising = True; S.view_settings.view_transform = "Standard"
S.render.filepath = out; bpy.ops.render.render(write_still=True)
