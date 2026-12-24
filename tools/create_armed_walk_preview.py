import json
from pathlib import Path
import unreal

MAP='/Game/AnimationLab/Maps/ArmedWalkChestLocalPreview'
editor=unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
actors=unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
assert not unreal.EditorAssetLibrary.does_asset_exist(MAP), 'Preserve existing preview'
report=json.loads((Path(unreal.Paths.project_dir())/'Evidence/ArmedWalk/build.json').read_text())
assert report['status']=='baked_contacts_verified'
assert editor.new_level(MAP)
floor=actors.spawn_actor_from_class(unreal.StaticMeshActor,unreal.Vector(0,0,-10))
floor.static_mesh_component.set_static_mesh(unreal.load_asset('/Engine/BasicShapes/Cube'))
floor.set_actor_scale3d(unreal.Vector(20,20,.2))
light=actors.spawn_actor_from_class(unreal.DirectionalLight,unreal.Vector(0,0,400),unreal.Rotator(-45,-35,0))
light.light_component.set_editor_property('intensity',4.0)
actors.spawn_actor_from_class(unreal.SkyLight,unreal.Vector(0,0,300))
for index,side in enumerate(('Red','Blue')):
    data=report['bodies'][side]
    soldier=actors.spawn_actor_from_class(unreal.SkeletalMeshActor,unreal.Vector(index*200,0,0))
    soldier.set_actor_label('ArmedWalk_'+side)
    component=soldier.skeletal_mesh_component
    component.set_skeletal_mesh_asset(unreal.load_asset(f'/Game/AnimationLab/Soldiers/{side}/HandContactStable/SK_Soldier{side}'))
    component.override_animation_data(unreal.load_asset(data['clip']),True,True,0,1)
    component.set_update_animation_in_editor(True)
    rifle=actors.spawn_actor_from_class(unreal.StaticMeshActor,unreal.Vector())
    rifle.set_actor_label('RifleAttached_'+side)
    rifle.static_mesh_component.set_mobility(unreal.ComponentMobility.MOVABLE)
    rifle.static_mesh_component.set_static_mesh(unreal.load_asset(f'/Game/AnimationLab/Weapons/{side}/SM_Rifle{side}'))
    rifle.static_mesh_component.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
    rule=unreal.AttachmentRule.KEEP_RELATIVE
    assert rifle.attach_to_component(component,'Spine2',rule,rule,rule,False)
    t=data['weapon_relative']
    relative=unreal.Transform(location=unreal.Vector(*t['location']),rotation=unreal.Rotator(pitch=t['rotation'][0],yaw=t['rotation'][1],roll=t['rotation'][2]),scale=unreal.Vector(*t['scale']))
    rifle.set_actor_relative_transform(relative,False,True)
unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).set_level_viewport_camera_info(unreal.Vector(450,750,260),unreal.Rotator(-12,-118,0))
assert editor.save_current_level()
unreal.log('ARMED_WALK_PREVIEW_SAVED')
