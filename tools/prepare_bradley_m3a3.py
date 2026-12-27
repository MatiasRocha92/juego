"""JUG-210 / D448: prepara el Bradley M3A3 «low poly» (Sketchfab, SIpriv, CC-BY-4.0) para Godot.

Uso (desde la raíz del proyecto):
  blender --background --factory-startup --python-exit-code 1 --python tools/prepare_bradley_m3a3.py
  ... -- --out <carpeta>   (escribe en otra carpeta, para revisar)

Lee SOLO `assets/vehicles/blue/low_poly_m3a3_bradley.glb` (el original no se toca) y escribe en
`assets/vehicles/blue/bradley_m3a3/`:
  bradley_m3a3.glb     casco, torreta, cañón, lanzador TOW y ruedas como nodos propios, en metros,
                       frente hacia -Z de Godot, origen en el suelo en el centro del casco; un material
                       con atlas (color, rugosidad y emisión) en lugar de 15 materiales.
  track_reference.glb  la cinta horneada del modelo (izquierda y derecha), solo como referencia.
  track_link.glb       un eslabón low poly (TrackLink) para instanciar con MultiMesh.
  rig.json             nombres, pivotes, radios, posiciones y medidas para el ingeniero.
  source/              atlas en PNG, informe del script y .blend de revisión (no lo importa Godot).

Ejes: se calcula todo en Blender (Z arriba, frente +Y) y se informa en ejes de Godot:
  godot = (blender.x, blender.z, -blender.y). Derecha del vehículo = +X, arriba = +Y, frente = -Z.
"""

import bmesh
import bpy
import json
import math
import os
import struct
import sys
import tempfile

import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "assets", "vehicles", "blue", "low_poly_m3a3_bradley.glb")
DEFAULT_OUT = os.path.join(ROOT, "assets", "vehicles", "blue", "bradley_m3a3")

REAL_LENGTH_M = 6.55        # largo real del casco del M3A3 (sin cañón)
TRACK_PITCH_M = 0.152       # paso real de la cadena T-157 del Bradley (6 pulgadas)
ATLAS_SIZE = 512
ATLAS_PAD = 2               # texels de borde repetido alrededor de cada celda (emula CLAMP_TO_EDGE)

# Piezas por el nombre del nodo vacío de Sketchfab (ver docs/tareas/JUG-210.md).
TRACK_PARENTS = {"cylinder_0": "R", "cylinder_24": "L"}
PROP_ROOTS = {"bone52_278", "bone61_298", "bone63_296"}       # misiles TOW tirados en el suelo, fuera del vehículo
TURRET_ROOT = "bone11_169"
GUN_ROOTS = {"bone28_163", "bone31_168", "bone30_166"}         # 25 mm + máscara, coaxial, chapas de la máscara
GUN_PIVOT = "bone28_163"
TOW_ROOT = "bone26_154"                                        # caja del TOW que se levanta (anim. original -90° en Z)
WHEEL_MAIN = {"bone2_11": "R", "bone10_35": "L"}               # ruedas
WHEEL_CAPS = {"bone4_22": "R", "bone12_46": "L"}               # tapas de las ruedas
ANTENNAS = {"cylinder_113", "cylinder_140"}                    # no cuentan para la altura del casco
BARREL = "cylinder_161"
CASE_EJECT_LEFT_M = 0.06    # boca de expulsión: a la izquierda del eje del tubo
CASE_EJECT_UP_M = 0.06      # y arriba, en el frente de la máscara
COAX = "cylinder_167"


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = DEFAULT_OUT
    if "--out" in argv:
        out = os.path.abspath(argv[argv.index("--out") + 1])
    return out


def read_glb_json(path):
    with open(path, "rb") as f:
        data = f.read()
    length = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + length]), data, 20 + length + 8


def ancestors(obj):
    names = []
    p = obj.parent
    while p is not None:
        names.append(p.name)
        p = p.parent
    return names


def to_godot(v):
    return [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]


def tri_count(mesh):
    return sum(len(p.vertices) - 2 for p in mesh.polygons)


# ---------------------------------------------------------------- atlas

def load_source_images(gltf, blob, bin_offset, tmp_dir):
    """Escribe las imágenes del GLB en PNG y las carga como arrays (alto, ancho, 4), fila 0 abajo."""
    arrays = []
    for i, im in enumerate(gltf["images"]):
        bv = gltf["bufferViews"][im["bufferView"]]
        start = bin_offset + bv.get("byteOffset", 0)
        path = os.path.join(tmp_dir, "src_%02d.png" % i)
        with open(path, "wb") as f:
            f.write(blob[start:start + bv["byteLength"]])
        img = bpy.data.images.load(path)
        w, h = img.size
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        arrays.append(px.reshape(h, w, 4).copy())
        bpy.data.images.remove(img)
    return arrays


def pack_cells(sizes):
    """Estantes simples: devuelve {clave: (x0, y0)} del texel interior (sin el borde)."""
    order = sorted(sizes, key=lambda k: (-sizes[k][1], -sizes[k][0], k))
    x = y = shelf_h = 0
    placed = {}
    for key in order:
        w, h = sizes[key]
        cw, ch = w + 2 * ATLAS_PAD, h + 2 * ATLAS_PAD
        if x + cw > ATLAS_SIZE:
            x = 0
            y += shelf_h
            shelf_h = 0
        if y + ch > ATLAS_SIZE:
            raise RuntimeError("el atlas de %d no alcanza" % ATLAS_SIZE)
        placed[key] = (x + ATLAS_PAD, y + ATLAS_PAD)
        x += cw
        shelf_h = max(shelf_h, ch)
    return placed


def used_pixel_rects(mesh_objs, gltf, src_images):
    """Rectángulo de texels usado por cada material (UV de Blender: fila 0 abajo)."""
    bounds = {}
    for o in mesh_objs:
        me = o.data
        uv = me.uv_layers.active.data
        names = [m.name for m in me.materials]
        for poly in me.polygons:
            mi = int(names[poly.material_index].split("_")[-1])
            b = bounds.setdefault(mi, [1e9, -1e9, 1e9, -1e9])
            for li in poly.loop_indices:
                u = min(max(uv[li].uv[0], 0.0), 1.0)
                v = min(max(uv[li].uv[1], 0.0), 1.0)
                b[0] = min(b[0], u); b[1] = max(b[1], u); b[2] = min(b[2], v); b[3] = max(b[3], v)
    return bounds


def build_atlas(gltf, src_images, uv_bounds):
    mats = gltf["materials"]
    cells = {}
    for mi, m in enumerate(mats):
        pbr = m.get("pbrMetallicRoughness", {})
        factor = np.array(pbr.get("baseColorFactor", [1, 1, 1, 1]), dtype=np.float32)
        if "baseColorTexture" in pbr:
            src = gltf["textures"][pbr["baseColorTexture"]["index"]]["source"]
            base = src_images[src] * factor
        else:
            base = np.ones((4, 4, 4), dtype=np.float32) * factor
        h, w = base.shape[:2]
        emis = np.zeros((h, w, 4), dtype=np.float32)
        emis[..., 3] = 1.0
        if "emissiveTexture" in m:
            src = gltf["textures"][m["emissiveTexture"]["index"]]["source"]
            e = src_images[src]
            if e.shape[:2] != (h, w):
                ys = (np.arange(h) * e.shape[0] // h)
                xs = (np.arange(w) * e.shape[1] // w)
                e = e[ys][:, xs]
            emis[..., :3] = e[..., :3] * np.array(m.get("emissiveFactor", [1, 1, 1]), dtype=np.float32)
        # recorte al rectángulo usado (+1 texel), para que todo entre en el atlas
        cx0 = cy0 = 0
        full_w, full_h = w, h
        if mi in uv_bounds and "baseColorTexture" in pbr:
            ub = uv_bounds[mi]
            cx0 = max(int(math.floor(ub[0] * w)) - 1, 0)
            cx1 = min(int(math.ceil(ub[1] * w)) + 1, w)
            cy0 = max(int(math.floor(ub[2] * h)) - 1, 0)
            cy1 = min(int(math.ceil(ub[3] * h)) + 1, h)
            base = base[cy0:cy1, cx0:cx1]
            emis = emis[cy0:cy1, cx0:cx1]
            h, w = base.shape[:2]
        rough = float(pbr.get("roughnessFactor", 1.0))
        metal = float(pbr.get("metallicFactor", 1.0))
        cells[mi] = {"base": base, "emis": emis, "rough": rough, "metal": metal, "w": w, "h": h,
                     "full_w": full_w, "full_h": full_h, "cx0": cx0, "cy0": cy0}
    placed = pack_cells({k: (c["w"], c["h"]) for k, c in cells.items()})
    base_atlas = np.zeros((ATLAS_SIZE, ATLAS_SIZE, 4), dtype=np.float32)
    emis_atlas = np.zeros((ATLAS_SIZE, ATLAS_SIZE, 4), dtype=np.float32)
    emis_atlas[..., 3] = 1.0
    orm_atlas = np.zeros((ATLAS_SIZE, ATLAS_SIZE, 4), dtype=np.float32)
    orm_atlas[..., 0] = 1.0
    orm_atlas[..., 1] = 1.0
    orm_atlas[..., 3] = 1.0
    p = ATLAS_PAD
    for mi, c in cells.items():
        x0, y0 = placed[mi]
        w, h = c["w"], c["h"]
        sl = (slice(y0 - p, y0 + h + p), slice(x0 - p, x0 + w + p))
        base_atlas[sl] = np.pad(c["base"], ((p, p), (p, p), (0, 0)), mode="edge")
        emis_atlas[sl] = np.pad(c["emis"], ((p, p), (p, p), (0, 0)), mode="edge")
        orm_atlas[sl[0], sl[1], 1] = c["rough"]
        orm_atlas[sl[0], sl[1], 2] = c["metal"]
        c["x0"], c["y0"] = x0, y0
    return cells, base_atlas, emis_atlas, orm_atlas


def save_png(array, path, name, colorspace):
    img = bpy.data.images.new(name, ATLAS_SIZE, ATLAS_SIZE, alpha=True)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(array.astype(np.float32).ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.filepath = path
    return img


def make_atlas_material(base_img, orm_img, emis_img, emissive_strength, use_alpha_clip):
    mat = bpy.data.materials.new("Bradley_M3A3_Atlas")
    mat.use_backface_culling = False
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def tex(img):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Closest"
        node.extension = "EXTEND"
        return node

    t_base = tex(base_img)
    nt.links.new(t_base.outputs["Color"], bsdf.inputs["Base Color"])
    if use_alpha_clip:
        nt.links.new(t_base.outputs["Alpha"], bsdf.inputs["Alpha"])
    t_orm = tex(orm_img)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    t_em = tex(emis_img)
    nt.links.new(t_em.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = emissive_strength
    return mat


def cell_uv(c, u, v):
    """UV del material original (0..1 de su imagen completa) a UV del atlas."""
    return ((c["x0"] - c["cx0"] + u * c["full_w"]) / ATLAS_SIZE,
            (c["y0"] - c["cy0"] + v * c["full_h"]) / ATLAS_SIZE)


def remap_uvs(obj, cells, atlas_mat):
    """Lleva las UV de cada polígono a la celda de su material original y deja un solo material."""
    me = obj.data
    uv = me.uv_layers.active.data
    names = [m.name for m in me.materials]
    worst = 0.0
    for poly in me.polygons:
        mname = names[poly.material_index]
        c = cells[int(mname.split("_")[-1])]
        for li in poly.loop_indices:
            u, v = uv[li].uv
            worst = max(worst, -u, -v, u - 1.0, v - 1.0)
            u = min(max(u, 0.0), 1.0)
            v = min(max(v, 0.0), 1.0)
            uv[li].uv = cell_uv(c, u, v)
        poly.material_index = 0
    me.materials.clear()
    me.materials.append(atlas_mat)
    return worst


# ---------------------------------------------------------------- geometría

def baked_copy(src_obj, matrix, name):
    me = src_obj.data.copy()
    me.transform(matrix)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def join(objs, name):
    if len(objs) == 1:
        objs[0].name = name
        objs[0].data.name = name
        return objs[0]
    with bpy.context.temp_override(active_object=objs[0], object=objs[0],
                                   selected_objects=objs, selected_editable_objects=objs):
        bpy.ops.object.join()
    obj = objs[0]
    obj.name = name
    obj.data.name = name
    return obj


def bbox(objs):
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for v in o.data.vertices:
            co = o.matrix_world @ v.co
            for k in range(3):
                mn[k] = min(mn[k], co[k])
                mx[k] = max(mx[k], co[k])
    return mn, mx


def set_origin(obj, pivot):
    """Mueve el origen del objeto (malla ya en espacio del vehículo) al pivote."""
    obj.data.transform(Matrix.Translation(-pivot))
    obj.matrix_world = Matrix.Translation(pivot)


def parent_keep(child, parent):
    world = child.matrix_world.copy()
    child.parent = parent
    child.matrix_parent_inverse = Matrix.Identity(4)
    child.matrix_world = world


def world_verts(obj):
    return [obj.matrix_world @ v.co for v in obj.data.vertices]


def bvh_from(verts, obj):
    return BVHTree.FromPolygons(verts, [tuple(p.vertices) for p in obj.data.polygons])


def rotated(verts, pivot, rot):
    return [pivot + rot @ (v - pivot) for v in verts]


# ---------------------------------------------------------------- eslabón

def build_track_link(width, thickness, pitch, uv_rects, cell, atlas_mat):
    """Eslabón en ejes de Blender ya pensados para Godot tras exportar:
    X ancho, Z de Blender = arriba (cara interior hacia las ruedas), -Y de Blender = +Z de Godot.
    Pivote en el centro del pasador delantero; el pasador trasero queda a +pitch hacia atrás
    (en Godot, +Z local). Cara de suelo abajo (−Y de Godot)."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    kind = bm.faces.layers.int.new("kind")
    hw = width / 2.0
    half_t = thickness / 2.0
    gap = 0.008
    # En Blender: atrás = -Y. z_godot = -y_blender.
    def box(x0, x1, y0, y1, z0, z1, skip=()):
        # y0..y1 en Blender (largo), z0..z1 en Blender (alto)
        v = {}
        for ix, x in enumerate((x0, x1)):
            for iy, y in enumerate((y0, y1)):
                for iz, z in enumerate((z0, z1)):
                    v[(ix, iy, iz)] = bm.verts.new((x, y, z))
        faces = {
            "bottom": [(0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)],
            "top": [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)],
            "left": [(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)],
            "right": [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)],
            "back": [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)],
            "front": [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)],
        }
        for key, ids in faces.items():
            if key in skip:
                continue
            f = bm.faces.new([v[i] for i in ids])
            f[kind] = {"bottom": 0, "top": 1, "left": 2, "right": 2, "back": 3, "front": 3}[key]
    # Zapata: entre los pasadores, del frente (y=0) hacia atrás (y=-pitch).
    box(-hw + 0.02, hw - 0.02, -pitch + gap, -gap, -half_t + 0.024, half_t)
    # Dos tacos (almohadillas de goma) del lado del suelo.
    box(-hw + 0.03, -0.035, -pitch + 0.022, -0.022, -half_t, -half_t + 0.024, skip=("top",))
    box(0.035, hw - 0.03, -pitch + 0.022, -0.022, -half_t, -half_t + 0.024, skip=("top",))
    # Pasador delantero: prisma hexagonal sobre el eje X, asoma 1 cm por cada lado.
    r = 0.018
    ring_l = []
    ring_r = []
    for k in range(6):
        a = math.radians(30 + 60 * k)
        ring_l.append(bm.verts.new((-hw - 0.01, r * math.cos(a), r * math.sin(a))))
        ring_r.append(bm.verts.new((hw + 0.01, r * math.cos(a), r * math.sin(a))))
    for k in range(6):
        f = bm.faces.new([ring_l[k], ring_l[(k + 1) % 6], ring_r[(k + 1) % 6], ring_r[k]])
        f[kind] = 4
    fl = bm.faces.new(list(reversed(ring_l)))
    fl[kind] = 4
    fr = bm.faces.new(ring_r)
    fr[kind] = 4
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # UV: cada tipo de cara toma un rectángulo de la textura de la cinta original.
    for f in bm.faces:
        rect = uv_rects[f[kind]]
        n = f.normal
        coords = []
        for l in f.loops:
            co = l.vert.co
            if abs(n.z) > 0.7:
                a, b = co.x / width + 0.5, -co.y / pitch
            elif abs(n.x) > 0.7:
                a, b = -co.y / pitch, co.z / thickness + 0.5
            else:
                a, b = co.x / width + 0.5, co.z / thickness + 0.5
            coords.append((min(max(a, 0.0), 1.0), min(max(b, 0.0), 1.0)))
        for l, (a, b) in zip(f.loops, coords):
            u = rect[0] + a * (rect[1] - rect[0])
            v = rect[2] + b * (rect[3] - rect[2])
            l[uvl].uv = cell_uv(cell, u, v)
    me = bpy.data.meshes.new("TrackLink")
    bm.to_mesh(me)
    bm.free()
    if "kind" in me.attributes:
        me.attributes.remove(me.attributes["kind"])
    me.materials.append(atlas_mat)
    obj = bpy.data.objects.new("TrackLink", me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def band_uv_rects(band_obj, image):
    """Color típico de la cinta original por orientación de cara. Devuelve, por tipo de cara, un
    rectángulo UV degenerado en el centro del texel más frecuente (la cinta usa tonos lisos; mapear
    rectángulos enteros traía texels sueltos de otras piezas)."""
    me = band_obj.data
    uv = me.uv_layers.active.data
    mw = band_obj.matrix_world
    rot = mw.to_3x3().normalized()
    zmin = min((mw @ v.co).z for v in me.vertices)
    h, w = image.shape[:2]
    votes = {}
    for poly in me.polygons:
        n = (rot @ poly.normal).normalized()
        c = mw @ poly.center
        if c.z > zmin + 0.15:          # solo el tramo de abajo, plano
            continue
        if abs(n.z) > 0.9 and c.z < zmin + 0.01:
            key = 0                      # cara de suelo (las normales de la cinta no siempre miran afuera)
        elif abs(n.z) > 0.9:
            key = 1                      # cara interior
        elif abs(n.x) > 0.9:
            key = 2                      # costado
        elif abs(n.y) > 0.9:
            key = 3                      # frente / atrás
        else:
            continue
        us = [uv[li].uv for li in poly.loop_indices]
        cu = sum(u.x for u in us) / len(us)
        cv = sum(u.y for u in us) / len(us)
        px = min(int(cu * w), w - 1)
        py = min(int(cv * h), h - 1)
        color = tuple(np.round(image[py, px, :3] * 255).astype(int))
        entry = votes.setdefault(key, {}).setdefault(color, [0, px, py])
        entry[0] += 1
    rects = {}
    for key, colors in votes.items():
        count, px, py = max(colors.values(), key=lambda e: e[0])
        u = (px + 0.5) / w
        v = (py + 0.5) / h
        rects[key] = (u, u, v, v)
    for key in (1, 2, 3):
        rects.setdefault(key, rects[0])
    rects[4] = rects[2]  # pasador: como el costado
    return rects


def build_case(_atlas_mat):
    """Vaina servida de 25x137 mm: prisma de 6 lados con culote, cuerpo, hombro y cuello abierto.
    En Blender el eje es Y (culote hacia -Y, boca hacia +Y); exportado queda en Z de Godot con la
    boca hacia -Z. Pivote en el centro de masa (cáscara de pared uniforme: área de las caras)."""
    rings = [(0.0, 0.0190), (0.090, 0.0180), (0.108, 0.0135), (0.137, 0.0135)]  # (largo, radio)
    sides = 6
    bm = bmesh.new()
    loops = []
    for y, r in rings:
        loops.append([bm.verts.new((r * math.cos(2 * math.pi * k / sides + math.pi / 6), y,
                                    r * math.sin(2 * math.pi * k / sides + math.pi / 6))) for k in range(sides)])
    for a, b in zip(loops[:-1], loops[1:]):
        for k in range(sides):
            bm.faces.new([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]])
    bm.faces.new(list(reversed(loops[0])))   # culote cerrado; la boca queda abierta
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    total = 0.0
    cm = Vector()
    for f in bm.faces:
        a = f.calc_area()
        total += a
        cm += f.calc_center_median() * a
    cm /= total
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=-cm)
    me = bpy.data.meshes.new("Case25mm")
    bm.to_mesh(me)
    bm.free()
    mat = bpy.data.materials.new("Case25mm_Brass")
    mat.use_backface_culling = False
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.62, 0.42, 0.13, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.9
    bsdf.inputs["Roughness"].default_value = 0.38
    me.materials.append(mat)
    obj = bpy.data.objects.new("Case25mm", me)
    bpy.context.scene.collection.objects.link(obj)
    obj["center_of_mass_from_base_m"] = cm.y
    return obj


# ---------------------------------------------------------------- exportación

def export_glb(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_animations=False,
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_extras=False,
        export_cameras=False,
        export_lights=False,
    )
    patch_glb(path)


def patch_glb(path):
    """Deja el muestreo igual que el original (NEAREST sin mipmaps, CLAMP_TO_EDGE)."""
    with open(path, "rb") as f:
        data = f.read()
    length = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20:20 + length])
    rest = data[20 + length:]
    for s in gltf.get("samplers", []):
        s["magFilter"] = 9728
        s["minFilter"] = 9728
        s["wrapS"] = 33071
        s["wrapT"] = 33071
    gltf.setdefault("asset", {})["extras"] = {
        "title": "Low poly M3a3 Bradley (preparado para el juego, JUG-210)",
        "author": "SIpriv (https://sketchfab.com/S1Priv)",
        "license": "CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/)",
        "source": "https://sketchfab.com/3d-models/low-poly-m3a3-bradley-013cf36644314d1787fa55997729a08f",
        "changes": "Escala a metros, ejes de Godot, nodos con pivotes, atlas de texturas, "
                   "sin cinta horneada ni misiles sueltos (ver origen.cfg).",
    }
    js = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    js += b" " * ((4 - len(js) % 4) % 4)
    total = 12 + 8 + len(js) + len(rest)
    out = struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js + rest
    with open(path, "wb") as f:
        f.write(out)


def glb_stats(path):
    gltf, _, _ = read_glb_json(path)
    tris = 0
    prims = 0
    for node in gltf["nodes"]:
        if "mesh" not in node:
            continue
        for p in gltf["meshes"][node["mesh"]]["primitives"]:
            prims += 1
            tris += gltf["accessors"][p["indices"]]["count"] // 3
    return {"nodes": len(gltf["nodes"]), "mesh_nodes": sum(1 for n in gltf["nodes"] if "mesh" in n),
            "draw_calls": prims, "triangles": tris, "materials": len(gltf.get("materials", [])),
            "images": len(gltf.get("images", []))}


# ---------------------------------------------------------------- principal

def main():
    out_dir = parse_args()
    src_dir = os.path.join(out_dir, "source")
    os.makedirs(src_dir, exist_ok=True)
    report = {"source": os.path.relpath(SRC, ROOT).replace("\\", "/")}

    gltf, blob, bin_offset = read_glb_json(SRC)
    report["before"] = glb_stats(SRC)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC)
    for o in bpy.data.objects:
        if o.animation_data:
            o.animation_data_clear()   # la animación de exhibición movía torreta, cañón y TOW
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()

    src_meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    groups = {}

    def group_of(o):
        anc = ancestors(o)
        holder = anc[0]
        if holder in TRACK_PARENTS:
            return ("track", TRACK_PARENTS[holder])
        if PROP_ROOTS & set(anc):
            return ("prop", None)
        if TOW_ROOT in anc:
            return ("tow", None)
        if GUN_ROOTS & set(anc):
            return ("gun", None)
        if TURRET_ROOT in anc:
            return ("turret", None)
        if anc[1] in WHEEL_MAIN:
            return ("wheel", WHEEL_MAIN[anc[1]])
        if anc[1] in WHEEL_CAPS:
            return ("cap", WHEEL_CAPS[anc[1]])
        return ("hull", None)

    for o in src_meshes:
        groups.setdefault(group_of(o), []).append(o)
    report["source_groups"] = {"%s_%s" % k: len(v) for k, v in groups.items()}

    # ---- escala y centro con el vehículo sin misiles sueltos
    vehicle = [o for o in src_meshes if group_of(o)[0] != "prop"]
    mn, mx = bbox(vehicle)
    length_src = mx.y - mn.y
    scale = REAL_LENGTH_M / length_src
    no_antenna = [o for o in vehicle if ancestors(o)[0] not in ANTENNAS]
    mn2, mx2 = bbox(no_antenna)
    center = Vector(((mn.x + mx.x) / 2.0, (mn.y + mx.y) / 2.0, mn.z))
    to_vehicle = Matrix.Scale(scale, 4) @ Matrix.Translation(-center)
    report["scale"] = scale
    report["source_extent_units"] = [mx.x - mn.x, length_src, mx.z - mn.z]

    pivots = {name: to_vehicle @ bpy.data.objects[name].matrix_world.translation
              for name in (TURRET_ROOT, GUN_PIVOT, TOW_ROOT)}

    def pt(name):
        return pivots[name].copy()

    # ---- atlas
    src_images = load_source_images(gltf, blob, bin_offset, tempfile.mkdtemp(prefix="jug210_"))
    cells, base_a, emis_a, orm_a = build_atlas(gltf, src_images, used_pixel_rects(src_meshes, gltf, src_images))
    alpha_min = float(min(src_images[gltf["textures"][m["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]][..., 3].min()
                          for m in gltf["materials"] if "baseColorTexture" in m.get("pbrMetallicRoughness", {})))
    use_alpha = alpha_min < 0.999
    base_img = save_png(base_a, os.path.join(src_dir, "bradley_atlas_color.png"), "bradley_atlas_color", "sRGB")
    orm_img = save_png(orm_a, os.path.join(src_dir, "bradley_atlas_orm.png"), "bradley_atlas_orm", "Non-Color")
    emis_img = save_png(emis_a, os.path.join(src_dir, "bradley_atlas_emission.png"), "bradley_atlas_emission", "sRGB")
    em_strength = 1.0
    for m in gltf["materials"]:
        em_strength = max(em_strength, m.get("extensions", {}).get("KHR_materials_emissive_strength", {}).get("emissiveStrength", 1.0))
    atlas_mat = make_atlas_material(base_img, orm_img, emis_img, em_strength, use_alpha)
    report["atlas"] = {"size": ATLAS_SIZE, "pad": ATLAS_PAD, "texture_alpha_min": alpha_min,
                       "cells": {("material_%d" % k): {"atlas_xy": [c["x0"], c["y0"]], "size": [c["w"], c["h"]],
                                                       "crop_xy": [c["cx0"], c["cy0"]], "source_size": [c["full_w"], c["full_h"]],
                                                       "roughness": c["rough"]} for k, c in cells.items()}}

    # ---- copias en espacio del vehículo, con UV de atlas
    worst_uv = 0.0
    baked = {}
    for key, objs in groups.items():
        if key[0] == "prop":
            continue
        baked[key] = []
        for o in objs:
            b = baked_copy(o, to_vehicle @ o.matrix_world, ancestors(o)[0])
            b["src"] = ancestors(o)[0]
            worst_uv = max(worst_uv, remap_uvs(b, cells, atlas_mat))
            baked[key].append(b)
    report["uv_outside_0_1_max"] = worst_uv
    open(os.path.join(src_dir, ".gdignore"), "a").close()
    band_rects = band_uv_rects(bpy.data.objects["cylinder_0"].children[0],
                               src_images[gltf["textures"][gltf["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]])

    # quitar todo lo importado
    for o in list(bpy.data.objects):
        if o not in [b for v in baked.values() for b in v]:
            bpy.data.objects.remove(o, do_unlink=True)

    # ---- ruedas: emparejar tapa con rueda y clasificar
    wheels = []
    for side in ("L", "R"):
        mains = baked[("wheel", side)]
        caps = list(baked[("cap", side)])
        for w in mains:
            wmn, wmx = bbox([w])
            c = (wmn + wmx) / 2.0
            radius = max(wmx.y - wmn.y, wmx.z - wmn.z) / 2.0
            best = min(caps, key=lambda k: ((sum(bbox([k]), Vector()) / 2.0) - c).yz.length)
            bc = sum(bbox([best]), Vector()) / 2.0
            if (bc - c).yz.length > 0.05:
                raise RuntimeError("tapa sin rueda cerca de %s" % w["src"])
            caps.remove(best)
            wheels.append({"side": side, "objs": [w, best], "center": c, "radius": radius,
                           "src": [w["src"], best["src"]], "x_min": min(wmn.x, bbox([best])[0].x),
                           "x_max": max(wmx.x, bbox([best])[1].x)})
        if caps:
            raise RuntimeError("tapas sin rueda: %s" % [k["src"] for k in caps])
    road_r = max(w["radius"] for w in wheels)
    named = []
    for side in ("L", "R"):
        ws = [w for w in wheels if w["side"] == side]
        small = [w for w in ws if w["radius"] < road_r * 0.8]
        big = [w for w in ws if w not in small]
        low_z = min(w["center"].z for w in big)
        road = sorted([w for w in big if w["center"].z < low_z + 0.05], key=lambda w: -w["center"].y)
        raised = sorted([w for w in big if w not in road], key=lambda w: -w["center"].y)
        if len(raised) != 2:
            raise RuntimeError("esperaba rueda motriz y tensora en %s" % side)
        named.append(("Sprocket_" + side, "sprocket", raised[0]))
        named.append(("Idler_" + side, "idler", raised[1]))
        for i, w in enumerate(road, 1):
            named.append(("RoadWheel_%s%d" % (side, i), "road_wheel", w))
        for i, w in enumerate(sorted(small, key=lambda w: -w["center"].y), 1):
            named.append(("ReturnRoller_%s%d" % (side, i), "return_roller", w))

    # ---- objetos finales
    hull = join(baked[("hull", None)], "Hull")
    set_origin(hull, Vector((0, 0, 0)))
    turret_pivot = pt(TURRET_ROOT)
    turret = join(baked[("turret", None)], "Turret")
    set_origin(turret, turret_pivot)
    gun_pivot = pt(GUN_PIVOT)
    gun_parts = baked[("gun", None)]
    barrel_obj = next(o for o in gun_parts if o["src"] == BARREL)
    # Eje del tubo por componentes principales. En el modelo original el tubo, la máscara y la
    # coaxial están girados ~2,2° hacia la izquierda: se corrige girando todo el Gun sobre su pivote
    # para que en reposo apunte exactamente a -Z de Godot.
    bv = np.array([tuple(v) for v in world_verts(barrel_obj)])
    centroid = bv.mean(axis=0)
    axis = np.linalg.svd(bv - centroid)[2][0]
    if axis[1] < 0:
        axis = -axis
    barrel_tilt_deg = math.degrees(math.atan2(axis[2], axis[1]))
    barrel_yaw_deg = math.degrees(math.atan2(axis[0], axis[1]))
    # pivote sobre el eje del tubo (x, z del eje a la altura del muñón)
    t_axis = (gun_pivot.y - centroid[1]) / axis[1]
    gun_pivot = Vector((centroid[0] + axis[0] * t_axis, gun_pivot.y, centroid[2] + axis[2] * t_axis))
    fix = (Matrix.Translation(gun_pivot) @ Matrix.Rotation(math.radians(barrel_yaw_deg), 4, "Z")
           @ Matrix.Rotation(-math.radians(barrel_tilt_deg), 4, "X") @ Matrix.Translation(-gun_pivot))
    for o in gun_parts:
        o.data.transform(fix)
    bv = world_verts(barrel_obj)
    bmn, bmx = bbox([barrel_obj])
    tip = [v for v in bv if v.y > bmx.y - 0.01]
    muzzle = Vector((gun_pivot.x, bmx.y, gun_pivot.z))
    muzzle_offset_check = max(abs(v.x - gun_pivot.x) for v in tip)
    # El tubo (cylinder_161) es una pieza aparte de la máscara: va como GunBarrel, hijo de Gun,
    # con el origen en su extremo trasero sobre el eje, para que retroceda sin mover la máscara.
    mantlet_obj = next(o for o in gun_parts if o["src"] == "cylinder_160")
    mmn, mmx = bbox([mantlet_obj])
    barrel_rear = Vector((gun_pivot.x, bmn.y, gun_pivot.z))
    gun = join([o for o in gun_parts if o is not barrel_obj], "Gun")
    set_origin(gun, gun_pivot)
    gun_barrel = join([barrel_obj], "GunBarrel")
    set_origin(gun_barrel, barrel_rear)
    # Expulsión de vainas del M242: hacia adelante por el frente de la máscara, arriba del tubo y a la
    # izquierda (en Blender: izquierda = -X, adelante = +Y, arriba = +Z).
    ejection_point = Vector((gun_pivot.x - CASE_EJECT_LEFT_M, mmx.y, gun_pivot.z + CASE_EJECT_UP_M))
    ejection_dir = Vector((-0.30, 1.0, 0.40)).normalized()
    tow_pivot = pt(TOW_ROOT)
    tow = join(baked[("tow", None)], "TowLauncher")
    set_origin(tow, tow_pivot)
    parent_keep(turret, hull)
    parent_keep(gun, turret)
    parent_keep(gun_barrel, gun)
    parent_keep(tow, turret)

    wheel_objs = []
    rig_wheels = []
    for name, kind, w in named:
        obj = join(w["objs"], name)
        set_origin(obj, w["center"])
        parent_keep(obj, hull)
        wheel_objs.append(obj)
        rig_wheels.append({
            "node": "Hull/" + name, "type": kind, "side": "left" if w["side"] == "L" else "right",
            "center": to_godot(w["center"]), "radius": round(w["radius"], 4),
            "width": round(w["x_max"] - w["x_min"], 4), "spin_axis_local": [1, 0, 0],
            "triangles": tri_count(obj.data), "source_nodes": w["src"]})

    # ---- cinta de referencia
    track_objs = []
    for side in ("L", "R"):
        t = join(baked[("track", side)], "TrackBand_" + side)
        set_origin(t, Vector((0, 0, 0)))
        track_objs.append(t)
    band = {}
    for t in track_objs:
        tmn, tmx = bbox([t])
        band[t.name] = (tmn, tmx)
    band_width = sum(v[1].x - v[0].x for v in band.values()) / 2.0
    band_center_x = {k: (v[0].x + v[1].x) / 2 for k, v in band.items()}
    road_bottom = min(w["center"].z - w["radius"] for _, k, w in named if k == "road_wheel")
    pad_thickness = None
    # grosor de la zapata en el tramo inferior: caras horizontales más bajas (suelo y cara interior)
    t = track_objs[0]
    zs = sorted({round((t.matrix_world @ p.center).z, 3) for p in t.data.polygons
                 if abs(p.normal.z) > 0.9 and (t.matrix_world @ p.center).z < 0.12
                 and abs((t.matrix_world @ p.center).y) < 0.6})
    pad_thickness = zs[1] - zs[0] if len(zs) > 1 else 0.07
    link_thickness = round(pad_thickness, 3)

    # ---- eslabón
    link = build_track_link(round(band_width, 3), link_thickness, TRACK_PITCH_M, band_rects, cells[0], atlas_mat)
    link_tris = tri_count(link.data)

    # ---- choques del cañón (tubo y coaxial) contra el casco y la torreta
    bpy.context.view_layer.update()
    hull_bvh = bvh_from(world_verts(hull), hull)
    turret_verts = world_verts(turret)
    tow_verts = world_verts(tow)
    # Gun + GunBarrel juntos. Tubo y coaxial: caras delante del muñón más de 0,25 m (la máscara
    # queda dentro de la torreta); contra la torreta, más de 0,45 m.
    gun_verts = world_verts(gun) + world_verts(gun_barrel)
    gun_polys = []
    offset = 0
    for o in (gun, gun_barrel):
        for p in o.data.polygons:
            gun_polys.append(([i + offset for i in p.vertices], (o.matrix_world @ p.center).y))
        offset += len(o.data.vertices)
    barrel_polys = [tuple(v) for v, cy in gun_polys if cy > gun_pivot.y + 0.25]
    tube_polys = [tuple(v) for v, cy in gun_polys if cy > gun_pivot.y + 0.45]

    def gun_hits(yaw_deg, elev_deg):
        r_yaw = Matrix.Rotation(math.radians(yaw_deg), 3, "Z")
        r_el = Matrix.Rotation(math.radians(elev_deg), 3, "X")
        gp = turret_pivot + r_yaw @ (gun_pivot - turret_pivot)
        verts = [gp + r_yaw @ (r_el @ (v - gun_pivot)) for v in gun_verts]
        g_bvh = BVHTree.FromPolygons(verts, barrel_polys)
        hit_hull = len(g_bvh.overlap(hull_bvh)) > 0
        return hit_hull

    def turret_hit(elev_deg):
        r_el = Matrix.Rotation(math.radians(elev_deg), 3, "X")
        verts = [gun_pivot + r_el @ (v - gun_pivot) for v in gun_verts]
        g_bvh = BVHTree.FromPolygons(verts, tube_polys)
        t_bvh = bvh_from(turret_verts, turret)
        w_bvh = bvh_from(tow_verts, tow)
        return len(g_bvh.overlap(t_bvh)) > 0 or len(g_bvh.overlap(w_bvh)) > 0

    depression_table = []
    for yaw in range(0, 360, 15):
        limit = None
        e = 0.0
        while e >= -20.0 - 1e-6:
            if gun_hits(yaw, e):
                break
            limit = e
            e -= 0.5
        depression_table.append({"turret_yaw_deg": yaw, "min_elevation_deg_without_hull_contact": limit})
    turret_contact = {str(e): turret_hit(e) for e in (-20, -10, 0, 30, 45, 60, 65)}

    # ---- rig.json
    hmn, hmx = bbox([hull])
    hull_body = [o for o in [hull]]
    nmn, nmx = bbox([hull, turret, gun, gun_barrel, tow] + wheel_objs)
    muzzle_v = muzzle  # en espacio del vehículo
    tow_mn, tow_mx = bbox([tow])
    rig = {
        "asset": "res://assets/vehicles/blue/bradley_m3a3/bradley_m3a3.glb",
        "task": "JUG-210 / D448",
        "units": "metros; ejes de Godot: +X derecha, +Y arriba, -Z frente; origen en el suelo (fondo de la cinta) en el centro del vehículo",
        "source_scale_factor": round(scale, 5),
        "dimensions": {
            "length_without_gun": round(nmx.y - nmn.y, 3),
            "width_with_skirts": round(nmx.x - nmn.x, 3),
            "height_without_antennas": round((to_vehicle @ Vector((0, 0, mx2.z))).z, 3),
            "height_with_antennas": round(nmx.z, 3),
            "hull_bounds_min": to_godot(Vector((hmn.x, hmx.y, hmn.z))),
            "hull_bounds_max": to_godot(Vector((hmx.x, hmn.y, hmx.z))),
            "note": "El casco incluye faldones, cubos de suspensión fijos y luces; las ruedas son nodos aparte.",
        },
        "nodes": {
            "hull": "Hull",
            "turret": "Hull/Turret",
            "gun": "Hull/Turret/Gun",
            "gun_barrel": "Hull/Turret/Gun/GunBarrel",
            "tow_launcher": "Hull/Turret/TowLauncher",
            "wheels": [w["node"] for w in rig_wheels],
        },
        "turret": {
            "node": "Hull/Turret",
            "pivot": to_godot(turret_pivot),
            "yaw_axis_local": [0, 1, 0],
            "ring_center_xz": [round(turret_pivot.x, 4), round(-turret_pivot.y, 4)],
            "note": "Pivote del anillo tomado del nodo de giro del autor (bone11_169). Girar con rotation.y.",
        },
        "gun": {
            "node": "Hull/Turret/Gun",
            "pivot": to_godot(gun_pivot),
            "trunnion_height": round(gun_pivot.z, 4),
            "elevation_axis_local": [1, 0, 0],
            "elevation_sign": "rotation.x positivo levanta el cañón (en reposo apunta a -Z)",
            "requested_limits_deg": [-20, 65],
            "source_barrel_misalignment_corrected_deg": {"pitch": round(barrel_tilt_deg, 3), "yaw": round(barrel_yaw_deg, 3)},
            "barrel_axis_rest": "exactamente -Z (corregido); el pivote está sobre el eje del tubo",
            "muzzle": to_godot(muzzle_v),
            "muzzle_local_to_gun": to_godot(muzzle_v - gun_pivot),
            "length_pivot_to_muzzle": round((muzzle_v - gun_pivot).length, 4),
            "barrel_length": round(bmx.y - bmn.y, 4),
            "caliber_mm": 25,
            # JUG-300: punta de la coaxial (cylinder_167), medida en la malla del cañón.
            "coax_muzzle_local": [0.3135, 0.0685, -0.342],
            "case_ejection_point": to_godot(ejection_point - gun_pivot),
            "case_ejection_dir": [round(x, 4) for x in to_godot(ejection_dir)],
            "case_ejection_space": "local del nodo Gun (se mueve con la elevación, no con el retroceso del tubo)",
            "case_ejection_note": "Boca de expulsión del M242 en el frente de la máscara, %.0f cm a la izquierda y %.0f cm arriba del eje del tubo; sale hacia adelante, arriba y a la izquierda." % (CASE_EJECT_LEFT_M * 100, CASE_EJECT_UP_M * 100),
            "case_scene": "res://assets/vehicles/blue/bradley_m3a3/case_25mm.glb",
            "barrel": {
                "node": "Hull/Turret/Gun/GunBarrel",
                "pivot_local_to_gun": to_godot(barrel_rear - gun_pivot),
                "recoil_axis_local": [0, 0, 1],
                "recoil_note": "Retrocede moviendo position.z hacia + (hacia atrás); la máscara y la coaxial quedan en Gun.",
                "muzzle_local_to_barrel": to_godot(muzzle - barrel_rear),
                "mantlet_front_local_to_gun_z": round(-(mmx.y - gun_pivot.y), 4),
                "triangles": tri_count(gun_barrel.data),
            },
            "includes": ["máscara del M242 (cylinder_160); el tubo de 25 mm (cylinder_161) es el hijo GunBarrel", "ametralladora coaxial (cylinder_167)",
                         "chapas de la máscara (cuboid_164, cuboid_165)"],
            "depression_vs_hull": depression_table,
            "barrel_touches_turret_or_tow": turret_contact,
        },
        "tow_launcher": {
            "node": "Hull/Turret/TowLauncher",
            "pivot": to_godot(tow_pivot),
            "raise_axis_local": [0, 0, 1],
            "raised_rotation_z_deg": -90,
            "note": "Caja doble del TOW. En la animación original del autor se levanta girando -90° en Z.",
        },
        "wheels": rig_wheels,
        "track": {
            "width": round(band_width, 4),
            "pitch": TRACK_PITCH_M,
            "pitch_source": "T-157 del Bradley: 6 pulgadas = 0,152 m (la cinta horneada del modelo tiene tramos de ~0,33 m)",
            "link_thickness": link_thickness,
            "center_x": {"left": round(band_center_x["TrackBand_L"], 4), "right": round(band_center_x["TrackBand_R"], 4)},
            "ground_y": 0.0,
            "road_wheel_bottom_y_at_rest": round(road_bottom, 4),
            "clearance_wheel_to_inner_face": round(road_bottom - link_thickness, 4),
            "link_scene": "res://assets/vehicles/blue/bradley_m3a3/track_link.glb",
            "link_node": "TrackLink",
            "link_triangles": link_tris,
            "link_frame": "Pivote en el centro del pasador delantero. El pasador trasero (y el delantero del eslabón siguiente) está en +Z local a 'pitch'. Cara de suelo hacia -Y local, cara de las ruedas hacia +Y. Ancho en X.",
            "link_pin_to_ground_face": round(link_thickness / 2.0, 4),
            "link_pin_to_inner_face": round(link_thickness / 2.0, 4),
            "reference_band_scene": "res://assets/vehicles/blue/bradley_m3a3/track_reference.glb",
            "reference_band_nodes": ["TrackBand_L", "TrackBand_R"],
            "links_per_side_estimate": None,
        },
        "triangles": {},
        "draw_calls": {},
    }
    # largo del recorrido de la cinta: perímetro aproximado de la envolvente de ruedas por lado
    # envolvente convexa de todas las ruedas a la altura del pasador (radio + medio grosor)
    perims = {}
    for side in ("L", "R"):
        pts = []
        for _, k, w in named:
            if w["side"] != side:
                continue
            rr = w["radius"] + link_thickness / 2.0
            for i in range(96):
                a = 2 * math.pi * i / 96
                pts.append((w["center"].y + rr * math.cos(a), w["center"].z + rr * math.sin(a)))
        pts = sorted(set(pts))

        def cross(o, a, b):
            return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
        lower, upper = [], []
        for q in pts:
            while len(lower) >= 2 and cross(lower[-2], lower[-1], q) <= 0:
                lower.pop()
            lower.append(q)
        for q in reversed(pts):
            while len(upper) >= 2 and cross(upper[-2], upper[-1], q) <= 0:
                upper.pop()
            upper.append(q)
        hull_pts = lower[:-1] + upper[:-1]
        perims[side] = sum(math.dist(hull_pts[i], hull_pts[(i + 1) % len(hull_pts)]) for i in range(len(hull_pts)))
    perim = max(perims.values())
    rig["track"]["pin_path_length_estimate"] = round(perim, 3)
    rig["track"]["links_per_side_estimate"] = int(math.ceil(perim / TRACK_PITCH_M))
    report["track_path_estimate_m"] = perims

    # ---- export
    case = build_case(atlas_mat)
    for o in [hull, turret, gun, gun_barrel, tow] + wheel_objs + track_objs + [link, case]:
        o.data.update()
    main_glb = os.path.join(out_dir, "bradley_m3a3.glb")
    export_glb([hull, turret, gun, gun_barrel, tow] + wheel_objs, main_glb)
    export_glb([case], os.path.join(out_dir, "case_25mm.glb"))
    report["case_25mm"] = glb_stats(os.path.join(out_dir, "case_25mm.glb"))
    export_glb(track_objs, os.path.join(out_dir, "track_reference.glb"))
    export_glb([link], os.path.join(out_dir, "track_link.glb"))
    after = glb_stats(main_glb)
    report["after"] = after
    report["track_reference"] = glb_stats(os.path.join(out_dir, "track_reference.glb"))
    report["track_link"] = glb_stats(os.path.join(out_dir, "track_link.glb"))
    report["gun_tip_offset_from_axis_m"] = muzzle_offset_check
    rig["triangles"] = {"total": after["triangles"], "hull": tri_count(hull.data), "turret": tri_count(turret.data),
                        "gun": tri_count(gun.data) + tri_count(gun_barrel.data), "tow_launcher": tri_count(tow.data),
                        "case_25mm": tri_count(case.data),
                        "wheels_total": sum(tri_count(o.data) for o in wheel_objs),
                        "original_glb": report["before"]["triangles"],
                        "removed_baked_track": sum(tri_count(o.data) for o in track_objs)}
    rig["draw_calls"] = {"original": report["before"]["draw_calls"], "now": after["draw_calls"],
                         "materials_original": report["before"]["materials"], "materials_now": after["materials"]}
    rig["gun"]["case"] = {
        "scene": "res://assets/vehicles/blue/bradley_m3a3/case_25mm.glb", "node": "Case25mm",
        "length": 0.137, "base_diameter": 0.038, "neck_diameter": 0.027,
        "axis_local": "Z; boca hacia -Z, culote hacia +Z", "pivot": "centro de masa (cáscara de pared uniforme)",
        "center_of_mass_from_base": round(case["center_of_mass_from_base_m"], 4), "triangles": tri_count(case.data),
        "mass_kg_real": 0.11,
    }
    with open(os.path.join(out_dir, "rig.json"), "w", encoding="utf-8") as f:
        json.dump(rig, f, indent=2, ensure_ascii=False)
        f.write("\n")
    with open(os.path.join(src_dir, "prepare_report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, ensure_ascii=False, default=str)
        f.write("\n")
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(src_dir, "bradley_m3a3_review.blend"), compress=True)
    if os.path.exists(os.path.join(src_dir, "bradley_m3a3_review.blend1")):
        os.remove(os.path.join(src_dir, "bradley_m3a3_review.blend1"))
    print("[JUG-210] escala %.5f; antes %s; después %s; eslabón %d tris" % (scale, report["before"], after, link_tris))
    print("[JUG-210] depresión sin choque por giro:", [(d["turret_yaw_deg"], d["min_elevation_deg_without_hull_contact"]) for d in depression_table])
    print("[JUG-210] tubo contra torreta/TOW:", turret_contact)


# JUG-225: guardado para poder importar las funciones (exportar el GLB) desde
# tools/build_bradley_ramp_interior.py sin volver a preparar el modelo.
if __name__ == "__main__":
    main()
