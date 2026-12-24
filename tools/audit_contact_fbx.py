import bpy
import json
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]
for side in ('red','blue'):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(ROOT/f'unreal/AnimationLab/SourceAssets/Soldiers/ContactStudy/soldier_{side}_contact.fbx'))
    rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    print('FBX_ROOTS',side,list(rig.matrix_world),[(b.name,list(b.head_local),list(rig.pose.bones[b.name].scale)) for b in rig.data.bones if not b.parent])
    for frame in (1,31,61,91):
        bpy.context.scene.frame_set(frame);bpy.context.view_layer.update()
        deps=bpy.context.evaluated_depsgraph_get();points=[]
        for ob in bpy.context.scene.objects:
            if ob.type!='MESH':continue
            ev=ob.evaluated_get(deps);mesh=ev.to_mesh();points.extend(ev.matrix_world@v.co for v in mesh.vertices);ev.to_mesh_clear()
        print('FBX_BOUNDS',side,frame,[max(p[i] for p in points)-min(p[i] for p in points) for i in range(3)],'OBJECT_SCALE',list(rig.scale),'ROOT_SCALE',[(b.name,list(b.scale)) for b in rig.pose.bones if not b.parent])
