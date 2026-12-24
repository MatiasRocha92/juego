"""JUG-031: stray skin weights of the red soldier's jacket.

blender --background --factory-startup --python-exit-code 1 --python tools/fix_stray_weights.py -- [--sides red] [--dry]

A few jacket vertices (back of both shoulders and the sides at the waist) carry all their weight
on Hips while every neighbour follows Chest, Clavicle or Spine: when the torso bends or turns they
stay with the pelvis and stretch the cloth into a spike (seen behind the shoulder in `trot_aim`).
A stray vertex (at least STRAY_HIPS on Hips, its neighbours under NEIGHBOUR_HIPS on average) takes
the mean weights of its non-stray neighbours. Runs on source/soldier_<side>.blend and
soldier_<side>_lod.blend (the game GLB is exported from the second); after it, re-export the GLB
with `sh logs/jug026/reapply.sh <side>`. Already fixed vertices are no longer stray, so a second
run changes nothing.
"""
import bpy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SIDES = ARGS[ARGS.index("--sides") + 1].split(",") if "--sides" in ARGS else ["red"]
DRY = "--dry" in ARGS
STRAY_HIPS = 0.95
NEIGHBOUR_HIPS = 0.2


def weights(ob, index):
    return {ob.vertex_groups[g.group].name: g.weight for g in ob.data.vertices[index].groups if g.weight > 0.0}


def fix_mesh(ob):
    neighbours = {}
    for edge in ob.data.edges:
        a, b = edge.vertices
        neighbours.setdefault(a, set()).add(b)
        neighbours.setdefault(b, set()).add(a)
    stray = []
    for index, around in neighbours.items():
        if weights(ob, index).get("Hips", 0.0) < STRAY_HIPS:
            continue
        hips = sum(weights(ob, n).get("Hips", 0.0) for n in around) / len(around)
        if hips < NEIGHBOUR_HIPS:
            stray.append(index)
    fixed = []
    for index in stray:
        sources = [n for n in neighbours[index] if n not in stray]
        if not sources:
            continue
        mean = {}
        for n in sources:
            for name, w in weights(ob, n).items():
                mean[name] = mean.get(name, 0.0) + w / len(sources)
        total = sum(mean.values())
        fixed.append((index, round((ob.matrix_world @ ob.data.vertices[index].co).z, 3),
                      {k: round(w / total, 2) for k, w in mean.items() if w / total >= 0.01}))
        if DRY:
            continue
        for group in ob.vertex_groups:
            group.remove([index])
        for name, w in mean.items():
            group = ob.vertex_groups.get(name) or ob.vertex_groups.new(name=name)
            group.add([index], w / total, "REPLACE")
    return fixed


for side in SIDES:
    for blend in (ROOT / "assets/characters/source" / f"soldier_{side}.blend",
                  ROOT / "assets/characters/source" / f"soldier_{side}_lod.blend"):
        bpy.ops.wm.open_mainfile(filepath=str(blend))
        count = 0
        for ob in bpy.data.objects:
            if ob.type != "MESH" or not any(m.type == "ARMATURE" for m in ob.modifiers):
                continue
            fixed = fix_mesh(ob)
            count += len(fixed)
            for index, height, mean in fixed:
                print(f"STRAY {blend.name} {ob.name} v{index} at {height} m -> {mean}")
        print(f"{blend.name}: {count} vertices {'found' if DRY else 'fixed'}")
        if count and not DRY:
            bpy.context.preferences.filepaths.save_version = 0
            bpy.ops.wm.save_as_mainfile(filepath=str(blend))
