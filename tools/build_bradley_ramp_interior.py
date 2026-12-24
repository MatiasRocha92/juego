"""JUG-225: rampa trasera que se abre y compartimento de tropas del Bradley M3A3.

Uso (desde la raíz del proyecto, después de tools/prepare_bradley_m3a3.py):
  blender --background --factory-startup --python-exit-code 1 --python tools/build_bradley_ramp_interior.py
  ... -- --out <carpeta>   (escribe en otra carpeta, para revisar)

Lee SOLO `assets/vehicles/blue/bradley_m3a3/source/bradley_m3a3_review.blend` (lo que dejó el script
de preparación, sin tocarlo) y escribe:
  bradley_m3a3.glb   el mismo vehículo con:
                     - Hull/Ramp: la rampa trasera (placa inclinada, puerta de personal, detalles de afuera
                       y el forro de adentro) como nodo propio, pivote en la bisagra de abajo, giro en X;
                     - el hueco de la rampa abierto en la chapa trasera del casco, con marco y jambas;
                     - Hull/Interior: el compartimento de tropas (piso, paredes, estantes sobre los
                       guardabarros, mamparo de la torreta, 8 asientos, cajas de munición, misiles TOW de
                       repuesto, extintor y marco de la escotilla de carga);
                     - Hull/Interior/InteriorCeiling: el techo de adentro con las luces (aparte, para
                       poder ocultarlo y mirar desde arriba).
  rig.json           se le agregan "ramp" y "troop_compartment" (y los nodos nuevos); lo demás queda.
  source/            atlas con los colores nuevos (*_jug225.png), informe y .blend de revisión.

Colores nuevos: celdas lisas en la parte libre del atlas (filas 330+ de 512); las celdas existentes
no cambian. Interior verde espuma de mar (Seafoam Green 24533, TB 43-0209) y piso antideslizante.

Ejes: se trabaja en Blender (Z arriba, frente +Y) y se informa en ejes de Godot:
  godot = (blender.x, blender.z, -blender.y). Derecha = +X, arriba = +Y, frente = -Z.
"""

import bmesh
import bpy
import importlib.util
import json
import math
import os
import struct
import sys

import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DEFAULT_OUT = os.path.join(ROOT, "assets", "vehicles", "blue", "bradley_m3a3")
REVIEW_BLEND = os.path.join(DEFAULT_OUT, "source", "bradley_m3a3_review.blend")

_spec = importlib.util.spec_from_file_location("prepare_bradley", os.path.join(ROOT, "tools", "prepare_bradley_m3a3.py"))
prep = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(prep)

ATLAS = 512

# ---- medidas del compartimento (Blender: y negativo = atrás) ----------------------------------
FLOOR_Z = 0.50          # piso de adentro (el fondo del casco está en 0,423)
CEIL_Z = 1.80           # techo de adentro (el techo del casco está en 1,85–1,88)
WALL_X = 0.92           # paredes bajas (el casco bajo, entre las orugas, mide ±1,021)
SHELF_Z = 1.26          # estante sobre los guardabarros (debajo, la oruga llega a 1,23)
UPPER_X = 1.40          # pared alta (el casco alto mide ±1,596)
CHAMFER_Z = 1.45        # desde aquí la pared alta se cierra hacia el techo (el casco tiene chaflán)
CEIL_HALF = 1.10        # medio ancho del techo en la parte ancha
Y_FRONT = -0.80         # mamparo de la torreta (canasta)
Y_WIDE = -2.50          # desde aquí hacia adelante el compartimento se ensancha sobre los guardabarros
APERTURE_X = 0.80       # medio ancho del hueco de la rampa
APERTURE_TOP = 1.62     # alto del hueco (desde el piso)
FRAME_DEPTH = 0.08      # espesor de la chapa trasera alrededor del hueco (jambas)
# Chapa trasera del casco (perfil en y-z de la cara que se recorta, |x| <= 1,021).
REAR_X = 1.021
REAR_PROFILE = [(0.423, -2.643), (0.958, -2.81), (1.353, -2.907), (1.672, -3.032), (1.88, -3.108)]
REAR_CUT_TOP = 1.672    # se recorta la chapa hasta aquí; la franja de arriba (1,672–1,88) queda
# Rampa: piezas del casco que son la rampa (placa, puerta, mirillas, caja de afuera).
RAMP_BOX = ((-0.95, 0.95), (-3.16, -2.60), (0.45, 1.78))
HINGE = Vector((0.0, -2.745, 0.47))   # eje de la bisagra (Blender); en Godot (0, 0,47, 2,745)
GROUND_Z = 0.0
EXTRA_OPEN_DEG = 12.0   # más allá del apoyo en llano, para suelo más bajo detrás del vehículo
EXIT_BEYOND_M = 0.6     # punto de salida/entrada: esto detrás de la punta de la rampa apoyada
SEAT_PITCH = 0.45
SEAT_Y = [-2.38, -1.93, -1.48, -1.03]   # centro de cada asiento a lo largo (de atrás hacia adelante)
SEAT_HEIGHT = 0.40      # alto del asiento sobre el piso
SEAT_DEPTH = 0.42

# ---- colores nuevos (sRGB) y su rugosidad / emisión -------------------------------------------
COLORS = {
    "seafoam": ((0.62, 0.75, 0.66), 0.85, 0.0),     # paredes y techo: Seafoam Green 24533
    "seafoam_dark": ((0.50, 0.60, 0.53), 0.85, 0.0), # mamparo, forro de la rampa
    "floor": ((0.36, 0.42, 0.38), 0.95, 0.0),       # piso: compuesto antideslizante bajo el verde
    "seat": ((0.10, 0.10, 0.10), 0.9, 0.0),         # tapizado
    "frame": ((0.30, 0.31, 0.30), 0.6, 0.0),        # caños y marcos
    "ammo": ((0.27, 0.30, 0.19), 0.8, 0.0),         # cajas de munición (verde oliva)
    "tow": ((0.42, 0.41, 0.29), 0.8, 0.0),          # tubos de misiles TOW
    "light": ((0.95, 0.95, 0.86), 0.5, 4.0),        # luces de techo (emisivas)
    "red": ((0.62, 0.08, 0.06), 0.6, 0.0),          # extintor
    "dark": ((0.06, 0.06, 0.06), 0.9, 0.0),         # rendijas, contorno de la puerta
}
CELL_PX = 8
CELL_ROW_Y = 340        # fila (Blender: 0 abajo) de las celdas nuevas


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = DEFAULT_OUT
    if "--out" in argv:
        out = os.path.abspath(argv[argv.index("--out") + 1])
    return out


def to_godot(v):
    return [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]


def rear_y(z):
    """y de la chapa trasera a la altura z (interpolación del perfil)."""
    pts = REAR_PROFILE
    if z <= pts[0][0]:
        return pts[0][1]
    for (z0, y0), (z1, y1) in zip(pts[:-1], pts[1:]):
        if z <= z1:
            return y0 + (y1 - y0) * (z - z0) / (z1 - z0)
    return pts[-1][1]


def rear_breaks(z0, z1):
    """Alturas de quiebre del perfil entre z0 y z1 (incluidas las puntas)."""
    zs = [z0] + [z for z, _ in REAR_PROFILE if z0 < z < z1] + [z1]
    return zs


# ---------------------------------------------------------------- atlas

def add_color_cells(material):
    """Pinta las celdas nuevas en la parte libre de los tres atlas. Devuelve {clave: (u, v)}."""
    nt = material.node_tree
    imgs = {}
    for n in nt.nodes:
        if n.type == "TEX_IMAGE" and n.image is not None:
            imgs[n.image.name] = n.image
    color = imgs["bradley_atlas_color"]
    orm = imgs["bradley_atlas_orm"]
    emis = imgs["bradley_atlas_emission"]
    arrays = {}
    for img in (color, orm, emis):
        px = np.empty(ATLAS * ATLAS * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        arrays[img.name] = px.reshape(ATLAS, ATLAS, 4)
    used = arrays[color.name][..., 3] > 0.01
    uvs = {}
    pad = 2
    for i, (key, (rgb, rough, em)) in enumerate(COLORS.items()):
        x0 = 8 + i * (CELL_PX + 2 * pad + 4)
        y0 = CELL_ROW_Y
        sl = (slice(y0 - pad, y0 + CELL_PX + pad), slice(x0 - pad, x0 + CELL_PX + pad))
        if used[sl].any():
            raise RuntimeError("la celda %s pisa una celda usada del atlas" % key)
        lin = [srgb_to_linear(c) for c in rgb] if color.colorspace_settings.name != "sRGB" else list(rgb)
        arrays[color.name][sl] = np.array(lin + [1.0], dtype=np.float32)
        arrays[orm.name][sl] = np.array([1.0, rough, 0.0, 1.0], dtype=np.float32)
        e = [c * min(em, 1.0) for c in rgb] if em > 0 else [0.0, 0.0, 0.0]
        arrays[emis.name][sl] = np.array(e + [1.0], dtype=np.float32)
        uvs[key] = ((x0 + CELL_PX / 2.0) / ATLAS, (y0 + CELL_PX / 2.0) / ATLAS)
    for img in (color, orm, emis):
        img.pixels.foreach_set(arrays[img.name].ravel())
        img.update()
    return uvs, (color, orm, emis)


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def save_atlas(images, src_dir):
    for img in images:
        path = os.path.join(src_dir, img.name + "_jug225.png")
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        img.filepath = path


# ---------------------------------------------------------------- geometría nueva

class Builder:
    """Junta polígonos con un color del atlas por cara (UV degenerada en el centro de la celda)."""

    def __init__(self, uvs):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.uvs = uvs

    def poly(self, verts, key, want):
        """Polígono con la normal hacia `want` (se da vuelta si hace falta)."""
        vs = [Vector(v) for v in verts]
        n = Vector()
        for a, b in zip(vs, vs[1:] + vs[:1]):
            n.x += (a.y - b.y) * (a.z + b.z)
            n.y += (a.z - b.z) * (a.x + b.x)
            n.z += (a.x - b.x) * (a.y + b.y)
        if n.dot(Vector(want)) < 0:
            vs.reverse()
        f = self.bm.faces.new([self.bm.verts.new(v) for v in vs])
        uv = self.uvs[key] if isinstance(key, str) else key
        for l in f.loops:
            l[self.uv].uv = uv
        return f

    def box(self, mn, mx, key, skip=()):
        mn, mx = Vector(mn), Vector(mx)
        c = (mn + mx) / 2.0
        x0, y0, z0 = mn
        x1, y1, z1 = mx
        faces = {
            "-x": [(x0, y0, z0), (x0, y1, z0), (x0, y1, z1), (x0, y0, z1)],
            "+x": [(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)],
            "-y": [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)],
            "+y": [(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)],
            "-z": [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)],
            "+z": [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],
        }
        dirs = {"-x": (-1, 0, 0), "+x": (1, 0, 0), "-y": (0, -1, 0), "+y": (0, 1, 0), "-z": (0, 0, -1), "+z": (0, 0, 1)}
        for k, vs in faces.items():
            if k not in skip:
                self.poly(vs, key, dirs[k])

    def prism(self, a, b, radius, sides, key, phase=0.0):
        """Prisma de `sides` lados del punto a al b (tubos), con tapas."""
        a, b = Vector(a), Vector(b)
        axis = (b - a).normalized()
        ref = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((1, 0, 0))
        u = axis.cross(ref).normalized()
        w = axis.cross(u).normalized()
        ra, rb = [], []
        for k in range(sides):
            t = phase + 2 * math.pi * k / sides
            off = (u * math.cos(t) + w * math.sin(t)) * radius
            ra.append(a + off)
            rb.append(b + off)
        for k in range(sides):
            q = [ra[k], ra[(k + 1) % sides], rb[(k + 1) % sides], rb[k]]
            mid = (q[0] + q[1]) / 2.0 - a
            self.poly(q, key, mid - axis * mid.dot(axis))
        self.poly(ra, key, -axis)
        self.poly(rb, key, axis)

    def to_object(self, name, material):
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:], quad_method="BEAUTY", ngon_method="EAR_CLIP")
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        me.materials.append(material)
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def build_shell(b, hull_uv):
    """Recorte de la chapa trasera: marco de afuera (color del casco), jambas y el forro de adentro."""
    ax, at, fz = APERTURE_X, APERTURE_TOP, FLOOR_Z
    back = Vector((0, -1, 0))

    def outer(x, z):
        return (x, rear_y(z), z)

    def inner(x, z):
        return (x, rear_y(z) + FRAME_DEPTH, z)

    # Marco de afuera, en el plano de la chapa (franjas partidas en los quiebres del perfil).
    def band(x0, x1, z0, z1, fn, key, want):
        zs = rear_breaks(z0, z1)
        for za, zb in zip(zs[:-1], zs[1:]):
            b.poly([fn(x0, za), fn(x1, za), fn(x1, zb), fn(x0, zb)], key, want)

    band(-REAR_X, REAR_X, REAR_PROFILE[0][0], fz, outer, hull_uv, back)
    band(-REAR_X, -ax, fz, at, outer, hull_uv, back)
    band(ax, REAR_X, fz, at, outer, hull_uv, back)
    band(-REAR_X, REAR_X, at, REAR_CUT_TOP, outer, hull_uv, back)
    # Jambas (espesor de la chapa) alrededor del hueco.
    for z0, z1 in zip(rear_breaks(fz, at)[:-1], rear_breaks(fz, at)[1:]):
        b.poly([outer(-ax, z0), inner(-ax, z0), inner(-ax, z1), outer(-ax, z1)], hull_uv, (1, 0, 0))
        b.poly([outer(ax, z0), inner(ax, z0), inner(ax, z1), outer(ax, z1)], hull_uv, (-1, 0, 0))
    b.poly([outer(-ax, at), outer(ax, at), inner(ax, at), inner(-ax, at)], hull_uv, (0, 0, -1))
    b.poly([outer(-ax, fz), outer(ax, fz), inner(ax, fz), inner(-ax, fz)], "floor", (0, 0, 1))
    # Cara de adentro de la chapa (mira hacia adelante) alrededor del hueco.
    fwd = Vector((0, 1, 0))
    band(-WALL_X, -ax, fz, at, inner, "seafoam", fwd)
    band(ax, WALL_X, fz, at, inner, "seafoam", fwd)
    band(-WALL_X, WALL_X, at, CEIL_Z, inner, "seafoam", fwd)


def build_liner(b, ceiling):
    """Piso, paredes, estantes y mamparo (normales hacia adentro). `ceiling` recibe el techo."""
    fz, cz, w = FLOOR_Z, CEIL_Z, WALL_X
    y_floor_rear = rear_y(fz) + FRAME_DEPTH
    # Piso.
    b.poly([(-w, y_floor_rear, fz), (w, y_floor_rear, fz), (w, Y_FRONT, fz), (-w, Y_FRONT, fz)], "floor", (0, 0, 1))
    for side in (-1, 1):
        x = side * w
        inward = (-side, 0, 0)
        # Pared baja: tramo angosto de atrás (hasta el techo) + tramo ancho (hasta el estante).
        zs = rear_breaks(fz, cz)
        rear_edge = [(x, rear_y(z) + FRAME_DEPTH, z) for z in zs]
        b.poly(rear_edge + [(x, Y_WIDE, cz), (x, Y_WIDE, fz)], "seafoam", inward)
        b.poly([(x, Y_WIDE, fz), (x, Y_FRONT, fz), (x, Y_FRONT, SHELF_Z), (x, Y_WIDE, SHELF_Z)], "seafoam", inward)
        # Estante sobre el guardabarros.
        ux = side * UPPER_X
        b.poly([(x, Y_WIDE, SHELF_Z), (ux, Y_WIDE, SHELF_Z), (ux, Y_FRONT, SHELF_Z), (x, Y_FRONT, SHELF_Z)], "seafoam_dark", (0, 0, 1))
        # Pared alta y chaflán.
        b.poly([(ux, Y_WIDE, SHELF_Z), (ux, Y_FRONT, SHELF_Z), (ux, Y_FRONT, CHAMFER_Z), (ux, Y_WIDE, CHAMFER_Z)], "seafoam", inward)
        cx = side * CEIL_HALF
        b.poly([(ux, Y_WIDE, CHAMFER_Z), (ux, Y_FRONT, CHAMFER_Z), (cx, Y_FRONT, cz), (cx, Y_WIDE, cz)], "seafoam", (-side, 0, -1))
        # Cara que mira atrás donde empieza la parte ancha.
        b.poly([(x, Y_WIDE, SHELF_Z), (ux, Y_WIDE, SHELF_Z), (ux, Y_WIDE, CHAMFER_Z), (cx, Y_WIDE, cz), (x, Y_WIDE, cz)], "seafoam", (0, -1, 0))
    # Mamparo de adelante (canasta de la torreta).
    section = [(-w, fz), (w, fz), (w, SHELF_Z), (UPPER_X, SHELF_Z), (UPPER_X, CHAMFER_Z), (CEIL_HALF, cz),
               (-CEIL_HALF, cz), (-UPPER_X, CHAMFER_Z), (-UPPER_X, SHELF_Z), (-w, SHELF_Z)]
    b.poly([(x, Y_FRONT, z) for x, z in section], "seafoam", (0, -1, 0))
    # Techo (otro objeto): parte angosta de atrás y parte ancha.
    y_ceil_rear = rear_y(cz) + FRAME_DEPTH
    ceiling.poly([(-w, y_ceil_rear, cz), (w, y_ceil_rear, cz), (w, Y_WIDE, cz), (-w, Y_WIDE, cz)], "seafoam", (0, 0, -1))
    ceiling.poly([(-CEIL_HALF, Y_WIDE, cz), (CEIL_HALF, Y_WIDE, cz), (CEIL_HALF, Y_FRONT, cz), (-CEIL_HALF, Y_FRONT, cz)], "seafoam", (0, 0, -1))


def build_props(b, ceiling):
    """Asientos, munición, misiles, extintor, rejilla de la canasta, escotilla y luces. Devuelve los asientos."""
    fz, w = FLOOR_Z, WALL_X
    seats = []
    for side in (-1, 1):
        for yc in SEAT_Y:
            hw = 0.20
            wall = side * w
            inner_x = side * (w - SEAT_DEPTH)
            lo_x, hi_x = sorted((wall, inner_x))
            # Asiento colgado de la pared: almohadón, respaldo, cabezal y dos patas al piso.
            b.box((lo_x, yc - hw, fz + SEAT_HEIGHT - 0.07), (hi_x, yc + hw, fz + SEAT_HEIGHT), "seat")
            bx = sorted((wall, wall - side * 0.07))
            b.box((bx[0], yc - hw, fz + SEAT_HEIGHT), (bx[1], yc + hw, fz + 0.92), "seat")
            b.box((bx[0], yc - 0.11, fz + 0.94), (bx[1], yc + 0.11, fz + 1.10), "seat")
            leg_x = sorted((inner_x + side * 0.05, inner_x + side * 0.09))
            for dy in (-hw + 0.03, hw - 0.07):
                b.box((leg_x[0], yc + dy, fz), (leg_x[1], yc + dy + 0.04, fz + SEAT_HEIGHT - 0.07), "frame")
            pos = Vector((side * (w - SEAT_DEPTH * 0.5), yc, fz + SEAT_HEIGHT))
            seats.append({"pos": pos, "side": side})
    # Cajas de munición de 25 mm sobre el estante izquierdo (dos filas, la de atrás más alta).
    y = Y_WIDE + 0.06
    while y + 0.30 < Y_FRONT - 0.04:
        b.box((-UPPER_X + 0.04, y, SHELF_Z), (-UPPER_X + 0.24, y + 0.30, SHELF_Z + 0.20), "ammo")
        b.box((-UPPER_X + 0.26, y, SHELF_Z), (-UPPER_X + 0.44, y + 0.30, SHELF_Z + 0.16), "ammo")
        y += 0.33
    # Misiles TOW de repuesto sobre el estante derecho (el M3 lleva su estante de TOW a la derecha), y
    # cajas de 7,62 mm delante.
    for k, x in enumerate((UPPER_X - 0.13, UPPER_X - 0.36)):
        b.prism((x, Y_WIDE + 0.05, SHELF_Z + 0.115), (x, Y_WIDE + 1.21, SHELF_Z + 0.115), 0.11, 6, "tow", math.pi / 6)
        b.box((x - 0.12, Y_WIDE + 0.20, SHELF_Z), (x + 0.12, Y_WIDE + 0.26, SHELF_Z + 0.02), "frame")
        b.box((x - 0.12, Y_WIDE + 1.00, SHELF_Z), (x + 0.12, Y_WIDE + 1.06, SHELF_Z + 0.02), "frame")
    y = Y_WIDE + 1.30
    while y + 0.25 < Y_FRONT - 0.04:
        b.box((UPPER_X - 0.46, y, SHELF_Z), (UPPER_X - 0.04, y + 0.25, SHELF_Z + 0.17), "ammo")
        y += 0.28
    # Extintor en el mamparo, a la izquierda.
    b.prism((-0.80, Y_FRONT - 0.09, fz + 0.30), (-0.80, Y_FRONT - 0.09, fz + 0.75), 0.075, 8, "red")
    b.box((-0.86, Y_FRONT - 0.02, fz + 0.45), (-0.74, Y_FRONT, fz + 0.60), "frame")
    # Rejilla de la canasta de la torreta (en el mamparo, al medio) y dos barras.
    b.box((-0.62, Y_FRONT - 0.03, fz + 0.06), (0.66, Y_FRONT, CEIL_Z - 0.10), "seafoam_dark", skip=("+y",))
    for x in (-0.40, 0.03, 0.46):
        b.box((x - 0.02, Y_FRONT - 0.06, fz + 0.06), (x + 0.02, Y_FRONT - 0.03, CEIL_Z - 0.10), "frame", skip=("+y",))
    b.box((-0.62, Y_FRONT - 0.06, fz + 0.70), (0.66, Y_FRONT - 0.03, fz + 0.74), "frame", skip=("+y",))
    # Escotilla de carga en el techo (la de afuera está en x ±0,66, y −2,82…−2,05): marco y manija.
    cz = CEIL_Z
    hx, y0, y1 = 0.56, -2.76, -2.10
    for (a, c) in (((-hx, y0), (hx, y0 + 0.05)), ((-hx, y1 - 0.05), (hx, y1)),
                   ((-hx, y0), (-hx + 0.05, y1)), ((hx - 0.05, y0), (hx, y1))):
        ceiling.box((a[0], a[1], cz - 0.04), (c[0], c[1], cz), "frame", skip=("+z",))
    ceiling.box((-0.15, -2.45, cz - 0.07), (0.15, -2.41, cz - 0.04), "dark", skip=("+z",))
    # Luces de techo.
    for y in (-2.30, -1.60, -1.00):
        ceiling.box((-0.08, y - 0.05, cz - 0.03), (0.08, y + 0.05, cz), "light", skip=("+z",))
    return seats


def build_ramp_inner(b, slab_inner, hinge):
    """Forro de adentro de la rampa (verde espuma de mar), contorno de la puerta de personal y tres
    listones antideslizantes. `slab_inner`: cuatro esquinas de la cara de adentro de la placa
    (abajo-izq., abajo-der., arriba-der., arriba-izq.)."""
    bl, br, tr, tl = [Vector(v) for v in slab_inner]
    up = (tl - bl).normalized()
    right = (br - bl).normalized()
    n = right.cross(up).normalized()
    if n.y < 0:
        n = -n

    def at(s, t, off=0.004):
        """Punto a s (0..1 a lo ancho) y t (0..1 a lo alto) sobre la cara de adentro, despegado `off`."""
        p = bl.lerp(br, s).lerp(tl.lerp(tr, s), t)
        return p + n * off

    def quad(s0, s1, t0, t1, key, off=0.004):
        b.poly([at(s0, t0, off), at(s1, t0, off), at(s1, t1, off), at(s0, t1, off)], key, n)

    quad(0.03, 0.97, 0.02, 0.97, "seafoam_dark")
    # Puerta de personal: ocupa la mitad izquierda (la de afuera va de x −0,747 a 0,037).
    width = (br - bl).length
    s0 = (-0.747 - bl.x) / width
    s1 = (0.037 - bl.x) / width
    t0, t1 = 0.09, 0.90
    e = 0.012
    quad(s0, s1, t0, t0 + e * 2, "dark", 0.006)
    quad(s0, s1, t1 - e * 2, t1, "dark", 0.006)
    quad(s0, s0 + e, t0, t1, "dark", 0.006)
    quad(s1 - e, s1, t0, t1, "dark", 0.006)
    # Manija de la puerta.
    quad(s1 - 0.09, s1 - 0.05, 0.45, 0.56, "frame", 0.03)
    # Listones antideslizantes sobre la mitad derecha (se pisan con la rampa abajo).
    for t in (0.25, 0.48, 0.71):
        quad(s1 + 0.04, 0.95, t, t + 0.03, "frame", 0.012)


# ---------------------------------------------------------------- principal

def main():
    out_dir = parse_args()
    src_dir = os.path.join(out_dir, "source")
    os.makedirs(src_dir, exist_ok=True)
    report = {"source": os.path.relpath(REVIEW_BLEND, ROOT).replace("\\", "/")}
    bpy.ops.wm.open_mainfile(filepath=REVIEW_BLEND)
    hull = bpy.data.objects["Hull"]
    material = hull.data.materials[0]
    report["hull_triangles_before"] = prep.tri_count(hull.data)

    # ---- 1) separar la rampa del casco (islas dentro de la caja de la rampa, no las bisagras)
    bm = bmesh.new()
    bm.from_mesh(hull.data)
    bm.faces.ensure_lookup_table()
    uv_layer = bm.loops.layers.uv.active
    seen = set()
    ramp_faces = []
    islands = 0
    (x0, x1), (y0, y1), (z0, z1) = RAMP_BOX
    for f in bm.faces:
        if f.index in seen:
            continue
        stack = [f]
        island = []
        seen.add(f.index)
        while stack:
            g = stack.pop()
            island.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        verts = {v for g in island for v in g.verts}
        inside = all(x0 <= v.co.x <= x1 and y0 <= v.co.y <= y1 and z0 <= v.co.z <= z1 for v in verts)
        if inside and max(v.co.z for v in verts) > 0.6:
            ramp_faces.extend(island)
            islands += 1
    ramp_tris = sum(len(f.verts) - 2 for f in ramp_faces)
    report["ramp_islands"] = islands
    report["ramp_source_triangles"] = ramp_tris
    if ramp_tris < 150 or ramp_tris > 260:
        raise RuntimeError("la rampa no salió como se esperaba: %d triángulos en %d islas" % (ramp_tris, islands))
    # Color del casco: el de la cara de afuera de la placa (sirve para el marco y las jambas).
    slab_face = max((f for f in ramp_faces if f.normal.y < -0.8), key=lambda f: f.calc_area())
    # (al centro del texel: una UV justo en el borde entre dos texels titila entre los dos)
    raw_uv = slab_face.loops[0][uv_layer].uv
    hull_uv = ((math.floor(raw_uv.x * ATLAS) + 0.5) / ATLAS, (math.floor(raw_uv.y * ATLAS) + 0.5) / ATLAS)
    # La placa (cuboid_187) es la única pieza de la rampa que llega a los costados (|x| ≈ 0,9): sus 8
    # esquinas. (El GLB importado separa los vértices por cara, así que no sirve buscarla por aristas.)
    slab_verts = sorted({v.co.copy().freeze() for f in ramp_faces for v in f.verts if abs(v.co.x) > 0.88},
                        key=lambda c: (c.z, c.x))
    if len(slab_verts) != 8:
        raise RuntimeError("esperaba 8 esquinas de la placa de la rampa, hay %d" % len(slab_verts))
    # Lo que quedó del casco dentro de la caja de la rampa (debería ser solo bisagras, abajo).
    report["hull_faces_left_in_ramp_box"] = [tuple(round(c, 3) for c in f.calc_center_median()) for f in bm.faces
                                             if f not in ramp_faces and x0 <= f.calc_center_median().x <= x1
                                             and y0 <= f.calc_center_median().y <= y1 and 0.6 < f.calc_center_median().z <= z1][:40]
    # Copia de la rampa a un objeto propio.
    ramp_bm = bmesh.new()
    ramp_uv = ramp_bm.loops.layers.uv.new("UVMap")
    vmap = {}
    for f in ramp_faces:
        vs = []
        for v in f.verts:
            if v.index not in vmap:
                vmap[v.index] = ramp_bm.verts.new(v.co)
            vs.append(vmap[v.index])
        nf = ramp_bm.faces.new(vs)
        for l_new, l_old in zip(nf.loops, f.loops):
            l_new[ramp_uv].uv = l_old[uv_layer].uv
    # ---- 2) quitar del casco la rampa y la chapa trasera detrás de ella
    profile = {(round(y, 3), round(z, 3)) for z, y in REAR_PROFILE if z <= REAR_CUT_TOP + 1e-3}
    rear = []
    for f in bm.faces:
        if f in ramp_faces:
            continue
        if f.normal.y < -0.9 and all(abs(abs(v.co.x) - REAR_X) < 2e-3 and (round(v.co.y, 3), round(v.co.z, 3)) in profile
                                     for v in f.verts):
            rear.append(f)
    report["rear_plate_triangles_removed"] = len(rear)
    if len(rear) != 6:
        raise RuntimeError("esperaba 6 triángulos de chapa trasera, hay %d" % len(rear))
    bmesh.ops.delete(bm, geom=list(set(ramp_faces)) + rear, context="FACES")
    bm.to_mesh(hull.data)
    bm.free()

    # ---- 3) enderezar la rampa (el autor la dejó girada ~1° en Z) y su pivote en la bisagra
    inner_bottom = sorted([v for v in slab_verts if v.z < 0.6], key=lambda c: -c.y)[:2]   # los de adelante
    inner_bottom.sort(key=lambda c: c.x)
    skew = math.atan2(inner_bottom[1].y - inner_bottom[0].y, inner_bottom[1].x - inner_bottom[0].x)
    mid = (inner_bottom[0] + inner_bottom[1]) / 2.0
    straighten = Matrix.Translation(Vector((0, mid.y, 0))) @ Matrix.Rotation(-skew, 4, "Z") @ Matrix.Translation(Vector((0, -mid.y, 0)))
    bmesh.ops.transform(ramp_bm, matrix=straighten, verts=ramp_bm.verts[:])
    slab_verts = [straighten @ Vector(v) for v in slab_verts]
    report["ramp_skew_corrected_deg"] = round(math.degrees(skew), 3)
    inner = sorted(slab_verts, key=lambda c: -c.y)
    # cara de adentro de la placa: los 4 vértices más adelante por altura
    lows = sorted([v for v in slab_verts if v.z < 0.6], key=lambda c: -c.y)[:2]
    highs = sorted([v for v in slab_verts if v.z > 1.6], key=lambda c: -c.y)[:2]
    lows.sort(key=lambda c: c.x)
    highs.sort(key=lambda c: c.x)
    lean = math.atan2(-(((highs[0] + highs[1]) / 2.0).y - ((lows[0] + lows[1]) / 2.0).y),
                      ((highs[0] + highs[1]) / 2.0).z - ((lows[0] + lows[1]) / 2.0).z)
    closed_deg = math.degrees(lean)
    report["ramp_lean_deg"] = round(closed_deg, 3)
    build_ramp_inner_target = [lows[0], lows[1], highs[1], highs[0]]

    # ---- 4) colores nuevos en el atlas
    uvs, images = add_color_cells(material)
    save_atlas(images, src_dir)

    # forro de la rampa (en el bmesh de la rampa)
    rb = Builder(uvs)
    rb.bm.free()
    rb.bm = ramp_bm
    rb.uv = ramp_uv
    build_ramp_inner(rb, build_ramp_inner_target, HINGE)
    ramp = rb.to_object("Ramp", material)

    # ---- 5) compartimento
    interior_b = Builder(uvs)
    ceiling_b = Builder(uvs)
    build_shell(interior_b, hull_uv)
    build_liner(interior_b, ceiling_b)
    seats = build_props(interior_b, ceiling_b)
    interior = interior_b.to_object("Interior", material)
    ceiling = ceiling_b.to_object("InteriorCeiling", material)

    # ---- 6) pivotes y jerarquía: la rampa gira en X desde su inclinación de reposo
    # En reposo el nodo Ramp ya está girado `closed_deg` (placa inclinada hacia atrás arriba), así en su
    # sistema local la placa queda derecha: +Y local a lo largo de la rampa, Z local su espesor.
    rest = Matrix.Translation(HINGE) @ Matrix.Rotation(math.radians(closed_deg), 4, "X")
    ramp.data.transform(rest.inverted())
    ramp.matrix_world = rest
    prep.parent_keep(ramp, hull)
    interior.matrix_world = Matrix.Identity(4)
    prep.parent_keep(interior, hull)
    prep.parent_keep(ceiling, interior)
    bpy.context.view_layer.update()

    # ---- 7) ángulo de apoyo en suelo plano (el vehículo apoyado: origen del modelo en el suelo)
    ramp_world = [ramp.matrix_world @ v.co for v in ramp.data.vertices]

    def lowest(delta_deg):
        rot = Matrix.Translation(HINGE) @ Matrix.Rotation(math.radians(delta_deg), 4, "X") @ Matrix.Translation(-HINGE)
        return min((rot @ p).z for p in ramp_world)

    lo, hi = 0.0, 170.0
    for _ in range(60):
        midd = (lo + hi) / 2.0
        if lowest(midd) > GROUND_Z:
            lo = midd
        else:
            hi = midd
    open_delta = (lo + hi) / 2.0
    open_deg = closed_deg + open_delta
    # Punta de la rampa (borde lejano, cara de afuera) en el sistema local del nodo Ramp: para los rayos
    # que la frenan contra el suelo.
    local = [v.co for v in ramp.data.vertices]
    top_y = max(v.y for v in local)
    far = [v for v in local if v.y > top_y - 0.03]
    tip_z = min(v.z for v in far)   # cara de afuera (atrás con la rampa cerrada: -Z local de Blender? ver abajo)
    xs = [v.x for v in local]
    ramp_width = max(xs) - min(xs)
    # Placa (para la colisión): caja local de los vértices de la placa original.
    slab_local = [rest.inverted() @ v for v in slab_verts]
    smn = Vector((min(v.x for v in slab_local), min(v.y for v in slab_local), min(v.z for v in slab_local)))
    smx = Vector((max(v.x for v in slab_local), max(v.y for v in slab_local), max(v.z for v in slab_local)))
    # Cara de afuera de la placa: el lado con menor y en Blender = -Z local tras el giro (la placa
    # derecha tiene su espesor a lo largo de Y del vehículo, que en el sistema local queda en... se mide).
    outer_local_y = smn.y   # en el sistema local de Blender (Y adelante del vehículo antes de girar)
    tips = [Vector((smn.x + 0.05, outer_local_y, smx.z)), Vector(((smn.x + smx.x) / 2, outer_local_y, smx.z)),
            Vector((smx.x - 0.05, outer_local_y, smx.z))]
    rot_open = Matrix.Translation(HINGE) @ Matrix.Rotation(math.radians(open_delta), 4, "X") @ Matrix.Translation(-HINGE)
    tip_open_world = [rot_open @ (rest @ t) for t in tips]
    exit_point = Vector((0.0, min(t.y for t in tip_open_world) - EXIT_BEYOND_M, GROUND_Z))
    report["ramp_open_lowest_z"] = round(lowest(open_delta), 4)

    # ---- 8) controles: nada del interior asoma fuera del casco
    hull_bvh = BVHTree.FromPolygons([v.co for v in hull.data.vertices], [tuple(p.vertices) for p in hull.data.polygons])
    misses = []
    for obj in (interior, ceiling):
        for v in obj.data.vertices:
            p = obj.matrix_world @ v.co
            if p.y < rear_y(p.z) + FRAME_DEPTH + 0.01:
                continue         # marco del hueco: está en la chapa trasera
            for d in (Vector((1, 0, 0)), Vector((-1, 0, 0)), Vector((0, 0, 1)), Vector((0, 0, -1)), Vector((0, 1, 0))):
                if d.x * p.x < 0 and abs(p.x) > 0.3:
                    continue     # hacia el centro no hace falta
                hit = hull_bvh.ray_cast(p + d * 1e-4, d, 7.0)
                if hit[0] is None:
                    misses.append((obj.name, tuple(round(c, 3) for c in p), tuple(d)))
    # el hueco mira atrás: los puntos del marco de afuera no tienen casco atrás, eso está bien; aquí solo
    # se pide casco a los lados, arriba, abajo y adelante.
    report["interior_vertices_without_hull_around"] = len(misses)
    report["interior_misses_sample"] = misses[:12]

    # ---- 9) exportar
    objs = [o for o in bpy.data.objects if o.type == "MESH" and (o.parent is not None or o.name == "Hull")
            and not o.name.startswith("TrackBand") and o.name not in ("TrackLink", "Case25mm")]
    main_glb = os.path.join(out_dir, "bradley_m3a3.glb")
    for o in objs:
        o.data.update()
    prep.export_glb(objs, main_glb)
    patch_extras(main_glb)
    after = prep.glb_stats(main_glb)
    report["after"] = after
    report["exported_objects"] = sorted(o.name for o in objs)

    # ---- 10) rig.json
    rig_path = os.path.join(out_dir, "rig.json")
    with open(rig_path, encoding="utf-8") as f:
        rig = json.load(f)
    rig["nodes"]["ramp"] = "Hull/Ramp"
    rig["nodes"]["interior"] = "Hull/Interior"
    rig["nodes"]["interior_ceiling"] = "Hull/Interior/InteriorCeiling"
    pivot_g = to_godot(HINGE)

    def local_g(v):   # sistema local del nodo Ramp (Blender) -> Godot
        return [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]

    rig["ramp"] = {
        "task": "JUG-225",
        "node": "Hull/Ramp",
        "pivot": pivot_g,
        "axis_local": [1, 0, 0],
        "closed_angle_deg": round(closed_deg, 2),
        "open_angle_deg": round(open_deg, 2),
        "max_open_angle_deg": round(open_deg + EXTRA_OPEN_DEG, 2),
        "angle_note": "rotation.x del nodo Ramp (respecto del casco). En reposo vale closed_angle_deg (la placa se inclina hacia atrás arriba); positivo baja la rampa hacia atrás. open_angle_deg: la punta toca el suelo con el vehículo apoyado en suelo plano (origen del modelo en el suelo); en el juego la rampa se detiene antes si toca suelo más alto, o sigue hasta max_open_angle_deg si el suelo está más bajo.",
        "length": round(smx.z - smn.z, 4),
        "width": round(ramp_width, 4),
        "thickness": round(smx.y - smn.y, 4),
        "tip_points_local": [local_g(t) for t in tips],
        "tip_note": "Borde lejano de la cara de afuera (abajo con la rampa abierta), en el sistema local del nodo Ramp: de ahí salen los rayos que la frenan contra el suelo.",
        "collision_box_local": {"center": local_g((smn + smx) / 2.0), "size": [round(smx.x - smn.x, 4), round(smx.z - smn.z, 4), round(smx.y - smn.y, 4)]},
        "personnel_door": "Puerta de personal dibujada en la mitad izquierda (x −0,75 a 0,04), no se abre.",
        "skew_corrected_deg": round(math.degrees(skew), 3),
        "triangles": prep.tri_count(ramp.data),
    }
    seat_list = []
    for i, s in enumerate(seats):
        fwd = [float(-s["side"]), 0.0, 0.0]
        seat_list.append({"index": i, "side": "left" if s["side"] < 0 else "right",
                          "position": to_godot(s["pos"]), "forward": fwd,
                          "yaw_deg": 90.0 if s["side"] > 0 else -90.0})
    rig["troop_compartment"] = {
        "task": "JUG-225",
        "capacity": len(seat_list),
        "capacity_note": "8 asientos por pedido del juego. En la realidad el M2 lleva 6–7 infantes y el M3 (caballería) 2 exploradores.",
        "floor_y": FLOOR_Z,
        "ceiling_y": CEIL_Z,
        "free_box_min": [-WALL_X, FLOOR_Z, round(-Y_FRONT, 4)],
        "free_box_max": [WALL_X, CEIL_Z, round(-REAR_PROFILE[-1][1] + 0.2, 4)],
        "free_box_note": "Caja (sistema del modelo) que la colisión del casco deja libre: el pasillo entre los asientos desde el mamparo de la torreta hasta la rampa. Los estantes de los costados siguen macizos.",
        "seats": seat_list,
        "seat_note": "position: donde se apoya la cadera del soldado sentado (encima del almohadón), sistema del casco; forward: hacia dónde mira (los de la izquierda miran a +X, los de la derecha a −X); yaw_deg: giro en Y desde −Z.",
        "exit_point": to_godot(exit_point),
        "exit_note": "Punto de salida/entrada en el suelo al pie de la rampa apoyada (en suelo plano).",
        "aperture": {"half_width": APERTURE_X, "bottom_y": FLOOR_Z, "top_y": APERTURE_TOP},
    }
    hull_tris = prep.tri_count(hull.data)
    rig["triangles"]["hull"] = hull_tris
    rig["triangles"]["ramp"] = prep.tri_count(ramp.data)
    rig["triangles"]["interior"] = prep.tri_count(interior.data) + prep.tri_count(ceiling.data)
    rig["triangles"]["total"] = after["triangles"]
    rig["draw_calls"]["now"] = after["draw_calls"]
    with open(rig_path, "w", encoding="utf-8") as f:
        json.dump(rig, f, indent=2, ensure_ascii=False)
        f.write("\n")
    report["rig_ramp"] = rig["ramp"]
    report["rig_troop_compartment"] = rig["troop_compartment"]
    with open(os.path.join(src_dir, "ramp_report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, ensure_ascii=False, default=str)
        f.write("\n")
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(src_dir, "bradley_m3a3_ramp_review.blend"), compress=True)
    blend1 = os.path.join(src_dir, "bradley_m3a3_ramp_review.blend1")
    if os.path.exists(blend1):
        os.remove(blend1)
    print("[JUG-225] rampa: %d tris, cerrada %.2f°, abierta %.2f° (punta a %.4f m); interior %d tris; casco %d tris"
          % (rig["ramp"]["triangles"], closed_deg, open_deg, report["ramp_open_lowest_z"], rig["triangles"]["interior"], hull_tris))
    print("[JUG-225] después:", after)
    print("[JUG-225] vértices del interior sin casco alrededor:", len(misses), misses[:6])


def patch_extras(path):
    with open(path, "rb") as f:
        data = f.read()
    length = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20:20 + length])
    rest = data[20 + length:]
    # El atlas no tiene alfa parcial (solo 0 en lo que no se usa y en los recortes de las antenas, o 1): con
    # BLEND (lo que dejaba el exportador) Godot lo dibujaba como transparente, sin escribir profundidad, y
    # con el interior a la vista las caras se pisaban en desorden. MASK se ve igual y ordena bien.
    for m in gltf.get("materials", []):
        if m.get("alphaMode") == "BLEND":
            m["alphaMode"] = "MASK"
            m["alphaCutoff"] = 0.5
    extras = gltf.setdefault("asset", {}).setdefault("extras", {})
    extras["changes"] = ("Escala a metros, ejes de Godot, nodos con pivotes, atlas de texturas, sin cinta horneada ni "
                         "misiles sueltos; JUG-225: rampa trasera como nodo propio con forro interior, hueco en la chapa "
                         "trasera y compartimento de tropas nuevo (ver origen.cfg).")
    js = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    js += b" " * ((4 - len(js) % 4) % 4)
    total = 12 + 8 + len(js) + len(rest)
    out = struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js + rest
    with open(path, "wb") as f:
        f.write(out)


if __name__ == "__main__":
    main()
