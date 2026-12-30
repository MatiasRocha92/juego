"""JUG-338: rejas y jaula antidrones del BMP-2M.

  blender --background --factory-startup --python-exit-code 1 --python tools/build_bmp2m_armor_kit.py

Escribe assets/vehicles/red/bmp_2m/armor_kit.glb, con su propia textura de acero pintado hecha por cálculo. No toca el
modelo. Referencias (solo de guía): kit ruso 675-sb3KDZ, paneles de barras en los costados y atrás; y «mangal» de malla
sobre la torreta, con techo a dos aguas. Todo es calado («Open»): se dobla y se corta con explosiones (VehicleArmorKit).
"""
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import armor_kit_parts as kit
from armor_kit_parts import X, Y, Z, Part, fence

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DIR = os.path.join(ROOT, "assets", "vehicles", "red", "bmp_2m")


def steel():
    """Franja de acero pintado de verde, con polvo y óxido: 512 × 64, se repite a lo largo."""
    rng = np.random.default_rng(338)
    h, w = 64, 512
    g = np.zeros((h, w))
    for cells in (8, 32, 128):
        s = rng.random((cells // 8 + 2, cells + 1))
        s[:, -1] = s[:, 0]
        yi, xi = np.linspace(0, s.shape[0] - 1.001, h), np.linspace(0, cells - 1e-4, w)
        a, b = yi.astype(int), xi.astype(int)
        fy, fx = (yi - a)[:, None], (xi - b)[None, :]
        g += ((s[a][:, b] * (1 - fx) + s[a][:, b + 1] * fx) * (1 - fy) + (s[a + 1][:, b] * (1 - fx) + s[a + 1][:, b + 1] * fx) * fy) / 3
    step = lambda p, q, v: np.clip((v - p) / (q - p), 0, 1)[..., None]
    c = np.array((0.27, 0.325, 0.205)) * (0.75 + 0.5 * g)[..., None]
    c = c + (np.array((0.48, 0.42, 0.31)) - c) * step(0.52, 0.68, g) * 0.6
    rust = step(0.42, 0.30, g)
    c = c + (np.array((0.34, 0.20, 0.11)) - c) * rust * 0.85
    img = bpy.data.images.new("bmp_kit_color", w, h, alpha=False)
    img.pixels.foreach_set(np.concatenate([c, np.ones((h, w, 1))], 2).astype(np.float32).ravel())
    img.pack()
    m = bpy.data.materials.new("BMP2M_Kit")
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    m.node_tree.links.new(t.outputs[0], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    bsdf.inputs["Metallic"].default_value = 0.15
    return m


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(DIR, "bmp_2m.glb"))
    turret_tree = kit.surface("Turret")
    sides, cage = Part("OpenSides", "Hull"), Part("OpenCage", "Turret")
    doors = {-1: Part("OpenDoorL", "Door_L"), 1: Part("OpenDoorR", "Door_R")}

    # ---- costados: seis paneles de barras desde encima de las ruedas hasta el techo del casco; el primero, más bajo de alto
    # porque la proa baja
    for s in (-1, 1):
        x = s * 1.86
        edges = [-2.55, -1.60, -0.65, 0.30, 1.25, 2.20, 3.15]
        for i, (a, b) in enumerate(zip(edges, edges[1:])):
            y1 = 1.50 if i == 0 else 1.72
            sides.panel = 1 + i + (7 if s > 0 else 0)
            fence(sides, [(x, a + 0.02), (x, b - 0.02)], 0.74, y1)
            for z in (a + 0.12, b - 0.12):          # brazos hasta el casco
                sides.bar(Vector((x, 0.98, z)), Vector((s * 1.62, 0.98, z)), Y, 0.035, 0.035, "tile_b")
                sides.bar(Vector((x, y1 - 0.12, z)), Vector((s * (1.45 if i else 1.55), min(y1 - 0.12, 1.50 if i else 1.30), z)), Y, 0.03, 0.03, "tile_b")
        sides.panel = 7 if s < 0 else 14
        fence(sides, [(x, -2.57), (s * 1.66, -2.95)], 0.90, 1.42)      # vuelta hacia la proa
        # ---- atrás: cada puerta lleva la suya y se abre con ella
        d = doors[s]
        d.panel = 1
        fence(d, [(s * 0.10, 3.70), (s * 0.98, 3.70)], 0.76, 1.58)
        for y in (0.95, 1.40):
            for px in (0.2, 0.88):
                d.bar(Vector((s * px, y, 3.70)), Vector((s * px, y, 3.44)), Y, 0.03, 0.03, "tile_b")

    # ---- jaula sobre la torreta: paredes de malla, techo a dos aguas y ranura para el cañón (sube a 74°)
    w, z0, z1, eave, ridge, low = 1.58, -0.30, 2.80, 3.40, 3.74, 2.42
    slot = lambda p: abs(p.x) < 0.26 and p.z < 0.34
    E = lambda s, z: Vector((s * w, eave, z))
    R = lambda z: Vector((0, ridge, z))
    L = lambda s, z: Vector((s * w, low, z))
    for s in (-1, 1):
        cage.panel = 1       # techo
        kit.tube(cage, [R(0.36), R(z1), E(s, z1), E(s, z0), E(s, z0).lerp(R(z0), 1 - 0.28 / w), Vector((s * 0.28, 0, 0)) + Y * (ridge - (ridge - eave) * 0.28 / w) + Z * 0.36, R(0.36)], 0.035)
        kit.net(cage, E(s, z0), E(s, z1), R(z1), R(z0), hole=slot)
        for t in (0.33, 0.67):
            kit.tube(cage, [E(s, z0 + (z1 - z0) * t), R(z0 + (z1 - z0) * t)], 0.025)
        cage.panel = 2 if s < 0 else 3
        kit.tube(cage, [E(s, z0), L(s, z0), L(s, z1), E(s, z1)], 0.035)
        kit.net(cage, E(s, z0), E(s, z1), L(s, z1), L(s, z0))
        for t in (0.33, 0.67):
            z = z0 + (z1 - z0) * t
            kit.tube(cage, [L(s, z), E(s, z)], 0.025)
        kit.tube(cage, [L(s, z0), L(s, z0 + 1.02) + Y * (eave - low)], 0.02)       # riostra
        cage.panel = 0
        # parantes: del techo de la torreta a la pared
        for fx, fz, hz in ((0.62, 0.35, 0.72), (0.60, 1.62, 1.90)):
            foot = kit.top(turret_tree, s * fx, fz)
            kit.tube(cage, [foot, L(s, hz) + Y * 0.02], 0.045)
    cage.panel = 4
    kit.tube(cage, [L(-1, z1), L(1, z1)], 0.035)
    kit.net(cage, L(-1, z1), L(1, z1), E(1, z1), E(-1, z1))
    cage.panel = 1
    kit.net(cage, E(-1, z1), E(1, z1), R(z1) + X * 0.02, R(z1) - X * 0.02, 0.17)

    made = kit.export([sides, doors[-1], doors[1], cage], "")
    material = steel()
    for o in made:
        o.data.materials.clear()
        o.data.materials.append(material)
        uv = o.data.uv_layers[0].data
        for p in o.data.polygons:       # la franja corre a lo largo de cada barra
            v = [o.data.vertices[i].co for i in p.vertices]
            along = max((v[(i + 1) % len(v)] - v[i] for i in range(len(v))), key=lambda e: e.length).normalized()
            across = p.normal.cross(along)
            for l, c in zip(p.loop_indices, v):
                uv[l].uv = ((p.index * 37 % 97) / 97 + c.dot(along) * 0.7, 0.5 + max(-0.45, min(0.45, (c - v[0]).dot(across) * 6)))
    bpy.ops.export_scene.gltf(filepath=os.path.join(DIR, "armor_kit.glb"), export_format="GLB", export_yup=True)


main()
