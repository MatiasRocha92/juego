import json
from pathlib import Path
import unreal


ASSET_TOOLS = unreal.AssetToolsHelpers.get_asset_tools()
ASSET_SUBSYSTEM = unreal.get_editor_subsystem(unreal.EditorAssetSubsystem)

ROOT = "/Game/AnimationLab/Locomotion"
SOURCE_IK = "/Game/Characters/UEFN_Mannequin/Rigs/IK_UEFN_Mannequin"
SOURCE_MESH = "/Game/Characters/UEFN_Mannequin/Meshes/SKM_UEFN_Mannequin"
SOURCE_ANIMS = [
    "/Game/Characters/UEFN_Mannequin/Animations/Walk/M_Relaxed_Walk_Loop_F",
    "/Game/Characters/UEFN_Mannequin/Animations/Run/M_Relaxed_Run_Loop_F",
]

TARGETS = {
    "Red": "/Game/AnimationLab/Soldiers/Red/HandContactStable/SK_SoldierRed",
    "Blue": "/Game/AnimationLab/Soldiers/Blue/HandContactStable/SK_SoldierBlue",
}
REPORT_PATH = Path(unreal.Paths.project_dir()) / "Evidence/Locomotion/retarget.json"
REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
report = {"status": "running", "clips": [], "visual_validation": "pending"}
REPORT_PATH.write_text(json.dumps(report, indent=2), encoding="utf-8")


def require_asset(path):
    asset = unreal.load_asset(path)
    if not asset:
        raise RuntimeError(f"Missing required asset: {path}")
    return asset


def restore_import_units(clip):
    """Restore the imported root scale while preserving retargeted pelvis motion.

    UE 5.8 strips reference scales but FK None retains local reference offsets.
    These FBX skeletons store offsets in meters under a centimeter conversion root.
    Work only on generated clips; never change shared skeletons or mesh bind poses.
    """
    reference = unreal.AnimPoseExtensions.get_reference_pose(clip.get_editor_property('skeleton'))
    root_ref = unreal.AnimPoseExtensions.get_bone_pose(reference, 'SoldierRig', unreal.AnimPoseSpaces.LOCAL)
    scale = root_ref.scale3d
    assert abs(scale.x-scale.y) < 0.001 and abs(scale.x-scale.z) < 0.001
    key_count = unreal.AnimationLibrary.get_num_keys(clip)
    options = unreal.AnimPoseEvaluationOptions(should_retarget=False)
    tracks = {name: ([], [], []) for name in ('SoldierRig', 'Hips')}
    for index in range(key_count):
        pose = unreal.AnimPoseExtensions.get_anim_pose_at_time(
            clip, clip.get_play_length()*index/(key_count-1), options)
        for name, (positions, rotations, scales) in tracks.items():
            transform = unreal.AnimPoseExtensions.get_bone_pose(pose, name, unreal.AnimPoseSpaces.LOCAL)
            positions.append(transform.translation if name == 'SoldierRig' else transform.translation / scale.x)
            rotations.append(transform.rotation)
            scales.append(scale if name == 'SoldierRig' else transform.scale3d)
    controller = clip.get_editor_property('controller')
    controller.open_bracket('Preserve FBX reference units', False)
    try:
        for name, values in tracks.items():
            assert controller.set_bone_track_keys(name, *values, False), name
    finally:
        controller.close_bracket(False)


def replace_asset(path, name, asset_class, factory):
    if ASSET_SUBSYSTEM.does_asset_exist(path):
        asset = require_asset(path)
        if not isinstance(asset, asset_class):
            raise RuntimeError(f"Unexpected asset type at {path}")
        return asset
    asset = ASSET_TOOLS.create_asset(
        asset_name=name,
        package_path=ROOT,
        asset_class=asset_class,
        factory=factory,
    )
    if not asset:
        raise RuntimeError(f"Could not create {path}")
    return asset


source_ik = require_asset(SOURCE_IK)
source_mesh = require_asset(SOURCE_MESH)
source_anim_data = [ASSET_SUBSYSTEM.find_asset_data(path) for path in SOURCE_ANIMS]
if any(not data.is_valid() for data in source_anim_data):
    raise RuntimeError("One or more source locomotion animations are unavailable")

for side, mesh_path in TARGETS.items():
    mesh = require_asset(mesh_path)
    ik_name = f"IK_Soldier{side}"
    ik_path = f"{ROOT}/{ik_name}"
    ik_rig = replace_asset(
        ik_path,
        ik_name,
        unreal.IKRigDefinition,
        unreal.IKRigDefinitionFactory(),
    )
    ik_controller = unreal.IKRigController.get_controller(ik_rig)
    ik_controller.set_skeletal_mesh(mesh)
    auto_result = ik_controller.apply_auto_generated_retarget_definition()
    chains = ik_controller.get_retarget_chains()
    unreal.log(f"{side} auto chains: {auto_result}; count={len(chains)}; {chains}")
    if len(chains) < 7:
        raise RuntimeError(f"Auto retarget definition incomplete for {side}: {chains}")
    unreal.EditorAssetLibrary.save_loaded_asset(ik_rig, only_if_is_dirty=False)

    rtg_name = f"RTG_UEFN_to_Soldier{side}"
    rtg_path = f"{ROOT}/{rtg_name}"
    retargeter = replace_asset(
        rtg_path,
        rtg_name,
        unreal.IKRetargeter,
        unreal.IKRetargetFactory(),
    )
    rtg_controller = unreal.IKRetargeterController.get_controller(retargeter)
    rtg_controller.set_ik_rig(unreal.RetargetSourceOrTarget.SOURCE, source_ik)
    rtg_controller.set_ik_rig(unreal.RetargetSourceOrTarget.TARGET, ik_rig)
    rtg_controller.set_preview_mesh(unreal.RetargetSourceOrTarget.SOURCE, source_mesh)
    rtg_controller.set_preview_mesh(unreal.RetargetSourceOrTarget.TARGET, mesh)
    # 5.8 currently appends duplicate default ops on repeated calls.
    # This retargeter is generated exclusively by this script.
    rtg_controller.remove_all_ops()
    rtg_controller.add_default_ops()
    assert rtg_controller.get_num_retarget_ops() == 5
    rtg_controller.auto_map_chains(unreal.AutoMapChainType.FUZZY, True)
    for index in range(rtg_controller.get_num_retarget_ops()):
        op = rtg_controller.get_op_controller(index)
        if isinstance(op, unreal.IKRetargetRootMotionController):
            op.set_source_root_bone('root')
            op.set_target_root_bone('SoldierRig')
            op.set_target_pelvis_bone('Hips')
            settings = op.get_settings()
            settings.root_height_source = unreal.RootMotionHeightSource.SNAP_TO_GROUND
            op.set_settings(settings)
    target_side = unreal.RetargetSourceOrTarget.TARGET
    rtg_controller.reset_retarget_pose(rtg_controller.get_current_retarget_pose_name(target_side), [], target_side)
    rtg_controller.auto_align_all_bones(target_side)
    unreal.EditorAssetLibrary.save_loaded_asset(retargeter, only_if_is_dirty=False)

    generated = unreal.IKRetargetBatchOperation.duplicate_and_retarget(
        source_anim_data,
        source_mesh,
        mesh,
        retargeter,
        search="",
        replace="",
        prefix="",
        suffix=f"_Soldier{side}",
        target_path=f"{ROOT}/{side}",
        include_referenced_assets=False,
        overwrite_existing_files=True,
    )
    if len(generated) != 2:
        raise RuntimeError(f"Expected two retargeted clips for {side}, got {generated}")
    for asset in generated:
        clip = asset.get_asset()
        restore_import_units(clip)
        # Preview the authored trajectory. Source root extraction resets the
        # imported conversion root and puts the pelvis below its intended height.
        clip.set_editor_property('force_root_lock', False)
        clip.set_editor_property('enable_root_motion', False)
        unreal.EditorAssetLibrary.save_loaded_asset(clip, only_if_is_dirty=False)
        duration = clip.get_play_length()
        if duration <= 0:
            raise RuntimeError(f"Empty animation: {asset.package_name}")
        samples = []
        for fraction in (0.0, 0.25, 0.5, 0.75):
            pose = unreal.AnimPoseExtensions.get_anim_pose_at_time(
                clip, duration * fraction, unreal.AnimPoseEvaluationOptions())
            bones = {}
            for bone in ("Hips", "LeftFoot", "RightFoot", "LeftHand", "RightHand"):
                transform = unreal.AnimPoseExtensions.get_bone_pose(
                    pose, bone, unreal.AnimPoseSpaces.WORLD)
                position = transform.translation
                bones[bone] = [position.x, position.y, position.z]
            samples.append(bones)
        report["clips"].append({"asset": str(asset.package_name), "duration": duration,
                                "side": side, "sampled_positions_cm": samples})
        REPORT_PATH.write_text(json.dumps(report, indent=2), encoding="utf-8")
    unreal.log(f"Retargeted {side}: {[str(asset.package_name) for asset in generated]}")

unreal.log("Soldier locomotion retarget build completed")
report["status"] = "generated_and_sampled"
REPORT_PATH.write_text(json.dumps(report, indent=2), encoding="utf-8")
