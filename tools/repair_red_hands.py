"""Geometry-based red glove skin repair. Operates only on a lab copy.

The original has malformed finger joints and no ring/little finger chains.
Connected fingertip islands (UV seams merged analytically) locate each digit.
"""
import bpy
import bmesh
import heapq
from mathutils import Vector

FINGERS = ('Index', 'Middle', 'Ring', 'Pinky')


def repair(rig, meshes):
    report = {}
    # UV seams in the source duplicate coincident glove vertices with different
    # weights. Weld only the hand region (20 microns); UV loops stay separate.
    welded=0
    for ob in meshes:
        hand_groups={g.index for g in ob.vertex_groups if 'Hand' in g.name}
        candidates={v.index for v in ob.data.vertices if any(g.group in hand_groups and g.weight>.01 for g in v.groups)}
        if not candidates:continue
        bm=bmesh.new();bm.from_mesh(ob.data);bm.verts.ensure_lookup_table()
        before=len(bm.verts)
        bmesh.ops.remove_doubles(bm,verts=[bm.verts[i] for i in candidates],dist=.00002)
        welded+=before-len(bm.verts)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(ob.data);bm.free();ob.data.update()
        if ob.data.has_custom_normals:
            ob.data.normals_split_custom_set([(0.,0.,0.)]*len(ob.data.loops))
    report['welded_hand_vertices']=welded
    # Derive the reliable left anatomical frame; mirror it for the malformed right rig.
    wrist_left = rig.data.bones['LeftHand'].head_local.copy()
    forward_left = (rig.data.bones['LeftHandMiddle1'].head_local-wrist_left).normalized()
    across_left = rig.data.bones['LeftHandIndex1'].head_local-rig.data.bones['LeftHandMiddle1'].head_local
    across_left = (across_left-forward_left*across_left.dot(forward_left)).normalized()
    for hand in ('Left', 'Right'):
        mirror = -1 if hand == 'Right' else 1
        forward = Vector((forward_left.x*mirror, forward_left.y, forward_left.z))
        across = Vector((across_left.x*mirror, across_left.y, across_left.z))
        normal = forward.cross(across).normalized()
        wrist = rig.data.bones[hand+'Hand'].head_local.copy()
        samples = []
        for ob in meshes:
            transform = rig.matrix_world.inverted() @ ob.matrix_world
            for vertex in ob.data.vertices:
                weights = {ob.vertex_groups[g.group].name:g.weight for g in vertex.groups}
                if not any(n.startswith(hand+'Hand') and w>.01 for n,w in weights.items()): continue
                p = transform @ vertex.co
                offset = p-wrist
                samples.append((ob, vertex.index, p, offset.dot(forward), offset.dot(across), offset.dot(normal), weights))
        # Beyond the webbing each finger is topologically separate, though seams
        # split a digit into two islands. Merge only islands whose centres agree.
        clusters = []
        for ob in meshes:
            local = {s[1]:s for s in samples if s[0]==ob and s[3]>.16}
            remaining = set(local)
            neighbours = {i:set() for i in remaining}
            for edge in ob.data.edges:
                a,b = edge.vertices
                if a in local and b in local:
                    neighbours[a].add(b); neighbours[b].add(a)
            while remaining:
                island={remaining.pop()}; stack=list(island)
                while stack:
                    for i in neighbours[stack.pop()]:
                        if i in remaining:
                            remaining.remove(i);island.add(i);stack.append(i)
                if len(island)>=10: clusters.append([local[i] for i in island])
        clusters.sort(key=lambda c:sum(s[4] for s in c)/len(c), reverse=True)
        digits=[]
        for cluster in clusters:
            mean=sum(s[4] for s in cluster)/len(cluster)
            if digits and abs(mean-sum(s[4] for s in digits[-1])/len(digits[-1]))<.012:
                digits[-1].extend(cluster)
            else: digits.append(cluster)
        assert len(digits)==4, (hand,'Expected four isolated glove fingers',len(digits))
        digit_labels={(s[0].name,s[1]):finger for finger,digit in zip(FINGERS,digits) for s in digit}
        chains=[]
        for finger, digit in zip(FINGERS,digits):
            tip_along=max(s[3] for s in digit)
            # Fit anatomical centreline from two cross sections, independent of
            # duplicated UV vertices. Reconstruct knuckles inside the webbing.
            low=sorted(digit,key=lambda s:s[3])[:max(8,len(digit)//4)]
            high=[s for s in digit if s[3]>tip_along-.016]
            average=lambda group:sum((s[2] for s in group),Vector())/len(group)
            lower,upper=average(low),average(high)
            axis=(upper-lower).normalized()
            root_along=.137 if finger=='Pinky' else .147
            root=lower+axis*((root_along-(lower-wrist).dot(forward))/axis.dot(forward))
            tip=upper+axis*((tip_along-(upper-wrist).dot(forward))/axis.dot(forward))
            length=(tip-root).length
            assert .065<length<.13,(hand,finger,length)
            joints=[root+(tip-root)*t for t in (0,.48,.76,1)]
            chains.append((finger,joints,axis))
        bpy.context.view_layer.objects.active=rig
        bpy.ops.object.mode_set(mode='EDIT')
        for finger,joints,axis in chains:
            parent=rig.data.edit_bones[hand+'Hand']
            for index in range(1,5):
                name=hand+'Hand'+finger+str(index)
                bone=rig.data.edit_bones.get(name) or rig.data.edit_bones.new(name)
                bone.parent=parent
                bone.use_connect=False
                bone.head=joints[index-1]
                bone.tail=joints[index] if index<4 else joints[-1]+axis*.006
                bone.align_roll(normal)
                parent=bone
        # Terminal thumb bones were exported at the origin too. They have no
        # weights; put them just beyond the last joint rather than across body.
        thumb=rig.data.edit_bones[hand+'HandThumb3']
        previous=rig.data.edit_bones[hand+'HandThumb2']
        direction=(thumb.head-previous.head).normalized()
        thumb.tail=thumb.head+direction*.022
        terminal=rig.data.edit_bones[hand+'HandThumb4']
        terminal.head=thumb.tail;terminal.tail=terminal.head+direction*.006
        terminal.parent=thumb
        bpy.ops.object.mode_set(mode='OBJECT')
        thumb_points=[rig.data.bones[hand+'HandThumb'+str(i)].head_local.copy() for i in (1,2,3)]
        thumb_axis=(thumb_points[-1]-thumb_points[0]).normalized()
        # Continue the separated finger labels towards the webbing along edges,
        # not across an infinite line that can cross another finger's surface.
        for ob in meshes:
            local={s[1]:s for s in samples if s[0]==ob}
            if not local:continue
            adjacency={i:[] for i in local}
            for edge in ob.data.edges:
                a,b=edge.vertices
                if a in local and b in local:
                    cost=(local[a][2]-local[b][2]).length
                    adjacency[a].append((b,cost));adjacency[b].append((a,cost))
            distances={};queue=[]
            for i,s in local.items():
                offset=s[2]-thumb_points[0]
                near_thumb=(offset-thumb_axis*offset.dot(thumb_axis)).length<.02
                label=digit_labels.get((ob.name,i))
                if label is None and near_thumb and offset.dot(thumb_axis)>.045 and s[4]>.075:label='Thumb'
                if label:
                    distances[i]=0.;digit_labels[(ob.name,i)]=label
                    heapq.heappush(queue,(0.,i,label))
            while queue:
                distance,i,label=heapq.heappop(queue)
                if distance>distances[i]:continue
                for j,cost in adjacency[i]:
                    total=distance+cost
                    if total<distances.get(j,float('inf')):
                        distances[j]=total;digit_labels[(ob.name,j)]=label
                        heapq.heappush(queue,(total,j,label))
        counts={finger:[0,0,0] for finger in FINGERS}
        edited=0
        for ob,index,p,along,cross,height,old in samples:
            # Thumb vertices retained inconsistent source weights across seams.
            # Use its own anatomical axis; the four finger islands take priority.
            is_thumb=digit_labels.get((ob.name,index))=='Thumb'
            if is_thumb:
                distance=(p-thumb_points[0]).dot(thumb_axis)
                def thumb_transition(center,width):
                    t=max(0.,min(1.,(distance-center+width)/(2*width)))
                    return t*t*(3-2*t)
                a=thumb_transition(0,.018)
                b=thumb_transition((thumb_points[1]-thumb_points[0]).length,.014)
                c=thumb_transition((thumb_points[2]-thumb_points[0]).length,.012)
                thumb_weights=[1-a,a-b,b-c,c]
                for name in old:ob.vertex_groups[name].remove([index])
                for name,weight in zip([hand+'Hand']+[hand+'HandThumb'+str(i) for i in (1,2,3)],thumb_weights):
                    if weight>0:ob.vertex_groups[name].add([index],weight,'REPLACE')
                continue
            if along<.115:
                # The malformed right index chain also owned part of the palm.
                # Return these weights to Hand, retaining wrist/forearm blending.
                transferred=sum(w for n,w in old.items() if n.startswith(hand+'Hand') and any(f in n for f in FINGERS+('Thumb',)))
                if transferred:
                    for name in old:
                        if name.startswith(hand+'Hand') and any(f in name for f in FINGERS+('Thumb',)):ob.vertex_groups[name].remove([index])
                    ob.vertex_groups[hand+'Hand'].add([index],old.get(hand+'Hand',0)+transferred,'REPLACE')
                continue
            # Nearest centreline in the palm plane. Restrict this to the glove,
            # never sleeves or forearm groups. All weights sum to one.
            label=digit_labels.get((ob.name,index))
            if label:
                finger,joints,axis=next(c for c in chains if c[0]==label)
            else:
                finger,joints,axis=min(chains,key=lambda c:abs((p-c[1][0]).dot(across)))
            root=joints[0]
            distance=(p-root).dot(axis)
            # Do not steal thumb-side palm vertices outside the index.
            if not label and (p-root).dot(across)>.022:continue
            length=(joints[-1]-root).length
            names=[hand+'Hand']+[hand+'Hand'+finger+str(i) for i in range(1,4)]
            if distance<=-.022:
                for name in old:ob.vertex_groups[name].remove([index])
                ob.vertex_groups[hand+'Hand'].add([index],1.,'REPLACE')
                continue
            def transition(center,width):
                t=max(0.,min(1.,(distance-center+width)/(2*width)))
                return t*t*(3-2*t)
            base=transition(-.002,.012)
            middle=transition(.48*length,.009)
            distal=transition(.76*length,.007)
            values=[1-base,base-middle,middle-distal,distal]
            for group in ob.vertex_groups:
                if group.name.startswith(hand+'Hand'):group.remove([index])
            # Candidates past knuckles should not retain malformed arm weights.
            for name in old:
                if name in ob.vertex_groups:ob.vertex_groups[name].remove([index])
            for name,weight in zip(names,values):
                if weight<=0:continue
                group=ob.vertex_groups.get(name) or ob.vertex_groups.new(name=name)
                group.add([index],weight,'REPLACE')
                if name!=hand+'Hand':counts[finger][int(name[-1])-1]+=1
            edited+=1
        assert all(all(n>8 for n in values) for values in counts.values()),(hand,counts)
        report[hand]={'edited_vertices':edited,'weighted_vertices':counts,
                      'joints':{f:[list(p) for p in j] for f,j,a in chains}}
        # Diffuse abrupt weight jumps across the glove surface, preserving the
        # finger separation in topology. Wrist/forearm and distant mesh stay fixed.
        for ob in meshes:
            indices={s[1] for s in samples if s[0]==ob and s[3]>.025}
            if not indices:continue
            adjacency={i:set() for i in indices}
            for edge in ob.data.edges:
                a,b=edge.vertices
                if a in indices and b in indices:
                    adjacency[a].add(b);adjacency[b].add(a)
            values={i:{ob.vertex_groups[g.group].name:g.weight for g in ob.data.vertices[i].groups} for i in indices}
            for iteration in range(8):
                updated={}
                for i,weights in values.items():
                    neighbours=adjacency[i]
                    if not neighbours:updated[i]=weights;continue
                    combined={n:w*.5 for n,w in weights.items()}
                    for j in neighbours:
                        for n,w in values[j].items():combined[n]=combined.get(n,0)+w*.5/len(neighbours)
                    updated[i]=combined
                values=updated
            for i,weights in values.items():
                for g in list(ob.data.vertices[i].groups):ob.vertex_groups[g.group].remove([i])
                total=sum(weights.values())
                for name,weight in weights.items():
                    if weight>0:ob.vertex_groups[name].add([i],weight/total,'REPLACE')
    return report
