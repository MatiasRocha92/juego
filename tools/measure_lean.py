"""D134: how far leaning round a corner moves the eyes, the head, the chest, the hips and the
muzzle, at full lean, from where they are aimed upright (standing: `aim`; on the knee:
`crouch_aim`). Godot's Lean uses these numbers, so what the soldier sees, where his
shots come from and where he can be hit match the model.

blender --background --factory-startup --python tools/measure_lean.py [-- red]

One line per lean: LEAN <action> <point> side <m> up <m> front <m>; `side` is toward the
side he leans to (+: out), `up` the change in height. Points: eye (a quarter up the head
bone), head (60 % up it), chest (Godot's AIM_HEIGHT on the spine), hips (Hips bone head),
muzzle (centre of the `Muzzle` mesh), and `top` (the crown of the head: the head bone's tail).
"""

import bpy
import sys
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parent.parent
LEANS = [("aim", "lean_right_aim", 1), ("aim", "lean_left_aim", -1),
         ("crouch_aim", "crouch_lean_right_aim", 1), ("crouch_aim", "crouch_lean_left_aim", -1)]

# ART-010: the side to measure (`-- red`); blue by default. The two bodies differ a little.
SIDE = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "blue"
bpy.ops.wm.open_mainfile(filepath=str(ROOT / "assets" / "characters" / "source" / f"soldier_{SIDE}.blend"))
rig = bpy.data.objects["InfantryRig"]
rig.animation_data_create()
for track in rig.animation_data.nla_tracks:
    track.mute = True
scene = bpy.context.scene
muzzle = bpy.data.objects.get("Muzzle")


def use(name):
    action = bpy.data.actions[name]
    rig.animation_data.action = action
    if hasattr(rig.animation_data, "action_slot") and rig.animation_data.action_suitable_slots:
        rig.animation_data.action_slot = rig.animation_data.action_suitable_slots[0]
    scene.frame_set(1)
    bpy.context.view_layer.update()


def bone_point(name, t):
    pb = rig.pose.bones[name]
    return rig.matrix_world @ pb.head.lerp(pb.tail, t)


def points():
    depsgraph = bpy.context.evaluated_depsgraph_get()
    result = {
        "eye": bone_point("Head", 0.25), "head": bone_point("Head", 0.6), "top": bone_point("Head", 1.0),
        "chest": bone_point("Spine", 0.2), "hips": bone_point("Hips", 0.0),
    }
    if muzzle is not None:
        evaluated = muzzle.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        centre = sum((evaluated.matrix_world @ v.co for v in mesh.vertices), Vector()) / len(mesh.vertices)
        evaluated.to_mesh_clear()
        result["muzzle"] = centre
    return result


for upright, leaned, side in LEANS:
    use(upright)
    before = points()
    use(leaned)
    after = points()
    for key in before:
        delta = after[key] - before[key]
        # Blender's soldier faces -Y with his right at -X.
        print(f"LEAN {leaned} {key} side {-delta.x * side:+.3f} up {delta.z:+.3f} front {-delta.y:+.3f} "
              f"height {after[key].z:.3f}")
