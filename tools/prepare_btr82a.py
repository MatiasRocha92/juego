"""JUG-292 / D558: prepara el BTR-82A (Sketchfab, «russian btr» de mamont nikita, CC BY 4.0) para Godot.

Uso (desde la raíz del proyecto):
  blender --background --factory-startup --python-exit-code 1 --python tools/prepare_btr82a.py

Lee SOLO `assets/vehicles/red/russian_btr.glb` (el original no se toca) y escribe en `assets/vehicles/red/btr_82a/`:
  btr_82a.glb      Hull, Turret, Gun, GunBarrel, ocho ruedas, cuatro hojas de puerta e interior como nodos propios.
  case_30mm.glb    vaina de 30 x 165 mm (nueva).
  measures.json    medidas sacadas de la malla (tools/make_btr82a_rig.py arma con ellas el rig.json).

El original (importado en Blender) tiene el frente en -Y y está agrandado 2,33 veces. En el juego (sistema de Blender) el
frente va en +Y; el exportador lo deja en -Z de Godot: godot = (-x, z + DZ, y) del original.
"""
import json
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "assets", "vehicles", "red", "russian_btr.glb")
OUT = os.path.join(ROOT, "assets", "vehicles", "red", "btr_82a")
SCALE = 1.0 / 2.33
# En el sistema del juego (X derecha, Y adelante, Z arriba), antes de subir DZ.
RING = Vector((0.0, 0.927, 1.953))
TRUNNION = Vector((0.0, 0.4655, 2.497))
AXLES = [2.18, 0.73, -0.98, -2.41]
# Hueco de la puerta: a lo largo (y) y alto (z); la arista ancha del casco (z 1,37) separa las dos hojas.
DOOR_Y = (-0.47, 0.145)
DOOR_Z = (0.74, 1.37, 1.765)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
source = [o for o in bpy.data.objects if o.type == "MESH" and o.data.materials[0].name == "material"][0]
material = source.data.materials[0]
# Las normales guardadas del original no sirven (caras dadas vuelta): se rehacen.
for name in ("custom_normal", "sharp_edge", "sharp_face"):
    if name in source.data.attributes:
        source.data.attributes.remove(source.data.attributes[name])
bm = bmesh.new()
bm.from_mesh(source.data)
bm.transform(Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(SCALE, 4) @ source.matrix_world)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)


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
            for e in f.edges:
                for other in e.link_faces:
                    if other not in seen:
                        seen.add(other)
                        stack.append(other)
        out.append(group)
    return out


def bounds(faces):
    vs = [v.co for f in faces for v in f.verts]
    return Vector([min(v[i] for v in vs) for i in range(3)]), Vector([max(v[i] for v in vs) for i in range(3)])


# El rompeolas del costado izquierdo no existe en el original: se copia el derecho... que en el juego es el de x negativa.
strips = [g for g in islands() if len(g) in (8, 27) and bounds(g)[0].z > 1.2 and bounds(g)[1].z < 1.45 and abs(bounds(g)[0].x) > 1.4]
if len(strips) != 3:
    raise SystemExit("rompeolas: %d piezas" % len(strips))
for g in strips:
    made = bmesh.ops.duplicate(bm, geom=list({x for f in g for x in (f, *f.edges, *f.verts)}))["geom"]
    for v in made:
        if isinstance(v, bmesh.types.BMVert):
            v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=[f for f in made if isinstance(f, bmesh.types.BMFace)])

tag = bm.faces.layers.int.new("group")
fine = bm.faces.layers.int.new("fine")
NAMES = ["Hull", "Turret", "Gun", "GunBarrel"] + ["Wheel_%s%d" % (s, i + 1) for s in "LR" for i in range(4)] + \
    ["DoorUpper_L", "DoorLower_L", "DoorUpper_R", "DoorLower_R"] + ["Tire_%s%d" % (s, i + 1) for s in "LR" for i in range(4)]
CODE = {n: i for i, n in enumerate(NAMES)}


def group_of(faces):
    lo, hi = bounds(faces)
    c = (lo + hi) / 2
    side = "L" if c.x < 0 else "R"
    inner = min(abs(lo.x), abs(hi.x)) if lo.x * hi.x > 0 else 0.0
    if inner > 0.9 and hi.z < 1.2:
        for i, y in enumerate(AXLES):
            if lo.y > y - 0.63 and hi.y < y + 0.63 and abs(c.y - y) < 0.12 and abs(c.z - 0.57) < 0.12:
                # La goma y la llanta son piezas sueltas: la goma se pincha, se rompe y se sale (JUG-293).
                return "%s_%s%d" % ("Tire" if hi.z - lo.z > 0.9 else "Wheel", side, i + 1)
    if inner > 1.0 and lo.y > -0.52 and hi.y < 0.21 and lo.z > 1.35 and hi.z < 1.81:
        return "DoorUpper_" + side
    if inner > 1.0 and lo.y > -0.5 and hi.y < 0.2 and lo.z > 0.9 and hi.z < 1.35:
        return "DoorLower_" + side
    roof_scope = inner > 0.6 and hi.y < 0.42
    if lo.z > 1.95 and lo.y > 0.0 and hi.y < 1.67 and max(abs(lo.x), abs(hi.x)) < 0.8 and not roof_scope:
        if hi.y > 3.0:
            return "GunBarrel"
        pod = lo.x > 0.4 and lo.z > 2.36                       # ametralladora coaxial (a la derecha)
        middle = abs(c.x + 0.05) < 0.2 and lo.z > 2.34 and lo.y < 0.85 and max(abs(lo.x), abs(hi.x)) < 0.235
        rear = lo.z > 2.5 and hi.y < 0.25
        return "Gun" if pod or middle or rear or lo.z > 2.6 else "Turret"
    if lo.z > 2.3 and hi.y > 3.0:
        return "GunBarrel"
    return "Hull"


hull_faces = None
for g in islands():
    name = group_of(g)
    lo, hi = bounds(g)
    if (hi - lo).y > 7:
        hull_faces = g
    for f in g:
        f[tag] = CODE[name]
        # Piezas con más detalle del que se ve desde la cámara: se aligeran.
        f[fine] = 2 if name[:4] in ("Whee", "Tire") else (1 if len(g) >= 100 and (hi - lo).y < 7 and len(g) != 318 else 0)

# --- Hueco de las puertas -------------------------------------------------------------------
y0, y1 = DOOR_Y
z0, z1, z2 = DOOR_Z
for s, letter in ((-1, "L"), (1, "R")):
    def wall(f, upper):
        c = f.calc_center_median()
        return f.is_valid and f[tag] == CODE["Hull"] and c.x * s > 0.85 and f.normal.x * s > 0.75 and (f.normal.z > 0.5 if upper else f.normal.z < -0.5)
    for upper, low, high in ((True, z1, z2), (False, z0, z1)):
        for co, no in (((0, y0, 0), (0, 1, 0)), ((0, y1, 0), (0, 1, 0)), ((0, 0, low), (0, 0, 1)), ((0, 0, high), (0, 0, 1))):
            faces = [f for f in bm.faces if wall(f, upper) and f.calc_center_median().y > -1.7 and f.calc_center_median().y < 1.7]
            geom = list({x for f in faces for x in (f, *f.edges, *f.verts)})
            bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, dist=1e-4)
        inside = [f for f in bm.faces if wall(f, upper) and y0 < f.calc_center_median().y < y1 and low < f.calc_center_median().z < high]
        if not inside:
            raise SystemExit("no hay chapa en la puerta %s" % letter)
        rim = {e for f in inside for e in f.edges if sum(1 for k in e.link_faces if k in inside) == 1}
        if upper:
            bmesh.ops.delete(bm, geom=inside, context="FACES_ONLY")
        else:
            # La hoja de abajo es la misma chapa del casco, con espesor.
            split = bmesh.ops.split(bm, geom=inside)["geom"]
            plate = [f for f in split if isinstance(f, bmesh.types.BMFace)]
            for f in plate:
                f[tag] = CODE["DoorLower_" + letter]
            back = bmesh.ops.duplicate(bm, geom=list({x for f in plate for x in (f, *f.edges, *f.verts)}))["geom"]
            for v in back:
                if isinstance(v, bmesh.types.BMVert):
                    v.co += Vector((-s * 0.84, 0, 0.54)) * 0.035
            bmesh.ops.reverse_faces(bm, faces=[f for f in back if isinstance(f, bmesh.types.BMFace)])
            edge_a = [e for f in plate for e in f.edges if len(e.link_faces) == 1]
            edge_b = [e for f in back if isinstance(f, bmesh.types.BMFace) for e in f.edges if len(e.link_faces) == 1]
            bmesh.ops.bridge_loops(bm, edges=list(set(edge_a + edge_b)))
            for f in bm.faces:
                if f[tag] == CODE["Hull"] and f.calc_center_median().x * s > 0.85 and all(any(v in q.verts for q in plate) for v in list(f.verts)[:1]):
                    f[tag] = CODE["DoorLower_" + letter]
        # Marco: el borde del hueco entra 5 cm (menos la arista que comparten las dos hojas).
        rim = [e for e in rim if e.is_valid and e.link_faces and not all(abs(v.co.z - z1) < 1e-3 for v in e.verts)
               and any(f[tag] == CODE["Hull"] for f in e.link_faces)]
        made = bmesh.ops.extrude_edge_only(bm, edges=rim)["geom"]
        for v in made:
            if isinstance(v, bmesh.types.BMVert):
                v.co.x -= s * 0.05

# --- Textura ---------------------------------------------------------------------------------
# La del original es casi negra (pensada para un visor con mucha luz): se aclara y se lleva al verde oliva.
image = [i for i in bpy.data.images if i.size[0] >= 512][0]
px = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
image.pixels.foreach_get(px)
px = px.reshape(-1, 4)
rgb = 1.0 - (1.0 - np.clip(px[:, :3], 0, 1)) ** 4.2
rgb *= np.array([1.10, 1.03, 0.80], dtype=np.float32)
# Las cubiertas del original son bordó oscuro: gris de goma con algo de tierra.
red = (px[:, 0] > px[:, 1] * 1.25) & (px[:, 0] < 0.2)
rgb[red] = rgb[red].mean(axis=1, keepdims=True) * np.array([1.75, 1.60, 1.38], dtype=np.float32)
px[:, :3] = np.clip(rgb * 0.92 + 0.012, 0, 1)
image.pixels.foreach_set(px.ravel())
image.update()
image.pack()
image.name = "btr_82a"
bsdf = material.node_tree.nodes["Principled BSDF"]
bsdf.inputs["Roughness"].default_value = 0.8
if "Specular IOR Level" in bsdf.inputs:
    bsdf.inputs["Specular IOR Level"].default_value = 0.35
material.name = "btr_82a"

# --- Nodos -----------------------------------------------------------------------------------
DZ = -min(v.co.z for f in bm.faces if f[tag] == CODE["Tire_L2"] for v in f.verts)
measures = {"triangles": {}, "wheels": {}, "doors": {}, "smoke_tubes": []}


def godot(p):
    return [round(p[0], 4), round(p[2] + DZ, 4), round(-p[1], 4)]


def points(name):
    return [v.co.copy() for f in bm.faces if f[tag] == CODE[name] for v in f.verts]


def box_of(ps):
    a, b = godot([min(p[i] for p in ps) for i in range(3)]), godot([max(p[i] for p in ps) for i in range(3)])
    return [min(a[i], b[i]) for i in range(3)], [max(a[i], b[i]) for i in range(3)]


for g in islands():
    lo, hi = bounds(g)
    if len(g) == 240 and lo.z > 2.3 and g[0][tag] == CODE["Turret"]:
        ps = [v.co for f in g for v in f.verts]
        front = max(p.y + p.z for p in ps)
        lip = [p for p in ps if p.y + p.z > front - 0.05]
        measures["smoke_tubes"].append(godot(sum(lip, Vector()) / len(lip)))
    if len(g) == 357:
        measures["coax_muzzle"] = godot(((lo.x + hi.x) / 2, hi.y, (lo.z + hi.z) / 2))
    if len(g) == 368:
        measures["antenna"] = box_of([v.co for f in g for v in f.verts])
measures["hull_min"], measures["hull_max"] = box_of([v.co for f in hull_faces if f.is_valid for v in f.verts])
measures["turret_min"], measures["turret_max"] = box_of(points("Turret") + points("Gun"))
measures["muzzle"] = godot((TRUNNION.x, max(p.y for p in points("GunBarrel")), TRUNNION.z))
measures["turret_pivot"], measures["gun_pivot"] = godot(RING), godot(TRUNNION)

LIFT = Vector((0, 0, DZ))
world, objects = {}, {}


def make(name, pivot, parent=None, location=None):
    """Objeto con las caras de `name` y el origen en `pivot` (sistema del juego sin subir)."""
    parts = []
    for level, ratio in ((0, 1.0), (1, 0.45), (2, 0.6)):
        if not any(f[tag] == CODE[name] and f[fine] == level for f in bm.faces):
            continue
        copy = bm.copy()
        layer, level_layer = copy.faces.layers.int["group"], copy.faces.layers.int["fine"]
        bmesh.ops.delete(copy, geom=[f for f in copy.faces if f[layer] != CODE[name] or f[level_layer] != level], context="FACES")
        bmesh.ops.translate(copy, verts=copy.verts, vec=-Vector(pivot))
        copy.faces.layers.int.remove(copy.faces.layers.int["group"])
        copy.faces.layers.int.remove(copy.faces.layers.int["fine"])
        for f in copy.faces:
            f.smooth = True
        mesh = bpy.data.meshes.new(name)
        copy.to_mesh(mesh)
        copy.free()
        mesh.materials.append(material)
        o = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(o)
        if ratio < 1.0:
            m = o.modifiers.new("d", "DECIMATE")
            m.ratio = ratio
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier="d")
        o.data.set_sharp_from_angle(angle=math.radians(38))
        parts.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    world[name] = (Vector(location) if location is not None else Vector(pivot) + LIFT)
    o.parent = objects.get(parent)
    o.location = world[name] - (world[parent] if parent else Vector())
    o.data.calc_loop_triangles()
    measures["triangles"][name] = len(o.data.loop_triangles)
    objects[name] = o
    return o


make("Hull", -LIFT)
make("Turret", RING, "Hull")
make("Gun", TRUNNION, "Turret")
make("GunBarrel", TRUNNION, "Gun")
for s, letter in ((-1, "L"), (1, "R")):
    for i in range(4):
        name = "Wheel_%s%d" % (letter, i + 1)
        tire = "Tire_%s%d" % (letter, i + 1)
        ps = points(tire)
        lo = [min(p[k] for p in ps) for k in range(3)]
        hi = [max(p[k] for p in ps) for k in range(3)]
        c = Vector([(lo[k] + hi[k]) / 2 for k in range(3)])
        radius = (hi[2] - lo[2]) / 2
        make(name, c, "Hull", (c.x, c.y, radius))
        make(tire, c, name, (c.x, c.y, radius))
        rim = max(math.hypot(p.y - c.y, p.z - c.z) for p in points(name))
        measures["wheels"][name] = {"center": [round(c.x, 4), round(radius, 4), round(-c.y, 4)], "radius": round(radius, 4), "rim_radius": round(rim, 4), "width": round(hi[0] - lo[0], 4)}
    # Arriba: bisagras en el borde de adelante, a lo largo de la chapa inclinada. Abajo: en el borde de abajo.
    ps = points("DoorUpper_" + letter)
    p0, p1 = Vector((s * 1.345, y1 + 0.035, 1.365)), Vector((s * 1.045, y1 + 0.035, 1.80))
    q0, q1 = Vector((s * 0.945, y0, z0)), Vector((s * 0.945, y1, z0))
    for name, a, b in (("DoorUpper_" + letter, p0, p1), ("DoorLower_" + letter, q0, q1)):
        axis = (Vector(godot(b)) - Vector(godot(a))).normalized()
        lo, hi = box_of(points(name))
        measures["doors"][name] = {"pivot": godot((a + b) / 2), "axis": [round(v, 5) for v in axis], "box_min": lo, "box_max": hi}
        make(name, (a + b) / 2, "Hull")


# --- Interior (nuevo) --------------------------------------------------------------------------
def plain(name, color, roughness, metallic=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree.nodes["Principled BSDF"]
    n.inputs["Base Color"].default_value = (*color, 1)
    n.inputs["Roughness"].default_value = roughness
    n.inputs["Metallic"].default_value = metallic
    return m


inner = bmesh.new()


def box(x0, x1, ya, yb, za, zb, index):
    made = bmesh.ops.create_cube(inner, size=1.0)["verts"]
    for v in made:
        v.co = Vector((x0 if v.co.x < 0 else x1, ya if v.co.y < 0 else yb, za if v.co.z < 0 else zb))
    for f in {f for v in made for f in v.link_faces}:
        f.material_index = index


box(-0.86, 0.86, -1.45, 0.95, 0.70, 0.73, 1)
for y in (-1.45, 0.95):                          # mamparos: motor atrás, puesto de conducción adelante
    ring = [inner.verts.new((x, y, z)) for x, z in ((-0.88, 0.72), (0.88, 0.72), (1.25, 1.38), (0.9, 1.92), (-0.9, 1.92), (-1.25, 1.38))]
    inner.faces.new(ring).material_index = 0
for s in (-1, 1):
    x0, x1 = sorted((s * 0.02, s * 0.42))
    box(x0, x1, -1.3, 0.25, 0.84, 0.90, 2)
    x0, x1 = sorted((s * 0.02, s * 0.07))
    box(x0, x1, -1.3, 0.25, 0.90, 1.38, 2)
    for y in (-1.25, 0.18):
        box(s * 0.2 - 0.03, s * 0.2 + 0.03, y, y + 0.05, 0.73, 0.84, 0)
mesh = bpy.data.meshes.new("Interior")
inner.to_mesh(mesh)
for m in (plain("btr_interior_paint", (0.12, 0.145, 0.12), 0.75), plain("btr_interior_floor", (0.05, 0.055, 0.05), 0.9), plain("btr_interior_seat", (0.06, 0.045, 0.03), 0.6)):
    m.use_backface_culling = False
    mesh.materials.append(m)
interior = bpy.data.objects.new("Interior", mesh)
bpy.context.scene.collection.objects.link(interior)
interior.parent = objects["Hull"]

os.makedirs(OUT, exist_ok=True)


def export(path, chosen):
    bpy.ops.object.select_all(action="DESELECT")
    for o in chosen:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                              export_animations=False, export_extras=False)


export(os.path.join(OUT, "btr_82a.glb"), [o for o in bpy.data.objects if o.type == "MESH"])

# Vaina de 30 x 165 mm: cuerpo de 40 mm y boca de 31 mm, de acero lacado, a lo largo de Z de Godot.
case = bpy.data.meshes.new("Case30")
cb = bmesh.new()
rings = []
for y, r in [(-0.0825, 0.0), (-0.0825, 0.020), (0.045, 0.019), (0.060, 0.0155), (0.0825, 0.0155), (0.0825, 0.0)]:
    rings.append([cb.verts.new((0, y, 0))] if r == 0.0 else
                 [cb.verts.new((r * math.cos(k * math.tau / 10), y, r * math.sin(k * math.tau / 10))) for k in range(10)])
for r0, r1 in zip(rings, rings[1:]):
    for k in range(10):
        n = (k + 1) % 10
        if len(r0) == 1:
            cb.faces.new((r0[0], r1[k], r1[n]))
        elif len(r1) == 1:
            cb.faces.new((r0[k], r1[0], r0[n]))
        else:
            cb.faces.new((r0[k], r1[k], r1[n], r0[n]))
bmesh.ops.recalc_face_normals(cb, faces=cb.faces)
cb.to_mesh(case)
case.materials.append(plain("case_steel", (0.16, 0.17, 0.10), 0.4, 0.7))
case_object = bpy.data.objects.new("Case30", case)
bpy.context.scene.collection.objects.link(case_object)
export(os.path.join(OUT, "case_30mm.glb"), [case_object])
with open(os.path.join(OUT, "measures.json"), "w", encoding="utf-8") as f:
    json.dump(measures, f, indent=1, ensure_ascii=False)
print("MEDIDAS", json.dumps(measures))
