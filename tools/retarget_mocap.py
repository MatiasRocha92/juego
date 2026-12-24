"""JUG-026 (D207): human motion capture on the soldiers' 22-bone rig.

blender --background --factory-startup --python-exit-code 1 --python tools/retarget_mocap.py -- [--sides blue,red] [--clips a,b]
  laboratory: every capture of CLIPS as mocap_<name>, in assets/characters/lab/soldier_<side>_mocap.glb
  (source/soldier_<side>_lod.blend read in memory, never saved).
... -- --apply [--sides blue,red] [--clips a,b]
  game: the clips of APPLY replaced in source/soldier_<side>.blend and soldier_<side>_lod.blend
  (both saved; the first run copies them and the GLB to assets/characters/backup_jug026_2026-10-28)
  and assets/characters/soldier_<side>.glb exported as optimize_soldier_meshes.py does.
... -- --restore a,b [--sides blue,red]: those clips back from the backup (both sources and the GLB).
... -- --analyze <asf> <amc> [step]: pelvis, knee and ankle heights of a CMU take (every step frames at 120 Hz).

Sources (modelos_3d/animaciones, see LICENCIA.md there): Kevin Iglesias FBX (in place, Mixamo-like
rig "B-*") and CMU ASF/AMC (read here: Blender has no importer; the walks travel, so one gait cycle
is cut between two strikes of the same foot and the travel removed).

Retarget by bone directions, independent of the rest poses (ours is the aiming pose, theirs T or
A): every source bone is first swung so it points like ours at rest (bones without a direction
take their parent's swing); then, each frame, our bone takes the source rotation relative to that
aligned rest: R_target(t) = R_source(t) R_aligned^-1 R_target_rest (world). The pelvis (between the
hip joints) follows the source one scaled by the leg length ratio; then it is lifted so that the
lowest point of the model's soles touches the ground in every key (or over the clip, for a capture
with flight). Fingers, jaw and toes are dropped. The bones not taken from the capture
(the rifle ones, the helpers, and the torso in a legs-only clip) come from the clip being
replaced, key by key (see bake). A bone not taken that hangs from one taken keeps its
armature-space rotation from the old clip: Spine in a legs-only clip, and Weapon (under Chest) in a
whole-body one, so the rifle points as before and only its position follows the new chest.
JUG-027 (D208): then, per key, the hands go back on the rifle by two-bone IK (GRIPS; the trot takes
the shouldered rifle of `walk`, WEAPON_FROM), the new clip `sprint` carries it in the right hand
muzzle down (SprintCarry), and the prone clips get spread legs (prone_legs, no capture).
"""

import bpy
import json
import math
import shutil
import sys
from pathlib import Path

from mathutils import Euler, Matrix, Quaternion, Vector

ROOT = Path(__file__).resolve().parents[1]
ANIMS = ROOT / "modelos_3d/animaciones"
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SIDES = (ARGS[ARGS.index("--sides") + 1] if "--sides" in ARGS else "blue,red").split(",")
OUT = ROOT / "assets/characters/lab"
FPS = 24

KEVIN = ANIMS / "kevin_iglesias/Animations/Male"
CMU = ANIMS / "cmu"
# name: (kind, source, base clip for the rifle bones[, cmu: fixed span in seconds, not a loop])
CLIPS = {
    "walk": ("fbx", KEVIN / "Movement/Walk/HumanM@Walk01_Forward.fbx", "walk"),
    "run": ("fbx", KEVIN / "Movement/Run/HumanM@Run01_Forward.fbx", "run"),
    "walk_left": ("fbx", KEVIN / "Movement/Walk/HumanM@Walk01_Left.fbx", "walk"),
    "walk_right": ("fbx", KEVIN / "Movement/Walk/HumanM@Walk01_Right.fbx", "walk"),
    "walk_back": ("fbx", KEVIN / "Movement/Walk/HumanM@Walk01_Backward.fbx", "walk_back"),
    "idle": ("fbx", KEVIN / "Idles/HumanM@MilitaryIdle01.fbx", "idle"),
    "aim": ("fbx", KEVIN / "Combat/AssaultRifle/HumanM@AssaultRifle_Aim01.fbx", "aim"),
    "cmu_walk": ("amc", (CMU / "35.asf", CMU / "35_01.amc"), "walk"),
    "cmu_run": ("amc", (CMU / "35.asf", CMU / "35_17.amc"), "run"),
    "cmu_crouch_walk": ("amc", (CMU / "136.asf", CMU / "136_09.amc"), "walk_low"),
    "cmu_sneak": ("amc", (CMU / "139.asf", CMU / "139_29.amc"), "walk_low"),
    # Actor 23 (B) kneels on the right knee (heights by --analyze): down 0.5–2.6 s, holds, up 4–5 s.
    "cmu_kneel_down": ("amc", (CMU / "23.asf", CMU / "23_03.amc"), "crouch_transition", (0.45, 2.6)),
    "cmu_kneel": ("amc", (CMU / "23.asf", CMU / "23_03.amc"), "crouch_idle", (2.6, 3.9)),
    "cmu_kneel_up": ("amc", (CMU / "23.asf", CMU / "23_03.amc"), "crouch_transition", (4.0, 5.0)),
    # JUG-035: actor 143 runs and stops («Run to Stop»; --analyze ... 6, logs/jug034/analyze_143_02.log):
    # the last stride at 4.1 m/s at 0.55 s, both feet up to 0.33 m ahead of the pelvis and the
    # pelvis 8 cm lower 0.60–0.80 s, upright with the feet under it by 1.05 s (0.16 m/s).
    "cmu_stop": ("amc", (CMU / "143.asf", CMU / "143_02.amc"), "run", (0.55, 1.05)),
}
# Captures with both feet off the ground at times: the ground is not set key by key.
FLIGHT = {"run", "cmu_run"}
# Stepping cycles: the planted foot is made to move at one speed. A sole point bears the weight
# while within CONTACT of the ground.
STRIDES = {"walk", "run", "walk_left", "walk_right", "walk_back", "cmu_walk", "cmu_run", "cmu_crouch_walk", "cmu_sneak"}
CONTACT = 0.005
CLIP_FILTER = ARGS[ARGS.index("--clips") + 1].split(",") if "--clips" in ARGS else None


# Our bone: (Kevin bone, CMU bone). Order: parents first.
MAP = {
    "Hips": ("B-hips", "root"),
    "Spine": ("B-spine", "lowerback"),
    "Chest": ("B-chest", "thorax"),
    "Neck": ("B-neck", "lowerneck"),
    "Head": ("B-head", "head"),
    "Clavicle.L": ("B-shoulder.L", "lclavicle"),
    "ArmUpper.L": ("B-upperArm.L", "lhumerus"),
    "ArmLower.L": ("B-forearm.L", "lradius"),
    "Hand.L": ("B-hand.L", "lhand"),
    "Clavicle.R": ("B-shoulder.R", "rclavicle"),
    "ArmUpper.R": ("B-upperArm.R", "rhumerus"),
    "ArmLower.R": ("B-forearm.R", "rradius"),
    "Hand.R": ("B-hand.R", "rhand"),
    "LegUpper.L": ("B-thigh.L", "lfemur"),
    "LegLower.L": ("B-shin.L", "ltibia"),
    "Foot.L": ("B-foot.L", "lfoot"),
    "LegUpper.R": ("B-thigh.R", "rfemur"),
    "LegLower.R": ("B-shin.R", "rtibia"),
    "Foot.R": ("B-foot.R", "rfoot"),
}
# Where each of our bones points at rest: to this child's head (None: no direction, the parent's
# swing). The same pairs give the source directions.
POINTS_TO = {
    "Hips": "Spine", "Spine": "Chest", "Chest": "Neck", "Neck": "Head", "Head": None,
    "Clavicle.L": "ArmUpper.L", "ArmUpper.L": "ArmLower.L", "ArmLower.L": "Hand.L", "Hand.L": None,
    "Clavicle.R": "ArmUpper.R", "ArmUpper.R": "ArmLower.R", "ArmLower.R": "Hand.R", "Hand.R": None,
    "LegUpper.L": "LegLower.L", "LegLower.L": "Foot.L", "Foot.L": "TOE",
    "LegUpper.R": "LegLower.R", "LegLower.R": "Foot.R", "Foot.R": "TOE",
}
KEVIN_TOES = {"Foot.L": "B-toe.L", "Foot.R": "B-toe.R"}
CMU_TOES = {"Foot.L": "ltoes", "Foot.R": "rtoes"}


# --apply (D207): bones each game clip takes from a capture. BODY: all mapped bones (legs, hips,
# torso, arms and head; the rifle keeps its old orientation and the grip is fixed later by hand). LEGS:
# hips and legs only, so the torso keeps its world pose (aim, rifle and AimPose calibration as now)
# and the gait matches the clips that took the whole body. CMU 23_03 only gives the legs: its
# arms and head comfort another actor.
LEGS = {"Hips", "LegUpper.L", "LegLower.L", "Foot.L", "LegUpper.R", "LegLower.R", "Foot.R"}
BODY = set(MAP)
# Game clip: (capture, bones, hold: the last frame of the capture throughout[, period: the clip
# whose length is one cycle]). The clip keeps its length (the capture is spread over it, or over
# the period), so the game's timings stay.
APPLY = {
    "walk_low": ("walk", BODY, False), "walk_empty": ("walk", BODY, False),
    "run": ("run", BODY, False),
    "idle": ("idle", BODY, False), "idle_empty": ("idle", BODY, False),
    "aim": ("aim", BODY, False),
    "walk": ("walk", LEGS, False), "walk_aim": ("walk", LEGS, False), "walk_high": ("walk", LEGS, False),
    "walk_slung": ("walk", LEGS, False),
    # The start of a walk cycle (SoldierVisual goes on into walk at WALK_RAISE_END_SECONDS).
    "walk_raise_low": ("walk", LEGS, False, "walk"), "walk_raise_high": ("walk", LEGS, False, "walk"),
    "idle_high": ("idle", LEGS, False), "idle_slung": ("idle", LEGS, False),
    "fire": ("aim", LEGS, True), "raise_low": ("aim", LEGS, True), "raise_high": ("aim", LEGS, True),
    "reload": ("aim", LEGS, True),
    "swap_left": ("aim", LEGS, True), "tap_shoulder": ("aim", LEGS, True),
    "crouch_transition": ("cmu_kneel_down", LEGS, False),
    "crouch_transition_aim": ("cmu_kneel_down", LEGS, False),
    **{clip: ("cmu_kneel_down", LEGS, True) for clip in (
        "crouch_idle", "crouch_aim", "crouch_fire", "crouch_idle_high",
        "crouch_raise_low", "crouch_raise_high", "crouch_reload",
        "crouch_swap_left", "crouch_tap_shoulder", "kneel_slung")},
}
# JUG-028 (D209): captures whose hips keep the clip's place on the ground (only their height is
# the capture's). The kneel moved the hips 0.105 m forward and the rifle with them, past the
# room the game checks for.
KEEP_PLACE = {"cmu_kneel_down"}
# JUG-035: captures whose hips keep the clip's place on the ground, without HighKneel. The stop
# travels (and slows down): the game moves the soldier, the clip only shows the legs braking.
PLACE_ONLY = {"cmu_stop"}
# JUG-027 (D208). New clips: (base clip whose length, rifle bones and NLA place they take).
NEW_CLIPS = {"sprint": "run", "trot_aim": "run"}
APPLY["sprint"] = ("run", BODY, False)
# JUG-030 (D211): trotting aimed (Gait.TACTICAL): the trot's legs, the rifle shouldered as in
# `walk` and swept by ScanTwist; AimPose takes it to the cheek (the name has "aim").
APPLY["trot_aim"] = ("run", BODY, False)
# JUG-031 (F2-3): walking aimed sideways and backwards (firing on the move with the target off the
# march): the legs and hips of the side and backward captures under the torso, arms and rifle of
# `walk_aim` (LEGS), which they always take from `walk_aim` itself (REBASE), so a rebuilt
# `walk_aim` reaches them.
for _clip, _capture in (("walk_aim_left", "walk_left"), ("walk_aim_right", "walk_right"),
                        ("walk_aim_back", "walk_back")):
    NEW_CLIPS[_clip] = "walk_aim"
    APPLY[_clip] = (_capture, LEGS, False)
REBASE = {"walk_aim_left", "walk_aim_right", "walk_aim_back"}
# JUG-035 (F2-6): the stop (SoldierVisual plays it at the point of the capture's speed that the
# soldier has): the legs and hips of `cmu_stop` under the torso, arms and rifle of the trot in low
# ready (`brake`) or of the aimed trot (`brake_aim`), always rebuilt from those.
for _clip, _base in (("brake", "run"), ("brake_aim", "trot_aim")):
    NEW_CLIPS[_clip] = _base
    APPLY[_clip] = ("cmu_stop", LEGS, False)
    REBASE.add(_clip)
# Clips whose rifle (armature rotation and position under Chest) is that of another clip's first
# key. JUG-030 (D211): the trot in low ready, butt in the right shoulder and muzzle down, as
# `walk_low` (D131 had it shouldered like the aimed walk: at the trot's lean it went level in front
# of the chest); trotting aimed, shouldered like `walk`.
WEAPON_FROM = {"run": "walk_low", "trot_aim": "walk"}
# JUG-030: the butt of these clips stays where it is in the source pose, in the chest frame, moved
# BUTT_SHIFT (chest frame: +x the left, +y up, +z forward); with WEAPON_IN_CHEST the rifle also
# turns with the chest (low ready: it goes with the torso's twist), else it keeps the source's
# armature rotation (aimed: the muzzle forward whatever the stride does). With the rotation
# alone (D131), the trot's twist took the butt to the left of the chest.
BUTT_SHIFT = {}
WEAPON_IN_CHEST = {"run"}
# JUG-030: low ready, the butt in the right shoulder pocket: this far from the head of
# ArmUpper.R (chest frame), the same for both sides. The blue `walk_low` holds it at the middle
# of the chest (12 cm inside the shoulder; the red, 6 cm), so a shift from the source pose left
# the blue's rifle in front of his chest. Forward of the joint, on the front of the shoulder: with
# the butt level with the joint the grip hand was right under the shoulder, the arm folded and the
# elbow could only go up (chicken wing).
BUTT_AT_SHOULDER = {"run": Vector((0.06, 0.04, 0.08)),
                    # Aimed: the butt in the pocket at the height of the joint (the user: «cuando
                    # apunta esta en el lado derecho del pecho, no en el hombro derecho»).
                    "trot_aim": Vector((0.09, 0.10, 0.08))}
# JUG-030: low ready, the muzzle this far (degrees, about the chest's up) toward the left, across
# the body. Straight ahead, the handguard was out of the blue's left hand's reach and the rifle
# was pulled back to the middle of the chest.
WEAPON_YAW = {"run": 15.0}
# JUG-030: the left hand holds the handguard this far (m) back along the rifle from where the
# source pose holds it: at the shoulder pocket, the blue's left hand fell 11 cm short and dragged
# the rifle back to the middle of the chest.
LEFT_GRIP_BACK = {"run": 0.10, "trot_aim": 0.12}
# JUG-030: aimed, the torso turned this far (degrees; Spine 40 %, Chest 60 %) with the right
# shoulder back and the head turned back to the front, as `walk` has it. The trot's torso faces
# square and, with the butt in the right shoulder and the rifle level, the left hand could not
# reach the handguard and dragged the rifle to the middle of the chest.
TORSO_YAW = {"trot_aim": 18.0}
# JUG-030: the elbow bends toward this point (from the head of ArmUpper, chest frame) instead of
# the reference pose's elbow. The blue `walk_low` has its right elbow up and back, above the
# shoulder (a chicken wing that stretched the sleeve at the trot); hanging down and a little
# back, as the red's.
ELBOW_POLES = {"run": {"R": Vector((-0.06, -0.25, -0.12))}}
# JUG-030: aimed clips (standing, walking, crouched, raising and firing) with the butt moved to
# the right shoulder pocket (SHOULDER_POCKET from the head of ArmUpper.R, chest frame) and both
# hands put back on the rifle, weighted by how level the rifle is (full under
# SHOULDER_LEVEL_DEGREES of pitch, none past SHOULDER_LEVEL_DEGREES + SHOULDER_BLEND_DEGREES), so a
# raise goes from its low or high guard to the pocket. The user: «cuando apunta esta en el lado
# derecho del pecho, no en el hombro derecho»; measured, the butt 11 to 17 cm inside the shoulder.
# The pocket is 10 cm above the joint (cheek on the stock): at joint height the aimed rifle sat
# 13 cm lower and no longer cleared a 1.3 m wall standing.
SHOULDER_CLIPS = {"aim", "fire", "walk", "walk_aim", "walk_raise_low", "walk_raise_high",
                  "raise_low", "raise_high", "crouch_aim", "crouch_fire", "crouch_raise_low",
                  "crouch_raise_high", "crouch_transition_aim", "walk_aim_left", "walk_aim_right",
                  "walk_aim_back"}
SHOULDER_POCKET = Vector((0.09, 0.10, 0.08))
SHOULDER_LEVEL_DEGREES = 12.0
SHOULDER_BLEND_DEGREES = 18.0
# Hands put back on the rifle (where they hold it at rest) after the capture moved the arms.
GRIPS = {"idle": "LR", "walk_low": "LR", "aim": "LR", "run": "LR", "trot_aim": "LR"}
# Sprint: right wrist from the shoulder (armature space; the arm hangs a little out and forward),
# share of the capture's hand swing kept, rifle pitched muzzle down (degrees, plus rad per metre
# of forward swing: forward hand, flatter rifle) and turned a little outward (degrees).
SPRINT_HANG = Vector((-0.075, -0.05, -0.465))
SPRINT_SWING = 0.4
SPRINT_PITCH = 50.0
SPRINT_PITCH_SWING = 1.5
SPRINT_YAW = -10.0
# Prone (JUG-027): left leg straight, spread SPREAD_LEFT degrees; right leg (the rifle side) drawn
# up: thigh out RIGHT_OUT degrees and down to the knee at PRONE_KNEE, knee bent in the ground's
# plane. Both on their inner side, toes out (the classic prone position); ankles at PRONE_ANKLE
# (heights of the joints, m: the boots and knees then touch the ground at z = 0).
PRONE_CLIPS = ("prone_idle", "prone_aim", "prone_fire", "prone_raise", "prone_reload", "prone_transition",
               "prone_idle_compressed", "prone_raise_compressed", "prone_transition_compressed")
SPREAD_LEFT = 15.0
PRONE_ANKLE = 0.10
PRONE_KNEE = 0.12
RIGHT_OUT = 50.0
# Hips height (m) below which the new legs take over fully, and above which not at all (the
# transitions get down from standing).
PRONE_FULL, PRONE_NONE = 0.45, 0.75
# JUG-028: the prone upper body, rebuilt (the old one lay rolled on its left side, 15–20 cm up,
# the rifle across the middle of the chest and, reloading, the left hand and the magazine under
# the ground). Lying on the belly: the hips on the front of the belt (its depth at rest, less
# PRONE_SQUASH), the spine and the chest raised PRONE_*_PITCH degrees on the elbows (on the
# ground, PRONE_ELBOW joint height), the head up to the sights, bowed and tilted to the stock.
# The rifle butt in the right shoulder pocket: from the shoulder joint, BUTT (m: in, forward,
# up). PRONE_HIPS_Y: where the old clips had the hips along the body (the simulation's capsule).
PRONE_SQUASH = 0.0
PRONE_HIPS_Y = -0.074
# The chest is raised until the shoulder joints are at PRONE_SHOULDER (m; each band's kit lifts
# the hips differently), at most PRONE_CHEST_PITCH degrees; the spine takes SPINE_SHARE of it.
PRONE_SHOULDER = 0.24
PRONE_SHOULDER_COMPRESSED = 0.34
PRONE_CHEST_PITCH = 30.0
SPINE_SHARE = 0.25
PRONE_HEAD_BOW = 12.0
PRONE_HEAD_ROLL = 22.0
PRONE_ELBOW = 0.06
# The body at an angle to the line of fire (degrees, the left shoulder ahead), as a prone
# rifleman lies: the left hand reaches the handguard grip with the butt in the right shoulder.
PRONE_BODY_YAW = 20.0
BUTT = Vector((0.07, -0.04, 0.0))
# Rifle: muzzle down (degrees) at rest (prone_idle); reloading, canted on its right side, muzzle
# down a little and drawn back (m), so the magazine well faces the left hand.
PRONE_IDLE_DIP = 12.0
RELOAD_CANT = 35.0
RELOAD_DIP = 8.0
RELOAD_BACK = 0.08
# Reload (fractions of the clip): left hand to the magazine, out to the pouch under the left
# chest, back to the well (seated), and to the handguard; the rifle canted in between.
RELOAD_KEYS = ((0.0, "grip"), (0.12, "grip"), (0.25, "well"), (0.40, "pouch"), (0.50, "pouch"),
               (0.65, "well"), (0.75, "well"), (0.88, "grip"), (1.0, "grip"))
RELOAD_CANT_IN, RELOAD_CANT_OUT = (0.0, 0.15), (0.85, 1.0)
# Under the left chest, from the left shoulder joint (m), where the hand takes the new magazine.
POUCH = Vector((-0.04, 0.16, -0.17))
# Which prone clips get the new body: kind, and for the transitions the clip they end in.
PRONE_KINDS = {"prone_aim": "aim", "prone_fire": "fire", "prone_idle": "idle", "prone_raise": "raise",
               "prone_reload": "reload", "prone_transition": "transition",
               "prone_idle_compressed": "compressed", "prone_raise_compressed": "compressed_raise",
               "prone_transition_compressed": "compressed_transition"}
# The compressed family (JUG-016, rifle across the chest) keeps its own legs: with the capture's
# hips the rifle left the physical envelope of the simulation (REV-03). --restore puts clips back
# from BACKUP.
BACKUP = ROOT / "assets/characters/backup_jug026_2026-10-28"


def swing(a, b):
    return a.normalized().rotation_difference(b.normalized())


# --- Sources: per frame, world rotation and head of each mapped bone ---------------------------------
# A source is a dict: rest = {ours: (rotation, head)}, rest_toe = {foot: point}, frames = [{ours:
# (rotation, head)}, ...] (24 fps), toes = [{foot: point}], left = rest left vector, travel = bool.

def read_fbx(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(path), automatic_bone_orientation=False)
    new = [ob for ob in bpy.data.objects if ob not in before]
    rig = next(ob for ob in new if ob.type == "ARMATURE")
    action = rig.animation_data.action
    scene = bpy.context.scene
    world = rig.matrix_world.copy()

    # The root bone is animated (turned upright and scaled ×100 against the 0.01 of the object): the
    # rest pose is taken under the root as posed in the first frame, so both share units and axes.
    start, end = action.frame_range
    scene.frame_set(int(start))
    bpy.context.view_layer.update()
    root_bone = rig.pose.bones["B-root"]
    under_root = world @ root_bone.matrix @ root_bone.bone.matrix_local.inverted()

    def sample(posed):
        out, toes = {}, {}
        for ours, (name, _) in MAP.items():
            matrix = world @ rig.pose.bones[name].matrix if posed else under_root @ rig.data.bones[name].matrix_local
            out[ours] = (matrix.to_3x3().normalized().to_quaternion(), matrix.translation.copy())
        for foot, toe in KEVIN_TOES.items():
            matrix = world @ rig.pose.bones[toe].matrix if posed else under_root @ rig.data.bones[toe].matrix_local
            toes[foot] = matrix.translation.copy()
        return out, toes

    rest, rest_toe = sample(False)
    source_fps = scene.render.fps / scene.render.fps_base
    frames, toes = [], []
    # The cycle repeats: the last frame is the first, so it is left out.
    count = max(1, round((end - start) / source_fps * FPS))
    for i in range(count):
        t = start + i * source_fps / FPS
        scene.frame_set(int(math.floor(t)), subframe=t - math.floor(t))
        bpy.context.view_layer.update()
        pose, toe = sample(True)
        frames.append(pose)
        toes.append(toe)
    for ob in new:
        bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.actions.remove(action)
    left = rest["LegUpper.L"][1] - rest["LegUpper.R"][1]
    return {"rest": rest, "rest_toe": rest_toe, "frames": frames, "toes": toes, "left": left,
            "loop": True, "fps": source_fps, "length": count}


def _euler(angles, order):
    """ASF/AMC rotation: fixed axes in `order` (rx then ry then rz: Rz Ry Rx)."""
    matrix = Matrix.Identity(3)
    for axis, angle in zip(order, angles):
        matrix = Matrix.Rotation(math.radians(angle), 3, axis) @ matrix
    return matrix


def read_asf(path):
    bones, hierarchy, root_order, root_axis = {}, {}, "XYZ", (0.0, 0.0, 0.0)
    length_unit = 1.0
    section, current = None, None
    for raw in path.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith(":"):
            section = line.split()[0]
            continue
        words = line.split()
        if section == ":units" and words[0] == "length":
            length_unit = float(words[1])
        elif section == ":root" and words[0] == "orientation":
            root_axis = tuple(float(w) for w in words[1:4])
        elif section == ":root" and words[0] == "axis":
            root_order = words[1]
        elif section == ":bonedata":
            if words[0] == "begin":
                current = {"dof": []}
            elif words[0] == "end":
                bones[current["name"]] = current
            elif words[0] == "name":
                current["name"] = words[1]
            elif words[0] == "direction":
                current["direction"] = Vector([float(w) for w in words[1:4]])
            elif words[0] == "length":
                current["length"] = float(words[1])
            elif words[0] == "axis":
                current["axis"] = _euler([float(w) for w in words[1:4]], words[4])
            elif words[0] == "dof":
                current["dof"] = words[1:]
        elif section == ":hierarchy" and words[0] not in ("begin", "end"):
            hierarchy[words[0]] = words[1:]
    # Inches: ASF lengths are 1/length_unit inches (CMU: 0.45).
    scale = 0.0254 / length_unit
    return bones, hierarchy, scale, _euler(root_axis, root_order)


def read_amc(path):
    frames, current = [], None
    for raw in path.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or line.startswith(":"):
            continue
        words = line.split()
        if words[0].isdigit() and len(words) == 1:
            current = {}
            frames.append(current)
        elif current is not None:
            current[words[0]] = [float(w) for w in words[1:]]
    return frames


# ASF: Y up, the subject faces +Z; Blender: Z up.
ASF_TO_BLENDER = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))


def cmu_pose(bones, hierarchy, scale, root_axis, values):
    """World (Blender axes) rotation of every bone's frame and its start/end points."""
    rotations, starts, ends = {}, {}, {}
    root = values.get("root", [0.0] * 6)
    root_rotation = root_axis @ _euler(root[3:6], "XYZ") @ root_axis.inverted()
    rotations["root"] = root_rotation
    starts["root"] = ends["root"] = Vector(root[0:3]) * scale
    queue = ["root"]
    while queue:
        parent = queue.pop(0)
        for child in hierarchy.get(parent, []):
            bone = bones[child]
            angles = {"rx": 0.0, "ry": 0.0, "rz": 0.0}
            for dof, value in zip(bone["dof"], values.get(child, [])):
                angles[dof] = value
            local = bone["axis"] @ _euler([angles["rx"], angles["ry"], angles["rz"]], "XYZ") @ bone["axis"].inverted()
            rotations[child] = rotations[parent] @ local
            starts[child] = ends[parent]
            ends[child] = starts[child] + rotations[child] @ (bone["direction"] * bone["length"] * scale)
            queue.append(child)
    convert = lambda v: ASF_TO_BLENDER @ v
    out = {name: ((ASF_TO_BLENDER @ rotations[name] @ ASF_TO_BLENDER.inverted()).to_quaternion(), convert(starts[name]))
           for name in rotations}
    return out, {name: convert(ends[name]) for name in ends}


def read_cmu(asf, amc, take=None):
    """`take` (seconds): a fixed span, not a loop (kneeling); without it, one gait cycle."""
    bones, hierarchy, scale, root_axis = read_asf(asf)
    raw = read_amc(amc)
    # 120 Hz → 24 fps.
    step = 5
    poses = [cmu_pose(bones, hierarchy, scale, root_axis, values) for values in raw[::step]]
    rest_pose, rest_ends = cmu_pose(bones, hierarchy, scale, root_axis, {})

    def ours(pose, ends):
        out = {}
        for target, (_, name) in MAP.items():
            rotation, start = pose[name]
            out[target] = (rotation, start if target != "Hips" else pose["root"][1])
        return out, {foot: ends[toe] for foot, toe in CMU_TOES.items()}

    rest, rest_toe = ours(rest_pose, rest_ends)
    frames, toes = zip(*[ours(pose, ends) for pose, ends in poses])
    frames, toes = list(frames), list(toes)
    if take is not None:
        first, last = int(take[0] * FPS), min(int(take[1] * FPS), len(frames))
        frames, toes = frames[first:last], toes[first:last]
        travel = Vector()
    else:
        # One gait cycle: between two lowest points of the left ankle in the middle of the take.
        heights = [f["Foot.L"][1].z for f in frames]
        lows = [i for i in range(2, len(heights) - 2)
                if heights[i] <= min(heights[i - 2:i + 3]) and heights[i] < min(heights) + 0.03]
        lows = [i for i in lows if not any(0 < i - j < 8 for j in lows)]
        middle = len(lows) // 2
        first, last = (lows[middle - 1], lows[middle]) if len(lows) >= 2 else (0, len(frames))
        frames, toes = frames[first:last], toes[first:last]
        # Remove the travel (straight line from the cycle start to the next one).
        begin = frames[0]["Hips"][1]
        ending = poses[last][0]["root"][1] if last < len(poses) else frames[-1]["Hips"][1]
        travel = Vector((ending.x - begin.x, ending.y - begin.y, 0.0))
    count = len(frames)
    for i, (frame, toe) in enumerate(zip(frames, toes)):
        offset = travel * (i / count)
        for target, (rotation, head) in frame.items():
            frame[target] = (rotation, head - offset)
        for foot in toe:
            toe[foot] = toe[foot] - offset
    # Facing: the subject's own left (between the hip joints, over the take), not the travel (a
    # crouched or sideways walk does not go where it faces). The rest pose is turned the same way.
    left = sum((f["LegUpper.L"][1] - f["LegUpper.R"][1] for f in frames), Vector()) / count
    rest_left = rest["LegUpper.L"][1] - rest["LegUpper.R"][1]
    turn = swing(Vector((rest_left.x, rest_left.y, 0.0)), Vector((left.x, left.y, 0.0)))
    rest = {b: (turn @ r, turn @ h) for b, (r, h) in rest.items()}
    rest_toe = {f: turn @ p for f, p in rest_toe.items()}
    return {"rest": rest, "rest_toe": rest_toe, "frames": frames, "toes": toes, "left": left,
            "loop": take is None, "fps": 24.0, "length": count}


def analyze(asf, amc, step=60):
    """Heights over a take (to choose a span): pelvis and knees every `step` frames (120 Hz; half
    a second by default), the pelvis speed over the ground and how far ahead of it (along the
    travel) each ankle is (JUG-035: where a stop plants its feet)."""
    bones, hierarchy, scale, root_axis = read_asf(asf)
    raw = read_amc(amc)
    roots = [cmu_pose(bones, hierarchy, scale, root_axis, values)[0]["root"][1] for values in raw]
    travel = roots[-1] - roots[0]
    travel = Vector((travel.x, travel.y, 0.0)).normalized()
    for i in range(0, len(raw), step):
        pose, ends = cmu_pose(bones, hierarchy, scale, root_axis, raw[i])
        j = min(i + 6, len(raw) - 1)
        moved = roots[j] - roots[max(j - 12, 0)]
        speed = Vector((moved.x, moved.y, 0.0)).length / ((j - max(j - 12, 0)) / 120.0)
        root = pose["root"][1]
        print("ANALYZE t=%5.2f pelvis %.2f knee L %.2f R %.2f ankle L %.2f R %.2f speed %.2f ahead L %+.2f R %+.2f" % (
            i / 120.0, root.z, pose["ltibia"][1].z, pose["rtibia"][1].z,
            pose["lfoot"][1].z, pose["rfoot"][1].z, speed,
            (pose["lfoot"][1] - root).dot(travel), (pose["rfoot"][1] - root).dot(travel)))


# --- Retarget ---------------------------------------------------------------------------------------

def prepare(rig, source):
    """What every frame of `source` needs to become a pose of `rig` (see the module docstring)."""
    bones = rig.data.bones
    world = rig.matrix_world
    target_rest = {b: (world @ bones[b].matrix_local).to_quaternion() for b in MAP}
    target_head = {b: world @ bones[b].head_local for b in MAP}

    def target_direction(bone):
        child = POINTS_TO[bone]
        if child is None:
            return None
        if child == "TOE":
            return world @ bones[bone].tail_local - target_head[bone]
        return target_head[child] - target_head[bone]

    # Face the same way: the source turned about Z so its left is ours.
    left = Vector((source["left"].x, source["left"].y, 0.0))
    yaw = swing(left, Vector((1.0, 0.0, 0.0)))
    rest = {b: (yaw @ r, yaw @ h) for b, (r, h) in source["rest"].items()}
    rest_toe = {f: yaw @ p for f, p in source["rest_toe"].items()}

    def source_direction(pose, toes, bone):
        child = POINTS_TO[bone]
        if child is None:
            return None
        if child == "TOE":
            return toes[bone] - pose[bone][1]
        return pose[child][1] - pose[bone][1]

    offsets, swings = {}, {}
    for bone in MAP:
        wanted = target_direction(bone)
        have = source_direction(rest, rest_toe, bone)
        if wanted is None or have is None or have.length < 1e-6:
            parent = bones[bone].parent.name
            swings[bone] = swings.get(parent, Quaternion())
        else:
            swings[bone] = swing(have, wanted)
        aligned = swings[bone] @ rest[bone][0]
        offsets[bone] = aligned.inverted() @ target_rest[bone]

    # Hips: scaled by the leg length (hip joint to ankle) and put over our root.
    def leg(pose):
        return (pose["LegUpper.L"][1] - pose["LegLower.L"][1]).length + (pose["LegLower.L"][1] - pose["Foot.L"][1]).length
    target_leg = (target_head["LegUpper.L"] - target_head["LegLower.L"]).length + \
        (target_head["LegLower.L"] - target_head["Foot.L"]).length
    frames = [{b: (yaw @ r, yaw @ h) for b, (r, h) in f.items()} for f in source["frames"]]
    mid = lambda pose: (pose["LegUpper.L"][1] + pose["LegUpper.R"][1]) * 0.5
    return {
        "offsets": offsets, "target_rest": target_rest, "target_head": target_head,
        "ratio": target_leg / leg(rest), "frames": frames, "loop": source["loop"], "mid": mid,
        # The ground: the lowest ankle of the take goes to our ankle height at rest.
        "lowest": min(min(f["Foot.L"][1].z, f["Foot.R"][1].z) for f in frames),
        # The pelvis: the middle of the two hip joints (the source root may sit above them).
        "center": sum((mid(f) for f in frames), Vector()) / len(frames),
        "target_mid": (target_head["LegUpper.L"] + target_head["LegUpper.R"]) * 0.5,
        "to_armature": world.inverted(),
        "soles": sole_points(rig),
        "flight": source.get("flight", False),
        "stride": source.get("stride", False),
    }


def sole_points(rig):
    """Heel and toe of each sole in the foot bone's armature-space frame: of the vertices
    weighted mostly (> 0.6) to the foot, the lowest band at rest (as tools/measure_clip_soles.gd;
    the soldier faces -Y, so the heel is the largest y)."""
    soles = {}
    for foot in ("Foot.L", "Foot.R"):
        points = []
        for ob in bpy.context.scene.objects:
            if ob.type != "MESH" or foot not in ob.vertex_groups:
                continue
            index = ob.vertex_groups[foot].index
            for v in ob.data.vertices:
                best = max(v.groups, key=lambda g: g.weight, default=None)
                if best is not None and best.group == index and best.weight > 0.6:
                    points.append(ob.matrix_world @ v.co)
        floor = min(p.z for p in points)
        band = [p for p in points if p.z <= floor + 0.012]
        heel, toe = max(band, key=lambda p: p.y), min(band, key=lambda p: p.y)
        to_bone = (rig.matrix_world @ rig.data.bones[foot].matrix_local).inverted()
        soles[foot] = [to_bone @ heel, to_bone @ toe]
    return soles


def sample(prep, s):
    """Source pose at fractional frame `s` (wraps on a loop)."""
    frames = prep["frames"]
    count = len(frames)
    if prep["loop"]:
        s %= count
        first, second = int(math.floor(s)) % count, (int(math.floor(s)) + 1) % count
    else:
        s = min(max(s, 0.0), count - 1.0)
        first, second = int(math.floor(s)), min(int(math.floor(s)) + 1, count - 1)
    t = s - math.floor(s)
    a, b = frames[first], frames[second]
    return {bone: (a[bone][0].slerp(b[bone][0], t), a[bone][1].lerp(b[bone][1], t)) for bone in a}


def mocap_pose(prep, frame, offset=Vector()):
    """Armature-space rotation of every mapped bone and the armature-space head of Hips (moved
    `offset`, world)."""
    offsets, target_rest, ratio = prep["offsets"], prep["target_rest"], prep["ratio"]
    to_armature = prep["to_armature"].to_quaternion()
    desired = {bone: (to_armature @ (frame[bone][0] @ offsets[bone])).to_matrix().to_4x4() for bone in MAP}
    pelvis, center = prep["mid"](frame), prep["center"]
    pelvis_target = Vector(((pelvis.x - center.x) * ratio, (pelvis.y - center.y) * ratio,
                            prep["target_head"]["Foot.L"].z + (pelvis.z - prep["lowest"]) * ratio))
    hips_turn = (frame["Hips"][0] @ offsets["Hips"]) @ target_rest["Hips"].inverted()
    hips = pelvis_target + hips_turn @ (prep["target_head"]["Hips"] - prep["target_mid"]) + offset
    return desired, prep["to_armature"] @ hips


def _use(rig, action):
    rig.animation_data.action = action
    if action is not None and rig.animation_data.action_suitable_slots:
        rig.animation_data.action_slot = rig.animation_data.action_suitable_slots[0]


def bake(rig, prep, base, mask, length, name, hold=False, period=None, fix=None, keep_place=False):
    """A new action `name` of `length` keys (frames 1..length): the bones in `mask` from the
    source, spread over the keys (a loop closes on its last key; `hold`: the last source frame
    throughout, the first of a loop); the others from `base` key by key. A bone outside `mask`
    hanging from one in it (Spine under Hips) keeps its armature-space rotation from `base`, so the
    torso, the rifle and the aim do not turn with the new hips. `keep_place`: the hips over the
    ground where they are in `base` (see KEEP_PLACE)."""
    scene = bpy.context.scene
    _use(rig, base)
    start, end = int(base.frame_range[0]), int(base.frame_range[1])
    kept = {pb.name for pb in rig.pose.bones
            if pb.name not in mask and pb.parent is not None and pb.parent.name in mask}
    base_basis, base_rotation, base_hips = [], [], []
    for key in range(length):
        scene.frame_set(min(start + key, end))
        bpy.context.view_layer.update()
        base_hips.append(rig.matrix_world @ rig.pose.bones["Hips"].head)
        base_basis.append({pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones})
        base_rotation.append({b: rig.pose.bones[b].matrix.to_quaternion() for b in kept})
        if fix is not None:
            # The rifle and arms of the clip being replaced, for a fix that keeps them (RifleHold).
            fix.base_pose.append({b: rig.pose.bones[b].matrix.copy() for b in REF_BONES})
    action = bpy.data.actions.new(name)
    _use(rig, action)
    order = [b.name for b in rig.data.bones]  # parents before children
    count = len(prep["frames"])
    world = rig.matrix_world
    # Two passes. The first (keys nothing) finds the sole points of each key, over the whole
    # cycle when the clip is only its start (period). The second moves the hips:
    # - up or down so that the lowest sole point touches the ground, key by key (some foot is
    #   always down), or by the same amount over the clip in a capture with flight (the run);
    # - in a stepping cycle (STRIDES), along the ground so that the point that bears the weight
    #   moves at one constant speed (the game moves the soldier at one speed; the capture's
    #   pelvis surges within each step and the planted foot slid).
    cycle = (period or length) if prep["stride"] and not hold else length
    soles = []
    for key in range(cycle):
        posed = _bake_key(rig, prep, key, length, count, hold, period, mask, kept, base_basis,
                          base_rotation, order, {}, Vector(), False, fix)
        soles.append({foot: [world @ posed[foot] @ point for point in points]
                      for foot, points in prep["soles"].items()})
    lows = [min(p.z for points in key.values() for p in points) for key in soles]
    lifts = [-min(lows)] * cycle if prep["flight"] else [-low for low in lows]
    slides = [Vector() for _ in range(cycle)]
    if keep_place:
        for key in range(cycle):
            hips = world @ _bake_key(rig, prep, key, length, count, hold, period, mask, kept, base_basis,
                                     base_rotation, order, {}, Vector(), False)["Hips"].translation
            slides[key] = Vector((base_hips[key].x - hips.x, base_hips[key].y - hips.y, 0.0))
    if cycle > 1 and prep["stride"] and not hold:
        steps = {}
        for key in range(1, cycle):
            # The lowest point now, if it is on the ground, and its travel from the key before.
            foot, index = min(((f, i) for f in soles[key] for i in range(len(soles[key][f]))),
                              key=lambda fi: soles[key][fi[0]][fi[1]].z)
            if soles[key][foot][index].z + lifts[key] < CONTACT:
                travel = soles[key][foot][index] - soles[key - 1][foot][index]
                steps[key] = Vector((travel.x, travel.y, 0.0))
        speed = sum(steps.values(), Vector()) / max(len(steps), 1)
        for key in range(1, cycle):
            slides[key] = slides[key - 1] + (speed - steps[key] if key in steps else Vector())
    previous = {}
    for key in range(length):
        _bake_key(rig, prep, key, length, count, hold, period, mask, kept, base_basis, base_rotation,
                  order, previous, slides[key] + Vector((0.0, 0.0, lifts[key])), True, fix)
    _use(rig, None)
    return action


def _bake_key(rig, prep, key, length, count, hold, period, mask, kept, base_basis, base_rotation, order,
              previous, offset, write, fix=None):
    """One key of bake: the pose (armature space) of every bone, with the hips moved `offset`
    (world), then changed by `fix` (rig, order, basis, posed, key, write → posed), keyed when
    `write`. Past the clip's own keys (the rest of a period) the base is its last key."""
    base_key = min(key, length - 1)
    if hold:
        s = 0.0 if prep["loop"] else count - 1.0
    elif prep["loop"]:
        s = key * count / max((period or length) - 1, 1)
    else:
        s = key * (count - 1) / max(length - 1, 1)
    desired, hips_head = mocap_pose(prep, sample(prep, s), offset)
    posed, basis = {}, {}
    for bone_name in order:
        frame_rest = _frame_rest(rig, posed, bone_name)
        if bone_name in mask:
            matrix = desired[bone_name].copy()
            matrix.translation = hips_head if bone_name == "Hips" else frame_rest.translation
            basis[bone_name] = frame_rest.inverted() @ matrix
        elif bone_name in kept:
            matrix = base_rotation[base_key][bone_name].to_matrix().to_4x4()
            matrix.translation = (frame_rest @ base_basis[base_key][bone_name]).translation
            basis[bone_name] = frame_rest.inverted() @ matrix
        else:
            basis[bone_name] = base_basis[base_key][bone_name].copy()
        posed[bone_name] = frame_rest @ basis[bone_name]
    if fix is not None:
        posed = fix(rig, order, basis, posed, key, write)
    if write:
        _write_key(rig, order, basis, key + 1, previous)
    return posed


def _write_key(rig, order, basis, frame, previous):
    for bone_name in order:
        pb = rig.pose.bones[bone_name]
        pb.matrix_basis = basis[bone_name]
        if pb.rotation_mode == "QUATERNION":
            # Same hemisphere as the previous key, or the interpolation takes the long way.
            if bone_name in previous and previous[bone_name].dot(pb.rotation_quaternion) < 0.0:
                pb.rotation_quaternion = -pb.rotation_quaternion
            previous[bone_name] = pb.rotation_quaternion.copy()
            pb.keyframe_insert("rotation_quaternion", frame=frame)
        else:
            pb.keyframe_insert("rotation_euler", frame=frame)
        pb.keyframe_insert("location", frame=frame)
        pb.keyframe_insert("scale", frame=frame)


# --- JUG-027: poses fixed after the capture ----------------------------------------------------------

def _frame_rest(rig, posed, bone_name):
    """Armature-space frame of `bone_name` at rest under its parent as posed."""
    bone = rig.data.bones[bone_name]
    if bone.parent is None:
        return bone.matrix_local.copy()
    return posed[bone.parent.name] @ (bone.parent.matrix_local.inverted() @ bone.matrix_local)


def _set_posed(rig, order, basis, posed, bone_name, matrix):
    """`bone_name` to the armature-space `matrix`; the bones below keep their basis (they follow)."""
    basis[bone_name] = _frame_rest(rig, posed, bone_name).inverted() @ matrix
    out = {}
    for name in order:
        out[name] = _frame_rest(rig, out, name) @ basis[name]
    return out


def _frame(y, ref):
    """Rotation whose y axis is `y` and whose x axis is y × ref."""
    y = y.normalized()
    x = y.cross(ref).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


def _aimed(rest, direction, ref_rest, ref):
    """Rotation of a bone at rest `rest` (3×3) turned so its y axis is `direction` and its side
    `ref_rest` (at rest) faces `ref`."""
    return _frame(direction, ref) @ _frame(rest.col[1], ref_rest).transposed() @ rest


def _twist_y(rotation):
    """Twist (rad, -pi..pi) of a rotation about its local y axis (swing-twist)."""
    q = rotation.to_quaternion()
    angle = 2.0 * math.atan2(q.y, q.w)
    return math.atan2(math.sin(angle), math.cos(angle))


def _pose_matrix(rotation, head):
    matrix = rotation.to_4x4()
    matrix.translation = head
    return matrix


REF_BONES = ("Weapon", "ArmUpper.L", "ArmLower.L", "Hand.L", "ArmUpper.R", "ArmLower.R", "Hand.R")


def arm_ik(rig, order, basis, posed, side, wrist, hand_rotation, pole, refs=None, floor=None, untwist=0.0):
    """Two-bone IK: the shoulder (head of ArmUpper) stays, the elbow bends toward `pole`, the
    wrist goes to `wrist` (as near as the arm reaches) and the hand takes `hand_rotation`. The
    roll of each bone: `refs` (armature rotations of the upper arm and forearm of a pose to
    follow) swung to the new direction, so the forearm keeps its twist and the wrist does not
    wring; without them, the hinge as at rest. `floor`: the elbow, of the points it can take,
    the nearest to `pole` not under that height (prone: on the ground). `untwist`: share of the
    wrist's twist (against rest) the forearm takes along its length (JUG-028). Returns the new
    pose and the distance left to `wrist`."""
    bones = rig.data.bones
    upper, lower, hand = f"ArmUpper.{side}", f"ArmLower.{side}", f"Hand.{side}"
    l1 = (bones[lower].head_local - bones[upper].head_local).length
    l2 = (bones[hand].head_local - bones[lower].head_local).length
    shoulder = posed[upper].translation.copy()
    reach = wrist - shoulder
    d = min(max(reach.length, abs(l1 - l2) + 1e-3), l1 + l2 - 1e-4)
    u = reach.normalized()
    a = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
    h = math.sqrt(max(l1 * l1 - a * a, 0.0))
    v = pole - shoulder
    v = (v - u * v.dot(u)).normalized()
    elbow = shoulder + u * a + v * h
    if floor is not None:
        w = u.cross(v)
        ring = [shoulder + u * a + (v * math.cos(t) + w * math.sin(t)) * h
                for t in (i * math.pi / 36.0 for i in range(72))]
        above = [p for p in ring if p.z >= floor]
        elbow = min(above, key=lambda p: (p - pole).length) if above else max(ring, key=lambda p: p.z)
    end = shoulder + u * d
    rest_upper, rest_lower = bones[upper].matrix_local.to_3x3(), bones[lower].matrix_local.to_3x3()
    hinge_rest = rest_upper.col[1].cross(rest_lower.col[1])
    hinge = (elbow - shoulder).cross(end - elbow)
    if refs is not None:
        upper_rotation = refs[0].col[1].rotation_difference(elbow - shoulder).to_matrix() @ refs[0]
        lower_rotation = refs[1].col[1].rotation_difference(end - elbow).to_matrix() @ refs[1]
        # The forearm rolls about its length so the twist left over (against the reference) is
        # shared by the elbow and the wrist instead of wringing one of them.
        elbow_twist = _twist_y((refs[0].inverted() @ refs[1]).inverted() @ (upper_rotation.inverted() @ lower_rotation))
        wrist_twist = _twist_y((lower_rotation.inverted() @ hand_rotation) @ (refs[1].inverted() @ refs[2]).inverted())
        lower_rotation = lower_rotation @ Matrix.Rotation((wrist_twist - elbow_twist) * 0.5, 3, "Y")
    else:
        upper_rotation = _aimed(rest_upper, elbow - shoulder, hinge_rest, hinge)
        lower_rotation = _aimed(rest_lower, end - elbow, hinge_rest, hinge)
    if untwist:
        rest_hand = bones[hand].matrix_local.to_3x3()
        twist = _twist_y((lower_rotation.inverted() @ hand_rotation) @ (rest_lower.inverted() @ rest_hand).inverted())
        lower_rotation = lower_rotation @ Matrix.Rotation(twist * untwist, 3, "Y")
    posed = _set_posed(rig, order, basis, posed, upper, _pose_matrix(upper_rotation, shoulder))
    posed = _set_posed(rig, order, basis, posed, lower, _pose_matrix(lower_rotation, elbow))
    posed = _set_posed(rig, order, basis, posed, hand, _pose_matrix(hand_rotation, end))
    return posed, (end - wrist).length


# JUG-028 (D209): a knee lower than this (m, joint height) is the one on the ground; between it and
# KNEEL_KNEE + KNEEL_BLEND the leg goes from reaching its foot to keeping its knee down.
KNEEL_KNEE = 0.2
KNEEL_BLEND = 0.1


class HighKneel:
    """Fix for bake (KEEP_PLACE captures): the hips at the height of the clip being replaced (a
    high kneel, the thigh upright). The capture's low kneel left a crouched soldier's rifle 0.12 m
    lower, under the top of the 1 m wall he fires over (M3-43). The leg with its knee on the
    ground keeps the knee there (the thigh reaches it from the hips) and its shin and foot as they
    were; the other reaches its foot where it was, the knee bending as it did."""

    def __init__(self, rig, base):
        self.base_pose, self.hips, self.miss = [], [], 0.0
        _use(rig, base)
        for frame in range(int(base.frame_range[0]), int(base.frame_range[1]) + 1):
            bpy.context.scene.frame_set(frame)
            bpy.context.view_layer.update()
            self.hips.append(rig.pose.bones["Hips"].head.z)
        _use(rig, None)

    def __call__(self, rig, order, basis, posed, key, write):
        bones = rig.data.bones
        lift = self.hips[min(key, len(self.hips) - 1)] - posed["Hips"].translation.z
        if lift <= 0.0:
            return posed
        old = posed
        posed = _set_posed(rig, order, basis, posed, "Hips", Matrix.Translation(Vector((0.0, 0.0, lift))) @ posed["Hips"])
        for side in "LR":
            upper, lower, foot = f"LegUpper.{side}", f"LegLower.{side}", f"Foot.{side}"
            l1 = (bones[lower].head_local - bones[upper].head_local).length
            l2 = (bones[foot].head_local - bones[lower].head_local).length
            hip, knee0, ankle0 = posed[upper].translation, old[lower].translation, old[foot].translation
            # Reaching the foot, bending toward the old knee.
            reach = ankle0 - hip
            d = min(max(reach.length, abs(l1 - l2) + 1e-3), l1 + l2 - 1e-4)
            u = reach.normalized()
            a = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
            v = knee0 - hip
            v = (v - u * v.dot(u)).normalized()
            knee_reach = hip + u * a + v * math.sqrt(max(l1 * l1 - a * a, 0.0))
            ankle_reach = hip + u * d
            # Keeping the knee down: as far out along the ground as the thigh allows.
            flat = Vector((knee0.x - hip.x, knee0.y - hip.y, 0.0))
            drop = hip.z - knee0.z
            out = math.sqrt(max(l1 * l1 - drop * drop, 0.0))
            knee_down = Vector((hip.x, hip.y, hip.z - min(drop, l1))) + (flat.normalized() * out if flat.length > 1e-6 else Vector())
            ankle_down = knee_down + (ankle0 - knee0)
            kneel = _smooth((KNEEL_KNEE + KNEEL_BLEND - knee0.z) / KNEEL_BLEND)
            knee, ankle = knee_reach.lerp(knee_down, kneel), ankle_reach.lerp(ankle_down, kneel)
            thigh, shin = old[upper].to_3x3(), old[lower].to_3x3()
            thigh = thigh.col[1].rotation_difference(knee - hip).to_matrix() @ thigh
            posed = _set_posed(rig, order, basis, posed, upper, _pose_matrix(thigh, hip))
            knee = posed[lower].translation
            shin = shin.col[1].rotation_difference(ankle - knee).to_matrix() @ shin
            posed = _set_posed(rig, order, basis, posed, lower, _pose_matrix(shin, knee))
            posed = _set_posed(rig, order, basis, posed, foot, _pose_matrix(old[foot].to_3x3(), posed[foot].translation))
        return posed


class RifleHold:
    """Fix for bake: the rifle of `weapon` (weapon_of: armature rotation, head in the chest frame
    and the arms of that pose) if given, else exactly where the clip being replaced had it (aim,
    AimPose calibration and the physical envelope as before D207); then the hands of `sides` hold
    it as they did in that pose (JUG-028: the grip, the elbows and the forearm twist of the
    reference pose, carried with the rifle; only the shoulders are the capture's). `miss`: the
    worst wrist left off (m)."""

    def __init__(self, sides, weapon=None, shift=None, in_chest=False, pocket=None, poles=None, yaw=0.0,
                 left_back=0.0, torso_yaw=0.0):
        self.sides, self.weapon, self.miss, self.base_pose = sides, weapon, 0.0, []
        self.shift, self.in_chest, self.pocket, self.poles = shift, in_chest, pocket, poles or {}
        self.yaw, self.left_back, self.torso_yaw = yaw, left_back, torso_yaw

    def __call__(self, rig, order, basis, posed, key, write):
        if self.torso_yaw:
            # Right shoulder back (left shoulder toward -Y, as _lying), the head back to the front.
            # The head turns back mostly by itself: the whole turn in the neck stretched the red's
            # collar at the nape.
            for bone, share in (("Spine", 0.4), ("Chest", 0.6), ("Neck", -0.4), ("Head", -0.6)):
                turn = Matrix.Rotation(math.radians(-self.torso_yaw * share), 3, "Z")
                posed = _set_rotation(rig, order, basis, posed, bone, turn @ posed[bone].to_3x3().normalized())
        chest = posed["Chest"]
        if self.weapon is not None and (self.shift is not None or self.pocket is not None):
            # JUG-030: the butt where the source pose has it on the chest (BUTT_SHIFT), or in the
            # right shoulder pocket (BUTT_AT_SHOULDER).
            rotation, _, ref, chest_rotation, butt = self.weapon
            if self.in_chest:
                rotation = chest.to_3x3().normalized() @ Matrix.Rotation(math.radians(self.yaw), 3, "Y") @ chest_rotation
            if self.pocket is not None:
                butt = chest.inverted() @ posed["ArmUpper.R"].translation + self.pocket
            else:
                butt = butt + self.shift
            head = chest @ butt - rotation @ _rifle_butt(rig)
            posed = _set_posed(rig, order, basis, posed, "Weapon", _pose_matrix(rotation, head))
        elif self.weapon is not None:
            rotation, local, ref = self.weapon[:3]
            posed = _set_posed(rig, order, basis, posed, "Weapon", _pose_matrix(rotation, posed["Chest"] @ local))
        else:
            ref = self.base_pose[min(key, len(self.base_pose) - 1)]
            posed = _set_posed(rig, order, basis, posed, "Weapon", ref["Weapon"])
        # Where an arm does not reach, the rifle goes that far toward it and both hands again.
        for attempt in range(3):
            moved = posed["Weapon"] @ ref["Weapon"].inverted()
            shift, worst = Vector(), 0.0
            for side in self.sides:
                hand = moved @ ref[f"Hand.{side}"]
                if side == "L" and self.left_back:
                    hand = Matrix.Translation(-posed["Weapon"].to_3x3().col[1].normalized() * self.left_back) @ hand
                pole = moved @ ref[f"ArmLower.{side}"].translation
                if side in self.poles:
                    pole = posed[f"ArmUpper.{side}"].translation + chest.to_3x3().normalized() @ self.poles[side]
                posed, miss = arm_ik(rig, order, basis, posed, side, hand.translation, hand.to_3x3(), pole,
                                     tuple((moved @ ref[f"{bone}.{side}"]).to_3x3() for bone in ("ArmUpper", "ArmLower", "Hand")))
                if miss > worst:
                    worst, shift = miss, posed[f"Hand.{side}"].translation - hand.translation
            if worst < 0.002 or attempt == 2:
                break
            weapon = posed["Weapon"].copy()
            weapon.translation += shift
            posed = _set_posed(rig, order, basis, posed, "Weapon", weapon)
        self.miss = max(self.miss, worst)
        return posed


class Shoulder:
    """Fix for bake (SHOULDER_CLIPS): the rifle as the clip has it (it follows the chest), moved so
    its butt is at SHOULDER_POCKET as much as it is level, and the hands of `sides` put back where
    they held it (grip, elbow and forearm twist carried with the rifle). Where an arm does not
    reach, the rifle goes that far toward it, as RifleHold. `before`: a fix applied first."""

    def __init__(self, sides="LR", before=None):
        self.sides, self.before, self.miss, self.base_pose = sides, before, 0.0, []
        if before is not None:
            # bake fills the base pose of the fix it is given; RifleHold reads it.
            self.base_pose = before.base_pose

    def __call__(self, rig, order, basis, posed, key, write):
        if self.before is not None:
            posed = self.before(rig, order, basis, posed, key, write)
            self.miss = max(self.miss, self.before.miss)
        weapon = posed["Weapon"].copy()
        axis = weapon.to_3x3().col[1].normalized()
        pitch = abs(math.degrees(math.asin(max(-1.0, min(1.0, axis.z)))))
        level = _smooth((SHOULDER_LEVEL_DEGREES + SHOULDER_BLEND_DEGREES - pitch) / SHOULDER_BLEND_DEGREES)
        if level <= 0.0:
            return posed
        ref = {b: posed[b].copy() for b in REF_BONES}
        chest = posed["Chest"]
        target = chest @ (chest.inverted() @ posed["ArmUpper.R"].translation + SHOULDER_POCKET)
        weapon.translation += (target - weapon @ _rifle_butt(rig)) * level
        posed = _set_posed(rig, order, basis, posed, "Weapon", weapon)
        worst = 0.0
        for attempt in range(3):
            moved = posed["Weapon"] @ ref["Weapon"].inverted()
            shift, worst = Vector(), 0.0
            for side in self.sides:
                hand = moved @ ref[f"Hand.{side}"]
                posed, miss = arm_ik(rig, order, basis, posed, side, hand.translation, hand.to_3x3(),
                                     moved @ ref[f"ArmLower.{side}"].translation,
                                     tuple((moved @ ref[f"{bone}.{side}"]).to_3x3() for bone in ("ArmUpper", "ArmLower", "Hand")))
                if miss > worst:
                    worst, shift = miss, posed[f"Hand.{side}"].translation - hand.translation
            if worst < 0.002 or attempt == 2:
                break
            weapon = posed["Weapon"].copy()
            weapon.translation += shift
            posed = _set_posed(rig, order, basis, posed, "Weapon", weapon)
        self.miss = max(self.miss, worst)
        return posed


class SprintCarry:
    """Fix for bake (sprint): the right hand hangs by the hip and keeps SPRINT_SWING of the
    capture's swing (its mean over the cycle is learnt in bake's first pass, which keys nothing),
    holding the rifle where it does at rest with the muzzle down; the left arm keeps the capture."""

    def __init__(self):
        self.swing, self.miss, self.base_pose = {}, 0.0, []

    def __call__(self, rig, order, basis, posed, key, write):
        bones = rig.data.bones
        shoulder = posed["ArmUpper.R"].translation.copy()
        mocap = posed["Hand.R"].translation - shoulder
        if not write:
            self.swing[key] = mocap
        mean = sum(self.swing.values(), Vector()) / max(len(self.swing), 1)
        swing = (mocap - mean) * SPRINT_SWING
        swing.x = 0.0
        wrist = shoulder + SPRINT_HANG + swing
        pitch = math.radians(SPRINT_PITCH) + SPRINT_PITCH_SWING * swing.y
        turn = Matrix.Rotation(math.radians(SPRINT_YAW), 3, "Z") @ Matrix.Rotation(pitch, 3, "X")
        weapon_rest, hand_rest = bones["Weapon"].matrix_local, bones["Hand.R"].matrix_local
        posed, miss = arm_ik(rig, order, basis, posed, "R", wrist, turn @ hand_rest.to_3x3(),
                             shoulder + Vector((-0.25, 0.35, -0.3)))
        self.miss = max(self.miss, miss)
        hand = posed["Hand.R"].translation
        weapon = _pose_matrix(turn @ weapon_rest.to_3x3(),
                              hand - turn @ (hand_rest.translation - weapon_rest.translation))
        return _set_posed(rig, order, basis, posed, "Weapon", weapon)


def weapon_of(rig, clip):
    """Armature rotation of Weapon in the first key of `clip`, its head in the Chest frame, the
    rifle and arms of that key (REF_BONES, armature space), the rotation in the Chest frame and the
    butt (in the Chest frame)."""
    action = bpy.data.actions[clip]
    _use(rig, action)
    bpy.context.scene.frame_set(int(action.frame_range[0]))
    bpy.context.view_layer.update()
    weapon, chest = rig.pose.bones["Weapon"].matrix.copy(), rig.pose.bones["Chest"].matrix.copy()
    ref = {b: rig.pose.bones[b].matrix.copy() for b in REF_BONES}
    in_chest = chest.to_3x3().normalized().inverted() @ weapon.to_3x3().normalized()
    return (weapon.to_3x3().normalized(), chest.inverted() @ weapon.translation, ref, in_chest,
            chest.inverted() @ (weapon @ _rifle_butt(rig)))


def _rifle_butt(rig):
    """The butt: the rifle body's vertex furthest back along the Weapon bone (bone frame)."""
    _rifle_lowest(rig, {"Weapon": Matrix(), "Magazine": Matrix()})
    points = _rifle_points[rig.name]["Weapon"]
    index = int(points[1].argmin())
    return Vector((float(points[0][index]), float(points[1][index]), float(points[2][index])))


def _front_depth(rig, group):
    """At rest, how far in front (-Y) of the head of `group` its own vertices (weighted mostly to
    it, rifle out) reach."""
    lowest = None
    for ob in bpy.context.scene.objects:
        if ob.type != "MESH" or group not in ob.vertex_groups or \
                any(g.name in ("Weapon", "Magazine") for g in ob.vertex_groups):
            continue
        index = ob.vertex_groups[group].index
        for v in ob.data.vertices:
            best = max(v.groups, key=lambda g: g.weight, default=None)
            if best is not None and best.group == index:
                y = (ob.matrix_world @ v.co).y
                lowest = y if lowest is None else min(lowest, y)
    return rig.data.bones[group].head_local.y - lowest


def _smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def _between(t, span):
    return _smooth((t - span[0]) / max(span[1] - span[0], 1e-6))


def _set_rotation(rig, order, basis, posed, bone_name, rotation):
    """`bone_name` to the armature `rotation`, its head where its parent puts it."""
    return _set_posed(rig, order, basis, posed, bone_name,
                      _pose_matrix(rotation, _frame_rest(rig, posed, bone_name).translation))


def _lying(pitch):
    """Standing turned onto the belly, head toward -Y, the front raised `pitch` degrees, the body
    turned PRONE_BODY_YAW (left shoulder ahead)."""
    return Matrix.Rotation(math.radians(-PRONE_BODY_YAW), 3, "Z") @ Matrix.Rotation(math.radians(90.0 - pitch), 3, "X")


def _prone_body(rig, order, basis, posed, hips_z, shoulder=None):
    """Hips, spine, chest, clavicles, neck and head of the prone body (PRONE_*)."""
    bones = rig.data.bones
    rest = lambda name: bones[name].matrix_local.to_3x3()
    posed = _set_posed(rig, order, basis, posed, "Hips",
                       _pose_matrix(_lying(0.0) @ rest("Hips"), Vector((0.0, PRONE_HIPS_Y, hips_z))))
    for name in ("Clavicle.L", "Clavicle.R"):
        basis[name] = Matrix.Identity(4)

    def raise_chest(pitch):
        out = _set_rotation(rig, order, basis, posed, "Spine", _lying(pitch * SPINE_SHARE) @ rest("Spine"))
        return _set_rotation(rig, order, basis, out, "Chest", _lying(pitch) @ rest("Chest"))

    low, high = 0.0, PRONE_CHEST_PITCH
    for _ in range(12):
        middle = (low + high) * 0.5
        shoulders = raise_chest(middle)
        if (shoulders["ArmUpper.L"].translation.z + shoulders["ArmUpper.R"].translation.z) * 0.5 < (shoulder or PRONE_SHOULDER):
            low = middle
        else:
            high = middle
    pitch = (low + high) * 0.5
    posed = raise_chest(pitch)
    head = Matrix.Rotation(math.radians(-PRONE_HEAD_ROLL), 3, "Y") @ Matrix.Rotation(math.radians(PRONE_HEAD_BOW), 3, "X")
    neck = _lying(pitch).to_quaternion().slerp(head.to_quaternion(), 0.5).to_matrix()
    posed = _set_rotation(rig, order, basis, posed, "Neck", neck @ rest("Neck"))
    return _set_rotation(rig, order, basis, posed, "Head", head @ rest("Head"))


# The butt plate behind the head of Weapon, along the bore (rifle meshes at rest: y -0.164 to
# the head's -0.494, both bands).
BUTT_LENGTH = 0.33


def _prone_rifle(rig, posed, dip=0.0, cant=0.0, back=0.0):
    """Weapon (armature) with the butt in the right shoulder pocket, aimed ahead; `dip` muzzle
    down and `cant` on its right side (degrees), `back` drawn toward the body (m)."""
    turn = Matrix.Rotation(math.radians(dip), 3, "X") @ Matrix.Rotation(math.radians(-cant), 3, "Y")
    rotation = turn @ rig.data.bones["Weapon"].matrix_local.to_3x3()
    butt = posed["ArmUpper.R"].translation + BUTT + Vector((0.0, back, 0.0))
    return _pose_matrix(rotation, butt + rotation.col[1] * BUTT_LENGTH)


# Lowest point of the rifle (and magazine) over the ground: the game checks the rifle's boxes
# against the world (WeaponComponent.has_pose_room) and the ground counts, so below it the
# soldier is not allowed to lie down. Above PCV-03's 0.05, with room for the 12° ramp of FP-07
# lying across it (the rifle is on the right shoulder, 0.2–0.3 m to the side).
RIFLE_GROUND = 0.09
_rifle_points = {}


def _rifle_lowest(rig, posed, parts=("Weapon", "Magazine"), axis=2):
    """Lowest z (armature; `axis` 1: the y, the most forward) of the rifle meshes as posed: body
    by Weapon, magazine by Magazine."""
    import numpy
    if rig.name not in _rifle_points:
        parts = {"Weapon": [], "Magazine": []}
        for ob in bpy.context.scene.objects:
            names = {g.name for g in ob.vertex_groups} if ob.type == "MESH" else set()
            if names.intersection(parts):
                bone = "Magazine" if "Magazine" in names else "Weapon"
                rest = rig.data.bones[bone].matrix_local.inverted() @ ob.matrix_world
                parts[bone].extend((rest @ v.co).to_4d() for v in ob.data.vertices)
        _rifle_points[rig.name] = {bone: numpy.array(points).T for bone, points in parts.items()}
    return min(float((numpy.array(posed[bone])[axis] @ points).min())
               for bone, points in _rifle_points[rig.name].items() if bone in parts)


def _lift_rifle(rig, weapon, posed_of, parts=("Weapon", "Magazine")):
    """`weapon` pitched up about the butt until the rifle clears RIFLE_GROUND (posed_of: the pose
    with a given Weapon matrix)."""
    if _rifle_lowest(rig, posed_of(weapon), parts) >= RIFLE_GROUND:
        return weapon
    butt = weapon.translation - weapon.col[1].to_3d().normalized() * BUTT_LENGTH
    pitched = lambda a: Matrix.Translation(butt) @ Matrix.Rotation(math.radians(-a), 4, "X") \
        @ Matrix.Translation(-butt) @ weapon
    low, high = 0.0, 30.0
    for _ in range(10):
        middle = (low + high) * 0.5
        if _rifle_lowest(rig, posed_of(pitched(middle)), parts) >= RIFLE_GROUND:
            high = middle
        else:
            low = middle
    return pitched(high)


def _bring_rifle(rig, order, basis, posed, hands, miss, attempts=3):
    """After _prone_arms: while a hand misses its grip, the rifle (and the grips) moves by what the
    hands lack, and the arms reach again. Returns (posed, miss)."""
    for _ in range(attempts):
        if miss <= 0.005:
            break
        shift = sum(((posed[f"Hand.{side}"].translation - hands[side].translation) for side in hands), Vector()) / len(hands)
        up = Matrix.Translation(shift)
        posed = _set_posed(rig, order, basis, posed, "Weapon", up @ posed["Weapon"])
        hands = {side: up @ hand for side, hand in hands.items()}
        posed, miss = _prone_arms(rig, order, basis, posed, hands)
    return posed, miss


def _prone_arms(rig, order, basis, posed, hands, poles=None):
    """Both hands to `hands` (side: armature matrix of the hand), elbows on the ground."""
    worst = 0.0
    for side, hand in hands.items():
        shoulder = posed[f"ArmUpper.{side}"].translation
        pole = poles[side] if poles else shoulder + Vector((0.25 if side == "L" else -0.25, -0.1, -1.0))
        posed, miss = arm_ik(rig, order, basis, posed, side, hand.translation, hand.to_3x3(), pole,
                             floor=PRONE_ELBOW, untwist=0.6)
        worst = max(worst, miss)
    return posed, worst


def _held(rig, posed, ref_weapon=None, ref_hands=None):
    """Hands where they hold the rifle as posed: the wrists on its grips (Grip.L/R, as in
    rifle_envelopes.json; the left one is 0.18 m ahead of the rest hand), turned as at rest; or
    as in a reference pose."""
    bones = rig.data.bones
    if ref_weapon is None:
        moved = posed["Weapon"] @ bones["Weapon"].matrix_local.inverted()
        return {side: _pose_matrix((moved @ bones[f"Hand.{side}"].matrix_local).to_3x3(),
                                   moved @ bones[f"Grip.{side}"].head_local) for side in "RL"}
    moved = posed["Weapon"] @ ref_weapon.inverted()
    return {side: moved @ ref_hands[side] for side in "RL"}


def _reload_left(rig, posed, t):
    """Reload at `t`: Magazine (armature) and the left hand along RELOAD_KEYS."""
    bones = rig.data.bones
    moved = posed["Weapon"] @ bones["Weapon"].matrix_local.inverted()
    mag_rest = bones["Magazine"].matrix_local
    seated = moved @ mag_rest
    pouch = seated.copy()
    pouch.translation = posed["ArmUpper.L"].translation + POUCH

    def at(name):
        mag = pouch if name == "pouch" else seated
        if name == "grip":
            return mag, _held(rig, posed)["L"]
        holding = mag @ mag_rest.inverted()
        return mag, _pose_matrix((holding @ bones["Hand.L"].matrix_local).to_3x3(),
                                 holding @ bones["Reload.L"].head_local)

    for (t0, a), (t1, b) in zip(RELOAD_KEYS, RELOAD_KEYS[1:]):
        if t <= t1:
            break
    s = _smooth((t - t0) / max(t1 - t0, 1e-6))
    (mag_a, hand_a), (mag_b, hand_b) = at(a), at(b)
    blend = lambda m, n: _pose_matrix(m.to_quaternion().slerp(n.to_quaternion(), s).to_matrix(),
                                      m.translation.lerp(n.translation, s))
    return blend(mag_a, mag_b), blend(hand_a, hand_b)


def _blend_pose(rig, order, original, new, weight):
    """Armature pose between `original` and `new`: rotations slerped; heads chained where a bone
    hangs from its parent's tail, else interpolated. Returns (basis, posed)."""
    bones = rig.data.bones
    basis, posed = {}, {}
    for name in order:
        bone = bones[name]
        a, b = original[name].to_quaternion(), new[name].to_quaternion()
        if a.dot(b) < 0.0:
            b = -b
        frame_rest = _frame_rest(rig, posed, name)
        chained = bone.parent is not None and (bone.head_local - bone.parent.tail_local).length < 1e-4
        head = frame_rest.translation if chained else original[name].translation.lerp(new[name].translation, weight)
        posed[name] = _pose_matrix(a.slerp(b, weight).to_matrix(), head)
        basis[name] = frame_rest.inverted() @ posed[name]
    return basis, posed


def prone_upper(rig, clip):
    """JUG-028: the upper body of a prone clip rebuilt in place (PRONE_KINDS; see PRONE_SQUASH).
    The old pose gives the timing: the recoil of prone_fire (its rifle against its first key), the
    rifle across the chest of the compressed family (in the chest's frame), and in the
    transitions the height of the hips, by which the new pose comes in (PRONE_NONE → FULL)."""
    bones = rig.data.bones
    kind = PRONE_KINDS[clip]
    action = bpy.data.actions[clip]
    _use(rig, action)
    order = [b.name for b in bones]
    hips_z = _front_depth(rig, "Hips") - PRONE_SQUASH
    start, end = int(action.frame_range[0]), int(action.frame_range[1])
    frames = {}
    for frame in range(start, end + 1):
        bpy.context.scene.frame_set(frame)
        bpy.context.view_layer.update()
        frames[frame] = ({pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones},
                         {pb.name: pb.matrix.copy() for pb in rig.pose.bones})
    first = frames[start][1]
    previous, report = {}, {"kind": kind, "hips_z": round(hips_z, 3), "hand_miss": 0.0, "lowest_elbow": 9.0, "highest_elbow": 0.0}
    for frame in range(start, end + 1):
        basis, original = dict(frames[frame][0]), frames[frame][1]
        basis = {name: m.copy() for name, m in basis.items()}
        t = (frame - start) / max(end - start, 1)
        compressed = kind.startswith("compressed")
        # With the rifle upright before the face (compressed), higher on the elbows: the long
        # rifle's butt clears the ground. compressed_raise comes down as it raises.
        shoulder = PRONE_SHOULDER
        if compressed:
            shoulder = PRONE_SHOULDER_COMPRESSED
            if kind == "compressed_raise":
                shoulder += (PRONE_SHOULDER - PRONE_SHOULDER_COMPRESSED) * _smooth((t - 0.5) / 0.5)
        posed = _prone_body(rig, order, basis, dict(original), hips_z, shoulder)
        if compressed:
            # The rifle across the chest as it was, in the frame of the new chest.
            carried = posed["Chest"] @ original["Chest"].inverted()
            ref_weapon = carried @ original["Weapon"]
            posed = _set_posed(rig, order, basis, posed, "Weapon", ref_weapon)
            hands = _held(rig, posed)
            if kind == "compressed_raise":
                # Up to the shoulder over the second half, the grip going to the one at rest.
                s = _smooth((t - 0.5) / 0.5)
                aim = _prone_rifle(rig, posed)
                weapon = _pose_matrix(ref_weapon.to_quaternion().slerp(aim.to_quaternion(), s).to_matrix(),
                                      ref_weapon.translation.lerp(aim.translation, s))
                posed = _set_posed(rig, order, basis, posed, "Weapon", weapon)
                # The hands stay on the grips (PCV-02).
                hands = _held(rig, posed)
        else:
            dip = {"idle": PRONE_IDLE_DIP, "transition": PRONE_IDLE_DIP,
                   "raise": PRONE_IDLE_DIP * (1.0 - _smooth(t))}.get(kind, 0.0)
            cant = back = 0.0
            if kind == "reload":
                share = _between(t, RELOAD_CANT_IN) * (1.0 - _between(t, RELOAD_CANT_OUT))
                cant, dip, back = RELOAD_CANT * share, RELOAD_DIP * share, RELOAD_BACK * share
            weapon = _prone_rifle(rig, posed, dip, cant, back)
            if kind == "fire":
                # The recoil of the old clip, in the rifle's own frame.
                weapon = weapon @ (first["Weapon"].inverted() @ original["Weapon"])
            # Reloading, the magazine is placed after (and lifted on its own below).
            parts = ("Weapon",) if kind == "reload" else ("Weapon", "Magazine")
            weapon = _lift_rifle(rig, weapon, lambda w: _set_posed(rig, order, dict(basis), posed, "Weapon", w), parts)
            posed = _set_posed(rig, order, basis, posed, "Weapon", weapon)
            hands = _held(rig, posed)
            if kind == "reload":
                magazine, hands["L"] = _reload_left(rig, posed, t)
                posed = _set_posed(rig, order, basis, posed, "Magazine", magazine)
                lift = RIFLE_GROUND - _rifle_lowest(rig, posed, ("Magazine",))
                if lift > 0.0:
                    # The magazine (and the hand with it) over the ground.
                    up = Matrix.Translation(Vector((0.0, 0.0, lift)))
                    hands["L"] = up @ hands["L"]
                    posed = _set_posed(rig, order, basis, posed, "Magazine", up @ magazine)
                    report["magazine_lifted"] = round(max(report.get("magazine_lifted", 0.0), lift), 3)
        posed, miss = _prone_arms(rig, order, basis, posed, hands)
        if compressed:
            posed, miss = _bring_rifle(rig, order, basis, posed, hands, miss)
        report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        if kind in ("transition", "compressed_transition"):
            weight = _smooth((PRONE_NONE - original["Hips"].translation.z) / (PRONE_NONE - PRONE_FULL))
            basis, posed = _blend_pose(rig, order, original, posed, weight)
            # The blend turns the arms on their own: the hands back on the rifle.
            hands = _held(rig, posed)
            posed, miss = _prone_arms(rig, order, basis, posed, hands)
            posed, miss = _bring_rifle(rig, order, basis, posed, hands, miss)
            report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        if compressed:
            # Against a wall (why the rifle is held compressed): never further forward than the
            # old pose had it at this key, the hands with it.
            ahead = _rifle_lowest(rig, original, axis=1) - _rifle_lowest(rig, posed, axis=1)
            if ahead > 0.0:
                back = Matrix.Translation(Vector((0.0, ahead, 0.0)))
                hands = {side: back @ posed[f"Hand.{side}"] for side in "RL"}
                posed = _set_posed(rig, order, basis, posed, "Weapon", back @ posed["Weapon"])
                posed, miss = _prone_arms(rig, order, basis, posed, hands)
                posed, miss = _bring_rifle(rig, order, basis, posed, hands, miss)
                report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
                report["drawn_back"] = round(max(report.get("drawn_back", 0.0), ahead), 3)
        lift = RIFLE_GROUND - _rifle_lowest(rig, posed)
        if lift > 0.0:
            # Still under (compressed, the blend of a transition, the magazine). First the rifle
            # pitched about the hands (its own cross axis, the same from key to key, so the
            # motion between keys stays inside the boxes the game checks), as little as clears
            # it; the hands keep their grips.
            pivot = (posed["Hand.L"].translation + posed["Hand.R"].translation) * 0.5
            across = posed["Weapon"].col[0].to_3d().normalized()
            # Of the two ways, the one that keeps the muzzle further back (a wall in front).
            turned, front = None, None
            for sign in (1, -1):
                for step in range(1, 61):
                    turn = Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(sign * step), 4, across) @ Matrix.Translation(-pivot)
                    trial = _set_posed(rig, order, dict(basis), posed, "Weapon", turn @ posed["Weapon"])
                    if _rifle_lowest(rig, trial) >= RIFLE_GROUND:
                        reach = _rifle_lowest(rig, trial, axis=1)
                        if front is None or reach > front:
                            turned, front = turn, reach
                            report["turned"] = max(report.get("turned", 0), step)
                        break
            if turned is not None:
                posed = _set_posed(rig, order, basis, posed, "Weapon", turned @ posed["Weapon"])
                hands = _held(rig, posed)
                posed, miss = _prone_arms(rig, order, basis, posed, hands)
                posed, miss = _bring_rifle(rig, order, basis, posed, hands, miss)
                under = RIFLE_GROUND - _rifle_lowest(rig, posed)
                if under > 0.0:
                    # Brought back under by the hands: up again, the hands with it.
                    up = Matrix.Translation(Vector((0.0, 0.0, under)))
                    hands = {side: up @ posed[f"Hand.{side}"] for side in "RL"}
                    posed = _set_posed(rig, order, basis, posed, "Weapon", up @ posed["Weapon"])
                    posed, miss = _prone_arms(rig, order, basis, posed, hands)
            else:
                # Otherwise all of it up, the hands with it.
                up = Matrix.Translation(Vector((0.0, 0.0, lift)))
                hands = {side: up @ posed[f"Hand.{side}"] for side in "RL"}
                posed = _set_posed(rig, order, basis, posed, "Weapon", up @ posed["Weapon"])
                posed, miss = _prone_arms(rig, order, basis, posed, hands)
                report["lifted"] = round(max(report.get("lifted", 0.0), lift), 3)
            report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        report["rifle_low"] = round(min(report.get("rifle_low", 9.0), _rifle_lowest(rig, posed)), 3)
        elbows = (posed["ArmLower.L"].translation.z, posed["ArmLower.R"].translation.z)
        report["lowest_elbow"] = round(min(report["lowest_elbow"], *elbows), 3)
        report["highest_elbow"] = round(max(report["highest_elbow"], *elbows), 3)
        _write_key(rig, order, basis, frame, previous)
    _use(rig, None)
    return report


# JUG-029 (D210): going down to the ground. `prone_transition` (29 keys; Posture puts the kneel at
# 9/29 of it) is rebuilt: to the kneel, the kneel-down of crouch_transition (the same kneel as
# crouch_idle); then the torso goes over and the left hand to the ground ahead, the legs go back,
# and the body comes down on the left hand and the knees to the pose of prone_idle. At every key
# some support is on the ground (CONTACTS: the height its joint keeps over it): the hips come down
# by what that asks, not by a curve, so the body neither floats nor sinks; getting up (the same
# backwards) pushes up from the hand and the knee.
# `prone_dive` (new, DIVE_KEYS over Posture.DIVE_SECONDS): from the sprint, the rifle into both
# hands, the body forward and down onto the ground; the hips only ever come down.
GROUND_KNEE_KEY = 9
# Legs: first the front knee down beside the other (FRONT_KNEE_SPAN: both knees on the ground),
# then both legs back to lying (LEGS_SPAN): the thighs only swing back, so the hips only go down.
TORSO_SPAN, LEGS_SPAN, RIFLE_SPAN = (0.0, 0.75), (0.35, 1.0), (0.0, 0.9)
FRONT_KNEE_SPAN = (0.0, 0.4)
FRONT_TOES_SPAN = (0.0, 0.3)
PLANT_REACH, PLANT_LEAVE = (0.1, 0.35), (0.7, 1.0)
# The left hand on the ground: from the left shoulder of the lying pose (armature, m).
PLANT = Vector((0.08, -0.22, 0.0))
PLANT_HEIGHT = 0.04
CONTACTS = {"LegLower.L": 0.06, "LegLower.R": 0.06, "Foot.L": 0.07, "Foot.R": 0.07}
TOE_HEIGHT = 0.025
DIVE_KEYS = 15
DIVE_TORSO, DIVE_LEGS, DIVE_RIFLE, DIVE_HANDS = (0.0, 0.8), (0.15, 0.95), (0.0, 0.55), (0.0, 0.3)
LEG_BONES = ("LegUpper", "LegLower", "Foot")
TORSO_BONES = ("Hips", "Spine", "Chest", "Neck", "Head", "Clavicle.L", "Clavicle.R")


def _sample_pose(rig, action, frame):
    """(basis, armature) matrices of every bone of `action` at `frame` (may be fractional)."""
    _use(rig, action)
    whole = int(math.floor(frame))
    bpy.context.scene.frame_set(whole, subframe=frame - whole)
    bpy.context.view_layer.update()
    return ({pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones},
            {pb.name: pb.matrix.copy() for pb in rig.pose.bones})


def _mix(rig, order, a, b, basis_a, weight_of, basis_b=None):
    """Armature pose between `a` and `b`, each bone by its own weight (weight_of(name); None: it
    keeps its basis of `a` and follows its parent). Heads chained where a bone hangs from its
    parent's tail, else interpolated. The rifle (with `basis_b`) between its two places on its
    parent, the chest, so it stays with the arms while the chest turns. Returns (basis, posed)."""
    bones = rig.data.bones
    basis, posed = {}, {}
    for name in order:
        bone = bones[name]
        frame_rest = _frame_rest(rig, posed, name)
        weight = weight_of(name)
        if weight is None:
            basis[name] = basis_a[name].copy()
            posed[name] = frame_rest @ basis[name]
            continue
        if name == "Weapon" and basis_b is not None:
            ra, rb = basis_a[name].to_quaternion(), basis_b[name].to_quaternion()
            if ra.dot(rb) < 0.0:
                rb = -rb
            basis[name] = _pose_matrix(ra.slerp(rb, weight).to_matrix(),
                                       basis_a[name].translation.lerp(basis_b[name].translation, weight))
            posed[name] = frame_rest @ basis[name]
            continue
        qa, qb = a[name].to_quaternion(), b[name].to_quaternion()
        if qa.dot(qb) < 0.0:
            qb = -qb
        chained = bone.parent is not None and (bone.head_local - bone.parent.tail_local).length < 1e-4
        head = frame_rest.translation if chained else a[name].translation.lerp(b[name].translation, weight)
        posed[name] = _pose_matrix(qa.slerp(qb, weight).to_matrix(), head)
        basis[name] = frame_rest.inverted() @ posed[name]
    return basis, posed


def _contact_low(rig, posed):
    """How far the lowest support (knees, ankles, toes) is over its height on the ground (m)."""
    bones = rig.data.bones
    low = min(posed[name].translation.z - height for name, height in CONTACTS.items())
    for side in "LR":
        toe = posed[f"Foot.{side}"] @ Vector((0.0, bones[f"Foot.{side}"].length, 0.0))
        low = min(low, toe.z - TOE_HEIGHT)
    return low


def _group_weight(name, torso, legs, rifle):
    # Root too, so the last key is the lying pose's whole (its Root is not at the origin): with
    # Root left where it was, the blend into prone_idle lifted the body for a moment.
    if name == "Root" or name.startswith(LEG_BONES):
        return legs
    if name in TORSO_BONES or name.startswith(("ArmUpper", "ArmLower", "Hand")):
        return torso
    if name == "Weapon":
        return rifle
    return None


def _clear_rifle(rig, order, basis, posed):
    """The rifle up to RIFLE_GROUND if it is under it, the hands with it."""
    under = RIFLE_GROUND - _rifle_lowest(rig, posed)
    if under <= 0.0:
        return posed, 0.0
    up = Matrix.Translation(Vector((0.0, 0.0, under)))
    hands = {side: up @ posed[f"Hand.{side}"] for side in "RL"}
    posed = _set_posed(rig, order, basis, posed, "Weapon", up @ posed["Weapon"])
    return _prone_arms(rig, order, basis, posed, hands)


def _write_action(rig, order, name, keys):
    """`keys` (frame: basis) as the action `name`, in its own muted NLA track or in the place of
    the action of that name."""
    old = bpy.data.actions.get(name)
    action = bpy.data.actions.new(f"{name}__new")
    _use(rig, action)
    previous = {}
    for frame, basis in sorted(keys.items()):
        _write_key(rig, order, basis, frame, previous)
    _use(rig, None)
    if old is not None:
        _replace(rig, name, action)
        return
    action.name = name
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, action)
    strip.name = name
    track.mute = True


def _both_knees(rig, kneel):
    """`kneel` with the front leg as the mirror of the kneeling one about the hips (both knees down).
    Returns (posed, the front leg's side)."""
    back = "R" if kneel["LegLower.R"].translation.z < kneel["LegLower.L"].translation.z else "L"
    front = "L" if back == "R" else "R"
    hips = kneel["Hips"]
    mirror = Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0))
    posed = dict(kneel)
    for bone in LEG_BONES:
        posed[f"{bone}.{front}"] = hips @ mirror @ hips.inverted() @ kneel[f"{bone}.{back}"] @ mirror
    return posed, front


def _toes_up(rig, order, basis, posed):
    """Each foot turned about its ankle (on its own cross axis) until its toes are not under the
    ground (TOE_HEIGHT)."""
    for side in "LR":
        name = f"Foot.{side}"
        foot = posed[name]
        length = rig.data.bones[name].length
        if (foot @ Vector((0.0, length, 0.0))).z >= TOE_HEIGHT or foot.translation.z - TOE_HEIGHT >= length:
            continue
        best = None
        for sign in (1.0, -1.0):
            for step in range(1, 91):
                turned = _pose_matrix(Matrix.Rotation(math.radians(sign * step), 3, foot.to_3x3().col[0]) @ foot.to_3x3(),
                                      foot.translation)
                if (turned @ Vector((0.0, length, 0.0))).z >= TOE_HEIGHT:
                    if best is None or step < best[0]:
                        best = (step, turned)
                    break
        if best is not None:
            posed = _set_posed(rig, order, basis, posed, name, best[1])
    return posed


def _reachable(rig, posed, side, target):
    """`target` (wrist) pulled toward the shoulder of `side` to within the arm's reach."""
    bones = rig.data.bones
    shoulder = posed[f"ArmUpper.{side}"].translation
    reach = 0.97 * (bones[f"ArmUpper.{side}"].length + bones[f"ArmLower.{side}"].length)
    away = target.translation - shoulder
    if away.length <= reach:
        return target
    return _pose_matrix(target.to_3x3(), shoulder + away.normalized() * reach)


def ground_transition(rig, clip):
    """JUG-029: `clip` (prone_transition) rebuilt (see GROUND_KNEE_KEY)."""
    order = [b.name for b in rig.data.bones]
    action = bpy.data.actions[clip]
    start, end = int(action.frame_range[0]), int(action.frame_range[1])
    kneel_action = bpy.data.actions["crouch_transition"]
    kneel_end = kneel_action.frame_range[1]
    knee_frame = start + GROUND_KNEE_KEY - 1
    lying_basis, lying = _sample_pose(rig, bpy.data.actions["prone_idle"], 1)
    kneel_basis, kneel = _sample_pose(rig, kneel_action, kneel_end)
    knees, front = _both_knees(rig, kneel)
    low_kneel, low_lying = _contact_low(rig, kneel), _contact_low(rig, lying)
    plant = lying["ArmUpper.L"].translation + PLANT
    plant.z = PLANT_HEIGHT
    keys = {}
    report = {"hand_miss": 0.0, "hips_up": 0.0, "rifle_low": 9.0, "highest_elbow": 0.0}
    previous_hips = None
    for frame in range(start, end + 1):
        if frame <= knee_frame:
            # Down to the kneel as crouch_transition goes.
            u = (frame - start) / max(knee_frame - start, 1)
            keys[frame], posed = _sample_pose(rig, kneel_action, 1.0 + u * (kneel_end - 1.0))
            previous_hips = posed["Hips"].translation.z
            continue
        s = (frame - knee_frame) / max(end - knee_frame, 1)
        torso, legs, rifle = _between(s, TORSO_SPAN), _between(s, LEGS_SPAN), _between(s, RIFLE_SPAN)
        # The front foot points back first, so its toes do not dig in as the knee goes down.
        knee, toes = _between(s, FRONT_KNEE_SPAN), _between(s, FRONT_TOES_SPAN)
        front_basis, down = _mix(rig, order, kneel, knees, kneel_basis,
                                 lambda name: (toes if name == f"Foot.{front}" else knee)
                                 if name.endswith(f".{front}") and name.startswith(LEG_BONES) else 0.0)
        basis, posed = _mix(rig, order, down, lying, front_basis,
                            lambda name: _group_weight(name, torso, legs, rifle), lying_basis)
        # Down onto the supports: the lowest of them at its height, the kneel's to the lying one's;
        # going down, the hips never go up (a support may then sink a little: `sink`).
        posed = _toes_up(rig, order, basis, posed)
        drop = (low_kneel + (low_lying - low_kneel) * s) - _contact_low(rig, posed)
        drop = min(drop, previous_hips - posed["Hips"].translation.z)
        posed = _set_posed(rig, order, basis, posed, "Hips",
                           Matrix.Translation(Vector((0.0, 0.0, drop))) @ posed["Hips"])
        posed = _toes_up(rig, order, basis, posed)
        hands = _held(rig, posed)
        reach, leave = _between(s, PLANT_REACH), _between(s, PLANT_LEAVE)
        down = _pose_matrix(lying["Hand.L"].to_3x3(), plant)
        planted = _pose_matrix(hands["L"].to_quaternion().slerp(down.to_quaternion(), reach).to_matrix(),
                               hands["L"].translation.lerp(plant, reach))
        hands["L"] = _reachable(rig, posed, "L", _pose_matrix(
            planted.to_quaternion().slerp(hands["L"].to_quaternion(), leave).to_matrix(),
            planted.translation.lerp(hands["L"].translation, leave)))
        posed, miss = _prone_arms(rig, order, basis, posed, hands)
        posed, _ = _clear_rifle(rig, order, basis, posed)
        report["sink"] = round(max(report.get("sink", 0.0), -_contact_low(rig, posed) + (low_kneel + (low_lying - low_kneel) * s)), 3)
        hips = posed["Hips"].translation.z
        report["hips_up"] = round(max(report["hips_up"], hips - previous_hips), 3)
        previous_hips = hips
        report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        report["rifle_low"] = round(min(report["rifle_low"], _rifle_lowest(rig, posed)), 3)
        report["highest_elbow"] = round(max(report["highest_elbow"], posed["ArmLower.L"].translation.z,
                                            posed["ArmLower.R"].translation.z), 3)
        keys[frame] = basis
    _write_action(rig, order, clip, keys)
    return report


def prone_dive(rig):
    """JUG-029: the new action prone_dive (see GROUND_KNEE_KEY)."""
    order = [b.name for b in rig.data.bones]
    sprint_basis, sprint = _sample_pose(rig, bpy.data.actions["sprint"], 1)
    lying_basis, lying = _sample_pose(rig, bpy.data.actions["prone_idle"], 1)
    low_sprint, low_lying = _contact_low(rig, sprint), _contact_low(rig, lying)
    keys, report = {}, {"hand_miss": 0.0, "hips_up": 0.0, "rifle_low": 9.0}

    def body(key, hips_z):
        s = key / (DIVE_KEYS - 1)
        torso, legs, rifle = _between(s, DIVE_TORSO), _between(s, DIVE_LEGS), _between(s, DIVE_RIFLE)
        basis, posed = _mix(rig, order, sprint, lying, sprint_basis,
                            lambda name: _group_weight(name, torso, legs, rifle), lying_basis)
        hips = posed["Hips"].translation
        posed = _set_posed(rig, order, basis, posed, "Hips",
                           _pose_matrix(posed["Hips"].to_3x3(), Vector((hips.x, hips.y, hips_z))))
        return s, basis, posed

    # Falling: the hips come down smoothly and only down, and no support goes under the ground
    # (where a leg would, the hips stay up from that key back: the body flies over it).
    fall = [sprint["Hips"].translation.z
            + (lying["Hips"].translation.z - sprint["Hips"].translation.z) * _smooth(key / (DIVE_KEYS - 1))
            for key in range(DIVE_KEYS)]
    need = [z + max(0.0, min(low_sprint, low_lying) - _contact_low(rig, body(key, z)[2]))
            for key, z in enumerate(fall)]
    heights = [max(need[key:]) for key in range(DIVE_KEYS)]
    report["flight"] = round(max(h - z for h, z in zip(heights, need)), 3)
    previous_hips = None
    for key in range(DIVE_KEYS):
        s, basis, posed = body(key, heights[key])
        grips = _held(rig, posed)
        take = _between(s, DIVE_HANDS)
        hands = {side: _pose_matrix(sprint[f"Hand.{side}"].to_quaternion().slerp(grips[side].to_quaternion(), take).to_matrix(),
                                    sprint[f"Hand.{side}"].translation.lerp(grips[side].translation, take))
                 for side in "RL"}
        posed, miss = _prone_arms(rig, order, basis, posed, hands)
        posed, _ = _clear_rifle(rig, order, basis, posed)
        hips_z = posed["Hips"].translation.z
        if previous_hips is not None:
            report["hips_up"] = round(max(report["hips_up"], hips_z - previous_hips), 3)
        previous_hips = hips_z
        if take >= 1.0:
            report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        report["rifle_low"] = round(min(report["rifle_low"], _rifle_lowest(rig, posed)), 3)
        keys[key + 1] = basis
    _write_action(rig, order, "prone_dive", keys)
    return report


def prone_legs(rig, clip):
    """The legs of a prone clip set (in place) as PRONE_*: absolute, so they lie still on the
    ground while the body moves; blended in by the height of the hips."""
    bones = rig.data.bones
    action = bpy.data.actions[clip]
    _use(rig, action)
    order = [b.name for b in bones]
    l1 = (bones["LegLower.L"].head_local - bones["LegUpper.L"].head_local).length
    l2 = (bones["Foot.L"].head_local - bones["LegLower.L"].head_local).length
    down = Vector((0.0, 0.0, -1.0))
    start, end = int(action.frame_range[0]), int(action.frame_range[1])
    previous, report = {}, {"full": 0, "keys": end - start + 1}
    for frame in range(start, end + 1):
        bpy.context.scene.frame_set(frame)
        bpy.context.view_layer.update()
        basis = {pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones}
        posed = {pb.name: pb.matrix.copy() for pb in rig.pose.bones}
        weight = min(max((PRONE_NONE - posed["Hips"].translation.z) / (PRONE_NONE - PRONE_FULL), 0.0), 1.0)
        weight = weight * weight * (3.0 - 2.0 * weight)
        report["full"] += weight >= 1.0
        if weight > 0.0:
            # Left: straight back, out SPREAD_LEFT, down to the ankle height; kneecap outward.
            hip = posed["LegUpper.L"].translation
            out = math.radians(SPREAD_LEFT)
            dip = math.asin(min(max((hip.z - PRONE_ANKLE) / (l1 + l2), -1.0), 1.0))
            flat = Vector((math.sin(out), math.cos(out), 0.0))
            leg = flat * math.cos(dip) + down * math.sin(dip)
            knee = Vector((flat.y, -flat.x, -0.25))
            knee = (knee - leg * knee.dot(leg)).normalized()
            targets = {"L": ((leg, knee), (leg, knee))}
            # Right: thigh out and down, shin back and in along the ground; kneecap out-forward.
            hip = posed["LegUpper.R"].translation
            out = math.radians(RIGHT_OUT)
            dip = math.asin(min(max((hip.z - PRONE_KNEE) / l1, -1.0), 1.0))
            flat = Vector((-math.sin(out), math.cos(out), 0.0))
            thigh = flat * math.cos(dip) + down * math.sin(dip)
            knee = Vector((-flat.y, flat.x, 0.0))
            drop = min(max((PRONE_ANKLE - PRONE_KNEE) / l2, -0.9), 0.9)
            shin = -knee * math.sqrt(1.0 - drop * drop) + Vector((0.0, 0.0, drop))
            # The front of the shin level (not down with the thigh), so the foot lies on the ground.
            targets["R"] = ((thigh, knee), (shin, (flat - shin * flat.dot(shin)).normalized()))
            for side, legs in targets.items():
                for name, (direction, ref) in zip((f"LegUpper.{side}", f"LegLower.{side}"), legs):
                    rest = bones[name].matrix_local.to_3x3()
                    new = _aimed(rest, direction, -rest.col[2], ref).to_quaternion()
                    old = posed[name].to_quaternion()
                    if old.dot(new) < 0.0:
                        new = -new
                    posed = _set_posed(rig, order, basis, posed, name,
                                       _pose_matrix(old.slerp(new, weight).to_matrix(), posed[name].translation))
        _write_key(rig, order, basis, frame, previous)
    _use(rig, None)
    return report


# --- JUG-054 (D238), JUG-056 (D240): bandaging one's own leg, lying on the side -----------------
# JUG-054, from the user's drawing (dibujos/curacion-de-pierna.png). JUG-056, the user after seeing
# it: more on the side, a little onto the back, the knee up; the arms really passing the bandage
# around the shin; and getting down to it without a jump, from standing too.
# - prone_bandage_<leg>: the whole bandage (WRAP_SECONDS; SoldierVisual seeks it by SelfAid's
#   progress): WRAP_TURNS turns along the shin (WRAP_BAND), then the end pressed down. The hand on
#   the upper side (A) takes the roll over the top to the far side of the shin; the other (B),
#   come there under the leg, takes it back under and up to the front, where A takes it again. The
#   hand without the roll holds the bandage on the leg.
# - prone_to_bandage_<leg>: from prone_idle onto the side, the knee up and the rifle put down by
#   the head (SelfAid.SETTLE_SECONDS).
# - stand_to_bandage_<leg>: prone_transition (its first DOWN_FRAMES_PRONE keys, so Posture's kneel
#   coordinate holds) turning onto the side on the way down, then on as prone_to_bandage.
# `prone_bandage_left` and the other left clips: the right ones mirrored.
BANDAGE_CLIPS = ("prone_bandage_right", "prone_bandage_left")
SETTLE_CLIPS = ("prone_to_bandage_right", "prone_to_bandage_left")
DOWN_CLIPS = ("stand_to_bandage_right", "stand_to_bandage_left")
SELF_AID_CLIPS = BANDAGE_CLIPS + SETTLE_CLIPS + DOWN_CLIPS
# Roll toward the sound side from face down (degrees; past 90, a little onto the back) and the
# curl of the torso toward the knee.
BANDAGE_ROLL = 105.0
BANDAGE_SPINE_CURL = 12.0
BANDAGE_CHEST_CURL = 10.0
BANDAGE_NECK_CURL = 4.0
# Wounded leg (degrees): the thigh from the body line toward the belly and raised to the upper side
# (the knee in the air); the shin from the body line toward the belly and down to the ground side.
BANDAGE_THIGH = 110.0
# JUG-057 (D241): 30 -> 20, the knee a little lower (the user: �baja un poco (no mucho) la rodilla�).
BANDAGE_KNEE_UP = 20.0
BANDAGE_SHIN = 25.0
BANDAGE_SHIN_DOWN = 30.0
# JUG-057 (D241): the face toward this share of the wounded shin from the knee (the knee, a little
# toward the bandage); the neck takes NECK share of the turn, the head the rest, up to MAX degrees.
BANDAGE_LOOK_SHARE = 0.15
BANDAGE_LOOK_NECK = 0.4
BANDAGE_LOOK_MAX = 85.0
# The sound leg underneath: thigh and shin from the body line toward the belly, on the ground.
BANDAGE_SOUND_THIGH = 4.0
BANDAGE_SOUND_SHIN = -10.0
# The bandage. SoldierVisual and BandageVisual use the same numbers (keep them equal).
WRAP_SECONDS = 8.0
WRAP_TURNS = 6
WRAP_TURNS_FROM, WRAP_TURNS_TO = 0.4, 6.8
# Share of the shin from the knee the band covers; shin radius there (m; the LOD mesh: median 0.07-
# 0.09); the wrist that far out of it (the fingers on the leg); the hands that far apart along it.
WRAP_BAND = (0.20, 0.44)
WRAP_LEG_RADIUS = 0.085
WRAP_WRIST_OUT = 0.075
WRAP_HAND_GAP = 0.06
# Where the hand without the roll holds the bandage (rad from the front of the shin: A over, B under).
WRAP_HOLD = 0.7
# The hands must come this near their points (m); otherwise more hip flexion (and a third of it
# more curl).
BANDAGE_REACH = 0.03
BANDAGE_EXTRA_STEP = 3.0
BANDAGE_EXTRA_MAX = 30.0
# Getting there: prone_to_bandage keys; stand_to_bandage keys (the first DOWN_FRAMES_PRONE are
# prone_transition's), from DOWN_TURN_FROM of it turning onto the side. Spans of the turn (0-1) in
# which the rifle goes down and the hands go to the bandage.
SETTLE_FRAMES = 29
DOWN_FRAMES_PRONE = 29
DOWN_FRAMES = 57
DOWN_TURN_FROM = 0.3
SETTLE_RIFLE = (0.05, 0.55)
SETTLE_HANDS = (0.45, 1.0)
SETTLE_RIFLE_ARC = 0.12


def _body_lowest(rig, basis):
    """Lowest z (armature) of the deformed body meshes (no rifle) with the pose `basis`."""
    for name, matrix in basis.items():
        rig.pose.bones[name].matrix_basis = matrix
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    to_rig = rig.matrix_world.inverted()
    low = 9.0
    for ob in bpy.context.scene.objects:
        if ob.type != "MESH" or any(g.name in ("Weapon", "Magazine") for g in ob.vertex_groups):
            continue
        evaluated = ob.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        world = to_rig @ ob.matrix_world
        for v in mesh.vertices:
            low = min(low, (world @ v.co).z)
        evaluated.to_mesh_clear()
    return low


def _rotate_about(posed_matrix, pivot, rotation):
    """`posed_matrix` turned by `rotation` (3×3) about `pivot`."""
    out = rotation.to_4x4() @ posed_matrix
    out.translation = pivot + rotation @ (posed_matrix.translation - pivot)
    return out


class BandageFrame:
    """Directions of the bandage pose (armature): belly, the upper side and toward the feet."""

    def __init__(self, hurt):
        self.hurt = hurt
        self.sound = "R" if hurt == "L" else "L"
        lateral_sign = 1.0 if hurt == "L" else -1.0  # his left is +X in the armature
        self.roll = Matrix.Rotation(math.radians(-BANDAGE_ROLL * lateral_sign), 3, "Y")
        self.belly = self.roll @ Vector((0.0, 0.0, -1.0))
        self.side_up = self.roll @ Vector((lateral_sign, 0.0, 0.0))
        self.feet = Vector((0.0, 1.0, 0.0))


def _bandage_body(rig, order, base_basis, base, floor, hurt, extra):
    """The still part of the bandage pose (body, legs, rifle) with `extra` degrees more of curl and
    hip flexion; returns (basis, posed, frame, lift)."""
    bones = rig.data.bones
    f = BandageFrame(hurt)
    basis = {name: matrix.copy() for name, matrix in base_basis.items()}
    posed = {name: matrix.copy() for name, matrix in base.items()}
    # Roll about the body axis (y) through the hips, the wounded side up.
    pivot = posed["Hips"].translation.copy()
    posed = _set_posed(rig, order, basis, posed, "Hips", _rotate_about(posed["Hips"], pivot, f.roll))
    # The torso curls toward the belly (toward the knee): the head goes toward `belly`.
    curl_axis = f.feet.cross(f.belly).normalized()
    # JUG-056: `extra` mostly brings the knee up to the chest; the torso only a third of it.
    for name, degrees in (("Spine", BANDAGE_SPINE_CURL + extra / 3.0), ("Chest", BANDAGE_CHEST_CURL + extra / 3.0),
                          ("Neck", BANDAGE_NECK_CURL)):
        turn = Matrix.Rotation(math.radians(degrees), 3, curl_axis)
        head_before = posed["Head"].translation.copy()
        trial = _set_rotation(rig, order, dict(basis), posed, name, turn @ posed[name].to_3x3())
        if (trial["Head"].translation - head_before).dot(f.belly) < 0.0:
            turn = Matrix.Rotation(math.radians(-degrees), 3, curl_axis)
        posed = _set_rotation(rig, order, basis, posed, name, turn @ posed[name].to_3x3())
    # Wounded leg: the thigh toward the belly with the knee up in the air; the shin back toward
    # the feet and down.
    def toward(angle):
        a = math.radians(angle)
        return (f.feet * math.cos(a) + f.belly * math.sin(a)).normalized()
    up, down = math.radians(BANDAGE_KNEE_UP), math.radians(BANDAGE_SHIN_DOWN)
    thigh = (toward(BANDAGE_THIGH + extra) * math.cos(up) + f.side_up * math.sin(up)).normalized()
    shin = (toward(BANDAGE_SHIN) * math.cos(down) - f.side_up * math.sin(down)).normalized()
    upper, lower = f"LegUpper.{hurt}", f"LegLower.{hurt}"
    # The knee hinge across the leg: the bone's rest x side along the hinge axis.
    rest_upper = bones[upper].matrix_local.to_3x3()
    rest_lower = bones[lower].matrix_local.to_3x3()
    knee_axis = thigh.cross(shin).normalized()
    posed = _set_rotation(rig, order, basis, posed, upper, _aimed(rest_upper, thigh, rest_upper.col[0], knee_axis))
    posed = _set_rotation(rig, order, basis, posed, lower, _aimed(rest_lower, shin, rest_lower.col[0], knee_axis))
    # The sound leg underneath lies along the ground (rolled with the body, its foot dug in), the
    # knee a little bent toward the belly.
    flat_belly = Vector((f.belly.x, f.belly.y, 0.0)).normalized()
    def flat_toward(angle):
        a = math.radians(angle)
        return (f.feet * math.cos(a) + flat_belly * math.sin(a)).normalized()
    sound_thigh, sound_shin = flat_toward(BANDAGE_SOUND_THIGH), flat_toward(BANDAGE_SOUND_SHIN)
    sound_axis = sound_thigh.cross(sound_shin).normalized()
    for name, direction in ((f"LegUpper.{f.sound}", sound_thigh), (f"LegLower.{f.sound}", sound_shin)):
        rest = bones[name].matrix_local.to_3x3()
        posed = _set_rotation(rig, order, basis, posed, name, _aimed(rest, direction, rest.col[0], sound_axis))
    # Down to the ground: the lowest point of the body at the height of prone_idle's.
    lift = floor - _body_lowest(rig, basis)
    hips = posed["Hips"].copy()
    hips.translation.z += lift
    posed = _set_posed(rig, order, basis, posed, "Hips", hips)
    # JUG-056: the rifle on the ground ahead of the head, along the body, lying on its side (it
    # comes there from the hands of prone_idle without crossing the body).
    weapon = posed["Weapon"].to_3x3()
    bore = weapon.col[1].normalized()
    along_body = Vector((0.0, -1.0 if bore.y < 0.0 else 1.0, 0.0))
    weapon = bore.rotation_difference(along_body).to_matrix() @ weapon
    weapon = Matrix.Rotation(math.radians(90.0 * (1.0 if hurt == "L" else -1.0)), 3, along_body) @ weapon
    place = pivot - f.feet * 0.85 + flat_belly * 0.3
    place.z = 0.0
    posed = _set_posed(rig, order, basis, posed, "Weapon", _pose_matrix(weapon, place))
    place.z += 0.02 - _rifle_lowest(rig, posed, ("Weapon",))
    posed = _set_posed(rig, order, basis, posed, "Weapon", _pose_matrix(weapon, place))
    posed = _look_at_knee(rig, order, basis, posed, f)
    return basis, posed, f, lift


def _face(rig, posed):
    """Where the face looks and the eyes are (armature): at rest the face looks to -Y."""
    head = posed["Head"]
    rest = rig.data.bones["Head"].matrix_local.to_3x3()
    local = rest.inverted() @ Vector((0.0, -1.0, 0.0))
    up = rest.inverted() @ Vector((0.0, 0.0, 1.0))
    face = (head.to_3x3() @ local).normalized()
    eyes = head.translation + (head.to_3x3() @ up).normalized() * 0.09 + face * 0.08
    return face, eyes


def _look_miss(rig, posed, f):
    """Degrees between where the face looks and the wounded knee (BANDAGE_LOOK_SHARE)."""
    knee = posed[f"LegLower.{f.hurt}"].translation
    target = knee + (posed[f"Foot.{f.hurt}"].translation - knee) * BANDAGE_LOOK_SHARE
    face, eyes = _face(rig, posed)
    return math.degrees(face.angle((target - eyes).normalized()))


def _look_at_knee(rig, order, basis, posed, f):
    """JUG-057 (D241): neck and head turned so the face looks at the wounded knee (it looked
    where prone_idle aimed). Two passes: turning the neck moves the eyes."""
    knee = posed[f"LegLower.{f.hurt}"].translation
    target = knee + (posed[f"Foot.{f.hurt}"].translation - knee) * BANDAGE_LOOK_SHARE
    for _ in range(2):
        face, eyes = _face(rig, posed)
        turn = face.rotation_difference((target - eyes).normalized())
        if math.degrees(turn.angle) < 0.5:
            break
        angle = min(turn.angle, math.radians(BANDAGE_LOOK_MAX))
        for name, share in (("Neck", BANDAGE_LOOK_NECK), ("Head", 1.0 - BANDAGE_LOOK_NECK)):
            part = Quaternion(turn.axis, angle * share).to_matrix()
            posed = _set_rotation(rig, order, basis, posed, name, part @ posed[name].to_3x3())
    return posed


def _wrap_plan(t):
    """Where each hand is at `t` (s) of the bandage: {"A"|"B": (angle from the front of the shin
    (rad; +: over the top), share of the shin, out (m, over WRAP_WRIST_OUT))} and who has the roll."""
    s0, s1 = WRAP_BAND
    gap = WRAP_HAND_GAP * 0.5
    if t < WRAP_TURNS_FROM:
        return {"A": (0.0, s0 + gap, 0.0), "B": (-WRAP_HOLD, s0 - gap, 0.0)}, "A"
    if t >= WRAP_TURNS_TO:
        # The end pressed down: A pats it (three times) at the middle of the band, B holds.
        tau = (t - WRAP_TURNS_TO) / (WRAP_SECONDS - WRAP_TURNS_TO)
        go = _smooth(tau / 0.25)
        mid = (s0 + s1) * 0.5
        pat = math.sin(3.0 * math.pi * max(0.0, (tau - 0.25) / 0.75)) ** 2 * 0.035
        return {"A": (0.35 * go, s1 + gap + (mid - s1 - gap) * go, pat),
                "B": (-WRAP_HOLD * go, s1 - gap + (mid - gap - s1 + gap) * go, 0.0)}, ""
    turns = (t - WRAP_TURNS_FROM) / (WRAP_TURNS_TO - WRAP_TURNS_FROM) * WRAP_TURNS
    turn = min(int(turns), WRAP_TURNS - 1)
    p = turns - turn
    share = s0 + (s1 - s0) * turns / WRAP_TURNS
    if p < 0.5:
        a = math.pi * 2.0 * p
    elif p < 0.62:
        a = math.pi + (WRAP_HOLD - math.pi) * _between(p, (0.5, 0.62))
    elif p < 0.88:
        a = WRAP_HOLD
    else:
        a = WRAP_HOLD * (1.0 - _between(p, (0.88, 1.0)))
    b_from = -WRAP_HOLD if turn == 0 else 0.0
    if p < 0.12:
        b = b_from + (-WRAP_HOLD - b_from) * _between(p, (0.0, 0.12))
    elif p < 0.38:
        b = -WRAP_HOLD
    elif p < 0.5:
        b = -WRAP_HOLD + (WRAP_HOLD - math.pi) * _between(p, (0.38, 0.5))
    else:
        b = math.pi * 2.0 * p - math.pi * 2.0
    return {"A": (a, share + gap, 0.0), "B": (b, share - gap, 0.0)}, ("A" if p < 0.5 else "B")


def _wrap_hands(rig, order, basis, posed, f, t):
    """Both hands where `_wrap_plan` puts them at `t`; returns (posed, worst miss)."""
    knee = posed[f"LegLower.{f.hurt}"].translation.copy()
    ankle = posed[f"Foot.{f.hurt}"].translation.copy()
    along = (ankle - knee).normalized()
    length = (ankle - knee).length
    to_chest = posed["Chest"].translation - knee
    u = (to_chest - along * to_chest.dot(along)).normalized()
    v = along.cross(u).normalized()
    if v.dot(f.side_up) < 0.0:
        v = -v
    plan, _ = _wrap_plan(t)
    worst = 0.0
    bones = rig.data.bones
    for key, side in (("A", f.hurt), ("B", f.sound)):
        angle, share, out = plan[key]
        radial = u * math.cos(angle) + v * math.sin(angle)
        tangent = (-u * math.sin(angle) + v * math.cos(angle)) * (1.0 if key == "A" else -1.0)
        wrist = knee + along * (length * share) + radial * (WRAP_LEG_RADIUS + WRAP_WRIST_OUT + out)
        # The fingers toward the shin, the palm toward where the roll goes.
        rest = bones[f"Hand.{side}"].matrix_local.to_3x3()
        hand = _aimed(rest, -radial, rest.col[0], tangent)
        shoulder = posed[f"ArmUpper.{side}"].translation
        outward = f.side_up if key == "A" else -f.side_up
        pole = shoulder + outward * 0.3 + f.feet * 0.15 - f.belly * 0.1
        posed, miss = arm_ik(rig, order, basis, posed, side, wrist, hand, pole, floor=0.04, untwist=0.5)
        worst = max(worst, miss)
    return posed, worst


def prone_bandage(rig, clip):
    """JUG-054/056: `clip` (BANDAGE_CLIPS) from prone_idle, as described above. The prone body is
    not symmetric (a shoulder ahead), so the right leg's curls only as much more as the hands need
    to reach their points (BANDAGE_REACH, in steps of BANDAGE_EXTRA_STEP up to BANDAGE_EXTRA_MAX);
    the left is its mirror."""
    order = [b.name for b in rig.data.bones]
    hurt = "L" if clip.endswith("left") else "R"
    if hurt == "L":
        if "prone_bandage_right" not in bpy.data.actions:
            prone_bandage(rig, "prone_bandage_right")
        mirror_clip(rig, "prone_bandage_right", clip)
        return {"mirror_of": "prone_bandage_right", "rest_asymmetry": round(_rest_asymmetry(rig), 4)}
    base_basis, base = _sample_pose(rig, bpy.data.actions["prone_idle"], 1)
    floor = _body_lowest(rig, base_basis)
    frames = int(round(WRAP_SECONDS * FPS))
    probes = [k * WRAP_SECONDS / 48.0 for k in range(49)]
    extra = 0.0
    while True:
        still, still_posed, f, lift = _bandage_body(rig, order, base_basis, base, floor, hurt, extra)
        worst = max(_wrap_hands(rig, order, dict(still), still_posed, f, t)[1] for t in probes)
        if worst <= BANDAGE_REACH or extra >= BANDAGE_EXTRA_MAX:
            break
        extra += BANDAGE_EXTRA_STEP
    keys, report = {}, {"hand_miss": 0.0, "extra_curl": extra, "lift": round(lift, 3), "floor": round(floor, 3),
                        "look_miss_deg": round(_look_miss(rig, still_posed, f), 1)}
    for frame in range(frames + 1):
        basis = {name: matrix.copy() for name, matrix in still.items()}
        posed, miss = _wrap_hands(rig, order, basis, still_posed, f, frame / FPS)
        report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        keys[frame + 1] = basis
    _write_action(rig, order, clip, keys)
    return report


def _turn_onto_side(rig, order, base_basis, base, target, floor, w, follow):
    """The pose `base` turned toward the bandage pose `target` (armature) by `w` (0-1): the body
    blended and kept over the ground; the rifle from the hands (as in `base`) to its place on the
    ground (SETTLE_RIFLE, over a little arc); the hands in `follow` with it, the others as in
    `base`, and then to their bandage places (SETTLE_HANDS). Returns (basis, posed, miss)."""
    if w <= 0.0:
        return {n: m.copy() for n, m in base_basis.items()}, {n: m.copy() for n, m in base.items()}, 0.0
    basis, posed = _blend_pose(rig, order, base, target, w)
    lift = floor - _body_lowest(rig, basis)
    if lift > 0.0:
        hips = posed["Hips"].copy()
        hips.translation.z += lift
        posed = _set_posed(rig, order, basis, posed, "Hips", hips)
    r, h = _between(w, SETTLE_RIFLE), _between(w, SETTLE_HANDS)
    start, end = base["Weapon"], target["Weapon"]
    qa, qb = start.to_quaternion(), end.to_quaternion()
    if qa.dot(qb) < 0.0:
        qb = -qb
    place = start.translation.lerp(end.translation, r) + Vector((0.0, 0.0, SETTLE_RIFLE_ARC * math.sin(math.pi * r)))
    weapon = _pose_matrix(qa.slerp(qb, r).to_matrix(), place)
    posed = _set_posed(rig, order, basis, posed, "Weapon", weapon)
    worst = 0.0
    for side in "RL":
        hand = base[f"Hand.{side}"]
        source = weapon @ (start.inverted() @ hand) if side in follow else hand
        goal = target[f"Hand.{side}"]
        sa, sb = source.to_quaternion(), goal.to_quaternion()
        if sa.dot(sb) < 0.0:
            sb = -sb
        wrist = source.translation.lerp(goal.translation, h)
        pole = base[f"ArmLower.{side}"].translation.lerp(target[f"ArmLower.{side}"].translation, w)
        posed, miss = arm_ik(rig, order, basis, posed, side, wrist, sa.slerp(sb, h).to_matrix(), pole,
                             floor=0.04, untwist=0.5)
        worst = max(worst, miss)
    return basis, posed, worst


def bandage_transition(rig, clip):
    """JUG-056: `clip` (SETTLE_CLIPS or DOWN_CLIPS) into the first key of its prone_bandage (as
    described above); the left, the right mirrored."""
    order = [b.name for b in rig.data.bones]
    hurt = "L" if clip.endswith("left") else "R"
    if hurt == "L":
        source = clip[:-len("left")] + "right"
        if source not in bpy.data.actions:
            bandage_transition(rig, source)
        mirror_clip(rig, source, clip)
        return {"mirror_of": source}
    if "prone_bandage_right" not in bpy.data.actions:
        prone_bandage(rig, "prone_bandage_right")
    _, target = _sample_pose(rig, bpy.data.actions["prone_bandage_right"], 1)
    idle_basis, idle = _sample_pose(rig, bpy.data.actions["prone_idle"], 1)
    floor = _body_lowest(rig, idle_basis)
    down = clip in DOWN_CLIPS
    frames = DOWN_FRAMES if down else SETTLE_FRAMES
    keys, report = {}, {"hand_miss": 0.0, "frames": frames}
    for frame in range(1, frames + 1):
        t = (frame - 1) / (frames - 1)
        if down:
            base_basis, base = _sample_pose(rig, bpy.data.actions["prone_transition"], min(frame, DOWN_FRAMES_PRONE))
            w, follow = _between(t, (DOWN_TURN_FROM, 1.0)), ("R",)
        else:
            base_basis, base = idle_basis, idle
            w, follow = _smooth(t), ("R", "L")
        basis, posed, miss = _turn_onto_side(rig, order, base_basis, base, target, floor, w, follow)
        if frame == frames:
            # The last key is the bandage's first, whole (no seam into prone_bandage).
            basis, _ = _sample_pose(rig, bpy.data.actions["prone_bandage_right"], 1)
            miss = 0.0
        report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        keys[frame] = basis
    _write_action(rig, order, clip, keys)
    return report


def self_aid_clip(rig, clip):
    """JUG-054/056: any of SELF_AID_CLIPS."""
    return prone_bandage(rig, clip) if clip in BANDAGE_CLIPS else bandage_transition(rig, clip)


def _mirror_name(name, bones=None):
    """The bone on the other side (Hand.L ↔ Hand.R); the bone itself if it has none (helpers
    like Reload.L, or `bones` lacks the pair)."""
    if not name.endswith((".L", ".R")):
        return name
    other = name[:-2] + (".R" if name.endswith(".L") else ".L")
    return other if bones is None or other in bones else name


def _rest_asymmetry(rig):
    """Largest gap (m) between each body bone's rest head (MAP; not the rifle's) and its mirror's
    mirrored across x: how symmetric the skeleton is (the bone axes follow each side's roll
    convention, so they are not compared)."""
    worst = 0.0
    for bone in rig.data.bones:
        if bone.name not in MAP:
            continue
        other = rig.data.bones[_mirror_name(bone.name, rig.data.bones)].head_local
        worst = max(worst, (bone.head_local - Vector((-other.x, other.y, other.z))).length)
    return worst


def mirror_clip(rig, source, target):
    """`target` as `source` mirrored across x (left and right swapped), key by key: every bone takes
    the mirrored armature pose of its mirror bone."""
    order = [b.name for b in rig.data.bones]
    mirror = Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0))
    action = bpy.data.actions[source]
    keys = {}
    first, last = (int(f) for f in action.frame_range)
    for frame in range(first, last + 1):
        _, posed = _sample_pose(rig, action, frame)
        flipped = {name: mirror @ posed[_mirror_name(name, posed)] @ mirror for name in order}
        basis, out = {}, {}
        for name in order:
            basis[name] = _frame_rest(rig, out, name).inverted() @ flipped[name]
            out[name] = flipped[name]
        keys[frame] = basis
    _write_action(rig, order, target, keys)


# Close views of the wounded knee in --preview-bandage (eye from the knee).
CLOSE_VIEWS = {"close_belly": (Vector((-2.5, -0.6, 1.2)), None), "close_top": (Vector((0.0, 0.01, 3.0)), None),
               "close_back": (Vector((2.5, 0.4, 1.2)), None)}
# Frames rendered by --preview-bandage (clip: frames).
PREVIEW_FRAMES = {"prone_idle": (1,), "prone_bandage_right": (1, 15, 21, 27, 100, 180),
                  "prone_bandage_left": (21,), "prone_to_bandage_right": (1, 10, 20, 29),
                  "stand_to_bandage_right": (1, 9, 17, 25, 33, 41, 49, 57)}


# --- JUG-065 (D249): vaulting a low obstacle ----------------------------------------------------------
# `vault` (new, VAULT_KEYS over Locomotion.VAULT_SECONDS): a side vault after dibujos/salto-de-obstaculos.png.
# The clip stays in place: the game moves the body from VAULT_BEFORE m before the obstacle's centre
# line to VAULT_AFTER m past it at a steady pace, so in the clip the obstacle (VAULT_HEIGHT high,
# VAULT_DEPTH deep, its top across x) comes from ahead (-y) to behind at that pace (_vault_wall).
# After the photos dibujos/persona-saltando.png and soldado-saltando.png (polished at the user's
# request): the left foot pushes off and the left hand lands on the top (the palm as on the ground in
# prone_idle) while the right knee comes up with the foot tucked under; the left heel kicks back,
# then the left leg sweeps through and joins the right one; the hips go over low with both legs
# together, stretched out to the right with the knees bent up, the torso upright (leaning sideways
# over the planted arm, not forward) and the head up looking ahead; the right foot lands first, the
# left after it. The rifle stays in the
# right hand as in `sprint`, raised to level while crossing. The hips go up only as much as the legs,
# the hips and the rifle need to clear the top (VAULT_CLEAR) and the arm reaches the hand: the
# torso leans by what that asks (a search per key), not by a fixed curve. The game adds the height
# difference of a real obstacle (h - VAULT_HEIGHT) to the model at VAULT_BUMP.
VAULT_KEYS = 20
VAULT_HEIGHT = 0.9
VAULT_DEPTH = 0.3
VAULT_BEFORE = 1.1
VAULT_AFTER = 0.9
# Mesh around each joint (m): the joints stay this much over the top while over it.
VAULT_CLEAR = {"LegLower.L": 0.08, "LegLower.R": 0.08, "Foot.L": 0.07, "Foot.R": 0.07, "Hips": 0.16}
VAULT_TOE_CLEAR = 0.04
# How far past the faces (y) the clearance counts: the mesh around the joints.
VAULT_SPAN = 0.06
ANKLE_HEIGHT = 0.14
# Hips height over the clip (t, z) before clearance: low over the top, as in the photos (the
# clearance search lifts them only as much as the legs need).
VAULT_HIPS = ((0.0, 0.875), (0.16, 0.85), (0.32, 0.98), (0.52, 1.04), (0.68, 1.0), (0.8, 0.86), (0.9, 0.8), (1.0, 0.875))
# Hips yaw (degrees, + to the left): the hips turn right so the legs, together and stretched out,
# pass to the right side over the top (dibujos/persona-saltando.png); the chest and head stay to
# the front.
VAULT_YAW = ((0.0, 0.0), (0.16, 0.0), (0.36, -65.0), (0.62, -65.0), (0.8, -15.0), (1.0, 0.0))
# Torso roll toward the planted hand (degrees, + left) and least forward pitch (the search adds
# more). Upright while crossing, a little back (photos and sketch frames 3-4); forward only while
# reaching for the top.
VAULT_ROLL = ((0.0, 0.0), (0.18, 6.0), (0.46, 14.0), (0.62, 10.0), (0.8, 2.0), (1.0, 0.0))
VAULT_PITCH = ((0.0, 0.0), (0.16, 14.0), (0.32, 6.0), (0.5, -6.0), (0.66, -4.0), (0.84, 4.0), (1.0, 0.0))
VAULT_PITCH_MAX = 35.0
VAULT_ROLL_MAX = 40
# A degree of roll costs this much of a degree of pitch in the search: the body goes over the
# planted arm sideways before it bends forward.
VAULT_ROLL_COST = 0.6
# Share of the pitch the hips and the spine take (the chest takes all of it).
VAULT_HIPS_PITCH = 0.6
VAULT_SPINE_PITCH = 0.85
# The planted hand: on the top, this far left of the hips (x) and behind the line it lands on (y).
VAULT_HAND_X = 0.3
VAULT_HAND_UP = 0.035
VAULT_PLANT, VAULT_RELEASE = (0.2, 0.36), (0.6, 0.74)
# The left arm a little bent while planted: the shoulder at most this far from the wrist.
VAULT_ARM = 0.53
# Right hand and rifle: from the sprint carry (muzzle down) to level by the right hip while crossing.
VAULT_RIFLE_SPAN, VAULT_RIFLE_BACK = (0.0, 0.16), (0.74, 0.94)
VAULT_RIFLE_PITCH = 20.0
# VaultVolume.VAULT_MAX_HEIGHT.
VAULT_RIFLE_TOP = 1.2
VAULT_RIFLE_HAND = Vector((-0.32, -0.1, 0.1))
# At the end the arms and the rifle go to their place in `run` (low ready), where the clip blends.
VAULT_TO_RUN = (0.74, 1.0)
VAULT_ARMS = {"Clavicle.L", "Clavicle.R", "ArmUpper.L", "ArmLower.L", "Hand.L", "ArmUpper.R", "ArmLower.R",
              "Hand.R", "Weapon"}
# In the air the toes come up (degrees about the foot's cross axis; - up).
VAULT_TOES = -30.0


def _vault_wall(t):
    """Centre line (y) of the obstacle in the clip at `t` (0..1)."""
    return -VAULT_BEFORE + (VAULT_BEFORE + VAULT_AFTER) * t


def _curve(points, t):
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * _smooth((t - t0) / max(t1 - t0, 1e-6))
    return points[-1][1]


def _planted(x, y0, t0):
    """Ankle of a foot on the ground at (x, y0) at t0 (it goes back with the ground) and the knee
    pole ahead of the leg."""
    def place(t, hip):
        ankle = Vector((x, y0 + (VAULT_BEFORE + VAULT_AFTER) * (t - t0), ANKLE_HEIGHT))
        return ankle, (ankle + hip) * 0.5 + Vector((0.0, -0.5, 0.0))
    return place


def _tucked(offset, pole):
    """Ankle and knee pole of a leg folded under the hips: `offset` and `pole` from the hip joint
    turned with the hips' yaw."""
    def place(t, hips):
        turn = Matrix.Rotation(math.radians(_curve(VAULT_YAW, t)), 3, "Z")
        return hips + turn @ offset, hips + turn @ pole
    return place


def _fixed(ankle):
    return lambda t, hips: Vector(ankle)


# Per leg: (t, ankle place) keys; between two keys the ankle goes from one place to the other.
# Offsets are from the hip joint in the hips' turned frame (-y ahead of the hips, -x to their right).
# The left foot pushes off; the right leg swings up ahead, almost straight; the left one joins it
# and both go over the top together, stretched out to the right with the knees bent up (photo);
# the right foot comes down first on the far side (sketch frame 4), then the left.
VAULT_LEGS = {
    "L": ((0.0, _planted(0.1, -0.4, 0.0)), (0.24, _planted(0.1, -0.4, 0.0)),
          (0.36, _tucked(Vector((-0.05, 0.35, -0.25)), Vector((0.0, -0.5, -0.7)))),
          (0.43, _tucked(Vector((-0.28, 0.0, -0.1)), Vector((-0.45, -0.1, 0.4)))),
          (0.5, _tucked(Vector((-0.24, -0.66, 0.02)), Vector((-0.3, -0.3, 0.6)))),
          (0.62, _tucked(Vector((-0.24, -0.7, -0.04)), Vector((-0.3, -0.3, 0.6)))),
          (0.74, _tucked(Vector((-0.12, -0.4, -0.42)), Vector((-0.05, -0.6, 0.3)))),
          (0.88, _planted(0.12, -0.3, 0.88)), (1.0, _planted(0.12, -0.3, 0.88))),
    "R": ((0.0, _fixed((-0.093, 0.574, 0.417))),
          (0.16, _tucked(Vector((-0.05, -0.02, -0.42)), Vector((0.0, -0.6, 0.4)))),
          (0.32, _tucked(Vector((-0.12, -0.48, 0.06)), Vector((-0.2, -0.35, 0.6)))),
          (0.62, _tucked(Vector((-0.12, -0.72, -0.06)), Vector((-0.3, -0.3, 0.6)))),
          (0.8, _planted(-0.1, -0.35, 0.8)), (1.0, _planted(-0.1, -0.35, 0.8))),
}


def _vault_leg(side, t, hip):
    """(ankle, knee pole or None) of `side` at `t`, the hip joint at `hip`."""
    keys = VAULT_LEGS[side]
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            w = _smooth((t - t0) / max(t1 - t0, 1e-6))
            pa, pb = a(t, hip), b(t, hip)
            ankle_a = pa[0] if isinstance(pa, tuple) else pa
            ankle_b = pb[0] if isinstance(pb, tuple) else pb
            pole_a = pa[1] if isinstance(pa, tuple) else None
            pole_b = pb[1] if isinstance(pb, tuple) else None
            pole = pole_a.lerp(pole_b, w) if pole_a is not None and pole_b is not None else (pole_b if w > 0.5 else pole_a)
            return ankle_a.lerp(ankle_b, w), pole
    last = keys[-1][1](t, hip)
    return (last[0], last[1]) if isinstance(last, tuple) else (last, None)


def _leg_ik(rig, order, basis, posed, side, ankle, pole, ref, foot_rotation):
    """Two-bone IK of a leg: the hip joint stays, the knee bends toward `pole` (None: as in `ref`,
    the armature pose the thigh and shin rotations come from) and the ankle goes to `ankle` (as near
    as the leg reaches); the foot takes `foot_rotation`. Returns (posed, distance left)."""
    bones = rig.data.bones
    upper, lower, foot = f"LegUpper.{side}", f"LegLower.{side}", f"Foot.{side}"
    l1 = (bones[lower].head_local - bones[upper].head_local).length
    l2 = (bones[foot].head_local - bones[lower].head_local).length
    hip = posed[upper].translation.copy()
    reach = ankle - hip
    d = min(max(reach.length, abs(l1 - l2) + 1e-3), l1 + l2 - 1e-4)
    u = reach.normalized()
    a = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
    if pole is None:
        pole = ref[lower].translation - ref[upper].translation + hip
    v = pole - hip
    v = (v - u * v.dot(u)).normalized()
    knee = hip + u * a + v * math.sqrt(max(l1 * l1 - a * a, 0.0))
    end = hip + u * d
    thigh, shin = ref[upper].to_3x3(), ref[lower].to_3x3()
    thigh = thigh.col[1].rotation_difference(knee - hip).to_matrix() @ thigh
    posed = _set_posed(rig, order, basis, posed, upper, _pose_matrix(thigh, hip))
    knee = posed[lower].translation
    shin = shin.col[1].rotation_difference(end - knee).to_matrix() @ shin
    posed = _set_posed(rig, order, basis, posed, lower, _pose_matrix(shin, knee))
    posed = _set_posed(rig, order, basis, posed, foot, _pose_matrix(foot_rotation, posed[foot].translation))
    return posed, (posed[foot].translation - ankle).length


def _vault_low(rig, posed, t):
    """How far under the top (+) the lowest part over the obstacle goes at `t` (legs and hips;
    0 or less: clear)."""
    wall = _vault_wall(t)
    half = VAULT_DEPTH * 0.5 + VAULT_SPAN
    worst = -9.0
    for name, clear in VAULT_CLEAR.items():
        p = posed[name].translation
        if abs(p.y - wall) <= half:
            worst = max(worst, VAULT_HEIGHT + clear - p.z)
    for side in "LR":
        toe = posed[f"Foot.{side}"] @ Vector((0.0, rig.data.bones[f"Foot.{side}"].length, 0.0))
        if abs(toe.y - wall) <= VAULT_DEPTH * 0.5 + VAULT_TOE_CLEAR:
            worst = max(worst, VAULT_HEIGHT + VAULT_TOE_CLEAR - toe.z)
    return worst


def _vault_rifle_low(rig, posed, t):
    """How far under the top (+) the rifle goes while any of it is over the obstacle. The top is
    that of the highest obstacle vaulted (VAULT_RIFLE_TOP): the game raises the body for a higher
    one only while both feet are off the ground, and the rifle gets there before."""
    wall = _vault_wall(t)
    half = VAULT_DEPTH * 0.5 + 0.02
    front = _rifle_lowest(rig, posed, axis=1)
    back = -_rifle_lowest(rig, {name: Matrix.Diagonal((1.0, -1.0, 1.0, 1.0)) @ m for name, m in posed.items()}, axis=1)
    if back < wall - half or front > wall + half:
        return -9.0
    return VAULT_RIFLE_TOP + 0.03 - _rifle_lowest(rig, posed)


def vault_clip(rig):
    """JUG-065: the new action `vault` (see VAULT_KEYS)."""
    order = [b.name for b in rig.data.bones]
    bones = rig.data.bones
    sprint_basis, sprint = _sample_pose(rig, bpy.data.actions["sprint"], 1)
    run_basis, run = _sample_pose(rig, bpy.data.actions["run"], 1)
    _, idle = _sample_pose(rig, bpy.data.actions["idle"], 1)
    _, lying = _sample_pose(rig, bpy.data.actions["prone_idle"], 1)
    weapon_rest, hand_rest = bones["Weapon"].matrix_local, bones["Hand.R"].matrix_local
    report = {"hand_miss": 0.0, "leg_miss": 0.0, "lift": 0.0, "pitch_max": 0.0, "low": -9.0, "rifle_low": -9.0}

    def pose(t, lift, lean_extra):
        pitch_extra, roll_extra = lean_extra
        basis = {name: m.copy() for name, m in sprint_basis.items()}
        posed = dict(sprint)
        hips_z = _curve(VAULT_HIPS, t) + lift
        yaw, roll = _curve(VAULT_YAW, t), _curve(VAULT_ROLL, t) + roll_extra
        pitch = _curve(VAULT_PITCH, t) + pitch_extra
        turn = Matrix.Rotation(math.radians(yaw), 3, "Z")
        hips_rot = turn @ Matrix.Rotation(math.radians(roll * 0.5), 3, "Y") \
            @ Matrix.Rotation(math.radians(pitch * VAULT_HIPS_PITCH), 3, "X") @ sprint["Hips"].to_3x3()
        h = sprint["Hips"].translation
        posed = _set_posed(rig, order, basis, posed, "Hips", _pose_matrix(hips_rot, Vector((h.x, h.y, hips_z))))
        # The torso turns back to the front and leans over the planted hand.
        lean = Matrix.Rotation(math.radians(roll), 3, "Y") @ Matrix.Rotation(math.radians(pitch), 3, "X")
        half = Matrix.Rotation(math.radians(yaw * 0.5), 3, "Z") @ Matrix.Rotation(math.radians(roll * 0.6), 3, "Y") \
            @ Matrix.Rotation(math.radians(pitch * VAULT_SPINE_PITCH), 3, "X")
        posed = _set_rotation(rig, order, basis, posed, "Spine", half @ sprint["Spine"].to_3x3())
        posed = _set_rotation(rig, order, basis, posed, "Chest", lean @ sprint["Chest"].to_3x3())
        # The head stays up and looks ahead, a little down at where it lands (photos).
        look = Matrix.Rotation(math.radians(8.0 * _between(t, (0.2, 0.4)) * (1.0 - _between(t, (0.75, 0.95)))), 3, "X")
        posed = _set_rotation(rig, order, basis, posed, "Neck",
                              sprint["Neck"].to_quaternion().slerp((lean @ sprint["Neck"].to_3x3()).to_quaternion(), 0.25).to_matrix())
        posed = _set_rotation(rig, order, basis, posed, "Head", look @ sprint["Head"].to_3x3())
        # Legs.
        leg_miss = 0.0
        for side in "LR":
            hip = posed[f"LegUpper.{side}"].translation
            ankle, pole = _vault_leg(side, t, hip)
            on_ground = ankle.z <= ANKLE_HEIGHT + 0.03
            air = Matrix.Rotation(math.radians(0.0 if on_ground else VAULT_TOES), 3, "X")
            foot_rotation = turn @ air @ idle[f"Foot.{side}"].to_3x3() if not on_ground else idle[f"Foot.{side}"].to_3x3()
            posed, miss = _leg_ik(rig, order, basis, posed, side, ankle, pole, sprint, foot_rotation)
            leg_miss = max(leg_miss, miss if on_ground else 0.0)
        posed = _toes_up(rig, order, basis, posed)
        return basis, posed, leg_miss

    def plant_point(t):
        return Vector((VAULT_HAND_X, _vault_wall(t), VAULT_HEIGHT + VAULT_HAND_UP))

    def needs_lean(t):
        return _between(t, VAULT_PLANT) * (1.0 - _between(t, VAULT_RELEASE)) > 0.5

    def lean_for(t, lift):
        """Least extra (pitch, roll toward the hand) that brings the left shoulder within VAULT_ARM
        of the planted hand: forward while the hand is ahead, over it to the side once past it."""
        if not needs_lean(t):
            return (0.0, 0.0)
        target = plant_point(t)
        best, best_cost, nearest, nearest_gap = None, 9e9, (0.0, 0.0), 9e9
        for pitch in range(-20, int(VAULT_PITCH_MAX) + 1, 5):
            for roll in range(0, VAULT_ROLL_MAX + 1, 5):
                cost = abs(pitch) + VAULT_ROLL_COST * roll
                if cost >= best_cost:
                    continue
                _, posed, _ = pose(t, lift, (float(pitch), float(roll)))
                gap = (posed["ArmUpper.L"].translation - target).length - VAULT_ARM
                if gap <= 0.0:
                    best, best_cost = (float(pitch), float(roll)), cost
                elif gap < nearest_gap:
                    nearest, nearest_gap = (float(pitch), float(roll)), gap
        return best if best is not None else nearest

    # Pass 1: what each key needs (lift of the hips to clear the top); pass 2: smoothed over the keys.
    times = [key / (VAULT_KEYS - 1) for key in range(VAULT_KEYS)]
    needs = []
    step = 1.0 / (VAULT_KEYS - 1)
    for t in times:
        # Also a third of a key before and after: between keys the game interpolates the pose and a
        # sweeping leg dipped into the top there (VT-03 in Godot).
        lift = 0.0
        for sub in (t - step / 3.0, t, t + step / 3.0):
            if sub < 0.0 or sub > 1.0:
                continue
            for _ in range(6):
                _, posed, _ = pose(sub, lift, lean_for(sub, lift))
                low = _vault_low(rig, posed, sub)
                if low <= 0.0:
                    break
                lift += low
        needs.append(lift)
        if "--debug" in ARGS:
            _, dbg, _ = pose(t, lift, lean_for(t, lift))
            wall = _vault_wall(t)
            print("VKEY", round(t, 3), "need", round(lift, 3), "wall", round(wall, 2), {n: (round(dbg[n].translation.y, 2), round(dbg[n].translation.z, 2)) for n in ("Hips", "LegLower.L", "Foot.L", "LegLower.R", "Foot.R")})
    kernel = (1.0, 0.7, 0.3)
    lifts = [max(needs[j] * kernel[abs(i - j)] for j in range(VAULT_KEYS) if abs(i - j) < len(kernel))
             for i in range(VAULT_KEYS)]
    report["lift"] = round(max(lifts), 3)
    keys = {}
    for key, t in enumerate(times):
        extra = lean_for(t, lifts[key])
        basis, posed, leg_miss = pose(t, lifts[key], extra)
        report["pitch_max"] = max(report["pitch_max"], round(_curve(VAULT_PITCH, t) + extra[0], 1))
        report["roll_max"] = max(report.get("roll_max", 0.0), round(_curve(VAULT_ROLL, t) + extra[1], 1))
        report["leg_miss"] = round(max(report["leg_miss"], leg_miss), 4)
        # Right hand and rifle: the sprint carry, raised to level while crossing.
        carry = _between(t, VAULT_RIFLE_SPAN) * (1.0 - _between(t, VAULT_RIFLE_BACK))
        shoulder = posed["ArmUpper.R"].translation.copy()
        hang = shoulder + SPRINT_HANG
        level = posed["Hips"].translation + VAULT_RIFLE_HAND
        wrist = hang.lerp(level, carry)
        pitch = math.radians(SPRINT_PITCH + (VAULT_RIFLE_PITCH - SPRINT_PITCH) * carry)
        turn = Matrix.Rotation(math.radians(SPRINT_YAW), 3, "Z") @ Matrix.Rotation(pitch, 3, "X")
        held = posed
        for _ in range(4):
            held, _ = arm_ik(rig, order, basis, posed, "R", wrist, turn @ hand_rest.to_3x3(),
                             shoulder + Vector((-0.25, 0.35, -0.3)))
            hand = held["Hand.R"].translation
            held = _set_posed(rig, order, basis, held, "Weapon",
                              _pose_matrix(turn @ weapon_rest.to_3x3(),
                                           hand - turn @ (hand_rest.translation - weapon_rest.translation)))
            under = _vault_rifle_low(rig, held, t)
            if "--debug" in ARGS:
                print("VRIFLE", round(t, 3), "front", round(_rifle_lowest(rig, held, axis=1), 2), "low",
                      round(_rifle_lowest(rig, held), 2), "wall", round(_vault_wall(t), 2), "under", round(under, 3))
            if under <= 0.0:
                break
            wrist = wrist + Vector((0.0, 0.0, under + 0.01))
        posed = held
        # Left hand: from the sprint swing onto the top, and after it to the handguard as in `run`.
        reach, leave = _between(t, VAULT_PLANT), _between(t, VAULT_RELEASE)
        start, end = sprint["Hand.L"], run["Hand.L"]
        down = _pose_matrix(lying["Hand.L"].to_3x3(), plant_point(t))
        planted = _pose_matrix(start.to_quaternion().slerp(down.to_quaternion(), reach).to_matrix(),
                               start.translation.lerp(down.translation, reach))
        free = _pose_matrix(planted.to_quaternion().slerp(end.to_quaternion(), leave).to_matrix(),
                            planted.translation.lerp(end.translation, leave))
        left_shoulder = posed["ArmUpper.L"].translation
        posed, miss = arm_ik(rig, order, basis, posed, "L", free.translation, free.to_3x3(),
                             left_shoulder + Vector((0.35, 0.2, -0.1)), untwist=0.6)
        if needs_lean(t):
            report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        to_run = _between(t, VAULT_TO_RUN)
        if to_run > 0.0:
            basis, posed = _mix(rig, order, posed, run, basis, lambda name: to_run if name in VAULT_ARMS else None, run_basis)
        if "--debug" in ARGS:
            print("VHAND", round(t, 3), "lift", round(lifts[key], 3), "extra", extra, "miss", round(miss, 3),
                  "plant", needs_lean(t), "low", round(_vault_low(rig, posed, t), 3))
        report["low"] = round(max(report["low"], _vault_low(rig, posed, t)), 3)
        report["rifle_low"] = round(max(report["rifle_low"], _vault_rifle_low(rig, posed, t)), 3)
        keys[key + 1] = basis
    _write_action(rig, order, "vault", keys)
    return report


# --- JUG-067 (D251): after a blast knockdown ----------------------------------------------------------
# prone_empty: prone (the legs and body of prone_idle) without the rifle, the hands flat on the
# ground beside the head, the head bowed (stunned). knock_roll: from lying on the back (`lying`,
# moved so its hips are where prone has them) the body rolls over its left side onto the belly
# into prone_empty. prone_pickup: from prone_empty the right hand reaches the rifle on the ground
# ahead and to the right (PICKUP_REACH), takes it at PICKUP_GRAB and brings it into prone_idle;
# the left hand goes to the handguard. Armature: +X his left, -Y ahead, +Z up.
KNOCK_CLIPS = ("prone_empty", "knock_roll", "prone_pickup")
EMPTY_HANDS = {"R": Vector((-0.12, -0.24, 0.0)), "L": Vector((0.12, -0.26, 0.0))}
EMPTY_WRIST_Z = 0.05
EMPTY_POLES = {"R": Vector((-0.40, 0.10, 0.0)), "L": Vector((0.40, 0.10, 0.0))}
EMPTY_HEAD_BOW = 18.0
ROLL_FRAMES = 34
ROLL_HOLD = 6
ROLL_TURN = (0.18, 0.85)
ROLL_SHAPE = (0.12, 0.9)
# The right knee drawn up and the right arm thrown across while rolling (peak weight at mid-turn).
ROLL_KNEE = 55.0
ROLL_PIVOT_Z = 0.14
ROLL_SIDE_LIFT = 0.10
ROLL_LEGS = (0.6, 0.95)
ROLL_HAND_FLOOR = 0.07
ROLL_KNEE_FLOOR = 0.08
ROLL_FLOOR = 0.02
PICKUP_FRAMES = 30
PICKUP_REACH = Vector((-0.32, -0.42, 0.0))
PICKUP_REACH_Z = 0.07
PICKUP_TO_REACH = (0.05, 0.32)
PICKUP_GRAB = 0.40
PICKUP_TO_HOLD = (0.45, 0.85)
PICKUP_LEFT = (0.55, 0.92)
PICKUP_BODY = (0.35, 1.0)


def _basis_of(rig, order, posed):
    """Basis of every bone for the armature pose `posed`."""
    basis = {}
    for name in order:
        basis[name] = _frame_rest(rig, posed, name).inverted() @ posed[name]
    return basis


def _flat_hand(rig, side, forward):
    """Armature rotation of Hand.<side> flat on the ground (palm down), the fingers toward
    `forward` (on the ground plane)."""
    rest = rig.data.bones[f"Hand.{side}"].matrix_local.to_3x3()
    # At rest (arms out to the sides) the palm faces down: keep that side down.
    return _aimed(rest, forward.normalized(), rest.col[0], Vector((0.0, 0.0, -1.0)).cross(forward.normalized()))


def _empty_pose(rig, order, basis, posed):
    """prone_idle (basis, posed) without the rifle: hands flat by the head, the head bowed."""
    bones = rig.data.bones
    head = posed["Head"]
    bow = Matrix.Rotation(math.radians(EMPTY_HEAD_BOW), 3, "X")
    posed = _set_posed(rig, order, basis, posed, "Head", _rotate_about(head, head.translation, bow))
    worst = 0.0
    for side in "RL":
        shoulder = posed[f"ArmUpper.{side}"].translation
        wrist = shoulder + EMPTY_HANDS[side]
        wrist.z = EMPTY_WRIST_Z
        forward = Vector((0.2 if side == "L" else -0.2, -1.0, 0.0))
        posed, miss = arm_ik(rig, order, basis, posed, side, wrist, _flat_hand(rig, side, forward),
                             shoulder + EMPTY_POLES[side], floor=0.04, untwist=0.5)
        worst = max(worst, miss)
    # The rifle bone out of the way under the chest (the game rifle lies on the ground).
    chest = posed["Chest"].translation
    posed = _set_posed(rig, order, basis, posed, "Weapon", _pose_matrix(posed["Weapon"].to_3x3(), chest + Vector((0.0, 0.0, -0.05))))
    return posed, worst


def prone_empty(rig):
    order = [b.name for b in rig.data.bones]
    frames = int(bpy.data.actions["prone_idle"].frame_range[1])
    keys, report = {}, {"hand_miss": 0.0, "frames": frames}
    for frame in range(1, frames + 1):
        basis, posed = _sample_pose(rig, bpy.data.actions["prone_idle"], frame)
        posed, miss = _empty_pose(rig, order, basis, posed)
        report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        keys[frame] = _basis_of(rig, order, posed)
    _write_action(rig, order, "prone_empty", keys)
    return report


def _turned(posed, pivot, rotation):
    return {name: _rotate_about(m, pivot, rotation) for name, m in posed.items()}


def _keyed(t, keys):
    """Value at `t` of the piecewise smooth curve through `keys` [(t, Vector)]."""
    if t <= keys[0][0]:
        return keys[0][1].copy()
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            return a.lerp(b, _smooth((t - t0) / max(t1 - t0, 1e-6)))
    return keys[-1][1].copy()


def knock_roll(rig):
    """Lying on the back (arms on the ground by the hips) rolls over the left side onto the
    belly: built face up (`supine` frame: the pose before the turn) and turned about the body's
    axis. The left arm (underneath) goes over the head, the right one across the chest to push,
    the right knee comes up; the torso and legs blend into prone_empty seen from the back."""
    order = [b.name for b in rig.data.bones]
    if "prone_empty" not in bpy.data.actions:
        prone_empty(rig)
    _, lying = _sample_pose(rig, bpy.data.actions["lying"], 1)
    end_basis, end = _sample_pose(rig, bpy.data.actions["prone_empty"], 1)
    shift = end["Hips"].translation - lying["Hips"].translation
    shift.z = 0.0
    start = {n: Matrix.Translation(shift) @ m for n, m in lying.items()}
    axis_xy = Vector((end["Hips"].translation.x, end["Hips"].translation.y, 0.0))
    back = Matrix.Rotation(math.radians(-180.0), 3, "Y")
    end_pivot = axis_xy + Vector((0.0, 0.0, ROLL_PIVOT_Z))
    end_up = _turned(end, end_pivot, back)
    hips_y = start["Hips"].translation.y
    start_basis = _basis_of(rig, order, start)
    keys, report = {}, {"frames": ROLL_FRAMES, "hand_miss": 0.0, "low": 9.0}
    for frame in range(1, ROLL_FRAMES + 1):
        t = 0.0 if frame <= ROLL_HOLD else (frame - ROLL_HOLD) / (ROLL_FRAMES - ROLL_HOLD)
        shape = _between(t, ROLL_SHAPE)
        turn = _between(t, ROLL_TURN)
        # The legs keep their shape until the body is over (a leg spread to the side would point
        # up while on the side); the right one crosses over drawn up.
        legs = _between(t, ROLL_LEGS)
        basis, posed = _mix(rig, order, start, end_up, start_basis,
                            lambda name: legs if name.startswith(LEG_BONES) else shape)
        bump = _between(t, (0.05, 0.3)) * (1.0 - _between(t, (0.5, 0.8)))
        if bump > 0.01:
            thigh = posed["LegUpper.R"]
            posed = _set_posed(rig, order, basis, posed, "LegUpper.R",
                               _rotate_about(thigh, thigh.translation, Matrix.Rotation(math.radians(ROLL_KNEE * bump), 3, "X")))
            shin = posed["LegLower.R"]
            posed = _set_posed(rig, order, basis, posed, "LegLower.R",
                               _rotate_about(shin, shin.translation, Matrix.Rotation(math.radians(-ROLL_KNEE * 1.6 * bump), 3, "X")))
        # Arms, face up: by the hips on the ground; the left over the head, the right across the
        # chest; then to where prone_empty has them (seen from the back).
        # Face up (`lying` is standing turned half round and laid back), his left is -X.
        for side, sign in (("L", -1.0), ("R", 1.0)):
            shoulder = posed[f"ArmUpper.{side}"].translation
            by_hip = Vector((shoulder.x + 0.10 * sign, hips_y - 0.05, 0.06))
            if side == "L":
                mid = shoulder + Vector((0.08 * sign, -0.42, 0.02))
                path = [(0.0, by_hip), (0.12, by_hip), (0.38, mid), (0.72, mid), (0.95, end_up["Hand.L"].translation)]
            else:
                mid = posed["Chest"].translation + Vector((-0.22, -0.12, 0.20))
                path = [(0.0, by_hip), (0.18, by_hip), (0.45, mid), (0.68, mid), (0.95, end_up["Hand.R"].translation)]
            wrist = _keyed(t, path)
            flat = _flat_hand(rig, side, Vector((0.0, 1.0, 0.0)))
            q_end = end_up[f"Hand.{side}"].to_quaternion()
            q_flat = flat.to_quaternion()
            if q_flat.dot(q_end) < 0.0:
                q_end = -q_end
            rotation = q_flat.slerp(q_end, _between(t, (0.3, 0.95))).to_matrix()
            pole = shoulder + Vector((0.35 * sign, 0.15, 0.1))
            posed, miss = arm_ik(rig, order, basis, posed, side, wrist, rotation, pole, untwist=0.5)
            if t > 0.95:
                report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        # The turn, about the body's axis, which rises while the body is on its side (shoulder).
        pivot = axis_xy + Vector((0.0, 0.0, ROLL_PIVOT_Z + ROLL_SIDE_LIFT * math.sin(math.pi * turn)))
        # Over his left side: the front toward -X.
        posed = _turned(posed, pivot, Matrix.Rotation(math.radians(-180.0 * turn), 3, "Y"))
        # The turn about the moving pivot ends where prone_empty is.
        basis = _basis_of(rig, order, posed)
        # Turned, nothing goes into the ground: the hands and elbows on it (the right one pushes),
        # the knees bend up off it.
        if 0.0 < turn < 1.0:
            for side, sign in (("L", 1.0), ("R", -1.0)):
                hand = posed[f"Hand.{side}"]
                if hand.translation.z < ROLL_HAND_FLOOR or posed[f"ArmLower.{side}"].translation.z < ROLL_HAND_FLOOR:
                    wrist = hand.translation.copy()
                    wrist.z = max(wrist.z, ROLL_HAND_FLOOR)
                    elbow = posed[f"ArmLower.{side}"].translation
                    pole = Vector((elbow.x, elbow.y, max(elbow.z, 0.0) + 0.3))
                    posed, _ = arm_ik(rig, order, basis, posed, side, wrist, hand.to_3x3(), pole, floor=ROLL_HAND_FLOOR, untwist=0.5)
            for side in "LR":
                knee = posed[f"LegLower.{side}"].translation
                ankle = posed[f"Foot.{side}"].translation.copy()
                if knee.z < ROLL_KNEE_FLOOR or ankle.z < ROLL_KNEE_FLOOR:
                    ankle.z = max(ankle.z, ROLL_KNEE_FLOOR + 0.03)
                    pole = Vector((knee.x, knee.y, max(knee.z, 0.0) + 0.4))
                    posed, _ = _leg_ik(rig, order, basis, posed, side, ankle, pole, posed, posed[f"Foot.{side}"].to_3x3())
            basis = _basis_of(rig, order, posed)
        if frame == ROLL_FRAMES:
            basis = end_basis
        else:
            low = _body_lowest(rig, basis)
            report["low"] = round(min(report["low"], low), 3)
            if "--debug" in ARGS:
                joints = sorted((posed[n].translation.z, n) for n in order)[:3]
                print("KROLL", frame, round(t, 2), "low", round(low, 3), [(n, round(z, 2)) for z, n in joints])
        keys[frame] = basis
    _write_action(rig, order, "knock_roll", keys)
    return report


def prone_pickup(rig):
    order = [b.name for b in rig.data.bones]
    if "prone_empty" not in bpy.data.actions:
        prone_empty(rig)
    empty_basis, empty = _sample_pose(rig, bpy.data.actions["prone_empty"], 1)
    idle_basis, idle = _sample_pose(rig, bpy.data.actions["prone_idle"], 1)
    weapon_in_hand = idle["Hand.R"].inverted() @ idle["Weapon"]
    left_on_weapon = idle["Weapon"].inverted() @ idle["Hand.L"]
    reach = empty["ArmUpper.R"].translation + PICKUP_REACH
    reach.z = PICKUP_REACH_Z
    reach_rotation = _flat_hand(rig, "R", Vector((-0.6, -1.0, 0.0)))
    keys, report = {"hand_miss": 0.0, "frames": PICKUP_FRAMES, "grab_frame": 1 + PICKUP_GRAB * (PICKUP_FRAMES - 1)}, None
    report = keys
    keys = {}
    for frame in range(1, PICKUP_FRAMES + 1):
        t = (frame - 1) / (PICKUP_FRAMES - 1)
        basis, posed = _blend_pose(rig, order, empty, idle, _between(t, PICKUP_BODY))
        # Right hand: to the rifle, holds, then to the grip of prone_idle with the rifle.
        a, b = _between(t, PICKUP_TO_REACH), _between(t, PICKUP_TO_HOLD)
        start = empty["Hand.R"]
        at_reach = _pose_matrix(start.to_quaternion().slerp(reach_rotation.to_quaternion(), a).to_matrix(),
                                start.translation.lerp(reach, a) + Vector((0.0, 0.0, 0.08 * math.sin(math.pi * a))))
        goal = idle["Hand.R"]
        hand = _pose_matrix(at_reach.to_quaternion().slerp(goal.to_quaternion(), b).to_matrix(),
                            at_reach.translation.lerp(goal.translation, b) + Vector((0.0, 0.0, 0.06 * math.sin(math.pi * b))))
        pole = posed["ArmUpper.R"].translation + Vector((-0.35, 0.05, 0.0))
        posed, miss = arm_ik(rig, order, basis, posed, "R", hand.translation, hand.to_3x3(), pole, floor=0.04, untwist=0.5)
        report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        weapon = posed["Hand.R"] @ weapon_in_hand
        if t < PICKUP_GRAB:
            # Before the grab the rifle bone waits under the chest (the game rifle lies loose).
            weapon = _pose_matrix(empty["Weapon"].to_3x3(), empty["Weapon"].translation)
        posed = _set_posed(rig, order, basis, posed, "Weapon", weapon)
        # Left hand: from the ground to the handguard once the rifle is up.
        c = _between(t, PICKUP_LEFT)
        on_guard = posed["Weapon"] @ left_on_weapon
        ground = empty["Hand.L"]
        left = _pose_matrix(ground.to_quaternion().slerp(on_guard.to_quaternion(), c).to_matrix(),
                            ground.translation.lerp(on_guard.translation, c))
        posed, miss = arm_ik(rig, order, basis, posed, "L", left.translation, left.to_3x3(),
                             posed["ArmUpper.L"].translation + Vector((0.35, 0.05, 0.0)), floor=0.04, untwist=0.5)
        if t > PICKUP_LEFT[1]:
            report["hand_miss"] = round(max(report["hand_miss"], miss), 4)
        basis = _basis_of(rig, order, posed)
        if frame == PICKUP_FRAMES:
            basis = idle_basis
        keys[frame] = basis
    _write_action(rig, order, "prone_pickup", keys)
    return report


def knock_clip(rig, clip):
    return {"prone_empty": prone_empty, "knock_roll": knock_roll, "prone_pickup": prone_pickup}[clip](rig)


def preview_knock(side):
    """JUG-067: KNOCK_CLIPS built on source/soldier_<side>_lod.blend in memory (nothing saved) and
    rendered to logs/jug067/preview."""
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / "assets/characters/source" / f"soldier_{side}_lod.blend"))
    scene = bpy.context.scene
    scene.render.fps = FPS
    rig = bpy.data.objects["InfantryRig"]
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    out = ROOT / "logs/jug067/preview"
    out.mkdir(parents=True, exist_ok=True)
    (out.parent / ".gdignore").write_text("", encoding="utf-8")
    report = {clip: knock_clip(rig, clip) for clip in KNOCK_CLIPS}
    print("KNOCK", side, report)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = 400
    scene.render.resolution_y = 340
    bpy.ops.mesh.primitive_plane_add(size=8.0, location=(0.0, 0.0, 0.0))
    camera_data = bpy.data.cameras.new("PreviewCam")
    camera = bpy.data.objects.new("PreviewCam", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 2.6
    views = {"side": Vector((-4.0, 0.0, 0.4)), "front": Vector((0.0, -4.0, 0.6)), "top": Vector((0.01, 0.0, 4.0))}
    step = int(ARGS[ARGS.index("--step") + 1]) if "--step" in ARGS else 4
    for clip in KNOCK_CLIPS:
        if "--only" in ARGS and clip not in ARGS[ARGS.index("--only") + 1].split(","):
            continue
        _use(rig, bpy.data.actions[clip])
        last = int(bpy.data.actions[clip].frame_range[1])
        frames = sorted(set(list(range(1, last + 1, step)) + [last]))
        if clip == "prone_empty":
            frames = [1]
        for frame in frames:
            scene.frame_set(frame)
            look = Vector((0.0, -0.3, 0.3))
            for view, eye in views.items():
                camera.location = look + eye
                camera.rotation_euler = (look - camera.location).to_track_quat("-Z", "Y").to_euler()
                scene.render.filepath = str(out / f"{side}_{clip}_{frame:02d}_{view}.png")
                bpy.ops.render.render(write_still=True)
    (out / f"{side}.json").write_text(json.dumps(report, indent=2), encoding="utf-8")


def preview_vault(side):
    """JUG-065: `vault` built on source/soldier_<side>_lod.blend in memory (nothing saved) and
    rendered beside the obstacle to logs/jug065/preview."""
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / "assets/characters/source" / f"soldier_{side}_lod.blend"))
    scene = bpy.context.scene
    scene.render.fps = FPS
    rig = bpy.data.objects["InfantryRig"]
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    out = ROOT / "logs/jug065/preview"
    out.mkdir(parents=True, exist_ok=True)
    (out.parent / ".gdignore").write_text("", encoding="utf-8")
    report = vault_clip(rig)
    print("VAULT", side, report)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = 480
    scene.render.resolution_y = 420
    bpy.ops.mesh.primitive_plane_add(size=8.0, location=(0.0, 0.0, 0.0))
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    wall = bpy.context.active_object
    wall.scale = (3.0, VAULT_DEPTH, VAULT_HEIGHT)
    camera_data = bpy.data.cameras.new("PreviewCam")
    camera = bpy.data.objects.new("PreviewCam", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 2.8
    views = {"side": Vector((-4.0, 0.0, 0.0)), "front": Vector((-2.5, -3.0, 0.6)), "back": Vector((2.0, 3.0, 0.8))}
    _use(rig, bpy.data.actions["vault"])
    for frame in range(1, VAULT_KEYS + 1, int(ARGS[ARGS.index("--step") + 1]) if "--step" in ARGS else 2):
        scene.frame_set(frame)
        t = (frame - 1) / (VAULT_KEYS - 1)
        wall.location = (0.0, _vault_wall(t), VAULT_HEIGHT * 0.5)
        look = Vector((0.0, 0.0, 0.8))
        for view, eye in views.items():
            camera.location = look + eye
            camera.rotation_euler = (look - camera.location).to_track_quat("-Z", "Y").to_euler()
            scene.render.filepath = str(out / f"{side}_vault_{frame:02d}_{view}.png")
            bpy.ops.render.render(write_still=True)
    (out / f"{side}.json").write_text(json.dumps(report, indent=2), encoding="utf-8")


def preview_bandage(side):
    """JUG-054/056: the self-aid clips built on source/soldier_<side>_lod.blend in memory (nothing
    saved) and rendered to logs/jug056/preview (PREVIEW_FRAMES)."""
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / "assets/characters/source" / f"soldier_{side}_lod.blend"))
    scene = bpy.context.scene
    scene.render.fps = FPS
    rig = bpy.data.objects["InfantryRig"]
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    out = ROOT / "logs/jug056/preview"
    out.mkdir(parents=True, exist_ok=True)
    (out.parent / ".gdignore").write_text("", encoding="utf-8")
    reports = {clip: self_aid_clip(rig, clip) for clip in (CLIP_FILTER or SELF_AID_CLIPS)}
    print("BANDAGE", side, reports)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 480
    bpy.ops.mesh.primitive_plane_add(size=6.0, location=(0.0, 0.0, 0.0))
    camera_data = bpy.data.cameras.new("PreviewCam")
    camera = bpy.data.objects.new("PreviewCam", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 2.6
    views = {"top": (Vector((0.0, 0.3, 4.0)), Vector((0.0, 0.3, 0.0))),
             "side": (Vector((-3.5, 0.3, 0.4)), Vector((0.0, 0.3, 0.4))),
             "side2": (Vector((3.5, 0.3, 0.4)), Vector((0.0, 0.3, 0.4))),
             "feet": (Vector((0.0, 3.5, 0.9)), Vector((0.0, 0.3, 0.2)))}
    for clip, frames in PREVIEW_FRAMES.items():
        if clip not in bpy.data.actions:
            continue
        _use(rig, bpy.data.actions[clip])
        for frame in frames:
            scene.frame_set(frame)
            centre = rig.matrix_world @ rig.pose.bones["Spine"].head
            centre.z = 0.0
            knee = rig.matrix_world @ rig.pose.bones["LegLower.R" if "right" in clip else "LegLower.L"].head
            for view, (eye, look) in list(views.items()) + list(CLOSE_VIEWS.items()):
                if view.startswith("close"):
                    if "bandage" not in clip:
                        continue
                    eye, look = eye + knee, knee.copy()
                    camera_data.ortho_scale = 1.0
                else:
                    eye, look = eye + centre - Vector((0.0, 0.3, 0.0)), look + centre - Vector((0.0, 0.3, 0.0))
                    camera_data.ortho_scale = 2.6
                camera.location = eye
                direction = look - eye
                camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
                scene.render.filepath = str(out / f"{side}_{clip}_{frame:03d}_{view}.png")
                bpy.ops.render.render(write_still=True)
    (out / f"{side}.json").write_text(json.dumps(reports, indent=2), encoding="utf-8")


def retarget(rig, source, name, base_clip):
    """Laboratory: the source on its own (all mapped bones) as the new action mocap_<name>."""
    prep = prepare(rig, source)
    count = len(prep["frames"])
    action = bake(rig, prep, bpy.data.actions[base_clip], set(MAP), count + 1 if prep["loop"] else count,
                  f"mocap_{name}")
    track = rig.animation_data.nla_tracks.new()
    track.name = action.name
    strip = track.strips.new(action.name, 1, action)
    strip.name = action.name
    track.mute = True
    return {"frames": count, "ratio": round(prep["ratio"], 3)}


def _fcurves(action):
    if hasattr(action, "fcurves") and len(action.fcurves):
        return list(action.fcurves)
    curves = []
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                curves.extend(bag.fcurves)
    return curves


def read_source(name):
    kind, path = CLIPS[name][:2]
    source = read_fbx(path) if kind == "fbx" else read_cmu(*path, take=CLIPS[name][3] if len(CLIPS[name]) > 3 else None)
    source["flight"] = name in FLIGHT
    source["stride"] = name in STRIDES
    return source


def _replace(rig, clip, action):
    """`action` takes the place (NLA track and name) of the action `clip`."""
    old = bpy.data.actions[clip]
    track = next(t for t in rig.animation_data.nla_tracks if any(s.action == old for s in t.strips))
    track_name, strip_name, mute = track.name, track.strips[0].name, track.mute
    rig.animation_data.nla_tracks.remove(track)
    bpy.data.actions.remove(old)
    action.name = clip
    track = rig.animation_data.nla_tracks.new()
    track.name = track_name
    strip = track.strips.new(strip_name, 1, action)
    strip.name = strip_name
    track.mute = mute


def restore_to(blend, clips):
    """The clips of `blend` (saved in place) back from its copy in BACKUP."""
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    rig = bpy.data.objects["InfantryRig"]
    before = set(bpy.data.actions)
    with bpy.data.libraries.load(str(BACKUP / blend.name), link=False) as (source, target):
        target.actions = list(clips)
    loaded = {a.name.rsplit(".", 1)[0]: a for a in bpy.data.actions if a not in before}
    for clip in clips:
        _replace(rig, clip, loaded[clip])
        print("RESTORE", blend.name, clip)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    return rig


def export_game(rig, side):
    """assets/characters/soldier_<side>.glb from the open file, as optimize_soldier_meshes.py."""
    scene = bpy.context.scene
    rifles = [ob for ob in scene.objects if ob.type == "MESH" and
              any(g.name in ("Weapon", "Magazine") for g in ob.vertex_groups)]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in scene.objects:
        if ob not in rifles and ob.type in ("ARMATURE", "MESH"):
            ob.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(ROOT / "assets/characters" / f"soldier_{side}.glb"),
        export_format="GLB", use_selection=True, export_apply=False, export_animations=True,
        export_nla_strips=True, export_def_bones=True, export_materials="EXPORT", export_yup=True)


def apply_to(blend, clips):
    """Replaces the clips of `blend` (saved in place) and returns what was done."""
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    bpy.context.scene.render.fps = FPS
    rig = bpy.data.objects["InfantryRig"]
    active = rig.animation_data.action.name if rig.animation_data.action else None
    preps, report = {}, {}
    # JUG-030: each source pose read when its clip comes, after that source was itself rebuilt
    # (walk_low comes before run): the old walk_low had another chest.
    weapons = {}
    for clip in clips:
        if clip == "prone_transition":
            report[clip] = ground_transition(rig, clip)
            print("PRONE", blend.name, clip, report[clip])
            report["prone_dive"] = prone_dive(rig)
            print("PRONE", blend.name, "prone_dive", report["prone_dive"])
            continue
        if clip in KNOCK_CLIPS:
            report[clip] = knock_clip(rig, clip)
            print("KNOCK", blend.name, clip, report[clip])
            continue
        if clip == "vault":
            report[clip] = vault_clip(rig)
            print("VAULT", blend.name, clip, report[clip])
            continue
        if clip in SELF_AID_CLIPS:
            report[clip] = self_aid_clip(rig, clip)
            print("BANDAGE", blend.name, clip, report[clip])
            continue
        if clip in PRONE_CLIPS:
            report[clip] = {"upper": prone_upper(rig, clip), "legs": prone_legs(rig, clip)}
            print("PRONE", blend.name, clip, report[clip])
            continue
        capture, mask, hold = APPLY[clip][:3]
        period = int(bpy.data.actions[APPLY[clip][3]].frame_range[1]) if len(APPLY[clip]) > 3 else None
        if capture not in preps:
            preps[capture] = prepare(rig, read_source(capture))
        old = bpy.data.actions.get(clip)
        base = bpy.data.actions[NEW_CLIPS[clip]] if clip in REBASE else old or bpy.data.actions[NEW_CLIPS[clip]]
        length = int(base.frame_range[1])
        if clip in WEAPON_FROM:
            weapons[clip] = weapon_of(rig, WEAPON_FROM[clip])
        if clip == "sprint":
            fix = SprintCarry()
        elif clip in GRIPS or clip in weapons:
            fix = RifleHold(GRIPS.get(clip, ""), weapons.get(clip), BUTT_SHIFT.get(clip), clip in WEAPON_IN_CHEST,
                            BUTT_AT_SHOULDER.get(clip), ELBOW_POLES.get(clip), WEAPON_YAW.get(clip, 0.0),
                            LEFT_GRIP_BACK.get(clip, 0.0), TORSO_YAW.get(clip, 0.0))
        elif capture in KEEP_PLACE:
            fix = HighKneel(rig, base)
        else:
            fix = None
        if clip in SHOULDER_CLIPS:
            fix = Shoulder("LR", fix)
        action = bake(rig, preps[capture], base, mask, length, f"{clip}__mocap", hold, period, fix,
                      capture in KEEP_PLACE or capture in PLACE_ONLY)
        if old is not None:
            _replace(rig, clip, action)
        else:
            # A new clip: its own muted NLA track, as every game clip (the GLB exports the strips).
            action.name = clip
            track = rig.animation_data.nla_tracks.new()
            track.name = clip
            strip = track.strips.new(clip, 1, action)
            strip.name = clip
            track.mute = True
        report[clip] = {"capture": capture, "bones": "body" if mask == BODY else "legs", "hold": hold,
                        "frames": length, "ratio": round(preps[capture]["ratio"], 3)}
        if fix is not None:
            report[clip]["hand_miss"] = round(fix.miss, 4)
        print("APPLY", blend.name, clip, report[clip])
    if active is not None:
        _use(rig, bpy.data.actions.get(active))
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    return rig, report


def apply(side):
    """D207: the captures into the game clips of both sources of `side` (backed up first) and the
    game GLB exported from the optimized one like optimize_soldier_meshes.py does."""
    source = ROOT / "assets/characters/source"
    BACKUP.mkdir(parents=True, exist_ok=True)
    for path in (source / f"soldier_{side}.blend", source / f"soldier_{side}_lod.blend",
                 ROOT / "assets/characters" / f"soldier_{side}.glb"):
        copy = BACKUP / path.name
        if not copy.exists():
            shutil.copy2(path, copy)
    clips = CLIP_FILTER or list(APPLY) + list(PRONE_CLIPS)
    apply_to(source / f"soldier_{side}.blend", clips)
    rig, report = apply_to(source / f"soldier_{side}_lod.blend", clips)
    export_game(rig, side)
    (ROOT / "logs/jug026").mkdir(parents=True, exist_ok=True)
    (ROOT / "logs/jug026" / f"apply_{side}.json").write_text(json.dumps(report, indent=2), encoding="utf-8")


def build(side):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / "assets/characters/source" / f"soldier_{side}_lod.blend"))
    scene = bpy.context.scene
    scene.render.fps = FPS
    rig = bpy.data.objects["InfantryRig"]
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    report = {}
    for name in CLIP_FILTER or list(CLIPS):
        report[name] = retarget(rig, read_source(name), name, CLIPS[name][2])
        print("RETARGET", side, name, report[name])
    # Export like the game, rifles out.
    meshes = [ob for ob in scene.objects if ob.type == "MESH" and
              not any(g.name in ("Weapon", "Magazine") for g in ob.vertex_groups)]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in meshes + [rig]:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = rig
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"soldier_{side}_mocap.glb"),
        export_format="GLB", use_selection=True, export_apply=False, export_animations=True,
        export_nla_strips=True, export_def_bones=True, export_materials="EXPORT", export_yup=True)
    (ROOT / "logs/jug026").mkdir(parents=True, exist_ok=True)
    (ROOT / "logs/jug026" / f"retarget_{side}.json").write_text(json.dumps(report, indent=2), encoding="utf-8")


if "--analyze" in ARGS:
    index = ARGS.index("--analyze")
    analyze(Path(ARGS[index + 1]), Path(ARGS[index + 2]),
            int(ARGS[index + 3]) if len(ARGS) > index + 3 and ARGS[index + 3].isdigit() else 60)
elif "--restore" in ARGS:
    restored = ARGS[ARGS.index("--restore") + 1].split(",")
    for side in SIDES:
        restore_to(ROOT / "assets/characters/source" / f"soldier_{side}.blend", restored)
        export_game(restore_to(ROOT / "assets/characters/source" / f"soldier_{side}_lod.blend", restored), side)
elif "--preview-vault" in ARGS:
    for side in SIDES:
        preview_vault(side)
elif "--preview-knock" in ARGS:
    for side in SIDES:
        preview_knock(side)
elif "--preview-bandage" in ARGS:
    for side in SIDES:
        preview_bandage(side)
elif "--apply" in ARGS:
    for side in SIDES:
        apply(side)
else:
    for side in SIDES:
        build(side)
