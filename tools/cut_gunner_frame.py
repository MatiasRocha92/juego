"""JUG-299: recorta de HUD-nuevo/ejemplo-visual-MONITOR.jpeg el marco del monitor a pantalla completa (vista del artillero):
borra los rótulos pintados, apaga la tecla ARTILLERO (que guarda aparte, encendida) y deja transparente la pantalla.

  "C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" tools/cut_gunner_frame.py
"""
import numpy as np
from cut_bmis_hud import load, save, blank, feather, rounded, RNG

W, H = 2688, 1512
SCREEN = (563, 191, 2126, 1337)          # x0, y0, x1, y1 de la pantalla (con su filo blanco)
KEY_X0, KEY_X1 = 2253, 2387              # teclas de la derecha
CENTERS = [int(round(238 + i * 131.1)) for i in range(9)]
CELL_X0, CELL_X1, HALF = 2180, 2412, 64  # celda con su luz


def main():
    src = load("ejemplo-visual-MONITOR.jpeg", W, H)
    lit = src.copy()
    a, d = CENTERS[1], CENTERS[2]
    src[a - HALF:a + HALF, CELL_X0:CELL_X1] = src[d - HALF:d + HALF, CELL_X0:CELL_X1]
    # El resplandor verde sobre el fondo de la derecha.
    glow = src[a - 150:a + 150, CELL_X1:2600]
    glow[:, :, 1] = np.minimum(glow[:, :, 1], glow[:, :, [0, 2]].mean(axis=2) + 1.0)
    for i, c in enumerate(CENTERS):
        half = 30 if i == 8 else 18
        blank(src, KEY_X0 + 11, c - half, KEY_X1 - 11, c + half, 1.0)
    alpha = np.full((H, W), 255.0, np.float32)
    x0, y0, x1, y1 = SCREEN
    alpha[y0:y1, x0:x1] = 255.0 - rounded(x1 - x0, y1 - y0, 6)
    src[y0 + 3:y1 - 3, x0 + 3:x1 - 3] = 0
    save("gunner_frame", src, alpha)
    top = lit[a - 17:a - 13, KEY_X0 + 40:KEY_X1 - 40].mean(axis=(0, 1))
    bottom = lit[a + 14:a + 18, KEY_X0 + 40:KEY_X1 - 40].mean(axis=(0, 1))
    t = np.linspace(0, 1, 30)[:, None, None]
    x = np.linspace(-1, 1, KEY_X1 - KEY_X0 - 18)[None, :, None]
    lit[a - 15:a + 15, KEY_X0 + 9:KEY_X1 - 9] = (top * (1 - t) + bottom * t) * (1 - 0.06 * x * x) + RNG.normal(0, 1.0, (30, KEY_X1 - KEY_X0 - 18, 1))
    cell = lit[a - HALF:a + HALF, CELL_X0:CELL_X1]
    save("gunner_key_lit", cell, feather(cell.shape[1], cell.shape[0], 14))
    print("centros", CENTERS)


if __name__ == "__main__":
    main()
