"""Standalone inspection map; preserves the existing armed posture laboratory."""
import unreal

MAP = '/Game/AnimationLab/Maps/LocomotionPreview'
editor = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
assert not unreal.EditorAssetLibrary.does_asset_exist(MAP), 'Preview map already exists; do not overwrite'
assert editor.new_level(MAP)
floor = actors.spawn_actor_from_class(unreal.StaticMeshActor, unreal.Vector(0,0,-10))
floor.static_mesh_component.set_static_mesh(unreal.load_asset('/Engine/BasicShapes/Cube'))
floor.set_actor_scale3d(unreal.Vector(20,20,0.2))
light = actors.spawn_actor_from_class(unreal.DirectionalLight, unreal.Vector(0,0,400), unreal.Rotator(-45,-35,0))
light.light_component.set_editor_property('intensity',4.0)
actors.spawn_actor_from_class(unreal.SkyLight,unreal.Vector(0,0,300))
for row,side in enumerate(('Red','Blue')):
    mesh = unreal.load_asset(f'/Game/AnimationLab/Soldiers/{side}/HandContactStable/SK_Soldier{side}')
    for column,action in enumerate(('Walk','Run')):
        clip = unreal.load_asset(f'/Game/AnimationLab/Locomotion/{side}/M_Relaxed_{action}_Loop_F_Soldier{side}')
        actor = actors.spawn_actor_from_class(unreal.SkeletalMeshActor,unreal.Vector(column*220,row*280,0))
        actor.set_actor_label(f'{side}_{action}')
        component = actor.skeletal_mesh_component
        component.set_skeletal_mesh_asset(mesh)
        component.override_animation_data(clip,True,True,0.0,1.0)
        component.set_update_animation_in_editor(True)
unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).set_level_viewport_camera_info(
    unreal.Vector(650,-800,470),unreal.Rotator(-20,120,0))
assert editor.save_current_level()
unreal.log('LOCOMOTION_PREVIEW_SAVED')
