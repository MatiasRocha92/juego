"""Build original, low-detail RTS infantry in Blender 5.2.

Run with blender --background --factory-startup --python tools/build_soldiers.py.
The source images supplied by the user are visual references only. No geometry,
textures or animations are copied from them.

ART-002 (D107): 20-bone skeleton (chest, neck, clavicles, hands and feet) and the
casualty and rescue actions. Poses are written as rotations about the armature axes
(X: right, -Y: front, Z: up), relative to the parent bone; see local_rotation().

D113: every coordinate, rotation and offset written here uses that frame, with +X on
the soldier's right. Blender's character faces -Y, so his right is at -X there: the
helpers (to_blender, local_rotation, local_offset, place_weapon_world) mirror the
written values. Until D113 they were used as written and the soldier came out
left-handed (rifle in the left shoulder, ".R" bones on his left).

ART-010 (D146): by default the bodies are the imported models of tools/imported_soldier.py
(VDV for red, Azov for blue): the rig is built on their joints and the actions are the same.
With `-- --procedural` the original low-detail bodies are built instead.
"""

import bpy
import math
import random
import sys
from pathlib import Path
from mathutils import Euler, Matrix, Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import imported_soldier
import imported_weapon

ROOT = Path(__file__).resolve().parents[1]
PROCEDURAL = "--procedural" in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
OUT = ROOT / "assets" / "characters"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = OUT / "source"
SOURCE.mkdir(parents=True, exist_ok=True)
FPS = 24
## Lowest vertex allowed below the ground in a grounded key pose (ART2-02), metres.
GROUND_TOLERANCE = 0.02
REST_Q = {}
## ART-010: bone → (parent's correction, own correction), armature-space turns that take an
## imported limb's rest direction to the procedural one, so the written poses point every
## limb as they did on the procedural rig (see local_rotation()). Empty for that rig.
CHAIN_FIX = {}
MESHES = []
## Rifle pieces (D111): skinned to `Weapon` for the previews, exported apart.
RIFLE = []
## Elbow and hand centre per side in the rest (aiming) pose: the left hand on the
## handguard, the right on the pistol grip (D108).
ARM_JOINTS = {
    "L": ((-0.33,-0.28,1.20), (-0.075,-0.70,1.16)),
    "R": ((0.37,-0.12,1.15), (0.075,-0.44,1.10)),
}
## Actions whose hands are kept on the rifle by IK, baked into the keys (D108): action →
## [(frame, influence)], interpolated linearly. Missing actions keep their FK arms.
GRIP_INFLUENCE = {
    "idle": [(1,1)], "walk": [(1,1)], "walk_back": [(1,1)], "run": [(1,1)],
    "wounded_walk": [(1,1)], "aim": [(1,1)], "fire": [(1,1)], "crouch_transition": [(1,1)],
    "crouch_idle": [(1,1)], "crouch_aim": [(1,1)], "crouch_fire": [(1,1)],
    "down": [(1,1),(4,0)], "pickup": [(1,0),(8,1),(46,1)],
    "cpr": [(1,1)], "sling": [(1,1),(13,1),(17,0)], "walk_aim": [(1,1)],
    "prone_transition": [(1,1)], "prone_idle": [(1,1)], "prone_aim": [(1,1)], "prone_fire": [(1,1)],
    "idle_high": [(1,1)], "crouch_idle_high": [(1,1)], "raise_low": [(1,1)], "raise_high": [(1,1)],
    "crouch_raise_low": [(1,1)], "crouch_raise_high": [(1,1)], "crouch_transition_aim": [(1,1)],
    "prone_raise": [(1,1)], "walk_raise_low": [(1,1)], "walk_raise_high": [(1,1)], "walk_high": [(1,1)],
    "walk_low": [(1,1)],
}
## D134: leaning round a corner and changing shoulders, standing and on the knee.
for _prefix in ("", "crouch_"):
    for _name in ("swap_left", "lean_right", "lean_left", "lean_right_aim", "lean_left_aim",
                  "lean_right_fire", "lean_left_fire"):
        GRIP_INFLUENCE[_prefix + _name] = [(1,1)]
## D139: tapping the shoulder of the man in front, standing and on the knee: the right hand
## keeps the rifle, the left one leaves the handguard for the shoulder (TOUCH_INFLUENCE).
for _prefix in ("", "crouch_"):
    GRIP_INFLUENCE[_prefix + "tap_shoulder"] = [(1,1)]
TOUCH_INFLUENCE = {"tap_shoulder": [(1,0),(7,1),(13,1),(19,0)], "crouch_tap_shoulder": [(1,0),(7,1),(13,1),(19,0)]}
## ART-011: the reloads. The right hand keeps the pistol grip; the left one leaves the
## handguard for the magazine (Reload.L, which the magazine carries) and comes back.
RELOADS = ("reload", "crouch_reload", "prone_reload")
RELOAD_FRAMES = 60
for _name in RELOADS:
    GRIP_INFLUENCE[_name] = [(1,1)]
## The left hand's second IK target per action (D139, ART-011): bone and [(frame, influence)].
LEFT_REACH = {**{name: ("Touch.L", spec) for name, spec in TOUCH_INFLUENCE.items()},
              **{name: ("Reload.L", [(1,0),(9,1),(50,1),(56,0)]) for name in RELOADS}}
## Second targets the hand turns with (it keeps the grip it has on them in the rest pose);
## on the others it keeps the turn the arm gives it.
HAND_FOLLOWS = ("Reload.L",)
## Where the left wrist is while it holds the magazine: below it, on its left and behind
## (the palm round its left side, the thumb on the release lever). Written, from its centre.
MAGAZINE_WRIST = (-0.05, 0.04, -0.10)
## Where the left hand touches: the back of the left shoulder of a man standing 0.8 m in front
## (Godot's BoundingAdvance.STACK_DISTANCE), facing the same way.
TOUCH_POINT = (-0.16, -0.64, 1.40)
## IK target bones per action (D113); the others hold the rifle (`Grip`).
IK_TARGETS = {"cpr": "Reach"}
## D113: CPR hand centres, rescuer at the root facing front: the heel of the right hand
## on the casualty's chest (its surface is about 0.66 m high where he presses, on the
## pack), the left hand over it. The compression pushes them down CPR_DEPTH.
CPR_HANDS = {"R": (0.0, -0.42, 0.70), "L": (0.0, -0.43, 0.745)}
CPR_DEPTH = 0.04


## ART-011 (D148): the hands on the imported rifle. The firing hand's centre is beside the
## pistol grip (palm on its right side), the support hand's under the handguard; the elbows
## hang down (firing elbow down and out, support elbow under the rifle). Written frame,
## rest pose before the lift.
RIGHT_HAND_FROM_GRIP = (0.03, 0.0, 0.0)
## The shoulder pocket on an imported body: this far below the shoulder joint, the butt this
## far into the front of the chest rig (it presses on it).
SHOULDER_POCKET_BELOW = 0.03
BUTT_INTO_VEST = 0.01
LEFT_HAND_FROM_SUPPORT = (-0.02, 0.0, -0.035)
## D149: on a vertical foregrip the left hand is beside it, on its left (palm toward it).
LEFT_HAND_FROM_FOREGRIP = (-0.03, 0.0, 0.0)
ELBOW_HINTS = {"R": (0.28, 0.0, 1.0), "L": (-0.14, -0.32, 0.98)}
## Imported rifle: its points in the rest pose (written frame, lifted): "magazine",
## "magazine_top", "grip", "support", "sight", "muzzle". Empty for the procedural rifle.
RIFLE_POINTS = {}
## D149: the wrists' IK targets on the imported rifle (written), from imported_soldier.
GRIP_WRISTS = {}
## Where the left hand puts the magazine away and takes "another" (the same piece) in the
## reload: a pouch on the front of the chest rig, left of centre (written frame, rest).
POUCH_POINT = (-0.10, -0.20, 1.25)


## The procedural values the imported bodies are fitted from (ART-010).
PROCEDURAL_ARMS = dict(ARM_JOINTS)
PROCEDURAL_CPR = dict(CPR_HANDS)
## Height of the procedural shoulder joints (ArmUpper heads) and depth of its back
## (backpack surface, where SLUNG_BUTT lies).
PROCEDURAL_SHOULDER = 1.42
PROCEDURAL_BACK = 0.384


def to_blender(point):
    """D113: a written point (+X: the soldier's right) in Blender's frame (his right at -X)."""
    return (-point[0], point[1], point[2])


def material(name, rgb, roughness=0.84, metallic=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def camo_material(side, palette):
    rng = random.Random(812 if side == "blue" else 247)
    grid = 15
    cells = [(rng.uniform(x-.35,x+.35), rng.uniform(y-.35,y+.35), rng.randrange(len(palette)))
             for y in range(grid) for x in range(grid)]
    n = 256
    pixels = [0.0] * (n*n*4)
    for y in range(n):
        gy = y * grid / n
        for x in range(n):
            gx = x * grid / n
            ix, iy = int(gx), int(gy)
            nearest = min((cells[cy*grid+cx] for cy in range(max(0,iy-1),min(grid,iy+2))
                           for cx in range(max(0,ix-1),min(grid,ix+2))),
                          key=lambda c:(gx-c[0])**2+(gy-c[1])**2)
            rgb = palette[nearest[2]]
            p = (y*n+x)*4
            pixels[p:p+4] = (*rgb,1.0)
    img = bpy.data.images.new(f"{side}_original_camo", width=n, height=n, alpha=False)
    img.pixels.foreach_set(pixels)
    img.filepath_raw = str(OUT / f"camo_{side}.png")
    img.file_format = "PNG"
    img.save()
    mat = material(f"{side}_camo_fabric", palette[0])
    nodes = mat.node_tree.nodes
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    mat.node_tree.links.new(tex.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])
    return mat


def cube(name, center, dimensions, mat, bone, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=to_blender(center))
    ob = bpy.context.object
    ob.name = name
    ob.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        mod = ob.modifiers.new("Soft edges", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=mod.name)
        mod = ob.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    ob.data.materials.append(mat)
    skin(ob, bone)
    return ob


def cylinder(name, center, radius, depth, mat, bone, vertices=10, rotation=(0, 0, 0)):
    # Only turned about X (the muzzle): the mirror does not change it.
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=to_blender(center),
                                        rotation=rotation)
    ob = bpy.context.object
    ob.name = name
    ob.data.materials.append(mat)
    skin(ob, bone)
    return ob


def sphere(name, center, scale, mat, bone, segments=12, rings=6):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=to_blender(center))
    ob = bpy.context.object
    ob.name = name
    ob.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(mat)
    skin(ob, bone)
    return ob


def helmet_band(name, center, mat, bone):
    bpy.ops.mesh.primitive_torus_add(major_segments=24, minor_segments=6,
                                     location=to_blender(center), major_radius=.178, minor_radius=.026)
    ob = bpy.context.object
    ob.name = name
    ob.scale.y = .87
    ob.data.materials.append(mat)
    skin(ob, bone)
    return ob


def link_segment(name, start, end, radius, mat, bone, verts=10):
    a, b = Vector(start), Vector(end)
    center = (a + b) / 2
    ob = cylinder(name, center, radius, (b-a).length, mat, bone, verts)
    ob.rotation_euler = (Vector(to_blender(b)) - Vector(to_blender(a))).to_track_quat("Z", "Y").to_euler()
    return ob


def skin(ob, bone):
    """`bone`: one bone name (rigid), or (lower, upper, z0, z1): vertices below z0 follow
    `lower`, above z1 follow `upper`, blended in between (torso pieces that bend)."""
    if isinstance(bone, tuple):
        lower, upper, z0, z1 = bone
        bpy.context.view_layer.update()
        low = ob.vertex_groups.new(name=lower)
        high = ob.vertex_groups.new(name=upper)
        for v in ob.data.vertices:
            z = (ob.matrix_world @ v.co).z
            t = min(1.0, max(0.0, (z - z0) / (z1 - z0)))
            if t < 1.0:
                low.add([v.index], 1.0 - t, "REPLACE")
            if t > 0.0:
                high.add([v.index], t, "REPLACE")
    else:
        vg = ob.vertex_groups.new(name=bone)
        vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = RIG
    ob.parent = RIG
    ob.matrix_parent_inverse = RIG.matrix_world.inverted()
    # D111: the rifle is exported on its own and does not count for grounding.
    (RIFLE if bone in ("Weapon", "Magazine") else MESHES).append(ob)


def procedural_limbs():
    """(bone, head, tail, parent) of the procedural rig's arms and legs (written frame)."""
    limbs = []
    for s, code in [(-1,"L"),(1,"R")]:
        elbow, hand = PROCEDURAL_ARMS[code]
        limbs += [
            (f"Clavicle.{code}", (s*0.06,0,1.43), (s*0.25,0,1.42), "Chest"),
            (f"ArmUpper.{code}", (s*0.25,0,1.42), elbow, f"Clavicle.{code}"),
            (f"ArmLower.{code}", elbow, hand, f"ArmUpper.{code}"),
            (f"Hand.{code}", hand, (hand[0],hand[1]-0.09,hand[2]-0.02), f"ArmLower.{code}"),
            (f"LegUpper.{code}", (s*0.14,0,0.95), (s*0.16,0,0.54), "Hips"),
            (f"LegLower.{code}", (s*0.16,0,0.54), (s*0.16,-0.02,0.14), f"LegUpper.{code}"),
            (f"Foot.{code}", (s*0.16,-0.02,0.14), (s*0.16,-0.20,0.03), f"LegLower.{code}"),
        ]
    return limbs


def make_rig(joints=None, lift=0.0):
    """`joints` (ART-010): bone → (head, tail) of an imported body, written frame; the body
    bones are put there, the hands' grips at the wrists and the rifle `lift` higher."""
    arm = bpy.data.armatures.new("InfantrySkeleton")
    rig = bpy.data.objects.new("InfantryRig", arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    entries = [
        ("Root", (0,0,0), (0,0,0.12), None),
        ("Hips", (0,0,0.94), (0,0,1.06), "Root"),
        ("Spine", (0,0,1.06), (0,0,1.24), "Hips"),
        ("Chest", (0,0,1.24), (0,0,1.46), "Spine"),
        ("Neck", (0,-0.01,1.46), (0,-0.015,1.56), "Chest"),
        ("Head", (0,-0.015,1.56), (0,-0.02,1.80), "Neck"),
        ("Weapon", (0,WEAPON_HEAD.y,WEAPON_HEAD.z+lift), (0,WEAPON_HEAD.y-0.18,WEAPON_HEAD.z+lift), "Chest"),
    ]
    for code, point in CPR_HANDS.items():
        # D113: where each hand goes in the CPR (IK target while baking, not deforming).
        entries.append((f"Reach.{code}", point, (point[0],point[1]-0.06,point[2]), "Root"))
    # D139: where the left hand goes for the shoulder tap (IK target while baking, not deforming).
    entries.append(("Touch.L", TOUCH_POINT, (TOUCH_POINT[0],TOUCH_POINT[1]-0.06,TOUCH_POINT[2]), "Root"))
    # ART-011: the magazine, which leaves the rifle in the reload (its own piece in the rifle
    # GLB), and where the left wrist is while it holds it (IK target, carried by it).
    magazine = RIFLE_POINTS.get("magazine", (0, -0.58, 1.075 + lift))
    entries.append(("Magazine", magazine, (magazine[0], magazine[1], magazine[2] - 0.08), "Weapon"))
    wrist = tuple(m + o for m, o in zip(magazine, MAGAZINE_WRIST))
    entries.append(("Reload.L", wrist, (wrist[0], wrist[1] - 0.06, wrist[2]), "Magazine"))
    entries += procedural_limbs()
    for code in "LR":
        hand = PROCEDURAL_ARMS[code][1]
        # Where the hand holds the rifle (D108): IK target while baking, not deforming.
        entries.append((f"Grip.{code}", hand, (hand[0],hand[1]-0.06,hand[2]), "Weapon"))
    if joints:
        for index, (name, head, tail, parent) in enumerate(entries):
            if name in joints:
                entries[index] = (name, *joints[name], parent)
            elif name.startswith("Grip."):
                # D149: where the wrist holds the grip, even if the rest pose falls short.
                wrist = GRIP_WRISTS.get(name[-1], joints[f"ArmLower.{name[-1]}"][1])
                entries[index] = (name, wrist, (wrist[0],wrist[1]-0.06,wrist[2]), parent)
    for name, head, tail, parent in entries:
        eb = arm.edit_bones.new(name)
        eb.head, eb.tail = to_blender(head), to_blender(tail)
        eb.use_deform = not name.startswith(("Grip.", "Reach.", "Touch.", "Reload."))
        if parent:
            eb.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.show_in_front = True
    CHAIN_FIX.clear()
    if joints:
        procedural = {name: (head, tail) for name, head, tail, _ in procedural_limbs()}
        for code in "LR":
            for chain in (("LegUpper", "LegLower", "Foot"), ("ArmUpper", "ArmLower", "Hand")):
                parent_fix = Quaternion()
                for name in (f"{part}.{code}" for part in chain):
                    own_fix = Quaternion()
                    if not name.startswith(("Foot", "Hand")):
                        head, tail = joints[name]
                        want_head, want_tail = procedural[name]
                        rest = Vector(to_blender(tail)) - Vector(to_blender(head))
                        want = Vector(to_blender(want_tail)) - Vector(to_blender(want_head))
                        own_fix = rest.rotation_difference(want)
                    CHAIN_FIX[name] = (parent_fix, own_fix)
                    parent_fix = own_fix
    REST_Q.clear()
    for bone in arm.bones:
        REST_Q[bone.name] = bone.matrix_local.to_quaternion()
    return rig


def model(blue):
    side = "blue" if blue else "red"
    rng = random.Random(101 if blue else 202)
    camo_colors = ([
        (0.47,0.46,0.35), (0.64,0.62,0.46), (0.32,0.36,0.30), (0.72,0.70,0.56),
    ] if blue else [
        (0.35,0.41,0.29), (0.48,0.53,0.35), (0.25,0.32,0.25), (0.57,0.58,0.40),
    ])
    camo = [camo_material(side, camo_colors)] + [material(f"{side}_fabric_{i}", rgb)
                                               for i, rgb in enumerate(camo_colors[1:], 1)]
    vest = material(f"{side}_vest", (0.30,0.32,0.26) if blue else (0.29,0.35,0.25))
    web = material(f"{side}_webbing", (0.23,0.25,0.21))
    boots = material(f"{side}_boots", (0.16,0.16,0.14))
    skinmat = material(f"{side}_skin", (0.57,0.42,0.33))
    mask = material(f"{side}_mask", (0.34,0.37,0.30) if blue else (0.27,0.35,0.27))
    tape = material(f"{side}_identification_tape", (0.055,0.26,0.83) if blue else (0.78,0.035,0.025), .72)
    glass = material(f"{side}_goggle_lenses", (0.11,0.14,0.13), .25, .12)
    helmet = material(f"{side}_helmet", (0.32,0.37,0.28) if blue else (0.31,0.39,0.27))
    torso = ("Spine", "Chest", 1.16, 1.30)

    def by_height(z):
        return "Chest" if z > 1.22 else "Spine"

    # Broad shape and color blocks remain clear at the game's elevated camera.
    cube("Jacket", (0,0,1.25), (.47,.31,.45), camo[0], torso, .075)
    cube("Lower jacket", (0,0,1.00), (.41,.30,.16), camo[1], "Hips", .035)
    cube("Armor vest", (0,-.175,1.27), (.51,.105,.37), vest, torso, .025)
    cube("Back armor", (0,.175,1.27), (.50,.11,.38), vest, torso, .035)
    for x in [-.19,.19]:
        cube("Shoulder strap", (x,-.15,1.48), (.075,.20,.07), web, "Chest", .015)
        for z in [1.16,1.27]:
            cube("Vest pouch", (x,-.25,z), (.17,.08,.10), vest, by_height(z), .018)
            cube("Pouch flap", (x,-.295,z+.035), (.17,.013,.025), web, by_height(z), .004)
    for z in [1.32,1.39]:
        cube("Vest webbing", (0,-.237,z), (.36,.014,.025), web, "Chest", .004)
    cube("Center pouch", (0,-.27,1.14), (.16,.075,.11), camo[2], "Spine", .02)
    cube("Belt", (0,0,.99), (.44,.33,.075), web, "Hips", .01)
    cube("Backpack", (0,.275,1.30), (.40,.22,.45), vest, torso, .04)
    cube("Backpack flap", (0,.40,1.48), (.34,.035,.08), web, "Chest", .008)
    for x in [-.15,.15]:
        cube("Pack strap", (x,.397,1.26), (.045,.03,.28), web, "Chest", .008)
    # Face is deliberately small and partly covered; visor marks facing direction.
    # Mesh names never repeat a bone name (Godot would rename the bone, e.g. "Head_2").
    link_segment("Neck shape", (0,-.01,1.44), (0,-.02,1.56), .075, skinmat, "Neck")
    sphere("Head shape", (0,-.025,1.61), (.135,.115,.17), skinmat, "Head")
    cube("Face covering", (0,-.123,1.55), (.23,.055,.145), mask, "Head", .018)
    sphere("Helmet shell", (0,0,1.76), (.20,.17,.125), helmet, "Head")
    cube("Helmet brim", (0,-.15,1.71), (.40,.10,.045), helmet, "Head", .015)
    helmet_band("Helmet identification band", (0,0,1.77), tape, "Head")
    cube("Goggles", (0,-.184,1.73), (.26,.045,.075), glass, "Head", .012)
    for s, code in [(-1,"L"),(1,"R")]:
        x = s*.25
        elbow, hand = ARM_JOINTS[code]
        ua = f"ArmUpper.{code}"
        la = f"ArmLower.{code}"
        ut = f"LegUpper.{code}"
        lt = f"LegLower.{code}"
        sphere(f"Shoulder {code}", (x,0,1.40), (.16,.16,.14), camo[0], f"Clavicle.{code}")
        link_segment(f"Sleeve {code}", (x,0,1.39), elbow, .115, camo[0], ua)
        sphere(f"Elbow {code}", elbow, (.105,.11,.105), camo[2], ua)
        wrist = Vector(elbow).lerp(Vector(hand), .86)
        link_segment(f"Forearm {code}", elbow, tuple(wrist), .088, camo[0], la)
        sphere(f"Glove {code}", hand, (.09,.085,.075), web, f"Hand.{code}")
        link_segment(f"Pants thigh {code}", (s*.14,0,.92), (s*.16,0,.55), .145, camo[0], ut)
        sphere(f"Knee pad {code}", (s*.16,-.105,.54), (.13,.055,.12), vest, lt)
        link_segment(f"Pants calf {code}", (s*.16,0,.53), (s*.16,-.01,.18), .115, camo[0], lt)
        cube(f"Boot {code}", (s*.16,-.075,.115), (.20,.30,.20), boots, f"Foot.{code}", .035)
        # Simple cloth panels create a camouflaged, non-photoreal reading without licensed art.
        for j in range(5):
            z = rng.uniform(.25,.90)
            cube(f"Trouser camo {code} {j}", (s*.14+rng.uniform(-.05,.05),-.13,z),
                 (rng.uniform(.04,.09),.014,rng.uniform(.05,.10)), camo[rng.randrange(1,4)],
                 ut if z > .55 else lt, .006)
    # One visible armband on each unit, including side facing the tactical camera.
    shoulder_l, elbow_l = Vector((-.25,0,1.41)), Vector(ARM_JOINTS["L"][0])
    link_segment("Arm identification band", tuple(shoulder_l.lerp(elbow_l, .38)),
                 tuple(shoulder_l.lerp(elbow_l, .58)), .127, tape, "ArmUpper.L", 16)
    for j in range(8):
        x = rng.uniform(-.21,.21)
        z = rng.uniform(1.10,1.47)
        cube(f"Jacket camo {j}", (x,-.162,z), (.055,.014,.065), camo[rng.randrange(1,4)], by_height(z), .005)
    rifle_model(blue)
    return side


def rifle_model(blue, lift=0.0):
    """The rifle meshes (D111), `lift` higher than the procedural soldier holds it."""
    side = "blue" if blue else "red"
    black = material(f"{side}_weapon_black", (0.07,0.08,0.08), .52, .4)
    gunmetal = material(f"{side}_weapon_metal", (0.15,0.16,0.16), .38, .7)
    glass = material(f"{side}_optic_glass", (0.11,0.14,0.13), .25, .12)
    first = len(RIFLE)
    # Original, stylized rifle silhouette. The forms suggest the requested families.
    cube("Receiver", (0,-.50,1.19), (.11,.30,.095), gunmetal, "Weapon", .012)
    cube("Handguard", (0,-.745,1.19), (.105,.22,.09), black, "Weapon", .012)
    link_segment("Barrel", (0,-.83,1.19), (0,-1.09,1.19), .022, gunmetal, "Weapon", 8)
    cylinder("Muzzle", (0,-1.11,1.19), .032,.07,black,"Weapon",8, (math.pi/2,0,0))
    cube("Pistol grip", (.018,-.44,1.085), (.055,.065,.18), black, "Weapon", .008)
    cube("Stock", (0,-.21,1.20), (.10,.24,.07), black, "Weapon", .008)
    cube("Butt plate", (0,-.09,1.20), (.14,.035,.14), black, "Weapon", .008)
    if blue:
        cube("M4 inspired straight magazine", (0,-.55,1.075), (.078,.09,.18), black, "Weapon", .008)
        cube("M4 inspired optic", (0,-.50,1.27), (.09,.12,.07), glass, "Weapon", .01)
        cylinder("Front sight", (0,-.92,1.27), .025,.055,black,"Weapon",8)
    else:
        cube("AK inspired magazine upper", (0,-.58,1.075), (.078,.10,.16), black, "Weapon", .008)
        cube("AK inspired curved magazine tip", (0,-.625,.987), (.077,.10,.08), black, "Weapon", .008)
        cube("AK inspired sight", (0,-.49,1.255), (.07,.12,.035), black, "Weapon", .005)
        cube("AK inspired gas tube", (0,-.81,1.235), (.055,.23,.035), gunmetal, "Weapon", .006)
    for ob in RIFLE[first:]:
        ob.matrix_world = Matrix.Translation((0, 0, lift)) @ ob.matrix_world


def imported_model(blue):
    """ART-010: the imported body on a rig built on its joints; ART-011: the team rifle.
    Sets the module constants that depend on them (legs, grips, touch, sling, pouch)."""
    global RIG, ARM_JOINTS, LEFT_GRIPS, TOUCH_POINT, CPR_HANDS, SLUNG_BUTT, SLUNG_SHIFT
    global HIP_JOINT_HEIGHT, THIGH_LENGTH, SHIN_LENGTH, ANKLE_HEIGHT, HIP_HALF_WIDTH
    global RIFLE_POINTS, POUCH_POINT
    side = "blue" if blue else "red"
    # ART-011: the team rifle first: the hands are posed on its grips.
    weapon = imported_weapon.prepare(side)
    # Firing hand: fingers across the pistol grip, square to its axis; palm toward the rifle.
    axis = Vector(weapon["grip_axis"])
    forward = Vector((0.0, -1.0, 0.0))
    across = (forward - axis * axis.dot(forward)).normalized()
    imported_soldier.HAND_POSE = {
        "R": {"fingers": Vector(to_blender(tuple(across))), "palm": Vector((1.0, 0.0, 0.0))},
        "L": {"fingers": Vector((0.0, -1.0, 0.05)), "palm": Vector((-0.55, 0.0, 0.83))},
    }
    vertical = weapon["support_kind"] == "foregrip"
    if vertical:
        # D149: the left hand round the vertical foregrip, like the right one on the pistol
        # grip: fingers forward round it, palm toward it (the soldier's right).
        imported_soldier.HAND_POSE["L"] = {"fingers": Vector((0.0, -1.0, -0.1)), "palm": Vector((-1.0, 0.0, 0.0))}
    left_hand_offset = Vector(LEFT_HAND_FROM_FOREGRIP if vertical else LEFT_HAND_FROM_SUPPORT)
    imported_soldier.CURL_SCALE = {"R": 1.3, "L": 1.25}
    if weapon["support_kind"] == "foregrip":
        imported_soldier.CURL_SCALE["L"] = 1.3
    rest_butt = Vector()

    def grips_on(body):
        """The rest pose holds the rifle aimed, level, the butt on the front of the chest rig
        at the shoulder (centred: the aim pose moves it to the right shoulder)."""
        global POCKET_SHIFT, BUTT_REST, WEAPON_HEAD
        shoulder = Vector(body["shoulder"])
        z = shoulder.z - SHOULDER_POCKET_BELOW
        y = -body["front_at"](SHOULDER_POCKET[0], z) + BUTT_INTO_VEST
        rest_butt.xyz = (0.0, y, z)
        POCKET_SHIFT = (0.0, y - SHOULDER_POCKET[1], z - SHOULDER_POCKET[2])
        BUTT_REST = rest_butt.copy()
        WEAPON_HEAD = rest_butt + Vector((0.0, -0.33, -0.01))
        grip = rest_butt + Vector(weapon["grip"])
        support = rest_butt + Vector(weapon["support"])
        return {"R": (tuple(Vector(ELBOW_HINTS["R"]) + Vector(POCKET_SHIFT)), tuple(grip + Vector(RIGHT_HAND_FROM_GRIP))),
                "L": (tuple(Vector(ELBOW_HINTS["L"]) + Vector(POCKET_SHIFT)), tuple(support + left_hand_offset))}

    data = imported_soldier.prepare(side, grips_on, to_blender, PROCEDURAL_SHOULDER)
    joints, lift = data["joints"], data["lift"]
    rest = rest_butt
    RIFLE_POINTS = {key: tuple(rest + Vector(weapon[key]))
                    for key in ("magazine", "magazine_top", "grip", "support", "sight", "muzzle")}
    chest = (Vector(joints["Spine"][0]) + Vector(joints["Chest"][0])) / 2.0
    POUCH_POINT = (-0.10, -data["front"] - 0.02, chest.z)
    legs = data["legs"]
    HIP_JOINT_HEIGHT, THIGH_LENGTH, SHIN_LENGTH = legs["hip_joint_height"], legs["thigh"], legs["shin"]
    ANKLE_HEIGHT, HIP_HALF_WIDTH = legs["ankle_height"], legs["hip_half_width"]
    ARM_JOINTS = {code: data["grips"][code] for code in "LR"}
    # D134: swapping hands, each hand goes where the other one's centre was.
    left, right = Vector(ARM_JOINTS["L"][1]), Vector(ARM_JOINTS["R"][1])
    LEFT_GRIPS = {"@Grip.L": (0, right.y - left.y, right.z - left.z), "@Grip.R": (0, left.y - right.y, left.z - right.z)}
    # The IK targets of the touch and the CPR are for the wrists: the hand's centre is
    # in front of them.
    shoulder = Vector(joints["ArmUpper.L"][0])
    TOUCH_POINT = (-0.16, -0.8 + data["back"] + imported_soldier.HAND_CENTRE, shoulder.z - 0.02)
    CPR_HANDS = {code: (x, y + 0.06, z + 0.03) for code, (x, y, z) in PROCEDURAL_CPR.items()}
    # D114: the slung rifle lies on the back (the procedural one on the backpack).
    SLUNG_SHIFT = data["back"] + 0.03 - PROCEDURAL_BACK
    SLUNG_BUTT = (PROCEDURAL_SLUNG[0], PROCEDURAL_SLUNG[1] + SLUNG_SHIFT, PROCEDURAL_SLUNG[2])
    GRIP_WRISTS.clear()
    GRIP_WRISTS.update(data["grip_wrists"])
    RIG = make_rig(joints)
    for ob in data["meshes"]:
        modifier = ob.modifiers.new("Armature", "ARMATURE")
        modifier.object = RIG
        ob.parent = RIG
        ob.matrix_parent_inverse = RIG.matrix_world.inverted()
        MESHES.append(ob)
    # The user asked for no team armbands on the imported bodies (2026-10-23).
    place = Matrix.Translation(Vector(to_blender(tuple(rest))))
    for key, ob in weapon["objects"].items():
        ob.data.transform(place)
        skin(ob, "Magazine" if key == "magazine" else "Weapon")
    calibrate_cheek(joints["Head"][0], data["height"])
    print(f"ART11 {side}: pocket shift {tuple(round(v, 3) for v in POCKET_SHIFT)}, rest butt {tuple(round(v, 3) for v in rest_butt)}")
    print(f"ART10 {side}: lift {lift:.3f} m, slung shift {SLUNG_SHIFT:.3f} m, touch {tuple(round(v, 3) for v in TOUCH_POINT)}, "
          f"legs {', '.join(f'{k} {v:.3f}' for k, v in legs.items())}")
    return side


# --- Posing -------------------------------------------------------------------------
# A pose maps a bone to degrees about the armature axes, applied X, then Y, then Z
# (or (x, y, z, "ZYX") for another order), relative to its parent. "@Bone" is a
# displacement in metres along the same axes. "!ground": the pose is moved up or down
# so the lowest vertex touches the ground; the result is checked (ART2-02).
# X+ tips an upright bone forward and swings a hanging bone back (knee flexion is X+);
# Y+ tilts the top toward +X; Z+ turns the front (-Y) toward +X.


def mirrored_angles(x, y, z):
    """D113: a written rotation in Blender's frame. The mirror across X keeps the X turn
    and reverses those about Y and Z, in any order."""
    return (x, -y, -z)


def local_rotation(bone, value):
    order = value[3] if len(value) > 3 else "XYZ"
    q = Euler([math.radians(a) for a in mirrored_angles(*value[:3])], order).to_quaternion()
    rest = REST_Q[bone]
    if bone in CHAIN_FIX:
        parent_fix, own_fix = CHAIN_FIX[bone]
        q = parent_fix.inverted() @ q @ own_fix
    return rest.inverted() @ q @ rest


def local_offset(bone, value):
    return REST_Q[bone].inverted() @ Vector(to_blender(value))


## D149: bladed stance. "!blade": degrees the spine (40 %) and chest (60 %) turn the left
## shoulder forward (negative: the right one, rifle on the left shoulder); the neck and head
## turn back as much (the eyes stay on the target) and the rifle turns back about its butt
## (it keeps pointing where it did). It lets the support hand reach a grip far forward.
BLADE_SHARES = {"Spine": 0.4, "Chest": 0.6, "Neck": -0.5, "Head": -0.5}


def bladed(pose):
    turn = pose.get("!blade", 0.0)
    if not turn:
        return pose
    result = dict(pose)
    for bone, share in BLADE_SHARES.items():
        x, y, z, *order = result.get(bone, (0, 0, 0))
        result[bone] = (x, y, z + turn * share, *order)
    if "Weapon" in result and "!weapon_world" not in result:
        pitch, roll, yaw = result["Weapon"][:3]
        before = Euler([math.radians(a) for a in (pitch, roll, yaw)], "XYZ").to_quaternion()
        after = Euler([math.radians(a) for a in (pitch, roll, yaw - turn)], "XYZ").to_quaternion()
        butt = WEAPON_HEAD + Vector(result.get("@Weapon", (0, 0, 0))) + before @ (BUTT_REST - WEAPON_HEAD)
        result["Weapon"] = (pitch, roll, yaw - turn)
        result["@Weapon"] = tuple(butt - WEAPON_HEAD - after @ (BUTT_REST - WEAPON_HEAD))
    return result


def apply_pose(pose):
    pose = bladed(pose)
    for pb in RIG.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = local_rotation(pb.name, pose.get(pb.name, (0,0,0)))
        pb.location = local_offset(pb.name, pose.get("@" + pb.name, (0,0,0)))
    if "!weapon_world" in pose:
        place_weapon_world(*pose["!weapon_world"])
    if "!magazine" in pose:
        place_magazine(*pose["!magazine"])


def place_magazine(anchor, offset, tilt):
    """ART-011: the magazine out of its place. anchor "weapon": moved `offset` (written, m,
    rifle at rest) and rocked `tilt` degrees about the front of its top (X+ swings the bottom
    back, toward the butt); "chest": its centre at the point `offset` of the chest (written,
    rest), upright as on the rifle at rest: in the pouch."""
    bpy.context.view_layer.update()
    magazine = RIG.pose.bones["Magazine"]
    holder = RIG.pose.bones["Weapon" if anchor == "weapon" else "Chest"]
    rest = magazine.bone.matrix_local
    if anchor == "weapon":
        top = RIFLE_POINTS.get("magazine_top")
        pivot = (Vector(to_blender(top)) if top else rest.translation) + Vector((0.0, -0.02, 0.0))
        q = Euler([math.radians(a) for a in mirrored_angles(tilt, 0, 0)], "XYZ").to_quaternion()
        move = (Matrix.Translation(Vector(to_blender(offset))) @ Matrix.Translation(pivot)
                @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot))
    else:
        move = Matrix.Translation(Vector(to_blender(offset)) - rest.translation)
    target = holder.matrix @ holder.bone.matrix_local.inverted() @ move @ rest
    basis = RIG.convert_space(pose_bone=magazine, matrix=target, from_space="POSE", to_space="LOCAL")
    location, rotation, _ = basis.decompose()
    magazine.rotation_quaternion = rotation
    magazine.location = location


def place_weapon_world(butt, pitch, roll, yaw):
    """D111: the rifle at a fixed spot of the armature (on the ground), whatever the chest
    does: the Weapon basis cancels the posed chest. Same arguments as rifle()."""
    bpy.context.view_layer.update()
    weapon = RIG.pose.bones["Weapon"]
    chest = RIG.pose.bones["Chest"]
    q = Euler([math.radians(a) for a in mirrored_angles(pitch, roll, yaw)], "XYZ").to_quaternion()
    head = Vector(to_blender(butt)) - q @ (BUTT_REST - WEAPON_HEAD)
    target = Matrix.Translation(head) @ (q @ weapon.bone.matrix_local.to_quaternion()).to_matrix().to_4x4()
    basis = (chest.matrix @ chest.bone.matrix_local.inverted() @ weapon.bone.matrix_local).inverted() @ target
    location, rotation, _ = basis.decompose()
    weapon.rotation_quaternion = rotation
    weapon.location = location


def lowest_point(pose):
    apply_pose(pose)
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    low = math.inf
    for ob in MESHES:
        evaluated = ob.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        world = evaluated.matrix_world
        for v in mesh.vertices:
            low = min(low, (world @ v.co).z)
        evaluated.to_mesh_clear()
    return low


def grounded(pose):
    result = dict(pose)
    result.pop("!ground", None)
    root = Vector(result.get("@Root", (0,0,0)))
    shift = -lowest_point(result)
    root.z += shift
    result["@Root"] = tuple(root)
    # D113: IK targets that hang from the root but mark a spot of the world (the CPR hands
    # on the casualty's chest) do not move with the grounding.
    for name in result.pop("!keep_in_place", ()):
        offset = Vector(result.get("@" + name, (0,0,0)))
        offset.z -= shift
        result["@" + name] = tuple(offset)
    return result


def merge(*poses, **extra):
    result = {}
    for pose in poses:
        result.update(pose)
    result.update(extra)
    return result


def animation(name, duration, samples, loop):
    # Grounding measures the deformed meshes: done before an action is assigned, which
    # would override the pose being measured.
    resolved = []
    for frame, pose in samples:
        if pose.get("!ground"):
            pose = grounded(pose)
            low = lowest_point(pose)
            print(f"GROUND {name} frame {frame}: lowest {low:+.3f} m")
            assert low > -GROUND_TOLERANCE, f"{name} frame {frame} sinks {low:.3f} m"
        resolved.append((frame, pose))
    bpy.context.view_layer.objects.active = RIG
    bpy.ops.object.select_all(action="DESELECT")
    RIG.select_set(True)
    action = bpy.data.actions.new(name)
    RIG.animation_data_create()
    RIG.animation_data.action = action
    previous = {}
    for frame, pose in resolved:
        apply_pose(pose)
        for pb in RIG.pose.bones:
            # Neighbouring keys in the same hemisphere: interpolation takes the short way.
            q = pb.rotation_quaternion.copy()
            if pb.name in previous and previous[pb.name].dot(q) < 0.0:
                q.negate()
                pb.rotation_quaternion = q
            previous[pb.name] = q
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=pb.name)
            pb.keyframe_insert(data_path="location", frame=frame, group=pb.name)
    action.use_fake_user = True
    action["loop"] = loop
    track = RIG.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, action)
    strip.action_frame_start = 1
    strip.action_frame_end = duration
    track.mute = True
    RIG.animation_data.action = None


def influence_at(spec, frame):
    if frame <= spec[0][0]:
        return spec[0][1]
    for (f0, w0), (f1, w1) in zip(spec, spec[1:]):
        if frame <= f1:
            return w0 + (w1 - w0) * (frame - f0) / (f1 - f0)
    return spec[-1][1]


def bake_grips():
    """D108: two-bone IK puts each hand on its grip on the rifle; the arm rotations it
    produces are keyed on every frame and the constraints removed, so the GLB carries
    plain rotations."""
    scene = bpy.context.scene
    constraints = {}
    for code in "LR":
        ik = RIG.pose.bones[f"ArmLower.{code}"].constraints.new("IK")
        ik.target = RIG
        ik.subtarget = f"Grip.{code}"
        ik.chain_count = 2
        constraints[code] = ik
    # D139: a second IK takes the left hand to its second target (LEFT_REACH). Blender's IK
    # solves the first constraint of a chain and ignores the second, so the left arm is
    # solved twice (to the grip, to the other target) and the two rotations are blended.
    touch = RIG.pose.bones["ArmLower.L"].constraints.new("IK")
    touch.target = RIG
    touch.chain_count = 2
    touch.mute = True
    left_bones = ["ArmUpper.L", "ArmLower.L"]
    arm_bones = [f"Arm{part}.{code}" for part in ("Upper", "Lower") for code in "LR"]
    # ART-011: on the imported bodies the hands are posed on the rifle at rest; holding it,
    # each hand keeps that grip whatever the rifle does (the arm alone would turn it away).
    hand_bones = [] if PROCEDURAL else ["Hand.L", "Hand.R"]

    def held_turn(hand, holder):
        """Local turn of `hand` that keeps its rest grip on `holder`, where it is now."""
        h, g = RIG.pose.bones[hand], RIG.pose.bones[holder]
        target = g.matrix @ g.bone.matrix_local.inverted() @ h.bone.matrix_local
        target.translation = h.matrix.translation
        return RIG.convert_space(pose_bone=h, matrix=target, from_space="POSE", to_space="LOCAL").to_quaternion()

    def local_turn(bone):
        pb = RIG.pose.bones[bone]
        return RIG.convert_space(pose_bone=pb, matrix=pb.matrix, from_space="POSE", to_space="LOCAL").to_quaternion()

    for name, spec in GRIP_INFLUENCE.items():
        for code, ik in constraints.items():
            ik.subtarget = f"{IK_TARGETS.get(name, 'Grip')}.{code}"
        second, reach_spec = LEFT_REACH.get(name, (None, None))
        touch.subtarget = second or "Touch.L"
        RIG.animation_data.action = bpy.data.actions[name]
        duration = int(RIG.animation_data.nla_tracks[name].strips[0].action_frame_end)
        baked = {}
        for frame in range(1, duration + 1):
            weight = influence_at(spec, frame)
            for ik in constraints.values():
                ik.influence = weight
            scene.frame_set(frame)
            baked[frame] = {bone: local_turn(bone) for bone in arm_bones}
            holding = name not in IK_TARGETS
            for hand in hand_bones:
                free = local_turn(hand)
                baked[frame][hand] = free.slerp(held_turn(hand, f"Grip.{hand[-1]}"), weight) if holding else free
            reach = influence_at(reach_spec, frame) if reach_spec else 0.0
            if reach > 0.0:
                constraints["L"].mute = True
                touch.mute = False
                scene.frame_set(frame)
                for bone in left_bones:
                    baked[frame][bone] = baked[frame][bone].slerp(local_turn(bone), reach)
                if "Hand.L" in hand_bones:
                    other = held_turn("Hand.L", second) if second in HAND_FOLLOWS else local_turn("Hand.L")
                    baked[frame]["Hand.L"] = baked[frame]["Hand.L"].slerp(other, reach)
                constraints["L"].mute = False
                touch.mute = True
        for ik in constraints.values():
            ik.influence = 0.0
        previous = {}
        for frame, rotations in baked.items():
            for bone, q in rotations.items():
                if bone in previous and previous[bone].dot(q) < 0.0:
                    q.negate()
                previous[bone] = q
                pb = RIG.pose.bones[bone]
                pb.rotation_quaternion = q
                pb.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=bone)
        RIG.animation_data.action = None
    for code, ik in constraints.items():
        RIG.pose.bones[f"ArmLower.{code}"].constraints.remove(ik)
    RIG.pose.bones["ArmLower.L"].constraints.remove(touch)
    scene.frame_set(1)


def cycle(duration, step, pose_at):
    """Loop samples: pose_at(phase) for phase in [0, 2π); the last key repeats the first."""
    samples = []
    for frame in range(1, duration + 1, step):
        samples.append((frame, pose_at(2 * math.pi * (frame - 1) / (duration - 1))))
    if samples[-1][0] != duration:
        samples.append((duration, pose_at(0.0)))
    return samples


def both(name, left, right=None):
    """Same rotation on both sides, mirrored: Y and Z change sign on the right."""
    right = right if right is not None else (left[0], -left[1], -left[2])
    return {f"{name}.L": left, f"{name}.R": right}


def leg_pose(code, thigh, knee, foot_pitch):
    """Thigh and knee in degrees (thigh X- swings forward). foot_pitch is the foot's own
    pitch over the ground (X- lifts the toes); the foot cancels the leg above it."""
    return {f"LegUpper.{code}": (thigh,0,0), f"LegLower.{code}": (knee,0,0),
            f"Foot.{code}": (foot_pitch - thigh - knee,0,0)}


## D118: leg chain for the stepping cycles (rest skeleton): hip joint height, thigh and shin
## lengths, and how high the ankle is with the sole on the ground.
HIP_JOINT_HEIGHT = 0.95
THIGH_LENGTH = 0.4105
SHIN_LENGTH = 0.4005
ANKLE_HEIGHT = 0.14
## Hip joints on each side of the Hips bone (x of LegUpper's head).
HIP_HALF_WIDTH = 0.14


def leg_ik(code, ankle_y, ankle_z, hip_z, foot_pitch):
    """Thigh and knee angles that put the ankle at (ankle_y, ankle_z) (Y+: behind the hip
    joint, which is at height hip_z), knee forward. Out of reach, the leg straightens."""
    dy, dz = ankle_y, ankle_z - hip_z
    reach = min(math.hypot(dy, dz), THIGH_LENGTH + SHIN_LENGTH - 1e-4)
    toward = math.atan2(dy, -dz)
    hip = math.acos((THIGH_LENGTH**2 + reach**2 - SHIN_LENGTH**2) / (2 * THIGH_LENGTH * reach))
    inner = math.acos((THIGH_LENGTH**2 + SHIN_LENGTH**2 - reach**2) / (2 * THIGH_LENGTH * SHIN_LENGTH))
    return leg_pose(code, math.degrees(toward - hip), math.degrees(math.pi - inner), foot_pitch)


def gait(phase, speed, period, duty, lift, hip_height, bounce=0.0, back=False, duty_right=None, sink_right=0.0,
         pelvis=0.0):
    """D118: one stepping cycle with the planted foot fixed to the ground: during its stance
    (`duty` of the cycle) each ankle goes back under the hip at exactly `speed` m/s, and in
    the swing it comes forward with a lift of `lift` m. The right foot is half a cycle later.
    The hips are `hip_height` high (their joint), dropping `bounce` at each landing; with
    `back` the soldier walks backwards. `duty_right`/`sink_right`: a shorter, lower step on
    the right leg (limp). `pelvis`: the hips turn up to that many degrees, the hip of the
    leg that lands forward; each thigh cancels the turn (the leg stays in its plane) and its
    ankle target takes in how far the turn moved the hip joint. `counter_pelvis` keeps the
    shoulders still."""
    p = phase / (2 * math.pi)
    yaw = pelvis * math.cos(2 * math.pi * p) * (-1 if back else 1)
    pose = {}
    lowest = None
    for code, offset, foot_duty in (("L", 0.0, duty), ("R", 0.5, duty_right if duty_right else duty)):
        q = (p + offset) % 1.0
        stride = speed * foot_duty * period
        if q < foot_duty:
            s = q / foot_duty
            y = -stride / 2 + stride * s
            z = ANKLE_HEIGHT
            # Toe-off: the heel rises over the last fifth of the stance.
            heel = max(0.0, (s - 0.8) / 0.2)
            z += 0.05 * heel
            pitch = 22 * heel
            loaded = math.sin(math.pi * s)
        else:
            s = (q - foot_duty) / (1 - foot_duty)
            y = stride / 2 - stride * (0.5 - 0.5 * math.cos(math.pi * s))
            z = ANKLE_HEIGHT + 0.05 * max(0.0, 1 - s * 5) + lift * math.sin(math.pi * s)
            pitch = 22 * max(0.0, 1 - s * 3) - 10 * math.sin(math.pi * min(1.0, s * 1.2))
            loaded = 0.0
        if back:
            y = -y
            pitch = -pitch * 0.5
        sink = bounce * loaded + (sink_right * loaded if code == "R" else 0.0)
        lowest = sink if lowest is None else max(lowest, sink)
        pose[code] = (y, z, pitch)
    hip_z = hip_height - lowest
    result = {"@Hips": (0, 0, hip_z - HIP_JOINT_HEIGHT), "Hips": (0, 0, yaw)}
    for code, (y, z, pitch) in pose.items():
        # Z+ turns the front (-Y) toward +X: the hip joint at x goes back x·sin(yaw).
        hip_x = HIP_HALF_WIDTH * (-1 if code == "L" else 1)
        result.update(leg_ik(code, y - hip_x * math.sin(math.radians(yaw)), z, hip_z, pitch))
        thigh = result[f"LegUpper.{code}"]
        result[f"LegUpper.{code}"] = (thigh[0], 0, -yaw)
    return result


def blend_pose(a, b, t):
    """D119: a pose `t` of the way from `a` to `b` (angles and offsets interpolated as the
    keys would be; a bone missing on one side is at rest there). Marks (`!…`) are dropped."""
    result = {}
    for name in set(a) | set(b):
        if name.startswith("!"):
            continue
        va, vb = a.get(name, (0, 0, 0)), b.get(name, (0, 0, 0))
        if len(va) > 3 or len(vb) > 3:
            result[name] = va if t < 0.5 else vb
            continue
        result[name] = tuple(x + (y - x) * t for x, y in zip(va, vb))
    return result


def counter_pelvis(pose):
    """D118: the spine turns back what the hips turned (`gait`), so the chest, the arms and
    the rifle do not follow the pelvis."""
    yaw = pose.get("Hips", (0, 0, 0))[2]
    spine = pose.get("Spine", (0, 0, 0))
    return merge(pose, {"Spine": (spine[0], spine[1], spine[2] - yaw)})


## Rest pose of the `Weapon` bone head and of the butt plate centre (armature space).
WEAPON_HEAD = Vector((0, -0.42, 1.19))
BUTT_REST = Vector((0, -0.09, 1.20))
## ART-011: how far the pockets written below move to sit on the imported body (its
## shoulder pocket against the procedural SHOULDER_POCKET). Zero for the procedural body.
POCKET_SHIFT = (0.0, 0.0, 0.0)
PROCEDURAL_WEAPON = (WEAPON_HEAD.copy(), BUTT_REST.copy())
## D111: where the butt plate sits, in the chest frame at rest. Aimed: high in the right
## shoulder pocket, under the cheek. Low ready: the same, a little lower (also running,
## D133). Carry point: across the chest, by the right pectoral (lifting it from the ground).
SHOULDER_POCKET = (0.10, -0.255, 1.52)
LOW_READY_POCKET = (0.10, -0.22, 1.47)
## D119: high ready (behind cover): the butt low on the chest, under the right armpit.
HIGH_READY_POCKET = (0.12, -0.21, 1.32)
CARRY_POINT = (0.15, -0.25, 1.33)
## D134: aimed from the left shoulder (leaning out to the left round a corner): the right
## shoulder pocket mirrored. The hands change places on the rifle: the left on the pistol
## grip, the right on the handguard (offsets of the Grip bones from where each one holds it
## from the right shoulder, in the rifle's frame).
LEFT_SHOULDER_POCKET = (-0.10, -0.255, 1.52)
LEFT_GRIPS = {"@Grip.L": (0, 0.26, -0.06), "@Grip.R": (0, -0.26, 0.06)}
## D134: high ready on the left side (the right one mirrored), at the corner before leaning out.
LEFT_HIGH_READY_POCKET = (-0.12, -0.21, 1.32)
## Where the butt lies when he picks the rifle up from the ground (right front, on its side).
PICKUP_POINT = (0.26, 0.02, 0.06)
## D114: slung across the back for the care actions: butt high on the left shoulder
## blade, muzzle down toward the right hip (pitch 82, roll 25, yaw 180). Swung round the
## right side its turn from the rest grows to 164° without passing 180°: past 180° Godot,
## blending two animations, takes the turn the other way round and the rifle jumps.
SLUNG_BUTT = (-0.179, 0.384, 1.387)
## ART-010: how much further back the slung rifle lies than on the procedural backpack.
SLUNG_SHIFT = 0.0
PROCEDURAL_SLUNG = SLUNG_BUTT


def rifle(butt, pitch=0.0, roll=0.0, yaw=0.0, shift="body"):
    """Weapon bone pose that puts the butt plate at `butt` with the muzzle pitched down
    `pitch` degrees, rolled `roll` (top toward +X) and turned `yaw` (muzzle toward +X).
    The bone turns about its head, so the head is moved to keep the butt in place.
    ART-011: the points written here are for the procedural body; POCKET_SHIFT moves them
    to the shoulder of the imported one (`shift="body"`), only up or down for a rifle on the
    back (`"height"`)."""
    q = Euler([math.radians(a) for a in (pitch, roll, yaw)], "XYZ").to_quaternion()
    move = Vector(POCKET_SHIFT) if shift == "body" else Vector((0.0, 0.0, POCKET_SHIFT[2]))
    offset = Vector(butt) + move - WEAPON_HEAD - q @ (BUTT_REST - WEAPON_HEAD)
    return {"Weapon": (pitch, roll, yaw), "@Weapon": tuple(offset)}


## D111: aimed, the butt is in the shoulder and the cheek on the stock: the head drops and
## leans right to bring the eye to the sight; the right elbow comes up.
## D149: bladed, the left shoulder forward (AIM_BLADE) and the left clavicle reaching.
AIM_BLADE = 32.0
LOW_READY_BLADE = 26.0
AIM_BODY = {"Spine": (3,0,0), "Chest": (5,0,0), "Neck": (10,0,0), "Head": (14,10,0),
            "Clavicle.R": (0,8,0), "Clavicle.L": (0,0,28), "!blade": AIM_BLADE}
## ART-011: the eye over the head joint of an imported body (written frame: right eye, in
## front of the joint) and below the crown.
EYE_FROM_HEAD = (0.032, -0.09)
EYE_BELOW_CROWN = 0.12
## Most the cheek-weld calibration moves the pockets up or down.
MAX_CHEEK_SHIFT = 0.10
## Most the head bows further onto the stock (degrees, split between neck and head).
MAX_CHEEK_BOW = 30.0
PROCEDURAL_AIM_BODY = dict(AIM_BODY)


def deformed(bone, point):
    """Where the rest point `point` (Blender frame) of `bone` is in the current pose."""
    pb = RIG.pose.bones[bone]
    return pb.matrix @ pb.bone.matrix_local.inverted() @ point


def calibrate_cheek(head, crown):
    """ART-011: aimed, the line of sight passes through the eye (cheek on the stock). The
    pockets go up first, as far as the butt still sits in the shoulder (MAX_CHEEK_SHIFT);
    the rest the head drops onto the stock (neck and head bow, up to MAX_CHEEK_BOW).
    `head`: the head joint (written), `crown`: the top of the head (m)."""
    global POCKET_SHIFT, AIM_BODY
    eye_rest = Vector(to_blender((EYE_FROM_HEAD[0], head[1] + EYE_FROM_HEAD[1], crown - EYE_BELOW_CROWN)))
    sight_rest = Vector(to_blender(RIFLE_POINTS["sight"]))

    def gap():
        apply_pose(merge(AIM_BODY, rifle(SHOULDER_POCKET, -8)))
        bpy.context.view_layer.update()
        return deformed("Head", eye_rest).z - deformed("Weapon", sight_rest).z

    total = 0.0
    for _ in range(3):
        step = max(-MAX_CHEEK_SHIFT - total, min(MAX_CHEEK_SHIFT - total, gap()))
        total += step
        POCKET_SHIFT = (POCKET_SHIFT[0], POCKET_SHIFT[1], POCKET_SHIFT[2] + step)
    neck, head_pose = AIM_BODY["Neck"], AIM_BODY["Head"]

    def bowed(bow):
        return merge(AIM_BODY, Neck=(neck[0] + bow / 2, *neck[1:]), Head=(head_pose[0] + bow / 2, *head_pose[1:]))

    # Bisection: the eye goes down as the head bows.
    low, high = 0.0, MAX_CHEEK_BOW
    base = AIM_BODY
    if gap() > 0.0:
        for _ in range(10):
            AIM_BODY = bowed((low + high) / 2)
            if gap() > 0.0:
                low = (low + high) / 2
            else:
                high = (low + high) / 2
            AIM_BODY = base
        AIM_BODY = bowed(high if high < MAX_CHEEK_BOW else MAX_CHEEK_BOW)
    bow = AIM_BODY["Head"][0] - head_pose[0] + AIM_BODY["Neck"][0] - neck[0]
    left = gap()
    apply_pose({})
    print(f"ART11 cheek weld: pockets {total:+.3f} m, head bowed {bow:.0f} deg, eye over the sight {left:+.3f} m")


def animations(blue=False):
    sin, cos = math.sin, math.cos
    # D111: aimed, the butt is in the shoulder and the cheek on the stock: the head drops
    # and leans right to bring the eye to the sight; the right elbow comes up.
    aim_body = AIM_BODY
    # The rifle hangs from the chest: its pitch cancels the lean of spine and chest (8°).
    aim = merge(aim_body, rifle(SHOULDER_POCKET, -8))
    # Low ready: stock still in the shoulder, muzzle down in front of the feet.
    low_ready = merge({"Chest": (3,0,0), "Neck": (4,0,0), "Head": (2,4,0), "Clavicle.L": (0,0,16), "!blade": LOW_READY_BLADE},
                      rifle(LOW_READY_POCKET, 34))
    # Empty-handed (D111: getting up before picking the rifle up): arms hang relaxed.
    empty_hands = {"ArmUpper.L": (44,10,0), "ArmUpper.R": (44,-10,0),
                   "ArmLower.L": (24,0,-40), "ArmLower.R": (24,0,40)}
    standing_empty = merge({"Chest": (2,0,0), "Head": (-2,0,0)}, empty_hands)
    # Rifle slung diagonally across the back for the rescue work.
    slung = rifle(SLUNG_BUTT, 82, 25, 180, "height")
    kneel_legs = merge(leg_pose("L", -78, 54, 0), leg_pose("R", 5, 88, 30),
                       {"@Hips": (0,0,-.38), "LegUpper.L": (-78,0,-4)})
    kneel_legs["Foot.L"] = (0 - (-78) - 54,0,0)

    idle_breath = lambda phase: merge(low_ready, {
        "Chest": (3 + 1.2*sin(phase),0,0), "Head": (2 - .6*sin(phase),4,1.5*sin(phase/2)),
        "Hips": (0,1.0,0), "LegUpper.L": (0,-1.0,0)}, rifle(LOW_READY_POCKET, 34 - .8*sin(phase)))
    animation("idle", 49, cycle(49, 6, idle_breath), True)

    # D118: every stepping cycle comes from `gait`: the planted foot stays on the ground and
    # goes back at the speed the soldier moves in Godot (SoldierVisual.STRIDE_SPEEDS), so the
    # feet do not slide. Frames are sampled one by one; the hips do not turn (the legs are
    # solved in their plane), the spine and chest carry the sway.
    # Walking pace (MOVE_SPEED, 3.5 m/s): a compact trot with the rifle in the shoulder and
    # the head down on the stock, clearing ahead (the user's «limpiando apuntando»).
    shouldered = merge(aim_body, {"Spine": (10,0,0), "Chest": (6,0,0), "Neck": (12,0,0), "Head": (17,10,0)},
                       rifle(SHOULDER_POCKET, -14))
    WALK_FRAMES = 17
    def walk(phase):
        s = sin(phase)
        return counter_pelvis(merge(shouldered, gait(phase, 3.5, (WALK_FRAMES - 1) / FPS, 0.35, 0.16, 0.82, bounce=0.025, pelvis=6),
                     {"Spine": (10,0,-2*s), "Chest": (6,0,2*s)}))
    animation("walk", WALK_FRAMES, cycle(WALK_FRAMES, 1, walk), True)
    def walk_back(phase):
        return counter_pelvis(merge(low_ready, gait(phase, 1.0, 24 / FPS, 0.6, 0.06, 0.88, back=True, pelvis=3)))
    animation("walk_back", 25, cycle(25, 1, walk_back), True)
    # D112: empty-handed after getting up, walking to the rifle on the ground (1.2 m/s); the
    # arms swing against the legs.
    def walk_empty(phase):
        s = sin(phase)
        return counter_pelvis(merge(standing_empty, gait(phase, 1.2, 22 / FPS, 0.6, 0.07, 0.87, bounce=0.015, pelvis=5), {
            "ArmUpper.L": (44 - 18*s,10,0), "ArmUpper.R": (44 + 18*s,-10,0), "Spine": (2,0,3*s)}))
    animation("walk_empty", 23, cycle(23, 1, walk_empty), True)
    # JUG-004 (D170): walking pace (WALK_SPEED, 1.4 m/s), rifle at low ready: unhurried
    # steps, the muzzle down in front of the feet; the chest sways a little against the steps.
    WALK_LOW_FRAMES = 27
    def walk_low(phase):
        s = sin(phase)
        return counter_pelvis(merge(low_ready, gait(phase, 1.4, (WALK_LOW_FRAMES - 1) / FPS, 0.62, 0.08, 0.88,
                                                     bounce=0.018, pelvis=5),
                                    {"Spine": (4,0,-2*s), "Chest": (4,0,2*s)}, rifle(LOW_READY_POCKET, 34 + 1.5*s)))
    animation("walk_low", WALK_LOW_FRAMES, cycle(WALK_LOW_FRAMES, 1, walk_low), True)
    animation("idle_empty", 49, cycle(49, 2, lambda phase: merge(standing_empty,
        {"Chest": (2 + 1.2*sin(phase),0,0)})), True)
    # D118: turning on the spot empty-handed: small steps in place, one foot after the other.
    def turn_step_empty(phase):
        s = sin(phase)
        hip_z = 0.92
        return merge(standing_empty, {"@Hips": (0,0,hip_z - HIP_JOINT_HEIGHT)},
                     leg_ik("L", 0.0, ANKLE_HEIGHT + 0.07*max(0.0, s), hip_z, 0),
                     leg_ik("R", 0.0, ANKLE_HEIGHT + 0.07*max(0.0, -s), hip_z, 0))
    animation("turn_step_empty", 17, cycle(17, 1, turn_step_empty), True)
    # Sprint (6 m/s). D133: low ready, the butt in the shoulder and the muzzle down in front
    # of the feet (it hangs from the chest: pitch = 37 - lean). Running fast the body leans
    # forward, the shoulders turn against the hips (the hips turn `pelvis`; the spine and
    # chest add the opposite turn on top of `counter_pelvis`), the arms pump with the rifle
    # (it rocks and swings across with the stride and dips at each landing), and the head
    # keeps looking ahead (neck and head cancel the chest's turn) and bobs. High knees.
    RUN_FRAMES = 15
    RUN_LEAN = 22
    def run(phase):
        s, c = sin(phase), cos(phase)
        # About +1 at each foot's mid-stance (left at 0.13 of the cycle, right at 0.63).
        land = cos(2*(phase - 0.82))
        twist = -9*c
        return counter_pelvis(merge(gait(phase, 6.0, (RUN_FRAMES - 1) / FPS, 0.26, 0.30, 0.78, bounce=0.035, pelvis=10), {
            "Spine": (14 + 1.5*land, 3*s, 0.5*twist), "Chest": (8 + 1.5*land, 2*s, 0.5*twist),
            "Neck": (-6 - 1.5*land, 0, -0.45*twist), "Head": (-10 - 1.5*land, -2*s, -0.45*twist),
            "Clavicle.L": (0,0,12 + 4*c), "Clavicle.R": (0,4 - 4*c,0)},
            rifle(LOW_READY_POCKET, 37 - RUN_LEAN + 4*land, 6*s, -6 + 4*s)))
    animation("run", RUN_FRAMES, cycle(RUN_FRAMES, 1, run), True)

    def wounded_walk(phase):
        # Right leg hurt (2.6 m/s): a short, low step on it; the body drops onto it.
        s = sin(phase)
        return counter_pelvis(merge(low_ready, gait(phase, 2.6, 20 / FPS, 0.42, 0.10, 0.80, bounce=0.02, pelvis=4,
                                     duty_right=0.30, sink_right=0.04), {
            "Spine": (8,4,-2*s), "Chest": (6,2,-2*s), "Head": (4,-3,0)}, rifle(LOW_READY_POCKET, 42)))
    animation("wounded_walk", 21, cycle(21, 1, wounded_walk), True)

    # D117: standing combat stance (tirotactico.net): feet about shoulder width, the left
    # foot toward the target and the right half a step back, knees flexed, weight forward
    # (the spine leans 4° more; the rifle's pitch cancels it).
    stance_legs = merge(leg_pose("L", -14, 18, 0), leg_pose("R", 12, 16, 0),
                        {"@Hips": (0,0,-.04), "LegUpper.R": (12,0,6), "!ground": True})
    stand_aim = merge(aim, stance_legs, {"Spine": (7,0,0)}, rifle(SHOULDER_POCKET, -12))
    # Aiming sway: the chest breathes and the muzzle drifts a fraction of a degree.
    animation("aim", 33, cycle(33, 8, lambda phase: merge(stand_aim, {"Chest": (5 + .9*sin(phase),0,0)},
        rifle(SHOULDER_POCKET, -12 - .5*sin(phase), 0, .3*cos(phase)))), True)
    # Recoil: the stock stays against the shoulder (it hangs from the chest) and the whole
    # upper body rocks back with it; the muzzle climbs a few degrees.
    recoil = merge(stand_aim, {"Spine": (5,0,0), "Chest": (2,0,0), "Head": (12,10,0), "Clavicle.R": (0,10,0)},
                   rifle(SHOULDER_POCKET, -13))
    animation("fire", 8, [(1,stand_aim),(3,recoil),(8,stand_aim)], False)

    # D116, D118: walking while firing (1.6 m/s): quick short steps on bent knees, the rifle
    # in the shoulder; the chest turns against the steps so the muzzle stays still.
    def walk_aim(phase):
        s = sin(phase)
        return counter_pelvis(merge(stand_aim, gait(phase, 1.6, 20 / FPS, 0.58, 0.09, 0.83, bounce=0.015, pelvis=3),
                     {"Spine": (7,0,-2*s), "Chest": (5,0,2*s), "!ground": False}))
    animation("walk_aim", 21, cycle(21, 1, walk_aim), True)

    # Kneeling on the right knee: what "crouched" means for the rifleman.
    kneel = merge(kneel_legs, aim, {"Spine": (8,0,0), "Chest": (6,0,0), "!ground": True}, rifle(SHOULDER_POCKET, -14))
    kneel_low = merge(kneel_legs, low_ready, {"Spine": (6,0,0), "Chest": (4,0,0), "!ground": True})
    half = merge(low_ready, leg_pose("L", -45, 45, 0), leg_pose("R", -12, 55, 10),
                 {"@Hips": (0,0,-.2), "Spine": (10,0,0), "Chest": (4,0,0), "!ground": True})
    animation("crouch_transition", 13, [(1,low_ready),(6,half),(13,kneel_low)], False)
    animation("crouch_idle", 41, [(1,kneel_low),
        (21,merge(kneel_low, {"Chest": (5.5,0,0), "Head": (-9,0,0)})),(41,kneel_low)], True)
    animation("crouch_aim", 33, [(1,kneel),
        (17,merge(kneel, {"Chest": (6.8,0,0)}, rifle(SHOULDER_POCKET, -14.6))),(33,kneel)], True)
    kneel_recoil = merge(kneel, {"Spine": (6,0,0), "Chest": (3,0,0), "Head": (12,10,0), "Clavicle.R": (0,10,0)},
                         rifle(SHOULDER_POCKET, -16))
    animation("crouch_fire", 8, [(1,kneel),(3,kneel_recoil),(8,kneel)], False)

    # --- D119: high ready behind cover and bringing the rifle up to aim ----------------
    # High ready: the butt low against the chest under the right armpit, the muzzle up some
    # 40° in front of the face (it hangs from the chest: pitch = -(lean + 40)), the head up
    # looking over it. The raises (10 frames = FireControl.RAISE_SECONDS in Godot, which
    # waits as long before the first shot) push the rifle out, bring the butt up into the
    # shoulder pocket and drop the head onto the stock to see through the sight; played
    # backwards they lower it. The hands follow the rifle along the whole path (GRIP_INFLUENCE).
    high_body = {"Spine": (2,0,0), "Chest": (4,0,0), "Neck": (2,0,0), "Head": (-2,2,0),
                 "Clavicle.R": (0,4,0), "Clavicle.L": (0,0,16), "!blade": LOW_READY_BLADE}
    stand_high = merge(stance_legs, high_body, rifle(HIGH_READY_POCKET, -6 - 40, 0, -6))
    kneel_high = merge(kneel_legs, high_body, {"Spine": (8,0,0), "Chest": (6,0,0), "!ground": True},
                       rifle(HIGH_READY_POCKET, -14 - 40, 0, -6))
    animation("idle_high", 41, cycle(41, 5, lambda phase: merge(stand_high,
        {"Chest": (4 + 1.0*sin(phase),0,0)}, rifle(HIGH_READY_POCKET, -46 - .8*sin(phase), 0, -6))), True)
    animation("crouch_idle_high", 41, cycle(41, 5, lambda phase: merge(kneel_high,
        {"Chest": (6 + 1.0*sin(phase),0,0)}, rifle(HIGH_READY_POCKET, -54 - .8*sin(phase), 0, -6))), True)

    def raise_path(start, end, start_lean, lean, low):
        """Frames 1→10 from `start` (ready) to `end` (aimed); `start_lean`, `lean` = spine + chest of
        each (the rifle's level pitch is -lean); `low`: from the low ready."""
        if low:
            # Muzzle up from in front of the feet, butt sliding up the chest into the pocket.
            mid = merge(start, rifle((0.10, -0.25, 1.50), 18 - start_lean, 0, 0),
                        {"Neck": (6,0,0), "Head": (6,6,0), "Clavicle.R": (0,6,0)})
        else:
            # Pushed out from the armpit, muzzle coming down toward the target.
            mid = merge(start, rifle((0.11, -0.36, 1.42), -start_lean - 22, 0, -3),
                        {"Neck": (4,0,0), "Head": (2,4,0), "Clavicle.R": (0,6,0)})
        # Butt nearly in the pocket, muzzle level; the head drops toward the stock.
        late = merge(end, rifle((0.10, -0.30, 1.51), -lean - 2, 0, 0), {"Neck": (8,0,0), "Head": (9,7,0)})
        return [(1,start),(4,mid),(7,late),(10,end)]
    # Standing from the low ready: the right foot steps back into the combat stance.
    stand_low = merge(low_ready, {"!ground": True})
    stepping = leg_pose("R", -10, 40, 10)
    low_steps = raise_path(stand_low, stand_aim, 3, 12, True)
    low_steps[1] = (4, merge(low_steps[1][1], stepping))
    animation("raise_low", 10, low_steps, False)
    animation("raise_high", 10, raise_path(stand_high, stand_aim, 6, 12, False), False)
    animation("crouch_raise_low", 10, raise_path(kneel_low, kneel, 10, 14, True), False)
    animation("crouch_raise_high", 10, raise_path(kneel_high, kneel, 14, 14, False), False)
    # Going down onto the knee (or up from it) with the rifle in the shoulder.
    half_aim = merge(aim, leg_pose("L", -45, 45, 0), leg_pose("R", -12, 55, 10),
                     {"@Hips": (0,0,-.2), "Spine": (6,0,0), "Chest": (5,0,0), "!ground": True},
                     rifle(SHOULDER_POCKET, -11))
    animation("crouch_transition_aim", 13, [(1,stand_aim),(6,half_aim),(13,kneel)], False)

    # D119: starting to walk from the ready: the legs already step (the first ten frames of
    # `walk`, the planted foot fixed) while the rifle goes up the same path as `raise_*`.
    # Godot then plays `walk` from its frame 10. Every frame is keyed (the legs need it); the
    # upper body is blended between the raise's keys.
    def walk_raise(start, start_lean, low):
        keys = raise_path(start, shouldered, start_lean, 16, low)
        samples = []
        for frame in range(1, 11):
            index = max(i for i in range(len(keys) - 1) if keys[i][0] <= frame) if frame < 10 else len(keys) - 2
            (f0, a), (f1, b) = keys[index], keys[index + 1]
            upper = blend_pose(a, b, (frame - f0) / (f1 - f0))
            phase = 2 * math.pi * (frame - 1) / (WALK_FRAMES - 1)
            s = sin(phase)
            spine = upper.get("Spine", (0, 0, 0))
            samples.append((frame, counter_pelvis(merge(upper,
                gait(phase, 3.5, (WALK_FRAMES - 1) / FPS, 0.35, 0.16, 0.82, bounce=0.025, pelvis=6),
                {"Spine": (spine[0], 0, -2*s)}))))
        return samples
    animation("walk_raise_low", 10, walk_raise(low_ready, 3, True), False)
    animation("walk_raise_high", 10, walk_raise(merge(high_body, rifle(HIGH_READY_POCKET, -6 - 40, 0, -6)), 6, False), False)
    # D132: walking with a comrade close ahead: high ready (muzzle up, never at his back),
    # with the gait of `walk` (the same stride speed in Godot); the spine and chest sway.
    def walk_high(phase):
        s = sin(phase)
        return counter_pelvis(merge(high_body,
            gait(phase, 3.5, (WALK_FRAMES - 1) / FPS, 0.35, 0.16, 0.82, bounce=0.025, pelvis=6),
            {"Spine": (2,0,-2*s), "Chest": (4,0,2*s), "Head": (-2 - cos(2*phase),2,0)},
            rifle(HIGH_READY_POCKET, -46 + 1.5*cos(2*phase), 0, -6)))
    animation("walk_high", WALK_FRAMES, cycle(WALK_FRAMES, 1, walk_high), True)

    # D117: prone, face down with the hips over the node (head forward), the chest up on
    # the elbows, the rifle in the shoulder and level (its pitch cancels the body's), legs
    # spread with the right knee drawn up a little. The transition goes down through the
    # kneel; played backwards he gets up.
    PRONE_PITCH = 84
    def prone_pose(spine, chest, head=-26):
        lean = PRONE_PITCH + spine + chest
        return merge({"Root": (PRONE_PITCH,0,0), "@Root": (0,.86,0),
                      "Spine": (spine,0,0), "Chest": (chest,0,0), "Neck": (-30,0,0), "Head": (head,8,0),
                      "Clavicle.R": (0,8,0), "Clavicle.L": (0,0,36), "!blade": AIM_BLADE + 6},
                     leg_pose("L", 0, 4, 70), leg_pose("R", -14, 40, 60),
                     {"LegUpper.L": (0,-9,0), "LegUpper.R": (-14,14,-10)},
                     rifle(SHOULDER_POCKET, -lean), {"!ground": True})
    prone = prone_pose(-14, -12)
    prone_low = merge(prone_pose(-10, -10, -18), rifle(SHOULDER_POCKET, -(PRONE_PITCH - 20) + 14))
    hands_down = merge(kneel_low, leg_pose("L", -60, 90, 10), {"Root": (36,0,0), "Spine": (14,0,0),
                       "Chest": (8,0,0), "Neck": (-14,0,0), "Head": (-12,0,0), "!ground": True},
                       rifle(LOW_READY_POCKET, 30 - (36 + 14 + 8)))
    lowering = merge(prone_pose(-6, -8, -16), {"Root": (64,0,0), "@Root": (0,.6,0)},
                     rifle(SHOULDER_POCKET, -(64 - 14) + 10))
    animation("prone_transition", 29, [(1,low_ready),(9,kneel_low),(17,hands_down),(23,lowering),(29,prone_low)], False)
    animation("prone_idle", 41, [(1,prone_low),
        (21,merge(prone_low, {"Chest": (-9,0,0)})),(41,prone_low)], True)
    animation("prone_aim", 33, [(1,prone),
        (17,merge(prone, {"Chest": (-11.4,0,0)}, rifle(SHOULDER_POCKET, -(PRONE_PITCH - 14 - 11.4)))),(33,prone)], True)
    prone_recoil = merge(prone, {"Chest": (-14,0,0), "Head": (-20,8,0)}, rifle(SHOULDER_POCKET, -(PRONE_PITCH - 14 - 14) - 2))
    animation("prone_fire", 8, [(1,prone),(3,prone_recoil),(8,prone)], False)
    # D119: prone, from the rifle resting low to the shoulder: the chest comes up on the
    # elbows, the muzzle rises to level and the head drops to the sight (10 frames, like the
    # other raises; backwards it lowers it).
    prone_mid = merge(prone_pose(-12, -11, -20), rifle(SHOULDER_POCKET, -(PRONE_PITCH - 23) + 8))
    prone_late = merge(prone_pose(-14, -12, -24), rifle(SHOULDER_POCKET, -(PRONE_PITCH - 26) + 1))
    animation("prone_raise", 10, [(1,prone_low),(4,prone_mid),(7,prone_late),(10,prone)], False)

    # --- ART-011: reloading an AK ("rock and lock"), 2.5 s = WeaponComponent.reload_seconds
    # The butt stays in the shoulder; the rifle drops its muzzle and rolls the magwell
    # toward the left hand, which leaves the handguard, takes the magazine, rocks it forward
    # out of the rifle, puts it in the pouch on the chest rig and takes "another" (the same
    # piece), hooks its front into the magwell, rocks it back until it locks and returns to
    # the handguard. The head looks down at the magwell.
    def reloads(name, aimed, body, pitch):
        rifle_down = rifle(SHOULDER_POCKET, pitch + 26, 30, -12)
        working = merge(aimed, body, rifle_down)
        jolt = merge(working, rifle(SHOULDER_POCKET, pitch + 24, 28, -12))
        pouch = POUCH_POINT
        mouth = (pouch[0], pouch[1], pouch[2] + 0.07)
        steps = [
            (1, aimed),
            (8, working),
            (11, merge(working, {"!magazine": ("weapon", (0, 0, 0), 0)})),
            (15, merge(working, {"!magazine": ("weapon", (0, -0.005, -0.02), -24)})),
            (19, merge(working, {"!magazine": ("weapon", (0, 0.02, -0.13), -12)})),
            (25, merge(working, {"!magazine": ("chest", mouth, 0)})),
            (29, merge(working, {"!magazine": ("chest", pouch, 0)})),
            (33, merge(working, {"!magazine": ("chest", pouch, 0)})),
            (37, merge(working, {"!magazine": ("chest", mouth, 0)})),
            (42, merge(working, {"!magazine": ("weapon", (0, -0.005, -0.08), -26)})),
            (46, merge(working, {"!magazine": ("weapon", (0, -0.005, -0.012), -20)})),
            (50, jolt),
            (56, working),
            (RELOAD_FRAMES, aimed),
        ]
        animation(name, RELOAD_FRAMES, steps, False)

    look_down = {"Neck": (14,0,0), "Head": (22,0,-10)}
    reloads("reload", stand_aim, merge(look_down, {"Spine": (9,0,0), "Chest": (6,0,0)}), -12)
    reloads("crouch_reload", kneel, merge(look_down, {"Spine": (10,0,0), "Chest": (7,0,0)}), -14)
    # Prone, the body rolls a little onto its left side so the pouch is off the ground.
    prone_body = {"Root": (PRONE_PITCH,-14,0), "Neck": (-24,0,0), "Head": (-10,0,-10)}
    reloads("prone_reload", prone, prone_body, -(PRONE_PITCH - 26))

    # --- D134: leaning out round a corner ---------------------------------------------
    # At the corner he waits with the muzzle up (`corner`: high ready with the muzzle some
    # 70° up, so the barrel stays out of the wall 0.6 m in front of him) and the feet stay
    # put. Leaning out (`lean_<side>`), the upper body goes over sideways: the hips slide a
    # little toward that side (the thighs incline so the feet do not move), the spine and
    # chest roll, the neck brings the head partly back up; meanwhile the rifle comes down
    # into the shoulder and the cheek onto the stock. The rifle hangs from the chest and
    # would cant with it: it rolls back part of the way. Out to the left the rifle first goes
    # to the left shoulder (`swap_left`, still muzzle up: up to the middle of the chest, the
    # right hand forward onto the handguard, the left hand back onto the pistol grip, over to
    # the left side), then he leans. Played backwards they undo it. The same on the knee
    # (`crouch_…`). `tools/measure_lean.py` measures how far eyes, head, chest and muzzle
    # move at full lean: Godot's Lean uses those numbers.
    LEAN_SPINE, LEAN_CHEST, LEAN_NECK = 12, 16, -8
    LEAN_RIFLE_ROLL = 10
    CORNER_MUZZLE_UP = 70
    def lean(pose, side, pocket, pitch, hip_shift):
        result = dict(pose)
        def add(bone, delta):
            value = result.get(bone, (0, 0, 0))
            result[bone] = tuple(v + d for v, d in zip(value[:3], delta)) + tuple(value[3:])
        add("Spine", (0, LEAN_SPINE*side, 0))
        add("Chest", (0, LEAN_CHEST*side, 0))
        add("Neck", (0, LEAN_NECK*side, 0))
        hips = result.get("@Hips", (0, 0, 0))
        result["@Hips"] = (hips[0] + hip_shift*side, hips[1], hips[2])
        # A thigh turned top toward +X (Y+) takes its foot toward -X: the feet stay put.
        roll = math.degrees(math.atan2(hip_shift, HIP_JOINT_HEIGHT - ANKLE_HEIGHT)) * side
        for code in "LR":
            add(f"LegUpper.{code}", (0, roll, 0))
            add(f"Foot.{code}", (0, -roll, 0))
        return merge(result, rifle(pocket, pitch, -LEAN_RIFLE_ROLL*side, 0))
    aim_left_body = {"Spine": (3,0,0), "Chest": (5,0,0), "Neck": (10,0,0), "Head": (14,-10,0),
                     "Clavicle.L": (0,-8,0), "Clavicle.R": (0,0,-24), "!blade": -AIM_BLADE}
    high_left_body = {"Spine": (2,0,0), "Chest": (4,0,0), "Neck": (2,0,0), "Head": (-2,-2,0),
                      "Clavicle.L": (0,-4,0), "Clavicle.R": (0,0,-14), "!blade": -LOW_READY_BLADE}
    stand_left = merge(stand_aim, aim_left_body, {"Spine": (7,0,0)}, rifle(LEFT_SHOULDER_POCKET, -12), LEFT_GRIPS)
    kneel_left = merge(kneel, aim_left_body, {"Spine": (8,0,0), "Chest": (6,0,0)},
                       rifle(LEFT_SHOULDER_POCKET, -14), LEFT_GRIPS)
    corner_right = merge(stand_high, rifle(HIGH_READY_POCKET, -6 - CORNER_MUZZLE_UP, 0, -4))
    corner_left = merge(stance_legs, high_left_body, rifle(LEFT_HIGH_READY_POCKET, -6 - CORNER_MUZZLE_UP, 0, 4),
                        LEFT_GRIPS)
    kneel_corner_right = merge(kneel_high, rifle(HIGH_READY_POCKET, -14 - CORNER_MUZZLE_UP, 0, -4))
    kneel_corner_left = merge(kneel_legs, high_left_body, {"Spine": (8,0,0), "Chest": (6,0,0), "!ground": True},
                              rifle(LEFT_HIGH_READY_POCKET, -14 - CORNER_MUZZLE_UP, 0, 4), LEFT_GRIPS)
    def swap_path(right, left, level):
        """Right → left high ready, muzzle up, in 14 frames; `level` = the rifle's level pitch."""
        middle = {"Neck": (2,0,0), "Head": (-2,0,0), "Clavicle.R": (0,2,0), "Clavicle.L": (0,0,8)}
        off = merge(right, middle, rifle((0.04, -0.24, 1.33), level - 80, 0, 0))
        regrip = merge(right, middle, rifle((0.0, -0.25, 1.35), level - 82, 0, 0), {"@Grip.R": (-0.02, -0.33, 0.07)})
        crossed = merge(left, {"Neck": (2,0,0), "Head": (-2,-1,0), "Clavicle.L": (0,-2,0), "Clavicle.R": (0,0,-8)},
                        rifle((-0.05, -0.24, 1.34), level - 78, 0, 2),
                        {"@Grip.L": LEFT_GRIPS["@Grip.L"], "@Grip.R": (0, -0.33, 0.07)})
        return [(1,right),(4,off),(7,regrip),(10,crossed),(14,left)]
    def lean_path(corner, leaned):
        """Corner (muzzle up) → leaned and aimed in 9 frames: half over, the muzzle halfway down."""
        return [(1,corner),(5,merge(blend_pose(corner, leaned, 0.5), {"!ground": True})),(9,leaned)]
    stand_lean_right = lean(stand_aim, 1, SHOULDER_POCKET, -12, 0.08)
    stand_lean_left = lean(stand_left, -1, LEFT_SHOULDER_POCKET, -12, 0.08)
    kneel_lean_right = merge(lean(kneel, 1, SHOULDER_POCKET, -14, 0.06), {"!ground": True})
    kneel_lean_left = merge(lean(kneel_left, -1, LEFT_SHOULDER_POCKET, -14, 0.06), {"!ground": True})
    stand_left_recoil = merge(stand_left, {"Spine": (5,0,0), "Chest": (2,0,0), "Head": (12,-10,0), "Clavicle.L": (0,-10,0)},
                              rifle(LEFT_SHOULDER_POCKET, -13))
    kneel_left_recoil = merge(kneel_left, {"Spine": (6,0,0), "Chest": (3,0,0), "Head": (12,-10,0), "Clavicle.L": (0,-10,0)},
                              rifle(LEFT_SHOULDER_POCKET, -16))
    for (prefix, right, left, level, shift, corner_r, corner_l, leaned_right, leaned_left, right_recoil,
         left_recoil) in (
            ("", stand_aim, stand_left, -12, 0.08, corner_right, corner_left, stand_lean_right, stand_lean_left, recoil,
             stand_left_recoil),
            ("crouch_", kneel, kneel_left, -14, 0.06, kneel_corner_right, kneel_corner_left, kneel_lean_right,
             kneel_lean_left, kneel_recoil, kneel_left_recoil)):
        animation(f"{prefix}swap_left", 14, swap_path(corner_r, corner_l, level), False)
        animation(f"{prefix}lean_right", 9, lean_path(corner_r, leaned_right), False)
        animation(f"{prefix}lean_left", 9, lean_path(corner_l, leaned_left), False)
        for side, base, leaned, pocket in ((1, right, leaned_right, SHOULDER_POCKET), (-1, left, leaned_left, LEFT_SHOULDER_POCKET)):
            name = "right" if side > 0 else "left"
            breathing = merge(lean(merge(base, {"Chest": (base["Chest"][0] + 0.9, 0, 0)}), side, pocket, level - 0.5, shift),
                              {"!ground": True})
            animation(f"{prefix}lean_{name}_aim", 33, [(1,leaned),(17,breathing),(33,leaned)], True)
        kick_right = merge(lean(right_recoil, 1, SHOULDER_POCKET, level - (1 if not prefix else 2), shift),
                           {"!ground": True})
        kick_left = merge(lean(left_recoil, -1, LEFT_SHOULDER_POCKET, level - (1 if not prefix else 2), shift),
                          {"!ground": True})
        animation(f"{prefix}lean_right_fire", 8, [(1,leaned_right),(3,kick_right),(8,leaned_right)], False)
        animation(f"{prefix}lean_left_fire", 8, [(1,leaned_left),(3,kick_left),(8,leaned_left)], False)

    # --- D139: shoulder tap in a stack ------------------------------------------------------
    # Behind the man who goes first, in high ready: the left hand leaves the handguard, reaches
    # for the back of his left shoulder, squeezes (frame 10: Godot sends him then), and comes
    # back to the rifle. The chest leans in a little toward him. On the knee the shoulder is
    # TOUCH_KNEEL_DROP lower.
    TOUCH_KNEEL_DROP = -0.40
    for prefix, base, drop in (("", stand_high, 0.0), ("crouch_", kneel_high, TOUCH_KNEEL_DROP)):
        rest = merge(base, {"@Touch.L": (0, 0, drop)})
        reach = merge(rest, {"Spine": (base.get("Spine", (0,0,0))[0] + 4, 0, 0), "Clavicle.L": (0,0,8),
                             "Head": (base.get("Head", (0,0,0))[0] + 4, 4, 0)})
        squeeze = merge(reach, {"@Touch.L": (0.0, -0.02, drop - 0.02)})
        animation(f"{prefix}tap_shoulder", 24, [(1,rest),(7,reach),(10,squeeze),(13,reach),(19,rest),(24,rest)], False)

    # --- Casualty -------------------------------------------------------------------
    # Lying on the back with the head toward the soldier's front (the fall turns him):
    # dragged by the vest, the head goes toward the rescuer.
    lying = merge(
        # D111: on the back, the torso leaning on the pack (about 26°) so hips, pack and heels
        # all touch the ground; arms on the ground beside the body (they used to
        # reach below the back and prop it up).
        {"Root": (-64,0,180), "Spine": (18,0,0), "Chest": (0,0,0), "Neck": (-55,0,0),
         "Head": (-38,0,24)},
        {"ArmUpper.L": (46,26,0), "ArmUpper.R": (44,-32,0),
         "ArmLower.L": (34,0,-26), "ArmLower.R": (40,0,30), "Hand.R": (10,0,0)},
        leg_pose("L", -40, 20, 30), leg_pose("R", -50, 36, 34),
        {"LegUpper.L": (-40,7,0), "LegUpper.R": (-50,-6,0), "!ground": True})
    # ART-012: only the procedural body has the large pack used by that inclined pose.
    # Imported bodies rest on their back; grounding uses their actual deformed mesh.
    if not PROCEDURAL:
        lying = merge(lying, {"Root": (-90,0,180), "Spine": (-12 if blue else 0,0,0), "Chest": (0,0,0),
                              "Neck": (6 if blue else 0,0,0), "Head": (6 if blue else 0,0,12),
                              "ArmUpper.L": (20,26,0), "ArmUpper.R": (20,-32,0),
                              "ArmLower.L": (10,0,-16), "ArmLower.R": (10,0,16)},
                       leg_pose("L", 8, 10, 30), leg_pose("R", 6, 14, 34),
                       {"LegUpper.L": (8,7,0), "LegUpper.R": (6,-6,0)})
    stagger = merge(aim, {"Root": (0,0,25), "Chest": (-12,4,0), "Head": (-14,0,8),
                          "Weapon": (32,0,10), "@Weapon": (0,0,-.1),
                          "ArmUpper.L": (30,10,0), "ArmUpper.R": (22,-8,0),
                          "ArmLower.L": (20,0,0), "ArmLower.R": (14,0,0)},
                    leg_pose("L", -8, 14, 0), leg_pose("R", 10, 6, 0), {"!ground": True})
    buckle = merge({"Root": (0,0,75), "Spine": (12,0,0), "Chest": (6,-8,0), "Head": (10,0,-6),
                    "Weapon": (60,-10,20), "@Weapon": (.05,.10,-.2),
                    "ArmUpper.L": (40,25,0), "ArmUpper.R": (35,-25,0),
                    "ArmLower.L": (30,0,0), "ArmLower.R": (30,0,0)},
                   leg_pose("L", -50, 95, 10), leg_pose("R", -35, 100, 20),
                   {"@Hips": (0,0,-.42), "!ground": True})
    falling = merge({"Root": (-48,0,140), "Spine": (14,0,0), "Chest": (10,0,0), "Neck": (12,0,0),
                     "Head": (8,0,10), "Weapon": (8,0,-60, "ZYX"), "@Weapon": (.25,.25,-.05),
                     "ArmUpper.L": (-10,45,0), "ArmUpper.R": (-5,-50,0),
                     "ArmLower.L": (35,0,0), "ArmLower.R": (35,0,0)},
                    leg_pose("L", -60, 70, 20), leg_pose("R", -45, 60, 20),
                    {"@Hips": (0,0,-.3), "!ground": True})
    impact = merge(lying, {"Spine": (20,0,0), "Neck": (-6,0,0), "Head": (-4,0,16),
                           "ArmUpper.L": (52,34,0), "ArmUpper.R": (44,-46,0)},
                   leg_pose("L", -20, 30, 30), leg_pose("R", -30, 44, 30))
    impact["!ground"] = True
    if not PROCEDURAL:
        impact = merge(impact, {"Spine": (6,0,0), "Neck": (0,0,0), "Head": (0,0,16)})
    animation("down", 30, [(1,aim),(4,stagger),(10,buckle),(17,falling),(23,impact),(30,lying)], False)

    def breathing(phase):
        neck = -55 if PROCEDURAL else (6 if blue else 0)
        head = -38 if PROCEDURAL else (6 if blue else 0)
        roll = 24 if PROCEDURAL else 12
        return merge(lying, {"Chest": (1.6*sin(phase),0,0), "Neck": (neck - 1.2*sin(phase),0,0),
                             "Head": (head,0,roll + 2*sin(phase/2))})
    animation("lying", 73, cycle(73, 9, breathing), True)

    def dragged(phase):
        # Pulled by the shoulders: arms trail beside the head, the head rolls, heels bump.
        s = sin(phase)
        return merge(lying, {"Chest": (8 if PROCEDURAL else 0,0,0),
                             "Neck": (-36 if PROCEDURAL else 0,0,0), "Head": (-18 if PROCEDURAL else 0,0,14*s),
                             "ArmUpper.L": (58,58,0), "ArmUpper.R": (54,-62,0),
                             "ArmLower.L": (30,0,-6*s), "ArmLower.R": (36,0,6*s)},
                     leg_pose("L", -36, 6 + 4*max(0.0, s), 40), leg_pose("R", -38, 8 + 4*max(0.0, -s), 40),
                     {"LegUpper.L": (-36 if PROCEDURAL else -4,5,0),
                      "LegUpper.R": (-38 if PROCEDURAL else -6,-5,0)})
    animation("dragged", 25, cycle(25, 4, dragged), True)

    def call_help(phase):
        # D110: the left arm up toward the sky, waving from the elbow; the head lifts to look.
        # D147: he raises the torso on the right elbow (Spine 55 instead of 18), so the hand
        # of the imported bodies, with real arm lengths, still gets above 1.1 m.
        s = sin(2*phase)
        return merge(lying, {"Root": (-64,0,180), "Spine": (55,0,0), "Chest": (4,0,0), "Neck": (-44,0,0), "Head": (-14,0,10),
                             "Clavicle.L": (0,0,-8), "ArmUpper.L": (-96,10 + 4*s,0),
                             "ArmLower.L": (12,0,-30*s), "Hand.L": (0,0,-10*s)})
    animation("call_help", 37, cycle(37, 3, call_help), True)

    # Sits up, turns onto the right knee and stands, ending in the normal stance.
    sit_up = merge(lying, {"Root": (-64,0,180), "Spine": (40,0,0), "Chest": (24,0,0), "Neck": (8,0,0), "Head": (6,0,0),
                           "ArmUpper.L": (70,20,0), "ArmUpper.R": (70,-20,0),
                           "ArmLower.L": (-10,0,0), "ArmLower.R": (-10,0,0)},
                   leg_pose("L", -40, 80, 30), leg_pose("R", -20, 40, 30), {"!ground": True})
    seated = merge({"Root": (0,0,180), "@Hips": (0,0,-.78), "Spine": (20,0,0), "Chest": (10,0,0),
                    "Head": (0,0,0),
                    "ArmUpper.L": (55,12,0), "ArmUpper.R": (55,-12,0),
                    "ArmLower.L": (-5,0,0), "ArmLower.R": (-5,0,0)},
                   leg_pose("L", -85, 100, 0), leg_pose("R", -70, 60, 10), {"!ground": True})
    # D111: the rifle stays on the ground; he gets up empty-handed and then picks it up.
    to_knee = merge(kneel_legs, empty_hands, {"Root": (0,0,95), "Spine": (24,0,0), "Chest": (10,0,0),
                                              "Head": (-4,0,0), "ArmUpper.L": (20,0,0), "ArmLower.L": (60,0,0),
                                              "!ground": True})
    rising = merge(standing_empty, leg_pose("L", -40, 50, 0), leg_pose("R", -10, 40, 6),
                   {"Root": (0,0,30), "@Hips": (0,0,-.16), "Spine": (16,0,0), "!ground": True})
    animation("get_up", 40, [(1,lying),(8,sit_up),(16,seated),(25,to_knee),(33,rising),(40,standing_empty)], False)

    # D111: kneels, takes the rifle from the ground at his right front (it lies on its side)
    # with both hands and rises with it to the low ready. Godot brings the real rifle to
    # that spot while he reaches, and hangs it from the bone from then on. D114: still
    # kneeling, he brings it from across the chest into the shoulder, and only then stands.
    on_ground = {"!weapon_world": (PICKUP_POINT, 0, 90, -8)}
    reach = merge(kneel_legs, on_ground, {"Spine": (52,0,-10), "Chest": (26,0,-8), "Neck": (8,0,0), "Head": (10,0,0),
                                          "Clavicle.R": (0,0,-16), "Clavicle.L": (0,0,18), "!ground": True})
    lift = merge(kneel_low, rifle(CARRY_POINT, 28, -15, -38), {"Spine": (14,0,0)})
    shouldering = merge(kneel_low, rifle((0.12, -0.24, 1.40), 32, -8, -18), {"Spine": (10,0,0)})
    # Halfway up: off the ground at knee height, turning from its side toward upright.
    raising = merge(kneel_legs, {"!weapon_world": ((0.22, -0.12, 0.40), 14, 50, -24)},
                    {"Spine": (34,0,-5), "Chest": (18,0,-4), "Neck": (6,0,0), "Head": (6,0,0),
                     "Clavicle.R": (0,0,-8), "Clavicle.L": (0,0,18), "!ground": True})
    animation("pickup", 46, [(1,merge(standing_empty, on_ground)),(10,reach),(14,reach),(19,raising),(25,lift),
                             (30,shouldering),(34,kneel_low),(46,low_ready)], False)

    # --- Rifle on the back (D114) ----------------------------------------------------
    # Kneeling, he lifts the rifle muzzle down in front of the right shoulder, swings it
    # round the right side and leaves it across the back, as it hangs during the care
    # actions (`slung`). The hands let go once it passes the shoulder. Played backwards in
    # Godot, he takes it off the back into the low ready.
    kneel_empty = merge(kneel_legs, empty_hands, {"Spine": (6,0,0), "Chest": (4,0,0), "Head": (2,0,0), "!ground": True})
    animation("sling", 24, [
        (1,kneel_low),
        (7,merge(kneel_low, rifle((0.20, -0.30, 1.60), 62, 0, 20))),
        (13,merge(kneel_low, rifle((0.34, 0.02, 1.66), 74, 0, 90), {"Chest": (4,0,-8)})),
        (19,merge(kneel_empty, rifle((0.12, 0.38 + SLUNG_SHIFT, 1.52), 80, 15, 150, "height"), {"Chest": (4,0,-4)})),
        (24,merge(kneel_empty, slung))], False)
    animation("kneel_slung", 41, [(1,merge(kneel_empty, slung)),
        (21,merge(kneel_empty, slung, {"Chest": (5.5,0,0), "Head": (-6,0,0)})),(41,merge(kneel_empty, slung))], True)
    animation("idle_slung", 49, cycle(49, 6, lambda phase: merge(standing_empty, slung,
        {"Chest": (2 + 1.2*sin(phase),0,0)})), True)
    # D118: trotting at the walking pace (3.5 m/s) with the rifle on the back: the empty
    # arms swing against the legs.
    def walk_slung(phase):
        s = sin(phase)
        return counter_pelvis(merge(standing_empty, gait(phase, 3.5, (WALK_FRAMES - 1) / FPS, 0.35, 0.16, 0.82, bounce=0.025, pelvis=6), {
            "Spine": (8,0,3*s), "Chest": (4,0,0),
            "ArmUpper.L": (44 - 30*s,10,0), "ArmUpper.R": (44 + 30*s,-10,0),
            "ArmLower.L": (50,0,-40), "ArmLower.R": (50,0,40)}, slung))
    animation("walk_slung", WALK_FRAMES, cycle(WALK_FRAMES, 1, walk_slung), True)

    # --- Rescuer --------------------------------------------------------------------
    bent = merge(slung, {"@Hips": (0,0,-.24), "Spine": (28,0,0), "Chest": (18,0,0), "Neck": (-10,0,0),
                         "Head": (-18,0,0)},
                 both("ArmUpper", (-18,6,0)), both("ArmLower", (40,0,8)))
    reach = merge(bent, leg_pose("L", -40, 58, 0), leg_pose("R", -28, 54, 0),
                  both("ArmUpper", (-8,4,0)), both("ArmLower", (52,0,10)), {"!ground": True})
    # D115: it starts kneeling with the rifle already on the back (`sling` comes first).
    animation("grip", 17, [(1,merge(kneel_empty, slung)),(9,merge(reach, {"Spine": (20,0,0)})),(17,reach)], False)

    def drag(phase):
        # Short backward steps in a crouch (D118: RescuePlanner.DRAG_SPEED, 1 m/s, the
        # planted foot fixed); the arms stay on the handle, the body pulls.
        s = sin(phase)
        pull = .5 + .5*cos(2*phase)
        return counter_pelvis(merge(bent, gait(phase, 1.0, 24 / FPS, 0.62, 0.07, 0.70, bounce=0.015, back=True, pelvis=3), {
            "Spine": (30 - 4*pull,0,3*s), "Chest": (16,0,0),
            "ArmUpper.L": (-14 - 4*pull,6,0), "ArmUpper.R": (-14 - 4*pull,-6,0)}))
    animation("drag", 25, cycle(25, 1, drag), True)

    # Both knees down beside the casualty, leaning over his chest; IK keeps the hands on it
    # (D113) and each compression pushes them down from the hips.
    cpr_base = merge(slung, leg_pose("L", 4, 86, 30), leg_pose("R", 4, 86, 30),
                     {"@Hips": (0,0,-.38), "Spine": (18,0,0), "Chest": (12,0,0), "Neck": (6,0,0),
                      "Head": (20,0,0)},
                     both("ArmUpper", (-30,-10,0)), both("ArmLower", (30,0,-16)), both("Hand", (-30,0,0)))
    cpr_base["!ground"] = True
    cpr_base["!keep_in_place"] = ("Reach.L", "Reach.R")
    pushed = {"@Reach.L": (0,0,-CPR_DEPTH), "@Reach.R": (0,0,-CPR_DEPTH)}
    press = merge(cpr_base, pushed, {"Spine": (22,0,0), "Chest": (14,0,0), "@Hips": (0,0,-.40)})
    animation("cpr", 12, [(1,cpr_base),(5,press),(12,cpr_base)], True)

    def treat(phase):
        # On the right knee, bent over the casualty; hands work in turn.
        s = sin(phase)
        return merge(slung, kneel_legs, {
            "Spine": (24,0,2*s), "Chest": (16,0,0), "Neck": (8,0,0), "Head": (12,0,6*s),
            "ArmUpper.L": (-24 + 9*s,8,0), "ArmUpper.R": (-24 - 9*s,-8,0),
            "ArmLower.L": (44 - 12*s,0,-10), "ArmLower.R": (44 + 12*s,0,10),
            "Hand.L": (-20,0,0), "Hand.R": (-20,0,0)})
    treat_samples = []
    for frame, pose in cycle(49, 6, treat):
        pose["!ground"] = True
        treat_samples.append((frame, pose))
    animation("treat", 49, treat_samples, True)

    for pb in RIG.pose.bones:
        pb.rotation_quaternion = (1,0,0,0)
        pb.location = (0,0,0)


def export_rifle(side):
    """D111: the rifle becomes its own GLB, placed where it sits in the rest pose (Godot
    hangs it from the `Weapon` bone with that offset). The soldier keeps no rifle mesh."""
    RIG.animation_data.action = None
    for pb in RIG.pose.bones:
        pb.rotation_quaternion = (1,0,0,0)
        pb.location = (0,0,0)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in RIFLE:
        world = ob.matrix_world.copy()
        ob.modifiers.remove(ob.modifiers["Armature"])
        ob.vertex_groups.clear()
        ob.parent = None
        ob.matrix_world = world
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"rifle_{side}.glb"), export_format="GLB", use_selection=True,
                              export_animations=False, export_materials="EXPORT", export_yup=True)
    bpy.ops.object.delete(use_global=False)
    RIFLE.clear()


def build(blue):
    global RIG
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for arm in list(bpy.data.armatures):
        bpy.data.armatures.remove(arm)
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)

    MESHES.clear()
    RIFLE.clear()
    bpy.data.orphans_purge(do_recursive=True)
    global POCKET_SHIFT, WEAPON_HEAD, BUTT_REST
    POCKET_SHIFT = (0.0, 0.0, 0.0)
    WEAPON_HEAD, BUTT_REST = (v.copy() for v in PROCEDURAL_WEAPON)
    global AIM_BODY
    AIM_BODY = dict(PROCEDURAL_AIM_BODY)
    if PROCEDURAL:
        RIG = make_rig()
        side = model(blue)
    else:
        side = imported_model(blue)
    animations(blue)
    bake_grips()
    bpy.context.scene.render.fps = FPS
    bpy.context.scene.render.engine = "BLENDER_EEVEE"
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / f"soldier_{side}.blend"))
    export_rifle(side)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"soldier_{side}.glb"), export_format="GLB",
                              export_apply=False, export_animations=True, export_nla_strips=True,
                              export_def_bones=True,
                              export_materials="EXPORT", export_yup=True)
    print(f"BUILT {side}: {len(bpy.context.scene.objects)} objects, {len(RIG.data.bones)} bones, "
          f"{len(bpy.data.actions)} actions, {OUT / f'soldier_{side}.glb'}")


build(False)
build(True)
