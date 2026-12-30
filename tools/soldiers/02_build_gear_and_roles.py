"""Fase 2 de los soldados nuevos (JUG-341): cascos, cabezas, chalecos, mochilas, cinturones, cintas y roles.

  blender --background --factory-startup --python-exit-code 1 --python tools/soldiers/02_build_gear_and_roles.py
Lee source/soldier_base.blend (Fase 1) y escribe source/soldier_gear.blend y source/loadouts.json.
Sufijos: BR azul regular, BS azul especial, RR rojo regular, RS rojo especial. Sin banderas ni marcas.
"""
import importlib.util
import json
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("base", os.path.join(HERE, "01_build_base_soldier_and_rig.py"))
B = importlib.util.module_from_spec(spec)
spec.loader.exec_module(B)
J, V, loft, tube, box = B.J, B.V, B.loft, B.tube, B.box
G, H, np = B.G, B.H, B.np
import faces as F  # noqa: E402
from mathutils import noise  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
RND = random.Random(341)

KIT = {  # tela del uniforme, tela del equipo, correas, botas, guantes
    "BR": dict(top="Mat_MM14_Body", legs="Mat_MM14_Body", gear="Mat_MM14", web="Mat_Webbing_Tan", boots="Mat_Boots_Tan", gloves="Mat_Gloves_Tan", pad="Mat_Webbing_Tan"),
    "BS": dict(top="Mat_Softshell_Olive_Body", legs="Mat_Multicam_Body", gear="Mat_Multicam", web="Mat_Webbing_Tan", boots="Mat_Boots_Tan", gloves="Mat_Gloves_Tan", pad="Mat_Webbing_Tan"),
    "RR": dict(top="Mat_EMR_Body", legs="Mat_EMR_Body", gear="Mat_EMR", web="Mat_Webbing_Olive", boots="Mat_Boots_Dark", gloves="Mat_Gloves_Dark", pad="Mat_Webbing_Olive"),
    "RS": dict(top="Mat_Gorka_Khaki_Body", legs="Mat_Gorka_Khaki_Body", gear="Mat_ATACS_FG", web="Mat_Webbing_Olive", boots="Mat_Boots_Dark", gloves="Mat_Gloves_Dark", pad="Mat_Webbing_Olive"),
}


# ------------------------------------------------------------------ piezas
class Piece:
    """Malla de varias partes y materiales, colgada de un hueso (parent_type = BONE)."""

    def __init__(self, name, bone, col):
        self.name, self.bone, self.col, self.parts = name, bone, col, []

    def add(self, part, mat):
        self.parts += [(p, mat) for p in (part if isinstance(part, list) else [part])]
        return self

    def build(self, smooth=38, bevel=.0012):
        ob = B.to_object(self.name, [p for p, _ in self.parts], self.col)
        mats = []
        for _, m in self.parts:
            if m not in mats:
                mats.append(m)
                ob.data.materials.append(bpy.data.materials[m])
        i = 0
        for (_, fs), m in self.parts:
            for _ in fs:
                ob.data.polygons[i].material_index = mats.index(m)
                i += 1
        if bevel:
            m = ob.modifiers.new("canto", "BEVEL")
            m.width, m.segments, m.limit_method, m.angle_limit = bevel, 2, "ANGLE", math.radians(48)
            m.use_clamp_overlap, m.harden_normals = True, False
            B.activate(ob)
            bpy.ops.object.modifier_apply(modifier="canto")
        B.shade(ob, smooth)
        B.store_rest(ob)
        attach(ob, self.bone)
        return ob


def loose(ob, soft, rigid=False):
    """Mochila suelta (JUG-344): el cuerpo sigue a `pack`; abajo, si es de tela, cede con `pack_low`; las correas quedan tomadas al chaleco."""
    ob.parent, ob.parent_type = None, "OBJECT"
    ob.matrix_parent_inverse = Matrix.Identity(4)
    g = {n: ob.vertex_groups.new(name=n) for n in ("chest", "pack", "pack_low")}
    for v in ob.data.vertices:
        t = max(0., min(1., (v.co.y - .105) / .062))
        t = 1. if rigid else t * t * (3 - 2 * t)
        q = max(0., min(1., (1.36 - v.co.z) / .20)) * soft
        for n, w in (("chest", 1 - t), ("pack", t * (1 - q)), ("pack_low", t * q)):
            if w > .004:
                g[n].add([v.index], w, "REPLACE")
    rig = bpy.data.objects["Armature_Soldier"]
    ob.parent = rig
    ob.modifiers.new("Armature", "ARMATURE").object = rig
    return ob


def attach(ob, bone):
    rig = bpy.data.objects["Armature_Soldier"]
    ob.parent, ob.parent_type, ob.parent_bone = rig, "BONE", bone
    b = rig.data.bones[bone]
    ob.matrix_parent_inverse = (b.matrix_local @ Matrix.Translation((0, b.length, 0))).inverted()


def torso(x, z, sign, grow=0.):
    """Superficie del torso vestido: y para un x y una altura. sign -1 = pecho, 1 = espalda."""
    zs = [r[0] for r in B.JACKET]
    w, f, b, yc = (float(B.np.interp(z, zs, [r[i] for r in B.JACKET])) for i in (1, 2, 3, 4))
    q = max(0., 1 - min(1., abs(x) / (w + grow)) ** 2.5) ** .4
    return yc + sign * ((f if sign < 0 else b) + grow) * q


def frame(x, z, sign, off=0.):
    """Punto y ejes (ancho, hacia fuera, arriba) sobre el torso."""
    d = .01
    t = Vector((2 * d, torso(x + d, z, sign, off) - torso(x - d, z, sign, off), 0)).normalized()
    n = t.cross(Z) if sign < 0 else Z.cross(t)
    if n.y * sign < 0:
        n = -n
    return Vector((x, torso(x, z, sign, off), z)), Matrix((n.cross(Z).normalized() * -1, n, Z)).transposed()


def rbox(c, size, R=None, ch=.25, top=.90, bottom=.94, rows=3):
    """Bolsa de tela: esquinas redondas, panza, costura hundida arriba y abajo y arruga leve. c = centro de la cara apoyada; crece en +Y local.
    rows=2 es una pieza chata y rígida (parche, tapa, hebilla)."""
    R = R or Matrix.Identity(3)
    w, d, h = size[0] / 2, size[1], size[2]
    k = max(ch * min(w, d), .0008)
    soft = rows == 3 and min(size) > .024
    out = [(-w, 0), (w, 0)]
    n = 5 if soft else 3
    side = max(1, int(w * 2 / .014)) if soft else 1
    deep = max(1, int((d - k) / .014)) if soft else 1
    out += [(w, (d - k) * i / deep) for i in range(1, deep)]
    out += [(w - k + k * math.cos(a), d - k + k * math.sin(a)) for a in [math.pi / 2 * i / n for i in range(n + 1)]]
    out += [(w - k - (2 * w - 2 * k) * i / side, d) for i in range(1, side)]
    out += [(-w + k - k * math.sin(a), d - k + k * math.cos(a)) for a in [math.pi / 2 * i / n for i in range(n + 1)]]
    out += [(-w, (d - k) * i / deep) for i in range(deep - 1, 0, -1)]
    if soft:
        m = max(4, int(h / .014))
        e = .0045
        lev = [(-h / 2, bottom - .03), (-h / 2 + .002, bottom), (-h / 2 + e, bottom + .012), (-h / 2 + e + .0015, bottom - .004), (-h / 2 + e + .003, bottom + .02)]
        lev += [(-h / 2 + e + .003 + (h - 2 * e - .006) * i / m, (bottom + .02) + (top - bottom) * i / m) for i in range(1, m)]
        lev += [(h / 2 - e - .003, top + .015), (h / 2 - e - .0015, top - .008), (h / 2 - e, top + .008), (h / 2 - .002, top), (h / 2, top - .03)]
    else:
        lev = [(-h / 2, bottom), (-h / 2 + k * .8, 1), (h / 2 - k * .8, 1), (h / 2, top)] if rows == 3 else [(-h / 2, bottom), (h / 2, top)]
    vs = []
    for z, s in lev:
        t = max(0., 1 - (2 * z / h) ** 2)
        for x, y in out:
            q = Vector((x * s, y * s if y else 0, z))
            if soft and y > d * .3:
                u = max(0., 1 - (x / w) ** 2)
                q.y += min(.008, d * .16) * t ** .7 * u ** .6                                      # panza
                p = Vector(c) + R @ q
                q.y += .0016 * noise.noise(p * 55) + .0012 * noise.noise(Vector((p.x * 40, p.y * 40, p.z * 130)))
            elif soft and y > 0:
                q.x += math.copysign(.003 * t, x)
            vs.append(Vector(c) + R @ q)
    n = len(out)
    fs = [(r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i) for r in range(len(lev) - 1) for i in range(n)]
    return vs, fs + [tuple(reversed(range(n))), tuple(range((len(lev) - 1) * n, len(lev) * n))]


def buckle(c, R, w=.030, h=.022):
    """Hebilla de apriete lateral."""
    c = Vector(c)
    return [rbox(c, (w, .006, h * .62), R, .35, 1, 1, 2), rbox(c + R @ Vector((0, .001, -h * .5)), (w * .74, .006, h * .45), R, .3, 1, .9, 2),
            rbox(c + R @ Vector((w * .46, .001, -h * .22)), (.004, .005, h * .7), R, .3, 1, 1, 2), rbox(c + R @ Vector((-w * .46, .001, -h * .22)), (.004, .005, h * .7), R, .3, 1, 1, 2)]


def plate(rows, sign, off, thick, cols=6, edge=.007):
    """Panel acolchado pegado al torso: canto redondo, costura a 7 mm del borde. rows: (altura, medio ancho)."""
    zs, hw = [r[0] for r in rows], [r[1] for r in rows]
    H0 = zs[-1] - zs[0]
    levs = [0, .0015, .004, .0070, .0082, .0094] ; nz = max(8, int(H0 / .010))
    tz = levs + [levs[-1] + (H0 - 2 * levs[-1]) * i / nz for i in range(1, nz)] + [H0 - x for x in reversed(levs)]
    W0 = max(hw) * 2 ; nx = max(8, int(W0 / .010))
    tx = levs + [levs[-1] + (W0 - 2 * levs[-1]) * i / nx for i in range(1, nx)] + [W0 - x for x in reversed(levs)]
    vs, fs = [], []
    for dz in tz:
        z = zs[0] + dz
        half = float(np.interp(z, zs, hw))
        for dx in tx:
            x = (2 * dx / W0 - 1) * half
            e = min(dx, W0 - dx, dz, H0 - dz)
            g = {0: -.012, .0015: thick - edge, .004: thick - edge * .30, .0070: thick, .0082: thick - .0022}.get(min(levs, key=lambda q: abs(q - e)) if e < .0088 else 9, thick)
            g += .0010 * noise.noise(Vector((x * 30, 0, z * 45))) if e > .009 else 0
            vs.append(Vector((x, torso(x * .92, z, sign, off) + sign * g, z)))
    m = len(tx)
    fs = [(j * m + i, j * m + i + 1, (j + 1) * m + i + 1, (j + 1) * m + i) for j in range(len(tz) - 1) for i in range(m - 1)]
    if sign > 0:
        fs = [tuple(reversed(f)) for f in fs]
    return G.Patch((vs, fs))


def band(z0, z1, off, thick, seg=80):
    """Faja alrededor del torso."""
    def ring(z, g):
        zs = [r[0] for r in B.JACKET]
        w, f, b, yc = (float(B.np.interp(z, zs, [r[i] for r in B.JACKET])) for i in (1, 2, 3, 4))
        return (Vector((0, yc, z)), X, Y, w + g, (f + g, b + g), 2.5)
    vs, fs = loft([ring(z0, off - .006), ring(z0, off + thick - .002), ring(z0 + .002, off + thick), ring(z0 + .006, off + thick), ring(z0 + .0072, off + thick - .0012), ring(z0 + .0084, off + thick),
                   ring(z1 - .0084, off + thick), ring(z1 - .0072, off + thick - .0012), ring(z1 - .006, off + thick), ring(z1 - .002, off + thick), ring(z1, off + thick - .002), ring(z1, off - .006)], seg)
    return vs, fs[:-2]


def ring_band(a, b, t0, t1, ru, rv, seg=12, thick=.004, shift=Vector()):
    """Cinta o correa alrededor de un miembro, entre dos fracciones de su largo."""
    a, b = Vector(a) + shift, Vector(b) + shift
    d = (b - a).normalized()
    u = d.cross(Vector((0, -1, 0))).normalized()
    v = u.cross(d).normalized()
    P = [(a.lerp(b, t0), -.004), (a.lerp(b, t0), thick), (a.lerp(b, t1), thick), (a.lerp(b, t1), -.004)]
    e = d * min(.002, (b - a).length * (t1 - t0) * .2)
    P = [P[0], (P[1][0], thick - .0014), (P[1][0] + e, thick), (P[2][0] - e, thick), (P[2][0], thick - .0014), P[3]]
    vs, fs = loft([(p, u, v, ru + g, rv + g, 2.2) for p, g in P], seg * 4)
    return vs, fs[:-2]


def ribbon(points, width, thick=.007, up=None, fine=True):
    """Correa por una serie de puntos (curva suave); up: normales hacia fuera."""
    P = [Vector(p) for p in points]
    N = [Vector(up[i] if isinstance(up, list) else up or (0, -1, 0)).normalized() for i in range(len(P))]
    if fine and len(P) > 2:
        Q, M = [], []
        E = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
        for i in range(len(P) - 1):
            a, b, c, d = E[i:i + 4]
            for k in range(5):
                t = k / 5
                Q.append(((b * 2) + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t ** 2 + (b * 3 - a - c * 3 + d) * t ** 3) * .5)
                M.append(N[i].lerp(N[i + 1], t).normalized())
        P, N = Q + [P[-1]], M + [N[-1]]
    prof = [(-1, 0), (-1, .7), (-.94, 1), (-.70, 1), (-.62, .72), (-.54, 1), (.54, 1), (.62, .72), (.70, 1), (.94, 1), (1, .7), (1, 0)] if width > .013 else [(-1, 0), (-1, .7), (-.8, 1), (.8, 1), (1, .7), (1, 0)]
    vs, fs, n = [], [], len(prof)
    for i, p in enumerate(P):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        nn = (N[i] - d * N[i].dot(d)).normalized()
        s = d.cross(nn).normalized() * width / 2
        vs += [p + s * x + nn * thick * y for x, y in prof]
    for i in range(len(P) - 1):
        for k in range(n):
            a, b = i * n + k, i * n + (k + 1) % n
            fs.append((a, b, b + n, a + n))
    m = (len(P) - 1) * n
    return vs, fs + [tuple(reversed(range(n))), tuple(range(m, m + n))]


def cyl(a, b, r0, r1=None, seg=10):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.orthogonal().normalized()
    return loft([(a, u, d.cross(u), r0, r0, 2), (b, u, d.cross(u), r1 or r0, r1 or r0, 2)], max(20, seg * 2))


def rod(a, d, spec, seg=8):
    """Sólido de revolución: spec = (distancia, radio)."""
    a, d = Vector(a), Vector(d).normalized()
    u = d.orthogonal().normalized()
    return loft([(a + d * t, u, d.cross(u), r, r, 2) for t, r in spec], max(16, seg * 3))


def cross_patch(c, R, s):
    """Cruz blanca sobre verde: se ve desde arriba y no usa el emblema protegido de la cruz roja."""
    q = lambda w, h, o: ([Vector(c) + R @ Vector((x * w / 2, o, z * h / 2)) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0, 1, 2, 3)])
    base = rbox(c, (s, .006, s), R, .1, 1, 1, 2)
    a, b = q(s * .72, s * .24, .0068), q(s * .24, s * .72, .0072)
    return base, [a, b]


# ------------------------------------------------------------------ cabeza
def dome(rim, rx, ry, cy, top, seg=24, rows=6, flare=.006, cloth=0.):
    """Casco: rim(a) = altura del borde por ángulo (0 = frente)."""
    vs, fs = [], []
    base = 1.700
    seg, rows = seg * 4, rows * 4
    prof = [(-.010, -1), (0, 1)] + [(k / rows, 0) for k in range(1, rows)]
    for t, lip in prof:
        for i in range(seg):
            a = 2 * math.pi * i / seg
            z0 = rim(a)
            z = z0 + (top - z0) * math.sin(max(0, t) * math.pi / 2)
            k = max(0., 1 - max(0., (z - base) / (top - base)) ** 2.3) ** .5
            g = flare * max(0, 1 - max(t, 0) * 5) if lip != -1 else -.012
            if lip == -1:
                z = z0 + .004
            if cloth and t > 0:                          # funda de tela: arruga fina y borde fruncido
                q = Vector((math.sin(a) * 3, math.cos(a) * 3, z * 28))
                g += cloth * (noise.noise(q) + .6 * noise.noise(Vector((a * 9, z * 30, 5))) * max(0, 1 - t * 2.2))
            vs.append(Vector((math.sin(a) * (rx * k + g), cy - math.cos(a) * (ry * k + g), z)))
    m = len(prof)
    fs = [(r * seg + i, r * seg + (i + 1) % seg, (r + 1) * seg + (i + 1) % seg, (r + 1) * seg + i) for r in range(m - 1) for i in range(seg)]
    vs.append(Vector((0, cy, top)))
    fs += [((m - 1) * seg + i, (m - 1) * seg + (i + 1) % seg, len(vs) - 1) for i in range(seg)]
    return vs, fs


def on_dome(a, z, rx, ry, cy, top, off=0.):
    k = max(0., 1 - max(0., (z - 1.700) / (top - 1.700)) ** 2.3) ** .5
    return Vector((math.sin(a) * (rx * k + off), cy - math.cos(a) * (ry * k + off), z))


def shell_strip(angles, z0, z1, H, off, thick):
    """Tira pegada al casco entre dos alturas (cinta, riel)."""
    vs, fs = [], []
    for a in angles:
        za, zb = (z0(a), z1(a)) if callable(z0) else (z0, z1)
        vs += [on_dome(a, za, *H, off - .003), on_dome(a, za, *H, off + thick), on_dome(a, zb, *H, off + thick), on_dome(a, zb, *H, off - .003)]
    closed = abs(angles[-1] - angles[0]) > 6.2
    n = len(angles) - (1 if closed else 0)
    for i in range(n):
        j = (i + 1) % len(angles) if not closed or i < n - 1 else 0
        if j == 0 and not closed:
            continue
        for k in range(4):
            fs.append((i * 4 + k, i * 4 + (k + 1) % 4, j * 4 + (k + 1) % 4, j * 4 + k))
    if not closed:
        m = (len(angles) - 1) * 4
        fs = [f for f in fs if max(f) < len(angles) * 4] + [(3, 2, 1, 0), (m, m + 1, m + 2, m + 3)]
    return vs, fs


REG = (.112, .131, .012, 1.832)   # rx, ry, centro y, coronilla
SOF = (.106, .127, .012, 1.827)
smooth01 = lambda t: max(0., min(1., t)) ** 2 * (3 - 2 * max(0., min(1., t)))


def rim_reg(a):
    c = math.cos(a)
    return 1.722 + (1.664 - 1.722) * smooth01((.72 - c) / .6) - .012 * smooth01((-c - .3) / .5)


def rim_sof(a):
    c = math.cos(a)
    return 1.728 + .014 * smooth01((.75 - c) / .5) - .072 * smooth01((-c - .15) / .45)


def helmets():
    circle = lambda n: [2 * math.pi * i / n for i in range(n + 1)]
    for k in ("BR", "RR"):
        m = KIT[k]
        p = Piece("helmet_" + k, "head", "03_HEAD_GEAR")
        p.add(dome(rim_reg, *REG, 22, 5, .006, .0022), m["gear"])
        ang = [2 * math.pi * i / 72 for i in range(73)]
        p.add(shell_strip(ang, lambda a: rim_reg(a) - .002, lambda a: rim_reg(a) + .005, REG, .0045, .0035), m["web"])     # ribete
        for a in (.75, -.75, 2.3, -2.3):                                                                                   # tornillos
            c = on_dome(a, rim_reg(a) + .020, *REG, .001)
            p.add(cyl(c, c + Vector((math.sin(a), -math.cos(a), 0)) * .004, .0065, .0055), "Mat_Weapon_Polymer")
        for s in (1, -1):                                                                                                  # presilla y hebilla del barbijo
            p.add(buckle((s * .074, -.050, 1.612), Matrix(((0, s, 0), (-s, 0, 0), (0, 0, 1))), .022, .022), "Mat_Weapon_Polymer")
        p.add(rbox(on_dome(0, 1.765, *REG, -.004), (.036, .014, .034), Matrix.Rotation(math.pi, 3, "Z"), .3, .9, .9, 2), m["web"])
        for s in (1, -1):
            up = [(s, 0, 0)] * 4
            p.add(ribbon([(s * .099, .010, 1.678), (s * .086, -.020, 1.640), (s * .062, -.066, 1.590), (s * .030, -.098, 1.568)], .016, .004, [(s, 0, 0), (s, -.2, 0), (s, -.7, 0), (s * .4, -1, -.3)]), m["web"])
        p.add(ribbon([(-.034, -.096, 1.567), (0, -.106, 1.562), (.034, -.096, 1.567)], .020, .005, [(-.3, -1, -.4), (0, -1, -.5), (.3, -1, -.4)]), m["web"])
        p.build(50)
    for k in ("BS", "RS"):
        m = KIT[k]
        p = Piece("helmet_" + k, "head", "03_HEAD_GEAR")
        p.add(dome(rim_sof, *SOF, 20, 5, .003, .0012), m["gear"])
        ang = [2 * math.pi * i / 72 for i in range(73)]
        p.add(shell_strip(ang, lambda a: rim_sof(a) - .002, lambda a: rim_sof(a) + .004, SOF, .0022, .0030), "Mat_Weapon_Polymer")
        for x in (-.030, 0, .030):                                                                                         # velcros del cráneo
            pts = [on_dome(math.pi if y > .012 else 0, z, *SOF, .002) for y, z in ((0, 1.812), (0, 1.8255), (.02, 1.8255), (.02, 1.812))]
            p.add(ribbon([q + Vector((x, 0, 0)) for q in pts], .020, .0022, [(0, -.4, 1), (0, -.1, 1), (0, .1, 1), (0, .4, 1)]), m["gear"])
        for s in (1, -1):
            p.add(shell_strip([s * (.95 + .10 * i) for i in range(16)], 1.755, 1.764, SOF, .0085, .0035), "Mat_Weapon_Polymer")  # canal del riel
            for a in (1.02, 2.30):
                c = on_dome(s * a, 1.760, *SOF, .010)
                p.add(cyl(c, c + Vector((s * math.sin(a), -math.cos(a), 0)) * .005, .0055, .0050), "Mat_Metal_Bare")
            p.add(buckle((s * .073, -.052, 1.612), Matrix(((0, s, 0), (-s, 0, 0), (0, 0, 1))), .022, .022), "Mat_Weapon_Polymer")
        for s in (1, -1):  # rieles laterales
            p.add(shell_strip([s * (.92 + .055 * i) for i in range(30)], 1.746, 1.774, SOF, .002, .009), m["web"])
        p.add(rbox(on_dome(math.pi, 1.735, *SOF, -.002), (.075, .030, .055), None, .35, .9, .9, 2), m["gear"])
        p.add(rbox(on_dome(0, 1.768, *SOF, -.004), (.034, .016, .044), Matrix.Rotation(math.pi, 3, "Z"), .3, .9, .9, 2), "Mat_Weapon_Polymer")
        for i in range(18):  # tiras de tela que rompen la silueta
            a, z = RND.uniform(0, 6.28), RND.uniform(1.775, 1.822)
            c = on_dome(a, z, *SOF, .003)
            n = Vector((math.sin(a) * .6, -math.cos(a) * .6, .8)).normalized()
            t = n.orthogonal().normalized(); t.rotate(Matrix.Rotation(RND.uniform(0, 6.28), 3, n)); b = n.cross(t)
            w, h = RND.uniform(.007, .011), RND.uniform(.016, .024)
            p.add(([c - t * h - b * w, c + t * h - b * w + n * .007, c + t * h + b * w + n * .009, c - t * h + b * w], [(0, 1, 2, 3)]), m["gear"] if i % 3 else m["web"])
        for s in (1, -1):
            p.add(ribbon([(s * .088, -.045, 1.742), (s * .080, -.030, 1.650), (s * .060, -.068, 1.590), (s * .030, -.098, 1.568)], .014, .004, [(s, 0, 0), (s, -.2, 0), (s, -.7, 0), (s * .4, -1, -.3)]), m["web"])
        p.add(ribbon([(-.034, -.096, 1.567), (0, -.106, 1.562), (.034, -.096, 1.567)], .018, .005, [(-.3, -1, -.4), (0, -1, -.5), (.3, -1, -.4)]), m["web"])
        p.build(50)
        h = Piece("headset_" + k, "head", "03_HEAD_GEAR")
        for s in (1, -1):
            c = Vector((s * .074, .016, 1.684))
            h.add(loft([(c, Y, Z, .026, .034, 3), (c + X * s * .020, Y, Z, .031, .040, 3), (c + X * s * .031, Y, Z, .028, .037, 3), (c + X * s * .034, Y, Z, .022, .030, 3)], 40), m["web"])
            h.add(loft([(c + X * s * -.006, Y, Z, .030, .038, 2.6), (c + X * s * .004, Y, Z, .033, .042, 2.6), (c + X * s * .010, Y, Z, .031, .040, 2.6)], 40), "Mat_Weapon_Polymer")   # almohadilla
            h.add(rod(c + X * s * .033 + Z * .006, X * s, [(0, .016), (.003, .015), (.004, .010)], 8), "Mat_Weapon_Polymer")
            h.add(rod(c + Vector((s * .024, -.010, -.034)), (0, -.3, -1), [(0, .005), (.012, .0045)], 6), "Mat_Weapon_Polymer")
            h.add(ribbon([c + X * s * .030 + Z * .034, (s * .112, .016, 1.755)], .012, .005, (s, 0, 0)), "Mat_Weapon_Polymer")
        h.add(tube([((.100, -.006, 1.664), .0028, .0028), ((.093, -.050, 1.640), .0024, .0024), ((.070, -.088, 1.622), .0024, .0024), ((.034, -.108, 1.612), .0024, .0024)], 10, 2, Z), "Mat_Weapon_Polymer")
        h.add(rod((.040, -.107, 1.612), (-1, -.15, 0), [(0, .005), (.003, .0075), (.016, .0075), (.019, .005)], 6), "Mat_Weapon_Polymer")
        h.build()
    # visor nocturno levantado y cámara: iguales para los dos bandos
    n = Piece("nvg", "head", "03_HEAD_GEAR")
    d = Vector((0, -.60, .80)).normalized()
    m0 = Vector((0, -.102, 1.766))
    n.add(ribbon([m0, m0 + Vector((0, -.030, .020)), m0 + Vector((0, -.040, .048))], .026, .014, (0, -1, .3)), "Mat_Weapon_Polymer")
    for s in (1, -1):
        c = m0 + Vector((s * .033, -.036, .030))
        n.add(rod(c, d, [(-.034, .012), (-.030, .0165), (-.020, .0175), (-.018, .0205), (.004, .0205), (.005, .0190), (.009, .0190), (.010, .0205), (.030, .0205), (.034, .0240), (.040, .0240), (.041, .0228), (.045, .0228), (.046, .0240), (.060, .0240), (.066, .0225), (.066, .0195), (.060, .0185)], 8), "Mat_Weapon_Polymer")
        n.add(rod(c, d, [(.056, .0185), (.0600, .0175), (.0622, .012), (.0630, .004)], 8), "Mat_Lens")
        n.add(rod(c, -d, [(.030, .0125), (.036, .0125), (.0365, .009)], 8), "Mat_Lens")
    n.add(box(m0 + Vector((0, -.040, .034)), (.05, .020, .016), Matrix.Rotation(math.radians(-37), 3, "X")), "Mat_Weapon_Polymer")
    n.build()
    g = Piece("gopro", "head", "03_HEAD_GEAR")
    g.add(box((.108, -.015, 1.742), (.014, .018, .018)), "Mat_Weapon_Polymer")
    g.add(rbox((.128, .000, 1.752), (.036, .030, .042), Matrix.Rotation(math.pi, 3, "Z"), .2, 1, 1, 2), "Mat_Weapon_Polymer")
    g.add(rod((.134, -.029, 1.760), (0, -1, 0), [(0, .0115), (.005, .0110), (.006, .0085)], 8), "Mat_Weapon_Polymer")
    g.add(rod((.134, -.034, 1.760), (0, -1, 0), [(0, .0085), (.0016, .007), (.0022, .002)], 8), "Mat_Lens")
    g.build()
    return circle


def in_neck(ob, bones=True):
    """Pesos de cabeza y cuello, medida de reposo y colección."""
    bpy.data.collections["03_HEAD_GEAR"].objects.link(ob)
    B.store_rest(ob)
    B.skin(ob, "head", bpy.data.objects["Armature_Soldier"])
    return ob


def glasses():
    # gafas, antiparras, bragas
    def visor(name, z0, z1, a1, off, mat, strap):
        ang = [a1 * (i / 20 - 1) for i in range(41)]
        vs = []
        for z in (z0, z1):
            for a in ang:
                p = Vector((math.copysign(abs(math.sin(a)) ** .85, a) * (.073 + off), -math.cos(a) * (.099 + off), z))
                if z == z0 and abs(a) < .18:
                    p.z += .010
                vs.append(p)
        n = len(ang)
        inner = [v + Vector((-v.x, -v.y, 0)).normalized() * .010 for v in vs]
        fs = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]
        rim = []
        for row in (vs[:n], vs[n:]):                       # marco
            rim.append(tube([(q, .0024, .0024) for q in row], 8, 2, Z))
        for q in (0, n - 1):
            rim.append(tube([(vs[q] + Vector((0, 0, -.001)), .0026, .0026), (vs[q + n], .0026, .0026)], 8, 2, Y))
        fs += [(n + i, n + i + 1, 3 * n + i + 1, 3 * n + i) for i in range(n - 1)] + [(i + 1, i, 2 * n + i, 2 * n + i + 1) for i in range(n - 1)]
        p = Piece(name, "head", "03_HEAD_GEAR").add((vs + inner, fs), mat).add(rim if strap or "clear" in name else rim[1:2], "Mat_Weapon_Polymer")
        zm = (z0 + z1) / 2
        for s in (1, -1):
            e = vs[n - 1 if s > 0 else 0]
            p.add(ribbon([(e.x, e.y, zm), (s * .083, -.010, zm), (s * .083, .060, zm + .004)], .020 if strap else .006, .004, (s, 0, 0)), "Mat_Weapon_Polymer")
        p.build(60)
    visor("glasses_dark", 1.662, 1.704, 1.12, .010, "Mat_Glasses_Dark", False)
    visor("glasses_clear", 1.662, 1.704, 1.12, .010, "Mat_Glasses_Clear", False)
    visor("goggles_dark", 1.654, 1.712, 1.02, .012, "Mat_Glasses_Dark", True)

    def gaiter(name, mat, grow, ends=False):
        g = [(1.492, .104, .086, .098), (1.512, .096, .084, .094), (1.524, .080, .070, .084), (1.540, .083, .079, .086), (1.556, .070, .066, .080), (1.566, .069, .072, .080)]
        rings = [(Vector((0, .010, z)), (X + Z * .10 * (1 if i % 2 else -1)).normalized(), Y, w + grow, (f + grow, b + grow), 2.1) for i, (z, w, f, b) in enumerate(g)]
        fine = []
        for i in range(len(rings) - 1):                    # interpolado y con pliegues
            for t in (0, .25, .5, .75):
                q, w_ = rings[i], rings[i + 1]
                fine.append((q[0].lerp(w_[0], t), q[1].lerp(w_[1], t).normalized(), Y, q[3] + (w_[3] - q[3]) * t, tuple(m_ + (n_ - m_) * t for m_, n_ in zip(q[4], w_[4])), 2.1))
        vs, fs = loft(fine + [rings[-1]], 72)
        c = Vector((0, .010, 0))
        for v in vs:
            o_ = Vector((v.x, v.y - .010, 0)).normalized()
            a = math.atan2(v.x, -v.y)
            v += o_ * .0050 * (1 - 2 * abs(noise.noise(Vector((math.sin(a) * 1.3, math.cos(a) * 1.3, v.z * 55 + 2.0 * noise.noise(Vector((math.sin(a), math.cos(a), v.z * 14))))))))
        p = Piece(name, "neck", "03_HEAD_GEAR").add((vs, fs[:-2]), mat)
        if ends:
            p.add(rbox((-.03, .108, 1.545), (.050, .035, .045), None, .4, .7, .7, 2), mat)
            p.add(ribbon([(-.035, .128, 1.54), (-.050, .150, 1.49), (-.056, .150, 1.44)], .055, .006, (0, 1, 0)), mat)
            p.add(ribbon([(-.050, -.085, 1.530), (-.012, -.128, 1.480), (.004, -.150, 1.425)], .105, .010, (0, -1, .45)), mat)
        p.build(70)
    gaiter("gaiter_olive", "Mat_Softshell_Olive", 0)
    gaiter("gaiter_shemagh", "Mat_Shemagh", .008, True)


# ------------------------------------------------------------------ torso
def surf(x, y, up=.0):
    """Altura de la chaqueta en (x, y) desde arriba."""
    ob = bpy.data.objects["body_jacket"]
    ok, p, _, _ = ob.ray_cast(Vector((x, y, 2)), Vector((0, 0, -1)))
    return p.z + up if ok else 1.45


def carrier(k):
    """Portaplacas: placas, hombreras y faja. El regular cubre más; el de especiales es más angosto."""
    m, reg = KIT[k], k in ("BR", "RR")
    p = Piece("vest_" + k, "chest", "02_GEAR_MODULAR")
    w = .150 if reg else .138
    front = [(1.115, w), (1.20, w), (1.30, w), (1.355, w * .92), (1.405, w * .66)]
    back = [(1.105, w), (1.20, w), (1.32, w), (1.38, w * .90), (1.430, w * .64)]
    p.add(plate(front, -1, .006, .024), m["gear"])
    p.add(plate(back, 1, .006, .026), m["gear"])
    p.add(band(1.118, 1.228 if reg else 1.215, .006, .012), m["gear"])
    for s in (1, -1):
        ys = [-.128, -.085, -.035, .025, .085, .128]
        pts = [Vector((s * (.082 + .012 * math.sin(i / 5 * math.pi)), y, surf(s * .088, y, .004))) for i, y in enumerate(ys)]
        pts[0] = Vector((s * .080, torso(.08, 1.375, -1, .024), 1.375))
        pts[-1] = Vector((s * .080, torso(.08, 1.395, 1, .026), 1.395))
        nn = [(0, -1, .4), (0, -.7, .8), (0, -.2, 1), (0, .2, 1), (0, .7, .8), (0, 1, .4)]
        p.add(ribbon(pts, .056 if reg else .048, .014, nn), m["gear"])
        p.add(ribbon([Vector((s * .080, torso(.08, z, -1, .034), z)) for z in (1.345, 1.385)], .032, .008, (0, -1, 0)), m["web"])
    for x0 in (-1, 1):                                              # hebillas de hombro y del costado
        p.add(buckle((x0 * .080, torso(.08, 1.350, -1, .046), 1.352), Matrix.Rotation(math.pi, 3, "Z"), .036, .028), "Mat_Weapon_Polymer")
        c, R = frame(x0 * .150, 1.172, -1, .020)
        p.add(buckle(c, R, .030, .030), "Mat_Weapon_Polymer")
    for z in (1.140, 1.172, 1.204):                                 # MOLLE de la faja
        for x0 in (-1, 1):
            pts = [frame(x0 * x, z, sg, .019)[0] for x, sg in ((.165, -1), (.180, -1), (.188, -1), (.186, 1), (.170, 1))]
            p.add(ribbon(pts, .020, .0030, [(0, -1, 0), (x0 * .6, -.8, 0), (x0, 0, 0), (x0 * .9, .4, 0), (0, 1, 0)]), m["web"])
    for z in (1.262, 1.296):                                        # MOLLE del pecho
        p.add(ribbon([Vector((x, torso(x * .92, z, -1, .029), z)) for x in (-w * .85, -w * .42, 0, w * .42, w * .85)], .022, .0030, (0, -1, 0)), m["web"])
        for i in range(-3, 4):
            x = i * w * .25
            p.add(rbox((x, torso(x * .92, z, -1, .0315), z), (.0035, .0012, .022), Matrix.Rotation(math.pi, 3, "Z"), .2, 1, 1, 2), m["gear"])
    p.add(ribbon([(-.030, torso(0, 1.40, 1, .034), 1.402), (-.022, torso(0, 1.40, 1, .046), 1.428), (.022, torso(0, 1.40, 1, .046), 1.428), (.030, torso(0, 1.40, 1, .034), 1.402)], .026, .006, (0, 1, .3)), m["web"])   # manija de arrastre
    for z in ((1.150, 1.190, 1.230, 1.270, 1.310) if reg else (1.160, 1.205, 1.250, 1.295)):  # cinta MOLLE de la espalda
        p.add(ribbon([Vector((x, torso(x * .92, z, 1, .031), z)) for x in (-w * .82, 0, w * .82)], .017, .005, (0, 1, 0)), m["web"])
    p.add(ribbon([Vector((x, torso(x * .92, 1.335, -1, .029), 1.335)) for x in (-.075, 0, .075)], .034, .004, (0, -1, 0)), m["web"])
    p.build()


def pouches(k):
    m, reg = KIT[k], k in ("BR", "RR")

    def mag(p, x, z, off):
        c, R = frame(x, z, -1, off)
        Q = R @ Matrix.Rotation(math.radians(7), 3, "X")
        p.add(box(c + R @ Vector((0, .016, .02)), (.052, .020, .075), Q), "Mat_Weapon_Polymer")
        for i in (-1, 0, 1):
            p.add(box(c + R @ Vector((0, .016, .02)) + Q @ Vector((i * .014, .0105, .004)), (.005, .003, .058), Q), "Mat_Weapon_Polymer")
        p.add(box(c + R @ Vector((0, .016, .02)) + Q @ Vector((0, 0, .038)), (.056, .024, .006), Q), "Mat_Weapon_Polymer")

    def pouch(p, x, z, size, sign=-1, off=.030, flap=True, mat=None):
        c, R = frame(x, z, sign, off)
        p.add(rbox(c, size, R), mat or m["gear"])
        if flap:
            p.add(rbox(c + R @ Vector((0, .004, size[2] / 2 - .020)), (size[0] * 1.06, size[1] + .002, .044), R, .25, .92, 1, 2), m["web"])
            p.add(ribbon([c + R @ Vector((0, size[1] + .004, size[2] / 2 - .010)), c + R @ Vector((0, size[1] + .008, 0)), c + R @ Vector((0, size[1] + .003, -size[2] * .36))], .018, .0025, R @ Y), m["web"])
            p.add(buckle(c + R @ Vector((0, size[1] + .008, size[2] / 2 - .048)), R, .022, .020), "Mat_Weapon_Polymer")

    r = Piece("pouches_rifle_" + k, "chest", "02_GEAR_MODULAR")     # 4 al frente
    for i in range(4):
        x = (i - 1.5) * .068
        if reg and k == "RR":
            pouch(r, x, 1.175, (.062, .042, .135))
        else:
            pouch(r, x, 1.160, (.062, .036, .100), flap=False)
            mag(r, x, 1.215, .030)
            c, R = frame(x, 1.150, -1, .030)
            r.add(rbox(c + R @ Vector((0, .034, 0)), (.050, .004, .020), R, .1, 1, 1, 2), m["web"])
    for s in (1, -1):
        pouch(r, s * .172, 1.165, (.062, .040, .110), off=.018)
    r.build()

    g = Piece("pouches_mg_" + k, "chest", "02_GEAR_MODULAR")        # cajas anchas de munición
    for s in (1, -1):
        pouch(g, s * .066, 1.170, (.122, .068, .135))
        pouch(g, s * .176, 1.160, (.070, .060, .120), off=.018)
    g.build()

    d = Piece("pouches_medic_" + k, "chest", "02_GEAR_MODULAR")
    for x in (-.034, .034):
        pouch(d, x, 1.160, (.062, .036, .100), flap=False)
        mag(d, x, 1.215, .030)
    pouch(d, -.106, 1.170, (.072, .050, .125))
    for s in (1, -1):
        pouch(d, s * .176, 1.165, (.070, .055, .120), off=.018)
    c, R = frame(.102, 1.175, -1, .030)                             # torniquete y venda en el pecho
    d.add(rbox(c, (.034, .030, .125), R, .4, .9, .9, 2), "Mat_Weapon_Polymer")
    d.add(rbox(c + R @ Vector((0, .002, .010)), (.038, .032, .026), R, .4, 1, 1, 2), "Mat_Tape_Red")
    d.add(rbox(c + R @ Vector((0, .002, -.030)), (.037, .031, .014), R, .4, 1, 1, 2), "Mat_Tape_White")
    a, b = cross_patch(*frame(-.028, 1.338, -1, .034), .062)
    d.add(a, "Mat_Medical_Green").add(b, "Mat_Tape_White")
    scissors(d, *frame(.052, 1.320, -1, .036), 1.0)
    d.build()

    a = Piece("pouches_at_" + k, "chest", "02_GEAR_MODULAR")
    for i in range(3):
        x = (i - 1) * .070
        pouch(a, x, 1.160, (.062, .036, .100), flap=k == "RR")
        if k != "RR":
            mag(a, x, 1.215, .030)
    for s in (1, -1):
        pouch(a, s * .168, 1.165, (.062, .042, .110), off=.018)
    a.build()

    o = Piece("radio_" + k, "chest", "02_GEAR_MODULAR")             # hombro izquierdo
    c, R = frame(.098, 1.350, -1, .034)
    o.add(rbox(c, (.046, .030, .085), R, .25, .95, 1, 2), "Mat_Weapon_Polymer")
    o.add(rbox(c + R @ Vector((0, -.002, -.020)), (.052, .034, .045), R, .25, 1, 1, 2), m["web"])
    o.add(rod(c + Vector((.012, -.012, .04)), (.10, .05, 1), [(0, .0045), (.02, .004), (.165, .0025)], 5), "Mat_Weapon_Polymer")
    o.build()

    b = Piece("groin_" + k, "pelvis", "02_GEAR_MODULAR")            # bolsa bajo el vientre
    b.add(plate([(.905, .055), (.930, .088), (1.000, .098), (1.050, .092)], -1, .010, .034, 4, .014), m["gear"])
    b.add(ribbon([Vector((x, torso(x, 1.012, -1, .048), 1.012)) for x in (-.07, 0, .07)], .010, .003, (0, -1, 0)), m["web"])
    b.build()


def scissors(p, c, R, s):
    for q, rot in ((-1, 8), (1, -8)):
        Q = R @ Matrix.Rotation(math.radians(rot), 3, "Y")
        p.add(box(c + Q @ Vector((0, .004, -.030 * s)), (.007 * s, .004, .062 * s), Q), "Mat_Tape_White")
        o = c + Q @ Vector((q * .013 * s, .004, .022 * s))
        n = 6
        vs = [o + Q @ Vector((math.cos(t) * r * s, y, math.sin(t) * r * 1.25 * s)) for y in (.003,) for r in (.015, .008) for t in [2 * math.pi * i / n for i in range(n)]]
        p.add((vs, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]), "Mat_Tape_Red")


def belts(k):
    m = KIT[k]
    p = Piece("belt_" + k, "pelvis", "02_GEAR_MODULAR")
    p.add(band(.958, 1.008, .004, .012), m["web"])
    c, R = frame(0, .983, -1, .016)
    p.add(rbox(c, (.070, .012, .040), R, .3, .9, .9, 2), "Mat_Weapon_Polymer")
    for x, sg, size in [(.150, -1, (.062, .046, .100)), (-.150, -1, (.062, .042, .090)), (.110, 1, (.085, .055, .110)), (-.105, 1, (.105, .060, .115))]:
        c, R = frame(x, .955, sg, .014)
        p.add(rbox(c, size, R), m["gear"])
        p.add(rbox(c + R @ Vector((0, .003, size[2] / 2 - .018)), (size[0] * 1.05, size[1] + .003, .040), R, .25, .92, 1, 2), m["web"])
    p.build()
    h = Piece("holster_" + k, "thigh_R", "02_GEAR_MODULAR")
    a, b = V("thigh", -1), V("shin", -1)
    h.add(rbox((-.200, .004, .735), (.052, .040, .165), Matrix.Rotation(math.radians(90), 3, "Z"), .35, 1, .75, 3), m["web"])
    h.add(box((-.222, .020, .838), (.026, .034, .060), Matrix.Rotation(math.radians(14), 3, "X")), "Mat_Weapon_Polymer")
    h.add(box((-.222, -.006, .822), (.022, .070, .026)), "Mat_Weapon_Metal")
    h.add(ribbon([(-.206, .004, .80), (-.196, .004, .88), (-.196, .004, .965)], .036, .006, (-1, 0, 0)), m["web"])
    for t in (.36, .50):
        h.add(ring_band(a, b, t, t + .055, .099, .107, 10, .004, Vector((-.006, .002, 0))), m["web"])
    h.build()
    for s, suf in ((1, "_L"), (-1, "_R")):
        k0, k1, k2 = V("thigh", s), V("shin", s), V("foot", s)
        p = Piece("kneepad_%s%s" % (k, suf), "shin" + suf, "02_GEAR_MODULAR")
        vs, fs, ang = [], [], [-1.15, -1.10] + [-1.02 + 2.04 * i / 20 for i in range(21)] + [1.10, 1.15]
        rows = [(.415 + .133 * i / 16, float(np.interp(i / 16, [0, .06, .25, .62, .92, 1], [.000, .008, .014, .018, .010, .000])), float(np.interp(i / 16, [0, .2, .6, .9, 1], [.60, .78, .86, .80, .66]))) for i in range(16, -1, -1)]
        for z, off, w in rows:
            t = (k1.z - z) / (k1.z - k2.z) if z < k1.z else 0
            c = k1.lerp(k2, max(0, t)) if z < k1.z else k1.lerp(k0, (z - k1.z) / (k0.z - k1.z))
            for a in ang:
                e = 0 if abs(a) > 1.12 else .7 if abs(a) > 1.05 else 1
                if abs(a) < .75 and .43 < z < .535:       # cáscara central elevada
                    e += .28 if abs(a) < .70 and .435 < z < .530 else .1
                if abs(a) < .5 and any(abs(z - q) < .0045 for q in (.452, .477, .502)):
                    e -= .14
                vs.append(Vector((c.x + math.sin(a * w) * (.074 + off * e), c.y - math.cos(a * w) * (.078 + off * e), z)))
        n = len(ang)
        fs = [(r * n + i, r * n + i + 1, (r + 1) * n + i + 1, (r + 1) * n + i) for r in range(len(rows) - 1) for i in range(n - 1)]
        p.add((vs, fs), m["pad"])
        p.add(ring_band(k1, k0, .115, .165, .078, .082, 8, .003), m["web"]) if False else None
        p.add(ring_band(k1, k2, .13, .19, .074, .079, 8, .004, Vector((0, .004, 0))), m["web"])
        ob = p.build(60)
        ob.parent_type, ob.parent_bone = "OBJECT", ""             # acompaña la rodilla doblada con los mismos pesos que el pantalón
        ob.matrix_parent_inverse = Matrix.Identity(4)
        B.skin(ob, "pants", bpy.data.objects["Armature_Soldier"])


def hoods():
    for name, mat in (("hood_olive", "Mat_Softshell_Olive"), ("hood_khaki", "Mat_Gorka_Khaki"), ("hood_dark", "Mat_Gorka_Dark")):
        pts = []
        for i in range(33):
            a = -2.35 + 4.7 * i / 32   # 0 = atrás
            back = max(0, math.cos(a))
            pts.append(((math.sin(a) * .098, .022 + math.cos(a) * (.082 + .030 * back), 1.500 + .012 * back - .020 * (1 - back)), .022 + .020 * back, .026 + .026 * back))
        vs, fs = tube(pts, 28, 2.2, Z)
        for v in vs:
            v += Vector((v.x, v.y - .02, 0)).normalized() * .006 * noise.noise(Vector((v.x * 22, v.y * 22, v.z * 45)))
        Piece(name, "chest", "02_GEAR_MODULAR").add((vs, fs), mat).build(80, 0)


def rocket(p, base, d, s=1.0):
    p.add(rod(base, d, [(0, .018 * s), (.012, .019 * s), (.26 * s, .019 * s), (.30 * s, .024 * s), (.42 * s, .043 * s), (.47 * s, .043 * s), (.60 * s, .018 * s)], 8), "Mat_Rocket_Olive")
    p.add(rod(Vector(base) + Vector(d).normalized() * .597 * s, d, [(0, .014 * s), (.045 * s, .010 * s)], 6), "Mat_Metal_Bare")


def packs(k):
    m = KIT[k]
    base_y = lambda z: torso(0, z, 1, .034)

    def straps(p, x1, z1, x2, z2, wide):
        """Correas de hombro sobre el chaleco y tirantes de abajo: de la mochila al chaleco."""
        for s in (1, -1):
            pts = [Vector((s * (.082 + .012 * math.sin((.128 - yy) / .25 * math.pi)), yy, surf(s * .088, yy, .0215))) for yy in (.105, .060, .010, -.040, -.085)]
            pts = [Vector((s * x1, base_y(z1) - .012, z1)), Vector((s * (x1 * .4 + .050), .150, max(z1 + .012, pts[0].z - .004)))] + pts + [Vector((s * .080, torso(.08, 1.375, -1, .046), 1.378))]
            nn = [(0, .3, 1), (0, .4, 1), (0, .6, .8), (0, .3, 1), (0, 0, 1), (0, -.3, 1), (0, -.7, .8), (0, -1, .4)]
            p.add(ribbon(pts, .034, .006, nn), m["web"])
            p.add(buckle(pts[-1] + Vector((0, -.004, .006)), Matrix.Rotation(math.pi, 3, "Z"), .034, .022), "Mat_Weapon_Polymer")
            a, b = Vector((s * x2, base_y(z2) + wide, z2)), Vector((s * .172, .085, z2 - .012))
            p.add(ribbon([a, a.lerp(b, .5) + Vector((s * .008, .004, 0)), b], .022, .004, (s, .5, 0)), m["web"])
    molle = lambda p, w, y, zs: [p.add(ribbon([(-w, y, z), (w, y, z)], .016, .005, (0, 1, 0)), m["web"]) for z in zs]
    p = Piece("pack_medic_" + k, "chest", "02_GEAR_MODULAR")
    y = base_y(1.27)
    p.add(rbox((0, y, 1.265), (.290, .135, .400), None, .32, .90, .94), m["gear"])
    p.add(rbox((0, y + .130, 1.195), (.235, .050, .210), None, .35, .92, .92), m["gear"])
    p.add(rbox((0, y + .125, 1.385), (.215, .038, .105), None, .35, .92, .94, 2), m["gear"])
    p.add(ribbon([(-.05, y + .05, 1.462), (0, y + .05, 1.490), (.05, y + .05, 1.462)], .020, .006, (0, 1, .2)), m["web"])
    a, b = cross_patch((0, y + .1615, 1.387), Matrix.Identity(3), .085)
    p.add(a, "Mat_Medical_Green").add(b, "Mat_Tape_White")
    top = Matrix.Rotation(math.radians(90), 3, "X")                 # otra cruz en la tapa: se ve desde la cámara
    a, b = cross_patch((0, y + .062, 1.4655), top, .092)
    p.add(a, "Mat_Medical_Green").add(b, "Mat_Tape_White")
    molle(p, .10, y + .178, (1.140, 1.175, 1.250))
    scissors(p, Vector((-.060, y + .184, 1.215)), Matrix.Identity(3), 1.25)
    for x, c in ((.050, "Mat_Tape_Red"), (.088, "Mat_Tape_White")):
        p.add(rbox((x, y + .178, 1.205), (.026, .026, .120), None, .4, .9, .9, 2), "Mat_Weapon_Polymer")
        p.add(rbox((x, y + .178, 1.215), (.029, .028, .024), None, .4, 1, 1, 2), c)
    straps(p, .085, 1.440, .140, 1.165, .040)
    loose(p.build(), .8)

    p = Piece("pack_mg_" + k, "chest", "02_GEAR_MODULAR")
    y = base_y(1.27)
    p.add(rbox((0, y, 1.270), (.255, .100, .310), None, .35, .90, .94), m["gear"])
    p.add(rbox((0, y + .096, 1.215), (.205, .036, .150), None, .35, .92, .92), m["gear"])
    molle(p, .095, y + .099, (1.325, 1.360))
    molle(p, .085, y + .131, (1.190, 1.235))
    straps(p, .080, 1.408, .122, 1.170, .040)
    loose(p.build(), .8)

    p = Piece("pack_at_" + k, "chest", "02_GEAR_MODULAR")
    y = base_y(1.27)
    tilt = Vector((.20, .02, 1)).normalized()                        # inclinados hacia la izquierda: los saca la mano izquierda por sobre ese hombro
    spare = [Piece("round_%d_%s" % (i + 1, k), "chest", "02_GEAR_MODULAR") for i in (0, 1)]     # cada cohete es una pieza: al recargar se oculta uno
    if k == "BR":                                                   # dos tubos cruzados con las ojivas a la vista
        for i in (0, 1):
            c = Vector((-.050 + i * .098, y + .050, 1.060 + i * .012))
            p.add(rod(c, tilt, [(0, .040), (.010, .044), (.400, .044), (.410, .040)], 10), "Mat_Rocket_Olive")
            rocket(spare[i], c + tilt * .16, tilt)
        for t in (.08, .30):
            c = Vector((0, y + .050, 1.066)) + tilt * t
            p.add(ribbon([c + Vector((-.092, -.03, 0)), c + Vector((-.080, .046, 0)), c + Vector((.080, .046, 0)), c + Vector((.092, -.03, 0))], .030, .005, [(-1, .4, 0), (-.4, 1, 0), (.4, 1, 0), (1, .4, 0)]), m["web"])
    elif k == "BS":                                                 # dos botes de 84 mm; el lanzador es de la Fase 3
        for i in (0, 1):
            c = Vector((-.055 + i * .110, y + .056, 1.090))
            spare[1 - i].add(rod(c, Z, [(0, .046), (.012, .051), (.050, .051), (.056, .048), (.330, .048), (.336, .051), (.375, .051), (.387, .046)], 12), "Mat_Rocket_Olive")
        for z in (1.18, 1.36):
            p.add(ribbon([(-.112, y + .01, z), (-.095, y + .100, z), (.095, y + .100, z), (.112, y + .01, z)], .030, .005, [(-1, .4, 0), (-.4, 1, 0), (.4, 1, 0), (1, .4, 0)]), m["web"])
    else:                                                           # bolsa de lona con dos cohetes
        p.add(rbox((0, y, 1.235), (.265, .115, .330), None, .35, .92, .94), "Mat_Webbing_Olive")
        p.add(rbox((0, y + .002, 1.375), (.275, .125, .070), None, .35, .86, 1.0, 2), "Mat_Webbing_Olive")
        p.add(rbox((0, y + .112, 1.165), (.180, .036, .110), None, .35, .95, .92, 2), "Mat_Webbing_Olive")
        for s in (-.055, .055):
            p.add(ribbon([(s, y + .128, 1.385), (s, y + .128, 1.245)], .018, .005, (0, 1, 0)), m["web"])
        for i in (0, 1):
            rocket(spare[i], Vector((.075 + i * .062, y + .045 + i * .010, 1.165)), (.12, .05, 1))
    straps(p, .080, 1.400, .118, 1.165, .035)
    loose(p.build(), 0)
    for q in spare:
        loose(q.build(), 0, True)


def tapes():
    """Cintas de identificación separadas. Un solo color por soldado: nunca una bandera."""
    circle = [2 * math.pi * i / 72 for i in range(73)]
    made = {}
    for col in ("Blue", "Yellow", "Green", "White", "Red"):
        mat = "Mat_Tape_" + col
        for kind, H, z0, z1 in (("reg", REG, lambda a: 1.745 + .010 * math.cos(a), lambda a: 1.773 + .010 * math.cos(a)),
                                ("sof", SOF, lambda a: 1.767, lambda a: 1.791)):
            ang = circle if kind == "reg" else [math.pi + 1.5 * (i / 18 - 1) for i in range(37)]  # el de especiales, solo atrás: el frente lleva visor
            Piece("tape_helmet_%s_%s" % (kind, col), "head", "04_ID_TAPE").add(shell_strip(ang, z0, z1, H, .0035 if kind == "reg" else .003, .003), mat).build(60)
        for s, suf in ((1, "L"), (-1, "R")):
            a, b = V("upperarm", s), V("forearm", s)
            Piece("tape_arm_%s_%s" % (suf, col), "upperarm_" + suf, "04_ID_TAPE").add(ring_band(a, b, .66, .83, .0665, .0690, 12, .004, Vector((s * -.001, 0, -.001))), mat).build(60)
    return made


# ------------------------------------------------------------------ uniformes
def uniforms():
    """Variantes de la chaqueta, el pantalón y las botas: misma malla y pesos, otra tela."""
    def variant(src, name, mats):
        s = bpy.data.objects[src]
        o = s.copy(); o.data = s.data.copy(); o.name = o.data.name = name
        bpy.data.collections["01_BODY_VARIANTS"].objects.link(o)
        idx = np.empty(len(o.data.polygons), np.int32)
        o.data.polygons.foreach_get("material_index", idx)
        o.data.materials.clear()                         # vaciar la lista pone todos los índices en cero: se guardan y se reponen
        for m in mats:
            o.data.materials.append(bpy.data.materials[m])
        o.data.polygons.foreach_set("material_index", idx)
        return o
    for k, m in KIT.items():
        two = k == "RS"
        variant("body_jacket", "jacket_" + k, ["Mat_Gorka_Top_Body" if two else m["top"]])
        variant("body_pants", "pants_" + k, ["Mat_Gorka_Legs_Body" if two else m["legs"]])
        t = m["boots"][-4:].strip("_")
        variant("body_boots", "boots_" + k, [m["boots"], "Mat_Sole", "Mat_Metal_Eyelet", "Mat_Lace_" + t, m["boots"] + "_Fabric"])
        d = "_Dark" if t == "Dark" else ""
        variant("body_gloves", "gloves_" + k, [m["gloves"], "Mat_Gloves_Palm" + d, "Mat_Gloves_Hard" + d])
    variant("body_jacket", "jacket_BS_fleece", ["Mat_Fleece_Black_Body"])
    variant("body_jacket", "jacket_BS_multicam", ["Mat_Multicam_Body"])
    variant("body_gloves", "gloves_nitrile", ["Mat_Gloves_Nitrile"] * 3)


def two_tone(name, zones):
    """Gorka de dos telas: cada zona es una lista de planos (n, d) sobre la posición de reposo con |x|; dentro = tela oscura."""
    m = bpy.data.materials["Mat_Gorka_Khaki_Body"].copy(); m.name = name; m.use_fake_user = True
    nt = m.node_tree
    new, ln = nt.nodes.new, nt.links.new
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    light = nt.nodes["Cloth"]
    dark = new("ShaderNodeTexImage"); dark.image, dark.projection, dark.projection_blend = bpy.data.images["cloth_gorka_dark"], "BOX", .15
    ln(light.inputs["Vector"].links[0].from_socket, dark.inputs["Vector"])
    at = new("ShaderNodeAttribute"); at.attribute_name = "rest"
    ab = new("ShaderNodeVectorMath"); ab.operation = "ABSOLUTE"
    sep = new("ShaderNodeSeparateXYZ"); cmb = new("ShaderNodeCombineXYZ")
    ln(at.outputs["Vector"], ab.inputs[0]); ln(at.outputs["Vector"], sep.inputs[0])
    sx = new("ShaderNodeSeparateXYZ"); ln(ab.outputs[0], sx.inputs[0])
    ln(sx.outputs[0], cmb.inputs[0]); ln(sep.outputs[1], cmb.inputs[1]); ln(sep.outputs[2], cmb.inputs[2])
    total = None
    for planes in zones:
        acc = None
        for n, d in planes:
            dot = new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"; dot.inputs[1].default_value = n
            ln(cmb.outputs[0], dot.inputs[0])
            gt = new("ShaderNodeMath"); gt.operation = "GREATER_THAN"; gt.inputs[1].default_value = d
            ln(dot.outputs["Value"], gt.inputs[0])
            if acc:
                mu = new("ShaderNodeMath"); mu.operation = "MULTIPLY"; ln(acc, mu.inputs[0]); ln(gt.outputs[0], mu.inputs[1]); acc = mu.outputs[0]
            else:
                acc = gt.outputs[0]
        if total:
            mx = new("ShaderNodeMath"); mx.operation = "MAXIMUM"; ln(total, mx.inputs[0]); ln(acc, mx.inputs[1]); total = mx.outputs[0]
        else:
            total = acc
    mix = new("ShaderNodeMix"); mix.data_type = "RGBA"
    ln(total, mix.inputs[0]); ln(light.outputs["Color"], mix.inputs[6]); ln(dark.outputs["Color"], mix.inputs[7])
    for l in [l for l in nt.links if l.from_node == light and l.to_node != mix]:   # el resto de la cadena (suciedad, huecos) sigue igual
        ln(mix.outputs[2], l.to_socket)


def gorka_materials():
    fa, fb = V("forearm"), V("hand")
    d = (fb - fa).normalized()
    t = lambda k: fa.dot(d) + (fb - fa).length * k
    arm = [((1, 0, 0), .20)]
    two_tone("Mat_Gorka_Top_Body", [[((0, 0, 1), 1.375), ((0, 0, -1), -1.500)],                       # hombros
                                    arm + [(tuple(d), t(-.38)), (tuple(-d), -t(.38))],               # codos
                                    arm + [(tuple(d), t(.84))]])                                     # puños
    two_tone("Mat_Gorka_Legs_Body", [[((0, 0, -1), -.310)], [((0, 0, 1), .415), ((0, 0, -1), -.605), ((0, -1, 0), -.012)],
                                     [((0, .55, 1), .790), ((0, 1, 0), .035)], [((1, 0, 0), .160), ((0, 0, -1), -.835), ((0, 0, 1), .62)]])


def extra_materials():
    y, x = np.mgrid[0:512, 0:512] // 8
    chk = ((x % 8 < 4) ^ (y % 8 < 4)) & ((x + y) % 2 == 0) | ((x % 8 == 0) & (y % 2 == 0))
    img = np.where(chk[..., None], B.rgb("3b3a3c"), B.rgb("b9b4a8")) * (.92 + .16 * B.field(1024, .02, .02, 5)[::2, ::2, None])
    B.material("Mat_Shemagh", "8c8a86", .92, image=B.save_image("shemagh", img), scale=5.0)
    cord, grain, dirt = (bpy.data.images[n] for n in ("bump_cordura", "bump_grain", "wear_dirt"))
    for n, c, r, mt in [("Mat_Webbing_Tan", "75644a", .86, 0), ("Mat_Webbing_Olive", "3f4430", .86, 0), ("Mat_Rocket_Olive", "5a5a30", .55, .1),
                        ("Mat_Medical_Green", "1f7a3d", .75, 0), ("Mat_Metal_Bare", "9a9a96", .40, .85)]:
        B.material(n, c, r, mt, bump=cord if "Web" in n else grain, wear=dirt, bscale=16)


def loadouts(pools):
    """Una cara por rol para las láminas; en el juego se elige cualquiera del grupo (faces.json)."""
    out = {}
    group = {"BR": "blue_regular", "RR": "red_regular", "BS": "blue_sof", "RS": "red_sof"}
    wear = {"BS": [["glasses_dark"], ["gaiter_olive"], [], []], "RS": [["glasses_clear"], ["gaiter_shemagh"], ["goggles_dark"], []]}
    tape = {"BR": "Blue", "BS": "Blue", "RR": "White", "RS": "White"}
    for k in KIT:
        sof = k[1] == "S"
        for i, role in enumerate(("rifleman", "antitank", "gunner", "medic")):
            o = ["jacket_" + k, "pants_" + k, "boots_" + k, "gloves_" + k, *pools[group[k]][i]["parts"], "helmet_" + k, "vest_" + k, "radio_" + k,
                 "belt_" + k, "holster_" + k, "kneepad_%s_L" % k, "kneepad_%s_R" % k,
                 "pouches_%s_%s" % ({"rifleman": "rifle", "antitank": "at", "gunner": "mg", "medic": "medic"}[role], k)]
            if role != "rifleman":
                o.append("pack_%s_%s" % ({"antitank": "at", "gunner": "mg", "medic": "medic"}[role], k))
            if role == "antitank":
                o += ["round_1_" + k, "round_2_" + k]
            if sof:
                o += ["headset_" + k, "nvg"] + wear[k][i]
                if role == "rifleman" or (k == "RS" and role == "antitank"):
                    o.append("groin_" + k)
                if k == "BS" and role in ("rifleman", "medic"):
                    o.append("gopro")
                if k == "BS":
                    o[0] = {"antitank": "jacket_BS_fleece", "medic": "jacket_BS_multicam"}.get(role, o[0])
                if role in ("rifleman", "gunner"):
                    o.append("hood_olive" if k == "BS" else "hood_khaki")
                if k == "RS" and role == "medic":
                    o.append("hood_dark")
            if k == "BR" and role == "medic":
                o[3] = "gloves_nitrile"
            o += ["tape_helmet_%s_%s" % ("sof" if sof else "reg", tape[k]), "tape_arm_L_" + tape[k], "tape_arm_R_" + tape[k]]
            out["%s_%s_%s" % ("blue" if k[0] == "B" else "red", "sof" if sof else "regular", role)] = o
    return out


def main():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(B.OUT, "soldier_base.blend"))
    extra_materials()
    gorka_materials()
    uniforms()
    helmets()
    glasses()
    pools = F.build(B, in_neck)
    for k in KIT:
        carrier(k); pouches(k); belts(k); packs(k)
    hoods()
    tapes()
    table = loadouts(pools)
    json.dump(pools, open(os.path.join(B.OUT, "faces.json"), "w"), indent=1)
    for name, objs in table.items():
        by = {}
        for o in objs:
            ob = bpy.data.objects[o]
            c = ob.users_collection[0].name
            by[c] = by.get(c, 0) + B.tris(ob)
        body = by.get("01_BODY_VARIANTS", 0) + sum(B.tris(bpy.data.objects[o]) for o in objs if o.startswith("face_"))
        head = by["03_HEAD_GEAR"] - sum(B.tris(bpy.data.objects[o]) for o in objs if o.startswith("face_"))
        print("SOLDADO %-22s cuerpo=%d cabeza=%d equipo=%d cintas=%d total=%d piezas=%d" % (name, body, head, by["02_GEAR_MODULAR"], by["04_ID_TAPE"], sum(by.values()), len(objs)))
    with open(os.path.join(B.OUT, "loadouts.json"), "w", encoding="utf8") as f:
        json.dump(table, f, indent=1)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(B.OUT, "soldier_gear.blend"), compress=True)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile(compress=True)
    print("GUARDADO", len(bpy.data.objects), "objetos")


if __name__ == "__main__":
    main()
