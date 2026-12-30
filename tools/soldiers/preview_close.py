"""Vistas de cerca. blender -b archivo.blend --python tools/soldiers/preview_close.py -- salida.png objetos|soldado x,y,z ancho giro [px_ancho px_alto]
objetos: nombres separados por coma, o el nombre de un soldado de loadouts.json."""
import json, math, os, sys, bpy
from mathutils import Matrix, Vector
a = sys.argv[sys.argv.index("--") + 1:]
out, who, at, wide, spin = a[0], a[1], Vector([float(q) for q in a[2].split(",")]), float(a[3]), float(a[4])
W, H = (int(a[5]), int(a[6])) if len(a) > 6 else (800, 1000)
S = bpy.context.scene
p = os.path.join(os.path.dirname(bpy.data.filepath), "loadouts.json")
table = json.load(open(p)) if os.path.exists(p) else {}
names = set(table.get(who, who.split(",")))
for o in bpy.data.objects:
    o.hide_render = o.name not in names
w = bpy.data.worlds.new("w"); S.world = w
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.42, .47, .54, 1); bg.inputs[1].default_value = .8
base = math.radians(spin)
for az, el, e, ang in [(-40, 42, 3.4, 6), (150, 35, 1.6, 15)]:
    l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.angle = math.radians(ang); o = bpy.data.objects.new("s", l); S.collection.objects.link(o)
    d = Vector((math.sin(math.radians(az)) * math.cos(math.radians(el)), -math.cos(math.radians(az)) * math.cos(math.radians(el)), math.sin(math.radians(el)))); d.rotate(Matrix.Rotation(base, 3, "Z"))
    o.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); S.collection.objects.link(co); S.camera = co
d = Vector((0, -6, .45)); d.rotate(Matrix.Rotation(base, 3, "Z"))
co.location = at + d; co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler(); c.sensor_width = 36; c.sensor_fit = "HORIZONTAL"; c.lens = 36 * d.length / wide
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = True
S.render.resolution_x, S.render.resolution_y = W, H; S.view_settings.view_transform = "Standard"
S.render.filepath = out; bpy.ops.render.render(write_still=True)
