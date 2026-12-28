"""JUG-298: iconos en color de las teclas del HUD BMIS. Recorta los de la lámina del usuario
(HUD-nuevo/MAS-ICONOS.jpeg), con el fondo de la ficha transparente, y arma con pedazos de ella los que no trae:
rampa, puerta, embarcar, humo de motor, evacuación médica, abandonar, detener, escuadrones y granadas.

Uso:
  "C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" tools/cut_bmis_icons.py
"""
import numpy as np
from cut_bmis_hud import load, save

# Fichas de la lámina: borde izquierdo y de arriba, y lo de adentro del marco.
TILE_X = [103, 290, 477, 664, 851, 1038, 1225, 1412, 1599, 1786]
TILE_Y = [267, 741, 1214, 1689]
INSET, SIDE = 9, 140
# Por fila de la lámina: columna → icono.
SHEET = {
    0: {0: "fast_march", 1: "hold_fire", 2: "fire_at_will", 3: "cqb", 4: "heal", 5: "retreat", 6: "cover", 7: "support", 8: "suppress", 9: "march_stealth"},
    1: {3: "weapon", 4: "smoke_salvo", 5: "repair", 8: "escort", 9: "dismount"},
    2: {0: "artillery", 2: "strike_drone", 5: "mortars", 6: "missile"},
    3: {0: "recon_drone", 4: "smoke", 9: "merge"},
}
GREEN, ORANGE, RED = np.array([164, 199, 132.0]), np.array([242, 158, 66.0]), np.array([226, 78, 58.0])


def tile(src, col, row):
    """La ficha con el fondo fuera: (color sin el fondo, alfa 0..1)."""
    x, y = TILE_X[col] + INSET, TILE_Y[row] + INSET
    img = src[y:y + SIDE, x:x + SIDE]
    back = np.median(img[20:-20, :14].reshape(-1, 3), axis=0)
    alpha = ((img.max(axis=2) - back.max() - 20) / 62).clip(0, 1)
    # Los remaches de las esquinas.
    for cy in (slice(0, 16), slice(-16, None)):
        for cx in (slice(0, 16), slice(-16, None)):
            alpha[cy, cx] = 0
    a = alpha[:, :, None]
    color = np.where(a > 0.02, (img - (1 - a) * back) / np.maximum(a, 0.02), img)
    return np.dstack([color.clip(0, 255), alpha * 255])


def resize(sprite, scale):
    """Escala `sprite` (RGBA) promediando 3 × 3 muestras bilineales por píxel."""
    h, w = sprite.shape[:2]
    oh, ow = max(1, round(h * scale)), max(1, round(w * scale))
    pre = sprite.copy()
    pre[:, :, :3] *= pre[:, :, 3:] / 255
    out = np.zeros((oh, ow, 4))
    for sy in (-1 / 3, 0, 1 / 3):
        for sx in (-1 / 3, 0, 1 / 3):
            y = ((np.arange(oh) + 0.5 + sy) / scale - 0.5).clip(0, h - 1)
            x = ((np.arange(ow) + 0.5 + sx) / scale - 0.5).clip(0, w - 1)
            y0, x0 = np.floor(y).astype(int), np.floor(x).astype(int)
            y1, x1 = np.minimum(y0 + 1, h - 1), np.minimum(x0 + 1, w - 1)
            fy, fx = (y - y0)[:, None, None], (x - x0)[None, :, None]
            out += (pre[y0][:, x0] * (1 - fx) + pre[y0][:, x1] * fx) * (1 - fy) + (pre[y1][:, x0] * (1 - fx) + pre[y1][:, x1] * fx) * fy
    out /= 9
    out[:, :, :3] /= np.maximum(out[:, :, 3:] / 255, 1e-3)
    return out


def paste(canvas, sprite, x, y, scale=1.0, gap=0.0):
    """Pone `sprite` con su esquina en (x, y). `gap`: borra alrededor de su silueta esos px de lo que hay debajo."""
    s = resize(sprite, scale) if scale != 1.0 else sprite
    h, w = s.shape[:2]
    if gap > 0:
        r = int(np.ceil(gap))
        big = np.pad(s[:, :, 3] / 255, r)
        grown = np.zeros_like(big)
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if dx * dx + dy * dy <= gap * gap:
                    grown = np.maximum(grown, np.roll(big, (dy, dx), axis=(0, 1)))
        blend(canvas, np.dstack([np.zeros(grown.shape + (3,)), grown * 255]), x - r, y - r, erase=True)
    blend(canvas, s, x, y)


def blend(canvas, s, x, y, erase=False):
    x, y = int(round(x)), int(round(y))
    x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + s.shape[1], SIDE), min(y + s.shape[0], SIDE)
    part = s[y0 - y:y1 - y, x0 - x:x1 - x]
    under = canvas[y0:y1, x0:x1]
    a, b = part[:, :, 3:] / 255, under[:, :, 3:] / 255
    if erase:
        under[:, :, 3:] = b * (1 - a) * 255
        return
    total = a + b * (1 - a)
    under[:, :, :3] = (part[:, :, :3] * a + under[:, :, :3] * b * (1 - a)) / np.maximum(total, 1e-3)
    under[:, :, 3:] = total * 255


def shape(points, color):
    """Polígono relleno del tamaño del icono, con los bordes suavizados y la luz de arriba de la lámina."""
    n = 4
    yy, xx = (np.mgrid[0:SIDE * n, 0:SIDE * n] + 0.5) / n
    inside = np.zeros(yy.shape, bool)
    for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
        if ay != by:
            inside ^= ((ay > yy) != (by > yy)) & (xx < (bx - ax) * (yy - ay) / (by - ay) + ax)
    alpha = inside.reshape(SIDE, n, SIDE, n).mean(axis=(1, 3))
    light = np.linspace(1.08, 0.86, SIDE)[:, None, None]
    return np.dstack([np.repeat((color * light).clip(0, 255), SIDE, axis=1), alpha * 255])


def arrow(x0, y0, x1, y1, width, head, color):
    a, b = np.array([x0, y0], float), np.array([x1, y1], float)
    d = (b - a) / np.linalg.norm(b - a)
    n = np.array([-d[1], d[0]])
    neck = b - d * head
    w, k = n * width / 2, n * head * 0.62
    return shape([tuple(p) for p in (a + w, neck + w, neck + k, b, neck - k, neck - w, a - w)], color)


def tint(sprite, color):
    """Pasa `sprite` al color dado conservando su relieve."""
    out = sprite.copy()
    level = sprite[:, :, :3].max(axis=2, keepdims=True)
    ref = np.median(level[sprite[:, :, 3] > 200])
    out[:, :, :3] = (level / ref * color).clip(0, 255)
    return out


def part(sprite, x0, y0, x1, y1):
    return sprite[y0:y1, x0:x1].copy()


def blank_canvas():
    return np.zeros((SIDE, SIDE, 4), np.float64)


def centered(sprite, margin=4):
    """Recorta lo pintado y lo centra lo más grande que entra."""
    seen = sprite[:, :, 3] > 40
    ys, xs = np.where(seen.any(axis=1))[0], np.where(seen.any(axis=0))[0]
    cut = sprite[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]
    scale = min((SIDE - 2 * margin) / max(cut.shape[:2]), 1.35)
    out = blank_canvas()
    paste(out, cut, (SIDE - cut.shape[1] * scale) / 2, (SIDE - cut.shape[0] * scale) / 2, scale)
    return out


def store(name, sprite):
    icon = centered(sprite)
    save("icon_" + name, icon[:, :, :3], icon[:, :, 3])


def main():
    src = load("MAS-ICONOS.jpeg", 2048, 2048).astype(np.float64)
    tiles = {}
    for row, names in SHEET.items():
        for col, name in names.items():
            tiles[name] = tile(src, col, row)
            store(name, tiles[name])

    # Vehículo con la rampa abajo, sin el soldado: del de desembarco.
    carrier = tiles["dismount"].copy()
    soldier = part(carrier, 78, 46, 134, 114)
    carrier[:, 82:] = 0
    carrier[104:, 60:] = 0
    ramp = shape([(60, 98), (64, 94), (106, 112), (102, 117)], GREEN)

    icon = carrier.copy()
    paste(icon, ramp, 0, 0)
    paste(icon, arrow(112, 78, 112, 48, 9, 16, ORANGE), 0, 0)
    paste(icon, arrow(112, 70, 112, 104, 9, 16, ORANGE), 0, 0)
    store("ramp", icon)

    # Embarcar: el mismo soldado, hacia adentro.
    icon = carrier.copy()
    paste(icon, ramp, 0, 0)
    foot = shape([(76, 98), (90, 98), (110, 118), (76, 118)], GREEN)[46:114, 78:134, 3] / 255
    soldier[:, :, 3] *= 1 - foot * (np.arange(46, 114)[:, None] > 100)
    paste(icon, soldier[:, ::-1], 78, 42, 1.0, 2.5)
    store("embark", icon)

    # Puerta: marco y hoja entreabierta, como la de CQB, con una flecha a cada lado.
    icon = shape([(40, 132), (40, 12), (100, 12), (100, 132), (93, 132), (93, 19), (47, 19), (47, 132)], ORANGE)
    paste(icon, shape([(52, 24), (84, 34), (84, 138), (52, 126)], ORANGE), 0, 0)
    knob = shape([(75, 82), (80, 83), (80, 93), (75, 92)], ORANGE)
    icon[:, :, 3] *= 1 - knob[:, :, 3] / 255
    paste(icon, arrow(33, 70, 4, 70, 9, 16, GREEN), 0, 0)
    paste(icon, arrow(107, 70, 136, 70, 9, 16, GREEN), 0, 0)
    store("door", icon)

    # Humo de motor: el tanque naranja echando humo por atrás.
    tank = part(tile(src, 0, 1), 0, 44, 140, 118)
    cloud = part(tiles["smoke"], 4, 8, 136, 136)
    icon = blank_canvas()
    paste(icon, tank, 14, 62, 0.9, 0)
    paste(icon, cloud[:, ::-1], -2, 8, 0.52, 2.5)
    store("engine_smoke", icon)

    # Evacuación médica: vehículo gris de orugas (el de desminado, sin el rodillo) con la cruz verde.
    tracked = part(tile(src, 7, 3), 0, 40, 126, 108)
    tracked[22:, 101:] = 0
    cross = part(tile(src, 4, 0), 10, 10, 104, 104)
    # Sin la venda, que tapa una esquina: la cruz es simétrica.
    half = cross[:, :48].copy()
    cross_full = np.concatenate([half, half[:, ::-1]], axis=1)
    icon = blank_canvas()
    paste(icon, tracked, 2, 66, 1.05)
    paste(icon, cross_full, 60, 2, 0.8, 3.5)
    store("medevac", icon)

    # Abandonar: el vehículo en llamas y uno que se aleja.
    flame = part(tile(src, 6, 1), 8, 36, 74, 122)
    runner = part(tile(src, 0, 0), 34, 18, 98, 128)
    icon = blank_canvas()
    paste(icon, tracked, -14, 70, 0.86)
    paste(icon, flame, 14, 10, 0.86, 2.5)
    paste(icon, runner, 80, 44, 0.86, 3.0)
    store("bail_out", icon)

    # Detener: señal octogonal.
    ring = lambda r: [(70 + r * np.cos(np.pi / 8 + k * np.pi / 4), 70 + r * np.sin(np.pi / 8 + k * np.pi / 4)) for k in range(8)]
    icon = shape(ring(62), RED)
    paste(icon, shape(ring(55), np.array([38, 42, 45.0])), 0, 0)
    paste(icon, shape(ring(50), RED), 0, 0)
    paste(icon, shape([(46, 46), (94, 46), (94, 94), (46, 94)], np.array([236, 232, 224.0])), 0, 0)
    store("stop", icon)

    # Marcha normal: el del repliegue, solo. Apuntando: el de adelante del asalto.
    store("march_normal", part(tile(src, 5, 0), 70, 18, 132, 128))
    store("march_aim", part(tile(src, 7, 0), 46, 48, 134, 132))

    # Rescate: la cruz y el que corre.
    icon = blank_canvas()
    paste(icon, cross_full, 0, 0, 0.72)
    paste(icon, tint(runner, GREEN), 66, 26, 1.0, 3.5)
    store("rescue", icon)

    # Entrada agresiva: la puerta con un estallido.
    icon = shape([(66, 134), (66, 8), (134, 8), (134, 134), (126, 134), (126, 16), (74, 16), (74, 134)], ORANGE)
    burst = part(tile(src, 6, 3), 24, 10, 122, 76)
    paste(icon, tint(burst, RED), 28, 36, 1.0, 3.0)
    store("breach", icon)

    # Escuadrones: tres en fila, el del repliegue.
    walker = part(tile(src, 5, 0), 70, 18, 132, 128)
    icon = blank_canvas()
    paste(icon, tint(walker, GREEN * 0.62), 0, 4, 0.92)
    paste(icon, tint(walker, GREEN * 0.8), 36, 14, 0.96, 3.0)
    paste(icon, tint(walker, GREEN), 74, 24, 1.0, 3.0)
    store("squads", icon)

    # Granada de mano: cuerpo segmentado, espoleta, palanca y anilla.
    def ellipse(cx, cy, rx, ry):
        return [(cx + rx * np.cos(t), cy + ry * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 48, endpoint=False)]
    icon = shape(ellipse(62, 88, 34, 42), ORANGE)
    for cut in ([(20, 72), (104, 72), (104, 76), (20, 76)], [(20, 98), (104, 98), (104, 102), (20, 102)],
                [(48, 40), (52, 40), (52, 134), (48, 134)], [(73, 40), (77, 40), (77, 134), (73, 134)]):
        icon[:, :, 3] *= 1 - shape(cut, ORANGE)[:, :, 3] / 255
    paste(icon, shape([(48, 42), (48, 24), (76, 24), (76, 42)], ORANGE), 0, 0, 1.0, 2.5)
    paste(icon, shape([(52, 20), (52, 12), (84, 12), (112, 62), (112, 84), (104, 84), (104, 64), (80, 20)], ORANGE), 0, 0, 1.0, 2.0)
    ring_pull = shape(ellipse(32, 26, 15, 15), GREEN)
    ring_pull[:, :, 3] *= 1 - shape(ellipse(32, 26, 9, 9), GREEN)[:, :, 3] / 255
    paste(icon, ring_pull, 0, 0)
    store("grenades", icon)


if __name__ == "__main__":
    main()
