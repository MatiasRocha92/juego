"""Manos sobre el arma, de cerca. blender -b soldier_base.blend --python preview_hands.py -- salida.png arma lado(R|L) vistas(d,i,f,a,b)"""
import math, os, sys, bpy
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hold as K
out, name, side, views = sys.argv[sys.argv.index("--") + 1:][:4]
S = bpy.context.scene; src = os.path.dirname(bpy.data.filepath)
rig = bpy.data.objects["Armature_Soldier"]; glove = bpy.data.objects["body_gloves"]
gun = K.load(src)[name]; H = K.Holds(src); g = H.g[name]
for o in list(S.objects):
    if o not in (rig, glove): o.hide_render = True
DIR = {"d": Vector((-1, -.25, .15)), "i": Vector((1, -.25, .15)), "f": Vector((-.35, -1, .1)), "a": Vector((-.4, .5, 1)), "b": Vector((-.5, -.4, -1))}
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
for s in ("_R", "_L"): rig.data.edit_bones["hand" + s].use_connect = False
bpy.ops.object.mode_set(mode="OBJECT")
for i, v in enumerate(views):
    off = Vector((0, 0, 0))
    for s, m in (("_R", "right"), ("_L", "left")):
        pb = rig.pose.bones["hand" + s]; pb.matrix = Matrix(g[m]); bpy.context.view_layer.update()
    for st in ("fingers_R", "index_trigger", "fingers_L"):
        for n, q in g[st].items(): rig.pose.bones[n].rotation_quaternion = q
for o in [gun] + [c for c in gun.children if c.type == "MESH"]: S.collection.objects.link(o)
w = bpy.data.worlds.new("w"); S.world = w
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.42, .47, .54, 1); bg.inputs[1].default_value = 1.
c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); S.collection.objects.link(co); S.camera = co; c.type = "ORTHO"; c.ortho_scale = .26
S.render.engine = "CYCLES"; S.cycles.samples = 12; S.cycles.use_denoising = True; S.render.resolution_x = S.render.resolution_y = 520; S.view_settings.view_transform = "Standard"
t = Matrix(g["right" if side == "R" else "left"]) @ Vector((0, .075, 0))
sun = bpy.data.lights.new("s", "SUN"); sun.energy = 2.5; so = bpy.data.objects.new("s", sun); S.collection.objects.link(so)
for v in views:
    d = DIR[v].normalized(); co.location = t + d * 2; co.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); so.rotation_euler = (d + Vector((0.3, 0, .8))).to_track_quat("Z", "Y").to_euler()
    S.render.filepath = out.replace(".png", "_%s.png" % v); bpy.ops.render.render(write_still=True)
