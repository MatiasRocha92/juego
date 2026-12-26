# JUG-276: corteza que se repite sin costura, a partir de las tiras limpias de la textura desplegada de tree_small_02.
# Uso: blender -b --factory-startup --python tools/make_bark_tile.py -- <entrada> <salida.png> [normal]
import bpy, sys
import numpy as np
source, out = sys.argv[sys.argv.index("--") + 1:][:2]
image = bpy.data.images.load(source)
if "normal" in sys.argv:
    image.colorspace_settings.name = "Non-Color"
w, h = image.size
px = np.array(image.pixels[:], np.float32).reshape(h, w, 4)[::-1]
F = 0.03   # ancho del fundido, en partes de la textura

def cut(x0, x1, y0=0.36, y1=0.96):
    return px[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)]

def join(parts, axis):
    """Une las piezas y cierra la vuelta fundiendo cada borde con el siguiente."""
    f = int(F * w); parts = [np.moveaxis(p, axis, 0) for p in parts]
    ramp = np.linspace(0, 1, f)[:, None, None]; done = []
    for i, p in enumerate(parts):
        q = p[:-f].copy(); q[:f] = parts[i - 1][-f:] * (1 - ramp) + p[:f] * ramp
        done.append(q)
    return np.moveaxis(np.concatenate(done), 0, axis)

a, b = cut(0.055, 0.225), cut(0.32, 0.465)
if "normal" not in sys.argv:
    # Mismo brillo en todo: si no, la repetición se nota.
    mean = np.concatenate([a, b], 1)[..., :3].mean((0, 1))
    for p in (a, b):
        k = np.maximum(p[..., :3].mean((0, 2), keepdims=True), 0.05)
        p[..., :3] *= mean.mean() / k

tile = join([join([a, b, a], 1)], 0)
tile[..., 3] = 1
new = bpy.data.images.new("tile", tile.shape[1], tile.shape[0])
new.colorspace_settings.name = image.colorspace_settings.name
new.pixels = np.clip(tile, 0, 1)[::-1].ravel()
new.scale(512, 512)
new.filepath_raw = out; new.file_format = "PNG"; new.save()
print("@@ corteza", tile.shape)
