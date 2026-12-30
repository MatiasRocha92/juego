"""Piezas comunes de los blindajes añadidos (JUG-336 a JUG-338): barras, rejas, mallas, ladrillos y chapas.

Lo importan build_bradley_armor_kit.py y build_bmp2m_armor_kit.py. Medidas en ejes de Godot (metros; frente −Z, arriba +Y).
La segunda UV («Piece») lleva en x el número de cada pieza que se puede soltar y en y el del panel calado que puede
desprenderse entero (`Part.panel`; 0: fijo). Lo lee VehicleArmorKit.
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

UV = {"tile": (0.305, 0.474), "tile_b": (0.129, 0.280), "steel": (76 / 512, 344 / 512), "dark": (156 / 512, 344 / 512),
      "glass": (156 / 512, 344 / 512), "lens": (12 / 512, 344 / 512)}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
SEGMENT = 0.14         # tramo de barra que se dobla o se corta
SLAT_PITCH = 0.075     # menor que los 85 mm de un PG-7V
WIRE = 0.007           # alambre de la malla antidrones
count = 0


def B(v):
    return Vector((v.x, -v.z, v.y))


class Part:
    def __init__(self, name, group):
        self.name, self.group, self.bm = name, group, bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.piece_uv = self.bm.loops.layers.uv.new("Piece")
        self.piece = 0       # pieza de lo que se agrega ahora
        self.last = 0
        self.panel = 0       # panel de lo que se agrega ahora (JUG-339)

    def next_piece(self):
        self.last += 1
        self.piece = self.last

    def hull(self, rings, key, caps=True):
        """Sólido entre polígonos paralelos `rings` (mismas puntas cada uno), con tapas."""
        rows = [[self.bm.verts.new(B(p)) for p in r] for r in rings]
        middle = sum((v.co for r in rows for v in r), Vector()) / sum(len(r) for r in rows)
        faces = [rows[0], rows[-1]] if caps else []
        for a, b in zip(rows, rows[1:]):
            n = len(a)
            faces += [[a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]] for i in range(n)]
        for vs in faces:
            f = self.bm.faces.new(vs)
            f.normal_update()
            if f.normal.dot(f.calc_center_median() - middle) < 0:
                f.normal_flip()
            for l in f.loops:
                l[self.uv].uv = UV[key]
                l[self.piece_uv].uv = ((self.piece + 0.5) / 2048, (self.panel + 0.5) / 64)

    def slab(self, c, u, v, n, w, h, d, key, inset=0.0):
        """Caja apoyada en `c` (centro de la base), ancho `w` en u, alto `h` en v, sale `d` en n; `inset`: bisel de arriba."""
        def ring(at, w1, h1):
            return [c + n * at + u * (a * w1 / 2) + v * (b * h1 / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        rings = [ring(0, w, h)]
        if inset:
            rings.append(ring(d - inset, w, h))
        rings.append(ring(d, w - 2 * inset, h - 2 * inset))
        self.hull(rings, key)

    def bar(self, a, b, up, thick, deep, key="steel", segment=SEGMENT):
        """Barra de `a` a `b`: `thick` a lo largo de `up`, `deep` en la otra dirección."""
        d = (b - a).normalized()
        side = d.cross(up).normalized()
        u, v = side * (deep / 2), d.cross(side).normalized() * (thick / 2)
        n = max(1, int(round((b - a).length / segment)))
        ring = lambda p: [p - u - v, p + u - v, p + u + v, p - u + v]
        for i in range(n):
            self.next_piece()
            self.hull([ring(a.lerp(b, i / n)), ring(a.lerp(b, (i + 1) / n))], key, n == 1)
        self.piece = 0

    def rod(self, points, r, key, sides=5):
        rings = []
        for i, p in enumerate(points):
            d = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            s = d.cross(Y if abs(d.y) < 0.9 else X).normalized()
            t = d.cross(s)
            rings.append([p + s * (r * math.cos(k * math.tau / sides)) + t * (r * math.sin(k * math.tau / sides)) for k in range(sides)])
        self.hull(rings, key)

    def tile(self, c, u, v, n, w, h, d, key="tile"):
        """Un ladrillo: caja biselada con cuatro tornillos."""
        global count
        count += 1
        gap = 0.018
        self.next_piece()
        self.slab(c, u, v, n, w - gap, h - gap, d, key, 0.014)
        for a in (-1, 1):
            for b in (-1, 1):
                self.slab(c + n * d + u * (a * (w / 2 - 0.055)) + v * (b * (h / 2 - 0.055)), u, v, n, 0.026, 0.026, 0.009, "steel")
        self.piece = 0

    def finish(self, material, holder):
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        mesh.materials.append(material)
        o = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(o)
        o.parent = holder
        mesh.calc_loop_triangles()
        return o, len(mesh.loop_triangles)


def fitted(tree, at, look, up, w, h, lift):
    """Plano de la chapa donde pega un ladrillo mirando por `look` desde afuera de `at`: (centro, u, v, n), sin hundirse."""
    side = look.cross(up).normalized()
    hits = []
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1), (0, 0)):
        o = at + side * (a * w * 0.42) + up * (b * h * 0.42) - look * 1.0
        p = tree.ray_cast(B(o), B(look))[0]
        if p is None:
            raise RuntimeError("sin chapa en %s" % at)
        hits.append(Vector((p.x, p.z, -p.y)))
    n = (hits[2] - hits[0]).cross(hits[3] - hits[1]).normalized()
    if n.dot(look) > 0:
        n = -n
    out = max((p - hits[4]).dot(n) for p in hits)
    u = (hits[1] - hits[0] + hits[2] - hits[3])
    u = (u - n * u.dot(n)).normalized()
    return hits[4] + n * (out + lift), u, n.cross(u).normalized(), n


def fence(part, points, y0, y1, pitch=SLAT_PITCH):
    """Reja: barras horizontales por la línea `points` (x, z) entre y0 y y1, con parantes en cada esquina y en los tramos."""
    P = [Vector((x, 0, z)) for x, z in points]
    rows = int(round((y1 - y0) / pitch))
    for a, b in zip(P, P[1:]):
        for i in range(rows + 1):
            y = Y * (y0 + (y1 - y0) * i / rows)
            part.bar(a + y, b + y, Y, 0.012, 0.045, "steel")
        n = max(1, int(round((b - a).length / 0.55)))
        inward = (b - a).cross(Y).normalized() * 0.03
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            for s in (-1, 1):
                part.bar(p + inward * s + Y * (y0 - 0.02), p + inward * s + Y * (y1 + 0.02), (b - a).normalized(), 0.03, 0.012, "tile_b")


def net(part, a, b, c, d, cell=0.10, hole=None):
    """Paño de malla soldada entre cuatro puntas (a→b y d→c son lados enfrentados), con marco de tubo. `hole`: función del
    punto; true, ahí no hay alambre."""
    def wires(p0, p1, q0, q1):
        n = max(1, int(round(max((p1 - p0).length, (q1 - q0).length) / cell)))
        for i in range(1, n):
            s, e = p0.lerp(p1, i / n), q0.lerp(q1, i / n)
            up = (p1 - p0).normalized()
            if hole is None:
                part.bar(s, e, up, WIRE, WIRE, "steel", 0.3)
                continue
            steps = max(1, int(round((e - s).length / 0.1)))
            start = None
            for k in range(steps + 1):      # solo los tramos fuera del hueco
                free = k < steps and not hole(s.lerp(e, (k + 0.5) / steps))
                if free and start is None:
                    start = k
                if not free and start is not None:
                    part.bar(s.lerp(e, start / steps), s.lerp(e, k / steps), up, WIRE, WIRE, "steel", 0.3)
                    start = None
    wires(a, b, d, c)
    wires(a, d, b, c)


def tube(part, points, size=0.03, key="tile_b"):
    for p, q in zip(points, points[1:]):
        part.bar(p, q, Y if abs((q - p).normalized().y) < 0.9 else X, size, size, key, 0.25)


def surface(name):
    """Árbol de la chapa de un nodo, para apoyar piezas."""
    o = bpy.data.objects[name]
    return BVHTree.FromPolygons([o.matrix_world @ v.co for v in o.data.vertices], [list(p.vertices) for p in o.data.polygons])


def top(tree, x, z, high=5.0):
    """El punto más alto de la chapa en (x, z)."""
    p = tree.ray_cast(B(Vector((x, high, z))), Vector((0, 0, -1)))[0]
    if p is None:
        raise RuntimeError("sin techo en %.2f %.2f" % (x, z))
    return Vector((x, p.z, z))


def export(parts, path):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    material = bpy.data.materials.new("ArmorKit")
    holders, made = {}, []
    for p in parts:
        if p.last >= 2048:
            raise RuntimeError("%s: %d piezas, el tope es 2047" % (p.name, p.last))
        if p.group not in holders:
            holders[p.group] = bpy.data.objects.new(p.group, None)
            bpy.context.scene.collection.objects.link(holders[p.group])
        o, tris = p.finish(material, holders[p.group])
        made.append(o)
        print("[KIT]", p.name, "triángulos", tris, "piezas", p.last)
    if path:
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True)
    return made
