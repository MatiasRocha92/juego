"""UEA-001: export originals with independent finger bones; never use the Godot baker.

blender --background --factory-startup --disable-autoexec --python tools/export_unreal_soldiers.py
"""
import bpy
import json
import sys
from pathlib import Path
from mathutils import Matrix

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import imported_soldier as source

REPAIR_HANDS = '--repair-hands' in sys.argv
OUT = ROOT / "unreal/AnimationLab/SourceAssets/Soldiers"
if REPAIR_HANDS:
    OUT = OUT / 'Repaired'
OUT.mkdir(parents=True, exist_ok=True)
source.TEXTURE_SIZE = 4096
report = {"source": "Original user-supplied models; no Godot regrouping, arm stretch or hand posing",
          "license": "Unresolved: local evaluation only, see assets/characters/README.md", "models": []}

for side in ("red", "blue"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    original = source.MODELS[side]
    armatures, meshes, others = source._import(original)
    meshes = [ob for ob in meshes if not ob.name.startswith("Icosphere")]
    assert armatures and meshes, f"No skinned source for {side}"
    for rig in armatures:
        rig.animation_data_clear()
        for bone in rig.pose.bones:
            bone.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    placement, scale = source._placement(source.Rig(armatures[0]), meshes)
    objects = armatures + meshes
    matrices = {ob: placement @ ob.matrix_world.copy() for ob in objects}
    owners = {ob: ob.find_armature() for ob in meshes}
    for ob in objects:
        ob.parent = None
        ob.matrix_world = matrices[ob]
    for ob in meshes:
        world = ob.matrix_world.copy()
        ob.parent = owners[ob]
        ob.matrix_world = world
    for rig in armatures:
        for bone in rig.data.bones:
            bone.name = source.canonical(bone.name)
    for ob in meshes:
        for group in ob.vertex_groups:
            group.name = source.canonical(group.name)
    # VDV ships its clothing on two copies of the same rest skeleton. Bind both
    # mesh sets to one only if the weighted bones' world rest transforms match.
    main = armatures[0]
    for secondary in armatures[1:]:
        borrowed = {group.name for ob in meshes if owners[ob] == secondary for group in ob.vertex_groups
                    if any(weight.group == group.index and weight.weight > 0.001
                           for vertex in ob.data.vertices for weight in vertex.groups)}
        for name in borrowed:
            assert name in main.data.bones, f"Secondary-only weighted bone: {side} {name}"
            a = main.matrix_world @ main.data.bones[name].matrix_local
            b = secondary.matrix_world @ secondary.data.bones[name].matrix_local
            assert (a.translation - b.translation).length < 0.001, f"Rest offset: {side} {name}"
            assert a.to_quaternion().rotation_difference(b.to_quaternion()).angle < 0.001, f"Rest turn: {side} {name}"
        for ob in meshes:
            if owners[ob] != secondary:
                continue
            world = ob.matrix_world.copy()
            for modifier in ob.modifiers:
                if modifier.type == "ARMATURE" and modifier.object == secondary:
                    modifier.object = main
            ob.parent = main
            ob.matrix_world = world
        bpy.data.objects.remove(secondary, do_unlink=True)
    armatures = [main]
    objects = armatures + meshes
    source._textures(original)
    source._display_colours(meshes)
    keep = set(objects)
    for ob in list(bpy.data.objects):
        if ob not in keep:
            bpy.data.objects.remove(ob, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = main
    # Normalize object scale/rotation on both armature and meshes for FBX bind matrices.
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    hand_repair = {}
    if REPAIR_HANDS and side == 'red':
        from repair_red_hands import repair
        hand_repair = repair(main, meshes)
    finger_names = sorted({bone.name for rig in armatures for bone in rig.data.bones
                           if any(part in bone.name for part in ("Index", "Middle", "Ring", "Pinky", "Thumb"))})
    weighted = set()
    for ob in meshes:
        for vertex in ob.data.vertices:
            for weight in vertex.groups:
                name = ob.vertex_groups[weight.group].name
                if name in finger_names and weight.weight > 0.001:
                    weighted.add(name)
    print("UE_FINGERS", side, json.dumps(sorted(weighted)))
    missing_weights = []
    for hand in ("Left", "Right"):
        for finger in ("Index", "Middle", "Ring", "Pinky", "Thumb"):
            if not any(name.startswith(hand + "Hand" + finger) for name in weighted):
                missing_weights.append(hand + "Hand" + finger)
        # Preserve the original limitations; do not manufacture good weights by counting bones.
        for finger in ("Index", "Middle", "Thumb"):
            assert any(name.startswith(hand + "Hand" + finger) for name in weighted), \
                f"No independent skin weights for {side} {hand} {finger}"
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / f"soldier_{side}_full.blend"))
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = armatures[0]
    target = OUT / f"soldier_{side}_full.fbx"
    bpy.ops.export_scene.fbx(filepath=str(target), use_selection=True, object_types={"ARMATURE", "MESH"},
                             use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False, mesh_smooth_type="FACE",
                             apply_unit_scale=True, axis_forward="-Y", axis_up="Z",
                             path_mode="COPY", embed_textures=True)
    item = {"side": side, "original": str(original.relative_to(ROOT)), "export": str(target.relative_to(ROOT)),
            "armatures": len(armatures), "bones": [len(rig.data.bones) for rig in armatures],
            "finger_bones": finger_names, "weighted_finger_bones": sorted(weighted),
            "missing_weighted_finger_families": missing_weights,
            "meshes": len(meshes), "normalization_scale": scale,
            "hand_repair": hand_repair,
            "triangles": sum(source._triangles(ob) for ob in meshes)}
    report["models"].append(item)
    print("UE_EXPORT", json.dumps(item))

(OUT / "manifest.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print("UE_EXPORT COMPLETE")
