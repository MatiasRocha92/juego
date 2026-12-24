"""ART-010 (D146): an imported, Mixamo-rigged soldier on the game's skeleton.

Used by tools/build_soldiers.py (Blender 5.2). The model is turned to face the front (-Y),
scaled so its hip joints are at the height of ours and put on the ground. Its own armature
then poses it in the game's rest pose (aiming the rifle, hands closed on it) and the pose is
applied to the meshes. Mixamo's vertex groups are summed into the game's bones and the
armature is removed: the game's rig is built on the joints measured here
(`prepare` returns them in the builder's written frame, +X on the soldier's right) and plays
the same actions. The meshes are decimated to TRIANGLE_BUDGET and their textures scaled down
to TEXTURE_SIZE.
"""

import bpy
import difflib
import math
import re
from collections import defaultdict
from pathlib import Path
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
MODELS = {
    "red": ROOT / "modelos_3d" / "soldados" / "ruso" / "russian-vdv-paratrooper" / "source" / "improvvdv.glb",
    "blue": ROOT / "modelos_3d" / "soldados" / "ucraniano" / "azov" / "source" / "Warrior Idle.fbx",
}
## Height of the hip joints over the ground: the game's rig (build_soldiers.HIP_JOINT_HEIGHT),
## so the stepping cycles (D118) land the feet the same way.
HIP_JOINT_HEIGHT = 0.95
## Triangles per soldier, and the most one mesh keeps before the whole set is scaled down.
TRIANGLE_BUDGET = 12000
MESH_TRIANGLE_CAP = 3500
TEXTURE_SIZE = 1024
## Image files the models name differently from the ones shipped next to them (Azov).
TEXTURE_ALIASES = {"mm14upperbody": "MM14UpzsuperBody-3cyhub", "ua_helmettex3": "UA_HELMETTex5_(3)",
                   "ua_helmettex5": "UA_HELMETTex5_(3)"}
## Normal maps are only matched to images that are normal maps themselves.
NORMAL_MAP = re.compile(r"(nrml|normal|_no$|^n_)", re.IGNORECASE)
## From the wrist to the centre of the closed hand, along the fingers.
HAND_CENTRE = 0.075
## Team armbands: centre along the upper arm (share of shoulder → elbow), width, and how far
## from the arm's axis the sleeve is looked for.
BAND_AT = 0.6
BAND_WIDTH = 0.06
SLEEVE_SEARCH = 0.11
## D149: how much longer each model's arm bones are made (upper arm and forearm, along the
## bone) before the rest pose is baked. The Azov's arm, shoulder to wrist, is 0,22 of its
## height (40 cm); a normal arm, like the VDV's, is about 0,30. Its sleeves stretch with it.
ARM_STRETCH = {"red": 1.0, "blue": 1.35}
## Head bone length when the model's crown joint is unusable.
HEAD_LENGTH = 0.22
## Length of the game's Hand bone.
HAND_LENGTH = 0.09
## The arm reaches this share of its length at most (a straight arm looks locked).
REACH_MARGIN = 0.98
## The support hand slides back along the handguard (toward the body) at most this much to
## stay in reach, in steps of REACH_STEP. D149: no longer (0): the hand's IK target stays on
## its grip and the aim poses bring the shoulder forward; the rest pose only stretches the
## arm toward it.
MAX_GRIP_SLIDE = 0.0
REACH_STEP = 0.01
## Hand directions in the rest pose (Blender frame: front -Y, the soldier's left at +X).
## Left: under the handguard, fingers forward, palm up toward the rifle. Right: on the pistol
## grip, fingers forward and down round it, palm toward the rifle.
HAND_POSE = {
    "L": {"fingers": Vector((0.0, -1.0, -0.15)), "palm": Vector((-0.7, 0.0, 0.7))},
    "R": {"fingers": Vector((0.0, -0.75, -0.65)), "palm": Vector((1.0, 0.0, 0.0))},
}
## Finger curl (degrees per joint, from the knuckle) and the thumb's turn toward the palm.
CURL = {"Index": (45, 45, 35), "Middle": (60, 60, 45), "Ring": (65, 60, 45), "Pinky": (70, 60, 45)}
THUMB_CURL = (30, 20, 15)
## Per hand, how much of CURL each finger closes (ART-011: the firing hand wraps the pistol
## grip; the builder sets HAND_POSE and this from the rifle).
CURL_SCALE = {"L": 1.0, "R": 1.0}

## Mixamo bone (without prefix or index suffix) → game bone; the hand's fingers go with the
## hand, the toes with the foot, the rest (root, helper bones) with the hips.
CENTRE_BONES = {"Hips": "Hips", "Spine": "Spine", "Spine1": "Spine", "Spine2": "Chest", "Neck": "Neck",
                "Head": "Head", "HeadTop_End": "Head"}
SIDE_BONES = {"Shoulder": "Clavicle", "Arm": "ArmUpper", "ForeArm": "ArmLower", "UpLeg": "LegUpper",
              "Leg": "LegLower", "Foot": "Foot", "ToeBase": "Foot", "Toe_End": "Foot"}


def canonical(name):
    """`mixamorig:LeftArm_08` (glTF) or `mixamorig:LeftArm` (FBX) → `LeftArm`."""
    return re.sub(r"_\d+$", "", re.sub(r"^mixamorig\d*:", "", name))


def game_bone(name):
    name = canonical(name)
    if name in CENTRE_BONES:
        return CENTRE_BONES[name]
    for side, code in (("Left", "L"), ("Right", "R")):
        if name.startswith(side):
            rest = name[len(side):]
            if rest.startswith("Hand"):
                return f"Hand.{code}"
            if rest in SIDE_BONES:
                return f"{SIDE_BONES[rest]}.{code}"
    return "Hips"


class Rig:
    """One imported armature: its pose bones by Mixamo name."""

    def __init__(self, ob):
        self.ob = ob
        self.bones = {canonical(pb.name): pb for pb in ob.pose.bones}

    def has(self, name):
        return name in self.bones

    def head(self, name):
        return self.ob.matrix_world @ self.bones[name].head

    def tail(self, name):
        return self.ob.matrix_world @ self.bones[name].tail

    def rotate(self, name, rotation):
        """Turns the bone (and what hangs from it) by the world rotation `rotation` about its head."""
        pb = self.bones[name]
        basis = self.ob.matrix_world.to_3x3().normalized()
        local = (basis.inverted() @ rotation @ basis).to_4x4()
        pivot = Matrix.Translation(pb.head)
        pb.matrix = pivot @ local @ pivot.inverted() @ pb.matrix
        bpy.context.view_layer.update()

    def aim(self, name, target):
        """Turns the bone so it points from its head toward the world point `target`."""
        current = (self.tail(name) - self.head(name)).normalized()
        wanted = (target - self.head(name)).normalized()
        self.rotate(name, current.rotation_difference(wanted).to_matrix())


def frame(fingers, palm):
    """Orthonormal basis: X along the fingers, Z out of the palm."""
    x = fingers.normalized()
    z = (palm - x * palm.dot(x)).normalized()
    return Matrix((x, z.cross(x), z)).transposed()


def hand_axes(rig, code):
    """World fingers direction and palm normal of a hand. Rigid turns keep the handedness, so
    the cross product of the fingers and the index side gives the palm in any pose."""
    side = "Left" if code == "L" else "Right"
    hand = rig.head(f"{side}Hand")
    fingers = (rig.head(f"{side}HandMiddle1") - hand).normalized()
    lateral = rig.head(f"{side}HandIndex1") - rig.head(f"{side}HandMiddle1")
    palm = fingers.cross(lateral) if code == "L" else lateral.cross(fingers)
    return fingers, palm.normalized()


def solve_arm(shoulder, wrist, upper, lower, pole):
    """Elbow of a two-bone arm from `shoulder` to `wrist`, bent toward `pole`."""
    axis = wrist - shoulder
    distance = axis.length
    axis.normalize()
    along = (upper ** 2 - lower ** 2 + distance ** 2) / (2 * distance)
    rise = math.sqrt(max(upper ** 2 - along ** 2, 0.0))
    side = pole - shoulder
    side = (side - axis * side.dot(axis)).normalized()
    return shoulder + axis * along + side * rise


def _import(path):
    before = set(bpy.data.objects)
    actions = set(bpy.data.actions)
    if path.suffix.lower() == ".fbx":
        bpy.ops.import_scene.fbx(filepath=str(path))
    else:
        bpy.ops.import_scene.gltf(filepath=str(path))
    new = [ob for ob in bpy.data.objects if ob not in before]
    meshes = [ob for ob in new if ob.type == "MESH" and ob.find_armature() is not None]
    armatures = []
    for ob in meshes:
        if ob.find_armature() not in armatures:
            armatures.append(ob.find_armature())
    others = [ob for ob in new if ob not in meshes and ob not in armatures]
    for action in [a for a in bpy.data.actions if a not in actions]:
        bpy.data.actions.remove(action)
    return armatures, meshes, others


def _mesh_points(meshes):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    points = []
    for ob in meshes:
        evaluated = ob.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        points += [evaluated.matrix_world @ v.co for v in mesh.vertices]
        evaluated.to_mesh_clear()
    return points


def _placement(rig, meshes):
    """World → game frame: facing -Y, hip joints at HIP_JOINT_HEIGHT, hips over the origin,
    soles on the ground."""
    forward = Vector((0.0, 0.0, 0.0))
    for side in ("Left", "Right"):
        forward += rig.head(f"{side}ToeBase") - rig.head(f"{side}Foot")
    forward.z = 0.0
    yaw = Vector((0.0, -1.0)).angle_signed(Vector((forward.x, forward.y)))
    turn = Matrix.Rotation(yaw, 4, "Z")
    ground = min(p.z for p in _mesh_points(meshes))
    hip = sum((rig.head(f"{side}UpLeg").z for side in ("Left", "Right"))) / 2.0 - ground
    scale = HIP_JOINT_HEIGHT / hip
    placed = Matrix.Scale(scale, 4) @ turn
    hips = placed @ rig.head("Hips")
    lift = placed @ Vector((0.0, 0.0, ground))
    return Matrix.Translation((-hips.x, -hips.y, -lift.z)) @ placed, scale


def _stretch_arms(rigs, stretch):
    """D149: the upper arms and forearms `stretch` times longer (the hands keep their size)."""
    if stretch == 1.0:
        return
    for rig in rigs:
        for side in ("Left", "Right"):
            for name in (f"{side}ForeArm", f"{side}Hand"):
                rig.bones[name].bone.inherit_scale = "NONE"
            for name in (f"{side}Arm", f"{side}ForeArm"):
                rig.bones[name].scale = (1.0, stretch, 1.0)
    bpy.context.view_layer.update()
    rig = rigs[0]
    print(f"ART11 arms x{stretch}: upper {(rig.head('LeftForeArm') - rig.head('LeftArm')).length:.3f}, "
          f"lower {(rig.head('LeftHand') - rig.head('LeftForeArm')).length:.3f} (model units)")


def _pose_hands(rig, placement, arm_targets):
    """Arms to the rifle and closed hands (world targets from the game frame)."""
    back = placement.inverted()
    turn = placement.to_3x3().normalized()
    for code, (elbow, wrist) in arm_targets.items():
        side = "Left" if code == "L" else "Right"
        rig.aim(f"{side}Arm", back @ elbow)
        rig.aim(f"{side}ForeArm", back @ wrist)
        fingers, palm = hand_axes(rig, code)
        wanted = HAND_POSE[code]
        want = turn.inverted() @ frame(wanted["fingers"], wanted["palm"])
        rig.rotate(f"{side}Hand", want @ frame(fingers, palm).transposed())
        _, palm = hand_axes(rig, code)
        for finger, angles in [*CURL.items(), ("Thumb", THUMB_CURL)]:
            for segment, angle in enumerate(angles, 1):
                name = f"{side}Hand{finger}{segment}"
                if not rig.has(name):
                    continue
                direction = (rig.tail(name) - rig.head(name)).normalized()
                axis = direction.cross(palm)
                if axis.length < 1e-4:
                    continue
                rig.rotate(name, Matrix.Rotation(math.radians(angle * CURL_SCALE[code]), 3, axis.normalized()))


def _arm_targets(rig, placement, scale, grips, to_blender):
    """Elbow and wrist of each arm in the game frame (Blender axes). The wrist goes where the
    closed hand's centre is on its grip; the support hand slides back along the handguard if
    the arm does not reach. Returns the targets, the hand centres used and where each wrist
    should be to hold its grip (D149: the IK target, even if the rest pose cannot reach it)."""
    targets = {}
    centres = {}
    wanted = {}
    for code, (elbow_written, hand_written) in grips.items():
        side = "Left" if code == "L" else "Right"
        shoulder = placement @ rig.head(f"{side}Arm")
        upper = (rig.head(f"{side}ForeArm") - rig.head(f"{side}Arm")).length * scale
        lower = (rig.head(f"{side}Hand") - rig.head(f"{side}ForeArm")).length * scale
        fingers = HAND_POSE[code]["fingers"].normalized()
        centre = Vector(to_blender(hand_written))
        slide = 0.0
        while True:
            wrist = centre + Vector((0.0, slide, 0.0)) - fingers * HAND_CENTRE
            if (wrist - shoulder).length <= (upper + lower) * REACH_MARGIN or code == "R" or slide >= MAX_GRIP_SLIDE:
                break
            slide += REACH_STEP
        centre = centre + Vector((0.0, slide, 0.0))
        wanted[code] = wrist.copy()
        if (wrist - shoulder).length > (upper + lower) * REACH_MARGIN:
            wrist = shoulder + (wrist - shoulder).normalized() * (upper + lower) * REACH_MARGIN
        elbow = solve_arm(shoulder, wrist, upper, lower, Vector(to_blender(elbow_written)))
        targets[code] = (elbow, wrist)
        centres[code] = centre
        print(f"ART10 arm {code}: upper {upper:.3f} lower {lower:.3f} slide {slide:.2f} m, "
              f"wrist {tuple(round(v, 3) for v in wrist)}, short {(wanted[code] - wrist).length:.3f} m")
    return targets, centres, wanted


def _bake(meshes, placement):
    """Applies the posed armature to each mesh and moves its vertices to the game frame."""
    for ob in meshes:
        if ob.data.users > 1:
            ob.data = ob.data.copy()
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        for modifier in list(ob.modifiers):
            if modifier.type == "ARMATURE":
                bpy.ops.object.modifier_apply(modifier=modifier.name)
        world = ob.matrix_world.copy()
        ob.parent = None
        ob.data.transform(placement @ world)
        ob.matrix_world = Matrix.Identity(4)
        if (placement @ world).determinant() < 0.0:
            ob.data.flip_normals()


def _regroup(ob):
    """Mixamo's vertex groups summed into the game's bones (weights normalized per vertex)."""
    target = {group.index: game_bone(group.name) for group in ob.vertex_groups}
    weights = []
    for vertex in ob.data.vertices:
        sums = defaultdict(float)
        for element in vertex.groups:
            sums[target[element.group]] += element.weight
        total = sum(sums.values())
        weights.append({bone: w / total for bone, w in sums.items()} if total > 1e-6 else {"Hips": 1.0})
    ob.vertex_groups.clear()
    groups = {}
    for index, per_bone in enumerate(weights):
        for bone, weight in per_bone.items():
            if bone not in groups:
                groups[bone] = ob.vertex_groups.new(name=bone)
            groups[bone].add([index], weight, "REPLACE")


def _display_colours(meshes):
    """The viewport colour of each untextured material is its base colour, so the previews
    (workbench) show it as the game does."""
    for material in {m for ob in meshes for m in ob.data.materials if m and m.node_tree}:
        bsdf = next((n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is not None and not bsdf.inputs["Base Color"].is_linked:
            material.diffuse_color = bsdf.inputs["Base Color"].default_value


def _triangles(ob):
    return sum(len(polygon.vertices) - 2 for polygon in ob.data.polygons)


def _decimate(meshes):
    counts = {ob: _triangles(ob) for ob in meshes}
    capped = {ob: min(count, MESH_TRIANGLE_CAP) for ob, count in counts.items()}
    share = min(1.0, TRIANGLE_BUDGET / max(sum(capped.values()), 1))
    for ob, count in counts.items():
        ratio = capped[ob] * share / count
        if ratio >= 0.999:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        modifier = ob.modifiers.new("Budget", "DECIMATE")
        modifier.ratio = ratio
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    total = sum(_triangles(ob) for ob in meshes)
    print(f"ART10 triangles: {sum(counts.values())} -> {total}")
    return total


def _textures(path):
    """Missing image files are looked up by name next to the model (`source/`, `textures/`);
    every image is scaled down to TEXTURE_SIZE and packed into the .blend and the GLB."""
    folders = [path.parent, path.parent.parent / "textures"]
    files = [f for folder in folders if folder.exists() for f in folder.iterdir()
             if f.suffix.lower() in (".png", ".jpg", ".jpeg")]
    names = [f.stem.lower() for f in files]
    for image in bpy.data.images:
        if image.source != "FILE":
            continue
        if not image.has_data and not image.packed_file:
            stem = Path(image.filepath or image.name).stem.lower()
            stem = TEXTURE_ALIASES.get(stem, stem).lower()
            normal = bool(NORMAL_MAP.search(stem))
            pool = [name for name in names if bool(NORMAL_MAP.search(name)) == normal]
            match = difflib.get_close_matches(stem, pool, n=1, cutoff=0.3)
            if not match:
                print(f"ART10 texture {image.name}: not found")
                continue
            image.filepath = str(files[names.index(match[0])])
            image.reload()
            print(f"ART10 texture {image.name} -> {files[names.index(match[0])].name}")
        if not image.has_data:
            # Images are loaded on first use (the ones packed in a GLB too).
            try:
                image.pixels[0]
            except IndexError:
                pass
        if not image.has_data:
            continue
        width, height = image.size
        if max(width, height) > TEXTURE_SIZE:
            factor = TEXTURE_SIZE / max(width, height)
            image.scale(max(1, round(width * factor)), max(1, round(height * factor)))
        image.pack()


def _sleeve_radius(meshes, start, end):
    """Radius of the sleeve around the middle of start→end (game frame): the vertices of any
    mesh in a 4 cm slice across it, near its axis (85th percentile: straps and pockets do
    not widen the band)."""
    axis = (end - start).normalized()
    middle = (start + end) / 2.0
    distances = []
    for ob in meshes:
        for vertex in ob.data.vertices:
            offset = vertex.co - middle
            along = offset.dot(axis)
            across = (offset - axis * along).length
            if abs(along) < 0.02 and across < SLEEVE_SEARCH:
                distances.append(across)
    distances.sort()
    return distances[int(0.85 * (len(distances) - 1))] if distances else 0.06


def prepare(side, grips, to_blender, shoulder_height):
    """Imports the model of `side`, poses it and returns its meshes (vertex groups named after
    the game's bones, in the game frame) and the measurements for the rig, in the builder's
    written frame: `joints` (bone → (head, tail)), `grips` (code → (elbow, hand centre)),
    `front` (how far in front of the spine the chest rig is at belly height, left of centre),
    `lift` (how much higher than `shoulder_height` the shoulders are: the rifle and the hands
    on it go up as much),
    `legs` (hip joint height, thigh, shin, ankle height, hip half width), `back` (how far
    behind the spine the back surface is at shoulder-blade height) and `bands` (code →
    (start, end, sleeve radius) of the team armband on each upper arm)."""
    path = MODELS[side]
    armatures, meshes, others = _import(path)
    others += [ob for ob in meshes if ob.name.startswith("Icosphere")]
    meshes = [ob for ob in meshes if ob not in others]
    rigs = []
    for ob in armatures:
        if ob.animation_data:
            ob.animation_data_clear()
        for pb in ob.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
        rigs.append(Rig(ob))
    bpy.context.view_layer.update()
    main = rigs[0]
    _stretch_arms(rigs, ARM_STRETCH[side])
    placement, scale = _placement(main, meshes)
    lift = sum((placement @ main.head(f"{s}Arm")).z for s in ("Left", "Right")) / 2.0 - shoulder_height
    if callable(grips):
        # ART-011: the builder places the rifle on this body (front of the chest rig at the
        # shoulder) and gives the grips back, already where they go.
        rest_points = [placement @ p for p in _mesh_points(meshes)]

        def front_at(x, z, reach=0.04):
            """How far in front of the spine the body is at (x, z) (written frame)."""
            near = [p.y for p in rest_points if abs(-p.x - x) < reach and abs(p.z - z) < reach]
            return -min(near) if near else 0.15

        shoulder = placement @ main.head("RightArm")
        grips = grips({"lift": lift, "shoulder": (-shoulder.x, shoulder.y, shoulder.z), "front_at": front_at})
    else:
        grips = {code: tuple((e[0], e[1], e[2] + lift) for e in pair) for code, pair in grips.items()}
    targets, centres, wanted = _arm_targets(main, placement, scale, grips, to_blender)
    for rig in rigs:
        _pose_hands(rig, placement, targets)

    def at(name, part="head"):
        point = placement @ (main.head(name) if part == "head" else main.tail(name))
        return Vector((-point.x, point.y, point.z))

    written = {}
    # The Hips bone starts between the hip joints, as on the procedural rig (the game
    # measures the lying soldier's hips there).
    joint = (at("LeftUpLeg") + at("RightUpLeg")) / 2.0
    written["Hips"] = (Vector((0.0, joint.y, joint.z - 0.01)), at("Spine"))
    written["Spine"] = (at("Spine"), at("Spine2"))
    written["Chest"] = (at("Spine2"), at("Neck"))
    written["Neck"] = (at("Neck"), at("Head"))
    # The crown: HeadTop_End, unless it is missing or not over the head (the VDV's is at the
    # origin); then HEAD_LENGTH straight up.
    crown = at("HeadTop_End") if main.has("HeadTop_End") else at("Head")
    if crown.z - at("Head").z < 0.1:
        crown = at("Head") + Vector((0.0, 0.0, HEAD_LENGTH))
    written["Head"] = (at("Head"), crown)
    for code, side_name in (("L", "Left"), ("R", "Right")):
        wrist = at(f"{side_name}Hand")
        middle = at(f"{side_name}HandMiddle1")
        written[f"Clavicle.{code}"] = (at(f"{side_name}Shoulder"), at(f"{side_name}Arm"))
        written[f"ArmUpper.{code}"] = (at(f"{side_name}Arm"), at(f"{side_name}ForeArm"))
        written[f"ArmLower.{code}"] = (at(f"{side_name}ForeArm"), wrist)
        written[f"Hand.{code}"] = (wrist, wrist + (middle - wrist).normalized() * HAND_LENGTH)
        written[f"LegUpper.{code}"] = (at(f"{side_name}UpLeg"), at(f"{side_name}Leg"))
        written[f"LegLower.{code}"] = (at(f"{side_name}Leg"), at(f"{side_name}Foot"))
        written[f"Foot.{code}"] = (at(f"{side_name}Foot"), at(f"{side_name}ToeBase", "tail"))
    _bake(meshes, placement)
    for ob in armatures + others:
        bpy.data.objects.remove(ob, do_unlink=True)
    for index, ob in enumerate(meshes):
        ob.name = f"{side} uniform {index}"
        _regroup(ob)
    triangles = _decimate(meshes)
    _textures(path)
    _display_colours(meshes)
    legs = {
        "hip_joint_height": (written["LegUpper.L"][0].z + written["LegUpper.R"][0].z) / 2.0,
        "thigh": sum((written[f"LegUpper.{c}"][1] - written[f"LegUpper.{c}"][0]).length for c in "LR") / 2.0,
        "shin": sum((written[f"LegLower.{c}"][1] - written[f"LegLower.{c}"][0]).length for c in "LR") / 2.0,
        "ankle_height": (written["Foot.L"][0].z + written["Foot.R"][0].z) / 2.0,
        "hip_half_width": (abs(written["LegUpper.L"][0].x) + abs(written["LegUpper.R"][0].x)) / 2.0,
    }
    points = [p for ob in meshes for p in (v.co for v in ob.data.vertices)]
    height = max(p.z for p in points) - min(p.z for p in points)
    blade = written["Chest"][0].z + 0.6 * (written["Chest"][1].z - written["Chest"][0].z)
    back = max((p.y for p in points if abs(p.z - blade) < 0.05 and abs(p.x) < 0.12), default=0.15)
    # ART-011: how far in front of the spine the chest rig is, left of centre (pouches).
    belly = (written["Spine"][0].z + written["Chest"][0].z) / 2.0
    front = -min((p.y for p in points if abs(p.z - belly) < 0.06 and 0.04 < p.x < 0.16), default=-0.15)
    bands = {}
    for code in "LR":
        shoulder, elbow = (Vector(p) for p in written[f"ArmUpper.{code}"])
        axis = (elbow - shoulder).normalized()
        centre = shoulder.lerp(elbow, BAND_AT)
        first, last = centre - axis * BAND_WIDTH / 2.0, centre + axis * BAND_WIDTH / 2.0
        radius = _sleeve_radius(meshes, Vector(to_blender(tuple(first))), Vector(to_blender(tuple(last))))
        bands[code] = (tuple(first), tuple(last), radius)
    written_grips = {code: (tuple(written[f"ArmLower.{code}"][0]), (-centres[code].x, centres[code].y, centres[code].z))
                     for code in "LR"}
    print(f"ART10 {side}: scale {scale:.3f}, height {height:.3f} m, {triangles} triangles, back {back:.3f} m, "
          f"sleeve radius {bands['L'][2]:.3f} / {bands['R'][2]:.3f} m")
    return {"meshes": meshes, "joints": {k: (tuple(h), tuple(t)) for k, (h, t) in written.items()},
            "grips": written_grips, "grip_wrists": {code: (-w.x, w.y, w.z) for code, w in wanted.items()}, "lift": lift, "legs": legs, "back": back, "front": front, "height": height, "bands": bands}
