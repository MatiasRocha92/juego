import json
from pathlib import Path
import unreal

checks = []
pairs = [('LeftUpLeg','LeftLeg'),('LeftLeg','LeftFoot'),
         ('RightUpLeg','RightLeg'),('RightLeg','RightFoot')]
def position(pose, bone):
    return unreal.AnimPoseExtensions.get_bone_pose(pose, bone, unreal.AnimPoseSpaces.WORLD).translation
for side in ('Red','Blue'):
    retargeter = unreal.load_asset(f'/Game/AnimationLab/Locomotion/RTG_UEFN_to_Soldier{side}')
    controller = unreal.IKRetargeterController.get_controller(retargeter)
    classes = [controller.get_op_controller(i).get_class().get_name() for i in range(controller.get_num_retarget_ops())]
    assert len(classes) == 5 and len(set(classes)) == 5, classes
    for action in ('Walk','Run'):
        path = f'/Game/AnimationLab/Locomotion/{side}/M_Relaxed_{action}_Loop_F_Soldier{side}'
        clip = unreal.load_asset(path)
        reference = unreal.AnimPoseExtensions.get_reference_pose(clip.get_editor_property('skeleton'))
        expected = [(position(reference,a)-position(reference,b)).length() for a,b in pairs]
        max_error = 0.0
        minimum_span = 10000.0
        max_root_height = 0.0
        for frame in range(61):
            pose = unreal.AnimPoseExtensions.get_anim_pose_at_time(
                clip, clip.get_play_length()*frame/60, unreal.AnimPoseEvaluationOptions())
            for (a,b), length in zip(pairs,expected):
                error = abs((position(pose,a)-position(pose,b)).length()-length)
                max_error = max(max_error,error)
            minimum_span = min(minimum_span,(position(pose,'Hips')-position(pose,'LeftFoot')).length())
            max_root_height = max(max_root_height,abs(position(pose,'SoldierRig').z))
        checks.append({'asset':path,'samples':61,'max_segment_error_cm':max_error,
                       'minimum_hip_foot_span_cm':minimum_span,
                       'max_root_height_cm':max_root_height,
                       'unique_ops':classes,
                       'pass':max_error < 0.02 and minimum_span > 20 and max_root_height < 0.01})
out = Path(unreal.Paths.project_dir())/'Evidence/Locomotion/unit_validation.json'
out.write_text(json.dumps(checks,indent=2),encoding='utf-8')
assert all(check['pass'] for check in checks), checks
unreal.log('LOCOMOTION_UNITS_PASS: 244 poses, 976 segment comparisons')
