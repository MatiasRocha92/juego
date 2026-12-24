import bpy
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
bpy.ops.wm.open_mainfile(filepath=str(ROOT / 'unreal/AnimationLab/SourceAssets/Soldiers/soldier_red_full.blend'))
rig = next(o for o in bpy.context.scene.objects if o.type == 'ARMATURE')
for hand in ('Left', 'Right'):
    bones = rig.data.bones
    wrist = bones[hand+'Hand'].head_local
    forward = (bones[hand+'HandMiddle1'].head_local-wrist).normalized()
    across = (bones[hand+'HandIndex1'].head_local-bones[hand+'HandMiddle1'].head_local).normalized()
    print('BONES',hand,[(b.name,list(b.head_local),list(b.tail_local)) for b in bones if b.name.startswith(hand+'Hand')])
    for ob in bpy.context.scene.objects:
        if ob.type!='MESH' or ob.find_armature()!=rig: continue
        points = {v.index:rig.matrix_world.inverted()@ob.matrix_world@v.co for v in ob.data.vertices}
        candidates = {v.index for v in ob.data.vertices if any(ob.vertex_groups[g.group].name.startswith(hand+'Hand') and g.weight>.01 for g in v.groups)}
        if not candidates: continue
        for threshold in (.14,.16,.18,.20):
            remaining={i for i in candidates if (points[i]-wrist).dot(forward)>threshold}
            adjacency={i:set() for i in remaining}
            for edge in ob.data.edges:
                a,b=edge.vertices
                if a in remaining and b in remaining:
                    adjacency[a].add(b); adjacency[b].add(a)
            clusters=[]
            while remaining:
                cluster={remaining.pop()}; stack=list(cluster)
                while stack:
                    for i in adjacency[stack.pop()]:
                        if i in remaining: remaining.remove(i);cluster.add(i);stack.append(i)
                if len(cluster)<4:continue
                clusters.append({'n':len(cluster),'across':round(sum((points[i]-wrist).dot(across) for i in cluster)/len(cluster),4),'along':[round(min((points[i]-wrist).dot(forward) for i in cluster),4),round(max((points[i]-wrist).dot(forward) for i in cluster),4)]})
            print('CLUSTERS', hand,ob.name,threshold,clusters)
