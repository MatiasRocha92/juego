"""Manos y armas (JUG-345): cómo toma cada arma cada mano, dedos que cierran hasta tocar y brazos que llegan (IK).

Lo usan weapon_grip.py (calcula y guarda weapons.json), 06_weapon_animations.py y las vistas previas.
Todo en el espacio del arma: origen en la empuñadura, cañón a -Y, izquierda del soldado +X, Z arriba."""
import json
import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

V = Vector
FINGERS = ("thumb", "index", "middle", "ring", "pinky")
RADIUS = {"thumb": (.012, .0105, .0095), "index": (.0098, .0090, .0080), "middle": (.0100, .0090, .0080), "ring": (.0095, .0085, .0078), "pinky": (.0085, .0078, .0070)}
RIFLE = 1  # escala de las láminas: (sentido, mm por punto, x, y del origen)
VIEW = {"ak74m": (1, .5313, 690, 318), "ak105": (1, .5547, 551.84, 349.5), "mk18": (1, .4967, 622, 398), "pkm": (1, .6667, 560, 420), "pkp": (1, .6667, 560, 420),
        "m249": (1, .5773, 655, 440), "rpg7": (-1, .6667, 856, 425), "rpg7v2": (-1, .6667, 856, 425), "carl_gustaf": (-1, .7267, 560, 330)}
# grip: eje de la empuñadura (arriba, abajo). hold: apoyo de la otra mano: "bajo" = palma por debajo; "puño" = mano cerrada en una empuñadura vertical
SPEC = {
    "ak74m": dict(grip=((691, 322), (662, 440)), trigger=(748, 352), hold=("bajo", (1250, 231))),
    "ak105": dict(grip=((562, 292), (520, 470)), trigger=(607.4, 382.1), hold=("puño", (1119, 300), (1119, 430)), alt=True),
    "mk18": dict(grip=((648, 330), (572, 500)), trigger=(708, 372), hold=("bajo", (1262, 264))),
    "pkm": dict(grip=((560, 385), (524, 545)), trigger=(646, 415), hold=("bajo", (1000, 373))),
    "pkp": dict(grip=((560, 385), (524, 545)), trigger=(646, 415), hold=("bajo", (1000, 373))),
    "m249": dict(grip=((668, 405), (614, 570)), trigger=(744, 425), hold=("bajo", (1120, 383))),
    "rpg7": dict(grip=((850, 352), (866, 508)), trigger=(797, 335), hold=("puño", (1081, 325), (1081, 455)), hammer=(904, 372)),
    "carl_gustaf": dict(grip=((548, 302), (572, 455)), trigger=(476, 322), hold=("puño", (250, 296), (250, 422))),
}
SPEC["rpg7v2"] = SPEC["rpg7"]


def at(name, p, x=0.):
    f, mm, px, py = VIEW[name]
    return V((x, -(p[0] - px) * mm * f, (py - p[1]) * mm)) / 1000


def load(src):
    """Trae las nueve armas al archivo abierto (sin enlazarlas a la escena)."""
    for f in ("rifles", "mg", "at"):
        with bpy.data.libraries.load(os.path.join(src, "weapons_%s.blend" % f)) as (a, b):
            b.objects = a.objects
    return {n: bpy.data.objects[n] for n in VIEW}


def tree(gun, skip=("warhead", "belt", "case")):
    vs, fs = [], []
    for o in [gun] + [c for c in gun.children if c.type == "MESH" and c.name.split(".")[-1] not in skip]:
        off = V() if o is gun else o.location
        k = len(vs)
        vs += [v.co + off for v in o.data.vertices]; fs += [[i + k for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(vs, fs)


class Hand:
    """Una mano en reposo: ejes (d hacia los dedos, f hacia el pulgar, p hacia donde mira la palma) y sus huesos."""

    def __init__(self, rig, s, glove):
        b = rig.data.bones
        self.s, self.rest = s, b["hand" + s].matrix_local.copy()
        self.rel = {}
        for f in FINGERS:
            for k in (1, 2, 3):
                n = "%s_%d%s" % (f, k, s)
                self.rel[n] = b[n].parent.matrix_local.inverted() @ b[n].matrix_local
        self.len = {n: b[n].length for n in self.rel}
        w = b["hand" + s].head_local
        mid = b["middle_1" + s].head_local
        d = (mid - w).normalized()
        th = b["index_1" + s].head_local - b["pinky_1" + s].head_local
        f = (th - d * th.dot(d)).normalized()
        p = d.cross(f) * (1 if s == "_L" else -1)
        self.wrist, self.axes = w.copy(), Matrix((d, f, p)).transposed()
        g = {v.name: v.index for v in glove.vertex_groups}
        self.palm = []
        for v in glove.data.vertices:                                       # piel de la palma, para apoyarla en el arma
            if any(q.group == g["hand" + s] and q.weight > .9 for q in v.groups):
                a = v.co - w
                if v.normal.dot(p) > .5 and .030 < a.dot(d) < .095:
                    self.palm.append(v.co.copy())
        self.reach = (mid - w).length
        self.palm = self.palm[::4]

    def place(self, d, f, center, bvh, press=.0015, along=.070, up=0., lift=.09):
        """Mano con los dedos hacia d y el pulgar hacia f, con el centro de la palma sobre la recta que pasa por center; se acerca hasta apoyar."""
        d = d.normalized(); f = (f - d * f.dot(d)).normalized()
        p = d.cross(f) * (1 if self.s == "_L" else -1)
        R = Matrix((d, f, p)).transposed() @ self.axes.transposed()
        M = lambda t: Matrix.Translation(center - p * lift + p * t - d * along - f * up) @ R.to_4x4() @ Matrix.Translation(-self.wrist)
        A, hits = M(0.), []
        for q in self.palm:
            h = bvh.ray_cast(A @ q, p, .2)
            if h[0]:
                hits.append(h[3])
        hits.sort()
        t = hits[min(len(hits) - 1, len(hits) // 40)] + press if hits else lift - .02
        return M(t) @ self.rest

    # dedos -------------------------------------------------------------
    def chain(self, H, f, ang, spread=0.):
        """Matrices de los tres huesos del dedo con los ángulos dados."""
        out, m = [], H
        for k in range(3):
            q = Quaternion((1, 0, 0), ang[k])
            if k == 0 and spread:
                q = Quaternion((0, 0, 1), spread) @ q
            m = m @ self.rel["%s_%d%s" % (f, k + 1, self.s)] @ q.to_matrix().to_4x4()
            out.append(m)
        return out

    def gap(self, H, f, ang, bvh, k0=0, spread=0.):
        """Holgura entre la yema de cada falange y el arma (negativa: la atraviesa)."""
        best = []
        for k, m in enumerate(self.chain(H, f, ang, spread)):
            if k < k0:
                best.append(9.); continue
            L, lo = self.len["%s_%d%s" % (f, k + 1, self.s)], 9.
            for t in (.35, .6, .85) if k < 2 else (.3, .6, .9):
                h = bvh.find_nearest(m @ V((0, L * t, 0)), .05)
                if h[0]:
                    lo = min(lo, h[3] - RADIUS[f][k])
            best.append(lo)
        return best

    def close(self, H, f, bvh, ratio=(1, 1.15, .75), top=(80, 95, 60), start=0., spread=0.):
        ang, free = [math.radians(start)] * 3, 0
        ang = [math.radians(start), 0., 0.]
        step = math.radians(2.5)
        for _ in range(90):
            if free > 2:
                break
            new = [a + (step * ratio[k] if k >= free and a < math.radians(top[k]) else 0) for k, a in enumerate(ang)]
            if new == ang:
                break
            g = self.gap(H, f, new, bvh, free, spread)
            hit = [k for k in range(free, 3) if g[k] < 0]
            if hit:
                free = hit[-1] + 1                                          # esa falange apoyó: siguen las de adelante
                continue
            ang = new
        return ang

    def touch(self, H, f, goal, bvh, pad=True, fine=True):
        """El dedo cuya yema llega a goal sin atravesar el arma."""
        best = (9e9, None, 0.); self.why = None
        L = self.len["%s_3%s" % (f, self.s)]
        for sp in (-18, -12, -6, 0, 6, 12, 18) if fine else (-14, 0, 14):
            for a in range(-25, 66, 5 if fine else 12):
                for b in range(0, 91, 7 if fine else 15):
                    for c in (0, 14, 28, 42) if fine else (5, 30):
                        ang = [math.radians(q) for q in (a, b, c)]
                        m = self.chain(H, f, ang, math.radians(sp))[2]
                        tip = m @ V((0, L * .72, RADIUS[f][2] if pad else 0))
                        e = (tip - goal).length
                        if e < best[0]:
                            g = min(self.gap(H, f, ang, bvh, 0, math.radians(sp)))
                            e += max(0., -g - .0035) * 3
                            if e < best[0]:
                                self.why = (round((tip - goal).length * 1000, 1), round(g * 1000, 1))
                                best = (e, ang, math.radians(sp))
        return best

    def quats(self, f, ang, spread=0.):
        out = {}
        for k in range(3):
            q = Quaternion((1, 0, 0), ang[k])
            if k == 0 and spread:
                q = Quaternion((0, 0, 1), spread) @ q
            out["%s_%d%s" % (f, k + 1, self.s)] = tuple(q)
        return out


def rot(v, axis, deg):
    v = v.copy(); v.rotate(Quaternion(axis, math.radians(deg))); return v


def solve(name, gun, R, L):
    """Manos y dedos de un arma."""
    s, bvh = SPEC[name], tree(gun)
    out = {}
    top, bot = at(name, s["grip"][0]), at(name, s["grip"][1])
    up = (top - bot).normalized()
    fwd = V((1, 0, 0)).cross(up).normalized()
    if fwd.y > 0:
        fwd.negate()
    trig = at(name, s["trigger"]) + V((-.003, -.004, 0))
    best = None
    for yaw in (-4, 6, 16):                                                      # la mano sube por la empuñadura hasta que el índice alcanza el disparador
        for low in (.048, .038, .028, .018, .008, -.002):
            for along in (.052, .062, .072):
                H = R.place(rot(fwd, up, yaw), up, top + (bot - top).normalized() * low, bvh, along=along)
                k = (H @ R.rel["index_1_R"]).to_translation()
                web = (H @ R.rel["thumb_2_R" if False else "thumb_1_R"] @ R.rel["thumb_2_R"]).to_translation().lerp(k, .45)
                pinch = 0.
                for q, r in ((k, .011), (web, .009)):                        # ni el nudillo ni la horqueta del pulgar pueden quedar dentro del arma
                    h = bvh.find_nearest(q, .06)
                    if h[0]:
                        inside = (q - h[0]).dot(h[1]) < 0
                        pinch += max(0., r + h[3] if inside else r - h[3])
                if best and pinch * 1.5 >= best[0]:
                    continue
                far = R.touch(H, "index", trig, bvh, fine=False)[0]
                c = pinch * 1.5 + far + abs(low - .022) * .05
                if best is None or c < best[0]:
                    best = (c, yaw, low, along, pinch, far)
    _, yaw, low, along, pinch, far = best
    print("  mano %s: giro %d bajada %.0f mm fondo %.0f mm roce %.1f lejos %.1f" % (name, yaw, low * 1000, along * 1000, pinch * 1000, far * 1000))
    d = rot(fwd, up, yaw)                                      # +: los dedos salen hacia afuera y la palma abraza la espalda de la empuñadura
    H = R.place(d, up, top + (bot - top).normalized() * low, bvh, along=along)
    fing = {}
    ring = R.close(H, "ring", bvh)
    fing.update(R.quats("ring", ring)); fing.update(R.quats("pinky", R.close(H, "pinky", bvh)))
    mid, sp = R.close(H, "middle", bvh), 0.
    print("  medio %s: %s, anular %s" % (name, [round(math.degrees(q)) for q in mid], [round(math.degrees(q)) for q in ring]))
    if sum(mid) < sum(ring) - math.radians(35) or mid[0] < ring[0] - math.radians(9):                              # lo frena el guardamonte: pasa por debajo, pegado al anular
        mid = [a * .97 for a in ring]
        z = lambda q: (R.chain(H, "middle", mid, q)[2] @ V((0, 0, 0))).z
        sp = math.radians(7) * (1 if z(.1) < z(-.1) else -1)
    fing.update(R.quats("middle", mid, sp))
    fing.update(R.quats("thumb", R.close(H, "thumb", bvh, ratio=(1, .8, .8), top=(60, 45, 50))))
    e, ang, sp = R.touch(H, "index", trig, bvh)
    print("  índice %s: %s mm del disparador, holgura %s" % (name, *R.why))
    fire = dict(R.quats("index", ang, sp))
    pull = dict(R.quats("index", [ang[0] + .03, ang[1] + .16, ang[2] + .16], sp))
    flat = R.touch(H, "index", trig + V((-.026, -.030, .024)), bvh, False)   # dedo estirado fuera del disparador
    out["right"], out["fingers_R"], out["index_trigger"], out["index_pull"], out["index_safe"] = H, fing, fire, pull, R.quats("index", flat[1], flat[2])
    out["error_mm"] = round(e * 1000, 1)
    kind = s["hold"][0]
    if kind == "bajo":                                                       # palma hacia arriba, dedos por el costado derecho, pulgar por el izquierdo
        c = at(name, s["hold"][1])
        d = rot(V((-1, 0, 0)), V((0, 0, 1)), 38)                             # dedos hacia la derecha y adelante
        f = V((0, 0, 1)).cross(d) * -1
        if f.y > 0:
            f.negate()
        HL = L.place(d, f, c, bvh, along=.066)
    else:
        a, b = at(name, s["hold"][1]), at(name, s["hold"][2])
        u = (a - b).normalized()
        d = rot(V((0, -1, 0)), u, s.get("yaw_L", 25))
        HL = L.place(d, u, a.lerp(b, .5), bvh, along=.072)
    fl = {}
    for f in ("index", "middle", "ring", "pinky"):
        fl.update(L.quats(f, L.close(HL, f, bvh)))
    fl.update(L.quats("thumb", L.close(HL, "thumb", bvh, ratio=(1, .8, .8), top=(55, 45, 50))))
    out["left"], out["fingers_L"] = HL, fl
    return out


# ---------------------------------------------------------------- cuerpo
def ramp(x, a, b):
    t = max(0., min(1., (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def along(keys, f):
    """Valor de una pista [(cuadro, valor), ...] con mezcla suave."""
    if not keys:
        return 0.
    v = keys[0][1]
    for (a, x), (b, y) in zip(keys, keys[1:]):
        if f > a:
            v = x + (y - x) * ramp(f, a, b)
    return v


class Body:
    """Pose completa en matrices del mundo del esqueleto, con brazos por IK."""

    def __init__(self, rig):
        self.rig, b = rig, rig.data.bones
        self.names = [q.name for q in b]
        self.parent = {q.name: q.parent.name if q.parent else None for q in b}
        self.rest = {q.name: q.matrix_local.copy() for q in b}
        self.rel = {n: (self.rest[p].inverted() @ self.rest[n] if p else self.rest[n]) for n, p in self.parent.items()}
        self.kids = {n: [m for m in self.names if self.parent[m] == n] for n in self.names}
        self.local = {n: Matrix.Identity(4) for n in self.names}
        self.world, self.mem = {}, {}

    def read(self, action, frame):
        """Pose de un clip en un cuadro (admite fracciones)."""
        if frame == 0:
            self.mem = {}
        self.local = {n: Matrix.Identity(4) for n in self.names}
        for path, idx in curves(action):
            n = path.split('"')[1]
            if n not in self.local:
                continue
            if path.endswith("rotation_quaternion"):
                self.local[n] = Quaternion([c.evaluate(frame) for c in idx]).normalized().to_matrix().to_4x4() @ self.local[n].to_3x3().to_4x4() if False else Matrix.LocRotScale(self.local[n].to_translation(), Quaternion([c.evaluate(frame) for c in idx]).normalized(), None)
            elif path.endswith("location"):
                self.local[n] = Matrix.LocRotScale(V([c.evaluate(frame) for c in idx]), self.local[n].to_quaternion(), None)
        self.fk()
        return self

    def fk(self, start=None):
        for n in self.names if start is None else self.under(start):
            p = self.parent[n]
            self.world[n] = (self.world[p] @ self.rel[n] if p else self.rel[n].copy()) @ self.local[n]

    def under(self, n):
        out = [n]
        for m in out:
            out += self.kids[m]
        return out

    def set_rot(self, n, R):
        """Orientación en el mundo (matriz 3x3) de un hueso; arrastra a los hijos."""
        p = self.parent[n]
        base = self.world[p] @ self.rel[n]
        self.local[n] = Matrix.LocRotScale(self.local[n].to_translation(), (base.to_3x3().inverted() @ R).to_quaternion().normalized(), None)
        self.fk(n)

    def turn(self, n, axis, deg):
        self.set_rot(n, Quaternion(axis, math.radians(deg)).to_matrix() @ self.world[n].to_3x3())

    def pos(self, n):
        return self.world[n].to_translation()

    def arm(self, s, H, pole=None, amount=1.):
        """Lleva la mano a H (matriz del hueso hand) doblando el codo como en el reposo. pole: hacia dónde cae el codo."""
        up, fo, ha = "upperarm" + s, "forearm" + s, "hand" + s
        if amount == 1:
            self.shrug(s, H.to_translation())
        old = {n: self.world[n].to_quaternion() for n in (up, fo, ha)}
        S, T = self.pos(up), H.to_translation()
        r = self.rest
        u0, e0, h0 = r[up].to_translation(), r[fo].to_translation(), r[ha].to_translation()
        a, b = (e0 - u0).length, (h0 - e0).length
        v = T - S
        D = min(max(v.length, .12), (a + b) * .997)
        self.miss = v.length - D
        v.normalize()
        k = pole if pole is not None else (self.pos(fo) - S)
        k = (k - v * k.dot(v)).normalized()
        c = (a * a + D * D - b * b) / (2 * a * D)
        E = S + v * a * c + k * a * math.sqrt(max(0, 1 - c * c))
        W = S + v * D
        fr = lambda d, n: Matrix((d, n, d.cross(n))).transposed()
        d1, d2 = (e0 - u0).normalized(), (h0 - e0).normalized()
        n0 = d1.cross(d2).normalized()
        g1, g2 = (E - S).normalized(), (W - E).normalized()
        n1 = g1.cross(g2).normalized()
        R1 = fr(g1, n1) @ fr(d1, n0).transposed() @ r[up].to_3x3()
        R2 = fr(g2, n1) @ fr(d2, n0).transposed() @ r[fo].to_3x3()
        # el antebrazo gira con la mano (pronación): la mitad del giro que la muñeca tendría que hacer sola
        rel = (r[fo].to_3x3().inverted() @ r[ha].to_3x3())
        q = (H.to_3x3() @ (R2 @ rel).inverted()).to_quaternion()
        tw = 2 * math.atan2(V((q.x, q.y, q.z)).dot(g2), q.w)
        tw = (tw + math.pi) % (2 * math.pi) - math.pi
        R2 = Quaternion(g2, tw * .62).to_matrix() @ R2
        self.twist = math.degrees(tw)
        new = {up: R1.to_quaternion(), fo: R2.to_quaternion(), ha: H.to_quaternion()}
        for n in (up, fo, ha):
            self.set_rot(n, self.mix(n, old[n], new[n], amount).to_matrix() if amount < 1 else new[n].to_matrix())
        return E

    def mix(self, key, a, b, t):
        """Mezcla de giros que no cambia de lado entre un cuadro y el siguiente, aunque estén a casi 180°."""
        d = a.inverted() @ b
        old = self.mem.get(key)
        if d.dot(old) < 0 if old else d.w < 0:
            d.negate()
        self.mem[key] = d
        v = V((d.x, d.y, d.z)); L = v.length
        return a @ Quaternion(v / L, 2 * math.atan2(L, d.w) * t) if L > 1e-7 else a.copy()

    def shrug(self, s, T, most=20):
        """El hombro se adelanta (clavícula) cuando a la mano le faltan centímetros."""
        r, cl = self.rest, "clavicle" + s
        L = ((r["forearm" + s].to_translation() - r["upperarm" + s].to_translation()).length + (r["hand" + s].to_translation() - r["forearm" + s].to_translation()).length) * .99
        C, S = self.pos(cl), self.pos("upperarm" + s)
        if (T - S).length <= L:
            return
        ax = (S - C).cross(T - C).normalized()
        lo, hi = 0., float(most)
        for _ in range(9):
            m = (lo + hi) / 2
            if (T - C - rot(S - C, ax, m)).length > L:
                lo = m
            else:
                hi = m
        self.turn(cl, ax, hi)

    def off_floor(self, floor=.058):
        """Codos sobre el piso: si uno se hunde, gira alrededor de la línea hombro-mano sin mover la mano."""
        for s in ("_R", "_L"):
            fo = "forearm" + s
            H = self.world["hand" + s].copy()
            low = H.translation.z < .040
            if self.pos(fo).z >= floor and not low:
                continue
            if low:
                H.translation.z = .040
            S = self.pos("upperarm" + s); v = (H.to_translation() - S).normalized()
            k = self.pos(fo) - S; k = k - v * k.dot(v)
            for a in range(0, 181, 6):
                E = max((self.elbow(s, H, rot(k, v, q)) for q in (a, -a)), key=lambda e: e[0].z)
                if E[0].z >= floor:
                    break
            self.arm(s, H, E[1])

    def elbow(self, s, H, pole):
        """Dónde quedaría el codo, sin mover nada."""
        r = self.rest
        u, e, h = (r[n + s].to_translation() for n in ("upperarm", "forearm", "hand"))
        a, b, S = (e - u).length, (h - e).length, self.pos("upperarm" + s)
        v = H.to_translation() - S
        D = min(max(v.length, .12), (a + b) * .997); v.normalize()
        k = (pole - v * pole.dot(v)).normalized()
        c = (a * a + D * D - b * b) / (2 * a * D)
        return S + v * a * c + k * a * math.sqrt(max(0, 1 - c * c)), pole

    def bend(self, *sets):
        for st in sets:
            for n, q in st.items():
                self.local[n] = Quaternion(q).to_matrix().to_4x4()
        self.fk("hand_L"); self.fk("hand_R")

    def apply(self, rig):
        for n in self.names:
            rig.pose.bones[n].matrix_basis = self.local[n]


def blur(a, s):
    """Suavizado en el tiempo (primer eje)."""
    r = max(1, int(3 * s)); k = np.exp(-.5 * (np.arange(-r, r + 1) / s) ** 2); k /= k.sum()
    p = np.concatenate([np.repeat(a[:1], r, 0), a, np.repeat(a[-1:], r, 0)])
    return sum(k[i] * p[i:i + len(a)] for i in range(2 * r + 1))


def calm(body, poses, loop=False, floor=.060):
    """Brazos sin saltos (JUG-349). poses: lista de `local` de un clip entero. Las manos no se mueven de donde están.
    De qué lado cae el codo se decide mirando todo el clip: el recorrido más corto que queda cerca de la pose, sobre el piso,
    fuera del torso y sin retorcer la muñeca. El giro del antebrazo se sigue de cuadro en cuadro, sin dar la vuelta."""
    n = len(poses)
    if n < 3:
        return poses
    order = [i for _ in range(3) for i in range(n - 1)] if loop else list(range(n))
    r, N = body.rest, 36
    A3 = lambda m: np.array(m.to_3x3())
    get = {k: [] for k in ("S_R", "S_L", "E_R", "E_L", "H_R", "H_L", "C", "W")}
    for p in poses:
        body.local = p; body.fk()
        for s in ("_R", "_L"):
            get["S" + s].append(np.array(body.pos("upperarm" + s))); get["E" + s].append(np.array(body.pos("forearm" + s))); get["H" + s].append(body.world["hand" + s].copy())
        get["C"].append(np.array(body.world["chest"] @ r["chest"].inverted())); get["W"].append(body.world["prop_weapon"].copy())
    Ch = np.array(get["C"])[order]
    unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
    dot = lambda a, b: (a * b).sum(-1)
    new = {}
    for s, side in (("_R", -1.), ("_L", 1.)):
        S = np.array(get["S" + s])[order]; E0 = np.array(get["E" + s])[order]
        T = np.array([np.array(h.to_translation()) for h in get["H" + s]])[order]; HR = np.array([A3(h) for h in get["H" + s]])[order]
        u, e, h = (np.array(r[k + s].to_translation()) for k in ("upperarm", "forearm", "hand"))
        a, b = np.linalg.norm(e - u), np.linalg.norm(h - e)
        d1, d2 = unit(e - u), unit(h - e); n0 = unit(np.cross(d1, d2))
        c1 = np.stack([d1, n0, np.cross(d1, n0)], 1).T @ A3(r["upperarm" + s]); c2 = np.stack([d2, n0, np.cross(d2, n0)], 1).T @ A3(r["forearm" + s])
        rel = A3(r["forearm" + s]).T @ A3(r["hand" + s])
        v = T - S; D = np.clip(np.linalg.norm(v, axis=1), .12, (a + b) * .997); v = unit(v)
        cosu = (a * a + D * D - b * b) / (2 * a * D); hgt = a * np.sqrt(np.maximum(0, 1 - cosu ** 2))
        ref = np.zeros_like(v)                                               # referencia que acompaña a la línea hombro-mano sin girar sobre ella
        g = np.array([0., 0., -1.]); g = g - v[0] * g.dot(v[0]); ref[0] = unit(g) if np.linalg.norm(g) > .05 else unit(np.cross(v[0], [1., 0, 0]))
        for i in range(1, len(v)):
            x = ref[i - 1]
            ax, co = np.cross(v[i - 1], v[i]), v[i - 1].dot(v[i])
            x = x * co + np.cross(ax, x) + ax * ax.dot(x) / (1 + co) if co > -.99 else x
            ref[i] = unit(x - v[i] * x.dot(v[i]))
        oth = np.cross(v, ref)

        def frames(phi):
            """phi: (n, k) -> codo, giros del brazo y antebrazo, y giro que le falta a la muñeca."""
            k = ref[:, None] * np.cos(phi)[..., None] + oth[:, None] * np.sin(phi)[..., None]
            E = S[:, None] + v[:, None] * (a * cosu)[:, None, None] + k * hgt[:, None, None]
            W = (S + v * D[:, None])[:, None]
            g1, g2 = unit(E - S[:, None]), unit(W - E)
            n1 = unit(np.cross(g1, g2))
            R1 = np.stack([g1, n1, np.cross(g1, n1)], -1) @ c1; R2 = np.stack([g2, n1, np.cross(g2, n1)], -1) @ c2
            Q = HR[:, None] @ np.swapaxes(R2 @ rel, -1, -2)
            axv = np.stack([Q[..., 2, 1] - Q[..., 1, 2], Q[..., 0, 2] - Q[..., 2, 0], Q[..., 1, 0] - Q[..., 0, 1]], -1)
            return k, E, g2, R1, R2, 2 * np.arctan2(dot(axv, g2), 1 + np.trace(Q, axis1=-2, axis2=-1))
        cand = np.arange(N) * 2 * np.pi / N
        k, E, g2, R1, R2, tw = frames(np.repeat(cand[None], len(v), 0))
        k0 = E0 - S; k0 = k0 - v * dot(k0, v)[:, None]; w0 = np.clip(np.linalg.norm(k0, axis=1) / .08, 0, 1)
        off = np.arccos(np.clip(dot(k, unit(k0)[:, None]), -1, 1))
        inC = np.einsum("nji,nkj->nki", Ch[:, :3, :3], E - Ch[:, None, :3, 3])      # codo en el espacio del pecho en reposo
        cost = w0[:, None] * .8 * np.minimum(off, 1.6) ** 2 + 3. * np.maximum(0, np.abs(tw) - 1.3) ** 2 + 400 * np.maximum(0, floor + .005 - E[..., 2])
        cost += 60 * np.maximum(0, .13 - side * inC[..., 0]) * (np.abs(inC[..., 1]) < .16)
        dphi = np.abs((cand[:, None] - cand[None] + np.pi) % (2 * np.pi) - np.pi)
        go = 14. * dphi ** 2
        acc = cost[0].copy(); back = np.zeros((len(v), N), int)
        for i in range(1, len(v)):
            dt = np.abs(tw[i - 1][:, None] - tw[i][None])
            m = acc[:, None] + go + 6. * np.maximum(0, dt - .5) ** 2
            back[i] = m.argmin(0); acc = m.min(0) + cost[i]
        j = int(acc.argmin()); path = [j]
        for i in range(len(v) - 1, 0, -1):
            j = int(back[i][j]); path.append(j)
        phi = blur(np.unwrap(cand[path[::-1]]), 1.6)
        k, E, g2, R1, R2, tw = frames(phi[:, None])
        tw = np.unwrap(tw[:, 0]); tw -= 2 * np.pi * np.round(tw.mean() / (2 * np.pi)); tw = blur(tw, 1.)
        new[s] = [(Matrix(R1[i, 0].tolist()), Quaternion(V(g2[i, 0].tolist()), float(tw[i]) * .62).to_matrix() @ Matrix(R2[i, 0].tolist())) for i in range(len(v))]
    first = n - 1 if loop else 0
    for f, p in enumerate(poses):
        body.local = p; body.fk()
        for s in ("_R", "_L"):
            R1, R2 = new[s][first + f]
            body.set_rot("upperarm" + s, R1); body.set_rot("forearm" + s, R2); body.set_rot("hand" + s, get["H" + s][f].to_3x3())
        body.local["prop_weapon"] = body.world["hand_R"].inverted() @ get["W"][f]
    return poses


_curves = {}


def curves(a):
    if a.name not in _curves:
        g = {}
        for fc in a.layers[0].strips[0].channelbag(a.slots[0]).fcurves:
            g.setdefault(fc.data_path, []).append(fc)
        _curves[a.name] = [(k, sorted(v, key=lambda c: c.array_index)) for k, v in g.items()]
    return _curves[a.name]


def mat(m):
    return Matrix(m)


class Holds:
    """weapons.json leído: agarre de cada arma y arreglo de los clips de fusil."""

    def __init__(self, src):
        self.d = json.load(open(os.path.join(src, "weapons.json")))
        self.g = self.d["weapons"]
        self.path = self.raw = self.near = self.left = None                   # pasadas del clip entero: arma, cuánto se apoya la izquierda y dónde va
        self.w = 1.

    def gun_from_hand(self, name):
        """Arma en el espacio del hueso hand_R."""
        return mat(self.g[name]["right"]).inverted()

    def aim(self, body, name, key=None):
        """Arma al hombro; si la mano izquierda no llega al apoyo, el torso adelanta ese hombro. key: la postura se busca una sola vez por clip."""
        if (name, key, "giro") in FIT:
            return shoulder(body, name, FIT[name, key, "giro"], key=key)
        keep = dict(body.local)
        for turn in range(0, -31, -5):
            body.local = dict(keep); body.fk()
            W = shoulder(body, name, turn)
            FIT[name, key, "giro"] = turn
            d = ((W @ mat(self.g[name]["left"])).to_translation() - body.pos("upperarm_L")).length
            if d < .515:
                break
        if key is None:
            del FIT[name, key, "giro"]
        else:
            FIT[name, key] = body.fit
        return W

    def rifle(self, body, name, clip="", safe=None, frame=0):
        """Corrige una pose de fusil ya leída: el arma va donde la llevaba la captura (o al ojo, si apunta) y las dos manos la toman bien. Devuelve la matriz del arma."""
        g = self.g[name]
        W = body.world["hand_R"] @ mat(self.d["mocap_gun"])
        ref = W @ mat(self.d["mocap_left"])
        w = 1 - ramp((body.world["hand_L"].to_translation() - ref.to_translation()).length, .07, .17)
        if clip in THROW:
            return self.throwing(body, name, clip, frame, W)
        aim = clip in AIMING
        if aim:
            W = self.aim(body, name, clip)
            w = 1.
        if clip in PRONE:                                                     # tendido: arma nivelada, con el cargador fuera del piso y las dos manos
            W = level(W, name)
            w = 1.
        elif W.translation.z < .08:                                          # rodar o arrastrarse: el arma no entra en el piso
            W.translation.z = .08
        if clip not in PRONE:
            W = off_ground(W, name)
        if self.path is not None:
            W = self.path[frame]                                              # segunda pasada: recorrido del arma ya sin saltos
        self.raw = W.copy()
        body.arm("_R", W @ mat(g["right"]), POLE["_R"] if aim else None)
        body.bend(g["fingers_R"], g["index_trigger"] if (aim if safe is None else not safe) else g["index_safe"])
        W = body.world["hand_R"] @ self.gun_from_hand(name)
        if clip in BOTH:
            w = 1.
        if self.near is not None:
            w = float(self.near[frame])
        self.w = w
        if w > .01:
            if self.left is not None:
                body.arm("_L", self.left[frame])
            else:
                body.arm("_L", W @ mat(g["left"]), POLE["_L"] if aim else None, amount=w)
            body.bend({n: Quaternion().slerp(Quaternion(q), w) for n, q in g["fingers_L"].items()})
        body.off_floor()
        return W

    def throwing(self, body, name, clip, frame, W):
        """La derecha suelta el arma para lanzar: la izquierda se queda con ella y después se la devuelve."""
        g, (a, b, c, d, prone) = self.g[name], THROW[clip]
        W = level(W, name) if prone else W
        k = ramp(frame, a, b) * (1 - ramp(frame, c, d))                      # 0: en la derecha; 1: solo en la izquierda
        WL = body.world["hand_L"] @ mat(g["left"]).inverted()
        if prone:                                                            # tendido, el arma queda apoyada adelante
            WL = level(WL, name)
        y = V((.42, -.70, .57)).normalized() * -1 if not prone else WL.to_3x3().col[1].copy()
        x = y.cross(V((0, 0, 1))).normalized()
        R3 = Matrix((x, y, x.cross(y))).transposed()
        gl = mat(g["left"]).to_translation()
        WL = Matrix.Translation(body.pos("hand_L") - R3 @ gl) @ R3.to_4x4()   # colgada de la mano izquierda, boca arriba y afuera
        if prone:
            WL.translation.z = max(WL.translation.z, FLOOR[name])
        p, q, _ = W.decompose(); p2, q2, _ = WL.decompose()
        W = Matrix.LocRotScale(p.lerp(p2, k), body.mix("arma", q, q2, k), None)
        free = body.world["hand_R"].copy()
        T = W @ mat(g["right"])
        body.arm("_R", Matrix.LocRotScale(T.to_translation().lerp(free.to_translation(), k), body.mix("mano", T.to_quaternion(), free.to_quaternion(), k), None))
        ball = {n: Quaternion((1, 0, 0), math.radians({"1": 38, "2": 42, "3": 28}[n.split("_")[1]] * (.6 if n[0] == "t" else 1))) for n in g["fingers_R"] if n.endswith("_R")}
        ball.update({"index_%d_R" % i: Quaternion((1, 0, 0), math.radians(v)) for i, v in ((1, 32), (2, 40), (3, 26))})
        loose = 1 - .75 * ramp(frame, THROW_AT[clip] - 2, THROW_AT[clip] + 1)  # abre la mano al soltar la granada
        hold = dict(g["fingers_R"], **g["index_safe"])
        body.bend({n: Quaternion(hold[n]).slerp(Quaternion().slerp(ball[n], loose), k) for n in hold})
        body.arm("_L", W @ mat(g["left"])); body.bend(g["fingers_L"])
        body.off_floor()
        return W

    def pose(self, body, name, clip, frame, action):
        """Pose final de un soldado con su arma en cualquier clip: matriz del arma y {pieza: matriz} de las que se mueven."""
        body.read(action, frame)
        G = self.gun_from_hand(name)
        if clip.split("_")[0] not in PROPS:
            return self.rifle(body, name, clip, frame=frame), {}
        W = body.world["prop_weapon"] @ G
        return W, {part: body.world[b] @ G for part, b in MOVES.items()}


PROPS = {"rpg", "cg", "ak74m", "ak105", "mk18", "pkm", "pkp", "m249"}         # clips propios: el arma y sus piezas van en huesos
MOVES = {"warhead": "prop_round", "mag": "prop_round", "ammo_box": "prop_round", "belt": "prop_round", "case": "prop_round", "breech": "prop_breech", "cover": "prop_breech", "bolt": "prop_bolt"}


def ease(w):
    """Cuánto se apoya la mano izquierda, sin soltarla ni volver a tomarla de golpe."""
    w = np.array(w); jump = np.zeros(len(w)); jump[1:] = np.abs(np.diff(w)) > .12
    m = np.minimum(1, blur(jump, 3.) * 4)
    return w * (1 - m) + blur(w, 2.5) * m


def steady(Ws, limit=22., s=2.6):
    """Recorrido del arma sin latigazos: donde gira más de `limit` grados por cuadro, reparte el giro entre los cuadros vecinos."""
    n = len(Ws); q = np.array([tuple(W.to_quaternion()) for W in Ws]); p = np.array([tuple(W.to_translation()) for W in Ws])
    for i in range(1, n):
        if q[i].dot(q[i - 1]) < 0:
            q[i] *= -1
    for _ in range(8):
        turn = 2 * np.degrees(np.arccos(np.clip(np.abs((q[1:] * q[:-1]).sum(1)), 0, 1)))
        if turn.max() <= limit:
            break
        hot = np.zeros(n); i = np.where(turn > limit)[0]; hot[i] = 1; hot[i + 1] = 1
        m = np.minimum(1, blur(hot, 3.) * 3); m[0] = m[-1] = 0; m = m[:, None]
        b = blur(q, s); q = q * (1 - m) + b / np.linalg.norm(b, axis=1, keepdims=True) * m
        q /= np.linalg.norm(q, axis=1, keepdims=True); p = p * (1 - m * .5) + blur(p, 1.2) * m * .5
    return [Matrix.LocRotScale(V(p[i].tolist()), Quaternion(q[i].tolist()), None) for i in range(n)]


def BONE(name, part):
    """Hueso que mueve cada pieza del arma exportada. La vaina del Carl Gustaf va en prop_bolt, para que se oculte aparte de la granada."""
    return "prop_bolt" if part == "case" else MOVES.get(part, "prop_weapon")


def off_ground(W, name, gap=.035):
    """Ni la boca ni la culata entran en el piso: el arma gira en la empuñadura hasta que la boca queda libre y sube si la culata lo pide."""
    p = W.to_translation(); d = W @ V((0, MUZZLE.get(name, -.66), .06)) - p
    if p.z + d.z < gap:
        L = d.length
        side = V((d.x, d.y, 0)) / L + V((-.6, 0, 0)) * ramp(-d.z / L, .89, .98)   # casi vertical: siempre se abre hacia la derecha, sin saltos
        up = (gap - p.z) / L
        t = side.normalized() * math.sqrt(max(0., 1 - up * up)) + V((0, 0, up))
        k = ramp(gap - p.z - d.z, 0, .06)                                    # entra de a poco en el giro hacia el costado
        flat = V((d.x, d.y, 0)).normalized() * math.sqrt(max(0., 1 - up * up)) + V((0, 0, up))
        t = flat.slerp(t, k) if k < 1 else t
        W = Matrix.Translation(p) @ d.normalized().rotation_difference(t).to_matrix().to_4x4() @ Matrix.Translation(-p) @ W
    W.translation.z += max(0., gap - (W @ V((0, .27, -.03))).z)
    return W


def level(W, name):
    """Arma nivelada y con el cargador fuera del piso, para el soldado tendido."""
    y = W.to_3x3().col[1].copy(); y.z = -.03; y.normalize()
    x = y.cross(V((0, 0, 1))).normalized()
    p = W.to_translation(); p.z = max(p.z, FLOOR[name])
    return Matrix.Translation(p) @ Matrix((x, y, x.cross(y))).transposed().to_4x4()


BOTH = {"leave_cover_left", "leave_cover_right", "crouch_strafe_run_left", "crouch_strafe_run_right", "idle_to_running", "rifle_start_run", "running_to_stop", "start_walking", "rifle_run"}      # siempre a dos manos
AIMING = {"idle_aiming", "firing_rifle", "rifle_aiming_idle", "idle_crouching_aiming"}
PRONE = {"moving_backward_in_prone_position", "prone_idle", "prone_firing_rifle", "prone_left_turn", "prone_right_turn", "prone_backwards_start", "prone_backwards_stop", "prone_forward_stop", "prone_forward_start", "crawl_backwards_in_prone", "crawl_forward_in_prone"}
FLOOR = {"ak74m": .150, "ak105": .165, "mk18": .135, "pkm": .140, "pkp": .140, "m249": .110, "rpg7": .120, "rpg7v2": .120, "carl_gustaf": .130}      # altura mínima de la empuñadura para no enterrar el cargador
THROW = {"toss_grenade": (3, 14, 64, 80, False), "throw_grenade": (3, 11, 74, 86, True)}      # cuándo la derecha suelta el arma y cuándo la retoma
THROW_AT = {"toss_grenade": 56, "throw_grenade": 60}
MUZZLE = {"ak105": -.69, "mk18": -.59, "pkm": -.82, "pkp": -.82, "m249": -.70}
POLE = {"_R": V((-.55, .25, -1)), "_L": V((.45, .05, -1))}
EYE = V((-.0365, -.0841, 1.6827))
# ojo respecto del origen del arma (izquierda, atrás, arriba) y apoyo en el hombro: (atrás, arriba) del arma contra (adelante, arriba) de la articulación
SIGHT = {"ak74m": ((0, .215, .118), (.284, .022), (.060, .010)), "ak105": ((0, .215, .150), (.310, .030), (.060, .010)), "mk18": ((0, .215, .150), (.290, .030), (.060, .010)),
         "pkm": ((0, .235, .150), (.360, .030), (.060, .010)), "pkp": ((0, .235, .185), (.360, .030), (.060, .010)), "m249": ((0, .235, .176), (.320, .030), (.060, .010)),
         "rpg7": ((.042, .241, .2003), (None, .1213 - .035), (0, .075)), "carl_gustaf": ((.058, .250, .1776), (None, .0858 - .052), (0, .075))}
SIGHT["rpg7v2"] = SIGHT["rpg7"]


def head_to(body, neck_roll, neck_pitch, roll, pitch, yaw=0.):
    """Cuello y cabeza en el mundo: inclinar hacia la derecha (roll) y adelante (pitch) partiendo de mirar al frente."""
    r = body.rest
    q = lambda ro, pi, ya: Quaternion((0, 0, 1), math.radians(ya)) @ Quaternion((0, -1, 0), math.radians(ro)) @ Quaternion((1, 0, 0), math.radians(pi))
    body.set_rot("neck", (q(neck_roll, neck_pitch, yaw * .5).to_matrix() @ r["neck"].to_3x3()))
    body.set_rot("head", (q(roll, pitch, yaw).to_matrix() @ r["head"].to_3x3()))
    return body.world["head"] @ r["head"].inverted() @ EYE


FIT = {}


def shoulder(body, name, square=0., tilt=0., key=None):
    """Arma al hombro y ojo a la mira. Busca la inclinación del cuello con la que el arma apoya en el hombro. tilt: boca hacia arriba, en grados."""
    if square:
        for b in ("spine_02", "chest"):
            body.turn(b, V((0, 0, 1)), square / 2)
    (sx, sb, sh), (cb, ch), (tf, tu) = SIGHT[name]
    S = body.pos("upperarm_R")
    best = FIT.get((name, key)) if key else None
    for nr in () if best else range(0, 41, 5):
        for np_ in range(0, 61, 6):
            for ro in (0, 8, 16, 24):
                eye = head_to(body, nr, np_, ro, 4)
                W = eye - V((sx, sb, sh))
                dz = W.z + ch - (S.z + tu)
                dx = W.x - (S.x + .045)
                c = (dz * dz * (1 if dz > 0 else 3) + dx * dx * .6) * 1e4 + nr * .010 + np_ * .012 + ro * .03 + (max(0, abs(nr - ro) - 22) * .1)
                if cb is not None:
                    dy = W.y + cb - (S.y - tf)
                    c += dy * dy * .25e4
                if best is None or c < best[0]:
                    best = (c, nr, np_, ro, dz, dx)
    eye = head_to(body, best[1], best[2], best[3], 4)
    body.fit = best
    if key:
        FIT[name, key] = best
    M = Matrix.Translation(eye) @ Matrix.Rotation(math.radians(-tilt), 4, "X") @ Matrix.Translation(-V((sx, sb, sh)))
    return M
