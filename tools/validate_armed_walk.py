import json
from pathlib import Path
import unreal

root=Path(unreal.Paths.project_dir())
profiles=json.loads((root/'Evidence/Weapons/posture.json').read_text())
build=json.loads((root/'Evidence/ArmedWalk/build.json').read_text())
checks=[]
def key(n,t=unreal.RigElementType.BONE):return unreal.RigElementKey(type=t,name=n)
def bone(p,n):return unreal.AnimPoseExtensions.get_bone_pose(p,n,unreal.AnimPoseSpaces.WORLD)
for side in ('Red','Blue'):
    asset=unreal.load_asset('/Game/AnimationLab/Rigs/CR_Soldier'+side)
    rig=asset.create_control_rig();rig.request_init();h=rig.get_hierarchy()
    ref=h.get_global_transform(key('Spine2'),True)
    offsets={}
    for hand,suffix in (('Left','l'),('Right','r')):
        k=key('hand_ik_'+suffix,unreal.RigElementType.CONTROL)
        item=profiles[side]['controls']['hand_ik_'+suffix]
        t=h.get_local_transform(k,True);t.translation=unreal.Vector(*item['location'])
        t.rotation=unreal.Rotator(pitch=item['rotation'][0],yaw=item['rotation'][1],roll=item['rotation'][2]).quaternion();h.set_local_transform(k,t,False)
        offsets[hand]=unreal.MathLibrary.make_relative_transform(h.get_global_transform(k,False),ref)
    clip=unreal.load_asset(build['bodies'][side]['clip'])
    base=unreal.load_asset(f'/Game/AnimationLab/Locomotion/{side}/M_Relaxed_Walk_Loop_F_Soldier{side}')
    contact_error=0.0;lower_body_error=0.0;raw_body_error=0.0;scale_errors={}
    options=unreal.AnimPoseEvaluationOptions(evaluation_type=unreal.AnimDataEvalType.COMPRESSED)
    for frame in range(61):
        time=clip.get_play_length()*frame/60
        pose=unreal.AnimPoseExtensions.get_anim_pose_at_time(clip,time,options)
        original=unreal.AnimPoseExtensions.get_anim_pose_at_time(base,time,options)
        raw_pose=unreal.AnimPoseExtensions.get_anim_pose_at_time(clip,time,unreal.AnimPoseEvaluationOptions())
        raw_original=unreal.AnimPoseExtensions.get_anim_pose_at_time(base,time,unreal.AnimPoseEvaluationOptions())
        for name in unreal.AnimPoseExtensions.get_bone_names(pose):
            error=(bone(pose,name).scale3d-bone(original,name).scale3d).length()
            if error>.02:scale_errors[str(name)]=max(error,scale_errors.get(str(name),0))
        for hand,offset in offsets.items():
            expected=unreal.MathLibrary.compose_transforms(offset,bone(pose,'Spine2'))
            contact_error=max(contact_error,(bone(pose,hand+'Hand').translation-expected.translation).length())
        for name in ('Hips','Spine2','LeftLeg','RightLeg','LeftFoot','RightFoot'):
            lower_body_error=max(lower_body_error,(bone(pose,name).translation-bone(original,name).translation).length())
            raw_body_error=max(raw_body_error,(bone(raw_pose,name).translation-bone(raw_original,name).translation).length())
    checks.append({'side':side,'samples':61,'compressed_wrist_error_cm':contact_error,
                   'locomotion_position_error_cm':lower_body_error,
                   'raw_locomotion_position_error_cm':raw_body_error,
                   'bone_scale_errors':scale_errors,
                   # Recompression can redistribute codec error across tracks.
                   # Require unchanged authored motion and <5 mm codec deviation.
                   'pass':contact_error<0.5 and lower_body_error<0.5 and raw_body_error<0.01 and not scale_errors})
(root/'Evidence/ArmedWalk/validation.json').write_text(json.dumps(checks,indent=2),encoding='utf-8')
assert all(c['pass'] for c in checks),checks
unreal.log('ARMED_WALK_COMPRESSED_PASS')
