"""Native per-evaluation torso contacts, isolated from accepted source rigs.

This validates RigVM execution, not an integrated AnimBlueprint or gameplay.
"""
import json
from pathlib import Path
import unreal

ROOT = Path(unreal.Paths.project_dir())
profiles = json.loads((ROOT/'Evidence/Weapons/posture.json').read_text())
report = {'status': 'running', 'bodies': {}, 'integration': 'pending'}

def key(name, control=False):
    return unreal.RigElementKey(type=unreal.RigElementType.CONTROL if control else unreal.RigElementType.BONE, name=name)

def text_transform(t):
    p, q, s = t.translation, t.rotation, t.scale3d
    return f'(Rotation=(X={q.x},Y={q.y},Z={q.z},W={q.w}),Translation=(X={p.x},Y={p.y},Z={p.z}),Scale3D=(X={s.x},Y={s.y},Z={s.z}))'

for side in ('Red', 'Blue'):
    path = '/Game/AnimationLab/Runtime/CR_ChestContacts'+side
    assert not unreal.EditorAssetLibrary.does_asset_exist(path), 'Preserve previous generated result; inspect before rebuilding'
    bp = unreal.EditorAssetLibrary.duplicate_asset('/Game/AnimationLab/Rigs/CR_Soldier'+side, path)
    assert bp
    reference = bp.create_control_rig()
    reference.request_init()
    h = reference.get_hierarchy()
    chest_ref = h.get_global_transform(key('Spine2'), True)
    offsets, fingers = {}, {}
    for name, item in profiles[side]['controls'].items():
        k = key(name, True)
        t = h.get_local_transform(k, True)
        t.translation = unreal.Vector(*item['location'])
        t.rotation = unreal.Rotator(pitch=item['rotation'][0], yaw=item['rotation'][1], roll=item['rotation'][2]).quaternion()
        if name.startswith('finger_'):
            fingers[name] = t
        else:
            h.set_local_transform(k, t, False)
            offsets[name] = unreal.MathLibrary.make_relative_transform(h.get_global_transform(k, False), chest_ref)
    c = bp.get_controller_by_name('RigVMModel')
    assert c
    def setpin(pin, value):
        assert c.set_pin_default_value(pin, value, False, False), pin
    def add(kind, name):
        assert c.add_unit_node_from_struct_path('/Script/ControlRig.'+kind, 'Execute', unreal.Vector2D(-700, 0), name, False)
    add('RigUnit_GetTransform', 'ReadAnimatedChest')
    setpin('ReadAnimatedChest.Item', '(Type=Bone,Name="Spine2")')
    setpin('ReadAnimatedChest.Space', 'GlobalSpace')
    setpin('ReadAnimatedChest.bInitial', 'false')
    for hand, suffix in (('Left', 'l'), ('Right', 'r')):
        for control, old, target, sourcepin in (
            ('hand_ik_'+suffix, 'Read'+hand+'HandTarget', 'Effector', 'Result'),
            ('elbow_pole_'+suffix, 'Read'+hand+'Pole', 'PoleVector', 'Result.Translation'),
        ):
            assert c.remove_node_by_name(old, False)
            name = 'Chest'+hand+target
            add('RigUnit_MathTransformMul', name)
            setpin(name+'.A', text_transform(offsets[control]))
            assert c.add_link('ReadAnimatedChest.Transform', name+'.B', False)
            assert c.add_link(name+'.'+sourcepin, 'Solve'+hand+'Arm.'+target, False)
        for finger in ('Index', 'Middle', 'Ring', 'Pinky', 'Thumb'):
            for joint in (1, 2, 3):
                tail = hand+finger+str(joint)
                assert c.remove_node_by_name('FingerRead'+tail, False)
                setpin('FingerWrite'+tail+'.Space', 'LocalSpace')
                setpin('FingerWrite'+tail+'.Value', text_transform(fingers[f'finger_{suffix}_{finger.lower()}_{joint}']))
    unreal.BlueprintEditorLibrary.compile_blueprint(bp)
    bp.recompile_vm()
    rig = bp.create_control_rig()
    rig.request_init()
    unreal.log(f'RIG_DIAG class={bp.get_class().get_name()} events={rig.get_supported_events()} nodes={len(c.get_graph().get_nodes())}')
    hierarchy = rig.get_hierarchy()
    bones = [k for k in hierarchy.get_all_keys() if k.type == unreal.RigElementType.BONE]
    event = str(rig.get_supported_events()[0])
    source = unreal.load_asset(f'/Game/AnimationLab/Locomotion/{side}/M_Relaxed_Walk_Loop_F_Soldier{side}')
    max_error = 0.0
    max_scale_error = 0.0
    for frame in range(61):
        pose = unreal.AnimPoseExtensions.get_anim_pose_at_time(source, source.get_play_length()*frame/60, unreal.AnimPoseEvaluationOptions())
        scales = {}
        for k in bones:
            t = unreal.AnimPoseExtensions.get_bone_pose(pose, k.name, unreal.AnimPoseSpaces.WORLD)
            hierarchy.set_global_transform(k, t, False, True)
            scales[str(k.name)] = t.scale3d
        chest = hierarchy.get_global_transform(key('Spine2'), False)
        # No control updates here: all targets are calculated inside RigVM.
        assert rig.execute_event(event)
        for hand, suffix in (('Left', 'l'), ('Right', 'r')):
            target = unreal.MathLibrary.compose_transforms(offsets['hand_ik_'+suffix], chest)
            actual = hierarchy.get_global_transform(key(hand+'Hand'), False)
            if frame == 0:
                unreal.log(f'CONTACT_DIAG {side} {hand} actual={actual} target={target} offset={offsets["hand_ik_"+suffix]}')
                unreal.log(f'CONTACT_PIN {c.get_graph().find_pin("Chest"+hand+"Effector.A").get_default_value()}')
            max_error = max(max_error, (actual.translation-target.translation).length())
        for k in bones:
            max_scale_error = max(max_scale_error, (hierarchy.get_global_transform(k, False).scale3d-scales[str(k.name)]).length())
    assert max_error < .01, (side, max_error)
    assert max_scale_error < .02, (side, max_scale_error)
    assert unreal.EditorAssetLibrary.save_loaded_asset(bp, False)
    report['bodies'][side] = {'rig': path, 'poses': 61, 'max_wrist_error_cm': max_error, 'max_scale_error': max_scale_error}
report['status'] = 'rigvm_verified_not_integrated'
(ROOT/'Evidence/ArmedRuntime/chest_contacts.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
unreal.log('CHEST_CONTACT_RIGS_PASS')
