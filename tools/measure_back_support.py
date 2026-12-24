"""Report support heights for ART-012 from the exported source pose."""
import bpy
from pathlib import Path

root = Path(__file__).resolve().parents[1]
for side in ("blue", "red"):
    bpy.ops.wm.open_mainfile(filepath=str(root / "assets/characters/source" / f"soldier_{side}.blend"))
    rig = bpy.data.objects["InfantryRig"]
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    rig.animation_data.action = bpy.data.actions["lying"]
    rig.animation_data.action_slot = rig.animation_data.action_suitable_slots[0]
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()
    for name in ("Hips", "Spine", "Chest", "Neck", "Head", "ArmUpper.L", "ArmLower.L", "Hand.L", "Hand.R"):
        print("SUPPORT", side, name, tuple(round(v, 3) for v in rig.pose.bones[name].head))
    depsgraph = bpy.context.evaluated_depsgraph_get()
    low_by_group = {}
    for ob in bpy.context.scene.objects:
        if ob.type != "MESH" or not ob.vertex_groups:
            continue
        evaluated = ob.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        for vertex in mesh.vertices:
            if not vertex.groups:
                continue
            group = max(vertex.groups, key=lambda item: item.weight).group
            name = ob.vertex_groups[group].name
            if name in ("Weapon", "Magazine"):
                continue
            z = (evaluated.matrix_world @ vertex.co).z
            low_by_group[name] = min(low_by_group.get(name, 100), z)
        evaluated.to_mesh_clear()
    print("SUPPORT", side, sorted((name, round(z, 3)) for name, z in low_by_group.items()))
