"""ART-011 (D148): the team rifles from the user's models, for tools/build_soldiers.py.

Red: the tuned AK-74 (an OBJ in a zip, PBR textures beside it). Blue: the AK-24 (a .blend
with plain colours and loose display pieces, left out). Each one is turned to point its
muzzle to the front (-Y), scaled to its real length and split in three pieces that the game
tells apart by name: `Magazine` (it comes out in the reload), `Muzzle` (the tip of the
barrel: WeaponProp takes the muzzle from it) and `Rifle body` (the rest). `prepare` leaves
them with the butt at the origin and returns where the hands hold the rifle and where the
magazine and the sights are, in the builder's written frame (+X on the soldier's right),
relative to the butt.
"""

import bpy
import math
import tempfile
import zipfile
from pathlib import Path
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
WEAPONS = {
    "red": {
        "path": ROOT / "modelos_3d" / "armas" / "rojo" / "ak74_tuning" / "source" / "ak74tuning.zip",
        "textures": ROOT / "modelos_3d" / "armas" / "rojo" / "ak74_tuning" / "textures",
        # Model axis the muzzle points along, and overall length (m): an AK-74 with a
        # folding tube stock.
        "muzzle_axis": Vector((-1.0, 0.0, 0.0)),
        "length": 0.92,
        "magazine": ["Cube.001_Cube"],
        "grip": "Cube.006_Cube.018",
        "handguard": "Lanthanotus_AK_p1",
        # D149: the support hand holds the vertical foregrip on the handguard's rail.
        "foregrip": "zenitco_pk6",
        "support_at": 0.2,
        # Line of sight over the bore (rear sight notch), m.
        "sight_height": 0.055,
        "drop": [],
    },
    "blue": {
        "path": ROOT / "modelos_3d" / "armas" / "azul" / "m23" / "source" / "ak24.blend",
        "textures": None,
        "muzzle_axis": Vector((1.0, 0.0, 0.0)),
        # AK-24 with an 11.5 in barrel and an AR stock.
        "length": 0.80,
        "magazine": ["55645 ar15 30rnd mag empty (pmag)"],
        "grip": "ak24 grip",
        "handguard": "ak24 handguard",
        # Where along the handguard (0: rear, 1: front) the support hand holds it. D149: well
        # forward (the user: «el agarre es mucho más adelante»).
        "support_at": 0.5,
        "sight_height": 0.065,
        # Display pieces beside the rifle: a loaded magazine, a round and a case.
        "drop": ["55645", "55645 ar15 30rnd mag (pmag)", "55645 case"],
    },
}
## Triangles of the rifle without the magazine, and of the magazine.
BODY_TRIANGLES = 5000
MAGAZINE_TRIANGLES = 700
TEXTURE_SIZE = 1024
## The `Muzzle` piece: the last MUZZLE_DEPTH metres of the barrel.
MUZZLE_DEPTH = 0.03


def _import(side):
    config = WEAPONS[side]
    before = set(bpy.data.objects)
    path = config["path"]
    if path.suffix == ".zip":
        folder = Path(tempfile.mkdtemp(prefix="weapon_"))
        with zipfile.ZipFile(path) as archive:
            name = next(n for n in archive.namelist() if n.lower().endswith(".obj"))
            archive.extract(name, folder)
        bpy.ops.wm.obj_import(filepath=str(folder / name))
    else:
        with bpy.data.libraries.load(str(path), link=False) as (source, target):
            target.objects = [name for name in source.objects]
        for ob in target.objects:
            if ob is not None:
                bpy.context.collection.objects.link(ob)
    new = [ob for ob in bpy.data.objects if ob not in before]
    for ob in [ob for ob in new if ob.type != "MESH" or ob.name in config["drop"]]:
        bpy.data.objects.remove(ob, do_unlink=True)
    # Objects appended from a library have no world matrix until the scene is evaluated.
    bpy.context.view_layer.update()
    return [ob for ob in bpy.data.objects if ob not in before]


def _pbr_materials(meshes, folder):
    """The OBJ comes without its .mtl: each material gets the images named after it
    (`<material>_Base_color.jpg`, …). The normal maps are DirectX ones: green is flipped."""
    if folder is None:
        return
    for material in {m for ob in meshes for m in ob.data.materials if m}:
        material.use_nodes = True
        nodes = material.node_tree.nodes
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        for suffix, socket in (("Base_color", "Base Color"), ("Metallic", "Metallic"),
                               ("Roughness", "Roughness"), ("Normal_DirectX", "Normal")):
            file = folder / f"{material.name}_{suffix}.jpg"
            if not file.exists():
                continue
            image = bpy.data.images.load(str(file))
            if suffix != "Base_color":
                image.colorspace_settings.name = "Non-Color"
            width, height = image.size
            if max(width, height) > TEXTURE_SIZE:
                image.scale(TEXTURE_SIZE, TEXTURE_SIZE)
            if suffix == "Normal_DirectX":
                pixels = list(image.pixels)
                for i in range(1, len(pixels), 4):
                    pixels[i] = 1.0 - pixels[i]
                image.pixels = pixels
            image.pack()
            texture = nodes.new("ShaderNodeTexImage")
            texture.image = image
            if socket == "Normal":
                normal = nodes.new("ShaderNodeNormalMap")
                material.node_tree.links.new(texture.outputs["Color"], normal.inputs["Color"])
                material.node_tree.links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
            else:
                material.node_tree.links.new(texture.outputs["Color"], bsdf.inputs[socket])
            if socket == "Base Color":
                material.diffuse_color = (0.3, 0.3, 0.3, 1.0)


def _points(obs):
    return [ob.matrix_world @ v.co for ob in obs for v in ob.data.vertices]


def _select(obs):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def _decimate(ob, triangles):
    count = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if count <= triangles:
        return count
    _select([ob])
    modifier = ob.modifiers.new("Budget", "DECIMATE")
    modifier.ratio = triangles / count
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def _principal_axis(points):
    """Unit direction of the longest spread of `points` (power iteration on the covariance)."""
    centre = sum(points, Vector()) / len(points)
    cov = Matrix(((0.0,) * 3,) * 3)
    for p in points:
        d = p - centre
        for i in range(3):
            for j in range(3):
                cov[i][j] += d[i] * d[j]
    axis = Vector((0.0, 0.3, -1.0)).normalized()
    for _ in range(30):
        axis = (cov @ axis).normalized()
    return centre, axis


def prepare(side):
    """Builds the rifle of `side` (Blender objects, butt at the origin, muzzle toward -Y) and
    returns {"objects": {"body", "magazine", "muzzle"}, and in the written frame relative to
    the butt centre: "muzzle", "grip" (right hand: point and axis of the pistol grip, top
    down), "support" (left hand: under the handguard, or on the vertical foregrip if the
    rifle has one: "support_kind"), "magazine" (centre), "magazine_top"
    (where it enters the receiver), "sight" (rear sight, on the line of sight)}."""
    config = WEAPONS[side]
    meshes = _import(side)
    _pbr_materials(meshes, config["textures"])
    # Turn the muzzle to -Y and scale to the real length.
    axis = config["muzzle_axis"]
    points = _points(meshes)
    along = [p.dot(axis) for p in points]
    scale = config["length"] / (max(along) - min(along))
    placement = Matrix.Scale(scale, 4) @ axis.rotation_difference(Vector((0.0, -1.0, 0.0))).to_matrix().to_4x4()
    for ob in meshes:
        if ob.data.users > 1:
            ob.data = ob.data.copy()
        ob.data.transform(placement @ ob.matrix_world)
        ob.matrix_world = Matrix.Identity(4)
        ob.parent = None
    points = _points(meshes)
    back = max(p.y for p in points)
    rear = [p for p in points if p.y > back - 0.02]
    butt = Vector((0.0, back, sum(p.z for p in rear) / len(rear)))
    for ob in meshes:
        ob.data.transform(Matrix.Translation(-butt))
    by_name = {ob.name: ob for ob in meshes}
    front = min(p.y for p in _points(meshes))
    tip = [p for p in _points(meshes) if p.y < front + 0.01]
    muzzle = sum(tip, Vector()) / len(tip)
    centre, grip_axis = _principal_axis(_points([by_name[config["grip"]]]))
    if grip_axis.z > 0.0:
        grip_axis = -grip_axis
    grip_points = _points([by_name[config["grip"]]])
    top = max(p.dot(-grip_axis) for p in grip_points)
    bottom = min(p.dot(-grip_axis) for p in grip_points)
    # A high grip: the hand's centre a third of the way down from the top.
    grip = centre + grip_axis * ((centre.dot(-grip_axis) - top) + (top - bottom) * 0.35)
    guard = _points([by_name[config["handguard"]]])
    rear_y, front_y = max(p.y for p in guard), min(p.y for p in guard)
    support_y = rear_y + (front_y - rear_y) * config["support_at"]
    near = [p for p in guard if abs(p.y - support_y) < 0.02]
    support = Vector((0.0, support_y, min(p.z for p in near)))
    support_kind = "handguard"
    if config.get("foregrip"):
        # D149: a vertical foregrip, held like the pistol grip: high, a third of the way down.
        foregrip = _points([by_name[config["foregrip"]]])
        top, bottom = max(p.z for p in foregrip), min(p.z for p in foregrip)
        support = Vector((0.0, sum(p.y for p in foregrip) / len(foregrip), top - (top - bottom) * 0.35))
        support_kind = "foregrip"
    magazines = [by_name[n] for n in config["magazine"]]
    _select(magazines)
    bpy.ops.object.join()
    magazine = bpy.context.view_layer.objects.active
    magazine.name = "Magazine"
    mag_points = _points([magazine])
    mag_centre = sum(mag_points, Vector()) / len(mag_points)
    high = max(p.z for p in mag_points)
    mag_top = [p for p in mag_points if p.z > high - 0.02]
    magazine_top = sum(mag_top, Vector()) / len(mag_top)
    body = [ob for ob in meshes if ob not in magazines]
    _select(body)
    bpy.ops.object.join()
    body = bpy.context.view_layer.objects.active
    body.name = "Rifle body"
    # The muzzle: the faces at the very front, split into their own piece.
    _select([body])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for polygon in body.data.polygons:
        polygon.select = all(body.data.vertices[i].co.y < front + MUZZLE_DEPTH for i in polygon.vertices)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    muzzle_piece = next(ob for ob in bpy.context.selected_objects if ob is not body)
    muzzle_piece.name = "Muzzle"
    triangles = _decimate(body, BODY_TRIANGLES) + _decimate(magazine, MAGAZINE_TRIANGLES)
    # The line of sight runs parallel to the bore: only its height matters.
    sight = Vector((0.0, grip.y, muzzle.z + config["sight_height"]))

    def written(v):
        return (-v.x, v.y, v.z)

    print(f"ART11 {side} rifle: scale {scale:.4f}, {triangles} triangles, muzzle {written(muzzle)}, "
          f"grip {tuple(round(c, 3) for c in written(grip))}, support {tuple(round(c, 3) for c in written(support))}, "
          f"magazine {tuple(round(c, 3) for c in written(mag_centre))}")
    return {"objects": {"body": body, "magazine": magazine, "muzzle": muzzle_piece},
            "muzzle": written(muzzle), "grip": written(grip), "grip_axis": written(grip_axis),
            "support": written(support), "support_kind": support_kind, "magazine": written(mag_centre), "magazine_top": written(magazine_top),
            "sight": written(sight)}
