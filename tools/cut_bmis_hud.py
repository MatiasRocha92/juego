"""JUG-297: recorta de las láminas del usuario (HUD-nuevo/) las piezas del HUD BMIS y les quita el texto pintado:
marco del monitor, marco del estado de la unidad, panel de la matriz, fondo de la consola, teclas encendidas (los iconos: cut_bmis_icons.py).
Los textos y los iconos los pone el juego encima (se pueden cambiar de letra, idioma y estado).

Uso (numpy viene con Blender; ffmpeg lee y escribe las imágenes):
  "C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" tools/cut_bmis_hud.py
"""
import os
import subprocess
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "HUD-nuevo")
OUT = os.path.join(ROOT, "assets", "ui", "bmis")
RNG = np.random.default_rng(297)


def load(name, w, h):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(SRC, name), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(h, w, 3).astype(np.float32)


def save(name, rgb, alpha=None):
    h, w = rgb.shape[:2]
    if alpha is None:
        alpha = np.full((h, w), 255.0, np.float32)
    data = np.dstack([rgb, alpha]).clip(0, 255).round().astype(np.uint8)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", f"{w}x{h}", "-i", "-",
                    os.path.join(OUT, name + ".png")], input=data.tobytes(), check=True)
    print(name, w, h)


def blank(img, x0, y0, x1, y1, noise=1.2):
    """Borra lo pintado en el rectángulo: cada fila pasa del color de su borde izquierdo al del derecho."""
    left = img[y0:y1, x0 - 3:x0].mean(axis=1)
    right = img[y0:y1, x1:x1 + 3].mean(axis=1)
    k = np.ones(5) / 5
    for side in (left, right):
        for c in range(3):
            side[:, c] = np.convolve(np.pad(side[:, c], 2, mode="edge"), k, mode="valid")
    t = np.linspace(0, 1, x1 - x0)[None, :, None]
    fill = left[:, None] * (1 - t) + right[:, None] * t
    img[y0:y1, x0:x1] = fill + RNG.normal(0, noise, (y1 - y0, x1 - x0, 1))


def widen(img, x, extra):
    """Ensancha la imagen `extra` px repitiendo (interpolada) la columna `x`, donde el metal es liso."""
    a, b = img[:, x - 2:x].mean(axis=1), img[:, x:x + 2].mean(axis=1)
    t = np.linspace(0, 1, extra)[None, :, None]
    middle = a[:, None] * (1 - t) + b[:, None] * t + RNG.normal(0, 1.2, (img.shape[0], extra, 1))
    return np.concatenate([img[:, :x], middle.astype(np.float32), img[:, x:]], axis=1)


def rounded(w, h, radius, soft=1.2):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32) + 0.5
    qx = np.abs(x - w / 2) - (w / 2 - radius)
    qy = np.abs(y - h / 2) - (h / 2 - radius)
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - radius
    return (0.5 - d / soft).clip(0, 1) * 255


def feather(w, h, border):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32) + 0.5
    d = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y))
    return (d / border).clip(0, 1) * 255


# --- Monitor (lámina elemtnos-MONITOR) -------------------------------------------------------
MON_X, MON_Y, MON_W, MON_H = 673, 43, 1343, 961
CELL_Y0, PITCH, CELLS = 188.3, 83.95, 9
CELL_X0, CELL_X1 = 1868, 2012
WIDEN_AT, WIDEN = 1953, 46


def monitor():
    src = load("elemtnos-MONITOR.jpeg", 2688, 1512)
    lit = src.copy()
    half = 38
    centers = [int(round(CELL_Y0 + i * PITCH)) for i in range(CELLS)]
    # ARTILLERO viene encendido: se guarda aparte y en el marco se pone la celda apagada de DRONE.
    grow = 41
    src[centers[1] - grow:centers[1] + grow, CELL_X0:CELL_X1] = src[centers[2] - grow:centers[2] + grow, CELL_X0:CELL_X1]
    for c in centers:
        blank(src, 1919, c - 19, 1993, c + 19)
    # «ARTILLERO» llega casi al borde: el color sale de los renglones de arriba y de abajo del texto.
    top, bottom = lit[centers[1] - 13:centers[1] - 10, 1950:1956].mean(axis=(0, 1)), lit[centers[1] + 10:centers[1] + 13, 1950:1956].mean(axis=(0, 1))
    t = np.linspace(0, 1, 22)[:, None, None]
    lit[centers[1] - 11:centers[1] + 11, 1918:1994] = top * (1 - t) + bottom * t + RNG.normal(0, 1.0, (22, 76, 1))
    frame = src[MON_Y:MON_Y + MON_H, MON_X:MON_X + MON_W]
    # La pantalla: negra y sin la cuadrícula de la lámina.
    frame[158 - MON_Y:890 - MON_Y, 858 - MON_X:1830 - MON_X] = (5, 6, 6)
    frame = widen(frame, WIDEN_AT - MON_X, WIDEN)
    save("monitor_frame", frame, rounded(frame.shape[1], frame.shape[0], 34))
    cell = lit[centers[1] - half:centers[1] + half, CELL_X0:CELL_X1]
    cell = widen(cell, WIDEN_AT - CELL_X0, WIDEN)
    save("monitor_key_lit", cell, feather(cell.shape[1], cell.shape[0], 9))
    print("  centros", [c - MON_Y for c in centers], "celda x", CELL_X0 - MON_X)


# --- Estado de la unidad y matriz (ejemplo-HUD) ----------------------------------------------
def unit_panel(src):
    x, y, w, h = 1081, 1031, 933, 461
    img = src[y:y + h, x:x + w].copy()
    x0, y0, x1, y1 = 58, 40, 868, 428
    rows = np.arange(y1 - y0)
    line = 1.0 + 0.10 * np.sin(rows * 2 * np.pi / 3.0)
    glass = np.array([15.0, 12.5, 8.5])[None, None] * line[:, None, None]
    glass = np.repeat(glass, x1 - x0, axis=1) + RNG.normal(0, 0.8, (y1 - y0, x1 - x0, 1))
    mask = rounded(x1 - x0, y1 - y0, 10)[:, :, None] / 255
    img[y0:y1, x0:x1] = img[y0:y1, x0:x1] * (1 - mask) + glass * mask
    save("unit_frame", img, rounded(w, h, 26))


def portrait(src):
    """Retrato del tripulante (provisional hasta tener uno por soldado)."""
    save("portrait_crew", src[1083:1259, 1755:1942])


KEY_X = [2101, 2237, 2372, 2508]      # borde izquierdo de cada tecla
KEY_Y = [1077, 1211, 1344]            # borde de arriba
KEY_W, KEY_H = 109, 109
MAT_X, MAT_Y, MAT_W, MAT_H = 2049, 1031, 615, 461


def matrix(src):
    img = src.copy()
    pad = 10
    # BACK viene encendido: su borde se guarda aparte y en el panel se pone la tecla apagada de al lado.
    lit = src[KEY_Y[2] - pad:KEY_Y[2] + KEY_H + pad, KEY_X[0] - pad:KEY_X[0] + KEY_W + pad].copy()
    img[KEY_Y[2] - pad:KEY_Y[2] + KEY_H + pad, KEY_X[0] - pad:KEY_X[0] + KEY_W + pad] = \
        src[KEY_Y[2] - pad:KEY_Y[2] + KEY_H + pad, KEY_X[1] - pad:KEY_X[1] + KEY_W + pad]
    for x in KEY_X:
        for y in KEY_Y:
            blank(img, x + 10, y + 10, x + KEY_W - 9, y + KEY_H - 9)
    save("matrix_frame", img[MAT_Y:MAT_Y + MAT_H, MAT_X:MAT_X + MAT_W], rounded(MAT_W, MAT_H, 26))
    blank(lit, pad + 16, pad + 16, lit.shape[1] - pad - 16, lit.shape[0] - pad - 16)
    # Solo la luz: alfa por lo ámbar del borde.
    glow = (lit[:, :, 0] - lit[:, :, 2] - 12).clip(0, 110) / 110 * 255
    glow[pad + 15:-pad - 15, pad + 15:-pad - 15] = 0
    save("key_lit", np.full_like(lit, 255) * np.array([1.0, 0.72, 0.36]), glow)


def dock_base(src):
    y0, y1, w = 996, 1512, 1024
    profile = np.concatenate([src[y0:y1, 1052:1076], src[y0:y1, 2020:2044]], axis=1).mean(axis=1)
    # Metal rayado de la placa oscura de elemtos-HUD, sin su luz general.
    sheet = load("elemtos-HUD.jpeg", 2048, 2048)[110:250, 1640:1800]
    grain = sheet - sheet.mean(axis=(0, 1), keepdims=True)
    grain = np.concatenate([grain, grain[:, ::-1]], axis=1)
    grain = np.concatenate([grain, grain[::-1]], axis=0)
    reps = (int(np.ceil((y1 - y0) / grain.shape[0])), int(np.ceil(w / grain.shape[1])), 1)
    grain = np.tile(grain, reps)[:y1 - y0, :w]
    img = profile[:, None] + grain * 0.3
    alpha = np.full((y1 - y0, w), 255.0)
    bright = profile.mean(axis=1)
    print("  borde de arriba (brillo por fila)", bright[:16].round())
    save("dock_base", img[8:], alpha[8:])


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    monitor()
    hud = load("ejemplo-HUD.jpeg", 2688, 1512)
    unit_panel(hud)
    portrait(hud)
    matrix(hud)
    dock_base(hud)
