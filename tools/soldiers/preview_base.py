"""Láminas de revisión de la Fase 1. blender -b soldier_base.blend --python tools/soldiers/preview_base.py -- salida.png [poses|mapa]"""
import math, sys, bpy
from mathutils import Matrix, Vector
out, mode = (sys.argv[sys.argv.index("--") + 1:] + ["vistas"])[:2]
S = bpy.context.scene
rig = bpy.data.objects["Armature_Soldier"]
body = [o for o in bpy.data.objects if o.type == "MESH"]
RED = {"Mat_MM14_Body": "Mat_EMR_Body", "Mat_Boots_Tan": "Mat_Boots_Dark", "Mat_Gloves_Tan": "Mat_Gloves_Dark"}
rx = lambda a: Matrix.Rotation(math.radians(a), 4, "X")
POSES = {
 "reposo": {},
 "apuntar": {"upperarm_R": (-.25, -.80, -.55), "forearm_R": (.55, -.75, .30), "hand_R": (.25, -.95, .0), "upperarm_L": (-.05, -.90, -.35), "forearm_L": (-.45, -.88, .15), "hand_L": (-.3, -.95, .1)},
 "rodilla": {"thigh_L": (.12, -.98, -.10), "shin_L": (0, .05, -1), "foot_L": (0, -.9, -.4), "thigh_R": (-.10, -.12, -1), "shin_R": (0, .96, -.25), "foot_R": (0, .1, -1), "toe_R": (0, -.9, -.2), "upperarm_L": (.25, -.6, -.75), "forearm_L": (-.3, -.9, .1), "upperarm_R": (-.3, -.1, -.95), "forearm_R": (.3, -.95, .1), "_z": -.40},
 "correr": {"spine_02": (0, -.28, .96), "chest": (0, -.32, .95), "head": (0, -.1, 1), "thigh_L": (.05, -.80, -.60), "shin_L": (0, .45, -.9), "foot_L": (0, -.8, -.55), "thigh_R": (-.05, .45, -.9), "shin_R": (0, .92, -.40), "foot_R": (0, .2, -1), "upperarm_L": (.25, .55, -.8), "forearm_L": (.1, -.75, -.65), "upperarm_R": (-.25, -.5, -.85), "forearm_R": (.25, -.85, .45), "_z": -.03},
}
def pose(r, spec):
    for pb in r.pose.bones: pb.matrix_basis = Matrix()
    bpy.context.view_layer.update()
    for b in r.data.bones:  # de padre a hijo
        if b.name in spec:
            pb = r.pose.bones[b.name]
            q = pb.y_axis.rotation_difference(Vector(spec[b.name]).normalized())
            h = pb.head.copy()
            pb.matrix = Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ pb.matrix
            bpy.context.view_layer.update()
def clone(x, spin, red, spec, y=0):
    r = rig.copy(); S.collection.objects.link(r); r.hide_render = False
    r.location = (x, y, spec.get("_z", 0)); r.rotation_euler.z = math.radians(spin)
    for o in body:
        c = o.copy(); c.parent = r; S.collection.objects.link(c)
        c.modifiers["Armature"].object = r
        if red and c.data.materials[0].name in RED:
            c.data = c.data.copy(); c.data.materials[0] = bpy.data.materials[RED[c.data.materials[0].name]]
    pose(r, spec)
W, H, cam_h, dist, focal = 1800, 900, 1.0, 9.0, 80
if mode == "vistas":
    for i, (sp, red) in enumerate([(0, 0), (35, 0), (90, 0), (180, 0), (0, 1), (-35, 1), (180, 1)]): clone((i - 3) * .98, sp, red, {})
    focal = 45
elif mode == "poses":
    for i, (n, sp, red) in enumerate([("apuntar", 30, 0), ("rodilla", 40, 0), ("correr", 60, 0), ("apuntar", 200, 1), ("rodilla", 150, 1), ("correr", -60, 1)]): clone((i - 2.5) * 1.15, sp, red, POSES[n])
    focal = 45
elif mode == "cara":
    for i, sp in enumerate([0, 40, 90, 160]): clone((i - 1.5) * .42, sp, 0, {})
    cam_h, dist, focal = 1.62, 3.0, 62
elif mode == "malla":
    for i, sp in enumerate([0, 45, 180]): clone((i - 1) * 1.05, sp, 0, {})
    focal = 80
    m = bpy.data.materials.new("wire"); nt = m.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    w = nt.nodes.new("ShaderNodeWireframe"); w.inputs[0].default_value = .0025; mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"
    mx.inputs[6].default_value = (.6, .6, .58, 1); mx.inputs[7].default_value = (.02, .02, .02, 1)
    nt.links.new(w.outputs[0], mx.inputs[0]); nt.links.new(mx.outputs[2], b.inputs["Base Color"])
    for o in S.collection.objects:
        if o.type == "MESH": o.data = o.data.copy(); o.data.materials.clear(); o.data.materials.append(m)
for o in body: o.hide_render = True
bpy.ops.mesh.primitive_plane_add(size=60); g = bpy.context.object
gm = bpy.data.materials.new("g"); next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.42, .43, .44, 1); g.data.materials.append(gm)
w = bpy.data.worlds.new("w"); S.world = w
bg = next((n for n in w.node_tree.nodes if n.type == "BACKGROUND"), None); bg.inputs[0].default_value = (.75, .8, .88, 1); bg.inputs[1].default_value = .75
for rot, e, ang in [((50, 0, -35), 3.2, 8), ((60, 0, 130), 1.0, 20)]:
    l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.angle = math.radians(ang); o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in rot]; S.collection.objects.link(o)
c = bpy.data.cameras.new("c"); c.lens = focal; co = bpy.data.objects.new("c", c); S.collection.objects.link(co); S.camera = co
co.location = (0, -dist, cam_h + (.35 if mode != "cara" else 0)); co.rotation_euler = (Vector((0, 0, cam_h - (.08 if mode != "cara" else 0))) - co.location).to_track_quat("-Z", "Y").to_euler()
S.render.engine = "CYCLES"; S.cycles.samples = 20; S.cycles.use_denoising = True
S.render.resolution_x, S.render.resolution_y = W, H; S.view_settings.view_transform = "Standard"
S.render.filepath = out; bpy.ops.render.render(write_still=True)
