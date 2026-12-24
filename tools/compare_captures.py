"""JUG-019: compares two folders of Godot captures with the same file names (before/after).
Uses Blender's Python (numpy and image loading, nothing to install):
  blender --background --factory-startup --python-exit-code 1 --python tools/compare_captures.py -- <before> <after> <out> [--zoom x0,y0,x1,y1,scale name ...]

For each PNG present in both: mean and max channel difference (0-255), pixels changed by more
than 8, and <out>/cmp_<name>.png = before | after | difference x8. With --zoom, also a crop
(pixel box from the top-left, enlarged `scale` times, nearest) of before | after for the named
file: <out>/zoom_<name>_<x0>_<y0>.png.
"""

import bpy
import json
import sys
from pathlib import Path

import numpy as np

ARGS = sys.argv[sys.argv.index("--") + 1:]
BEFORE, AFTER, OUT = (Path(a) for a in ARGS[:3])
ZOOMS = []
rest = ARGS[3:]
while rest:
    if rest[0] == "--zoom":
        ZOOMS.append((rest[1], rest[2]))
        rest = rest[3:]
    else:
        rest = rest[1:]


def load(path):
    image = bpy.data.images.load(str(path.resolve()))
    w, h = image.size
    pixels = np.empty(w * h * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    # Blender rows go up: flip to top-left origin.
    return pixels.reshape(h, w, 4)[::-1, :, :3]


def save(array, path):
    h, w = array.shape[:2]
    image = bpy.data.images.new(path.stem, w, h, alpha=False)
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(array, 0.0, 1.0)
    image.pixels.foreach_set(rgba[::-1].ravel())
    image.filepath_raw = str(path.resolve())
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


OUT.mkdir(parents=True, exist_ok=True)
report = {}
for before_file in sorted(BEFORE.glob("*.png")):
    after_file = AFTER / before_file.name
    if not after_file.exists():
        continue
    a, b = load(before_file), load(after_file)
    if a.shape != b.shape:
        report[before_file.name] = "different size"
        continue
    diff = np.abs(a - b) * 255.0
    report[before_file.name] = {"mean": round(float(diff.mean()), 3), "max": round(float(diff.max()), 1),
                                "pixels_over_8": int((diff.max(axis=2) > 8).sum())}
    save(np.concatenate([a, b, np.clip(diff / 255.0 * 8.0, 0, 1)], axis=1), OUT / f"cmp_{before_file.stem}.png")
for name, box in ZOOMS:
    x0, y0, x1, y1, scale = (int(v) for v in box.split(","))
    a, b = load(BEFORE / name)[y0:y1, x0:x1], load(AFTER / name)[y0:y1, x0:x1]
    pair = np.concatenate([a, np.ones((a.shape[0], 2, 3)), b], axis=1)
    save(pair.repeat(scale, axis=0).repeat(scale, axis=1), OUT / f"zoom_{Path(name).stem}_{x0}_{y0}.png")
print("COMPARE_CAPTURES", json.dumps(report, indent=1))
(OUT / "compare.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
