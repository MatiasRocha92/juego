"""JUG-019: one material per rifle, without touching its geometry.

The rifles feed the simulation (content/definitions/weapons/rifle_clearance.json and
rifle_envelopes.json come from their vertices), so this script never moves a vertex, renames
a node or a mesh, or joins the pieces (`Rifle body`, `Magazine` and `Muzzle` are moved apart
by the game: the magazine comes out in the reload). It only changes UVs and materials:

- red (AK-74, 11 PBR materials with 1024 textures): every UV island (triangles joined by a
  shared glTF vertex, so a vertex never needs two UVs) keeps its original UV shape, scaled to
  the same texel density, without rotation or mirroring (its tangent frame stays the same), and
  the islands of the three pieces are packed in one square. Base colour, metallic, roughness
  (as emission, so metal is not darkened as in the diffuse pass) and the raw tangent normal map
  (same tangent frame per island, so it is copied, not re-encoded) are baked from the original
  materials into one --size atlas (Cycles, margin extended for mips).
- blue (AK-24, 6 materials with plain colours, no textures): a small palette (one flat cell per
  material) and every vertex at the centre of its material's cell.

Both end with a single material (base colour + ORM [+ normal]) shared by the three pieces.
Blender only bakes: the GLB is written by this script from the original one, with POSITION,
NORMAL and indices copied unchanged (a Blender export would re-encode the normals and split
vertices); the primitives of each mesh are joined in one (same vertex order, indices offset),
TEXCOORD_0 is the atlas and the material and images are new.

Run after tools/build_soldiers.py (which writes assets/characters/rifle_<side>.glb):
  blender --background --factory-startup --python-exit-code 1 --python tools/optimize_rifle_meshes.py -- [--sides red,blue] [--size 2048] [--out DIR] [--input-dir DIR]

Input: assets/characters/rifle_<side>.glb if it is not optimized yet (it is copied first to
source/rifle_<side>_unoptimized.glb); if it is, that copy. --input-dir reads rifle_<side>.glb
from another folder (for example the backup). Without --out the GLB replaces
assets/characters/rifle_<side>.glb; the atlas images, source/rifle_<side>_lod.blend (review)
and source/optimize_rifle_<side>.json go to source/ (or all to --out). Originals:
assets/characters/backup_rifles_2026-10-28. Check with tools/compare_rifle_geometry.py.
"""

import bpy
import json
import math
import shutil
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
CHARACTERS = ROOT / "assets/characters"
SOURCE = CHARACTERS / "source"
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


SIDES = arg("--sides", "red,blue").split(",")
SIZE = int(arg("--size", "2048"))
OUT = Path(arg("--out", "")) if "--out" in ARGS else None
INPUT_DIR = Path(arg("--input-dir", "")) if "--input-dir" in ARGS else None
## Palette (materials without textures): PALETTE_GRID x PALETTE_GRID flat cells.
PALETTE_SIZE = 128
PALETTE_GRID = 4
## Space around each island in the atlas, in pixels (the bake extends this far, for mips).
PACK_MARGIN_PX = 6
BAKE_MARGIN = 6
BAKE_SAMPLES = 4
UV_NAME = "UVMap"
COMPONENT_DTYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


# --- glTF in and out ---

def read_glb(path):
    data = Path(path).read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + length])
    offset = 20 + length
    binary_length = struct.unpack_from("<I", data, offset)[0]
    return doc, data[offset + 8:offset + 8 + binary_length]


def is_optimized(path, side):
    return [m.get("name") for m in read_glb(path)[0].get("materials", [])] == [f"rifle_{side}_atlas"]


def input_glb(side):
    if INPUT_DIR is not None:
        return INPUT_DIR / f"rifle_{side}.glb"
    current = CHARACTERS / f"rifle_{side}.glb"
    keep = SOURCE / f"rifle_{side}_unoptimized.glb"
    if not is_optimized(current, side):
        shutil.copy2(current, keep)
        return keep
    if not keep.exists():
        raise RuntimeError(f"{current} is already optimized and {keep} is missing: pass --input-dir")
    return keep


def read_accessor(doc, binary, index):
    acc = doc["accessors"][index]
    view = doc["bufferViews"][acc["bufferView"]]
    dtype = np.dtype(COMPONENT_DTYPES[acc["componentType"]])
    size = COMPONENTS[acc["type"]]
    stride = view.get("byteStride", dtype.itemsize * size)
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    rows = [np.frombuffer(binary, dtype=dtype, count=size, offset=start + i * stride) for i in range(acc["count"])]
    return np.array(rows, dtype=dtype).reshape(acc["count"], size)


def gltf_pieces(doc, binary):
    """Per mesh node: its primitives joined (positions, normals, UVs, indices offset per
    primitive) and the material name of every vertex."""
    pieces = []
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        mesh = doc["meshes"][node["mesh"]]
        positions, normals, uvs, indices, materials = [], [], [], [], []
        offset = 0
        for prim in mesh["primitives"]:
            pos = read_accessor(doc, binary, prim["attributes"]["POSITION"])
            positions.append(pos)
            normals.append(read_accessor(doc, binary, prim["attributes"]["NORMAL"]))
            uvs.append(read_accessor(doc, binary, prim["attributes"]["TEXCOORD_0"]).astype(np.float64))
            indices.append(read_accessor(doc, binary, prim["indices"]).ravel().astype(np.int64) + offset)
            materials += [doc["materials"][prim["material"]]["name"]] * len(pos)
            offset += len(pos)
        pieces.append({"name": node["name"], "mesh": mesh["name"], "primitives": len(mesh["primitives"]),
                       "positions": np.concatenate(positions), "normals": np.concatenate(normals),
                       "uvs": np.concatenate(uvs), "indices": np.concatenate(indices), "materials": materials})
    return pieces


def write_glb(path, doc, pieces, images, material):
    blob = bytearray()
    views, accessors = [], []

    def add_view(data, target=None):
        while len(blob) % 4:
            blob.append(0)
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
        if target is not None:
            view["target"] = target
        blob.extend(data)
        views.append(view)
        return len(views) - 1

    def add_accessor(array, kind, target, minmax=False):
        component = {np.float32: 5126, np.uint16: 5123, np.uint32: 5125}[array.dtype.type]
        acc = {"bufferView": add_view(np.ascontiguousarray(array).tobytes(), target), "componentType": component,
               "count": len(array), "type": kind}
        if minmax:
            acc["min"] = [float(v) for v in array.min(axis=0)]
            acc["max"] = [float(v) for v in array.max(axis=0)]
        accessors.append(acc)
        return len(accessors) - 1

    meshes = {}
    for piece in pieces:
        count = len(piece["positions"])
        index_array = piece["indices"].astype(np.uint16 if count < 65536 else np.uint32)
        attributes = {"POSITION": add_accessor(piece["positions"], "VEC3", 34962, True),
                      "NORMAL": add_accessor(piece["normals"], "VEC3", 34962),
                      "TEXCOORD_0": add_accessor(piece["atlas"].astype(np.float32), "VEC2", 34962)}
        meshes[piece["mesh"]] = {"name": piece["mesh"], "primitives": [
            {"attributes": attributes, "indices": add_accessor(index_array, "SCALAR", 34963), "material": 0}]}
    gltf_images = [{"name": name, "mimeType": "image/png", "bufferView": add_view(data)} for name, data in images]
    while len(blob) % 4:
        blob.append(0)
    out = {"asset": {"version": "2.0", "generator": "tools/optimize_rifle_meshes.py (JUG-019)"},
           "scene": doc.get("scene", 0), "scenes": doc["scenes"], "nodes": doc["nodes"],
           "meshes": [meshes[m["name"]] for m in doc["meshes"]],
           "materials": [material], "textures": [{"sampler": 0, "source": i} for i in range(len(gltf_images))],
           "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
           "images": gltf_images, "accessors": accessors, "bufferViews": views,
           "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(out, separators=(",", ":")).encode("utf-8")
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as file:
        file.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(text) + 8 + len(blob)))
        file.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        file.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


# --- atlas UVs (glTF space: V down) ---

def islands(piece):
    """Triangles joined by shared vertices: lists of triangle indices."""
    tris = piece["indices"].reshape(-1, 3)
    parent = list(range(len(piece["positions"])))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for a, b, c in tris.tolist():
        ra, rb, rc = find(a), find(b), find(c)
        parent[rb] = ra
        parent[find(rc)] = ra
    groups = {}
    for t, a in enumerate(tris[:, 0].tolist()):
        groups.setdefault(find(a), []).append(t)
    return list(groups.values())


def skyline_pack(rects, scale, margin):
    """Rects (w, h) times `scale`, each with `margin` around, inside the unit square (skyline,
    bottom-left, tallest first, no rotation). Returns the corner of each one (inside its
    margin) or None if they do not fit."""
    order = sorted(range(len(rects)), key=lambda i: (-rects[i][1], -rects[i][0]))
    corners = [None] * len(rects)
    skyline = [(0.0, 0.0, 1.0)]  # (x, height, width) segments, left to right
    for i in order:
        w, h = rects[i][0] * scale + 2 * margin, rects[i][1] * scale + 2 * margin
        best = None
        for start in range(len(skyline)):
            x = skyline[start][0]
            if x + w > 1.0 + 1e-12:
                break
            top, end, reach = 0.0, start, x
            while reach < x + w - 1e-12:
                top = max(top, skyline[end][1])
                reach = skyline[end][0] + skyline[end][2]
                end += 1
            if top + h <= 1.0 and (best is None or top < best[1] - 1e-12):
                best = (x, top)
        if best is None:
            return None
        x, top = best
        corners[i] = (x + margin, top + margin)
        # Replace the covered part of the skyline by the new segment.
        new = []
        for sx, sh, sw in skyline:
            right = sx + sw
            if right <= x or sx >= x + w:
                new.append((sx, sh, sw))
                continue
            if sx < x:
                new.append((sx, sh, x - sx))
            if right > x + w:
                new.append((x + w, sh, right - (x + w)))
        new.append((x, top + h, w))
        new.sort()
        merged = []
        for segment in new:
            if merged and abs(merged[-1][1] - segment[1]) < 1e-12:
                merged[-1] = (merged[-1][0], merged[-1][1], merged[-1][2] + segment[2])
            else:
                merged.append(segment)
        skyline = merged
    return corners


def packed_atlas(pieces, report):
    """Same texel density everywhere (3D area / UV area per island), original UV shape."""
    entries = []
    degenerate = 0
    for p, piece in enumerate(pieces):
        tris = piece["indices"].reshape(-1, 3)
        pos, uv = piece["positions"].astype(np.float64), piece["uvs"]
        area3 = 0.5 * np.linalg.norm(np.cross(pos[tris[:, 1]] - pos[tris[:, 0]], pos[tris[:, 2]] - pos[tris[:, 0]]), axis=1)
        e1, e2 = uv[tris[:, 1]] - uv[tris[:, 0]], uv[tris[:, 2]] - uv[tris[:, 0]]
        area_uv = 0.5 * np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0])
        for group in islands(piece):
            vertices = np.unique(tris[group].ravel())
            a3, auv = float(area3[group].sum()), float(area_uv[group].sum())
            if auv < 1e-12 * max(a3, 1e-12) or auv < 1e-14:
                # No UV area (the texture is read at a point or along a line): the atlas gets a
                # planar projection of the island over its two longest axes. The bake reads
                # the original UVs, so the island keeps the colour it had.
                degenerate += 1
                extent = pos[vertices].max(axis=0) - pos[vertices].min(axis=0)
                axes = sorted(np.argsort(extent)[1:].tolist())
                coords, density = pos[vertices][:, axes], 1.0
                flat = True
            else:
                flat = False
                coords, density = uv[vertices], math.sqrt(a3 / auv)  # metres per UV unit
            low, high = coords.min(axis=0), coords.max(axis=0)
            size = (high - low) * density
            entries.append((p, vertices, coords, low, density, (max(size[0], 1e-4), max(size[1], 1e-4)), flat))
    margin = PACK_MARGIN_PX / SIZE
    rects = [e[5] for e in entries]
    low_scale, high_scale = 0.0, 1.0 / max(max(r) for r in rects)
    for _ in range(24):
        middle = 0.5 * (low_scale + high_scale)
        if skyline_pack(rects, middle, margin) is None:
            high_scale = middle
        else:
            low_scale = middle
    corners = skyline_pack(rects, low_scale, margin)
    for piece in pieces:
        piece["atlas"] = np.full((len(piece["positions"]), 2), np.nan)
    flat_boxes = []
    for (p, vertices, coords, low, density, rect, flat), corner in zip(entries, corners):
        pieces[p]["atlas"][vertices] = (coords - low) * density * low_scale + corner
        if flat:
            # Pixel box with its margin (glTF space, V down).
            flat_boxes.append((corner[0] - margin, corner[1] - margin,
                               corner[0] + rect[0] * low_scale + margin, corner[1] + rect[1] * low_scale + margin))
    for piece in pieces:
        if np.isnan(piece["atlas"]).any():
            raise RuntimeError(f"{piece['name']}: vertices without triangles")
    used = sum((r[0] * low_scale + 2 * margin) * (r[1] * low_scale + 2 * margin) for r in rects)
    report["atlas"] = {"kind": "baked", "size": SIZE, "islands": len(entries), "degenerate_islands": degenerate,
                       "texels_per_metre": round(low_scale * SIZE, 1), "coverage": round(used, 3)}
    return flat_boxes


def palette_cells(materials):
    if len(materials) > PALETTE_GRID * PALETTE_GRID:
        raise RuntimeError(f"{len(materials)} materials do not fit in the palette")
    return {mat.name: (i % PALETTE_GRID, i // PALETTE_GRID) for i, mat in enumerate(materials)}


def palette_atlas(pieces, cells):
    for piece in pieces:
        # Image row 0 is the top in glTF (V down): cell (column, row) from the top.
        piece["atlas"] = np.array([((cells[m][0] + 0.5) / PALETTE_GRID, (cells[m][1] + 0.5) / PALETTE_GRID)
                                   for m in piece["materials"]])


# --- Blender: bake ---

def select_only(objects, active):
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = active


def principled(mat):
    return next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def output(mat):
    outputs = [n for n in mat.node_tree.nodes if n.type == "OUTPUT_MATERIAL"]
    return next((n for n in outputs if n.is_active_output), outputs[0])


def has_textures(materials):
    return any(n.type == "TEX_IMAGE" and n.image is not None
               for mat in materials for n in mat.node_tree.nodes)


def new_image(name, size, color, non_color):
    image = bpy.data.images.new(name, size, size, alpha=False, float_buffer=False)
    image.generated_color = color
    image.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return image


def set_blender_atlas(ob, piece):
    """The atlas as a new, active UV map of the imported object (the importer makes one face
    per triangle, in index order: checked through the corner positions)."""
    me = ob.data
    indices = piece["indices"]
    if len(me.loops) != len(indices) or any(len(p.vertices) != 3 for p in me.polygons):
        raise RuntimeError(f"{ob.name}: the imported mesh does not follow the glTF triangles")
    loop_vertex = np.empty(len(me.loops), dtype=np.int64)
    me.loops.foreach_get("vertex_index", loop_vertex)
    co = np.empty(len(me.vertices) * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)[loop_vertex]
    expected = piece["positions"][indices]
    # Blender is Z up: (x, y, z) in glTF is (x, -z, y).
    gap = float(np.abs(co - np.stack([expected[:, 0], -expected[:, 2], expected[:, 1]], axis=1)).max())
    if gap > 1e-6:
        raise RuntimeError(f"{ob.name}: loop positions differ from the glTF corners by {gap}")
    source = me.uv_layers[UV_NAME]
    for layer in me.uv_layers:
        layer.active_render = layer == source
    atlas = me.uv_layers.new(name="Atlas")
    me.uv_layers.active = atlas
    uv = piece["atlas"][indices].astype(np.float32)
    uv[:, 1] = 1.0 - uv[:, 1]
    atlas.data.foreach_set("uv", uv.ravel())


def bake(meshes, materials, image, bake_type, **kwargs):
    for mat in materials:
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.name = "_bake_target"
        node.image = image
        for other in mat.node_tree.nodes:
            other.select = False
        node.select = True
        mat.node_tree.nodes.active = node
    select_only(meshes, meshes[0])
    bpy.ops.object.bake(type=bake_type, margin=BAKE_MARGIN, margin_type="EXTEND", use_clear=True, **kwargs)
    for mat in materials:
        mat.node_tree.nodes.remove(mat.node_tree.nodes["_bake_target"])


def bake_emission(meshes, materials, image, source_of):
    """Bakes, as emission, what `source_of(material)` gives: a socket or a constant RGBA."""
    restore = []
    for mat in materials:
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        surface = output(mat).inputs["Surface"]
        previous = surface.links[0].from_socket if surface.is_linked else None
        emit = nodes.new("ShaderNodeEmission")
        emit.name = "_bake_emit"
        source = source_of(mat)
        if isinstance(source, bpy.types.NodeSocket):
            links.new(source, emit.inputs["Color"])
        else:
            emit.inputs["Color"].default_value = source
        links.new(emit.outputs["Emission"], surface)
        restore.append((mat, previous))
    bake(meshes, materials, image, "EMIT")
    for mat, previous in restore:
        if previous is not None:
            mat.node_tree.links.new(previous, output(mat).inputs["Surface"])
        mat.node_tree.nodes.remove(mat.node_tree.nodes["_bake_emit"])


def principled_input(socket_name):
    def source(mat):
        socket = principled(mat).inputs[socket_name]
        if socket.is_linked:
            return socket.links[0].from_socket
        value = socket.default_value
        return tuple(value) if hasattr(value, "__len__") else (value, value, value, 1.0)
    return source


def normal_texture(mat):
    """The raw colour of the material's tangent normal map (flat without one)."""
    normal = principled(mat).inputs["Normal"]
    if normal.is_linked and normal.links[0].from_node.type == "NORMAL_MAP":
        colour = normal.links[0].from_node.inputs["Color"]
        if colour.is_linked:
            return colour.links[0].from_socket
    return (0.5, 0.5, 1.0, 1.0)


def pixels(image):
    buffer = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(buffer)
    return buffer.reshape(-1, 4)


def orm_image(name, size, roughness, metallic):
    # glTF metallicRoughness: R occlusion (1), G roughness, B metallic.
    orm = new_image(name, size, (1.0, 0.5, 0.0, 1.0), True)
    out = np.ones((size * size, 4), dtype=np.float32)
    out[:, 1] = roughness
    out[:, 2] = metallic
    orm.pixels.foreach_set(out.ravel())
    return orm


def baked_images(side, meshes, materials, flat_boxes):
    # The original materials read the original UVs (the active render map); the bake writes
    # through the active one, the atlas.
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = BAKE_SAMPLES
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    color = new_image(f"rifle_{side}_atlas_color", SIZE, (0.5, 0.5, 0.5, 1.0), False)
    bake_emission(meshes, materials, color, principled_input("Base Color"))
    rough = new_image("_rough", SIZE, (0.5, 0.5, 0.5, 1.0), True)
    bake_emission(meshes, materials, rough, principled_input("Roughness"))
    metal = new_image("_metal", SIZE, (0.0, 0.0, 0.0, 1.0), True)
    bake_emission(meshes, materials, metal, principled_input("Metallic"))
    # The atlas islands are the original UV islands scaled and moved, without rotation or
    # mirroring, so their tangent frame (MikkTSpace, here and in Godot) is the original one:
    # the tangent normal map is copied as it is, not re-baked through world space (that
    # turned the slivers whose vertex normals disagree into noise).
    normal = new_image(f"rifle_{side}_atlas_normal", SIZE, (0.5, 0.5, 1.0, 1.0), True)
    bake_emission(meshes, materials, normal, normal_texture)
    # Islands without UV area had no usable tangent frame in the original (the normal map was
    # read at one point, with a degenerate frame): flat relief there.
    flat = pixels(normal).reshape(SIZE, SIZE, 4)
    for u0, v0, u1, v1 in flat_boxes:
        rows = slice(max(0, int((1.0 - v1) * SIZE)), min(SIZE, int(math.ceil((1.0 - v0) * SIZE))))
        cols = slice(max(0, int(u0 * SIZE)), min(SIZE, int(math.ceil(u1 * SIZE))))
        flat[rows, cols] = (0.5, 0.5, 1.0, 1.0)
    normal.pixels.foreach_set(flat.ravel())
    orm = orm_image(f"rifle_{side}_atlas_orm", SIZE, pixels(rough)[:, 0], pixels(metal)[:, 0])
    bpy.data.images.remove(rough)
    bpy.data.images.remove(metal)
    scene.render.engine = "BLENDER_EEVEE"
    return color, orm, normal


def srgb(linear):
    linear = max(0.0, min(1.0, linear))
    return linear * 12.92 if linear <= 0.0031308 else 1.055 * linear ** (1.0 / 2.4) - 0.055


def palette_images(side, materials, cells, report):
    cell = PALETTE_SIZE // PALETTE_GRID
    # Blender rows go up from the bottom: glTF row r (from the top) is Blender row GRID-1-r.
    color_px = np.zeros((PALETTE_SIZE, PALETTE_SIZE, 4), dtype=np.float32)
    color_px[..., 3] = 1.0
    rough_px = np.full((PALETTE_SIZE, PALETTE_SIZE), 0.5, dtype=np.float32)
    metal_px = np.zeros((PALETTE_SIZE, PALETTE_SIZE), dtype=np.float32)
    report_cells = {}
    for mat in materials:
        bsdf = principled(mat)
        for name in ("Base Color", "Metallic", "Roughness"):
            if bsdf.inputs[name].is_linked:
                raise RuntimeError(f"{mat.name}: {name} is not a plain value")
        column, row = cells[mat.name]
        rows = slice((PALETTE_GRID - 1 - row) * cell, (PALETTE_GRID - row) * cell)
        cols = slice(column * cell, (column + 1) * cell)
        base = bsdf.inputs["Base Color"].default_value
        # A byte sRGB image stores encoded values: the factors are linear.
        color_px[rows, cols, 0:3] = [srgb(base[0]), srgb(base[1]), srgb(base[2])]
        rough_px[rows, cols] = bsdf.inputs["Roughness"].default_value
        metal_px[rows, cols] = bsdf.inputs["Metallic"].default_value
        report_cells[mat.name] = {"cell": [column, row], "base_linear": [round(c, 5) for c in base[0:3]],
                                  "metallic": round(bsdf.inputs["Metallic"].default_value, 4),
                                  "roughness": round(bsdf.inputs["Roughness"].default_value, 4)}
    color = new_image(f"rifle_{side}_atlas_color", PALETTE_SIZE, (0.5, 0.5, 0.5, 1.0), False)
    color.pixels.foreach_set(color_px.ravel())
    orm = orm_image(f"rifle_{side}_atlas_orm", PALETTE_SIZE, rough_px.ravel(), metal_px.ravel())
    report["atlas"] = {"kind": "palette", "size": PALETTE_SIZE, "cells": report_cells}
    return color, orm, None


def atlas_material(side, color, orm, normal):
    mat = bpy.data.materials.new(f"rifle_{side}_atlas")
    mat.use_nodes = True
    mat.use_backface_culling = False  # the originals are double sided
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = color
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    orm_tex = nodes.new("ShaderNodeTexImage")
    orm_tex.image = orm
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(orm_tex.outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
    links.new(split.outputs["Blue"], bsdf.inputs["Metallic"])
    if normal is not None:
        normal_tex = nodes.new("ShaderNodeTexImage")
        normal_tex.image = normal
        normal_map = nodes.new("ShaderNodeNormalMap")
        links.new(normal_tex.outputs["Color"], normal_map.inputs["Color"])
        links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def optimize(side):
    source = input_glb(side)
    doc, binary = read_glb(source)
    pieces = gltf_pieces(doc, binary)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source), merge_vertices=False, import_shading="NORMALS")
    objects = {ob.name: ob for ob in bpy.context.scene.objects if ob.type == "MESH"}
    meshes = [objects[piece["name"]] for piece in pieces]
    materials = []
    for ob in meshes:
        for slot in ob.material_slots:
            if slot.material and slot.material not in materials:
                materials.append(slot.material)
    report = {"side": side, "input": str(source), "materials_before": [m.name for m in materials],
              "images_before": sorted({f"{n.image.name} {n.image.size[0]}x{n.image.size[1]}"
                                       for m in materials for n in m.node_tree.nodes
                                       if n.type == "TEX_IMAGE" and n.image is not None}),
              "pieces": {p["name"]: {"mesh": p["mesh"], "vertices": len(p["positions"]),
                                     "triangles": len(p["indices"]) // 3, "primitives_before": p["primitives"]}
                         for p in pieces}}

    if has_textures(materials):
        flat_boxes = packed_atlas(pieces, report)
        for ob, piece in zip(meshes, pieces):
            set_blender_atlas(ob, piece)
        color, orm, normal = baked_images(side, meshes, materials, flat_boxes)
    else:
        cells = palette_cells(materials)
        palette_atlas(pieces, cells)
        for ob, piece in zip(meshes, pieces):
            set_blender_atlas(ob, piece)
        color, orm, normal = palette_images(side, materials, cells, report)
    out_dir = (OUT if OUT is not None else SOURCE).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    images = []
    for image in (color, orm, normal):
        if image is not None:
            file = out_dir / f"{image.name}.png"
            image.filepath_raw = str(file)
            image.file_format = "PNG"
            image.save()
            if not file.exists():
                raise RuntimeError(f"{file} was not written")
            image.pack()
            images.append((image.name, file.read_bytes()))

    texture = {"baseColorTexture": {"index": 0}, "metallicRoughnessTexture": {"index": 1}}
    material = {"name": f"rifle_{side}_atlas", "doubleSided": True, "pbrMetallicRoughness": texture}
    if normal is not None:
        material["normalTexture"] = {"index": 2}
    glb_dir = (OUT if OUT is not None else CHARACTERS).resolve()
    write_glb(glb_dir / f"rifle_{side}.glb", doc, pieces, images, material)

    # Review copy in Blender with the single material and the atlas UV.
    mat = atlas_material(side, color, orm, normal)
    for ob in meshes:
        ob.data.materials.clear()
        ob.data.materials.append(mat)
        for poly in ob.data.polygons:
            poly.material_index = 0
        for layer in [l for l in ob.data.uv_layers if l.name != "Atlas"]:
            ob.data.uv_layers.remove(layer)
        ob.data.uv_layers["Atlas"].name = UV_NAME
    report["materials_after"] = [mat.name]
    report["images_after"] = [f"{i.name} {i.size[0]}x{i.size[1]}" for i in (color, orm, normal) if i is not None]
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"rifle_{side}_lod.blend"))
    print("OPTIMIZE_RIFLE", json.dumps(report))
    (out_dir / f"optimize_rifle_{side}.json").write_text(json.dumps(report, indent=2), encoding="utf-8")


for side in SIDES:
    optimize(side)
