"""Láminas del equipo. blender -b soldier_gear.blend --python tools/soldiers/preview_gear.py -- salida.png soldado:giro:clip:cuadro,... [alto|cenital|busto]"""
import json, math, os, sys, bpy
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hold as K
out, who = sys.argv[sys.argv.index("--") + 1:][:2]
view = (sys.argv[sys.argv.index("--") + 3:] + ["alto"])[0]
S = bpy.context.scene
src = os.path.dirname(bpy.data.filepath)
table = json.load(open(os.path.join(src, "loadouts.json")))
with bpy.data.libraries.load(os.path.join(src, "soldier_anims.blend")) as (a, b): b.actions = a.actions
rig = bpy.data.objects["Armature_Soldier"]
orig = [o for o in S.objects]
H, guns = K.Holds(src), K.load(src)
clips = json.load(open(os.path.join(src, "animations.json")))
items = [w.split(":") for w in who.split(",")]
gap = {"alto": .95, "cenital": 1.5, "busto": .62}[view]
slot = -1
for name, spin, clip, fr in items:
    if name[0] != "+": slot += 1
    name, i = name.lstrip("+"), slot
    r = rig.copy(); r.data = rig.data; S.collection.objects.link(r)
    r.location.x = (i - (sum(q[0][0] != "+" for q in items) - 1) / 2) * gap; r.rotation_euler.z = math.radians(float(spin))
    if clip != "-":
        gun = H.d["soldiers"][name]; f = int(fr)
        body = K.Body(rig)
        W, M_ = H.pose(body, gun, clip, f, bpy.data.actions[clip])
        body.apply(r); bpy.context.view_layer.update()
        ev = [e["event"] for e in clips[clip].get("events", []) if e["frame"] <= f and e["event"].split("_")[0] in ("round", "mag", "ammo", "case")]
        for o in [guns[gun]] + [q for q in guns[gun].children if q.type == "MESH"]:
            part = o.name.split(".")[-1]
            if part in ("warhead", "mag", "ammo_box", "belt") and ev and ev[-1].endswith("_out"): continue
            if part == "case" and not (ev and ev[-1] == "round_out"): continue
            c = bpy.data.objects.new(o.name + "_c", o.data.copy() if part == "belt" else o.data)
            if part == "belt": c.data.shape_keys.key_blocks["loose"].value = K.along(clips[clip].get("belt_slack"), f)
            S.collection.objects.link(c)
            M = M_.get(part) or W
            c.matrix_world = r.matrix_world @ M @ (Matrix.Translation(o.location) if o != guns[gun] else Matrix.Identity(4))
    for n in table[name]:
        if clip != "-" and n.startswith("round_1") and "round_in_hand" in ev: continue
        s = bpy.data.objects[n]; c = s.copy(); S.collection.objects.link(c)
        c.parent = r
        if s.parent_type == "BONE": c.parent_type, c.parent_bone = "BONE", s.parent_bone; c.matrix_parent_inverse = s.matrix_parent_inverse.copy()
        for m in c.modifiers:
            if m.type == "ARMATURE": m.object = r
for o in orig: o.hide_render = True
bpy.ops.mesh.primitive_plane_add(size=60); g = bpy.context.object
gm = bpy.data.materials.new("g"); next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.42, .43, .44, 1); g.data.materials.append(gm)
w = bpy.data.worlds.new("w"); S.world = w
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.75, .8, .88, 1); bg.inputs[1].default_value = .75
for rot, e, ang in [((50, 0, -35), 3.2, 8), ((60, 0, 130), 1.0, 20)]:
    l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.angle = math.radians(ang); o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in rot]; S.collection.objects.link(o)
c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); S.collection.objects.link(co); S.camera = co
width = gap * len(items) + .3
W = 1800
if view == "alto": H, at, d = 780, Vector((0, 0, .93)), Vector((0, -12, 1.5)); fit = max(width, 2.05 * W / H)
elif view == "busto": H, at, d = 700, Vector((0, 0, 1.50)), Vector((0, -8, .5)); fit = max(width, .9 * W / H) * .95
else: H, at, d = 800, Vector((0, 0, .8)), Vector((0, -8, 10)); fit = width * 1.05
co.location = at + d; co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler(); c.lens = 36 * d.length / fit
S.render.engine = "CYCLES"; S.cycles.samples = 20; S.cycles.use_denoising = True
S.render.resolution_x, S.render.resolution_y = W, H; S.view_settings.view_transform = "Standard"
S.render.filepath = out; bpy.ops.render.render(write_still=True)
