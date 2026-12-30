"""Taller de armas (Fase 3, JUG-344): piezas calcadas de las láminas de nuevos-soldados/ con medidas reales.

Las coordenadas son puntos de la lámina (recortes a 1,5x de logs/jug344); view() dice cuántos mm vale cada punto y dónde cae el origen.
Mundo: cañón a -Y, arriba +Z, derecha del arma -X, origen en la empuñadura. Anchos y profundidades, en mm.
"""
import importlib.util
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
_s = importlib.util.spec_from_file_location("base01", os.path.join(HERE, "01_build_base_soldier_and_rig.py"))
B = importlib.util.module_from_spec(_s); _s.loader.exec_module(B)

METAL, STEEL, POLY, WOOD, DARKWOOD, FDE = "Mat_Weapon_Metal", "Mat_Weapon_Steel", "Mat_Weapon_Polymer", "Mat_Weapon_Wood", "Mat_Weapon_Wood_Dark", "Mat_Weapon_FDE"
OLIVE, ALU, RUBBER, BRASS, COPPER, LENS, HOLE = "Mat_Weapon_Olive", "Mat_Weapon_Aluminium", "Mat_Weapon_Rubber", "Mat_Weapon_Brass", "Mat_Weapon_Copper", "Mat_Weapon_Lens", "Mat_Weapon_Bore"
CHECK, CHECKWOOD, CHECKFDE, MAGPOLY, BAG, WEB, RED = "Mat_Weapon_Check", "Mat_Weapon_Check_Wood", "Mat_Weapon_Check_FDE", "Mat_Weapon_Mag", "Mat_Weapon_Bag", "Mat_Weapon_Web", "Mat_Weapon_Fiber"


def material(name, col, rough, metal=0., kind="grain", edge=.0, bump=.25, spread=.16):
    """Todo procedural y medido en la posición de reposo, para hornearlo después: manchas, roce en cantos y relieve fino."""
    m = bpy.data.materials.new(name); m.use_fake_user = True
    nt = m.node_tree; new, ln = nt.nodes.new, nt.links.new
    p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    c = [float(x) ** 2.2 for x in B.rgb(col)]
    m.diffuse_color = (*c, 1)
    at = new("ShaderNodeAttribute"); at.attribute_name = "rest"

    def noise(scale, stretch=(1, 1, 1), detail=4., dist=0.):
        mp = new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch
        n = new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value, n.inputs["Detail"].default_value, n.inputs["Distortion"].default_value = scale, detail, dist
        ln(at.outputs["Vector"], mp.inputs["Vector"]); ln(mp.outputs["Vector"], n.inputs["Vector"])
        return n.outputs[0]

    def rng(v, a, b, lo, hi):
        r = new("ShaderNodeMapRange"); ln(v, r.inputs["Value"])
        for k, x in zip(("From Min", "From Max", "To Min", "To Max"), (a, b, lo, hi)):
            r.inputs[k].default_value = x
        return r.outputs[0]

    def mix(fac, a, b, mode="MIX"):
        x = new("ShaderNodeMix"); x.data_type, x.blend_type = "RGBA", mode
        for i, v in ((0, fac), (6, a), (7, b)):
            if isinstance(v, (int, float)):
                x.inputs[i].default_value = v
            elif isinstance(v, (tuple, list)):
                x.inputs[i].default_value = (*v, 1)
            else:
                ln(v, x.inputs[i])
        return x.outputs[2]
    tone = rng(noise(38), .3, .7, 1 - spread, 1 + spread)
    out = mix(1., tuple(c), tone, "MULTIPLY")
    h = None
    if kind == "wood":
        g = noise(26, (1.6, .10, 1.6), 5., .8)
        f = noise(150, (1, .05, 1), 3.)
        out = mix(rng(g, .38, .64, 0, 1), tuple(x * .42 for x in c), tuple(min(1, x * 1.35) for x in c))
        out = mix(rng(f, .45, .62, .0, .38), out, tuple(x * .28 for x in c))
        h = f
    elif kind == "check":
        def wave(rot):
            mp = new("ShaderNodeMapping"); mp.inputs["Rotation"].default_value = (rot, 0, 0)
            w = new("ShaderNodeTexWave"); w.inputs["Scale"].default_value = 145; w.bands_direction = "Z"
            ln(at.outputs["Vector"], mp.inputs["Vector"]); ln(mp.outputs["Vector"], w.inputs["Vector"])
            return w.outputs["Fac"] if "Fac" in w.outputs else w.outputs[1]
        mu = new("ShaderNodeMath"); mu.operation = "MULTIPLY"; ln(wave(.75), mu.inputs[0]); ln(wave(-.75), mu.inputs[1])
        h = mu.outputs[0]
        out = mix(rng(h, 0, .5, .55, 0), out, tuple(x * .25 for x in c))
    elif kind == "cloth":
        h = noise(900, (1, 1, 1), 1.)
    else:
        h = noise(620, (1, 1, 1), 2.)
    if edge:                                                      # pavón gastado: brilla el metal en los cantos
        geo = new("ShaderNodeNewGeometry"); bv = new("ShaderNodeBevel"); bv.samples = 6; bv.inputs["Radius"].default_value = .0011
        dot = new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"          # el canto se detecta por geometría, no por la malla
        ln(geo.outputs["Normal"], dot.inputs[0]); ln(bv.outputs[0], dot.inputs[1])
        ed = rng(dot.outputs["Value"], .995, .90, 0, 1)
        br = rng(noise(70, detail=6.), .40, .62, 0, edge)
        mu = new("ShaderNodeMath"); mu.operation = "MULTIPLY"; ln(ed, mu.inputs[0]); ln(br, mu.inputs[1])
        out = mix(mu.outputs[0], out, (.30, .29, .28) if metal else tuple(min(1, x * 2.2 + .02) for x in c))
    ln(out, p.inputs["Base Color"])
    ln(rng(noise(55, detail=6.), .3, .7, max(.05, rough - .09), min(1, rough + .09)), p.inputs["Roughness"])
    p.inputs["Metallic"].default_value = metal
    if bump:
        b = new("ShaderNodeBump"); b.inputs["Strength"].default_value, b.inputs["Distance"].default_value = bump, .0006 if kind == "check" else .00025
        ln(h, b.inputs["Height"]); ln(b.outputs["Normal"], p.inputs["Normal"])
    return m


def materials():
    material(METAL, "2b2c2e", .42, .70, edge=1.)
    material(STEEL, "4c4c4b", .38, .85, edge=.6)
    material(ALU, "8d8c88", .45, .85, edge=.5)
    material(POLY, "232425", .60, edge=.18, bump=.5)
    material(MAGPOLY, "2e2623", .48, edge=.25, spread=.3)
    material(RUBBER, "1b1b1c", .82, bump=.6)
    material(WOOD, "6e3b22", .42, kind="wood", edge=.25)
    material(DARKWOOD, "43291e", .46, kind="wood", edge=.25)
    material(FDE, "7e6b50", .60, edge=.25, bump=.4)
    material(OLIVE, "4a4a2c", .52, .1, edge=.55, spread=.12)
    material(BRASS, "b08a45", .30, .95, edge=.3, bump=0)
    material(COPPER, "a8643f", .32, .95, bump=0)
    material(CHECK, "232425", .66, kind="check", bump=1.)
    material(CHECKWOOD, "5c321e", .55, kind="check", bump=1.)
    material(CHECKFDE, "78664c", .68, kind="check", bump=1.)
    material(BAG, "6f6043", .93, kind="cloth", bump=.8, edge=.1)
    material(WEB, "6d6040", .92, kind="cloth", bump=.8)
    material(HOLE, "050505", .9, bump=0, spread=0)
    material(RED, "a01812", .35, bump=0)
    m = material(LENS, "16222c", .06, bump=0, spread=0)
    next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Coat Weight"].default_value = 1


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for a in list(bpy.data.materials):
        bpy.data.materials.remove(a)
    bpy.context.scene.collection.children.link(bpy.data.collections.new("05_WEAPONS"))
    materials()


def safe(poly, r, bevel):
    """Un arco más chico que el bisel se cruza consigo mismo: se agranda si hay lugar o queda en esquina viva. Devuelve contorno y bisel posible."""
    n, out, short = len(poly), [], 1e9
    for i, q in enumerate(poly):
        p, a, b = Vector(q[:2]), Vector(poly[i - 1][:2]), Vector(poly[(i + 1) % n][:2])
        u, v = a - p, b - p
        if u.length < 1e-6 or v.length < 1e-6:
            continue
        rad = q[2] if len(q) > 2 else r
        ang = u.angle(v)
        short = min(short, v.length)
        if ang < 3.05 and rad >= .3:
            room = min(u.length, v.length) * .48 * math.tan(ang / 2)
            rad = min(rad, room)
            if rad < bevel * 1.08:
                rad = bevel * 1.08 if room >= bevel * 1.08 else 0.
        out.append((p.x, p.y, rad))
    return out, short


def rounded(poly, r):
    """Esquinas redondeadas. Cada punto: (x, y) o (x, y, radio)."""
    n, out = len(poly), []
    for i, q in enumerate(poly):
        p, a, b = Vector(q[:2]), Vector(poly[i - 1][:2]), Vector(poly[(i + 1) % n][:2])
        rad = q[2] if len(q) > 2 else r
        u, v = a - p, b - p
        if rad < .3 or u.length < 1e-6 or v.length < 1e-6:
            out.append(p); continue
        ang = u.angle(v)
        if ang > 3.05:
            out.append(p); continue
        t = min(rad / math.tan(ang / 2), u.length * .48, v.length * .48)
        s, e = p + u.normalized() * t, p + v.normalized() * t
        k = max(2, int((math.pi - ang) / .30))
        out += [s.lerp(p, j / k).lerp(p.lerp(e, j / k), j / k) for j in range(k + 1)]
    return out


def pill(x0, y0, x1, y1, r):
    """Ranura redondeada entre dos puntos."""
    a, b = Vector((x0, y0)), Vector((x1, y1))
    d = (b - a).normalized() if (b - a).length else Vector((1, 0)); q = math.atan2(d.y, d.x)
    return [(b.x + r * math.cos(q - math.pi / 2 + i * math.pi / 6), b.y + r * math.sin(q - math.pi / 2 + i * math.pi / 6), 0) for i in range(7)] + \
           [(a.x + r * math.cos(q + math.pi / 2 + i * math.pi / 6), a.y + r * math.sin(q + math.pi / 2 + i * math.pi / 6), 0) for i in range(7)]


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


class Gun:
    def __init__(self, name):
        self.name, self.parts, self.points, self.cur = name, {name: []}, {}, name
        self.pivot = {name: Vector()}

    # ---- marco
    def view(self, facing, mm, px, py, u=0., z=0.):
        """facing 1: el cañón mira a la derecha de la lámina; -1: a la izquierda. (px, py) cae en u mm hacia delante y z mm arriba."""
        self.f, self.mm, self.px, self.py, self.u0, self.z0 = facing, mm, px, py, u, z
        return self

    def P(self, x, y, side=0.):
        return Vector((side, -((x - self.px) * self.mm * self.f + self.u0), (self.py - y) * self.mm + self.z0)) / 1000

    def part(self, name=None, x=None, y=None, side=0.):
        """Pieza móvil hija, con su origen en el punto donde gira o se saca."""
        self.cur = name or self.name
        if name and name not in self.parts:
            self.parts[name] = []; self.pivot[name] = self.P(x, y, side)

    def point(self, name, x, y):
        self.points[name] = self.P(x, y)

    # ---- piezas
    shift = None                                                     # corrimiento de todo lo que se agregue (miras puestas al costado)

    def put(self, me, mat, cuts=()):
        if self.shift:
            me.transform(Matrix.Translation(self.shift))
        ob = bpy.data.objects.new("p", me)
        bpy.context.scene.collection.objects.link(ob)
        for c in cuts:                                              # (contorno, desde mm, hasta mm): atraviesa o rebaja un costado
            k = self.solid(c[0], abs(c[2] - c[1]), (c[1] + c[2]) / 2, 0, c[3] if len(c) > 3 else 1.5, 0)
            kb = bpy.data.objects.new("k", k); bpy.context.scene.collection.objects.link(kb)
            m = ob.modifiers.new("b", "BOOLEAN"); m.object, m.operation, m.solver = kb, "DIFFERENCE", "EXACT"
            B.activate(ob); bpy.ops.object.modifier_apply(modifier="b")
            bpy.data.objects.remove(kb, do_unlink=True)
        ob.data.materials.clear(); ob.data.materials.append(bpy.data.materials[mat])
        for q in ob.data.polygons:
            q.material_index = 0
        self.parts[self.cur].append(ob)
        return ob

    def solid(self, poly, width, side, bevel, r, res, holes=()):
        cu = bpy.data.curves.new("c", "CURVE"); cu.dimensions, cu.fill_mode = "2D", "BOTH"
        k = 1000.                                                    # la curva trabaja en milímetros: en metros pierde precisión
        b = min(bevel, width * .49)
        if len(poly) < 13:                                            # los contornos ya curvados (ranuras, flejes) traen su propio detalle
            poly, short = safe(poly, r, b / self.mm)
            b = min(b, short * self.mm * .45)
        for loop in [rounded(poly, r)] + [rounded(h, r) for h in holes]:
            pts = []
            for q in loop:
                w = self.P(q[0], q[1]) * k
                if not pts or (Vector((w.y, w.z)) - pts[-1]).length > .03:
                    pts.append(Vector((w.y, w.z)))
            s = cu.splines.new("POLY"); s.points.add(len(pts) - 1); s.use_cyclic_u = True
            for a, w in zip(s.points, pts):
                a.co = (w.x, w.y, 0, 1)
        cu.extrude, cu.bevel_depth, cu.offset, cu.bevel_resolution = width / 2 - b, b, -b, res
        ob = bpy.data.objects.new("c", cu); bpy.context.scene.collection.objects.link(ob)
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bpy.data.objects.remove(ob, do_unlink=True); bpy.data.curves.remove(cu)
        bm = bmesh.new(); bm.from_mesh(me)
        for v in bm.verts:
            v.co = Vector((v.co.z + side, v.co.x, v.co.y)) / k
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.00001)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        return me

    def flat(self, poly, width, mat, bevel=1.2, r=2.5, side=0., holes=(), cuts=(), res=1):
        """Perfil recortado y extruido a lo ancho, con cantos biselados."""
        return self.put(self.solid(poly, width, side, bevel, r, res, holes), mat, cuts)

    def loft(self, pairs, width, mat, p=3., cuts=(), seg=36, side=0., over=1.):
        """Moldeado por secciones: cada par de puntos (A, B) de la lámina es el alto de una sección redondeada; width, su ancho en mm."""
        w = width if isinstance(width, (list, tuple)) else [width] * len(pairs)
        vs, fs = [], []
        for (a, b), k in zip(pairs, w):
            A, B_ = self.P(*a), self.P(*b); c, h = (A + B_) / 2, (A - B_) / 2
            for i in range(seg):
                q = 2 * math.pi * i / seg
                co, si = math.cos(q), math.sin(q)
                vs.append(c + h * math.copysign(abs(co) ** (2 / p), co) + Vector((side / 1000 + k / 2000 * math.copysign(abs(si) ** (2 / p), si), 0, 0)))
        n = len(pairs)
        for j in range(n - 1):
            fs += [(j * seg + i, j * seg + (i + 1) % seg, (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i) for i in range(seg)]
        fs += [tuple(range(seg)), tuple((n - 1) * seg + i for i in range(seg))]
        me = bpy.data.meshes.new("l"); me.from_pydata(vs, [], fs)
        bm = bmesh.new(); bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        cap = [e for e in bm.edges if len(e.link_faces) == 2 and any(len(f.verts) == seg for f in e.link_faces)]
        bmesh.ops.bevel(bm, geom=cap, offset=over / 1000, segments=2, profile=.5, affect="EDGES", clamp_overlap=True)
        bm.to_mesh(me); bm.free()
        return self.put(me, mat, cuts)

    def along(self, rows, width, mat, **kw):
        """loft a lo largo del arma: filas (x, arriba, abajo)."""
        return self.loft([((x, a), (x, b)) for x, a, b in rows], width, mat, **kw)

    def strip(self, path, thick, width, mat, side=0., bevel=.6, smooth=True):
        """Fleje que sigue un camino (guardamonte, gatillo, costillas). thick en puntos de la lámina."""
        q = [Vector(p) for p in path]
        if smooth and len(q) > 2:
            f = []
            for i in range(len(q) - 1):
                a, b, c, d = q[max(0, i - 1)], q[i], q[i + 1], q[min(len(q) - 1, i + 2)]
                for j in range(5):
                    t = j / 5
                    f.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
            q = f + [q[-1]]
        up, dn = [], []
        for i, p in enumerate(q):
            d = (q[min(i + 1, len(q) - 1)] - q[max(i - 1, 0)]).normalized()
            n = Vector((-d.y, d.x)) * thick / 2
            up.append(p + n); dn.append(p - n)
        return self.flat([(*p, 0) for p in up + dn[::-1]], width, mat, bevel, 0, side)

    def lathe(self, axis, rings, mat, cuts=(), seg=28, arc=None, cap=True, ribs=0, depth=0.):
        """Torneado. axis: función t, ángulo, radio -> punto. rings: (posición, radio en puntos). arc: tramo en radianes."""
        a0, a1 = arc or (0, 2 * math.pi)
        n = seg if not arc else max(3, int(seg * (a1 - a0) / 6.283) + 1)
        vs, fs = [], []
        for t, r in rings:
            for i in range(n):
                a = a0 + (a1 - a0) * i / (n if not arc else n - 1)
                k = 1 - (depth * (.5 + .5 * math.cos(a * ribs)) if ribs else 0)
                vs.append(axis(t, a, r * k))
        m = n if not arc else n - 1
        for j in range(len(rings) - 1):
            fs += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(m)]
        if cap and not arc:
            fs += [tuple(range(n)), tuple((len(rings) - 1) * n + i for i in range(n))]
        me = bpy.data.meshes.new("t"); me.from_pydata(vs, [], fs)
        bm = bmesh.new(); bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.00002)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        return self.put(me, mat, cuts)

    def turn(self, y, rings, mat, side=0., **kw):
        """Torneado a lo largo del cañón, con filo suavizado en cada escalón."""
        soft = []
        for i, (x, r) in enumerate(rings):
            soft.append((x, r))
        e = .8
        out = [(soft[0][0], max(.1, soft[0][1] - e)), (soft[0][0] + (e if soft[1][0] > soft[0][0] else -e), soft[0][1])] + soft[1:-1]
        s = 1 if soft[-1][0] > soft[-2][0] else -1
        out += [(soft[-1][0] - e * s, soft[-1][1]), (soft[-1][0], max(.1, soft[-1][1] - e))]
        ax = lambda t, a, r: self.P(t, y - r * math.cos(a), side) + Vector((math.sin(a) * r * self.mm / 1000, 0, 0))
        return self.lathe(ax, out, mat, **kw)

    def disc(self, x, y, r, a, b, mat, seg=20, slot=False, **kw):
        """Cilindro a lo ancho, de a mm a b mm (tornillos, pernos, perillas)."""
        e = min(.5, abs(b - a) * .3) * (1 if b > a else -1)
        ax = lambda t, q, rr: self.P(x + math.cos(q) * rr, y + math.sin(q) * rr, t)
        q = .5 / self.mm
        o = self.lathe(ax, [(a, r - q), (a + e, r), (b - e, r), (b, r - q)], mat, seg=seg, **kw)
        if slot:
            for s in ((a, a - e), (b, b + e)) if slot == 2 else ((b, b + e),):
                self.flat(pill(x - r * .55, y - r * .2, x + r * .55, y + r * .2, r * .13), .25, HOLE, 0, 0, s[0] + (s[1] - s[0]) * .1)
        return o

    def both(self, x, y, r, half, out, mat, **kw):
        """El mismo remache o tornillo de los dos lados."""
        for s in (1, -1):
            self.disc(x, y, r, s * (half - .6), s * (half + out), mat, seg=12, **kw)

    def tube(self, path, r, mat, seg=12):
        """Caño por puntos (x, y, lado mm). r en puntos; o un radio por punto."""
        q = [self.P(*p) for p in path]
        rr = r if isinstance(r, (list, tuple)) else [r] * len(q)
        f, g = [], []
        for i in range(len(q) - 1):
            a, b, c, d = q[max(0, i - 1)], q[i], q[i + 1], q[min(len(q) - 1, i + 2)]
            for j in range(6):
                t = j / 6
                f.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)); g.append(rr[i] + (rr[i + 1] - rr[i]) * t)
        f.append(q[-1]); g.append(rr[-1])
        rings = []
        for i, p in enumerate(f):
            d = (f[min(i + 1, len(f) - 1)] - f[max(i - 1, 0)]).normalized()
            u = d.cross(Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 0, 1))).normalized()
            rings.append((p, u, d.cross(u), g[i] * self.mm / 1000))
        return self.lathe(lambda t, a, r_: rings[t][0] + (rings[t][1] * math.cos(a) + rings[t][2] * math.sin(a)) * r_, [(i, k[3]) for i, k in enumerate(rings)], mat, seg=seg)

    def rail(self, x0, x1, y, mat, side="top", at=0., width=21., rise=9.):
        """Riel Picatinny: base y dientes cada 10 mm. at: desplazamiento a lo ancho (mm) para los laterales. rise en mm."""
        h, step = rise / self.mm, 10.0 / self.mm
        n = max(1, int((abs(x1 - x0) + step * .47) / step))
        lo, hi = min(x0, x1), max(x0, x1)
        if side in ("top", "bottom"):
            s = 1 if side == "top" else -1
            self.flat(rect(lo, y, hi, y - s * h * .55), width * .74, mat, .5, 0)
            for i in range(n):
                x = lo + i * step
                self.flat(rect(x, y - s * h * .45, x + step * .53, y - s * h), width, mat, .8, 0)
        else:
            s = 1 if side == "left" else -1
            w = width / self.mm / 2
            self.flat(rect(lo, y - w * .74, hi, y + w * .74), rise * .6, mat, .5, 0, s * (at + rise * .3))
            for i in range(n):
                x = lo + i * step
                self.flat(rect(x, y - w, x + step * .53, y + w), rise * .55, mat, .8, 0, s * (at + rise * .72))

    # ---- cierre
    def build(self):
        root = None
        out = []
        for name, obs in self.parts.items():
            if not obs:
                continue
            B.activate(*obs); bpy.ops.object.join()
            ob = bpy.context.view_layer.objects.active
            ob.name = ob.data.name = name if name == self.name else "%s.%s" % (self.name, name)
            bpy.context.scene.collection.objects.unlink(ob)
            bpy.data.collections["05_WEAPONS"].objects.link(ob)
            B.shade(ob, 32)
            m = ob.modifiers.new("n", "WEIGHTED_NORMAL"); m.keep_sharp, m.weight = True, 100    # caras planas sin sombras diagonales
            B.activate(ob); bpy.ops.object.modifier_apply(modifier="n")
            B.store_rest(ob)
            off = self.pivot[name]
            ob.data.transform(Matrix.Translation(-off))
            if name == self.name:
                root = ob
            else:
                ob.parent, ob.location = root, off
            ob["part"] = name
            out.append(ob)
        for name, p in self.points.items():
            e = bpy.data.objects.new("%s.%s" % (self.name, name), None); e.empty_display_size = .03
            bpy.data.collections["05_WEAPONS"].objects.link(e)
            e.parent, e.location = root, p
        t = [(o["part"], B.tris(o)) for o in out]
        ys = [v.co.y for v in root.data.vertices]
        print("ARMA %-14s total=%d largo=%.0f mm %s puntos=%s" % (self.name, sum(k for _, k in t), (max(ys) - min(ys)) * 1000, t, list(self.points)))
        return root


def finish(name):
    out = os.path.join(B.OUT, name)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)


# ------------------------------------------------------------------ piezas que se repiten
def bore(g, x, y, r):
    g.disc_axis = None
    ax = lambda t, a, k: g.P(t, y - k * math.cos(a)) + Vector((math.sin(a) * k * g.mm / 1000, 0, 0))
    g.lathe(ax, [(x + .4 * g.f, r * .98), (x + .5 * g.f, r * .5)], HOLE, seg=16)


def holo(g, x, y, body=METAL, up=0.):
    """Mira holográfica. (x, y): centro de la base en la lámina de esa arma."""
    keep = (g.f, g.mm, g.px, g.py, g.u0, g.z0)
    p = g.P(x, y) * 1000
    g.view(1, .4967, 865, 160, -p.y, p.z)
    g.flat([(795, 158), (798, 92), (815, 66), (915, 66), (935, 90), (938, 158)], 50, body, 2.5, 5, cuts=[([(822, 50), (906, 50), (906, 82), (822, 82)], -18, 18)])
    for s in (1, -1):                                               # capucha: dos paredes, techo y vidrio
        g.flat([(806, 80), (817, 17), (909, 17), (922, 82)], 3.6, body, .9, 5, s * 22.5, holes=[])
    g.flat([(817, 10), (909, 10), (910, 18), (816, 18)], 48.5, body, 1.5, 2)
    g.flat(rect(838, 18, 841, 78), 42, LENS, 0, 0)
    g.flat(rect(888, 18, 891, 78), 42, LENS, 0, 0)
    for bx, by, r in ((842, 98, 20), (908, 108, 17)):
        for s in (1, -1):
            g.disc(bx, by, r, s * 24, s * 26.2, body); g.disc(bx, by, r * .62, s * 25, s * 27.4, RUBBER)
    g.disc(966, 110, 27, -21, 24, body, 28, slot=True); g.disc(966, 110, 21, 23, 25.5, METAL, 24, slot=True)
    g.flat([(925, 95), (966, 86), (966, 134), (930, 140)], 40, body, 2, 3)
    g.flat(rect(812, 148, 936, 172), 30, body, 1.5, 3)
    g.disc(892, 152, 9, -18, 20, METAL, 16, slot=True)
    g.f, g.mm, g.px, g.py, g.u0, g.z0 = keep


def acog(g, x, y):
    """Mira de aumento 4x con montura. (x, y): centro de la base."""
    keep = (g.f, g.mm, g.px, g.py, g.u0, g.z0)
    p = g.P(x, y) * 1000
    g.view(1, .5773, 790, 208, -p.y, p.z)
    g.turn(134, [(606, 31), (614, 33), (630, 33), (634, 29), (640, 32), (648, 32), (652, 27), (690, 27), (694, 31), (752, 31), (770, 30), (800, 31), (840, 38), (872, 43), (884, 44)], METAL, seg=32)
    g.turn(134, [(604, 25), (607, 24)], LENS); g.turn(134, [(884, 39), (886, 38)], LENS, seg=32)
    g.flat([(660, 100), (700, 96), (700, 172), (660, 168)], 26, METAL, 2, 3)
    g.flat([(690, 98), (758, 98), (800, 96), (850, 98), (840, 172), (742, 176), (690, 168)], 28, METAL, 4, 8)
    for s in (1, -1):
        g.disc(724, 132, 20, s * 14, s * 24, METAL, 24, ribs=24, depth=.06); g.disc(724, 132, 13, s * 23, s * 25, METAL, slot=True)
    g.flat(rect(704, 80, 742, 102), 17, METAL, 2, 5)
    g.flat([(770, 88), (862, 80), (878, 82), (874, 96), (770, 100)], 9, METAL, 1.5, 3)
    g.flat([(780, 84), (860, 76), (860, 81), (780, 89)], 4, RED, .5, 1)
    g.flat([(716, 176), (740, 166), (850, 166), (870, 182), (870, 206), (716, 208)], 27, METAL, 1.5, 3)
    for sx in (742, 848):
        g.disc(sx, 200, 9, -16, 17, METAL, 14, slot=True)
    g.f, g.mm, g.px, g.py, g.u0, g.z0 = keep


def cartridge(g, x0, y, side, case_r, total, body=BRASS):
    """Cartucho a lo largo del cañón: culote, vaina, cuello y punta, más el eslabón."""
    L = total / g.mm
    g.turn(y, [(x0, case_r), (x0 + L * .025, case_r), (x0 + L * .03, case_r * .84), (x0 + L * .05, case_r * .84), (x0 + L * .06, case_r * .97), (x0 + L * .56, case_r * .90), (x0 + L * .64, case_r * .64), (x0 + L * .70, case_r * .62)], body, side, seg=14)
    g.turn(y, [(x0 + L * .69, case_r * .56), (x0 + L * .80, case_r * .54), (x0 + L * .92, case_r * .32), (x0 + L, case_r * .06)], COPPER, side, seg=14)
    g.turn(y, [(x0 + L * .22, case_r * 1.06), (x0 + L * .46, case_r * 1.05)], STEEL, side, seg=14)
