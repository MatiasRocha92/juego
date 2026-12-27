"""JUG-286: misil BGM-71E TOW 2A para el Bradley, hecho desde cero.

    blender -b --python tools/build_tow_missile.py -- [carpeta para vistas de revisión]

Sale assets/vehicles/blue/tow_bgm71e/tow_bgm71e.glb (metros; adelante −Z de Godot; origen en el centro del cuerpo).
Medidas (docs/tareas/JUG-286.md): largo 1,17 m con la sonda guardada, diámetro 0,152 m, envergadura de alas 0,46 m y de
aletas 0,343 m. Nodos que mueve GuidedMissiles:
  Body            cuerpo, toberas laterales y baliza
  Probe           sonda telescópica de la nariz (sale 0,37 m después del disparo)
  Wing_1..4       alas del medio, en X (45°); se abren hacia adelante
  Fin_1..4        aletas de mando de la cola, en + ; se abren hacia atrás
Cada ala y aleta tiene su bisagra en el origen, el eje de giro es su X local y el modelo está ABIERTO en reposo; plegada
es girar FOLD grados (propiedades «fold_deg» en origen.cfg).
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "vehicles", "blue", "tow_bgm71e")
R, L, SEG = 0.076, 1.17, 28
WING_SPAN, FIN_SPAN = 0.46, 0.343

bpy.ops.wm.read_factory_settings(use_empty=True)


def lin(c):
    return tuple((x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c)


def material(name, rgb, rough, metal=0.0, glow=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(rgb), 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if glow:
        b.inputs["Emission Color"].default_value = (*lin(rgb), 1.0)
        b.inputs["Emission Strength"].default_value = glow
    return m


M = [material("tow_warhead", (0.36, 0.33, 0.21), 0.55),       # 0 ojiva oliva parda
     material("tow_band", (0.86, 0.62, 0.10), 0.5),           # 1 banda amarilla: carga explosiva
     material("tow_metal", (0.62, 0.62, 0.60), 0.38, 0.75),   # 2 aluminio (sección electrónica)
     material("tow_motor", (0.71, 0.70, 0.58), 0.6),          # 3 motor de vuelo, crema
     material("tow_dark", (0.09, 0.09, 0.09), 0.7),           # 4 cola, ranuras, toberas
     material("tow_wing", (0.80, 0.80, 0.76), 0.45, 0.2),     # 5 alas y aletas
     material("tow_beacon", (1.0, 0.30, 0.16), 0.3, 0.0, 2.0),  # 6 baliza
     material("tow_brown", (0.35, 0.20, 0.10), 0.55)]         # 7 banda marrón: motor cohete


def link(name, bm, parent=None, origin=Vector()):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for m in M:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.location = origin
    if parent:
        o.parent = parent
    return o


def lathe(bm, profile, seg=SEG, axis_offset=(0.0, 0.0)):
    """Cuerpo de revolución sobre Y (adelante +Y de Blender = −Z de Godot). profile: (y, radio, material)."""
    rings = []
    for y, r, _ in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((axis_offset[0], y, axis_offset[1]))])
        else:
            rings.append([bm.verts.new((axis_offset[0] + r * math.cos(math.tau * k / seg), y, axis_offset[1] + r * math.sin(math.tau * k / seg)))
                          for k in range(seg)])
    for a, b, (_, _, mat) in zip(rings, rings[1:], profile[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            vs = [a[k % len(a)], a[j % len(a)], b[j % len(b)], b[k % len(b)]]
            vs = list(dict.fromkeys(vs))
            if len(vs) >= 3:
                f = bm.faces.new(vs)
                f.material_index = mat
                f.smooth = True


def box(bm, center, size, mat, basis=Matrix.Identity(3)):
    res = bmesh.ops.create_cube(bm, size=1.0)
    for v in res["verts"]:
        v.co = basis @ Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(center)
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mat


H = L * 0.5
bm = bmesh.new()
lathe(bm, [
    (H, 0.0, 4), (H, 0.030, 4), (H - 0.004, 0.044, 0),                      # nariz chata con la boca de la sonda
    (H - 0.030, 0.070, 0), (H - 0.045, R, 0),
    (H - 0.075, R, 0), (H - 0.075, R + 0.0006, 1), (H - 0.100, R + 0.0006, 1), (H - 0.100, R, 0),   # banda amarilla
    (H - 0.330, R, 0),
    (H - 0.334, R - 0.004, 4), (H - 0.340, R - 0.004, 4), (H - 0.344, R, 2),   # junta
    (H - 0.470, R, 2), (H - 0.474, R - 0.003, 4), (H - 0.480, R - 0.003, 4), (H - 0.484, R, 3),
    (H - 0.560, R, 3), (H - 0.560, R + 0.0006, 7), (H - 0.580, R + 0.0006, 7), (H - 0.580, R, 3),   # banda marrón
    (H - 0.860, R, 3),
    (H - 0.864, R - 0.004, 4), (H - 0.872, R - 0.004, 4), (H - 0.876, R, 2),
    (H - 1.060, R, 2), (H - 1.064, R - 0.002, 4),
    (-H + 0.010, R - 0.002, 4), (-H, R - 0.010, 4),
    (-H + 0.035, R - 0.018, 4), (-H + 0.035, 0.0, 4)])                       # culata hueca: por ahí salen los cables
# Ranuras donde duermen las alas (X) y las aletas (+), y pernos.
for k in range(4):
    for base, y, length in ((math.pi / 4, H - 0.600, 0.190), (0.0, H - 0.965, 0.120)):
        a = base + k * math.pi / 2
        rot = Matrix.Rotation(-a, 3, 'Y')
        box(bm, rot @ Vector((R - 0.0005, y, 0)), (0.004, length, 0.007), 4, rot)
for y in (H - 0.360, H - 0.455, H - 0.500, H - 0.845, H - 0.892):
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        rot = Matrix.Rotation(-a, 3, 'Y')
        box(bm, rot @ Vector((R, y, 0)), (0.002, 0.007, 0.007), 4, rot)
# Dos toberas laterales (los gases no tocan los cables ni las aletas): bultos inclinados 30° hacia atrás.
for side in (-1, 1):
    n = bmesh.new()
    lathe(n, [(0.030, 0.020, 2), (0.0, 0.024, 2), (-0.034, 0.024, 2), (-0.034, 0.018, 4), (-0.010, 0.008, 4), (-0.010, 0.0, 4)], 14)
    turn = Matrix.Rotation(side * math.radians(30.0), 4, 'Z')
    n.transform(Matrix.Translation((side * (R - 0.006), H - 0.800, -0.012)) @ turn)
    tmp = bpy.data.meshes.new("t")
    n.to_mesh(tmp)
    n.free()
    bm.from_mesh(tmp)
# Bobinas de los dos cables y balizas en la culata.
for x in (-0.030, 0.030):
    lathe(bm, [(-H + 0.036, 0.022, 2), (-H + 0.012, 0.022, 2), (-H + 0.012, 0.006, 4), (-H + 0.020, 0.0, 4)], 16, (x, -0.022))
lathe(bm, [(-H + 0.036, 0.015, 2), (-H + 0.004, 0.015, 2), (-H + 0.002, 0.012, 6), (-H, 0.0, 6)], 14, (0.028, 0.030))
lathe(bm, [(-H + 0.036, 0.015, 2), (-H + 0.004, 0.015, 2), (-H + 0.002, 0.012, 4), (-H + 0.004, 0.0, 4)], 14, (-0.028, 0.030))
body = link("Body", bm)

bm = bmesh.new()   # sonda: en reposo del archivo está FUERA; guardada = +0,37 m hacia atrás
lathe(bm, [(0.0, 0.021, 2), (0.200, 0.021, 2), (0.200, 0.016, 2), (0.330, 0.016, 2), (0.335, 0.021, 0), (0.365, 0.021, 0), (0.372, 0.012, 4), (0.372, 0.0, 4)], 16)
link("Probe", bm, body, Vector((0, H - 0.004, 0)))


def blade(name, angle, y, span, chord_root, chord_tip, sweep, fold):
    """Ala con la bisagra en el origen; se extiende hacia +Z local y pliega girando sobre X local."""
    reach = span * 0.5 - R + 0.004
    bm = bmesh.new()
    t0, t1 = 0.0035, 0.0015
    outline = [(0.0 - chord_root / 2, 0.0, t0), (chord_root / 2, 0.0, t0), (sweep + chord_tip / 2, reach, t1), (sweep - chord_tip / 2, reach, t1)]
    rings = []
    for y0, z0, t in outline:
        rings.append((bm.verts.new((t, y0, z0)), bm.verts.new((-t, y0, z0))))
    # Filo: borde de ataque afinado con un vértice más adentro.
    for s in (0, 1):
        f = bm.faces.new([r[s] for r in (rings if s == 0 else reversed(rings))])
        f.material_index = 5
    for a in range(4):
        b = (a + 1) % 4
        f = bm.faces.new([rings[a][0], rings[a][1], rings[b][1], rings[b][0]])
        f.material_index = 5 if a else 4
    o = link(name, bm, body)
    # Radial: el +Z local apunta hacia afuera a `angle` alrededor de Y.
    o.matrix_local = Matrix.Rotation(angle, 4, 'Y') @ Matrix.Translation((0, y, R - 0.004))
    return o


for k in range(4):
    blade(f"Wing_{k+1}", math.pi / 4 + k * math.pi / 2, H - 0.690, WING_SPAN, 0.075, 0.048, -0.030, 0)
    blade(f"Fin_{k+1}", k * math.pi / 2, H - 1.010, FIN_SPAN, 0.062, 0.050, -0.012, 0)

tris = sum(len(p.vertices) - 2 for o in bpy.data.objects for p in o.data.polygons)
os.makedirs(OUT, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "tow_bgm71e.glb"), export_format='GLB', export_apply=False, export_yup=True)
print("[JUG-286] triángulos:", tris)

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if args:
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x, sc.render.resolution_y = 1100, 420
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.5, 0.58, 1)
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", 'SUN'))
    sun.data.energy = 3.5
    sun.rotation_euler = (0.7, 0.3, 0.5)
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 70
    for i, d in enumerate(((2.9, 0.4, 0.6), (1.1, -1.6, 0.55), (1.0, 1.9, 0.45))):
        v = Vector(d)
        cam.location = v + Vector((0, 0.1, 0))
        cam.rotation_euler = (-v).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(args[0], f"misil{i}.png")
        bpy.ops.render.render(write_still=True)
