"""D118: ground speed of each stepping cycle at playback speed 1, so Godot can play it at the
speed the soldier really moves (no sliding feet).

blender --background --factory-startup --python tools/measure_strides.py -- [blue|red] [--contact 0.01] [--soles]

A foot is planted while its ankle is within 1 cm of the lowest height it reaches in the
cycle. The backward travel (+Y in Blender; the soldier faces -Y) of the planted ankles
between frames, divided by the time some foot is planted, is the speed at which the ground
passes under them (the flight of a trot or a sprint does not count). Walking backwards it
is negative. Also prints the worst slip: how far a planted ankle moves in a frame against
that speed, and sideways (D118: the hips turn). One line per action:
STRIDE <action> <m/s> slip <m> sideways <m>. Copy the speeds into
SoldierVisual.STRIDE_SPEEDS. D207: the motion-capture cycles roll the foot (the ankle drops at
the heel strike and rises over the toe), so the ankle does not stay on the ground; with --soles
the points measured are the heel and the toe of each sole (from the mesh, as
tools/retarget_mocap.py), in contact while within --contact (then 0.005) of the lowest one.
"""

import bpy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ACTIONS = ["walk", "walk_aim", "walk_empty", "walk_slung", "wounded_walk", "run", "walk_back", "drag",
           "walk_raise_low", "walk_raise_high", "walk_high", "walk_low",
           "turn_step_empty", "walk_compressed", "walk_aim_back"]
# JUG-031: cycles that step sideways (the soldier's left is +X): their speed is along X, positive
# toward the side the clip steps to.
SIDE_ACTIONS = {"walk_aim_left": 1.0, "walk_aim_right": -1.0}
ACTIONS += list(SIDE_ACTIONS)
FPS = 24
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
CONTACT = float(args[args.index("--contact") + 1]) if "--contact" in args else 0.01
side = args[0] if args and not args[0].startswith("--") else "blue"
assert side in ("blue", "red")
bpy.ops.wm.open_mainfile(filepath=str(ROOT / "assets" / "characters" / "source" / f"soldier_{side}.blend"))
rig = bpy.data.objects["InfantryRig"]
rig.animation_data_create()
for track in rig.animation_data.nla_tracks:
    track.mute = True
scene = bpy.context.scene


SOLES = "--soles" in args
POINTS = {}
if SOLES:
    for code in "LR":
        foot = f"Foot.{code}"
        found = []
        for ob in scene.objects:
            if ob.type != "MESH" or foot not in ob.vertex_groups:
                continue
            index = ob.vertex_groups[foot].index
            for v in ob.data.vertices:
                best = max(v.groups, key=lambda g: g.weight, default=None)
                if best is not None and best.group == index and best.weight > 0.6:
                    found.append(ob.matrix_world @ v.co)
        floor = min(p.z for p in found)
        band = [p for p in found if p.z <= floor + 0.012]
        to_bone = (rig.matrix_world @ rig.data.bones[foot].matrix_local).inverted()
        POINTS[code] = [to_bone @ max(band, key=lambda p: p.y), to_bone @ min(band, key=lambda p: p.y)]


def ankle(code):
    return rig.matrix_world @ rig.pose.bones[f"Foot.{code}"].head


def contacts(code):
    """The ankle, or with --soles the heel and the toe."""
    if not SOLES:
        return [ankle(code)]
    matrix = rig.matrix_world @ rig.pose.bones[f"Foot.{code}"].matrix
    return [matrix @ p for p in POINTS[code]]


for name in ACTIONS:
    action = bpy.data.actions.get(name)
    if action is None:
        continue
    rig.animation_data.action = action
    if hasattr(rig.animation_data, "action_slot") and rig.animation_data.action_suitable_slots:
        rig.animation_data.action_slot = rig.animation_data.action_suitable_slots[0]
    start, end = (int(v) for v in action.frame_range)
    frames = []
    for frame in range(start, end + 1):
        scene.frame_set(frame)
        frames.append([p.copy() for code in "LR" for p in contacts(code)])
    ground = min(p.z for f in frames for p in f)
    travel = 0.0
    planted_frames = 0
    steps = []
    sideways = 0.0
    for before, now in zip(frames, frames[1:]):
        planted = [i for i in range(len(now)) if before[i].z < ground + CONTACT and now[i].z < ground + CONTACT]
        if not planted:
            continue
        if name in SIDE_ACTIONS:
            # The planted foot passes under the body against its march.
            step = -SIDE_ACTIONS[name] * sum(now[i].x - before[i].x for i in planted) / len(planted)
        else:
            step = sum(now[i].y - before[i].y for i in planted) / len(planted)
        travel += step
        planted_frames += 1
        steps.append(step)
        across = "y" if name in SIDE_ACTIONS else "x"
        sideways = max(sideways, max(abs(getattr(now[i], across) - getattr(before[i], across)) for i in planted))
    speed = travel / planted_frames * FPS if planted_frames else 0.0
    slip = max((abs(s - speed / FPS) for s in steps), default=0.0)
    print(f"STRIDE {name} {speed:.3f} slip {slip:.3f} sideways {sideways:.3f}")
