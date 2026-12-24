"""Export the user's faction rifles for the RTS posture lab, without altering sources."""
import bpy
import json
import sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from imported_weapon import prepare,WEAPONS
OUT=ROOT/'unreal/AnimationLab/SourceAssets/Weapons'
OUT.mkdir(parents=True,exist_ok=True)
report={}
for side in ('red','blue'):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    weapon=prepare(side)
    bpy.ops.object.select_all(action='DESELECT')
    meshes=list(weapon['objects'].values())
    for ob in meshes:ob.select_set(True)
    bpy.context.view_layer.objects.active=meshes[0]
    bpy.ops.object.join()
    obj=bpy.context.object;obj.name='SM_Rifle'+side.title()
    path=OUT/(obj.name+'.fbx')
    bpy.ops.export_scene.fbx(filepath=str(path),use_selection=True,object_types={'MESH'},bake_anim=False,axis_forward='-Y',axis_up='Z',apply_unit_scale=True,path_mode='COPY',embed_textures=True)
    anchors={name:[-v[0]*100,-v[1]*100,v[2]*100] for name,v in weapon.items() if name not in ('objects','support_kind')}
    report[side]={'source':str(WEAPONS[side]['path']),'fbx':str(path),'length_cm':WEAPONS[side]['length']*100,'anchors_cm':anchors,'support_kind':weapon['support_kind'],'coordinate_note':'Expected FBX native mapping X=BlenderX,Y=-BlenderY,Z=BlenderZ; verify imported bounds.'}
(OUT/'manifest.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('UNREAL_WEAPONS_EXPORTED',json.dumps(report))
