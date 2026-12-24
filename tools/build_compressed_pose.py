"""JUG-014: add compressed rifle clips to the existing Blender sources.

Preserves meshes, rest rig and previous actions. Run with Blender 5.2 --background
--factory-startup --python tools/build_compressed_pose.py. Rifle geometry and hand
targets come from the existing licensed source, never from a replacement asset.
"""
import bpy
import json
import math
from pathlib import Path
from mathutils import Euler, Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/characters"
REPORT = ROOT / "logs/jug014"
REPORT.mkdir(parents=True, exist_ok=True)
PROFILES = {}


def assign(rig, action):
    rig.animation_data.action = action
    if rig.animation_data.action_suitable_slots:
        rig.animation_data.action_slot = rig.animation_data.action_suitable_slots[0]


def bounds(points):
    return [[min(p[i] for p in points) for i in range(3)],
            [max(p[i] for p in points) for i in range(3)]]


def build(side):
    path = OUT / "source" / f"soldier_{side}.blend"
    bpy.ops.wm.open_mainfile(filepath=str(path))
    rig = bpy.data.objects["InfantryRig"]
    scene = bpy.context.scene
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    meshes = [ob for ob in scene.objects if ob.type == "MESH" and
              any(g.name in ("Weapon", "Magazine") for g in ob.vertex_groups)]
    assert meshes, "Source must retain the rifle meshes"
    rest = [ob.matrix_world @ v.co for ob in meshes for v in ob.data.vertices]
    lo, hi = bounds(rest)
    stock = [p for p in rest if p.y > hi[1] - .025]
    butt = sum(stock, Vector()) / len(stock)
    weapon = rig.pose.bones["Weapon"]
    rest_inverse = weapon.bone.matrix_local.inverted()
    clips = {"idle_compressed": "idle_high", "walk_compressed": "walk_aim",
             "crouch_idle_compressed": "crouch_idle_high",
             "raise_compressed": "raise_high", "crouch_raise_compressed": "crouch_raise_high"}
    report = {"rifle_length_m": hi[1] - lo[1], "max_wrist_error_m": 0.0, "clips": {}}
    assign(rig, bpy.data.actions["idle_high"])
    scene.frame_set(1)
    head_rest = {name: rig.pose.bones[name].rotation_quaternion.copy() for name in ("Neck", "Head")}
    for name, source in clips.items():
        if bpy.data.actions.get(name):
            for track in list(rig.animation_data.nla_tracks):
                if track.name == name:
                    rig.animation_data.nla_tracks.remove(track)
            bpy.data.actions.remove(bpy.data.actions[name])
        action = bpy.data.actions[source].copy()
        action.name = name
        action.use_fake_user = True
        assign(rig, action)
        start, end = (int(v) for v in action.frame_range)
        scene.frame_set(start)
        hips_z = rig.pose.bones["Hips"].matrix.translation.z
        constraints = []
        for code in "LR":
            ik = rig.pose.bones[f"ArmLower.{code}"].constraints.new("IK")
            ik.target, ik.subtarget, ik.chain_count = rig, f"Grip.{code}", 2
            constraints.append(ik)
        samples = []
        subdivisions = 4 if "raise" in name else 1
        for sample in range((end - start) * subdivisions + 1):
            frame = start + sample / subdivisions
            scene.frame_set(int(frame), subframe=frame - int(frame))
            # Muzzle beside the head, just past vertical; butt at the waist. Keeps the
            # occupied forward space inside the body's 35 cm capsule at a full wall.
            height = .63 if name.startswith("crouch") else 1.03
            height += rig.pose.bones["Hips"].matrix.translation.z - hips_z
            turn = Euler((math.radians(-94), 0, 0)).to_matrix().to_4x4()
            compressed = Matrix.Translation(Vector((-.20, -.16, height))) @ turn @ Matrix.Translation(-butt)
            desired = compressed @ weapon.bone.matrix_local
            if "raise" in name:
                weight = (frame - start) / (end - start)
                # Original last key is aimed; both ends and all intermediate samples
                # get a fresh IK solve instead of blending detached hands.
                original = weapon.matrix.copy()
                desired = desired.lerp(original, weight)
            weapon.matrix = desired
            bpy.context.view_layer.update()
            # Denser raise keys survive integer-frame glTF baking by stretching only
            # these new clips; Godot plays them over the authoritative carry duration.
            rotations = {bone.name: bone.rotation_quaternion.copy() for bone in rig.pose.bones} if subdivisions > 1 else {}
            for bone_name, neutral in head_rest.items():
                original = rig.pose.bones[bone_name].rotation_quaternion.copy()
                rotations[bone_name] = neutral.slerp(original, (frame - start) / (end - start)) if "raise" in name else neutral.copy()
            for code in "LR":
                hand, grip = rig.pose.bones[f"Hand.{code}"], rig.pose.bones[f"Grip.{code}"]
                report["max_wrist_error_m"] = max(report["max_wrist_error_m"], (hand.head - grip.head).length)
                target = grip.matrix @ grip.bone.matrix_local.inverted() @ hand.bone.matrix_local
                target.translation = hand.matrix.translation
                rotations[hand.name] = rig.convert_space(pose_bone=hand, matrix=target, from_space="POSE", to_space="LOCAL").to_quaternion()
                for part in ("Upper", "Lower"):
                    bone = rig.pose.bones[f"Arm{part}.{code}"]
                    rotations[bone.name] = rig.convert_space(pose_bone=bone, matrix=bone.matrix, from_space="POSE", to_space="LOCAL").to_quaternion()
            locations = {bone.name: bone.location.copy() for bone in rig.pose.bones} if subdivisions > 1 else {}
            samples.append((start + sample, weapon.location.copy(), weapon.rotation_quaternion.copy(), rotations, locations))
        for ik in constraints:
            for code in "LR":
                lower = rig.pose.bones[f"ArmLower.{code}"]
                if ik in list(lower.constraints):
                    lower.constraints.remove(ik)
                    break
        if subdivisions > 1:
            rig.animation_data.action = None
            bpy.data.actions.remove(action)
            action = bpy.data.actions.new(name)
            action.use_fake_user = True
            assign(rig, action)
            end = start + (end - start) * subdivisions
        previous = {}
        for frame, location, rotation, arms, locations in samples:
            for bone_name, q in {"Weapon": rotation, **arms}.items():
                if bone_name in previous and previous[bone_name].dot(q) < 0:
                    q = -q
                previous[bone_name] = q.copy()
                bone = rig.pose.bones[bone_name]
                bone.rotation_quaternion = q
                bone.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=bone_name)
            weapon.location = location
            weapon.keyframe_insert(data_path="location", frame=frame, group="Weapon")
            for bone_name, value in locations.items():
                if bone_name != "Weapon":
                    bone = rig.pose.bones[bone_name]
                    bone.location = value
                    bone.keyframe_insert(data_path="location", frame=frame, group=bone_name)
        action["loop"] = "raise" not in name
        track = rig.animation_data.nla_tracks.new()
        track.name, track.mute = name, True
        strip = track.strips.new(name, 1, action)
        strip.action_frame_start, strip.action_frame_end = start, end
        report["clips"][name] = end - start + 1
        assign(rig, action)
        for frame in range(start, end + 1):
            scene.frame_set(frame)
            bpy.context.view_layer.update()
            for code in "LR":
                error = (rig.pose.bones[f"Hand.{code}"].head - rig.pose.bones[f"Grip.{code}"].head).length
                report["max_wrist_error_m"] = max(report["max_wrist_error_m"], error)
    assert report["max_wrist_error_m"] < .03, report

    # Conservative static envelopes from every keyed frame of the actual gun. Godot
    # Soldier-local coordinates include SoldierVisual's PI yaw: (-x,z,y).
    # No runtime bone reads for physics.
    profile = {}
    for key, names in {"standing": ["aim", "walk_aim", "raise_compressed"], "crouched": ["crouch_aim", "crouch_raise_compressed"],
                       "prone": ["prone_aim"], "compressed": ["idle_compressed", "walk_compressed"],
                       "crouch_compressed": ["crouch_idle_compressed"]}.items():
        points = []
        for name in names:
            assign(rig, bpy.data.actions[name])
            for frame in range(1, int(bpy.data.actions[name].frame_range[1]) + 1):
                scene.frame_set(frame)
                bpy.context.view_layer.update()
                deform = weapon.matrix @ rest_inverse
                for vertex in rest:
                    p = deform @ vertex
                    points.append(Vector((-p.x, p.z, p.y)))
        low, high = bounds(points)
        profile[key] = {"min": low, "max": high}
    profile["wrists"] = {}
    for code in "LR":
        p = rig.data.bones[f"Grip.{code}"].matrix_local.translation
        profile["wrists"][code] = [p.x, p.z, -p.y]
    PROFILES[side] = profile
    report["envelopes"] = profile
    (REPORT / f"blender_{side}.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.rotation_quaternion = (1, 0, 0, 0)
        bone.location = (0, 0, 0)
    scene.frame_set(1)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(path))
    # Export only the body and rig. The independent rifle GLBs remain byte-identical.
    bpy.ops.object.select_all(action="DESELECT")
    for ob in scene.objects:
        if ob not in meshes and ob.type in ("ARMATURE", "MESH"):
            ob.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"soldier_{side}.glb"), export_format="GLB",
        use_selection=True, export_apply=False, export_animations=True, export_nla_strips=True,
        export_def_bones=True, export_materials="EXPORT", export_yup=True)
    print("COMPRESSED", side, json.dumps(report))


for side in ("red", "blue"):
    build(side)
(ROOT / "content/definitions/weapons/rifle_envelopes.json").write_text(json.dumps(PROFILES, indent=2), encoding="utf-8")
