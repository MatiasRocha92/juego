"""JUG-337: marcas de perforación (decals) hechas por cálculo, sin fotos.

  blender --background --factory-startup --python-exit-code 1 --python tools/build_damage_marks.py

hole_shell_*: proyectil (hueco limpio, labio de metal levantado, pintura saltada). hole_heat_*: misil o cohete (hueco
desparejo, chapa quemada y salpicadura en rayos). El hueco negro ocupa CORE del lado: VehicleDamageEffects da el tamaño
del decal para que mida lo que el calibre. Tres mapas cada una: color con alfa, normales y ORM; más el brillo de recién hecho.
"""
import os

import bpy
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures", "damage")
S = 256
CORE = {"shell": 0.16, "heat": 0.20}     # diámetro del hueco / lado del decal
rng = np.random.default_rng(337)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(cells, wrap=False):
    g = rng.random((cells + 1, cells + 1))
    if wrap:
        g[:, -1] = g[:, 0]
    a = np.linspace(0, cells - 1e-4, S)
    i = a.astype(int)
    f = a - i
    f = f * f * (3 - 2 * f)
    fy, fx = f[:, None], f[None, :]
    return (g[i][:, i] * (1 - fx) + g[i][:, i + 1] * fx) * (1 - fy) + (g[i + 1][:, i] * (1 - fx) + g[i + 1][:, i + 1] * fx) * fy


def around(angle, cells):
    """Ruido de una vuelta entera, según el ángulo."""
    g = rng.random(cells)
    a = (angle / (2 * np.pi) + 0.5) * cells
    i = np.floor(a).astype(int)
    f = a - i
    return g[i % cells] * (1 - f) + g[(i + 1) % cells] * f


def save(name, rgb, alpha):
    img = bpy.data.images.new(name, S, S, alpha=True)
    img.colorspace_settings.name = "sRGB"
    px = np.concatenate([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)[..., None]], 2).astype(np.float32)
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.abspath(os.path.join(OUT, name + ".png"))
    img.file_format = "PNG"
    img.save()


def lay(base, color, amount):
    return base + (np.array(color) - base) * amount[..., None]


os.makedirs(OUT, exist_ok=True)
v, u = np.mgrid[0:S, 0:S] / (S - 1) - 0.5
r = np.hypot(u, v)
ang = np.arctan2(v, u)
grain = 0.5 * noise(24) + 0.3 * noise(48) + 0.2 * noise(96)
for kind, core_d in CORE.items():
    heat = kind == "heat"
    c = core_d / 2
    wobble = (around(ang, 11) - 0.5) * (0.30 if heat else 0.10) + (around(ang, 29) - 0.5) * (0.16 if heat else 0.07)
    q = r / (c * (1 + wobble))                     # 1 = borde del hueco
    hole = step(1.04, 0.96, q)
    lip_w = 0.30 + 0.35 * around(ang, 17) * (1.3 if heat else 1.0)
    lip = step(1 + lip_w, 1 + lip_w * 0.45, q) * (1 - hole)
    chip_r = (1.75 if heat else 2.0) + 0.7 * around(ang, 13) + 0.9 * (grain - 0.5)
    chip = step(chip_r, chip_r - 0.18, q) * (1 - hole) * (1 - lip)
    primer = step(chip_r + 0.35, chip_r + 0.15, q) * (1 - hole) * (1 - lip) * (1 - chip)
    rgb = np.zeros((S, S, 3)) + 0.03
    alpha = np.zeros((S, S))
    if heat:
        # Salpicadura: rayos finos de metal y hollín, más cortados cuanto más lejos.
        spokes = around(ang, 46) * 0.6 + around(ang, 97) * 0.4
        reach = 2.4 + 2.5 * around(ang, 23)
        drops = step(0.42, 0.60, spokes + 0.35 * (grain - 0.5) - 0.05 * (q - 2)) * step(reach, reach * 0.75, q)
        soot = step(3.6 + 1.2 * around(ang, 9), 1.4, q + 1.2 * (grain - 0.5))
        rgb = lay(rgb, (0.15, 0.085, 0.06), drops)
        alpha = np.maximum(soot * 0.80, drops * 0.92)
        rgb = lay(rgb, (0.30, 0.27, 0.25), chip * (0.55 + 0.45 * grain))
        rgb = lay(rgb, (0.17, 0.11, 0.08), primer * 0.7)
    else:
        soot = step(3.3 + 1.4 * around(ang, 12), 1.6, q + 1.6 * (grain - 0.5))
        alpha = soot * 0.45
        rgb = lay(rgb, (0.27, 0.17, 0.12), primer)
        rgb = lay(rgb, (0.55, 0.54, 0.51), chip * (0.75 + 0.25 * grain))
    alpha = np.maximum.reduce([alpha, chip * 0.97, primer * 0.85, lip])
    shine = 0.42 + 0.33 * around(ang, 31) + 0.15 * grain
    rgb = lay(rgb, (1.0, 0.97, 0.92), lip) * np.where(lip > 0.01, 1 + lip * (shine - 1), 1)[..., None]
    # Adentro: negro, con la pared del espesor apenas visible en el borde de abajo (le da hondura).
    wall = hole * step(0.62, 0.97, q) * step(-0.2, 0.9, -v / np.maximum(r, 1e-4))
    rgb = rgb * (1 - hole)[..., None] + (np.array((0.17, 0.15, 0.135)) * wall[..., None]) * hole[..., None]
    alpha = np.maximum(alpha, hole)
    fade = step(0.499, 0.44, r)
    save("hole_%s_color" % kind, rgb, alpha * fade)
    high = np.where(q < 1, -1.2 * (1 - q), 0) + lip * (0.9 - 0.4 * around(ang, 19)) + chip * (-0.10 + 0.10 * grain)
    high *= c * 0.45 * fade
    gy, gx = np.gradient(high, 1.0 / (S - 1))
    n = np.stack([-gx, -gy, np.ones_like(gx)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    save("hole_%s_normal" % kind, n * 0.5 + 0.5, np.ones((S, S)))
    rough = 0.92 - 0.50 * lip - 0.32 * chip * (0.4 if heat else 1)
    metal = 0.55 * lip + 0.35 * chip * (0.4 if heat else 1)
    save("hole_%s_orm" % kind, np.stack([1 - hole, rough, metal * (1 - hole)], 2), np.ones((S, S)))
    hot = np.clip(lip + step(1.9, 1.0, q) * 0.5, 0, 1) * step(0.75, 1.0, q)
    save("hole_%s_glow" % kind, np.stack([hot, hot * 0.30, hot * 0.04], 2), np.ones((S, S)))
print("[MARCAS] listo")
