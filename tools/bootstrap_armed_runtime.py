"""Isolated runtime assets; never modify the accepted source rigs."""
import json
from pathlib import Path
import unreal

report={}
for side in ('Red','Blue'):
    rig_path=f'/Game/AnimationLab/Runtime/CR_ArmedLocomotion{side}'
    rig=unreal.load_asset(rig_path) if unreal.EditorAssetLibrary.does_asset_exist(rig_path) else unreal.EditorAssetLibrary.duplicate_asset('/Game/AnimationLab/Rigs/CR_Soldier'+side,rig_path)
    assert rig
    mesh=unreal.load_asset(f'/Game/AnimationLab/Soldiers/{side}/HandContactStable/SK_Soldier{side}')
    factory=unreal.AnimBlueprintFactory()
    factory.set_editor_property('target_skeleton',mesh.get_editor_property('skeleton'))
    factory.set_editor_property('preview_skeletal_mesh',mesh)
    name='ABP_ArmedLocomotion'+side
    path='/Game/AnimationLab/Runtime/'+name
    bp=unreal.load_asset(path) if unreal.EditorAssetLibrary.does_asset_exist(path) else unreal.AssetToolsHelpers.get_asset_tools().create_asset(name,'/Game/AnimationLab/Runtime',unreal.AnimBlueprint,factory)
    assert bp
    for asset in (rig,bp):assert unreal.EditorAssetLibrary.save_loaded_asset(asset,False)
    report[side]={'rig':rig.get_path_name(),'blueprint':bp.get_path_name()}
out=Path(unreal.Paths.project_dir())/'Evidence/ArmedRuntime'
out.mkdir(parents=True,exist_ok=True)
(out/'bootstrap.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
unreal.log('ARMED_RUNTIME_BOOTSTRAP_PASS')
