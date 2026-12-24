"""JUG-019 (D196): lighter soldier bodies for the RTS camera.

Run after build_prone_compressed.py (it reads and rewrites the same sources):
  blender --background --factory-startup --python-exit-code 1 --python tools/optimize_soldier_meshes.py -- [--ratio 0.7] [--size 2048] [--sides blue,red] [--out DIR]

For each body mesh of source/soldier_<side>.blend (the rifle pieces are left alone):
1. Collapse-decimate the unprotected faces to --ratio; vertices weighted to Head, Neck and the hands
   keep their detail (face and grip are what the camera reads), and so do small materials
   (tapes, stripes, eyes), the borders between materials, open borders and where a part lies within
   LAYER_CONTACT of another (layered clothes).
2. Copy the custom normals back from the untouched mesh, so the shading stays the same.
3. Copy the original UVs to a new map, give every island the same texel density and pack
   the islands of the whole body into one square (no overlaps).
4. Bake base colour, roughness and, when the materials have normal maps, tangent normals from
   the original materials into one --size atlas per model (Cycles, margin extended for mips).
5. Replace every body material by a single one using those images and keep only the new UV.

The rig, weights, actions and rifles are not touched. Without --out soldier_<side>.glb is exported with the same settings as build_prone_compressed.py;
with --out both go there instead (review). The source .blend is never written: the result is
saved as source/soldier_<side>_lod.blend, so the script can be rerun after the pipeline.
Originals: assets/characters/backup_original_2026-10-28.
"""

import bpy
import json
import sys
from pathlib import Path

import numpy as np
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


RATIO = float(arg("--ratio", "0.7"))
## Diagnóstico: sin hornear el relieve (para separar defectos del atlas y de la malla).
NO_NORMAL = "--no-normal" in ARGS
SIZE = int(arg("--size", "2048"))
SIDES = arg("--sides", "blue,red").split(",")
OUT = Path(arg("--out", "")) if "--out" in ARGS else None
## Bones whose vertices are not decimated (weights summed, clamped to 1).
KEEP_GROUPS = ("Head", "Neck", "Hand.L", "Hand.R")
## Materials with fewer faces than this in a part (tapes, stripes, eyes) are not decimated.
SMALL_MATERIAL_FACES = 150
## Vertices nearer than this to another body part (a layer of clothing over another) are kept:
## decimated, the outer layer sinks and the inner one shows through.
LAYER_CONTACT = 0.02
PACK_MARGIN = 0.004
BAKE_MARGIN = 8
BAKE_SAMPLES = 4


def body_meshes(scene):
    return [ob for ob in scene.objects if ob.type == "MESH"
            and not any(g.name in ("Weapon", "Magazine") for g in ob.vertex_groups)]


def triangles(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def select_only(objects, active):
    bpy.ops.object.mode_set(mode="OBJECT") if bpy.context.object and bpy.context.object.mode != "OBJECT" else None
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = active


def apply_first(ob, modifier):
    select_only([ob], ob)
    bpy.ops.object.modifier_move_to_index(modifier=modifier.name, index=0)
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def contact_vertices(ob, others):
    """Vertices of `ob` closer than LAYER_CONTACT to another body part (layered clothes)."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    trees = [BVHTree.FromObject(other, depsgraph) for other in others]
    to_world = ob.matrix_world
    touching = set()
    for v in ob.data.vertices:
        point = to_world @ v.co
        for other, tree in zip(others, trees):
            hit = tree.find_nearest(other.matrix_world.inverted() @ point, LAYER_CONTACT)
            if hit[0] is not None:
                touching.add(v.index)
                break
    return touching


def keep_group(ob, others):
    keep = ob.vertex_groups.new(name="_lod_keep")
    me = ob.data
    indices = {ob.vertex_groups[name].index for name in KEEP_GROUPS if name in ob.vertex_groups}
    weights = [min(1.0, sum(g.weight for g in v.groups if g.group in indices)) for v in me.vertices]
    # Cintas, franjas y ojos (materiales con pocas caras en la pieza) y los bordes entre
    # materiales: sin ellos la reducción deja picos en los contornos.
    counts = {}
    for poly in me.polygons:
        counts[poly.material_index] = counts.get(poly.material_index, 0) + 1
    edge_materials = {}
    for poly in me.polygons:
        small = counts[poly.material_index] < SMALL_MATERIAL_FACES
        for key in poly.edge_keys:
            edge_materials.setdefault(key, set()).add(poly.material_index)
        if small:
            for index in poly.vertices:
                weights[index] = 1.0
    edge_faces = {}
    for poly in me.polygons:
        for key in poly.edge_keys:
            edge_faces[key] = edge_faces.get(key, 0) + 1
    for key, materials in edge_materials.items():
        # Bordes entre materiales y bordes abiertos (puntas de correas, bordes de tela).
        if len(materials) > 1 or edge_faces[key] == 1:
            weights[key[0]] = weights[key[1]] = 1.0
    for index in contact_vertices(ob, others):
        weights[index] = 1.0
    for index, w in enumerate(weights):
        if w > 0.0:
            keep.add([index], w, "REPLACE")
    return keep


def decimate(ob, reference, others):
    keep = keep_group(ob, others)
    mod = ob.modifiers.new("_lod_decimate", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    # RATIO se aplica a las caras libres; si no, lo protegido concentra la reducción en el resto.
    weights = {}
    for v in ob.data.vertices:
        for g in v.groups:
            if g.group == keep.index:
                weights[v.index] = g.weight
    kept = sum(1 for poly in ob.data.polygons if all(weights.get(i, 0.0) >= 1.0 for i in poly.vertices))
    kept_fraction = kept / max(len(ob.data.polygons), 1)
    mod.ratio = kept_fraction + (1.0 - kept_fraction) * RATIO
    # Collapse: weight 1 is decimated fully, 0 kept; inverted, the kept bones stay.
    mod.vertex_group = keep.name
    mod.invert_vertex_group = True
    mod.vertex_group_factor = 1.0
    apply_first(ob, mod)
    ob.vertex_groups.remove(ob.vertex_groups["_lod_keep"])
    transfer = ob.modifiers.new("_lod_normals", "DATA_TRANSFER")
    transfer.object = reference
    transfer.use_loop_data = True
    transfer.data_types_loops = {"CUSTOM_NORMAL"}
    transfer.loop_mapping = "POLYINTERP_NEAREST"
    apply_first(ob, transfer)


def pack_atlas_uv(meshes):
    for ob in meshes:
        source = ob.data.uv_layers.active_render or ob.data.uv_layers.active
        for layer in ob.data.uv_layers:
            layer.active_render = layer == source
        ob.data.uv_layers.active = source
        atlas = ob.data.uv_layers.new(name="Atlas")
        ob.data.uv_layers.active = atlas
    select_only(meshes, meshes[0])
    bpy.context.scene.tool_settings.use_uv_select_sync = True
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    # Misma densidad de textura en todo el cuerpo (si no, piezas chicas con su textura entera,
    # como los ojos, ocupan tanto como el uniforme).
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM", rotate=True, scale=True,
                            margin_method="FRACTION", margin=PACK_MARGIN, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")


def has_normal_maps(materials):
    for mat in materials:
        for node in mat.node_tree.nodes:
            if node.type == "NORMAL_MAP" and node.inputs["Color"].is_linked:
                return True
    return False


def new_image(name, color, non_color):
    image = bpy.data.images.new(name, SIZE, SIZE, alpha=False, float_buffer=False)
    image.generated_color = color
    image.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return image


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


def atlas_material(side, color, orm, normal):
    mat = bpy.data.materials.new(f"soldier_{side}_atlas")
    mat.use_nodes = True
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
    source = ROOT / "assets/characters/source" / f"soldier_{side}.blend"
    bpy.ops.wm.open_mainfile(filepath=str(source))
    scene = bpy.context.scene
    rig = bpy.data.objects["InfantryRig"]
    rig_action = rig.animation_data.action if rig.animation_data else None
    meshes = body_meshes(scene)
    report = {"side": side, "ratio": RATIO, "size": SIZE, "parts": {}}
    materials = []
    for ob in meshes:
        for slot in ob.material_slots:
            if slot.material and slot.material not in materials:
                materials.append(slot.material)
    before = sum(triangles(ob) for ob in meshes)
    for ob in meshes:
        reference = ob.copy()
        reference.data = ob.data.copy()
        reference.modifiers.clear()
        scene.collection.objects.link(reference)
        tris = triangles(ob)
        decimate(ob, reference, [other for other in meshes if other is not ob])
        report["parts"][ob.name] = [tris, triangles(ob)]
        bpy.data.objects.remove(reference)
    report["triangles"] = [before, sum(triangles(ob) for ob in meshes)]
    report["materials_before"] = [m.name for m in materials]

    pack_atlas_uv(meshes)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = BAKE_SAMPLES
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    color = new_image(f"soldier_{side}_atlas_color", (0.5, 0.5, 0.5, 1.0), False)
    bake(meshes, materials, color, "DIFFUSE", pass_filter={"COLOR"})
    roughness = new_image(f"_soldier_{side}_roughness", (0.5, 0.5, 0.5, 1.0), True)
    bake(meshes, materials, roughness, "ROUGHNESS")
    normal = None
    if has_normal_maps(materials) and not NO_NORMAL:
        normal = new_image(f"soldier_{side}_atlas_normal", (0.5, 0.5, 1.0, 1.0), True)
        bake(meshes, materials, normal, "NORMAL", normal_space="TANGENT")
    # glTF metallicRoughness: R occlusion (1), G roughness, B metallic (0 en estos cuerpos).
    orm = new_image(f"soldier_{side}_atlas_orm", (1.0, 0.5, 0.0, 1.0), True)
    pixels = np.empty(SIZE * SIZE * 4, dtype=np.float32)
    roughness.pixels.foreach_get(pixels)
    pixels = pixels.reshape(-1, 4)
    out = np.zeros_like(pixels)
    out[:, 0] = 1.0
    out[:, 1] = pixels[:, 0]
    out[:, 3] = 1.0
    orm.pixels.foreach_set(out.ravel())
    bpy.data.images.remove(roughness)
    out_dir = OUT if OUT is not None else ROOT / "assets/characters/source"
    out_dir.mkdir(parents=True, exist_ok=True)
    for image in (color, orm, normal):
        if image is not None:
            image.filepath_raw = str(out_dir / f"{image.name}.png")
            image.file_format = "PNG"
            image.save()
            image.pack()

    mat = atlas_material(side, color, orm, normal)
    for ob in meshes:
        ob.data.materials.clear()
        ob.data.materials.append(mat)
        for poly in ob.data.polygons:
            poly.material_index = 0
        for layer in [l for l in ob.data.uv_layers if l.name != "Atlas"]:
            ob.data.uv_layers.remove(layer)
        ob.data.uv_layers["Atlas"].name = "UVMap"
        ob.data.uv_layers[0].active_render = True
    for old in materials:
        if old.users == 0:
            bpy.data.materials.remove(old)
    report["materials_after"] = [mat.name]
    scene.render.engine = "BLENDER_EEVEE"
    if rig.animation_data:
        rig.animation_data.action = rig_action

    glb_dir = OUT if OUT is not None else ROOT / "assets/characters"
    blend_out = (OUT if OUT is not None else source.parent) / f"soldier_{side}_lod.blend"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_out))
    # Same selection and settings as build_prone_compressed.py: rig and body, no rifles.
    rifles = [ob for ob in scene.objects if ob.type == "MESH" and ob not in meshes]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in scene.objects:
        if ob not in rifles and ob.type in ("ARMATURE", "MESH"):
            ob.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(glb_dir / f"soldier_{side}.glb"),
        export_format="GLB", use_selection=True, export_apply=False, export_animations=True,
        export_nla_strips=True, export_def_bones=True, export_materials="EXPORT", export_yup=True)
    print("OPTIMIZE_SOLDIER", json.dumps(report))
    (out_dir / f"optimize_{side}.json").write_text(json.dumps(report, indent=2), encoding="utf-8")


for side in SIDES:
    optimize(side)
