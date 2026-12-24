# JUG-238: convierte cuadros de una simulación VDB (EmberGen, JangaFX, CC0) a un bloque crudo que Godot carga como
# ImageTexture3D (tools/vdb/raw_to_texture3d.gd). Se corre con el Python de Blender (trae numpy y openvdb):
#   "C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" tools/vdb/vdb_to_raw.py <carpeta_vdb> <salida.raw> [bloque]
# Dominio: cubo de 224 vóxeles (x 33..257, y 41..265, z 0..224 del VDB; z es arriba; ahí entra todo lo que se mueve hasta
# el cuadro 93), promedio en bloques de 2 → 112³ (JUG-240; antes cubo de 256 en bloques de 4 → 64³).
# Cuadros 0, 3, …, 93 (32: hasta que se apagan las llamas). Canales por vóxel (8 bits): R = densidad (humo/hollín),
# G = llamas; guardados con raíz cuadrada (más precisión en lo poco) y normalizados por el máximo de toda la animación.
# Salida: cabecera de 16 bytes ('VDB3', ancho, alto, cuadros como int32; el alto es el eje de arriba) y después los
# cuadros uno tras otro, cada uno como capas z (de abajo arriba en el juego: eje vertical) de filas y × x.
import sys, os, glob, struct
import numpy as np
import openvdb

# JUG-242: opciones para otras simulaciones (por defecto, la «Ground Explosion»):
#   --lo x,y,z  --size N  --frames inicio:fin:paso  --norm densidad,llamas
SRC = sys.argv[1]
OUT = sys.argv[2]
BLOCK = int(sys.argv[3]) if len(sys.argv) > 3 and not sys.argv[3].startswith('--') else 2
def opt(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
LO = tuple(int(v) for v in opt('--lo', '33,41,0').split(','))
SIZE = int(opt('--size', '224'))
_fr = [int(v) for v in opt('--frames', '0:96:3').split(':')]
FRAMES = list(range(_fr[0], _fr[1], _fr[2]))
_norm = [float(v) for v in opt('--norm', '0.881,5.765').split(',')]
RES = SIZE // BLOCK

def dense(grid):
    a = np.zeros((SIZE, SIZE, SIZE), dtype=np.float32)
    grid.copyToArray(a, ijk=LO)
    return a

def down(a):
    return a.reshape(RES, BLOCK, RES, BLOCK, RES, BLOCK).mean(axis=(1, 3, 5))

files = {int(os.path.splitext(p)[0].split('_')[-1]): p for p in glob.glob(os.path.join(SRC, '*.vdb'))}
dens = []
flam = []
for f in FRAMES:
    grids, _ = openvdb.readAll(files[f])
    by = {g.name: g for g in grids}
    d = down(dense(by['density'])) if 'density' in by else np.zeros((RES,) * 3, np.float32)
    fl = down(dense(by['flames'])) if 'flames' in by else np.zeros((RES,) * 3, np.float32)
    dens.append(d)
    flam.append(fl)
    print('cuadro', f, 'densidad máx %.3f llamas máx %.3f' % (d.max(), fl.max()))
# Escala fija: los máximos que dio la versión de 64³ (con bloques de 2 los picos suben y se recortan), así el shader
# mantiene la calibración de brillo y densidad.
dmax = _norm[0]
fmax = _norm[1]
with open(OUT, 'wb') as out:
    out.write(b'VDB3')
    out.write(struct.pack('<iii', RES, RES, len(FRAMES)))
    for d, fl in zip(dens, flam):
        r = np.sqrt(np.clip(d / dmax, 0.0, 1.0))
        g = np.sqrt(np.clip(fl / fmax, 0.0, 1.0))
        # VDB [x, y, z(arriba)] → juego [capa = arriba, fila = y, columna = x].
        rg = np.stack([r, g], axis=-1).transpose(2, 1, 0, 3)
        out.write((rg * 255.0 + 0.5).astype(np.uint8).tobytes())
print('máximos: densidad %.3f llamas %.3f; %d cuadros de %d^3 -> %s' % (dmax, fmax, len(FRAMES), RES, OUT))
