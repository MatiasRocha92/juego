"""JUG-015: read existing Blender sources; export simulation-only segmented volumes.

No mesh, rig, action or GLB is written. Four longitudinal body sections, muzzle
and magazine avoid the empty space filled by a single whole-rifle bounding box.
Lean phases include their measured body/shoulder transform, not logical offsets.
"""
import bpy
import json
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
result = {}


def box(points):
    low = [min(p[i] for p in points) for i in range(3)]
    high = [max(p[i] for p in points) for i in range(3)]
    return low + [high[i] - low[i] for i in range(3)]


def clip_y(polygon, limit, keep_above):
    """Clip faces, not only vertices: long triangles must fill the intervening slabs."""
    output = []
    for a, b in zip(polygon, polygon[1:] + polygon[:1]):
        inside_a = a.y >= limit if keep_above else a.y <= limit
        inside_b = b.y >= limit if keep_above else b.y <= limit
        if inside_a:
            output.append(a)
        if inside_a != inside_b:
            output.append(a.lerp(b, (limit - a.y) / (b.y - a.y)))
    return output


for side in ("blue", "red"):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / "assets/characters/source" / f"soldier_{side}.blend"))
    rig = bpy.data.objects["InfantryRig"]
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    groups = [[] for i in range(6)]
    body = []
    triangles = []
    for ob in bpy.context.scene.objects:
        if ob.type != "MESH":
            continue
        names = {g.name for g in ob.vertex_groups}
        if not names.intersection({"Weapon", "Magazine"}):
            continue
        points = [ob.matrix_world @ v.co for v in ob.data.vertices]
        if "Magazine" in names:
            groups[5].extend(points)
        elif "Muzzle" in ob.name:
            groups[4].extend(points)
        else:
            body.extend(points)
            ob.data.calc_loop_triangles()
            triangles.extend([[ob.matrix_world @ ob.data.vertices[i].co for i in triangle.vertices]
                              for triangle in ob.data.loop_triangles])
    low, high = min(p.y for p in body), max(p.y for p in body)
    for index in range(4):
        start, end = low + (high - low) * index / 4, low + (high - low) * (index + 1) / 4
        for triangle in triangles:
            polygon = clip_y(triangle, start, True)
            groups[index].extend(clip_y(polygon, end, False) if polygon else [])
    assert all(groups)
    rest_inverse = {name: rig.data.bones[name].matrix_local.inverted() for name in ("Weapon", "Magazine")}
    clips = {"aim": ["aim", "fire"], "walk_aim": ["walk_aim"], "crouch_aim": ["crouch_aim", "crouch_fire"],
             "high": ["idle_high"], "crouch_high": ["crouch_idle_high"],
             "prone_aim": ["prone_aim", "prone_fire"],
             "prone_idle_compressed": ["prone_idle_compressed"],
             "prone_raise_compressed": ["prone_raise_compressed"],
             "prone_transition": ["prone_transition"], "prone_transition_compressed": ["prone_transition_compressed"],
             "crouch_transition": ["crouch_transition"], "crouch_transition_aim": ["crouch_transition_aim"],
             "crouch_transition_compressed": ["crouch_transition_compressed"],
             "raise_compressed": ["raise_compressed"], "crouch_raise_compressed": ["crouch_raise_compressed"],
             "reload": ["reload"], "crouch_reload": ["crouch_reload"], "prone_reload": ["prone_reload"]}
    for prefix in ("", "crouch_"):
        for name in ("swap_left", "lean_right", "lean_left", "lean_right_aim", "lean_left_aim"):
            clips[prefix + name] = [prefix + name]
    profiles = {}
    for name, actions in clips.items():
        phased = name.endswith(("swap_left", "lean_right", "lean_left", "raise_compressed")) or 'transition' in name
        samples = []
        union = [[] for g in groups]
        for action_name in actions:
            action = bpy.data.actions[action_name]
            rig.animation_data.action = action
            rig.animation_data.action_slot = rig.animation_data.action_suitable_slots[0]
            # glTF/Godot retains t=0 and the first source key is at frame 1.
            # Include that held first frame so normalized time matches imported clips.
            for frame in range(0 if phased else int(action.frame_range[0]), int(action.frame_range[1]) + 1):
                bpy.context.scene.frame_set(frame)
                bpy.context.view_layer.update()
                current = []
                for index, points in enumerate(groups):
                    bone = "Magazine" if index == 5 else "Weapon"
                    deform = rig.pose.bones[bone].matrix @ rest_inverse[bone]
                    posed = []
                    for vertex in points:
                        p = deform @ vertex
                        posed.append(Vector((-p.x, p.z, p.y)))
                    current.append(box(posed))
                    if not phased:
                        union[index].extend(posed)
                if phased:
                    samples.append(current)
        if not phased:
            samples = [[box(points) for points in union]]
        # Adjacent samples unioned to enclose interpolated poses conservatively.
        if phased:
            swept = []
            for index, sample in enumerate(samples):
                pair = samples[min(index + 1, len(samples) - 1)]
                merged = []
                for a, b in zip(sample, pair):
                    start = [min(a[i], b[i]) for i in range(3)]
                    merged.append(start + [max(a[i] + a[i+3], b[i] + b[i+3]) - start[i] for i in range(3)])
                swept.append(merged)
            samples = swept
        profiles[name] = samples
    result[side] = profiles
    print("CLEARANCE", side, len(profiles), "profiles", sum(len(v) for v in profiles.values()), "samples")
path = ROOT / "content/definitions/weapons/rifle_clearance.json"
path.write_text(json.dumps(result, separators=(",", ":")), encoding="utf-8")
print("EXPORTED", path)
