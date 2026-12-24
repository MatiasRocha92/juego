"""JUG-016: append compact prone/support clips; preserve previous actions/mesh/rig.
Run after build_compressed_pose.py, before export_rifle_clearance.py and Godot import.
"""
import bpy
import json
from pathlib import Path
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
REPORT = ROOT / 'logs/jug016'
REPORT.mkdir(parents=True, exist_ok=True)


def assign(rig, action):
    rig.animation_data.action = action
    if rig.animation_data.action_suitable_slots:
        rig.animation_data.action_slot = rig.animation_data.action_suitable_slots[0]


for side in ('blue', 'red'):
    source = ROOT / 'assets/characters/source' / f'soldier_{side}.blend'
    bpy.ops.wm.open_mainfile(filepath=str(source))
    rig = bpy.data.objects['InfantryRig']
    scene = bpy.context.scene
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    weapon = rig.pose.bones['Weapon']
    meshes = [ob for ob in scene.objects if ob.type == 'MESH' and
              any(g.name in ('Weapon', 'Magazine') for g in ob.vertex_groups)]
    body_meshes = [ob for ob in scene.objects if ob.type == 'MESH' and ob not in meshes]
    vertices = [ob.matrix_world @ v.co for ob in meshes for v in ob.data.vertices]
    back = max(p.y for p in vertices)
    stock = [p for p in vertices if p.y > back - .025]
    butt = sum(stock, Vector()) / len(stock)
    rest_inverse = weapon.bone.matrix_local.inverted()
    endpoints = {}
    chest_positions = {}
    for name, clip in [('standing', 'idle_compressed'), ('crouched', 'crouch_idle_compressed')]:
        assign(rig, bpy.data.actions[clip])
        scene.frame_set(1)
        bpy.context.view_layer.update()
        endpoints[name] = weapon.matrix @ rest_inverse
        chest_positions[name] = rig.pose.bones['Chest'].head.copy()
    assign(rig, bpy.data.actions['prone_idle'])
    scene.frame_set(1)
    bpy.context.view_layer.update()
    chest_positions['prone'] = rig.pose.bones['Chest'].head.copy()
    # Across the chest, horizontal, rather than projecting forward into the wall.
    compact = Matrix.Translation(Vector((-.38, -.50 if side == 'blue' else -.56, .47))) @ \
        Matrix.Rotation(1.5707963267948966, 4, 'Z') @ Matrix.Translation(-butt)
    clips = {'prone_idle_compressed': 'prone_idle', 'prone_raise_compressed': 'prone_raise',
             'prone_transition_compressed': 'prone_transition', 'crouch_transition_compressed': 'crouch_transition'}
    report = {'clips': {}, 'max_wrist_error_m': 0.0, 'min_gun_height_m': 100.0}
    for name, original_name in clips.items():
        if bpy.data.actions.get(name):
            for track in list(rig.animation_data.nla_tracks):
                if track.name == name:
                    rig.animation_data.nla_tracks.remove(track)
            bpy.data.actions.remove(bpy.data.actions[name])
        original = bpy.data.actions[original_name]
        start, end = map(int, original.frame_range)
        assign(rig, original)
        constraints = []
        for code in 'LR':
            ik = rig.pose.bones[f'ArmLower.{code}'].constraints.new('IK')
            ik.target, ik.subtarget, ik.chain_count = rig, f'Grip.{code}', 2
            constraints.append((rig.pose.bones[f'ArmLower.{code}'], ik))
        samples = []
        subdivisions = 1 if name == 'prone_idle_compressed' else 4
        for sample in range((end - start) * subdivisions + 1):
            frame = start + sample / subdivisions
            scene.frame_set(int(frame), subframe=frame - int(frame))
            bpy.context.view_layer.update()
            # Keep a real mesh support on the floor between authored keys, too.
            # The raise hands back to the unchanged legacy aimed body at its end.
            depsgraph = bpy.context.evaluated_depsgraph_get()
            lowest = 100.0
            for ob in body_meshes:
                evaluated = ob.evaluated_get(depsgraph)
                mesh = evaluated.to_mesh()
                lowest = min(lowest, min((evaluated.matrix_world @ v.co).z for v in mesh.vertices))
                evaluated.to_mesh_clear()
            support_weight = 1.0 - (frame-start)/(end-start) if name == 'prone_raise_compressed' else 1.0
            root_bone = rig.pose.bones['Root']
            root_bone.matrix = Matrix.Translation(Vector((0,0,(.002-lowest)*support_weight))) @ root_bone.matrix
            bpy.context.view_layer.update()
            if name == 'crouch_transition_compressed':
                t = (frame-start)/(end-start)
                desired = endpoints['standing'].lerp(endpoints['crouched'], t)
                reference = chest_positions['standing'].lerp(chest_positions['crouched'], t)
            elif name == 'prone_transition_compressed':
                desired = endpoints['standing'].lerp(endpoints['crouched'], (frame-1)/8) if frame <= 9 else \
                    endpoints['crouched'].lerp(compact, (frame-9)/20)
                reference = chest_positions['standing'].lerp(chest_positions['crouched'], (frame-1)/8) if frame <= 9 else \
                    chest_positions['crouched'].lerp(chest_positions['prone'], (frame-9)/20)
            elif name == 'prone_raise_compressed':
                desired = compact.lerp(weapon.matrix @ rest_inverse, (frame-start)/(end-start))
            else:
                desired = compact
            if 'transition' in name:
                desired = Matrix.Translation(rig.pose.bones['Chest'].head - reference) @ desired
            # Project the rigid grip pair into both arm reach spheres. This is
            # an offline authoring constraint; no runtime IK or rifle scaling.
            for iteration in range(40):
                correction = Vector()
                count = 0
                for code in 'LR':
                    shoulder = rig.pose.bones[f'ArmUpper.{code}'].head
                    grip = desired @ rig.data.bones[f'Grip.{code}'].head_local
                    reach = .86 * (rig.data.bones[f'ArmUpper.{code}'].length + rig.data.bones[f'ArmLower.{code}'].length)
                    offset = shoulder - grip
                    if offset.length > reach:
                        correction += offset * (1 - reach / offset.length)
                        count += 1
                if count:
                    desired.translation += correction / count
                front = min((desired @ v).y for v in vertices)
                pullback = max(0.0, -.72 - front) if 'transition' in name else 0.0
                desired.translation.y += pullback
                if not count and pullback < .000001:
                    break
            weapon.matrix = desired @ weapon.bone.matrix_local
            bpy.context.view_layer.update()
            rotations = {b.name: b.rotation_quaternion.copy() for b in rig.pose.bones}
            for code in 'LR':
                hand, grip = rig.pose.bones[f'Hand.{code}'], rig.pose.bones[f'Grip.{code}']
                target = grip.matrix @ grip.bone.matrix_local.inverted() @ hand.bone.matrix_local
                target.translation = hand.matrix.translation
                rotations[hand.name] = rig.convert_space(pose_bone=hand, matrix=target, from_space='POSE', to_space='LOCAL').to_quaternion()
                for part in ('Upper', 'Lower'):
                    b = rig.pose.bones[f'Arm{part}.{code}']
                    rotations[b.name] = rig.convert_space(pose_bone=b, matrix=b.matrix, from_space='POSE', to_space='LOCAL').to_quaternion()
            samples.append(({b.name: b.location.copy() for b in rig.pose.bones}, rotations))
        for bone, constraint in constraints:
            bone.constraints.remove(constraint)
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        assign(rig, action)
        previous = {}
        for frame, (locations, rotations) in enumerate(samples, 1):
            for bone_name, q in rotations.items():
                if bone_name in previous and previous[bone_name].dot(q) < 0:
                    q = -q
                previous[bone_name] = q.copy()
                bone = rig.pose.bones[bone_name]
                bone.rotation_quaternion, bone.location = q, locations[bone_name]
                bone.keyframe_insert(data_path='rotation_quaternion', frame=frame, group=bone_name)
                bone.keyframe_insert(data_path='location', frame=frame, group=bone_name)
        action['loop'] = name == 'prone_idle_compressed'
        track = rig.animation_data.nla_tracks.new()
        track.name, track.mute = name, True
        track.strips.new(name, 1, action)
        clip_error = 0.0
        for frame in range(1, len(samples)+1):
            scene.frame_set(frame)
            bpy.context.view_layer.update()
            for code in 'LR':
                error = (rig.pose.bones[f'Hand.{code}'].head - rig.pose.bones[f'Grip.{code}'].head).length
                report['max_wrist_error_m'] = max(report['max_wrist_error_m'], error)
                clip_error = max(clip_error, error)
            if name == 'prone_idle_compressed':
                deform = weapon.matrix @ rest_inverse
                report['min_gun_height_m'] = min(report['min_gun_height_m'], min((deform @ v).z for v in vertices))
        report['clips'][name] = len(samples)
        report[name + '_wrist_error'] = clip_error
    (REPORT / f'blender_{side}.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    assert report['max_wrist_error_m'] < .03, report
    assert report['min_gun_height_m'] > .05, report
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.rotation_quaternion = (1,0,0,0)
        bone.location = (0,0,0)
    scene.frame_set(1)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(source))
    bpy.ops.object.select_all(action='DESELECT')
    for ob in scene.objects:
        if ob not in meshes and ob.type in ('ARMATURE', 'MESH'):
            ob.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(ROOT / 'assets/characters' / f'soldier_{side}.glb'),
        export_format='GLB', use_selection=True, export_apply=False, export_animations=True,
        export_nla_strips=True, export_def_bones=True, export_materials='EXPORT', export_yup=True)
    print('PRONE_COMPACT', side, report)
