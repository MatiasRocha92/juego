"""Compare previous GLB mesh, rig and animation data after an additive export.

Usage: python tools/check_character_exports.py <baseline characters directory> [--replaced a,b,...]
--replaced: clips rebuilt on purpose (JUG-056); they must exist, the rest must be unchanged.
Only standard library; checks actual exported accessors, independent of Blender.
"""
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
FORMAT = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}


def load(path):
    data = path.read_bytes()
    length, kind = struct.unpack_from("II", data, 12)
    document = json.loads(data[20:20 + length])
    offset = 20 + length
    binary_length, kind = struct.unpack_from("II", data, offset)
    return document, data[offset + 8:offset + 8 + binary_length]


def values(asset, index):
    doc, binary = asset
    a = doc["accessors"][index]
    view = doc["bufferViews"][a["bufferView"]]
    fmt = "<" + FORMAT[a["componentType"]] * WIDTH[a["type"]]
    stride = view.get("byteStride", struct.calcsize(fmt))
    start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    return [struct.unpack_from(fmt, binary, start + i * stride) for i in range(a["count"])]


def compare(a, b, label, tolerance=1e-5):
    assert len(a) == len(b), (label, len(a), len(b))
    error = max((abs(x - y) for va, vb in zip(a, b) for x, y in zip(va, vb)), default=0)
    assert error < tolerance, (label, error)
    return error


def animations(asset):
    doc, _ = asset
    result = {}
    for animation in doc["animations"]:
        channels = {}
        for channel in animation["channels"]:
            target = channel["target"]
            node = doc["nodes"][target["node"]]["name"]
            sampler = animation["samplers"][channel["sampler"]]
            channels[(node, target["path"])] = (values(asset, sampler["input"]), values(asset, sampler["output"]))
        result[animation["name"]] = channels
    return result


REPLACED = set(sys.argv[sys.argv.index("--replaced") + 1].split(",")) if "--replaced" in sys.argv else set()
report = {}
for side in ("blue", "red"):
    old_path = Path(sys.argv[1]) / f"soldier_{side}.glb"
    new_path = ROOT / "assets/characters" / f"soldier_{side}.glb"
    old, new = load(old_path), load(new_path)
    previous_meshes = {m["name"]: m for m in old[0]["meshes"]}
    current_meshes = {m["name"]: m for m in new[0]["meshes"]}
    assert previous_meshes.keys() == current_meshes.keys(), "Mesh inventory changed"
    mesh_error = 0.0
    for name, mesh in previous_meshes.items():
        before, after = mesh["primitives"], current_meshes[name]["primitives"]
        assert len(before) == len(after)
        for a, b in zip(before, after):
            assert a["attributes"].keys() == b["attributes"].keys()
            for attr in a["attributes"]:
                mesh_error = max(mesh_error, compare(values(old, a["attributes"][attr]), values(new, b["attributes"][attr]), (name, attr)))
            compare(values(old, a["indices"]), values(new, b["indices"]), (name, "indices"))
    compare(values(old, old[0]["skins"][0]["inverseBindMatrices"]), values(new, new[0]["skins"][0]["inverseBindMatrices"]), "rest rig")
    previous, current = animations(old), animations(new)
    animation_error = 0.0
    for name, channels in previous.items():
        assert name in current, name
        if name in REPLACED:
            continue
        assert channels.keys() == current[name].keys(), (name, "channel inventory changed")
        for key, (times, poses) in channels.items():
            compare(times, current[name][key][0], (name, key, "times"))
            animation_error = max(animation_error, compare(poses, current[name][key][1], (name, key, "poses")))
    rifle = f"rifle_{side}.glb"
    # A baseline without the rifle (JUG-056 backed up the soldiers only): not compared, and said so.
    rifle_same = None
    if (Path(sys.argv[1]) / rifle).exists():
        assert (Path(sys.argv[1]) / rifle).read_bytes() == (ROOT / "assets/characters" / rifle).read_bytes()
        rifle_same = True
    report[side] = {"meshes_preserved": len(previous_meshes), "old_clips_preserved": len(previous.keys() - REPLACED),
                    "replaced_clips": sorted(REPLACED & previous.keys()),
                    "added_clips": sorted(current.keys() - previous.keys()), "mesh_max_error": mesh_error,
                    "old_animation_max_error": animation_error, "rifle_byte_identical": rifle_same}
print(json.dumps(report, indent=2))
