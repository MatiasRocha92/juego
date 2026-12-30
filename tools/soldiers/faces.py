"""Caras por semilla (JUG-343): cada número da una persona distinta. Forma, edad, piel, tono, ojos, cejas, barba y prenda que tapa la cara.

Las zonas de barba se definen una vez sobre la cara neutra y viajan con los vértices: nunca invaden la nariz ni la boca, sea cual sea la forma.
Lo usa 02_build_gear_and_roles.py. build(B, Piece) crea face_XX, beard_XX y cover_XX, y devuelve los grupos por bando y tropa.
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

import human as H

SKINS = {  # solo pieles sin barba ni sombra pintada en el cuello: la sombra de barba se agrega aparte, pareja
    "aksel": "mindfront_aksel_skin/Aksel_Skin_diffuse.png", "bronze": "toigo_light_skin_male_bronze/young_lightskinned_male_diffuse_Bronze.png",
    "ginger": "toigo_light_skin_male_ginger/young_lightskinned_male_diffuse_Ginger.png", "eurasian": "onlytheghosts_old_eurasian_male/old_eurasian_male_diffuse.png"}
HEAD, NECK = (2560, 4096, 573, 3473), (800, 2500, 3100, 4096)
IRIS = {"sky": (1.02, 1.62, 2.05), "blue": (.55, .90, 1.50), "grey": (1.15, 1.32, 1.36), "green": (.95, 1.28, .80), "brown": (.98, .62, .36)}
HAIR = {"blond": "7d5f3a", "light": "5d4229", "brown": "3f2a1a", "dark": "1f1611", "red": "6b3216", "grey": "85807a"}
S01 = lambda t: max(0., min(1., t)) ** 2 * (3 - 2 * max(0., min(1., t)))
PAIRS = [  # forma, cuánto puede variar para cada lado
    ("head/head-scale-horiz-%s", "decr incr", .35), ("head/head-fat-%s", "decr incr", .45), ("head/head-scale-vert-%s", "decr incr", .25),
    ("nose/nose-hump-%s", "decr incr", .7), ("nose/nose-scale-horiz-%s", "decr incr", .5), ("nose/nose-scale-vert-%s", "decr incr", .35), ("nose/nose-scale-depth-%s", "decr incr", .4),
    ("nose/nose-point-%s", "down up", .5), ("nose/nose-width1-%s", "decr incr", .6), ("nose/nose-width3-%s", "decr incr", .5), ("nose/nose-greek-%s", "decr incr", .5),
    ("mouth/mouth-scale-horiz-%s", "decr incr", .5), ("mouth/mouth-upperlip-height-%s", "decr incr", .5), ("mouth/mouth-lowerlip-height-%s", "decr incr", .5), ("mouth/mouth-angles-%s", "down up", .35),
    ("chin/chin-width-%s", "decr incr", .6), ("chin/chin-height-%s", "decr incr", .4), ("chin/chin-prominent-%s", "decr incr", .5), ("chin/chin-bones-%s", "decr incr", .6), ("chin/chin-cleft-%s", "decr incr", .5),
    ("cheek/*-cheek-bones-%s", "decr incr", .7), ("cheek/*-cheek-volume-%s", "decr incr", .6), ("cheek/*-cheek-inner-%s", "decr incr", .4),
    ("eyes/*-eye-height2-%s", "decr incr", .45), ("eyes/*-eye-eyefold-%s", "down up", .6), ("eyes/*-eye-corner2-%s", "down up", .5), ("eyes/*-eye-bag-%s", "decr incr", .6),
    ("eyebrows/eyebrows-angle-%s", "down up", .5), ("eyebrows/eyebrows-trans-%s", "down up", .35), ("forehead/forehead-temple-%s", "decr incr", .5), ("forehead/forehead-nubian-%s", "decr incr", .4),
    ("ears/*-ear-scale-%s", "decr incr", .5), ("ears/*-ear-wing-%s", "decr incr", .6)]
SHAPES = ["oval", "round", "rectangular", "square", "triangular", "invertedtriangular", "diamond"]
# estilo: tamaño del volumen (m), largo de los pelos (m), bigote, mejilla (0 baja .. 1 alta), mentón solamente
BEARDS = {"short": (.0035, .0075, 1, .5, 0), "full": (.0095, .016, 1, .8, 0), "long": (.0150, .027, 1, .9, 0), "goatee": (.0070, .014, 1, 0, 1), "moustache": (.0050, .010, 1, 0, 2)}


# ------------------------------------------------------------------ zonas sobre la cara neutra (metros, x sin signo)
def moustache(p):
    x = abs(p.x)
    top = 1.6235 - .0020 * S01((x - .007) / .008) - .0105 * S01((x - .015) / .016)      # nace 3 mm debajo de la nariz y rodea la aleta
    low = 1.6120 - .0060 * S01((x - .016) / .014)
    if p.y > -.055:
        return 0.
    return S01((top - p.z) / .0025 + .3) * S01((p.z - low) / .0030 + .5) * S01((.036 - x) / .006 + .5)


def jaw(p, cheek=.8, chin_only=0):
    x = abs(p.x)
    a = math.atan2(x, -(p.y - .010))
    if p.y > .010 or p.z < 1.548 or p.z > 1.675:
        return 0.
    line = 1.598 + .010 * cheek + (.050 + .010 * cheek) * S01((a - .42) / .85)              # patilla: sube hacia la oreja
    if x < .034:
        line = max(line, 1.6140 - .001 * abs(x - .030) / .004) if x > .0275 else line      # junta el bigote con la barba por la comisura
    m = S01((line - p.z) / .0060 + .5)
    m *= S01(((x / .0275) ** 2 + ((p.z - 1.6035) / .0125) ** 2 - 1) / .35)                 # boca libre
    if p.z > 1.584 and .0065 < x < .021 and p.y < -.05:
        m *= .55                                                                          # a los lados de la mosca es rala
    m *= S01((p.z - 1.5495) / .009) * S01((-.018 - p.y) / .020) if p.z < 1.566 else 1        # debajo del mentón sí; en el cuello no
    m *= S01((.006 - p.y + .006 * noise.noise(p * 260)) / .016)                           # atrás se desvanece irregular, sin corte recto
    if chin_only:
        m *= S01((.036 - x) / .007 + .5)
    return m


def mask(p, style):
    vol, long, mo, cheek, only = BEARDS[style]
    return max(moustache(p) * mo, 0 if only == 2 else jaw(p, cheek, only))


def shadow(p):
    """Barba afeitada: bigote, mejilla baja, mentón y arriba del cuello, desvanecida; nunca el cuello solo."""
    x = abs(p.x)
    j = jaw(Vector((p.x, p.y, max(p.z, 1.566))), .9) if p.y < .010 else 0
    return max(moustache(p), j * S01((p.z - 1.530) / .035))


# ------------------------------------------------------------------ materiales
def pixels(path, size):
    img = bpy.data.images.load(path)
    if tuple(img.size) != (size, size):
        img.scale(size, size)
    a = np.empty(size * size * 4, np.float32)
    img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    return a.reshape(size, size, 4)


def skin_images(B, mid):
    """Recorta cabeza y cuello, borra defectos y lleva todas las pieles al mismo tono medio; el tono propio lo pone cada cara."""
    out = {}
    for name, path in SKINS.items():
        a = pixels(os.path.join(H.SKINS, path), 4096)[..., :3]
        if name == "aksel":                                       # esa foto trae un ojo golpeado: se copia la mitad sana
            m = int(round(mid * 4096))
            h = min(m, 4096 - m, 1500)
            a[m:m + h, 2560:] = a[m - h:m, 2560:][::-1]
        # lunares y manchas chicas fuera de ojos, nariz y boca: se borran, porque la misma foto sirve a varias personas
        z = a[HEAD[2]:HEAD[3], HEAD[0]:HEAD[1]]
        s = z[:2880, :1512]
        lo = np.median(s.reshape(40, 72, 21, 72, 3).transpose(0, 2, 1, 3, 4).reshape(40, 21, 72 * 72, 3), 2)
        lo = np.kron(lo, np.ones((72, 72, 1)))
        for ax in (0, 1):
            lo = sum(np.roll(lo, k, ax) for k in range(-36, 37, 9)) / 9
        spot = np.clip(((lo - s).max(2, keepdims=True) - .045) / .03, 0, 1) * (lo.mean(2, keepdims=True) > .56)
        for ax in (0, 1):
            spot = np.maximum.reduce([np.roll(spot, k, ax) for k in (-9, -6, -3, 0, 3, 6, 9)])
        yy = np.abs(np.arange(s.shape[0]) + HEAD[2] - mid * 4096)[:, None, None]
        spot = spot * (yy > 236)
        s[:] = s * (1 - spot) + lo * spot
        cheek = a[int(mid * 4096) - 520:int(mid * 4096) + 520, 3560:3760].reshape(-1, 3)
        gain = np.array([.735, .560, .470]) / np.median(cheek, 0)
        for part, c in (("", HEAD), ("_neck", NECK)):
            q = a[c[2]:c[3], c[0]:c[1]]
            grey = q.mean(2, keepdims=True)
            hairy = np.clip((.52 - grey) / .14, 0, 1)
            h_, w_ = q.shape[0] // 20 * 20, q.shape[1] // 20 * 20
            soft = np.kron(q[:h_, :w_].reshape(h_ // 20, 20, w_ // 20, 20, 3).mean((1, 3)), np.ones((20, 20, 1)))
            for ax in (0, 1):
                soft = sum(np.roll(soft, k, ax) for k in range(-12, 13, 3)) / 9
            k = np.clip((.56 - soft.mean(2, keepdims=True)) / .12, 0, 1) * .65
            q = q.copy(); q[:h_, :w_] = q[:h_, :w_] * (1 - k) + soft * k
            grey = q.mean(2, keepdims=True)
            sat = {"ginger": .80, "bronze": .85}.get(name, .95)
            q = (grey + (q * gain / gain.mean() - grey * 1.0) * sat) * gain.mean()
            q = q * (1 - hairy) + hairy * q.mean(2, keepdims=True) * np.array([1.06, 1.0, .95])
            out[name + part] = B.save_image("skin_" + name + part, np.clip(q, 0, 1))
    y, x = np.mgrid[0:1024, 0:1024]
    n = B.field(1024, .0011, .0011, 91)
    out["dots"] = B.save_image("stubble_dots", np.repeat(np.clip((n - .45) / .3, 0, 1)[..., None], 3, 2), True)
    return out


def skin_mat(B, name, img, dots, tone, hair, amount):
    m = B.material(name, "b98568", .50)
    nt = m.node_tree
    new, ln = nt.nodes.new, nt.links.new
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    uv = new("ShaderNodeUVMap"); uv.uv_map = "UVFace"
    tx = new("ShaderNodeTexImage"); tx.image = img
    ln(uv.outputs[0], tx.inputs["Vector"])
    mul = new("ShaderNodeMix"); mul.data_type, mul.blend_type = "RGBA", "MULTIPLY"; mul.inputs[0].default_value = 1
    ln(tx.outputs["Color"], mul.inputs[6]); mul.inputs[7].default_value = (*tone, 1)
    # sombra de barba: puntos de pelo cortado según la zona anatómica
    at = new("ShaderNodeAttribute"); at.attribute_name = "stubble"
    rest = new("ShaderNodeAttribute"); rest.attribute_name = "rest"
    mp = new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (7,) * 3
    dt = new("ShaderNodeTexImage"); dt.image, dt.projection, dt.projection_blend = dots, "BOX", .3
    ln(rest.outputs["Vector"], mp.inputs["Vector"]); ln(mp.outputs["Vector"], dt.inputs["Vector"])
    k = new("ShaderNodeMapRange"); k.inputs["To Min"].default_value, k.inputs["To Max"].default_value = .35 * amount, amount
    ln(dt.outputs["Color"], k.inputs["Value"])
    f = new("ShaderNodeMath"); f.operation = "MULTIPLY"
    ln(at.outputs["Fac"], f.inputs[0]); ln(k.outputs[0], f.inputs[1])
    mix = new("ShaderNodeMix"); mix.data_type = "RGBA"
    c = np.minimum(B.rgb(hair) * .45 + B.rgb("3c3431") * .55, .30)
    ln(f.outputs[0], mix.inputs[0]); ln(mul.outputs[2], mix.inputs[6]); mix.inputs[7].default_value = (*(c ** 2.2), 1)
    ln(mix.outputs[2], bsdf.inputs["Base Color"])
    bp = new("ShaderNodeBump"); bp.inputs["Strength"].default_value, bp.inputs["Distance"].default_value = .30, .0010
    ln(tx.outputs["Color"], bp.inputs["Height"]); ln(bp.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Subsurface Weight"].default_value = .12
    bsdf.inputs["Subsurface Radius"].default_value = (.010, .004, .002)
    return m


def eye_mats(B):
    a = pixels(os.path.join(H.CORE, "eyes", "materials", "brown_eye.png"), 1024)
    c, al = a[..., :3], a[..., 3]
    hi, lo = c.max(2), c.min(2)
    iris = np.clip((hi - lo) / np.maximum(hi, 1e-4) * 3.2 - .9, 0, 1)[..., None] * (c[..., 0:1] < .75)
    lum = c.mean(2, keepdims=True)
    for n, tint in IRIS.items():
        o = c if tint is None else c * (1 - iris) + np.clip((lum * 1.75 + .05) * np.array(tint), 0, 1) * iris
        img = B.save_image("eye_" + n, np.clip(o * .92, 0, 1))
        m = B.material("Mat_Eye_" + n, "d8d0c8", .08)
        nt = m.node_tree
        uv = nt.nodes.new("ShaderNodeUVMap"); uv.uv_map = "UVFace"
        tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = img
        nt.links.new(uv.outputs[0], tx.inputs["Vector"])
        nt.links.new(tx.outputs["Color"], next(q for q in nt.nodes if q.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    return al


def hair_mat(B, name, col):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = B.material(name, col, .60)
    nt = m.node_tree                                                    # cada mechón, un tono
    new, ln = nt.nodes.new, nt.links.new
    uv = new("ShaderNodeUVMap"); uv.uv_map = "UVFace"
    sep = new("ShaderNodeSeparateXYZ"); wn = new("ShaderNodeTexNoise"); wn.noise_dimensions = "1D"; wn.inputs["Scale"].default_value = 60
    mr = new("ShaderNodeMapRange")
    for k, v in zip(("From Min", "From Max", "To Min", "To Max"), (.3, .7, .55, 1.75)):
        mr.inputs[k].default_value = v
    mx = new("ShaderNodeMix"); mx.data_type, mx.blend_type = "RGBA", "MULTIPLY"; mx.inputs[0].default_value = 1
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    mx.inputs[6].default_value = bsdf.inputs["Base Color"].default_value
    ln(uv.outputs[0], sep.inputs[0]); ln(sep.outputs[0], wn.inputs["W"]); ln(wn.outputs[0], mr.inputs["Value"])
    ln(mr.outputs[0], mx.inputs[7]); ln(mx.outputs[2], bsdf.inputs["Base Color"])
    return m


def knit_mats(B):
    """Tejido de punto: canales verticales con puntadas en V. Se ve como tela y no como pintura."""
    y, x = np.mgrid[0:1024, 0:1024] / 1024
    u = (x * 32) % 1
    v = (y * 40 + np.abs(u - .5) * 1.1) % 1
    k = np.sin(np.pi * u) ** .6 * (.45 + .55 * np.sin(np.pi * v) ** .7)
    img = B.save_image("bump_knit", np.repeat(k[..., None], 3, 2), True)
    dirt = bpy.data.images["wear_dirt"]
    for n, c in (("Black", "28282a"), ("Olive", "4d4c36"), ("Coyote", "7c6a4c"), ("Grey", "55585a")):
        base = np.clip(B.rgb(c) * (.42 + .80 * k[..., None]) * (.88 + .24 * B.field(1024, .03, .03, 7)[..., None]), 0, 1)
        m = B.material("Mat_Knit_" + n, c, .96, image=B.save_image("knit_" + n.lower(), base), scale=9, bump=img, wear=dirt, bscale=9)
        bp = next(q for q in m.node_tree.nodes if q.type == "BUMP")
        bp.inputs["Strength"].default_value, bp.inputs["Distance"].default_value = .8, .0018


# ------------------------------------------------------------------ persona
def person(seed):
    """Todo lo que distingue a una persona sale de su número."""
    r = np.random.default_rng(7000 + seed)
    age = float(np.clip(r.beta(1.6, 3.0), .04, .75))
    mods = {}
    for name, ends, amp in PAIRS:
        w = float(np.clip(r.normal(0, .55), -1, 1)) * amp
        end = ends.split()[0 if w < 0 else 1]
        if "*" in name:                                              # un poco distinto de cada lado: nadie es simétrico
            for s in "lr":
                mods[name.replace("*", s) % end] = abs(w) * (1 + r.uniform(-.25, .25))
        else:
            mods[name % end] = abs(w)
    a, b = r.choice(SHAPES, 2, replace=False)
    mods["head/head-" + a], mods["head/head-" + b] = float(r.uniform(.25, .75)), float(r.uniform(0, .3))
    hair = "grey" if age > .55 else str(r.choice(["blond", "light", "brown", "dark", "red"], p=[.2, .27, .28, .2, .05]))
    light = {"blond": 1.05, "red": 1.06, "light": 1.02}.get(hair, .97)
    tone = np.array([1.0, r.uniform(.94, 1.0), r.uniform(.88, .99)]) * light * r.uniform(.84, 1.02)
    p = dict(brown=.12, sky=.38, blue=.18, grey=.20, green=.12) if hair in ("blond", "light", "red", "grey") else dict(brown=.45, sky=.22, blue=.08, grey=.15, green=.10)
    return dict(age=age, muscle=float(r.uniform(.35, .8)), mods=mods, hair=hair, tone=tuple(tone), eyes=str(r.choice(list(p), p=list(p.values()))),
                skin=str(r.choice(["eurasian"] if age > .5 else ["aksel", "bronze", "ginger", "aksel", "bronze"])), brow=int(r.choice([1, 2, 3, 8, 13])),
                shave=float(r.choice([.12, .30, .55, .80])))


def head_shape(who, ref):
    raw = H.shape(who["mods"], who["age"], who["muscle"])
    scale, _ = H.reference(raw)
    mix = ref[0] * .35 + scale * .65                                   # ojos siempre en el mismo lugar: casco, visor y gafas sirven a todos
    w = np.stack([raw[:, 0], -raw[:, 2], raw[:, 1]], 1)
    eye = w[14598:14742].mean(0)
    r0 = (mix, np.array([0, -.066 - eye[1] * mix, 1.684 - eye[2] * mix]))
    co = H.to_world(raw, r0)
    top = co[:13380, 2].max()                                          # y la coronilla nunca atraviesa el casco
    if top > 1.803:
        k = np.clip((co[:, 2] - 1.70) / (top - 1.70), 0, 1)
        co[:, 2] -= k ** 1.5 * (top - 1.803)
    d = co[:, :2] - np.array([0, .018])                                # la base del cuello entra en el cuello de la chaqueta
    rad = np.hypot(d[:, 0], d[:, 1]) + 1e-9
    t = np.clip((1.585 - co[:, 2]) / .030, 0, 1) * (rad < .16) * (co[:, 2] > 1.40)
    want = np.minimum(rad, .0655)
    co[:, :2] = np.array([0, .018]) + d * ((rad * (1 - t) + want * t) / rad)[:, None]
    return raw, r0, co


def apply(B, ob, kind, **kw):
    B.activate(ob)
    m = ob.modifiers.new("x", kind)
    for k, v in kw.items():
        setattr(m, k, v)
    bpy.ops.object.modifier_apply(modifier="x")


def make_beard(B, name, vs, ns, fs, style, hair, seed):
    """Barba con cuerpo: un volumen que crece desde la piel (cero en los bordes) y mechones que nacen de él."""
    vol, long, _, _, _ = BEARDS[style]
    neutral = [Vector(q) for q in ns]
    m = [mask(q, style) for q in neutral]
    tmp = bpy.data.meshes.new("t"); tmp.from_pydata(vs, [], fs); tmp.update()
    normal = [v.normal.copy() for v in tmp.vertices]
    ring = [[] for _ in vs]
    for a, b in ((e.vertices[0], e.vertices[1]) for e in tmp.edges):
        ring[a].append(b); ring[b].append(a)
    for _ in range(5):                                                 # normales suaves: el volumen no copia labios ni arrugas
        normal = [(normal[i] + sum((normal[j] for j in ring[i]), Vector())).normalized() if ring[i] else normal[i] for i in range(len(vs))]
    h = [0.] * len(vs)
    for i, q in enumerate(neutral):
        if m[i] > .02:
            chin = S01((1.606 - q.z) / .030) * S01((.050 - abs(q.x)) / .030)
            top = moustache(q)
            size = vol * (.50 + .30 * S01((1.625 - q.z) / .03) + .75 * chin) if top < .4 or q.z < 1.610 else min(vol * .5, .0036)
            h[i] = size * m[i] ** .65 * (1 - .55 * S01((q.z - 1.612) / .03) * S01((abs(q.x) - .040) / .02))
    for _ in range(3):
        h = [(h[i] + sum(h[j] for j in ring[i]) / max(1, len(ring[i]))) / 2 if m[i] > .02 else 0. for i in range(len(vs))]
    out = []
    for i, p in enumerate(vs):
        q = neutral[i]
        chin = S01((1.590 - q.z) / .022) * S01((.045 - abs(q.x)) / .025)
        d = (normal[i] + Vector((0, -.25 * chin, -.9 * chin))).normalized()
        clump = 1 + .16 * noise.noise(Vector((q.x * 190, q.y * 190, q.z * 45))) + .10 * noise.noise(Vector((q.x * 420, q.y * 420, q.z * 90)))
        out.append(p + d * (h[i] * clump - (.0012 if h[i] < .0010 else 0)))
    use = [f for f in fs if max(m[i] for i in f) > .10]
    idx = sorted({i for f in use for i in f}); back = {o: n for n, o in enumerate(idx)}
    me = bpy.data.meshes.new(name + "_core")
    me.from_pydata([out[i] for i in idx], [], [tuple(back[i] for i in f) for f in use]); me.update()
    core = bpy.data.objects.new(name + "_core", me)
    lay = me.uv_layers.new(name="UVFace")
    for l in me.loops:
        q = neutral[idx[l.vertex_index]]
        lay.data[l.index].uv = (math.atan2(q.x, -q.y) * 2.3, q.z * 4)
    core.data.shade_smooth()
    nn = [neutral[i] for i in idx]
    mm = [m[i] for i in idx]

    def direction(q):
        if moustache(q) > .25 and q.z > 1.609:
            return Vector((math.copysign(1.0, q.x) * min(1., abs(q.x) / .008), -.05, -.75))
        return Vector((-q.x * 2.0, -.22 - .3 * S01((1.59 - q.z) / .02), -1))

    def length(q):
        if moustache(q) > .25 and q.z > 1.609:
            return min(long, .0088) * (.75 + .45 * S01((abs(q.x) - .010) / .015))
        return long * (.42 + .68 * S01((1.606 - q.z) / .03) * S01((.055 - abs(q.x)) / .03))
    count = int({"short": 6500, "full": 9000, "long": 9500, "goatee": 4200, "moustache": 2600}[style])
    o = H.strands(name, core, mm, length, direction, count, width=.00085, lift=.30 if style != "short" else .22, seed=seed, clump=.13, curl=.24, coords=nn)
    o.data.uv_layers[0].name = "UVFace"
    mat = hair_mat(B, "Mat_Hair_" + hair, HAIR[hair])
    o.data.materials.append(mat); core.data.materials.append(mat)
    for q in (o, core):
        bpy.context.scene.collection.objects.link(q)
    B.activate(o, core)
    bpy.ops.object.join()
    bpy.context.scene.collection.objects.unlink(o)
    return o


def make_cover(B, name, tree, kind, mat, seed):
    """Prenda sobre la cara: la tela va tirante de la nariz a los pómulos y cae floja bajo el mentón, en vez de copiar la piel."""
    rng = np.random.default_rng(seed)
    N, top = 168, {"half": 1.6640, "full": 1.796, "shemagh": 1.796}[kind]
    zs = np.arange(1.502, top + .0001, .0030)
    ang = np.arange(N) * 2 * np.pi / N                                  # 0 = frente
    dirs = np.stack([np.sin(ang), -np.cos(ang)], 1)
    cy = .012
    r = np.zeros((len(zs), N))
    for j, z in enumerate(zs):
        for i in range(N):
            d = Vector((dirs[i, 0], dirs[i, 1], 0))
            hit = tree.ray_cast(Vector((0, cy, z)) + d * .25, -d, .25)[0]
            r[j, i] = (hit - Vector((0, cy, z))).length if hit is not None else 0
        if (r[j] == 0).any():
            r[j][r[j] == 0] = np.median(r[j][r[j] > 0]) if (r[j] > 0).any() else (r[j - 1] if j else .06)
    skin = r.copy()
    # puentea huecos: envolvente convexa de cada rebanada
    hull = np.zeros_like(r)
    cosd = np.cos(ang[None, :] - ang[:, None])
    for j in range(len(zs)):
        pts = r[j][:, None] * dirs
        sup = (pts @ dirs.T).max(0)                                     # función soporte
        hull[j] = np.min(np.where(cosd > .05, sup[None, :] / np.maximum(cosd, .05), 9), 1)
    k = {"half": .70, "full": .62, "shemagh": .85}[kind]
    r = r * (1 - k) + hull * k
    for j in range(len(zs) - 2, -1, -1):                                 # bajo el mentón cae en diagonal
        r[j] = np.maximum(r[j], r[j + 1] - .0030 * 1.15)

    def blur(a, s, ax):
        q = np.arange(-int(3 * s), int(3 * s) + 1); w = np.exp(-(q / s) ** 2 / 2); w /= w.sum()
        if ax == 0:
            pad = np.pad(a, ((len(q) // 2,) * 2, (0, 0)), "edge")
            return sum(w[i] * pad[i:i + a.shape[0]] for i in range(len(q)))
        return sum(w[i] * np.roll(a, int(q[i]), 1) for i in range(len(q)))
    r = blur(blur(r, 2.2, 0), 1.6, 1)
    thick = {"half": .0026, "full": .0024, "shemagh": .0045}[kind]
    near = np.maximum(np.maximum(np.roll(skin, 1, 1), np.roll(skin, -1, 1)), skin)            # la punta de la nariz cae entre dos columnas
    pad = np.pad(near, ((1, 1), (0, 0)), "edge")
    near = np.maximum(np.maximum(pad[:-2], pad[2:]), near)                # y también entre dos filas (debajo de la nariz)
    r = np.maximum(r, near + .0014) + thick
    limit = .0705 + .9 * np.clip(zs - 1.543, 0, 1)                       # abajo entra en el cuello de la chaqueta
    r = np.minimum(r, np.maximum(limit[:, None], .0705))
    size = {"half": .0030, "full": .0026, "shemagh": .0050}[kind]
    off = rng.uniform(0, 50)
    verts = []
    for j, z in enumerate(zs):
        for i in range(N):
            a = ang[i]
            low = S01((1.612 - z) / .045)
            q = Vector((math.sin(a) * 1.6 + off, math.cos(a) * 1.6, z * 46 + 1.8 * noise.noise(Vector((math.sin(a) * 1.5, math.cos(a) * 1.5 + off, z * 15)))))
            fold = 1 - 2 * abs(noise.noise(q))
            side = S01((abs(math.sin(a)) - .25) / .4) * (1 if math.cos(a) > 0 else .4)                       # tirones de la nariz a la oreja
            pull = 1 - 2 * abs(noise.noise(Vector((off, a * 1.2, z * 95 - abs(math.sin(a)) * 2.2))))
            g = size * low * fold + size * .38 * side * (1 - low) * pull
            zz = z
            if kind == "half":                                           # borde de arriba: alto en la nariz, bajo en la nuca
                f = (z - zs[0]) / (top - zs[0])
                edge = top - .012 * S01((abs((a + np.pi) % (2 * np.pi) - np.pi) - .25) / .5) - .034 * S01((abs((a + np.pi) % (2 * np.pi) - np.pi) - 1.2) / 1.3)
                zz = zs[0] + f * (edge - zs[0])
                rr = float(np.interp(zz, zs, r[:, i])) + (.0013 if f > .965 else 0)
            else:
                rr = r[j, i]
            g = max(g, -.0004 if z > 1.60 else -.0010)                    # el pliegue hacia adentro nunca llega a la piel
            verts.append(Vector((math.sin(a) * (rr + g), cy - math.cos(a) * (rr + g), zz)))
    faces = [(j * N + i, j * N + (i + 1) % N, (j + 1) * N + (i + 1) % N, (j + 1) * N + i) for j in range(len(zs) - 1) for i in range(N)]
    hems = []
    if kind == "half":
        hems.append([verts[(len(zs) - 1) * N + i] for i in range(N)])
    else:
        ex, ez, ec = .0560, .0185, 1.6865
        ell = lambda p: ((abs(p.x) / ex) ** 3.2 + (abs(p.z - ec) / ez) ** 3.2) ** (1 / 3.2)
        hole = lambda p: p.y < -.02 and ell(p) < 1
        full = BVHTree.FromPolygons(verts, faces)
        faces = [f for f in faces if not any(hole(verts[i]) for i in f)]
        count = {}
        for f in faces:
            for a, b in zip(f, f[1:] + f[:1]):
                count[(min(a, b), max(a, b))] = count.get((min(a, b), max(a, b)), 0) + 1
        nxt = {}
        for (a, b), c in count.items():
            if c == 1 and verts[a].y < -.02 and 1.64 < verts[a].z < 1.73:
                nxt.setdefault(a, []).append(b); nxt.setdefault(b, []).append(a)
        loop, prev = [next(iter(nxt))], None
        while True:                                                      # borde de la abertura, en orden
            c = [q for q in nxt[loop[-1]] if q != prev]
            prev = loop[-1]
            if not c or c[0] == loop[0]:
                break
            loop.append(c[0])
        for i in loop:                                                   # se apoya en una curva limpia, no en los cuadritos de la malla
            p = verts[i]
            e = ell(p)
            x, z = p.x / e, ec + (p.z - ec) / e
            h = full.ray_cast(Vector((x, -.3, z)), Vector((0, 1, 0)))[0]
            verts[i] = Vector((x, h.y if h is not None else p.y, z))
        hems.append([verts[i] for i in loop])
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.shade_smooth()
    apply(B, ob, "SOLIDIFY", thickness=.0018, offset=-1)
    parts = []
    for loop in hems:                                                    # dobladillo cosido alrededor de la abertura
        c = loop[0::2]
        c = [(c[i - 1] + c[i] * 2 + c[(i + 1) % len(c)]) / 4 for i in range(len(c))]
        v, f = B.tube([(p, .0021, .0021) for p in c + [c[0], c[1]]], 8, 2, Vector((0, .3, 1)) if kind == "half" else Vector((0, -1, 0)))
        parts.append((v, f[:-2]))
    hem = B.to_object(name + "_hem", parts)
    hem.data.shade_smooth()
    for q in (ob, hem):
        q.data.materials.append(bpy.data.materials[mat])
    B.activate(ob, hem)
    bpy.ops.object.join()
    bpy.context.scene.collection.objects.unlink(ob)
    return ob


# ------------------------------------------------------------------ reparto: quién es quién
def cast():
    """(semilla, barba, prenda, tela, extras) de cada grupo. El juego elige cualquiera del grupo para cada soldado."""
    C, B_, O, G = "Mat_Knit_Coyote", "Mat_Knit_Black", "Mat_Knit_Olive", "Mat_Knit_Grey"
    return {
        "blue_regular": [(1, None, None, None), (2, None, "half", C), (3, "short", None, None), (4, None, "half", "Mat_MM14"), (5, "moustache", None, None), (6, None, None, None), (7, None, "full", C), (8, None, "half", B_)],
        "red_regular": [(11, None, None, None), (12, None, "half", O), (13, None, None, None), (14, None, "half", "Mat_EMR"), (15, "short", None, None), (16, None, "full", B_), (17, None, None, None), (18, None, "half", B_)],
        "blue_sof": [(21, "full", None, None), (22, "long", None, None), (23, "full", None, None), (24, "short", None, None), (25, "goatee", None, None), (26, None, "half", C)],
        "red_sof": [(31, None, "full", B_), (32, None, "shemagh", "Mat_Shemagh"), (33, None, "full", O), (34, None, "full", G), (35, None, "full", C), (36, "full", None, None)],
    }


FIX = {  # rasgos fijados a mano para los protagonistas de la lámina
    21: dict(hair="light", eyes="sky", age=.32), 22: dict(hair="dark", eyes="brown", age=.35), 23: dict(hair="grey", eyes="sky", age=.62), 24: dict(hair="brown", eyes="green"),
    1: dict(eyes="sky"), 3: dict(hair="light", eyes="blue"), 11: dict(eyes="sky"), 31: dict(eyes="sky"), 34: dict(eyes="sky")}


def build(B, in_neck):
    ref = H.reference(H.shape({}, .3, .6))
    neutral_who = dict(mods={}, age=.25, muscle=.55)
    _, _, neutral = head_shape(neutral_who, ref)
    _, uv, faces, fuv, group = H.read_obj(os.path.join(H.CORE, "3dobjs", "base.obj"))
    mid = [uv[t][1] for k in range(len(faces)) if group[k] == "body" for i, t in zip(faces[k], fuv[k]) if abs(neutral[i][0]) < .0004 and neutral[i][1] < -.085 and neutral[i][2] > 1.56 and uv[t][0] > .63]
    img = skin_images(B, float(np.median(mid)))
    alpha = eye_mats(B)
    knit_mats(B)
    pools = {}
    for pool, people in cast().items():
        pools[pool] = []
        for seed, beard, cover, cloth in people:
            who = person(seed); who.update(FIX.get(seed, {}))
            if who["age"] > .5:
                who["skin"] = "eurasian"
            tag = "%02d" % seed
            raw, r0, co = head_shape(who, ref)
            ncen = {}
            o = H.body_part("face_" + tag, co, lambda x, y, z: z > 1.485 and (z > 1.560 or math.hypot(x, y - .020) < (.086 if z > 1.530 else .070)))
            src = list(o["src"]); del o["src"]
            me = o.data
            at = me.attributes.new("neutral", "FLOAT_VECTOR", "POINT")
            at.data.foreach_set("vector", neutral[src].astype(np.float32).ravel())
            lay = me.uv_layers["UVMap"]; lay.name = "UVFace"
            for f in me.polygons:
                f.material_index = 1 if min(lay.data[i].uv.x for i in f.loop_indices) * 4096 < 2560 else 0
                x0, x1, y0, y1 = NECK if f.material_index else HEAD
                for i in f.loop_indices:
                    q = lay.data[i]
                    q.uv = ((q.uv.x * 4096 - x0) / (x1 - x0), (q.uv.y * 4096 - y0) / (y1 - y0))
            shave = .85 if beard else who["shave"]
            for part in ("", "_neck"):
                me.materials.append(skin_mat(B, "Mat_Skin_%s%s" % (tag, part), img[who["skin"] + part], img["dots"], who["tone"], HAIR[who["hair"]], shave))
            bpy.context.scene.collection.objects.link(o)
            apply(B, o, "SUBSURF", levels=1)
            me = o.data
            nn = np.empty(len(me.vertices) * 3, np.float32); me.attributes["neutral"].data.foreach_get("vector", nn); nn = nn.reshape(-1, 3)
            st = me.attributes.new("stubble", "FLOAT", "POINT")
            st.data.foreach_set("value", np.array([shadow(Vector(q)) if not beard else max(mask(Vector(q), beard), shadow(Vector(q)) * .45) for q in nn], np.float32))
            me.attributes.remove(me.attributes["neutral"])
            vs, fs = [v.co.copy() for v in me.vertices], [tuple(f.vertices) for f in me.polygons]
            e = H.clothes(os.path.join(H.CORE, "eyes", "high-poly"), raw, r0, "eye_" + tag)
            bm = bmesh.new(); bm.from_mesh(e.data)
            ly = bm.loops.layers.uv.active
            at_uv = lambda f, k: min(1023, int(sum(l[ly].uv[k] for l in f.loops) / len(f.loops) * 1024))
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if alpha[at_uv(f, 1), at_uv(f, 0)] < .9], context="FACES")     # la córnea tapaba el iris
            bm.to_mesh(e.data); bm.free()
            b = H.clothes(os.path.join(H.MH, "eyebrows01", "eyebrows", "mindfront_eyebrows_%02d" % who["brow"]), raw, r0, "brow_" + tag)
            e.data.materials.append(bpy.data.materials["Mat_Eye_" + who["eyes"]])
            b.data.materials.append(hair_mat(B, "Mat_Hair_" + who["hair"], HAIR[who["hair"]]))
            for q in (e, b):
                q.data.uv_layers[0].name = "UVFace"
                bpy.context.scene.collection.objects.link(q)
            B.activate(o, e, b)
            bpy.ops.object.join()
            bpy.context.scene.collection.objects.unlink(o)
            in_neck(o)
            extra = []
            if beard:
                in_neck(make_beard(B, "beard_" + tag, vs, nn.tolist(), fs, beard, who["hair"], seed)); extra.append("beard_" + tag)
            if cover:
                in_neck(make_cover(B, "cover_" + tag, BVHTree.FromPolygons(vs, fs), cover, cloth, seed)); extra.append("cover_" + tag)
            pools[pool].append(dict(seed=seed, parts=["face_" + tag] + extra, hair=who["hair"], eyes=who["eyes"], beard=beard, cover=cover))
    return pools
