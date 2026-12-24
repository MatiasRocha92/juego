"""UEA-002: inspect actual surface stretch and side views of the red glove."""
import bpy
import json
import sys
from pathlib import Path
from mathutils import Vector,Quaternion
from math import radians
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'unreal/AnimationLab/Evidence/Hands/Folds'
OUT.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'unreal/AnimationLab/SourceAssets/Soldiers/Repaired/soldier_red_full.blend'))
rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.find_armature()==rig]
report={};metrics={}
for hand in ('Left','Right'):
    wrist=rig.data.bones[hand+'Hand'].head_local
    index=rig.data.bones[hand+'HandIndex1'].head_local
    pinky=rig.data.bones[hand+'HandPinky1'].head_local
    palm=(index-wrist).cross(pinky-wrist).normalized()
    if palm.dot(rig.data.bones[hand+'HandThumb3'].head_local-wrist)<0:palm.negate()
    forward=((index+pinky)/2-wrist).normalized()
    across=forward.cross(palm).normalized()
    for finger in ('Index','Middle','Ring','Pinky','Thumb'):
        for i,angle in enumerate((25,35,20),1):
            b=rig.data.bones[hand+'Hand'+finger+str(i)]
            axis=(b.tail_local-b.head_local).normalized().cross(palm).normalized()
            p=rig.pose.bones[b.name];p.rotation_mode='QUATERNION'
            p.rotation_quaternion=Quaternion(b.matrix_local.to_quaternion().inverted()@axis,radians(angle))
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    errors=[];maximum=0.;edge_count=0
    for ob in meshes:
        ev=ob.evaluated_get(deps);mesh=ev.to_mesh()
        for e in ob.data.edges:
            a,b=e.vertices
            rest=(ob.data.vertices[a].co-ob.data.vertices[b].co).length
            if rest<.00001:continue
            if not any(ob.vertex_groups[g.group].name.startswith(hand+'Hand') and g.weight>.01 for g in ob.data.vertices[a].groups):continue
            posed=(mesh.vertices[a].co-mesh.vertices[b].co).length
            maximum=max(maximum,posed/rest);edge_count+=1
            if posed/rest>1.7:
                errors.append({'mesh':ob.name,'vertices':[a,b],'ratio':posed/rest,'points':[list(ob.data.vertices[i].co) for i in (a,b)],'weights':[{ob.vertex_groups[g.group].name:g.weight for g in ob.data.vertices[i].groups} for i in (a,b)]})
        ev.to_mesh_clear()
    report[hand]=sorted(errors,key=lambda e:e['ratio'],reverse=True)
    metrics[hand]={'max_edge_stretch':maximum,'checked_edges':edge_count,'limit':1.7,'pass':maximum<=1.7}
    scene=bpy.context.scene
    scene.render.engine='BLENDER_WORKBENCH';scene.display.shading.color_type='SINGLE';scene.display.shading.single_color=(.6,.6,.6)
    scene.display.shading.show_cavity=True
    scene.render.resolution_x=900;scene.render.resolution_y=700;scene.render.resolution_percentage=100
    center=rig.matrix_world@(wrist+forward*.14)
    for view,offset in [('side',across),('palm',palm),('dorsal',-palm)]:
        bpy.ops.object.camera_add(location=center+offset*.5)
        cam=bpy.context.object;cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=.38;scene.camera=cam
        scene.render.filepath=str(OUT/f'{hand}_{view}.png');bpy.ops.render.render(write_still=True);bpy.data.objects.remove(cam,do_unlink=True)
    for b in rig.pose.bones:b.rotation_quaternion=Quaternion()
(OUT/'stretch.json').write_text(json.dumps(report,indent=2))
(OUT/'regression.json').write_text(json.dumps(metrics,indent=2))
print('FOLDS',json.dumps({h:[(e['mesh'],e['vertices'],round(e['ratio'],2),e['weights']) for e in errors[:8]] for h,errors in report.items()}))
assert all(m['pass'] for m in metrics.values()),metrics
print('FOLD_REGRESSION PASS',json.dumps(metrics))
