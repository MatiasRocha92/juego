"""Export a shared open/reference -> cylinder grip -> reference lab animation."""
import bpy
import json
import sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from soldier_hand_pose import FINGERS,pose_finger
OUT=ROOT/'unreal/AnimationLab/SourceAssets/Soldiers/ContactStudy'
OUT.mkdir(parents=True,exist_ok=True)
profiles=json.loads((ROOT/'unreal/AnimationLab/Evidence/Hands/Cylinder/contact.json').read_text())
for side in ('red','blue'):
    assert all(p['acceptance'] for p in profiles[side].values()),'Contact not accepted: '+side
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/f'unreal/AnimationLab/SourceAssets/Soldiers/Repaired/soldier_{side}_full.blend'))
    rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    # Unreal's Blender importer strips an object named Armature. That removes
    # the blue model's object-level unit transform from the animation hierarchy.
    # Both profiles deliberately retain the same explicit object root instead.
    rig.name='SoldierRig'
    rig.animation_data_clear()
    bpy.context.scene.render.fps=30
    bpy.context.scene.frame_start=1;bpy.context.scene.frame_end=91
    for frame,amount in ((1,0),(16,0),(31,1),(61,1),(76,0),(91,0)):
        bpy.context.scene.frame_set(frame)
        for hand in ('Left','Right'):
            for finger in FINGERS:
                angles=profiles[side][hand]['joint_delta_degrees'][finger]
                pose_finger(rig,hand,finger,[a*amount for a in angles[:3]],angles[3]*amount if len(angles)>3 else 0)
                for i in (1,2,3):rig.pose.bones[hand+'Hand'+finger+str(i)].keyframe_insert(data_path='rotation_quaternion',frame=frame)
    rig.animation_data.action.name='HandContactStudy'
    bpy.context.scene.frame_set(1)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/f'soldier_{side}_contact.blend'))
    bpy.ops.object.select_all(action='DESELECT')
    for ob in bpy.context.scene.objects:
        if ob.type in ('ARMATURE','MESH'):ob.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.export_scene.fbx(filepath=str(OUT/f'soldier_{side}_contact.fbx'),use_selection=True,object_types={'ARMATURE','MESH'},add_leaf_bones=False,bake_anim=True,bake_anim_use_all_actions=False,bake_anim_use_nla_strips=False,bake_anim_simplify_factor=0,mesh_smooth_type='FACE',apply_unit_scale=True,axis_forward='-Y',axis_up='Z',path_mode='COPY',embed_textures=True)
    print('CONTACT_ANIMATION_EXPORT',side,'91 frames at 30fps, source reference at both ends')
print('CONTACT_ANIMATION_EXPORT PASS')
