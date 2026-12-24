"""Deformation isolation checks and real renders, not weapon-grip acceptance."""
import bpy
import json
import math
import sys
from pathlib import Path
from mathutils import Vector
from mathutils.kdtree import KDTree

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from soldier_hand_pose import pose_finger
OUT=ROOT/'unreal/AnimationLab/Evidence/Hands/Repaired'
OUT.mkdir(parents=True,exist_ok=True)
report={}


def snapshot(meshes):
    bpy.context.view_layer.update()
    depsgraph=bpy.context.evaluated_depsgraph_get()
    result={}
    for ob in meshes:
        evaluated=ob.evaluated_get(depsgraph)
        mesh=evaluated.to_mesh()
        result[ob.name]=[evaluated.matrix_world@v.co for v in mesh.vertices]
        evaluated.to_mesh_clear()
    return result


def curl(rig,hand,finger,amount):
    pose_finger(rig,hand,finger,[angle*amount for angle in (25,35,20)])


for side in ('red','blue'):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/f'unreal/AnimationLab/SourceAssets/Soldiers/soldier_{side}_full.blend'))
    original_points={o.name:[o.matrix_world@v.co for v in o.data.vertices] for o in bpy.context.scene.objects if o.type=='MESH'}
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/f'unreal/AnimationLab/SourceAssets/Soldiers/Repaired/soldier_{side}_full.blend'))
    rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.find_armature()==rig]
    baseline=snapshot(meshes)
    maximum_rest_change=0.
    for ob in meshes:
        tree=KDTree(len(baseline[ob.name]))
        for i,point in enumerate(baseline[ob.name]):tree.insert(point,i)
        tree.balance()
        for point in original_points[ob.name]:
            maximum_rest_change=max(maximum_rest_change,tree.find(point)[2])
    assert maximum_rest_change<.000025,(side,'Changed source proportions',maximum_rest_change)
    checks=[]
    for hand in ('Left','Right'):
        for finger in ('Index','Middle','Ring','Pinky','Thumb'):
            for i in (1,2,3):
                name=hand+'Hand'+finger+str(i)
                assert name in rig.data.bones,(side,name)
                assert any(any(ob.vertex_groups[g.group].name==name and g.weight>.001 for g in v.groups) for ob in meshes for v in ob.data.vertices),(side,'unweighted',name)
            curl(rig,hand,finger,1)
            posed=snapshot(meshes)
            moved=0;unexpected=0;maximum=0.
            for ob in meshes:
                for v,old,new in zip(ob.data.vertices,baseline[ob.name],posed[ob.name]):
                    distance=(new-old).length
                    assert math.isfinite(distance)
                    if distance<.00001:continue
                    weights={ob.vertex_groups[g.group].name:g.weight for g in v.groups}
                    if not any(n.startswith(hand+'Hand'+finger) and w>.00001 for n,w in weights.items()):unexpected+=1
                    moved+=1;maximum=max(maximum,distance)
            assert moved>15,(side,hand,finger,'no deformation')
            assert unexpected==0,(side,hand,finger,'moves unrelated vertices',unexpected)
            checks.append({'hand':hand,'finger':finger,'moved_vertices':moved,'unrelated_vertices_moved':unexpected,'max_displacement_m':maximum})
            curl(rig,hand,finger,0)
    # Weight normalization on repaired red glove (source body weights are not altered).
    weight_errors=[]
    if side=='red':
        for ob in meshes:
            for v in ob.data.vertices:
                groups=[(ob.vertex_groups[g.group].name,g.weight) for g in v.groups]
                if any(('HandRing' in n or 'HandPinky' in n) and w>0 for n,w in groups):
                    if abs(sum(w for n,w in groups)-1)>.0001:weight_errors.append([ob.name,v.index])
        assert not weight_errors,weight_errors[:5]
    scene=bpy.context.scene
    scene.render.engine='BLENDER_WORKBENCH'
    scene.display.shading.light='STUDIO'
    scene.display.shading.color_type='SINGLE'
    scene.display.shading.single_color=(.55,.55,.55)
    scene.display.shading.show_cavity=True
    scene.display.shading.show_shadows=True
    scene.render.resolution_x=800;scene.render.resolution_y=800
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG'
    for hand in ('Left','Right'):
        wrist=rig.matrix_world@rig.data.bones[hand+'Hand'].head_local
        middle=rig.matrix_world@rig.data.bones[hand+'HandMiddle1'].head_local
        index=rig.matrix_world@rig.data.bones[hand+'HandIndex1'].head_local
        pinky=rig.matrix_world@rig.data.bones[hand+'HandPinky1'].head_local
        forward=(middle-wrist).normalized()
        normal=(index-wrist).cross(pinky-wrist).normalized()
        center=wrist+forward*.12
        bpy.ops.object.camera_add(location=center+normal*.45-forward*.13)
        camera=bpy.context.object
        camera.rotation_euler=(center-camera.location).to_track_quat('-Z','Y').to_euler()
        camera.data.type='ORTHO';camera.data.ortho_scale=.38
        scene.camera=camera
        for pose,amount in (('reference',0),('flex',1)):
            for finger in ('Index','Middle','Ring','Pinky','Thumb'):curl(rig,hand,finger,amount)
            scene.render.filepath=str(OUT/f'{side}_{hand}_{pose}.png')
            bpy.ops.render.render(write_still=True)
        for finger in ('Index','Middle','Ring','Pinky','Thumb'):curl(rig,hand,finger,0)
        bpy.data.objects.remove(camera,do_unlink=True)
    report[side]={'checks':checks,'weight_errors':weight_errors,'bone_count':len(rig.data.bones),'maximum_rest_surface_change_m':maximum_rest_change}
    print('HAND_CHECKS',side,json.dumps(report[side]))
(OUT/'validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('HAND_VALIDATION PASS: isolation only; grip and common reference pose not accepted')
