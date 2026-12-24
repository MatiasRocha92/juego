"""Bake the existing arm IK against animated chest motion, preserving locomotion.

Only generated ArmedWalk assets are written. This is a laboratory proof, not a
runtime procedural animation graph or a reload/inventory implementation.
"""
import json
from pathlib import Path
import unreal

ROOT = Path(unreal.Paths.project_dir())
OUT = ROOT/'Evidence/ArmedWalk'
OUT.mkdir(parents=True, exist_ok=True)
profiles = json.loads((ROOT/'Evidence/Weapons/posture.json').read_text())
report = {'status':'running','bodies':{},'visual_validation':'pending'}
def write():
    (OUT/'build.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
def key(name,kind=unreal.RigElementType.BONE):
    return unreal.RigElementKey(type=kind,name=name)
def from_profile(item,base):
    base.translation = unreal.Vector(*item['location'])
    base.rotation = unreal.Rotator(pitch=item['rotation'][0],yaw=item['rotation'][1],roll=item['rotation'][2]).quaternion()
    return base
write()
for side in ('Red','Blue'):
    source_path=f'/Game/AnimationLab/Locomotion/{side}/M_Relaxed_Walk_Loop_F_Soldier{side}'
    target_path=f'/Game/AnimationLab/ArmedWalk/Walk_Rifle_ChestLocal_{side}'
    source=unreal.load_asset(source_path)
    assert source
    asset=unreal.load_asset('/Game/AnimationLab/Rigs/CR_Soldier'+side)
    asset.recompile_vm()
    rig=asset.create_control_rig(); rig.request_init()
    h=rig.get_hierarchy();event=str(rig.get_supported_events()[0])
    bone_keys=[k for k in h.get_all_keys() if k.type==unreal.RigElementType.BONE]
    arm_keys=[k for k in bone_keys if any(str(k.name).startswith(p) for p in ('LeftArm','LeftForeArm','LeftHand','RightArm','RightForeArm','RightHand'))]
    chest_reference=h.get_global_transform(key('Spine2'),True)
    control_offsets={}
    for name,item in profiles[side]['controls'].items():
        k=key(name,unreal.RigElementType.CONTROL)
        h.set_local_transform(k,from_profile(item,h.get_local_transform(k,True)),False)
        if name.startswith(('hand_ik_','elbow_pole_')):
            control_offsets[name]=unreal.MathLibrary.make_relative_transform(h.get_global_transform(k,False),chest_reference)
    weapon=unreal.Transform(location=unreal.Vector(*profiles[side]['weapon_location']),
                            rotation=unreal.Rotator(yaw=profiles[side]['weapon_yaw']))
    weapon_relative=unreal.MathLibrary.make_relative_transform(weapon,chest_reference)
    tracks={str(k.name):([],[],[]) for k in arm_keys}
    maximum_error=0.0
    count=unreal.AnimationLibrary.get_num_keys(source)
    for frame in range(count):
        pose=unreal.AnimPoseExtensions.get_anim_pose_at_time(source,source.get_play_length()*frame/(count-1),unreal.AnimPoseEvaluationOptions())
        for k in bone_keys:
            h.set_global_transform(k,unreal.AnimPoseExtensions.get_bone_pose(pose,k.name,unreal.AnimPoseSpaces.WORLD),False,True)
        # FK controls are parented to finger bones. Preserve their local pose
        # after importing the animated body; do not leave world-space caches behind.
        for name,item in profiles[side]['controls'].items():
            if name.startswith('finger_'):
                k=key(name,unreal.RigElementType.CONTROL)
                h.set_local_transform(k,from_profile(item,h.get_local_transform(k,True)),False)
        chest=h.get_global_transform(key('Spine2'),False)
        goals={}
        for name,offset in control_offsets.items():
            target=unreal.MathLibrary.compose_transforms(offset,chest)
            h.set_global_transform(key(name,unreal.RigElementType.CONTROL),target,False)
            if name.startswith('hand_ik_'):goals[name[-1]]=target.translation
        assert rig.execute_event(event)
        for hand,suffix in (('Left','l'),('Right','r')):
            maximum_error=max(maximum_error,(h.get_global_transform(key(hand+'Hand'),False).translation-goals[suffix]).length())
        for k in arm_keys:
            t=h.get_local_transform(k,False)
            p,q,s=tracks[str(k.name)];p.append(t.translation);q.append(t.rotation);s.append(t.scale3d)
    assert maximum_error < 0.1, (side,maximum_error)
    clip=unreal.load_asset(target_path) if unreal.EditorAssetLibrary.does_asset_exist(target_path) else unreal.EditorAssetLibrary.duplicate_asset(source_path,target_path)
    assert clip
    controller=clip.get_editor_property('controller')
    controller.open_bracket('Armed walk from chest-relative contacts',False)
    try:
        for name,values in tracks.items():assert controller.set_bone_track_keys(name,*values,False)
    finally:controller.close_bracket(False)
    assert unreal.EditorAssetLibrary.save_loaded_asset(clip,False)
    r=weapon_relative.rotation.rotator();p=weapon_relative.translation;s=weapon_relative.scale3d
    report['bodies'][side]={'clip':target_path,'frames':count,'max_wrist_error_cm':maximum_error,
                           'weapon_bone':'Spine2','weapon_relative':{'location':[p.x,p.y,p.z],
                           'rotation':[r.pitch,r.yaw,r.roll],'scale':[s.x,s.y,s.z]}}
    write()
report['status']='baked_contacts_verified'
write()
unreal.log('ARMED_WALK_BUILD_PASS')
