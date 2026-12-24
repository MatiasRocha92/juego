import json
from pathlib import Path
import unreal

result = {}
for side in ('Red', 'Blue'):
    paths = {
        'original': f'/Game/AnimationLab/Soldiers/{side}/HandContactStable/SK_Soldier{side}_Anim',
        'retarget': f'/Game/AnimationLab/Locomotion/{side}/M_Relaxed_Walk_Loop_F_Soldier{side}',
    }
    result[side] = {}
    rtg = unreal.load_asset(f'/Game/AnimationLab/Locomotion/RTG_UEFN_to_Soldier{side}')
    controller = unreal.IKRetargeterController.get_controller(rtg)
    result[side]['ops'] = []
    for index in range(controller.get_num_retarget_ops()):
        op = controller.get_op_controller(index)
        result[side]['ops'].append({'class': op.get_class().get_name(), 'settings': str(op.get_settings()) if hasattr(op,'get_settings') else ''})
    for label, path in paths.items():
        clip = unreal.load_asset(path)
        assert clip, path
        raw_options = unreal.AnimPoseEvaluationOptions(should_retarget=False)
        poses = {'unretargeted': unreal.AnimPoseExtensions.get_anim_pose_at_time(clip, 0, raw_options),
                 'animated': unreal.AnimPoseExtensions.get_anim_pose_at_time(clip, 0, unreal.AnimPoseEvaluationOptions()),
                 'reference': unreal.AnimPoseExtensions.get_reference_pose(clip.get_editor_property('skeleton'))}
        result[side][label] = {}
        for pose_type, pose in poses.items():
            names = unreal.AnimPoseExtensions.get_bone_names(pose)
            data = {}
            for name in names:
                data[str(name)] = {}
                for space in ('LOCAL', 'WORLD'):
                    t = unreal.AnimPoseExtensions.get_bone_pose(pose, name, getattr(unreal.AnimPoseSpaces, space))
                    data[str(name)][space] = {'position': [t.translation.x,t.translation.y,t.translation.z],
                                             'scale': [t.scale3d.x,t.scale3d.y,t.scale3d.z]}
            result[side][label][pose_type] = data
out = Path(unreal.Paths.project_dir()) / 'Evidence/Locomotion/diagnosis.json'
out.write_text(json.dumps(result, indent=2), encoding='utf-8')
unreal.log('LOCOMOTION_DIAGNOSIS_COMPLETE')
