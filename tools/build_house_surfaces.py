"""JUG-306: superficies de los edificios (revoque, ladrillo, tablas, pizarra ondulada, chapa, paja, zócalo…), hechas
por código. Sin fotos ni texturas descargadas: se pueden vender.

    blender -b --factory-startup --python tools/build_house_surfaces.py -- [nombre ...]

Sale assets/buildings/surfaces/<nombre>_detail.png y <nombre>_normal.png (repetibles, sin costura).
  detail: R = brillo (0,8 = sin cambio) · G = parte que lleva el color de la casa (lo demás, el color secundario:
  junta, ladrillo bajo el revoque caído, madera bajo la pintura, óxido, musgo) · B = rugosidad
  normal: relieve (OpenGL, +Y arriba)
Los metros que cubre cada una están en TILE_M (los mismos que en game/world/house_surfaces.gd).
"""
import bpy, os, sys
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "buildings", "surfaces")
N = 1024
TILE_M = {"plaster": 3.0, "brick": 2.0, "boards": 2.0, "planks": 2.0, "slate": 2.1, "metal": 2.2, "thatch": 2.0,
          "render": 2.0, "floor": 2.0, "limewash": 3.0}
Y, X = np.mgrid[0:N, 0:N].astype(np.float64)
U, V = X / N, Y / N   # V hacia abajo


def noise(seed, low, high, slope=1.0, sx=1.0, sy=1.0):
    """Ruido que se repite sin costura: frecuencias de `low` a `high` ciclos por lado; sx, sy lo estiran. Media 0, desvío 1."""
    rng = np.random.default_rng(seed)
    fx = np.fft.fftfreq(N, 1.0 / N)[None, :] * sx
    fy = np.fft.fftfreq(N, 1.0 / N)[:, None] * sy
    f = np.hypot(fx, fy)
    amp = np.where((f >= low) & (f <= high), 1.0 / np.maximum(f, 1e-6) ** slope, 0.0)
    out = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp).real
    return (out - out.mean()) / (out.std() + 1e-9)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, r):
    """Desenfoque periódico de `r` píxeles."""
    f = np.hypot(np.fft.fftfreq(N)[None, :], np.fft.fftfreq(N)[:, None])
    return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * f * r) ** 2)).real


def cells(ids, seed):
    """Un valor 0..1 por número entero."""
    table = np.random.default_rng(seed).random(4096)
    return table[np.mod(ids, 4096).astype(int)]


def cracks(seed, count, width):
    """Grietas finas: bordes de un Voronoi torcido y repetible."""
    rng = np.random.default_rng(seed)
    pts = rng.random((count, 2))
    wu = np.mod(U + 0.012 * noise(seed + 1, 3, 40), 1.0)
    wv = np.mod(V + 0.012 * noise(seed + 2, 3, 40), 1.0)
    best = np.full((N, N), 9.0); second = best.copy()
    for p in pts:
        d = np.hypot((wu - p[0] + 0.5) % 1.0 - 0.5, (wv - p[1] + 0.5) % 1.0 - 0.5)
        second = np.where(d < best, best, np.minimum(second, d)); best = np.minimum(best, d)
    return 1.0 - step(0, width, second - best)


def brick_pattern(tile, seed):
    """Aparejo: ladrillo de 0,25 × 0,065 m con junta de 1,2 cm. Devuelve altura (0 junta, 1 ladrillo), tono y borde."""
    cols, rows = round(tile / 0.25), round(tile / 0.0769)
    r = np.floor(V * rows); shift = 0.5 * np.mod(r, 2)
    cu = np.mod(U * cols + shift, 1.0); cv = np.mod(V * rows, 1.0)
    k = np.mod(np.floor(U * cols + shift), cols) + r * 37
    wob = 0.012 * noise(seed, 20, 120)
    du = np.minimum(cu, 1 - cu) * 0.25 + wob * 0.12
    dv = np.minimum(cv, 1 - cv) * (tile / rows) + wob * 0.12
    h = step(0.003, 0.0105, np.minimum(du, dv))
    return h, cells(k, seed + 5), k


def save(name, bright, tint, rough, height, depth_m):
    """`height` en 0..1 y `depth_m`: metros de relieve."""
    os.makedirs(OUT, exist_ok=True)
    px = TILE_M[name] / N
    h = height * depth_m
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px)
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px)
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    for suffix, rgb in (("detail", np.dstack([bright, tint, rough])), ("normal", n * 0.5 + 0.5)):
        img = bpy.data.images.new(name + suffix, N, N, alpha=False)
        img.colorspace_settings.name = "Non-Color"
        rgba = np.ones((N, N, 4), np.float32); rgba[..., :3] = np.clip(rgb, 0, 1)
        img.pixels = rgba[::-1].ravel()
        img.filepath_raw = os.path.join(OUT, "%s_%s.png" % (name, suffix)); img.file_format = "PNG"; img.save()
        bpy.data.images.remove(img)
    print("@@", name, "brillo %.2f color %.2f" % (bright.mean(), tint.mean()))


def plaster():
    soft, grain = noise(1, 1, 8, 1.2), noise(2, 60, 400, 0.4)
    trowel = noise(3, 6, 60, 1.0, 1.0, 2.2)
    streak = noise(4, 5, 120, 0.9, 1.0, 14.0)
    chip_n = noise(5, 2, 60, 1.35)
    chip = step(1.92, 1.99, chip_n)                       # revoque caído: ~3 % de la pared
    edge = step(1.72, 1.92, chip_n) * (1 - chip)
    crack = cracks(6, 9, 0.0035) * step(-0.2, 0.9, noise(7, 1, 5))
    bh, tone, _ = brick_pattern(3.0, 11)
    b = 0.80 + 0.030 * soft + 0.018 * trowel + 0.012 * grain + 0.030 * streak
    b = b * (1 - 0.35 * crack) + 0.05 * edge
    b = b * (1 - chip) + chip * (0.50 + 0.24 * bh * (0.7 + 0.5 * tone))
    h = 0.75 + 0.035 * trowel + 0.012 * grain - 0.10 * crack
    h = h * (1 - chip) + chip * (0.12 + 0.28 * bh)
    save("plaster", b, 1 - chip, 0.92 + 0.02 * grain, h, 0.022)


def limewash():
    soft, trowel, grain = noise(21, 1, 6, 1.2), noise(22, 5, 50, 1.0, 1.0, 1.8), noise(23, 60, 300, 0.4)
    crack = cracks(24, 5, 0.0025) * step(0.2, 1.2, noise(25, 1, 5))
    save("limewash", (0.8 + 0.018 * soft + 0.014 * trowel) * (1 - 0.2 * crack), np.ones((N, N)), 0.94 + 0.01 * grain,
         0.6 + 0.06 * trowel + 0.01 * grain - 0.1 * crack, 0.008)


def brick():
    h, tone, k = brick_pattern(2.0, 31)
    grain, soft, streak = noise(32, 40, 400, 0.5), noise(33, 1, 7, 1.2), noise(34, 5, 90, 0.9, 1.0, 10.0)
    dark = (cells(k, 77) > 0.93) * 0.20                   # algún ladrillo pasado de cocción
    face = 0.80 + 0.20 * (tone - 0.5) - dark + 0.028 * grain + 0.025 * soft
    lime = step(1.5, 2.4, noise(35, 2, 30, 1.2)) * 0.10    # salitre
    b = h * face + (1 - h) * (0.72 + 0.03 * grain) + 0.022 * streak + lime
    save("brick", b, h, 0.90 + 0.03 * grain, 0.15 + 0.75 * h + 0.04 * grain * h, 0.009)


def boards(name="boards", vertical=False, count=16, seed=41, flake_at=1.35, depth=0.012):
    a, along = (U, V) if vertical else (V, U)
    k = np.floor(a * count); c = np.mod(a * count, 1.0)
    fibre = noise(seed, 12, 500, 0.55, 1.0 if vertical else 18.0, 18.0 if vertical else 1.0)
    soft, chip_n = noise(seed + 1, 1, 9, 1.2), noise(seed + 2, 3, 160, 0.95, 1.0 if vertical else 5.0, 5.0 if vertical else 1.0)
    gap = step(0.0, 0.05, c) * step(0.0, 0.05, 1 - c)
    tone = cells(k, seed + 3)
    joint_at = cells(k, seed + 4); joint = 1 - step(0.0012, 0.003, np.abs(np.mod(along - joint_at + 0.5, 1.0) - 0.5))
    gap = gap * (1 - joint)
    nail = np.zeros((N, N))
    for off in (-0.012, 0.012):
        for side in (0.25, 0.75):
            d = np.hypot((np.mod(along - joint_at - off + 0.5, 1.0) - 0.5) * TILE_M[name], (c - side) * TILE_M[name] / count)
            nail = np.maximum(nail, 1 - step(0.003, 0.005, d))
    flake = step(flake_at, flake_at + 0.12, chip_n + 0.35 * (1 - step(0.0, 0.16, np.minimum(c, 1 - c))) + 0.15 * soft)
    b = (0.80 + 0.12 * (tone - 0.5) + 0.018 * fibre + 0.022 * soft) * (1 - flake) + flake * (0.66 + 0.06 * fibre + 0.1 * (tone - 0.5))
    b = b * (0.38 + 0.62 * gap) * (1 - 0.45 * nail)
    h = (0.72 - 0.08 * flake + 0.02 * fibre * (0.4 + flake) + 0.1 * (tone - 0.5)) * gap
    save(name, b, 1 - flake, 0.80 + 0.12 * flake + 0.02 * fibre, h, depth)


def floor():
    boards("floor", False, 16, 61, 1.9, 0.004)


def slate():
    """Pizarra ondulada de fibrocemento: 14 ondas de 0,15 m; chapas de 1,05 m con solape abajo."""
    wave = 0.5 + 0.5 * np.cos(U * 14 * 2 * np.pi)
    rows = 2; r = np.floor(V * rows); cv = np.mod(V * rows, 1.0)
    cu = np.floor(U * 2 + 1e-6)
    sheet = cells(r * 13 + cu * 5, 81)
    lap = step(0.965, 0.985, cv)                           # borde de abajo de cada chapa, montado sobre la siguiente
    under = step(0.0, 0.03, cv)                            # sombra bajo el solape
    side = 1 - step(0.002, 0.005, np.abs(np.mod(U * 2 + 0.5, 1.0) - 0.5) / 2)
    soft, grain, streak = noise(82, 1, 9, 1.2), noise(83, 50, 400, 0.4), noise(84, 6, 160, 0.8, 1.0, 9.0)
    moss_n = noise(85, 3, 220, 0.95) + 0.5 * (1 - wave) + 0.35 * step(0.7, 1.0, cv)
    moss = step(1.55, 2.0, moss_n)
    b = 0.80 + 0.13 * (sheet - 0.5) + 0.035 * soft + 0.02 * grain + 0.04 * streak + 0.10 * (wave - 0.5)
    b = b * (0.55 + 0.45 * under) * (1 - 0.35 * side)
    b = b * (1 - moss) + moss * (0.72 + 0.10 * grain)
    nail = np.zeros((N, N))
    for at in (0.1, 0.35, 0.6, 0.85):
        d = np.hypot((np.mod(U - np.round(at * 14) / 14 + 0.5, 1) - 0.5) * 2.1, (cv - 0.93) * 1.05)
        nail = np.maximum(nail, 1 - step(0.008, 0.012, d))
    save("slate", b * (1 - 0.4 * nail), 1 - moss, 0.88 + 0.03 * grain, 0.12 + 0.62 * wave + 0.16 * cv + 0.1 * lap + 0.012 * grain, 0.05)


def metal():
    """Chapa plegada: juntas verticales cada 0,55 m, uniones horizontales alternadas, pintura gastada y óxido."""
    seams = 4; cu = np.mod(U * seams, 1.0); k = np.floor(U * seams)
    seam = np.exp(-((np.minimum(cu, 1 - cu) * 0.55) / 0.011) ** 2)
    cross_v = np.mod(V * 2 + 0.5 * np.mod(k, 2), 1.0)
    fold = np.exp(-((np.minimum(cross_v, 1 - cross_v) * 1.1) / 0.007) ** 2)
    pan = cells(k * 7 + np.floor(V * 2 + 0.5 * np.mod(k, 2)) % 2, 91)
    soft, grain, streak = noise(92, 1, 8, 1.2), noise(93, 60, 400, 0.4), noise(94, 5, 120, 0.8, 1.0, 9.0)
    dent = noise(95, 2, 9, 0.8)
    rust = step(1.35, 1.95, noise(96, 4, 220, 0.9, 1.0, 2.6) + 0.55 * np.maximum(seam, fold) + 0.25 * streak)
    b = 0.80 + 0.07 * (pan - 0.5) + 0.03 * soft + 0.03 * streak + 0.01 * grain + 0.05 * seam
    b = b * (1 - rust) + rust * (0.74 + 0.08 * grain)
    save("metal", b, 1 - rust, 0.46 + 0.42 * rust + 0.03 * soft, 0.1 + 0.8 * seam + 0.22 * fold + 0.03 * dent, 0.026)


def thatch():
    straw, fine = noise(101, 20, 500, 0.35, 1.0, 22.0), noise(102, 60, 500, 0.2, 1.0, 9.0)
    soft, clump = noise(103, 1, 8, 1.1), noise(104, 6, 40, 0.8, 1.0, 3.0)
    course = np.mod(V * 7 + 0.05 * clump, 1.0)
    edge = step(0.86, 1.0, course)
    moss = step(1.5, 2.1, noise(105, 2, 90, 1.1) + 0.2 * soft)
    b = (0.76 + 0.075 * straw + 0.03 * fine + 0.04 * soft) * (1 - 0.32 * edge)
    save("thatch", b, 1 - moss, np.full((N, N), 0.97), 0.4 + 0.07 * straw + 0.05 * clump + 0.35 * course, 0.03)


def render():
    """Zócalo: revoque grueso salpicado, con tierra pegada."""
    lumps, grain, soft = noise(111, 25, 200, 0.5), noise(112, 100, 500, 0.3), noise(113, 1, 8, 1.2)
    dirt = step(0.7, 2.2, noise(114, 2, 60, 1.1))
    crack = cracks(115, 7, 0.003) * step(0.1, 1.0, noise(116, 1, 5))
    b = (0.80 + 0.045 * lumps + 0.02 * grain + 0.035 * soft) * (1 - 0.3 * crack)
    save("render", b, 1 - 0.7 * dirt, 0.95 + 0.01 * grain, 0.5 + 0.12 * lumps + 0.03 * grain - 0.2 * crack, 0.014)


MAKE = {"plaster": plaster, "limewash": limewash, "brick": brick, "boards": boards,
        "planks": lambda: boards("planks", True, 16, 51, 1.35), "floor": floor, "slate": slate, "metal": metal,
        "thatch": thatch, "render": render}
names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for each in names or MAKE:
    MAKE[each]()
