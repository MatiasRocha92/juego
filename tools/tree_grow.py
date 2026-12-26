# JUG-277 (D539): árboles procedurales con esqueleto. Cada variante crece desde su semilla:
# 1. esqueleto: tronco y ramas (hoja: las ramas crecen hacia puntos de la copa; pino: pisos de ramas en un eje recto);
# 2. huesos: el tronco en tramos y las ramas grandes y chicas, cada uno con su padre. Es por donde se quiebra;
# 3. madera: tubos con raíces, nudos y ahusados, con la corteza a lo largo, y astillas escondidas en cada quiebre;
# 4. ramitas: las de los modelos de Poly Haven (atlas de vegetation_bake.py), prendidas de las ramas finas.
# Uso: blender -b --factory-startup --python tools/tree_grow.py -- <carpeta con *_twigs.json> <clase>
# Salida: <clase>_<n>.json + .bin (los lee tools/build_vegetation.gd). Medidas en metros del juego; Z arriba.
import sys, os, json, math
import numpy as np

OUT, KIND = sys.argv[sys.argv.index("--") + 1:][:2]
MAX_BONES = 110
UP = np.array([0, 0, 1.0])
# Por variante: alto, alto de la copa (parte), radio de copa, radio del tronco, inclinación, huecos, tronco doble.
LEAFY = [
    (8.0, 0.22, 2.7, 0.17, 0.10, 4, False), (8.7, 0.25, 2.1, 0.16, 0.05, 3, False), (7.4, 0.18, 3.2, 0.19, 0.15, 5, False),
    (7.8, 0.24, 2.7, 0.16, 0.45, 6, False), (8.3, 0.17, 2.9, 0.20, 0.10, 4, True), (7.0, 0.28, 2.5, 0.15, 0.25, 6, False),
]
BROAD = [
    (13.0, 0.15, 6.2, 0.46, 0.2, 6, False), (14.0, 0.19, 5.4, 0.42, 0.1, 5, False), (12.0, 0.13, 6.8, 0.50, 0.4, 8, False),
    (13.4, 0.12, 6.0, 0.48, 0.2, 6, True), (12.6, 0.20, 5.6, 0.40, 0.7, 9, False),
]
# Pino: alto, desde dónde tiene ramas, radio de copa, radio del tronco, corteza naranja arriba, ramas por piso.
PINES = {
    "pine_tall": [(12.0, 0.50, 2.3, 0.17, 1.0, 5), (12.9, 0.58, 2.1, 0.17, 1.0, 5), (11.3, 0.36, 2.5, 0.18, 0.8, 5), (12.4, 0.44, 2.6, 0.19, 1.0, 6), (11.8, 0.25, 2.3, 0.16, 0.5, 5)],
    "pine": [(9.0, 0.22, 2.1, 0.14, 0.6, 5), (9.7, 0.34, 1.9, 0.14, 0.9, 5), (8.4, 0.14, 2.2, 0.15, 0.4, 6), (9.2, 0.40, 2.2, 0.14, 0.9, 4)],
    "pine_young": [(7.0, 0.08, 1.7, 0.11, 0.1, 5), (6.3, 0.05, 1.8, 0.11, 0.0, 6), (7.6, 0.14, 1.6, 0.11, 0.2, 5), (6.7, 0.10, 1.9, 0.12, 0.1, 5)],
}
rng = None


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


class Chain:
    """Una rama: puntos y radios desde donde nace. parent = (cadena, índice del punto) o None."""
    def __init__(self, pts, rad, parent):
        self.p = np.array(pts, float); self.r = np.array(rad, float); self.parent = parent; self.bone = None

    def length(self):
        return float(np.linalg.norm(np.diff(self.p, axis=0), axis=1).sum())


def grow_broad(tall, low, wide, thick, lean, holes, twin):
    step = tall * 0.021
    # Puntos de la copa: varios bultos (no un huevo liso), con huecos.
    tilt = rng.random() * 6.283; side = np.array([math.cos(tilt), math.sin(tilt), 0]) * lean * tall * 0.25
    center = np.array([0, 0, tall * (low + 1) / 2]) + side
    half = np.array([wide, wide, tall * (1 - low) / 2])
    want, cloud = 1500, []
    lumps = [(center + unit(rng.normal(size=3)) * half * rng.uniform(0.45, 0.78), half * rng.uniform(0.24, 0.40)) for _ in range(14)]
    gaps = [(center + unit(rng.normal(size=3)) * half * rng.uniform(0.6, 1.0), wide * rng.uniform(0.22, 0.4)) for _ in range(holes)]
    while len(cloud) < want:
        c, h = lumps[rng.integers(len(lumps))]
        q = c + unit(rng.normal(size=3)) * h * rng.random() ** 0.4
        if tall * low * 0.9 < q[2] < tall * 0.985 and all(np.linalg.norm(q - g) > r for g, r in gaps):
            cloud.append(q)
    cloud = np.array(cloud)
    pos, par = [np.zeros(3)], [-1]
    roots = 2 if twin else 1
    for k in range(roots):
        at, d = 0, unit(UP + side * 0.12 + (np.array([math.cos(tilt + 3.14 * k), math.sin(tilt + 3.14 * k), 0]) * 0.32 if twin else 0))
        top = tall * low * (rng.uniform(0.95, 1.1) if k == 0 else 0.85)
        while pos[at][2] < top:
            d = unit(d + rng.normal(0, 0.035, 3) + UP * 0.10)
            pos.append(pos[at] + d * step); par.append(at); at = len(pos) - 1
    # Colonización: cada punto tira de la rama más cercana hasta que esta lo alcanza.
    reach, kill = tall * 0.4, step * 2.1
    for _ in range(170):
        if not len(cloud):
            break
        P = np.array(pos)
        d2 = ((cloud[:, None] - P[None]) ** 2).sum(2)
        near = d2.argmin(1); dist = np.sqrt(d2[np.arange(len(cloud)), near])
        ok = dist < reach; made = 0
        for n in np.unique(near[ok]):
            pull = cloud[ok & (near == n)] - P[n]
            back = unit(P[n] - P[par[n]]) if par[n] >= 0 else UP
            d = unit(unit((pull / np.linalg.norm(pull, axis=1, keepdims=True)).sum(0)) + back * 0.35 + UP * 0.08 + rng.normal(0, 0.12, 3))
            q = P[n] + d * step
            if ((P - q) ** 2).sum(1).min() > (step * 0.45) ** 2:
                pos.append(q); par.append(int(n)); made += 1
        P = np.array(pos)
        cloud = cloud[((cloud[:, None] - P[None]) ** 2).sum(2).min(1) > kill * kill]
        if not made:
            break
    n = len(pos); P = np.array(pos); kids = [[] for _ in range(n)]
    for i in range(1, n):
        kids[par[i]].append(i)
    # Grosor: la sección de una rama es la de todas las que salen de ella.
    tips = sum(1 for k in kids if not k); e = 2.15; r0 = thick * tips ** (-1 / e)
    area = np.zeros(n)
    for i in range(n - 1, -1, -1):
        area[i] = sum(area[k] for k in kids[i]) if kids[i] else r0 ** e
    rad = area ** (1 / e)
    chains, todo = [], [(0, None)]
    while todo:
        start, parent = todo.pop(0); line = [start]
        me = len(chains)
        while kids[line[-1]]:
            line.append(max(kids[line[-1]], key=lambda k: rad[k]))
        pts, rr = P[line], rad[line].copy()
        if parent is not None:
            pts = np.concatenate([P[par[start]][None], pts]); rr = np.concatenate([[rr[0]], rr])
        chain = Chain(pts, rr, parent); chain.r[-1] *= 0.5
        chains.append(chain)
        shift = 0 if parent is None else 1
        for j, node in enumerate(line):
            for k in kids[node]:
                if k != (line[j + 1] if j + 1 < len(line) else -1):
                    todo.append((k, (me, j + shift)))
    for c in chains:
        for _ in range(3):
            if len(c.p) > 2:
                c.p[1:-1] = c.p[1:-1] * 0.5 + (c.p[:-2] + c.p[2:]) * 0.25
                c.r[1:-1] = c.r[1:-1] * 0.5 + (c.r[:-2] + c.r[2:]) * 0.25
    for c in chains:
        if c.parent:
            c.p[0] = chains[c.parent[0]].p[c.parent[1]]
    return chains, r0


def grow_pine(tall, low, wide, thick, orange, per_floor):
    step = 0.25; count = int(tall / step); p = np.zeros(3); d = unit(UP + rng.normal(0, 0.02, 3)); line = [p]
    for _ in range(count):
        d = unit(d + rng.normal(0, 0.018, 3) + UP * 0.04); p = p + d * step; line.append(p)
    line = np.array(line); line[:, 2] *= tall * 0.95 / line[-1, 2]; z = np.clip(line[:, 2] / tall, 0, 1)
    chains = [Chain(line, thick * (1 - z) ** 0.8 * 0.94 + 0.012, None)]

    def limb(parent, start, out, up, length, radius, curl):
        n = max(3, int(length / 0.17)); q = start; pts = [q]; d = unit(out * math.cos(up) + UP * math.sin(up))
        for i in range(n):
            d = unit(d + UP * curl / n + rng.normal(0, 0.06, 3)); q = q + d * length / n; pts.append(q)
        chains.append(Chain(pts, np.linspace(radius, 0.006, n + 1), parent)); return len(chains) - 1

    h = tall * low; turn = rng.random() * 6.283
    # Muñones secos debajo de la copa.
    for _ in range(int(low * tall * 1.6)):
        zz = rng.uniform(0.35, 1) * h; i = int(np.argmin(abs(line[:, 2] - zz))); a = rng.random() * 6.283
        limb((0, i), line[i], np.array([math.cos(a), math.sin(a), 0]), rng.uniform(-0.2, 0.3), rng.uniform(0.2, 0.8), 0.014, 0.0)
        chains[-1].dead = True
    while h < tall * 0.965:
        t = (h - tall * low) / (tall * (1 - low))
        profile = min(1.0, 0.62 + t * 2.2) * (1 - t) ** 0.75 if low > 0.3 else min(1.0, 0.8 + t) * (1 - t) ** 0.85
        i = int(np.argmin(abs(line[:, 2] - h)))
        for b in range(per_floor):
            if rng.random() < 0.14:
                continue
            a = turn + 6.283 * b / per_floor + rng.normal(0, 0.22); out = np.array([math.cos(a), math.sin(a), 0])
            length = max(wide * profile * rng.uniform(0.6, 1.12), 0.35)
            j = min(max(i + int(rng.integers(-1, 2)), 1), len(line) - 2)
            up = 0.05 + 0.75 * t + rng.normal(0, 0.1)
            me = limb((0, j), line[j], out, up, length, min(0.011 + 0.0135 * length, chains[0].r[j] * 0.7), 0.55)
            c = chains[me]; n = len(c.p) - 1
            for s in range(max(1, int(n * 0.3)), n):
                sign = 1 if s % 2 else -1; along = unit(c.p[s + 1] - c.p[s - 1])
                flat = unit(np.cross(UP, along)) * sign
                rest = length * (1 - s / n)
                size = max(0.22, 0.55 * rest) * rng.uniform(0.7, 1.2)
                limb((me, s), c.p[s], unit(along * 0.8 + flat), rng.uniform(0.0, 0.25), size, max(c.r[s] * 0.5, 0.007), 0.3)
        turn += 0.9; h += tall * rng.uniform(0.036, 0.05)
    return chains, 0.008


def make_bones(chains, tall, thick):
    """Hueso de cada punto de cada rama. Un hueso: padre, principio, fin, radio al principio y al final, y cadena."""
    bones = []

    def add(parent, c, a, b):
        bones.append({"parent": parent, "from": c.p[a], "to": c.p[b], "r0": float(c.r[a if a or c.parent is None else min(1, len(c.r) - 1)]), "r1": float(c.r[b]), "trunk": c is chains[0]})
        return len(bones) - 1

    def split(c, parent, cuts):
        """cuts: índices donde empieza cada hueso (el primero, 0)."""
        ends = cuts[1:] + [len(c.p) - 1]; c.bone = np.zeros(len(c.p) - 1, int); c.cuts = cuts
        for a, b in zip(cuts, ends):
            parent = add(parent, c, a, b); c.bone[a:b] = parent

    trunk = chains[0]; run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(trunk.p, axis=0), axis=1))])
    cuts, last = [0], 0.0
    stump = 0.045 * tall + 0.25; gap = tall * 0.15
    for i in range(1, len(trunk.p) - 2):
        if run[i] - last >= (stump if len(cuts) == 1 else gap) and run[-1] - run[i] > gap * 0.6:
            cuts.append(i); last = run[i]
    split(trunk, -1, cuts)
    # De la más gruesa a la más fina, siempre que la madre ya tenga hueso.
    small = 0.05 * tall
    order = sorted(range(1, len(chains)), key=lambda k: -chains[k].r[min(1, len(chains[k].r) - 1)])
    waiting = [k for k in order if chains[k].length() > small]
    progress = True
    while progress and len(bones) < MAX_BONES:
        progress = False
        for k in list(waiting):
            c = chains[k]; mother = chains[c.parent[0]]
            if mother.bone is None:
                continue
            waiting.remove(k); progress = True
            parent = mother.bone[min(c.parent[1], len(mother.bone) - 1)]
            parts = 1 + int(c.length() > 0.22 * tall) + int(c.length() > 0.42 * tall)
            split(c, parent, [int(round(j * (len(c.p) - 1) / parts)) for j in range(parts)])
            if len(bones) >= MAX_BONES:
                break
            break
    pending = [c for c in chains if c.bone is None]
    while pending:
        for c in list(pending):
            mother = chains[c.parent[0]]
            if mother.bone is not None:
                c.bone = np.full(len(c.p) - 1, mother.bone[min(c.parent[1], len(mother.bone) - 1)]); c.cuts = []; pending.remove(c)
    return bones


class Wood:
    def __init__(self):
        self.p, self.n, self.uv, self.c, self.at = [], [], [], [], 0

    def put(self, p, n, uv, c):
        self.p.append(p); self.n.append(n); self.uv.append(uv); self.c.append(c); first = self.at; self.at += len(p); return first


def tubes(wood, chains, level, tall, thick, orange, tile):
    """Tubos de todas las ramas para un nivel de detalle. Devuelve los triángulos."""
    index = []
    least = (0.0, 0.03, 0.075)[level] * (thick / 0.17) ** 0.5
    for number, c in enumerate(chains):
        base = c.r[min(1, len(c.r) - 1)]
        if number and base < least:
            continue
        q = (thick / 0.17) ** 0.6   # en un árbol grande, las ramas finas llevan menos caras
        sides = [18 if base > 0.3 else 14 if base > 0.1 * q else 8 if base > 0.045 * q else 5 if base > 0.022 * q else 3,
            9 if base > 0.1 else 5 if base > 0.045 else 3, 6 if base > 0.1 else 4][level]
        pts, rad = c.p, c.r
        # Pocos anillos donde la rama es fina o está lejos; siempre en los cortes de hueso.
        every = [1 if base > 0.05 * q else 2 if base > 0.022 * q else 3, 3, 5][level]
        keep = sorted(set(range(0, len(pts) - 1, every)) | {len(pts) - 1} | set(c.cuts) | ({1, 2} if number == 0 and level < 2 else set()))
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        turns = max(1, round(6.283 * base / tile)); high = 6.283 * base / turns
        rings = []
        for i in keep:
            rings.append((i, pts[i], rad[i]))
        if number == 0:
            # El pie: raíces que se abren y siguen bajo tierra.
            d = unit(pts[1] - pts[0])
            extra = [(-1, pts[0] - d * 0.25, rad[0])] + ([(0, pts[0] + (pts[1] - pts[0]) * f, rad[0]) for f in (0.33, 0.66)] if level == 0 else [])
            rings = sorted(rings + extra, key=lambda q: q[1][2])
        elif c.parent is not None:
            # Donde nace se ensancha (cuello de la rama).
            rings[0] = (0, pts[0], rad[0] * 1.0)
        angles = np.arange(sides + 1) / sides * 6.283
        side = None; previous = None; phase = rng_shape.random(4) * 6.283
        knots = [(rng_shape.random() * run[-1], rng_shape.random() * 6.283, rng_shape.uniform(0.15, 0.35)) for _ in range(int(run[-1] * 1.6))] if base > 0.08 else []
        done = 0.0
        for j, (i, at, r) in enumerate(rings):
            ahead = rings[min(j + 1, len(rings) - 1)][1] - rings[max(j - 1, 0)][1]; d = unit(ahead)
            if side is None:
                side = unit(np.cross(d, [0.31, 0.95, 0.05]))
            side = unit(side - d * side.dot(d)); other = np.cross(d, side)
            if j:
                done += float(np.linalg.norm(at - rings[j - 1][1]))
            shape = np.full(sides + 1, r)
            if level < 2 and base > 0.045:
                shape = shape * (1 + 0.045 * np.sin(2 * angles + phase[0] + done * 0.9) + 0.035 * np.sin(3 * angles + phase[1] - done * 1.7)
                    + 0.03 * math.sin(done * 3.1 + phase[2]))
                for where, angle, much in knots:
                    turn = np.abs((angles - angle + 3.14159) % 6.28318 - 3.14159)
                    shape = shape + r * much * math.exp(-((done - where) / (base * 0.9)) ** 2) * np.exp(-(turn / 0.45) ** 2)
            if number == 0:
                z = max(at[2], 0) / thick
                lobes = 0.5 + 0.5 * np.sin(5 * angles + phase[3] + 0.7 * np.sin(angles + phase[0]))
                shape = shape * (1 + 0.22 * math.exp(-z / 3.2) + (0.12 + 0.75 * lobes ** 2) * math.exp(-z / 0.95))
            elif j <= 2 and level < 2:
                shape = shape * (1 + 0.45 * math.exp(-done / (base * 2.0)))
            out = np.outer(np.cos(angles), side) + np.outer(np.sin(angles), other)
            p = at + out * shape[:, None]
            uv = np.stack([angles / 6.283 * turns, np.full(sides + 1, -done / high)], 1)
            old = min(1.0, max(0.0, (at[2] / tall - 0.3) * 2.2)) * orange
            shade = 0.72 + 0.28 * min(1.0, at[2] / 0.6) if number == 0 else 0.86
            bones = [c.bone[min(max(i, 0), len(c.bone) - 1)]]
            if j and i in c.cuts and i > 0:
                bones = [c.bone[i - 1], c.bone[i]]   # el anillo se repite: uno de cada hueso
            for b, bone in enumerate(bones):
                first = wood.put(p, out, uv, np.tile([shade, old, 0.0, bone / 255], (sides + 1, 1)))
                if previous is not None and b == 0:
                    k = np.arange(sides); a0, b0 = previous + k, first + k
                    index += [np.stack([a0, a0 + 1, b0], 1), np.stack([a0 + 1, b0 + 1, b0], 1)]
                if b == 0:
                    ring_first = first
                previous = first
        # Astillas: tapan los dos lados de cada quiebre; con la rama entera quedan adentro y no se ven.
        if level == 0:
            for cut in c.cuts:
                if number == 0 and cut == 0:
                    continue
                bone = c.bone[cut]
                mother = c.bone[cut - 1] if cut else chains[c.parent[0]].bone[min(c.parent[1], len(chains[c.parent[0]].bone) - 1)]
                at, r = pts[cut], rad[cut]
                d = unit(pts[min(cut + 1, len(pts) - 1)] - pts[max(cut - 1, 0)]) if cut else unit(pts[1] - pts[0])
                if cut == 0:
                    at = at + d * chains[c.parent[0]].r[min(c.parent[1], len(chains[c.parent[0]].r) - 1)] * 0.95
                s = unit(np.cross(d, [0.31, 0.95, 0.05])); o = np.cross(d, s); m = 15 if r > 0.05 else 5
                for owner, sign in ((mother, 1.0), (bone, -1.0)):
                    a = np.arange(m) / m * 6.283
                    rim = at + (np.outer(np.cos(a), s) + np.outer(np.sin(a), o)) * r * 0.97
                    peaks = at + (np.outer(np.cos(a + 0.2), s) + np.outer(np.sin(a + 0.2), o)) * (r * rng_shape.uniform(0.5, 0.88, m))[:, None] + np.outer(0.12 + 2.5 * rng_shape.random(m) ** 2.2, d) * r * sign
                    heart = at + d * r * 0.15 * sign
                    p = np.concatenate([rim, peaks, heart[None]]); nn = np.tile(d * sign, (len(p), 1))
                    uv = np.stack([np.concatenate([a, a, [0]]) * 0.4, np.concatenate([np.zeros(m), np.ones(m) * 0.6, [0.2]])], 1)
                    col = np.tile([0.9, 0.0, 1.0, owner / 255], (len(p), 1)); col[:m, 0] = 0.6; col[-1, 0] = 0.5
                    first = wood.put(p, nn, uv, col); k = np.arange(m); k2 = (k + 1) % m
                    t = [np.stack([k, k2, m + k], 1), np.stack([m + k, k2, np.full(m, 2 * m)], 1)]
                    # Dos caras: se ven de cualquier lado.
                    index += [x + first for x in t] + [x[:, ::-1] + first for x in t]
    return np.concatenate(index)


def place_leaves(chains, spec, kinds, thin, tall):
    """[(rama fina, dirección, normal)] y la luz que recibe cada ramita."""
    spots, ways, bones, weight = [], [], [], []
    for number, c in enumerate(chains):
        if hasattr(c, "dead"):
            continue
        n = len(c.p)
        for i in range(1, n):
            if c.r[i] > thin and i < n - 1:
                continue
            if spec["pine"] and number == 0 and i < n - 1:
                continue
            spots.append(c.p[i]); ways.append(unit(c.p[i] - c.p[i - 1])); bones.append(c.bone[i - 1])
            weight.append(2.5 if i == n - 1 else 1.0)
    spots, ways, weight = np.array(spots), np.array(ways), np.array(weight)
    lo, hi = np.percentile(spots, 1, 0), np.percentile(spots, 99, 0); mid, ext = (lo + hi) / 2, (hi - lo) / 2
    pick = np.concatenate([np.arange(len(spots))] * (spec["twigs"] // len(spots)) + [rng.choice(len(spots), spec["twigs"] % len(spots), replace=False, p=weight / weight.sum())]) \
        if spec["twigs"] >= len(spots) else rng.choice(len(spots), spec["twigs"], replace=False, p=weight / weight.sum())
    rng.shuffle(pick)
    out = []
    for i in pick:
        outward = unit((spots[i] - mid) / ext)
        if spec["pine"]:
            d = unit(ways[i] + rng.normal(0, 0.3, 3) + UP * 0.12); n = unit(UP + rng.normal(0, 0.35, 3))
        else:
            d = unit(ways[i] * 0.6 + outward * 0.5 + rng.normal(0, 0.5, 3)); n = unit(UP * 0.9 + outward * 0.6 + rng.normal(0, 0.35, 3))
        x = unit(np.cross(d, n)); n = np.cross(x, d)
        out.append((spots[i], d, x, n, bones[i], outward))
    return out, mid, ext, lo, hi


def godot(v):
    return np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1)


def save(name, chains, bones, spec, kinds, tall, thick, orange, thin):
    blob, meta = bytearray(), {}

    def add(key, a, kind):
        a = np.ascontiguousarray(a, np.float32 if kind == "f" else np.int32)
        meta[key] = {"at": len(blob), "bytes": a.nbytes, "kind": kind}; blob.extend(a.tobytes())

    wood = Wood(); levels = [tubes(wood, chains, level, tall, thick, orange, spec["bark"]) for level in range(3)]
    P, N = np.concatenate(wood.p), np.concatenate(wood.n)
    # La cara de cada triángulo hacia afuera (Godot: sentido horario).
    for i, t in enumerate(levels):
        add("wood_lod%d" % i, t[:, ::-1] if spec["flip"] else t, "i")
    add("wood_pos", godot(P), "f"); add("wood_nor", godot(N), "f"); add("wood_uv", np.concatenate(wood.uv), "f"); add("wood_col", np.concatenate(wood.c), "f")
    twigs, mid, ext, lo, hi = place_leaves(chains, spec, kinds, thin, tall)
    centers = np.array([t[0] for t in twigs]); outward = np.array([t[5] for t in twigs])
    sky = outward * 0.6 + [0, 0, 0.8]; sky /= np.linalg.norm(sky, axis=1, keepdims=True)
    reach = float(ext.max()) * 0.6; over = np.zeros(len(centers))
    for i in range(0, len(centers), 500):
        d = centers[None] - centers[i:i + 500, None]; r = np.linalg.norm(d, axis=2) + 1e-6
        over[i:i + 500] = ((r < reach) & ((d * sky[i:i + 500, None]).sum(2) > 0.45 * r)).sum(1)
    light = 0.55 + 0.45 * np.exp(-1.1 * over / max(np.median(over), 1))
    LP, LN, LU, LC, start, count = [], [], [], [], 0, np.zeros(len(bones), int)
    for level, (share, group, scale) in enumerate(spec["levels"]):
        index = []
        for i in range(int(len(twigs) * share)):
            at, d, x, n, bone, out = twigs[i]; kind = str(group[int(rng.integers(len(group)))]); box = kinds[kind]
            if level == 0:
                count[bone] += 1
            m, half = np.array(box["mid"]), np.array(box["half"]); axis = unit(np.array([m[0], m[1], 0]))
            turn = np.stack([np.cross(axis, UP), axis, UP]).T @ np.stack([x, d, n]) * scale * rng.uniform(0.85, 1.15)
            size = 2 * half[:2].max() * scale
            # Un ramo es más grande que la ramita que reemplaza: nace más adentro.
            back = d * max(size - spec["reach"], 0) * 0.85
            nn = unit(out * 0.75 + n * 0.6 + UP * 0.3); luck = rng.random()
            for v, (ax, ay) in enumerate(((0, 1), (1, 2))):
                quad = []
                for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    q = m.copy(); q[ax] += sx * half[ax]; q[ay] += sy * half[ay]; quad.append(q @ turn + at - back)
                quad = np.array(quad)
                quad[:, 2] += max(0.05 - quad[:, 2].min(), 0) - max(quad[:, 2].max() - tall * 1.04, 0)
                tile = int(kind) * 2 + v; pad = 0.004
                LP.append(quad); LN.append(np.tile(nn, (4, 1)))
                LU.append((np.array([[pad, 1 - pad], [1 - pad, 1 - pad], [1 - pad, pad], [pad, pad]]) + [tile % 4, tile // 4]) / 4)
                sway = np.clip(np.linalg.norm(quad[:, :2], axis=1) / ext[:2].max() * 0.6 + quad[:, 2] / tall * 0.4, 0, 1)
                LC.append(np.column_stack([np.full(4, light[i]), sway, np.full(4, luck), np.full(4, bone / 255)]))
                index.append(np.array([0, 2, 1, 0, 3, 2]) + start); start += 4
        add("leaf_lod%d" % level, np.concatenate(index), "i")
    add("leaf_pos", godot(np.concatenate(LP)), "f"); add("leaf_nor", godot(np.concatenate(LN)), "f")
    add("leaf_uv", np.concatenate(LU), "f"); add("leaf_col", np.concatenate(LC), "f")
    skeleton = {"parent": [int(b["parent"]) for b in bones], "from": godot(np.array([b["from"] for b in bones])).ravel().tolist(),
        "to": godot(np.array([b["to"] for b in bones])).ravel().tolist(), "r0": [b["r0"] for b in bones], "r1": [b["r1"] for b in bones],
        "trunk": [int(b["trunk"]) for b in bones], "leaves": count.tolist()}
    open(os.path.join(OUT, name + ".bin"), "wb").write(blob)
    top = float(np.concatenate(LP)[:, 2].max())
    json.dump({"arrays": meta, "kind": "tree", "height": tall, "crown_radius": float(ext[:2].max()), "crown_low": float(lo[2]), "skeleton": skeleton},
        open(os.path.join(OUT, name + ".json"), "w"))
    print("@@", name, "huesos", len(bones), "ramas", len(chains), "madera", [len(t) for t in levels], "hojas", len(twigs), "alto", round(top, 2))


specs = {
    # levels: parte de las ramitas, clases del atlas y escala. reach: cuánto sobresale una ramita (m).
    "leafy": {"atlas": "leafy", "pine": False, "twigs": 2500, "bark": 1.0, "flip": True, "reach": 0.36,
        "levels": [(1.0, (0, 1, 2, 3), 1.14), (0.17, (4, 5), 1.14), (0.065, (4, 5), 1.8)]},
    "broad": {"atlas": "leafy", "pine": False, "twigs": 3900, "bark": 1.5, "flip": True, "reach": 0.95,
        "levels": [(1.0, (4, 5), 1.08), (0.42, (4, 5), 1.45), (0.12, (7,), 1.25)]},
    "pine": {"atlas": "pine", "pine": True, "twigs": 1250, "bark": 1.0, "flip": True, "reach": 0.5,
        "levels": [(1.0, (0, 1, 2, 3, 4, 5, 6), 0.72), (0.17, (7,), 0.72), (0.065, (7,), 1.15)]},
}
family = "pine" if KIND.startswith("pine") else KIND
spec = specs[family]
kinds = json.load(open(os.path.join(OUT, spec["atlas"] + "_twigs.json")))
rows = PINES[KIND] if family == "pine" else {"leafy": LEAFY, "broad": BROAD}[KIND]
if KIND == "pine_young":
    spec["twigs"] = 900
for number, row in enumerate(rows):
    seed = sum(map(ord, KIND)) * 100 + number
    rng = np.random.default_rng(seed); rng_shape = np.random.default_rng(seed + 7)
    tall, thick = row[0], row[3]
    if family == "pine":
        chains, r0 = grow_pine(*row); orange = row[4]; thin = 0.016
    else:
        chains, r0 = grow_broad(*row); orange = 0.0; thin = r0 * 2.6
    bones = make_bones(chains, tall, thick)
    save("%s_%d" % (KIND, number), chains, bones, spec, kinds, tall, thick, orange, thin)
print("@@ listo", KIND)
