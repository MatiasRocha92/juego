"""Geometric cylinder contact experiment, shared across the two original rigs.

Coordinate descent on actual skinned glove vertices, with collision penalty.
Not a runtime solver, weapon IK or a substitute for Unreal Control Rig.
"""
import bpy
import json
import sys
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from soldier_hand_pose import FINGERS,hand_frame,pose_finger,finger_limits
OUT=ROOT/'unreal/AnimationLab/Evidence/Hands/Cylinder'
OUT.mkdir(parents=True,exist_ok=True)
report={}
for side in ('red','blue'):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/f'unreal/AnimationLab/SourceAssets/Soldiers/Repaired/soldier_{side}_full.blend'))
    rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.find_armature()==rig]
    report[side]={}
    for hand in ('Left','Right'):
        wrist,forward,palm,across=hand_frame(rig,hand)
        roots=[rig.data.bones[hand+'Hand'+f+'1'].head_local for f in FINGERS[:-1]]
        lengths=[sum((rig.data.bones[hand+'Hand'+f+str(i+1)].head_local-rig.data.bones[hand+'Hand'+f+str(i)].head_local).length for i in (1,2,3)) for f in FINGERS[:-1]]
        length=sum(lengths)/len(lengths)
        radius=length*.25
        center=sum(roots,Vector())/4+forward*length*.38+palm*(radius+length*.12)
        half_length=max(abs((p-center).dot(across)) for p in roots)+length*.65
        hand_indices={};finger_indices={f:{} for f in FINGERS};tip_indices={f:{} for f in FINGERS}
        for ob in meshes:
            selected=[]
            for v in ob.data.vertices:
                weights={ob.vertex_groups[g.group].name:g.weight for g in v.groups}
                if sum(w for n,w in weights.items() if n.startswith(hand+'Hand'))<.1:continue
                selected.append(v.index)
                for f in FINGERS:
                    if sum(w for n,w in weights.items() if n.startswith(hand+'Hand'+f))>.002:finger_indices[f].setdefault(ob.name,[]).append(v.index)
                    if weights.get(hand+'Hand'+f+'3',0)>.3:tip_indices[f].setdefault(ob.name,[]).append(v.index)
            if selected:hand_indices[ob.name]=selected
        active=[o for o in meshes if o.name in hand_indices]
        inverse=rig.matrix_world.inverted()
        def evaluate():
            bpy.context.view_layer.update();deps=bpy.context.evaluated_depsgraph_get();points={}
            for ob in active:
                ev=ob.evaluated_get(deps);mesh=ev.to_mesh();transform=inverse@ev.matrix_world
                points[ob.name]={i:transform@mesh.vertices[i].co for i in hand_indices[ob.name]};ev.to_mesh_clear()
            return points
        def radial(point):
            offset=point-center
            return (offset-across*offset.dot(across)).length
        def score(finger,parameters):
            pose_finger(rig,hand,finger,parameters[:3],parameters[3] if len(parameters)>3 else 0)
            points=evaluate()
            distances=[radial(points[name][i]) for name,ids in finger_indices[finger].items() for i in ids]
            tips=[radial(points[name][i]) for name,ids in tip_indices[finger].items() for i in ids]
            deficits=[max(0,radius+.0008-d)**2 for d in distances]
            penetration=sum(deficits)/len(deficits)+max(deficits)
            contact=sum((d-radius-length*.06)**2 for d in tips)/len(tips)
            return penetration*1000+contact
        poses={}
        for finger in FINGERS:
            limits=finger_limits(rig,hand,finger)
            solutions=[]
            for seed in (0,.4,.75):
                parameters=[max(low,min(high,(high+low)*seed)) for low,high in limits]
                best=score(finger,parameters)
                for step in (35,18,9,4,2,1):
                    for repeat in range(2):
                        for joint,(low,high) in enumerate(limits):
                            selected=parameters[:]
                            for sign in (-1,1):
                                trial=parameters[:];trial[joint]=max(low,min(high,trial[joint]+sign*step))
                                value=score(finger,trial)
                                if value<best:best=value;selected=trial
                            parameters=selected
                    score(finger,parameters)
                solutions.append((best,parameters))
            best,parameters=min(solutions,key=lambda s:s[0]);score(finger,parameters)
            poses[finger]=parameters
        points=evaluate()
        penetrations=[];contacts={}
        for name,values in points.items():
            for i,p in values.items():
                if abs((p-center).dot(across))<half_length:
                    penetrations.append(max(0,radius-radial(p)))
        sampled_surface_penetrations=[]
        for ob in active:
            values=points[ob.name]
            for polygon in ob.data.polygons:
                if not all(i in values for i in polygon.vertices):continue
                corners=[values[i] for i in polygon.vertices]
                samples=[sum(corners,Vector())/len(corners)]+[(a+b)/2 for a,b in zip(corners,corners[1:]+corners[:1])]
                for p in samples:
                    if abs((p-center).dot(across))<half_length:sampled_surface_penetrations.append(max(0,radius-radial(p)))
        for finger in FINGERS:
            contacts[finger]=min((abs(radial(points[n][i])-radius) for n,ids in tip_indices[finger].items() for i in ids if abs((points[n][i]-center).dot(across))<half_length),default=float('inf'))
        maximum=max(penetrations,default=0)
        sampled_maximum=max(sampled_surface_penetrations,default=0)
        result={'radius_m':radius,'center_armature':list(center),'axis_armature':list(across),'half_length_m':half_length,'joint_delta_degrees':poses,'max_vertex_penetration_m':maximum,'max_sampled_surface_penetration_m':sampled_maximum,'tip_surface_gap_m':contacts,'acceptance':max(maximum,sampled_maximum)<=.0015 and all(d<=.006 for d in contacts.values())}
        report[side][hand]=result
        print('CYLINDER',side,hand,json.dumps(result),flush=True)
        # Save an inspectable scene and actual render, keeping source assets clean.
        bpy.ops.mesh.primitive_cylinder_add(vertices=64,radius=radius,depth=half_length*2,location=rig.matrix_world@center)
        cylinder=bpy.context.object;cylinder.rotation_euler=across.to_track_quat('Z','Y').to_euler();cylinder.color=(.15,.45,.8,1)
        scene=bpy.context.scene;scene.render.engine='BLENDER_WORKBENCH';scene.display.shading.color_type='OBJECT'
        for ob in meshes:ob.color=(.65,.65,.65,1)
        scene.display.shading.show_cavity=True;scene.render.resolution_x=900;scene.render.resolution_y=700;scene.render.resolution_percentage=100
        target=rig.matrix_world@(center-palm*radius)
        bpy.ops.object.camera_add(location=target+across*.35-palm*.22)
        camera=bpy.context.object;camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler();camera.data.type='ORTHO';camera.data.ortho_scale=length*3.8;scene.camera=camera
        scene.render.filepath=str(OUT/f'{side}_{hand}.png');bpy.ops.render.render(write_still=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(OUT/f'{side}_{hand}.blend'))
        bpy.data.objects.remove(camera,do_unlink=True);bpy.data.objects.remove(cylinder,do_unlink=True)
        for f in FINGERS:pose_finger(rig,hand,f,[0,0,0])
(OUT/'contact.json').write_text(json.dumps(report,indent=2))
assert all(p['acceptance'] for hands in report.values() for p in hands.values()),report
print('CYLINDER PASS: 4 static hand contacts; runtime/interpolation collisions not tested')
