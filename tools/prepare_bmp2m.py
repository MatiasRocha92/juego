"""JUG-295 / D564: prepara el BMP-2M (modelo del usuario, rran81, Sketchfab Standard) para Godot.

Uso (desde la raíz del proyecto):
  blender --background --factory-startup --python-exit-code 1 --python tools/prepare_bmp2m.py

Lee SOLO `assets/vehicles/red/bmp2/` (el original no se toca) y escribe en `assets/vehicles/red/bmp_2m/`:
  bmp_2m.glb       Hull, Turret, Gun, GunBarrel, MissileLauncher con sus tapas, GrenadeLauncher, ruedas, puertas e Interior.
  track_link.glb   un eslabón de la oruga (nuevo).
  measures.json    medidas de la malla (tools/make_bmp2m_rig.py arma con ellas el rig.json).

El original (importado en Blender) tiene el frente en +X y la izquierda en +Y. En el juego (sistema de Blender) el frente
va en +Y; el exportador lo deja en -Z de Godot: godot = (x, z, -y).
"""
import json
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "assets", "vehicles", "red", "bmp2", "scene.gltf")
OUT = os.path.join(ROOT, "assets", "vehicles", "red", "bmp_2m")
SCALE = 1.02                      # 6,61 m del modelo a 6,74 m reales
GROW = 1.06                       # JUG-296: un poco más grande que el real, para que no quede chico al lado de los soldados
CENTER = Vector((0.655, 0.016))   # centro del casco en el original
LINK_THICKNESS = 0.045
LINK_PITCH = 0.14
LINK_WIDTH = 0.31

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
TO_GAME = Matrix.Scale(SCALE, 4) @ Matrix.Rotation(math.pi / 2, 4, "Z") @ Matrix.Translation((-CENTER.x, -CENTER.y, 0.0))


def group_name(o):
    chain = []
    while o is not None:
        chain.append(o.name)
        o = o.parent
    return chain


def pivot_of(name):
    o = [q for q in bpy.data.objects if q.name.startswith(name)][0]
    return TO_GAME @ o.matrix_world.translation


# Pivotes del autor (antes de borrar los nodos).
TURRET, GUN = pivot_of("Tourelle_01_"), pivot_of("Axe_Canon_01_")
LAUNCHER, GRENADES = pivot_of("Axe_Canon_02_"), pivot_of("Axe_Canon_03_")

bm = bmesh.new()
bm.loops.layers.uv.new("UVMap")
tag = bm.faces.layers.int.new("group")
NAMES = ["Hull", "Turret", "Gun", "GunBarrel", "MissileLauncher", "GrenadeLauncher", "Door_L", "Door_R", "Interior",
         "Sprocket_L", "Sprocket_R", "Idler_L", "Idler_R"] \
    + ["TubeCap_%d" % (i + 1) for i in range(4)] + ["RoadWheel_%s%d" % (s, i + 1) for s in "LR" for i in range(6)] \
    + ["ReturnRoller_%s%d" % (s, i + 1) for s in "LR" for i in range(3)]
CODE = {n: i for i, n in enumerate(NAMES)}
material = bpy.data.materials["BMP2M"]


def target_of(o):
    chain = group_name(o)
    text = " ".join(chain)
    for letter, side in (("D", "R"), ("G", "L")):
        for k in range(1, 9):
            if any(n.startswith("Roue_%s%d_" % (letter, k)) for n in chain):
                return "Sprocket_" + side if k == 1 else ("Idler_" + side if k == 8 else "RoadWheel_%s%d" % (side, k - 1))
    if "Canon_01_30" in chain:
        return "GunBarrel"
    if "Axe_Canon_01_" in text:
        return "Gun"
    if "Axe_Canon_02_" in text:
        return "MissileLauncher"
    if "Axe_Canon_03_" in text:
        return "GrenadeLauncher"
    return "Turret" if "Tourelle_01_" in text else "Hull"


for o in [q for q in bpy.data.objects if q.type == "MESH"]:
    if o.data.materials[0] != material:
        continue                                     # las dos orugas horneadas: el juego arma la suya con eslabones
    piece = bmesh.new()
    piece.from_mesh(o.data)
    piece.transform(TO_GAME @ o.matrix_world)
    uv = piece.loops.layers.uv.active
    code = CODE[target_of(o)]
    made = {v: bm.verts.new(v.co) for v in piece.verts}
    for f in piece.faces:
        try:
            g = bm.faces.new([made[v] for v in f.verts])
        except ValueError:
            continue
        g[tag] = code
        g.smooth = f.smooth
        for a, b in zip(g.loops, f.loops):
            a[bm.loops.layers.uv.active].uv = b[uv].uv
    piece.free()
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=8e-5)
bm.normal_update()


def islands():
    seen, out = set(), []
    for start in bm.faces:
        if start in seen:
            continue
        stack, group = [start], []
        seen.add(start)
        while stack:
            f = stack.pop()
            group.append(f)
            for v in f.verts:
                for other in v.link_faces:
                    if other not in seen and other[tag] == start[tag]:
                        seen.add(other)
                        stack.append(other)
        out.append(group)
    return out


def bounds(ps):
    return Vector([min(p[i] for p in ps) for i in range(3)]), Vector([max(p[i] for p in ps) for i in range(3)])


def verts_of(faces):
    return [v.co.copy() for v in {v for f in faces for v in f.verts}]


# --- Piezas sueltas del casco, la torreta y los lanzadores ----------------------------------------
measures = {"wheels": {}, "doors": {}, "smoke_tubes": [], "missile_tubes": [], "triangles": {}}


def godot(p):
    return [round(p[0], 4), round(p[2], 4), round(-p[1], 4)]


caps, tubes, hinge = [], [], {}
for g in islands():
    ps = verts_of(g)
    lo, hi = bounds(ps)
    c = (lo + hi) / 2
    side = "L" if c.x < 0 else "R"
    code = g[0][tag]
    name = None
    if code == CODE["Hull"]:
        rear = -lo.y / SCALE > 3.10                              # contra el portón
        inside = 0.02 < min(abs(lo.x), abs(hi.x)) and max(abs(lo.x), abs(hi.x)) < 0.93 * SCALE
        if rear and inside and lo.z > 0.55 and hi.z < 1.56 and -hi.y / SCALE > 2.9:
            name = "Door_" + side
        # Brazos de las bisagras que van con la hoja.
        elif len(g) in (54, 30) and lo.y < -3.0 and abs(c.x) > 0.85 and abs(c.x) < 1.0 and lo.z > 0.6:
            name = "Door_" + side
        elif len(g) == 60 and abs(c.x) > 1.1 and lo.z > 0.8 and hi.z < 1.1:
            name = "ReturnRoller_%s%d" % (side, 1 + sum(1 for y in (1.0, -0.5) if c.y < y))
        elif max(abs(lo.x), abs(hi.x)) < 1.0 and lo.y > -3.05 and hi.y < 1.8 and lo.z > 0.45 and hi.z < 1.62 and len(g) < 120 \
                and abs((hi - lo).z) > 0.02 and not lo.z > 1.5:
            name = "Interior"
        if len(g) in (12, 22) and abs(c.x) > 0.93 and lo.y < -3.0 and abs(c.x) < 1.02:
            if len(g) == 12 and 1.18 < lo.z < 1.2:
                hinge.setdefault(side, {})["up"] = c
            if len(g) == 22 and 0.70 < lo.z < 0.74 and hi.z < 0.8:
                hinge.setdefault(side, {})["low"] = c
    elif code == CODE["MissileLauncher"]:
        if len(g) == 36:
            caps.append((g, c))
        elif len(g) == 80:
            tubes.append((lo, hi, c))
    elif code == CODE["Turret"] and len(g) == 54 and c.y > -0.3:
        mean = sum(ps, Vector()) / len(ps)
        _, _, axes = np.linalg.svd(np.array([p - mean for p in ps]))
        axis = Vector(axes[0])
        axis = axis if axis.y > 0 else -axis
        tip = max((p - mean).dot(axis) for p in ps)
        mouth = mean + axis * tip
        measures["smoke_tubes"].append({"origin": godot(mouth), "azimuth_deg": round(math.degrees(math.atan2(-axis.x, axis.y)), 1),
                                        "elevation_deg": round(math.degrees(math.asin(axis.z)), 1), "side": "left" if c.x < 0 else "right"})
    if name:
        for f in g:
            f[tag] = CODE[name]
if len(tubes) != 4 or len(caps) != 8 or len(hinge) != 2:
    raise SystemExit("lanzador o bisagras: %d tubos, %d tapas, %s" % (len(tubes), len(caps), hinge))
# De a uno por lado, primero los de afuera.
tubes.sort(key=lambda t: (-round(abs(t[2].x), 1), t[2].x))
for i, (lo, hi, c) in enumerate(tubes):
    measures["missile_tubes"].append([round((c - LAUNCHER)[k], 4) if k == 0 else (round((c - LAUNCHER)[2], 4) if k == 1 else round(-(c - LAUNCHER)[1], 4)) for k in range(3)])
    for g, cap in caps:
        if abs(cap.x - c.x) < 0.05:
            for f in g:
                f[tag] = CODE["TubeCap_%d" % (i + 1)]

# --- Textura: el original es muy oscuro (pensado para un visor con mucha luz) -----------------------
for image in bpy.data.images:
    if image.name.startswith("BMP2M_baseColor"):
        px = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
        image.pixels.foreach_get(px)
        px = px.reshape(-1, 4)
        px[:, :3] = np.clip(1.0 - (1.0 - np.clip(px[:, :3], 0, 1)) ** 1.55, 0, 1)
        image.pixels.foreach_set(px.ravel())
        image.update()
        image.pack()
    elif image.name.startswith("BMP2M"):
        image.scale(1024, 1024)
        if "metallicRoughness" in image.name:
            # Pintura militar mate: el original brilla como barnizado con el sol bajo.
            px = np.empty(1024 * 1024 * 4, dtype=np.float32)
            image.pixels.foreach_get(px)
            px = px.reshape(-1, 4)
            print("[JUG-295] rugosidad media %.2f, metal medio %.2f" % (px[:, 1].mean(), px[:, 2].mean()))
            px[:, 1] = 0.58 + 0.4 * px[:, 1]
            px[:, 2] *= 0.35
            image.pixels.foreach_set(px.ravel())
            image.update()
        image.pack()
nodes = material.node_tree.nodes
bsdf = [n for n in nodes if n.type == "BSDF_PRINCIPLED"][0]
for socket in ("Specular IOR Level", "Specular Tint"):
    for link in list(bsdf.inputs[socket].links):
        material.node_tree.links.remove(link)
material.name = "bmp_2m"
material.use_backface_culling = False

# --- Nodos ------------------------------------------------------------------------------------------
objects, world = {}, {}


def points(name):
    return [v.co.copy() for v in {v for f in bm.faces if f[tag] == CODE[name] for v in f.verts}]


def make(name, pivot, parent=None, at=None):
    """Objeto con las caras de `name` y el origen en `pivot`; en el juego queda en `at` (por defecto, ahí mismo)."""
    copy = bm.copy()
    layer = copy.faces.layers.int["group"]
    bmesh.ops.delete(copy, geom=[f for f in copy.faces if f[layer] != CODE[name]], context="FACES")
    if not copy.faces:
        raise SystemExit("sin caras: " + name)
    bmesh.ops.translate(copy, verts=copy.verts, vec=-Vector(pivot))
    copy.faces.layers.int.remove(copy.faces.layers.int["group"])
    for f in copy.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new(name)
    copy.to_mesh(mesh)
    copy.free()
    mesh.materials.append(material)
    mesh.set_sharp_from_angle(angle=math.radians(40))
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    world[name] = Vector(at if at is not None else pivot)
    o.parent = objects.get(parent)
    o.location = world[name] - (world[parent] if parent else Vector())
    mesh.calc_loop_triangles()
    measures["triangles"][name] = len(mesh.loop_triangles)
    objects[name] = o
    return o


make("Hull", (0, 0, 0))
make("Interior", (0, 0, 0), "Hull")
make("Turret", TURRET, "Hull")
barrel = points("GunBarrel")
lo, hi = bounds(barrel)
bore = Vector(((lo.x + hi.x) / 2, GUN.y, (lo.z + hi.z) / 2))        # el muñón, sobre el eje del caño
make("Gun", bore, "Turret")
make("GunBarrel", bore, "Gun")
make("MissileLauncher", LAUNCHER, "Turret")
for i in range(4):
    make("TubeCap_%d" % (i + 1), LAUNCHER, "MissileLauncher")
make("GrenadeLauncher", GRENADES, "Turret")
measures.update(turret_pivot=godot(TURRET), gun_pivot=godot(bore), launcher_pivot=godot(LAUNCHER), grenade_pivot=godot(GRENADES),
                muzzle=godot((bore.x, hi.y, bore.z)))
lo, hi = bounds(points("GrenadeLauncher"))
measures["grenade_muzzle"] = godot((GRENADES.x, hi.y, GRENADES.z))
for side, s in (("L", -1), ("R", 1)):
    up, low = hinge[side]["up"], hinge[side]["low"]
    lo, hi = bounds(points("Door_" + side))
    axis = (Vector(godot(up)) - Vector(godot(low))).normalized()
    measures["doors"]["Door_" + side] = {"pivot": godot((up + low) / 2), "axis": [round(v, 5) for v in axis], "box_min": godot((lo.x, hi.y, lo.z)), "box_max": godot((hi.x, lo.y, hi.z))}
    make("Door_" + side, (up + low) / 2, "Hull")
    names = ["Sprocket_" + side] + ["RoadWheel_%s%d" % (side, i + 1) for i in range(6)] + ["Idler_" + side] + ["ReturnRoller_%s%d" % (side, i + 1) for i in range(3)]
    for name in names:
        lo, hi = bounds(points(name))
        c = (lo + hi) / 2
        make(name, c, "Hull")
        measures["wheels"][name] = {"center": godot(c), "radius": round((hi.z - lo.z) / 2, 4), "width": round(hi.x - lo.x, 4)}
lo, hi = bounds(points("Hull"))
measures["hull_min"], measures["hull_max"] = godot((lo.x, hi.y, lo.z)), godot((hi.x, lo.y, hi.z))
lo, hi = bounds(points("Turret"))
measures["turret_min"], measures["turret_max"] = godot((lo.x, hi.y, lo.z)), godot((hi.x, lo.y, hi.z))

os.makedirs(OUT, exist_ok=True)


def export(path, chosen, fmt="JPEG"):
    bpy.ops.object.select_all(action="DESELECT")
    for o in chosen:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                              export_animations=False, export_extras=False, export_image_format=fmt, export_image_quality=88)


for o in objects.values():
    o.data.transform(Matrix.Scale(GROW, 4))
    o.location *= GROW
export(os.path.join(OUT, "bmp_2m.glb"), list(objects.values()))


# --- Eslabón (nuevo) ---------------------------------------------------------------------------------
def plain(name, color, roughness, metallic):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree.nodes["Principled BSDF"]
    n.inputs["Base Color"].default_value = (*color, 1)
    n.inputs["Roughness"].default_value = roughness
    n.inputs["Metallic"].default_value = metallic
    return m


link = bmesh.new()


def box(x0, x1, y0, y1, z0, z1, index, top=1.0):
    made = bmesh.ops.create_cube(link, size=1.0)["verts"]
    for v in made:
        k = top if v.co.z > 0 else 1.0
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        v.co = Vector((cx + (x1 - x0) * v.co.x * k, cy + (y1 - y0) * v.co.y * k, z0 if v.co.z < 0 else z1))
    for f in {f for v in made for f in v.link_faces}:
        f.material_index = index


W, P, H = LINK_WIDTH / 2, LINK_PITCH / 2, LINK_THICKNESS / 2
box(-W, W, -P + 0.012, P - 0.012, -0.006, 0.010, 0)                       # zapata
for y in (-P + 0.026, 0.0, P - 0.026):
    box(-W + 0.004, W - 0.004, y - 0.008, y + 0.008, -H, -0.004, 1, 1.35)  # garras que muerden el suelo
for x0, x1 in ((-W, -W + 0.075), (-0.045, 0.045), (W - 0.075, W)):
    box(x0, x1, -P - 0.004, -P + 0.022, -0.012, 0.014, 1)                  # charnelas con su pasador
for x0, x1 in ((-W + 0.078, -0.048), (0.048, W - 0.078)):
    box(x0, x1, P - 0.022, P + 0.004, -0.012, 0.014, 1)
box(-0.022, 0.022, -0.034, 0.034, 0.008, 0.075, 1, 0.55)                   # diente guía
for s in (-1, 1):
    box(s * 0.09 - 0.045, s * 0.09 + 0.045, -0.04, 0.04, 0.008, H, 1)      # pista de las ruedas
bmesh.ops.recalc_face_normals(link, faces=link.faces)
mesh = bpy.data.meshes.new("TrackLink")
link.to_mesh(mesh)
mesh.materials.append(plain("bmp_link", (0.045, 0.040, 0.035), 0.62, 0.55))
mesh.materials.append(plain("bmp_link_worn", (0.13, 0.12, 0.11), 0.42, 0.8))
o = bpy.data.objects.new("TrackLink", mesh)
bpy.context.scene.collection.objects.link(o)
mesh.transform(Matrix.Scale(GROW, 4))
export(os.path.join(OUT, "track_link.glb"), [o])
# Las medidas quedan sin agrandar: tools/make_bmp2m_rig.py agranda todo junto al final.
measures["grow"] = GROW
measures["track"] = {"pitch": LINK_PITCH, "width": LINK_WIDTH, "thickness": LINK_THICKNESS}
with open(os.path.join(OUT, "measures.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(measures, f, indent=1, ensure_ascii=False)
print("MEDIDAS", json.dumps(measures))
