"""JUG-019: proves that two rifle GLBs have the same geometry (tools/optimize_rifle_meshes.py
may change only UVs and materials). Plain Python, no Blender:
  python tools/compare_rifle_geometry.py <before.glb> <after.glb>

Per node: same name, mesh name and transform (TRS), and per piece the same number of
vertices and triangles and the same triangles with bit-exact positions (independent of the
order of primitives, vertices and corners; the winding is kept). Normals: largest angle
between the normals of matching corners. Exit code 1 if anything but materials/UVs differs.
"""

import json
import math
import struct
import sys
from collections import Counter

COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
FORMATS = {5121: "B", 5123: "H", 5125: "I", 5126: "f"}


def load(path):
    data = open(path, "rb").read()
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + length])
    offset = 20 + length
    binary_length = struct.unpack_from("<I", data, offset)[0]
    return doc, data[offset + 8:offset + 8 + binary_length]


def accessor(doc, binary, index):
    acc = doc["accessors"][index]
    view = doc["bufferViews"][acc["bufferView"]]
    size = COMPONENTS[acc["type"]]
    fmt = FORMATS[acc["componentType"]]
    item = struct.calcsize("<" + fmt) * size
    stride = view.get("byteStride", item)
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    return [struct.unpack_from("<" + fmt * size, binary, start + i * stride) for i in range(acc["count"])]


def pieces(path):
    doc, binary = load(path)
    out = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        mesh = doc["meshes"][node["mesh"]]
        vertices = 0
        corners = Counter()
        normals = {}
        for prim in mesh["primitives"]:
            pos = accessor(doc, binary, prim["attributes"]["POSITION"])
            nor = accessor(doc, binary, prim["attributes"]["NORMAL"])
            idx = [i[0] for i in accessor(doc, binary, prim["indices"])]
            vertices += len(pos)
            for t in range(0, len(idx), 3):
                tri = [pos[idx[t + k]] for k in range(3)]
                first = min(range(3), key=lambda k: tri[k])
                key = tuple(tri[(first + k) % 3] for k in range(3))
                corners[key] += 1
                normals.setdefault(key, [nor[idx[t + (first + k) % 3]] for k in range(3)])
        out[node["name"]] = {"mesh": mesh["name"], "trs": {k: node.get(k) for k in ("translation", "rotation", "scale", "matrix")},
                             "vertices": vertices, "triangles": sum(corners.values()), "corners": corners,
                             "normals": normals, "primitives": len(mesh["primitives"]),
                             "materials": sorted({doc["materials"][p["material"]]["name"] for p in mesh["primitives"] if "material" in p})}
    return out


def angle(a, b):
    dot = sum(x * y for x, y in zip(a, b)) / max(math.sqrt(sum(x * x for x in a) * sum(y * y for y in b)), 1e-12)
    return math.degrees(math.acos(max(-1.0, min(1.0, dot))))


def main(before_path, after_path):
    before, after = pieces(before_path), pieces(after_path)
    ok = sorted(before) == sorted(after)
    print(f"nodes before {sorted(before)} after {sorted(after)} {'OK' if ok else 'DIFFERENT'}")
    for name in sorted(set(before) & set(after)):
        b, a = before[name], after[name]
        same = {"mesh": b["mesh"] == a["mesh"], "trs": b["trs"] == a["trs"], "vertices": b["vertices"] == a["vertices"],
                "triangles": b["triangles"] == a["triangles"], "positions": b["corners"] == a["corners"]}
        worst = max((angle(n0, n1) for key, ns in b["normals"].items() if key in a["normals"]
                     for n0, n1 in zip(ns, a["normals"][key])), default=0.0)
        ok = ok and all(same.values())
        print(f"{name}: mesh {b['mesh']!r}, vertices {b['vertices']} -> {a['vertices']}, triangles {b['triangles']} -> {a['triangles']}, "
              f"primitives {b['primitives']} -> {a['primitives']}, materials {len(b['materials'])} -> {len(a['materials'])} {a['materials']}, "
              f"normals max {worst:.4f} deg, " + ", ".join(f"{k} {'same' if v else 'DIFFERENT'}" for k, v in same.items()))
    print("GEOMETRY IDENTICAL" if ok else "GEOMETRY DIFFERS")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
