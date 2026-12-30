"""JUG-336: blindaje añadido del Bradley M3A3: ladrillos reactivos (BRAT), piezas del BUSK y rejas (slat).

  blender --background --factory-startup --python-exit-code 1 --python tools/build_bradley_armor_kit.py

Lee bradley_m3a3.glb (solo para apoyar las piezas sobre su chapa, con rayos) y escribe armor_kit.glb al lado. No toca el
modelo del vehículo. JUG-337: la salida es source/armor_kit_raw.glb; tools/texture_bradley.py le pone la textura y deja
armor_kit.glb. La segunda UV lleva el número de cada pieza suelta (x = (n + 0,5) / 2048; 0 = fija): un ladrillo, o un tramo
de barra. Grupos de primer nivel = nodo del vehículo del que cuelgan («Hull», «Turret»); una pieza con el nombre
de una placa del rig («plate_left_mid») se cae con ella (VehicleArmorKit). El juego le pone el material del casco: las UV
apuntan a colores que ya están en su atlas. Medidas en ejes de Godot (metros; frente −Z, arriba +Y).

Referencias: 96 ladrillos en frente, costados y torreta sobre un armazón (Army Recognition, Militarnyi); BUSK con escudo
del comandante, malla para las ópticas, reflector y chapa del fondo; barras a menos de 85 mm. JUG-338: jaula antidrones como las que
monta Ucrania sobre la torreta (fotos de 2024–2025; pantallas de Metinvest).
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import armor_kit_parts as kit
from armor_kit_parts import X, Y, Z, Part, fence, fitted

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DIR = os.path.join(ROOT, "assets", "vehicles", "blue", "bradley_m3a3")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(DIR, "source", "bradley_m3a3_untextured.glb"))

    hull_tree, turret_tree = kit.surface("Hull"), kit.surface("Turret")
    hull, turret = Part("KitHull", "Hull"), Part("KitTurret", "Turret")
    # Lo calado (rejas, mallas, varillas) va aparte: los impactos no lo buscan como chapa («Open», VehicleArmorKit).
    open_hull, open_turret = Part("OpenHull", "Hull"), Part("OpenTurret", "Turret")
    parts = [hull, turret, open_hull, open_turret]

    # ---- costados del casco: dos hileras sobre las placas (se caen con ellas) y una en el faldón
    pitch = 0.4
    for s, side in ((-1, "left"), (1, "right")):
        n = X * s
        third = {}
        for name in ("front", "mid", "rear"):
            third[name] = Part("plate_%s_%s" % (side, name), "Hull")
            parts.append(third[name])
        which = lambda z: "front" if z < -1.0 else ("mid" if z < 1.0 else "rear")
        rows = [(1.225, 0.32, -2.6, 3.0), (1.575, 0.34, -2.2 if s > 0 else -0.6, 2.6)]
        for y, h, z0, z1 in rows:
            for i in range(int(round((z1 - z0) / pitch))):
                z = z0 + pitch * (i + 0.5)
                third[which(z)].tile(Vector((s * 1.70, y, z)), Z, Y, n, pitch, h, 0.115)
            # armazón: dos rieles por hilera, cortados donde se cortan las placas
            for name, a, b in (("front", z0, -1.0), ("mid", max(z0, -1.0), 1.0), ("rear", 1.0, z1)):
                if b - a > 0.1:
                    for dy in (-h * 0.28, h * 0.28):
                        third[name].slab(Vector((s * 1.62, y + dy, (a + b) / 2)), Z, Y, n, b - a - 0.02, 0.05, 0.085, "steel")
        for i in range(13):
            hull.tile(Vector((s * 1.735, 0.80, -2.6 + pitch * (i + 0.5))), Z, Y, n, pitch, 0.36, 0.085, "tile_b")
        hull.slab(Vector((s * 1.69, 0.88, 0.0)), Z, Y, n, 5.2, 0.05, 0.05, "steel")

    # ---- glacis: dos hileras entre los faros (más arriba las tocaría el cañón a −20°)
    look = Vector((0, -0.85, 0.52)).normalized()
    up = Vector((0, 0.52, 0.85)).normalized()
    glacis = max((fitted(hull_tree, Vector((x, y, z)), look, up, 0.3, 0.33, 0.03)[0] for x in (-0.6, -0.2, 0.2, 0.6)
                  for y, z in ((1.09, -2.91), (1.27, -2.61))), key=lambda p: p.dot(-look))
    glacis = Vector((0, glacis.y, glacis.z))
    for row in range(2):
        for i in range(6):
            base = Vector((-0.80 + 0.32 * i, 1.09, -2.91)) + up * (0.35 * row)
            flat = -look     # todos en el mismo plano, aunque la chapa tenga nervios
            hull.tile(glacis + X * base.x + up * (base - glacis).dot(up), X, up, flat, 0.32, 0.35, 0.10)

    # ---- torreta: frente (a los lados del cañón), esquinas y costados
    front, front_up = Vector((0, -0.7, 0.7)).normalized(), Vector((0, 0.7, 0.7)).normalized()
    for x, w in ((-0.50, 0.28), (-0.22, 0.28), (0.60, 0.26)):
        turret.tile(*fitted(turret_tree, Vector((x, 2.42, -0.53)), front, front_up, w, 0.36, 0.03), w, 0.36, 0.10)
    for z in (-0.18, 0.21, 0.60, 0.99):
        look = Vector((-0.85, -0.5, 0)).normalized()
        turret.tile(*fitted(turret_tree, Vector((1.10, 2.34, z)), look, Vector((-0.5, 0.85, 0)).normalized(), 0.39, 0.34, 0.04), 0.39, 0.34, 0.11)
    for x, z, dx in ((0.93, -0.42, -1), (-0.76, -0.37, 1)):
        look = Vector((0.6 * dx, -0.5, 0.62)).normalized()
        up = (Y - look * Y.dot(look)).normalized()
        turret.tile(*fitted(turret_tree, Vector((x, 2.33, z)), look, up, 0.26, 0.30, 0.04), 0.26, 0.30, 0.10)

    # ---- rejas: parte trasera de la torreta y esquinas traseras del casco (la rampa queda libre para abrirse)
    ring = [(-1.22, 1.32), (-1.22, 2.02), (-0.78, 2.56), (0.84, 2.56), (1.36, 2.12), (1.58, 1.44)]
    open_turret.panel = 1
    fence(open_turret, ring, 2.10, 2.70)
    for (x, z), (ix, iz) in zip(ring, [(-0.85, 1.32), (-0.80, 1.80), (-0.55, 2.0), (0.55, 2.0), (0.95, 1.80), (1.15, 1.44)]):
        for y in (2.25, 2.46):
            open_turret.bar(Vector((x, y, z)), Vector((ix, y, iz)), Y, 0.025, 0.025, "tile_b")
    open_turret.panel = 0
    for s in (-1, 1):
        open_hull.panel = 1 if s < 0 else 2
        fence(open_hull, [(s * 0.99, 3.52), (s * 1.74, 3.52), (s * 1.74, 3.06)], 0.80, 1.85)
        for y in (0.95, 1.45):
            for x in (1.05, 1.5):
                open_hull.bar(Vector((s * x, y, 3.52)), Vector((s * x, y, 2.90)), Y, 0.03, 0.03, "tile_b")

    # ---- BUSK
    hatch = Vector((0.42, 2.56, 0.76))
    for k in range(-2, 3):   # escudo del comandante: cinco paños con ventana; abierto atrás
        a = math.radians(45 * k)
        n = Vector((math.sin(a), 0, -math.cos(a)))
        u = Vector((math.cos(a), 0, math.sin(a)))
        c = hatch + n * 0.50 + Y * 0.19
        turret.slab(c, u, Y, n, 0.41, 0.38, 0.025, "tile")
        turret.slab(c + Y * 0.05 + n * 0.025, u, Y, n, 0.27, 0.15, 0.006, "glass")
        turret.slab(c + Y * 0.05 - n * 0.006, u, Y, n, 0.27, 0.15, 0.006, "glass")

    def guard(c, w, h):      # malla de acero delante de una óptica
        for y in (-h / 2, h / 2):
            open_turret.bar(c + X * (-w / 2) + Y * y, c + X * (w / 2) + Y * y, Y, 0.025, 0.03)
        for x in (-w / 2, w / 2):
            open_turret.bar(c + X * x - Y * (h / 2), c + X * x + Y * (h / 2), X, 0.025, 0.03)
            open_turret.bar(c + X * x, c + X * x + Z * 0.12, Y, 0.02, 0.02)
        for i in range(1, 6):
            open_turret.bar(c + X * (w * (i / 6 - 0.5)) - Y * (h / 2), c + X * (w * (i / 6 - 0.5)) + Y * (h / 2), X, 0.006, 0.006)
            open_turret.bar(c - X * (w / 2) + Y * (h * (i / 6 - 0.5)), c + X * (w / 2) + Y * (h * (i / 6 - 0.5)), Y, 0.006, 0.006)
    guard(Vector((-0.50, 2.71, -0.10)), 0.40, 0.26)
    guard(Vector((1.25, 2.80, 1.26)), 0.44, 0.36)

    lamp = hatch + Vector((-0.46, 0.44, -0.36))   # reflector dirigible sobre el escudo
    turret.rod([lamp - Y * 0.12, lamp], 0.018, "steel")
    turret.rod([lamp + Y * 0.06 + Z * 0.09, lamp + Y * 0.06 - Z * 0.05, lamp + Y * 0.06 - Z * 0.07], 0.085, "tile_b", 10)
    turret.rod([lamp + Y * 0.06 - Z * 0.07, lamp + Y * 0.06 - Z * 0.076], 0.07, "lens", 10)

    # ---- jaula antidrones (JUG-338): parantes sobre la torreta y la reja de atrás, techo de malla y faldones inclinados.
    # Frente abierto y techo detrás del eje del cañón: ni el cañón a +65° ni el TOW levantado lo tocan. Reemplaza a las
    # varillas contra cables del BUSK.
    cage = Part("OpenCage", "Turret")
    parts.append(cage)
    x0, x1, z0, z1, high = -1.38, 1.62, -0.50, 2.70, 3.62
    roof = [Vector((x0, high + 0.10, z0)), Vector((x1, high + 0.10, z0)), Vector((x1, high, z1)), Vector((x0, high, z1))]
    low = [Vector((x0 - 0.16, 2.98, z0 + 0.25)), Vector((x1 + 0.16, 2.98, z0 + 0.25)), Vector((x1 + 0.16, 2.88, z1 + 0.16)), Vector((x0 - 0.16, 2.88, z1 + 0.16))]
    cage.panel = 1           # techo; si se cae, caen los faldones que cuelgan de él (VehicleArmorKit)
    kit.tube(cage, roof + roof[:1], 0.035)
    for t in (1 / 3, 2 / 3):
        kit.tube(cage, [roof[0].lerp(roof[3], t), roof[1].lerp(roof[2], t)], 0.025)
    kit.tube(cage, [roof[0].lerp(roof[1], 0.5), roof[3].lerp(roof[2], 0.5)], 0.025)
    kit.net(cage, *roof)
    for cage.panel, (a, b) in ((2, (0, 3)), (3, (1, 2)), (4, (3, 2))):
        kit.net(cage, roof[a], roof[b], low[b], low[a])
        kit.tube(cage, [roof[a], low[a], low[b], roof[b]], 0.03)
    cage.panel = 0
    feet = [kit.top(turret_tree, -0.60, 0.02), kit.top(turret_tree, 0.98, -0.02), Vector((0.84, 2.70, 2.56)), Vector((-0.78, 2.70, 2.56))]
    for foot, (x, z) in zip(feet, ((x0 + 0.15, z0 + 0.2), (x1 - 0.15, z0 + 0.2), (x1 - 0.2, z1 - 0.05), (x0 + 0.2, z1 - 0.05))):
        head = Vector((x, high + 0.09 * (z1 - z) / (z1 - z0), z))
        kit.tube(cage, [foot, head], 0.045)

    def belly(z):            # chapa del fondo, en V chata
        return [Vector((x, y, z)) for x, y in ((-0.93, 0.44), (-0.93, 0.38), (-0.35, 0.33), (0.35, 0.33), (0.93, 0.38), (0.93, 0.44))]
    hull.hull([belly(-2.2), belly(2.35)], "tile_b")

    print("[KIT] ladrillos", kit.count)
    kit.export(parts, os.path.join(DIR, "source", "armor_kit_raw.glb"))


main()
