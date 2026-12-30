"""Cuadros de video. blender -b soldier_gear.blend --python preview_video.py -- carpeta desde hasta paso ancho alto distancia "soldado:x:giro:clip*veces+clip..." ..."""
import json, math, os, sys, bpy
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hold as K
a = sys.argv[sys.argv.index("--") + 1:]
out, f0, f1, step, W_, H_, wide = a[0], int(a[1]), int(a[2]), int(a[3]), int(a[4]), int(a[5]), float(a[6])
S = bpy.context.scene; src = os.path.dirname(bpy.data.filepath)
table = json.load(open(os.path.join(src, "loadouts.json"))); clips = json.load(open(os.path.join(src, "animations.json")))
with bpy.data.libraries.load(os.path.join(src, "soldier_anims.blend")) as (x, y): y.actions = x.actions
rig = bpy.data.objects["Armature_Soldier"]; orig = list(S.objects)
H, guns = K.Holds(src), K.load(src)
cast = []
for spec in a[7:]:
    name, x, spin, seq = spec.split(":")
    r = rig.copy(); r.data = rig.data; S.collection.objects.link(r); r.location.x = float(x); r.rotation_euler.z = math.radians(float(spin)); r.animation_data_clear()
    back = []
    for n in table[name]:
        s = bpy.data.objects[n]; c = s.copy(); S.collection.objects.link(c); c.parent = r
        if s.parent_type == "BONE": c.parent_type, c.parent_bone = "BONE", s.parent_bone; c.matrix_parent_inverse = s.matrix_parent_inverse.copy()
        for m in c.modifiers:
            if m.type == "ARMATURE": m.object = r
        if n.startswith("round_"): back.append(c)
    gun = H.d["soldiers"][name]; parts = []
    for o in [guns[gun]] + [q for q in guns[gun].children if q.type == "MESH"]:
        c = bpy.data.objects.new(o.name + "_c", o.data.copy() if o.name.endswith(".belt") else o.data); S.collection.objects.link(c); parts.append((c, o.name.split(".")[-1], Vector() if o is guns[gun] else o.location.copy()))
    line = []
    for t in seq.split("+"):
        c, k = (t.split("*") + ["1"])[:2]
        line += [(c, f) for _ in range(int(k)) for f in range(clips[c]["frames"] - (1 if clips[c]["loop"] else 0))]
    took = [i for i, (c, f) in enumerate(line) if any(e["event"] == "round_in_hand" and e["frame"] == f for e in clips[c].get("events", []))]
    cast.append((r, gun, parts, line, K.Body(rig), back, took))
for o in orig: o.hide_render = True; o.hide_viewport = True
bpy.ops.mesh.primitive_plane_add(size=60); g = bpy.context.object
gm = bpy.data.materials.new("g"); next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.30, .31, .32, 1); g.data.materials.append(gm)
w = bpy.data.worlds.new("w"); S.world = w
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.70, .77, .88, 1); bg.inputs[1].default_value = .7
for rot, e in [((50, 0, -35), 3.4), ((60, 0, 130), 1.0)]:
    l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.angle = .1; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(q) for q in rot]; S.collection.objects.link(o)
c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); S.collection.objects.link(co); S.camera = co
d = Vector((0, -9, 1.0)); co.location = Vector((0, 0, float(os.environ.get("CZ", ".95")))) + d; co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler(); c.lens = 36 * d.length / wide
S.render.engine = "BLENDER_EEVEE"; S.eevee.taa_render_samples = 12
S.render.resolution_x, S.render.resolution_y = W_, H_; S.view_settings.view_transform = "Standard"; S.render.image_settings.file_format = "JPEG"; S.render.image_settings.quality = 92
for f in range(f0, f1, step):
    for r, gun, parts, line, body, back, took in cast:
        for i, o in enumerate(back): o.hide_render = i < sum(f >= q for q in took)
        clip, t = line[min(f, len(line) - 1)]
        W, M_ = H.pose(body, gun, clip, t, bpy.data.actions[clip])
        body.apply(r)
        ev = [e["event"] for e in clips[clip].get("events", []) if e["frame"] <= t and e["event"].split("_")[0] in ("round", "mag", "ammo", "case")]
        for o, part, off in parts:
            o.hide_render = part in ("warhead", "mag", "ammo_box", "belt") and bool(ev) and ev[-1].endswith("_out") or (part == "case" and not (ev and ev[-1] == "round_out"))
            if part == "belt": o.data.shape_keys.key_blocks["loose"].value = K.along(clips[clip].get("belt_slack"), t)
            o.matrix_world = Matrix.LocRotScale(r.location, r.rotation_euler, None) @ (M_.get(part) or W) @ Matrix.Translation(off)
    S.render.filepath = os.path.join(out, "f%05d.jpg" % (f // step)); bpy.ops.render.render(write_still=True)
