"""Cuerpo base de los soldados nuevos (JUG-340, rehecho con más realismo en JUG-342).

Esqueleto, ropa simulada, botas, manos anatómicas con guantes, sockets y materiales. No lee nada de los soldados anteriores.
Antes hay que simular la ropa (una vez, o si cambia su forma), en paralelo:
  blender -b --factory-startup --python tools/soldiers/00_simulate_uniforms.py -- jacket   (y otra vez con pants)
  blender --background --factory-startup --python-exit-code 1 --python tools/soldiers/01_build_base_soldier_and_rig.py
Escribe assets/characters/soldiers_v2/source/soldier_base.blend y sus texturas.
Convenciones: 1,80 m, origen entre los pies, frente -Y, izquierda del soldado +X.
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import garment as G  # noqa: E402
import human as H  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "characters", "soldiers_v2", "source")
TEX = os.path.join(OUT, "textures")
os.makedirs(TEX, exist_ok=True)
RNG = np.random.default_rng(340)

COLLECTIONS = ["00_RIG_BASE", "01_BODY_VARIANTS", "02_GEAR_MODULAR", "03_HEAD_GEAR", "04_ID_TAPE", "05_WEAPONS"]

# ------------------------------------------------------------------ esqueleto
J = {
    "pelvis": (0, .005, .955), "spine_01": (0, .008, 1.06), "spine_02": (0, .010, 1.18), "chest": (0, .010, 1.30),
    "neck": (0, .022, 1.495), "head": (0, .008, 1.585), "head_end": (0, .008, 1.80),
    "clavicle": (.028, .000, 1.445), "upperarm": (.180, .012, 1.448), "forearm": (.372, .022, 1.246),
    "hand": (.548, -.008, 1.062), "hand_end": (.612, -.020, .992),
    "thigh": (.094, .005, .925), "shin": (.106, -.010, .505), "foot": (.114, .026, .095),
    "toe": (.120, -.105, .028), "toe_end": (.124, -.185, .026),
}
BONES = [  # nombre, cabeza, cola, padre
    ("root", (0, 0, 0), (0, .15, 0), None),
    ("pelvis", "pelvis", "spine_01", "root"), ("spine_01", "spine_01", "spine_02", "pelvis"),
    ("spine_02", "spine_02", "chest", "spine_01"), ("chest", "chest", "neck", "spine_02"),
    ("neck", "neck", "head", "chest"), ("head", "head", "head_end", "neck"),
    ("clavicle", "clavicle", "upperarm", "chest"), ("upperarm", "upperarm", "forearm", "clavicle"),
    ("forearm", "forearm", "hand", "upperarm"), ("hand", "hand", "hand_end", "forearm"),
    ("thigh", "thigh", "shin", "pelvis"), ("shin", "shin", "foot", "thigh"),
    ("foot", "foot", "toe", "shin"), ("toe", "toe", "toe_end", "foot"),
    # mochila suelta (JUG-344): los mueve game/units/pack_sway.gd, ningún clip los toca
    ("pack", (0, .190, 1.440), (0, .190, 1.270), "chest"), ("pack_low", (0, .190, 1.270), (0, .190, 1.090), "pack"),
]
PAIRED = {"clavicle", "upperarm", "forearm", "hand", "thigh", "shin", "foot", "toe"}


def V(p, side=1):
    p = J[p] if isinstance(p, str) else p
    return Vector((p[0] * side, p[1], p[2]))


def collection(name):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link(obj, col):
    bpy.data.collections[col].objects.link(obj)
    return obj


def activate(*objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def build_rig():
    arm = bpy.data.armatures.new("Armature_Soldier")
    rig = link(bpy.data.objects.new("Armature_Soldier", arm), "00_RIG_BASE")
    activate(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent in BONES:
        for side, suffix in ([(1, "_L"), (-1, "_R")] if name in PAIRED else [(1, "")]):
            b = arm.edit_bones.new(name + suffix)
            b.head, b.tail = V(head, side), V(tail, side)
            # Eje Z del hueso hacia delante en tronco y brazos y arriba en pies: codo y rodilla doblan en X.
            b.align_roll(Vector((0, 0, 1)) if name in ("foot", "toe", "root") else Vector((0, -1, 0)))
            if parent:
                b.parent = arm.edit_bones[parent + (suffix if parent in PAIRED else "")]
                b.use_connect = (b.head - b.parent.tail).length < 1e-5
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.bones["root"].use_deform = False
    rig.show_in_front = True
    return rig


def build_sockets(rig):
    """Cada socket: hueso, posición y ejes en el mundo. -Y del socket = cañón o frente; Z = arriba."""
    fr, fl = (V("hand_end", -1) - V("hand", -1)).normalized(), (V("hand_end") - V("hand")).normalized()
    palm_r = V("hand", -1) + fr * .085 + Vector((.018, -.012, -.012))
    palm_l = V("hand") + fl * .085 + Vector((-.018, -.012, -.012))
    down = Matrix.Rotation(math.radians(90), 4, "X")
    spec = [
        ("socket_hand_R", "hand_R", palm_r, Matrix.Identity(4)),
        ("socket_hand_L", "hand_L", palm_l, Matrix.Identity(4)),
        ("socket_back", "chest", Vector((0, .185, 1.32)), down),
        ("socket_nvg", "head", Vector((0, -.110, 1.766)), Matrix.Identity(4)),
        ("socket_gopro", "head", Vector((.112, -.015, 1.745)), Matrix.Identity(4)),
    ]
    bpy.context.view_layer.update()
    for name, bone, pos, rot in spec:
        e = link(bpy.data.objects.new(name, None), "00_RIG_BASE")
        e.empty_display_type, e.empty_display_size = "ARROWS", .05
        e.parent, e.parent_type, e.parent_bone = rig, "BONE", bone
        bpy.context.view_layer.update()
        e.matrix_world = Matrix.Translation(pos) @ rot
    bpy.context.view_layer.update()


# ------------------------------------------------------------------ texturas propias
def field(size, sx, sy, seed):
    """Ruido suave que se repite sin costura: ruido blanco filtrado en frecuencia. sx, sy en fracción de la baldosa."""
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(size) * size
    k = np.exp(-2 * (np.pi ** 2) * ((f[None, :] * sx) ** 2 + (f[:, None] * sy) ** 2))
    n = np.fft.ifft2(np.fft.fft2(r.standard_normal((size, size))) * k).real
    return (np.argsort(np.argsort(n, axis=None)).reshape(size, size) + .5) / size ** 2  # 0..1 uniforme


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def save_image(name, arr, data=False):
    h, w = arr.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False, is_data=data)
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = np.clip(arr, 0, 1)
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(TEX, name + ".png")
    img.file_format = "PNG"
    img.save()
    return img


def weave(size=1024):
    y, x = np.mgrid[0:size, 0:size] / size
    w = .5 + .25 * np.sin(2 * np.pi * x * 256) + .25 * np.sin(2 * np.pi * (y * 256 + x * 128))
    return w


def digital(base, layers, cells, seed):
    """Camuflaje de cuadros. layers: color, proporción, tamaño de mancha (x, y), desorden del borde."""
    img = np.empty((cells, cells, 3))
    img[:] = rgb(base)
    for i, (color, share, sx, sy, jitter) in enumerate(layers):
        f = field(cells, sx, sy, seed + i * 7) + jitter * (field(cells, .6 / cells, .6 / cells, seed + i * 7 + 3) - .5)
        img[f > np.quantile(f, 1 - share)] = rgb(color)
    return np.kron(img, np.ones((1024 // cells, 1024 // cells, 1)))


def organic(base, layers, seed, soft):
    img = np.empty((1024, 1024, 3))
    img[:] = rgb(base)
    for i, (color, share, sx, sy) in enumerate(layers):
        f = .86 * field(1024, sx, sy, seed + i * 5) + .14 * field(1024, .006, .004, seed + i * 5 + 2)
        a = np.clip((f - np.quantile(f, 1 - share)) / soft + .5, 0, 1)[..., None]
        img = img * (1 - a) + rgb(color) * a
    return img


def cloth(img, wear=.10, seed=9):
    """Hilo del tejido y desgaste desparejo, para que no parezca plástico."""
    n = field(1024, .05, .05, seed)[..., None] - .5
    return np.clip(img * (1 + wear * n) * (.94 + .12 * weave()[..., None]), 0, 1)


def build_images():
    solid = lambda h, s: cloth(np.ones((1024, 1024, 1)) * rgb(h), .16, s)
    return {
        "camo_mm14": save_image("camo_mm14", cloth(digital("8f8565", [
            ("736c49", .40, .035, .045, .5), ("aa9d76", .24, .030, .035, .6), ("4c4731", .18, .030, .040, .5)], 128, 11))),
        "camo_emr": save_image("camo_emr", cloth(digital("4d5637", [
            ("39432a", .42, .030, .040, .6), ("74764b", .15, .018, .022, .8), ("2b2d20", .16, .024, .034, .6)], 256, 31))),
        "camo_multicam": save_image("camo_multicam", cloth(organic("8d8261", [
            ("6f7650", .42, .085, .050), ("a99c79", .22, .070, .030), ("5a4a35", .13, .045, .016), ("4b5437", .13, .050, .018),
            ("c3b897", .05, .028, .009)], 51, .10))),
        "camo_atacs": save_image("camo_atacs", cloth(organic("66704c", [
            ("4b5639", .42, .040, .040), ("8b8d66", .22, .022, .022), ("37402b", .18, .022, .024)], 71, .16))),
        "cloth_gorka_khaki": save_image("cloth_gorka_khaki", solid("94805a", 3)),
        "cloth_gorka_dark": save_image("cloth_gorka_dark", solid("474d34", 4)),
        "cloth_softshell": save_image("cloth_softshell", solid("4f5539", 5)),
        "cloth_fleece": save_image("cloth_fleece", solid("1d1d1f", 6)),
    }


# ------------------------------------------------------------------ materiales
def material(name, color, rough, metal=0.0, image=None, scale=1.6, ao=None, bump=None, wear=None, bscale=None):
    """Tela o plástico con relieve fino propio (bump) y suciedad en los huecos (ao). Todo se hornea a un atlas al exportar."""
    m = bpy.data.materials.new(name)
    m.use_fake_user = True
    nt = m.node_tree
    new, ln = nt.nodes.new, nt.links.new
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    c = rgb(color)
    lin = [(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4) for x in c]
    bsdf.inputs["Base Color"].default_value = (*lin, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    m.diffuse_color = (*lin, 1)

    def boxed(img, sc):   # proyección en caja desde la posición de reposo: sin costuras visibles y sirve para cualquier pieza
        at = new("ShaderNodeAttribute"); at.attribute_name = "rest"
        mp = new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (sc,) * 3
        tx = new("ShaderNodeTexImage"); tx.image, tx.projection, tx.projection_blend = img, "BOX", .15
        ln(at.outputs["Vector"], mp.inputs["Vector"]); ln(mp.outputs["Vector"], tx.inputs["Vector"])
        return tx
    out = None
    if image:
        tx = boxed(image, scale); tx.name = "Cloth"; out = tx.outputs["Color"]

    def times(val, lo, hi=1.0):
        nonlocal out
        mr = new("ShaderNodeMapRange"); mr.inputs["To Min"].default_value, mr.inputs["To Max"].default_value = lo, hi
        ln(val, mr.inputs["Value"])
        mx = new("ShaderNodeMix"); mx.data_type, mx.blend_type = "RGBA", "MULTIPLY"; mx.inputs[0].default_value = 1
        if out:
            ln(out, mx.inputs[6])
        else:
            mx.inputs[6].default_value = (*lin, 1)
        ln(mr.outputs[0], mx.inputs[7]); out = mx.outputs[2]
    if wear:
        times(boxed(wear, 3.0).outputs["Color"], .74, 1.22)
    if ao:
        uv = new("ShaderNodeUVMap"); uv.uv_map = "UVMap"
        tx = new("ShaderNodeTexImage"); tx.image = ao; ln(uv.outputs[0], tx.inputs["Vector"])
        times(tx.outputs["Color"], .22, 1.0)
    if out:
        ln(out, bsdf.inputs["Base Color"])
    if bump:
        tx = boxed(bump, bscale or 9.0)
        bp = new("ShaderNodeBump"); bp.inputs["Strength"].default_value = .35; bp.inputs["Distance"].default_value = .0012
        ln(tx.outputs["Color"], bp.inputs["Height"]); ln(bp.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def build_materials(img, ao):
    y, x = np.mgrid[0:1024, 0:1024] / 1024
    rip = weave() * .5 + .5 * np.maximum(np.cos(2 * np.pi * x * 24) ** 24, np.cos(2 * np.pi * y * 24) ** 24)   # ripstop: cuadrícula de hilo grueso
    grain = field(1024, .004, .004, 77) * .7 + field(1024, .0015, .0015, 78) * .3                          # cuero y nailon rugoso
    rip, grain = save_image("bump_ripstop", np.repeat(rip[..., None], 3, 2), True), save_image("bump_grain", np.repeat(grain[..., None], 3, 2), True)
    cord = save_image("bump_cordura", np.repeat((.5 + .25 * np.sin(2 * np.pi * x * 128) * np.sin(2 * np.pi * y * 128) + .25 * field(1024, .003, .003, 79))[..., None], 3, 2), True)
    dirt = save_image("wear_dirt", np.repeat((field(1024, .06, .06, 80) * .55 + field(1024, .012, .012, 81) * .3 + field(1024, .003, .003, 82) * .15)[..., None], 3, 2), True)
    camo = {"Mat_MM14": ("8f8565", "camo_mm14"), "Mat_EMR": ("55653c", "camo_emr"),
            "Mat_Multicam": ("8d8261", "camo_multicam"), "Mat_ATACS_FG": ("66704c", "camo_atacs"),
            "Mat_Gorka_Khaki": ("94805a", "cloth_gorka_khaki"), "Mat_Gorka_Dark": ("474d34", "cloth_gorka_dark"),
            "Mat_Softshell_Olive": ("4f5539", "cloth_softshell"), "Mat_Fleece_Black": ("1d1d1f", "cloth_fleece")}
    for name, (c, i) in camo.items():
        material(name, c, .86, image=img[i], bump=cord, wear=dirt, bscale=11)
        material(name + "_Body", c, .90, image=img[i], ao=ao, bump=rip, wear=dirt, bscale=7)
    for name, c, r in [("Mat_Boots_Tan", "8a7049", .72), ("Mat_Boots_Dark", "2b2723", .55), ("Mat_Gloves_Tan", "7d6c4b", .84), ("Mat_Gloves_Dark", "3a3c31", .84),
                       ("Mat_Gloves_Palm", "4a3f2c", .62), ("Mat_Gloves_Palm_Dark", "1f1f1c", .62), ("Mat_Boots_Tan_Fabric", "7b6a49", .90), ("Mat_Boots_Dark_Fabric", "23221f", .90)]:
        material(name, c, r, ao=ao, bump=grain if "Fabric" not in name else cord, wear=dirt, bscale=6)
    material("Mat_Gloves_Hard", "5e5138", .50, wear=dirt); material("Mat_Gloves_Hard_Dark", "1b1b1a", .45, wear=dirt)
    material("Mat_Gloves_Nitrile", "4f7fa0", .38, ao=ao)
    material("Mat_Sole", "24211d", .88, ao=ao, wear=dirt); material("Mat_Metal_Eyelet", "4a4338", .45, .8)
    material("Mat_Lace_Tan", "6d5c3e", .92); material("Mat_Lace_Dark", "161513", .92)
    for name, c in [("Mat_Tape_Blue", "1f5fc4"), ("Mat_Tape_Yellow", "e8c81e"), ("Mat_Tape_Green", "3fae3a"),
                    ("Mat_Tape_White", "e4e4de"), ("Mat_Tape_Red", "c0231f")]:
        material(name, c, .50, wear=dirt)
    material("Mat_Weapon_Metal", "2a2b2d", .40, .85, bump=grain)
    material("Mat_Weapon_Polymer", "1d1e1f", .58, bump=grain, wear=dirt)
    material("Mat_Weapon_Wood", "7a3f1d", .55)
    material("Mat_Weapon_FDE", "8a7350", .62)
    material("Mat_Glasses_Dark", "0b0c0e", .06)
    material("Mat_Lens", "14201c", .04, .3)
    glass = material("Mat_Glasses_Clear", "d8dcdc", .05)
    next(n for n in glass.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Alpha"].default_value = .18


# ------------------------------------------------------------------ mallas
def loft(rings, seg=36):
    """rings: centro, eje u, eje v, rx, ry, exponente. ry puede ser (hacia -v, hacia +v). Cierra los extremos."""
    vs, fs = [], []
    for c, u, v, rx, ry, n in rings:
        rn, rp = ry if isinstance(ry, tuple) else (ry, ry)
        for i in range(seg):
            a = 2 * math.pi * i / seg
            ca, sa = math.cos(a), math.sin(a)
            x = math.copysign(abs(ca) ** (2 / n), ca) * rx
            y = math.copysign(abs(sa) ** (2 / n), sa) * (rp if sa > 0 else rn)
            vs.append(Vector(c) + Vector(u) * x + Vector(v) * y)
    for r in range(len(rings) - 1):
        for i in range(seg):
            a, b = r * seg + i, r * seg + (i + 1) % seg
            fs.append((a, b, b + seg, a + seg))
    fs.append(tuple(reversed(range(seg))))
    fs.append(tuple(range((len(rings) - 1) * seg, len(rings) * seg)))
    return vs, fs


def tube(points, seg=20, n=2.2, side=Vector((0, -1, 0))):
    """Tubo por puntos (posición, radio a lo ancho, radio delante/detrás)."""
    rings = []
    P = [Vector(p[0]) for p in points]
    for i, (_, ru, rv) in enumerate(points):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        u = d.cross(side).normalized()
        rings.append((P[i], u, u.cross(d).normalized(), ru, rv, n))
    return loft(rings, seg)


def box(center, size, rot=Matrix.Identity(3)):
    c, s = Vector(center), Vector(size) / 2
    vs = [c + rot @ Vector((x * s.x, y * s.y, z * s.z)) for z in (-1, 1) for y in (-1, 1) for x in (-1, 1)]
    return vs, [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]


def outward(part):
    """Caras hacia fuera: por volumen con signo. Los parches cosidos ya vienen orientados."""
    if isinstance(part, G.Patch):
        return part
    v, f = part
    c = sum((Vector(p) for p in v), Vector()) / len(v)
    vol = sum((Vector(v[q[0]]) - c).dot((Vector(v[q[i]]) - c).cross(Vector(v[q[i + 1]]) - c)) for q in f for i in range(1, len(q) - 1))
    return (v, [tuple(reversed(q)) for q in f]) if vol < 0 else part


def to_object(name, parts, col=None):
    vs, fs = [], []
    for v, f in map(outward, parts):
        o = len(vs)
        vs += v
        fs += [tuple(i + o for i in x) for x in f]
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], fs)
    me.update()
    ob = bpy.data.objects.new(name, me)
    (bpy.data.collections[col] if col else bpy.context.scene.collection).objects.link(ob)
    return ob


def mirrored(parts):
    out = []
    for q in parts:
        v, f = q
        m = ([Vector((-p.x, p.y, p.z)) for p in v], [tuple(reversed(x)) for x in f])
        out += [(v, f) if not isinstance(q, G.Patch) else q, G.Patch(m) if isinstance(q, G.Patch) else m]
    return out


def fuse(ob, voxel, smooth):
    """Une las partes cruzadas en una sola piel cerrada y suaviza las uniones."""
    activate(ob)
    m = ob.modifiers.new("r", "REMESH"); m.mode, m.voxel_size = "VOXEL", voxel
    bpy.ops.object.modifier_apply(modifier="r")
    m = ob.modifiers.new("s", "SMOOTH"); m.factor, m.iterations = .5, smooth
    bpy.ops.object.modifier_apply(modifier="s")


def lerp3(p, q, t):
    return Vector(p).lerp(Vector(q), t)


# altura, medio ancho, frente, atrás, centro en y
JACKET = [(.885, .176, .128, .140, .004), (.90, .184, .134, .146, .004), (.97, .178, .128, .136, .006), (1.07, .163, .118, .112, .008),
    (1.18, .174, .126, .114, .010), (1.29, .194, .138, .128, .010), (1.38, .196, .136, .138, .012), (1.435, .172, .114, .126, .016),
    (1.485, .112, .084, .104, .020), (1.505, .082, .072, .084, .020), (1.55, .076, .070, .076, .016), (1.558, .070, .064, .070, .016)]


def jacket_parts():
    X, Y = Vector((1, 0, 0)), Vector((0, 1, 0))
    parts = [loft([(Vector((0, y, z)), X, Y, w, (f, b), 2.5) for z, w, f, b, y in JACKET], 48)]
    s, e, h = J["upperarm"], J["forearm"], J["hand"]
    arm = [((.085, .012, 1.405), .062, .070), ((.150, .012, 1.428), .069, .078), (lerp3(s, e, .12) + Vector((-.004, 0, -.008)), .071, .077), (lerp3(s, e, .4), .067, .070),
           (lerp3(s, e, .75), .063, .065), (lerp3(s, e, 1), .062, .064), (lerp3(e, h, .3), .062, .062), (lerp3(e, h, .65), .055, .054),
           (lerp3(e, h, .86), .050, .048), (lerp3(e, h, .90), .041, .039), (lerp3(e, h, 1.0), .040, .038)]
    arms = [tube(arm, 28)]
    return parts + mirrored(arms)


def pants_parts():
    X, Y = Vector((1, 0, 0)), Vector((0, 1, 0))
    prof = [(1.01, .155, .112, .118, .006), (.99, .160, .116, .124, .006), (.94, .170, .120, .136, .006), (.88, .172, .116, .142, .006),
            (.83, .150, .098, .124, .006), (.80, .10, .07, .09, .006)]
    parts = [loft([(Vector((0, y, z)), X, Y, w, (f, b), 2.5) for z, w, f, b, y in reversed(prof)], 48)]
    h, k, a = J["thigh"], J["shin"], J["foot"]
    leg = [((.088, .012, .93), .080, .100), (lerp3(h, k, .10), .096, .112), (lerp3(h, k, .3), .094, .104), (lerp3(h, k, .6), .083, .090),
           (lerp3(h, k, .85), .075, .078), (lerp3(h, k, 1.0), .072, .076), (lerp3(k, a, .15) + Vector((0, .004, 0)), .071, .075),
           (lerp3(k, a, .32) + Vector((0, .008, 0)), .073, .080), (lerp3(k, a, .50) + Vector((0, .004, 0)), .073, .078),
           (lerp3(k, a, .60), .073, .076), (lerp3(k, a, .66), .066, .069), (lerp3(k, a, .69), .060, .063)]
    legs = [tube(leg, 32)]
    return parts + mirrored(legs)


def boots_mesh():
    """Bota completa: caña y pie suaves, suela con tacos, cordones, ojales y refuerzos."""
    a = J["foot"]
    shaft = [((.114, .020, .285), .043, .047), ((.114, .022, .262), .046, .050), ((.114, .025, .235), .048, .053), ((.114, .028, .19), .047, .054),
             ((.114, .026, .14), .045, .055), ((.114, .024, .10), .045, .060), ((.114, .022, .055), .045, .062), ((.115, .02, .034), .043, .062)]
    foot = [((.114, .096, .050), .026, .030), ((.114, .085, .054), .038, .042), ((.115, .04, .060), .042, .054), ((.117, -.02, .060), .043, .052),
            ((.120, -.08, .050), .048, .041), ((.122, -.13, .043), .047, .033), ((.123, -.166, .040), .037, .027), ((.123, -.181, .037), .022, .017)]
    up = to_object("boot_up", [tube(shaft, 32), tube(foot, 32, 2.4, Vector((0, 0, 1)))])
    fuse(up, .0052, 5)
    tree = G.tree_of(up)
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    parts = [([v.co.copy() for v in up.data.vertices], [tuple(q.vertices) for q in up.data.polygons])]
    mats = [0] * len(parts[0][1])

    def add(part, mat):
        parts.append(part); mats.extend([mat] * len(part[1]))
    outline = [(.112, .026), (.104, .039), (.085, .047), (.05, .048), (.01, .044), (-.03, .046), (-.07, .053), (-.11, .055), (-.145, .049), (-.172, .037), (-.189, .020), (-.194, .008)]
    side = lambda y, w, k: Vector((.115 - y * .045 + k * w, y, 0))
    loop = [side(y, w, 1) for y, w in outline] + [side(y, w, -1) for y, w in reversed(outline)]
    cen = sum(loop, Vector()) / len(loop)
    rows = [(.006, .93), (.009, .97), (.018, .985), (.025, .99), (.029, .97), (.031, .88)]
    vs = [cen + (p - cen) * k + Z * (z + (.004 if p.y < -.15 else 0)) for z, k in rows for p in loop]
    n = len(loop)
    fs = [(q * n + i, q * n + (i + 1) % n, (q + 1) * n + (i + 1) % n, (q + 1) * n + i) for q in range(len(rows) - 1) for i in range(n)] + [tuple(range(n))]
    add((vs, fs), 1)
    for i, p in enumerate(loop):                      # tacos del borde
        q = loop[(i + 1) % n]
        for t in ((.25, .75) if (q - p).length > .02 else (.5,)):
            c = cen + (p.lerp(q, t) - cen) * .925
            d = (q - p).normalized()
            add(box(c + Z * .009, (.011, .012, .018), Matrix((d, d.cross(Z) * -1, Z)).transposed()), 1)
    for y in (.08, .055, .02, -.05, -.08, -.11, -.14):  # tacos del medio
        for k in (-.018, .018):
            add(box(side(y, 0, 0) + X * k + Z * .004, (.024, .012, .009)), 1)

    def front(z, x):                                   # punto de la caña visto de frente, o del empeine visto de arriba
        if z > .105:
            h = tree.ray_cast(Vector((.114 + x, -.30, z)), Y)
        else:
            y = -.030 - (.105 - z) * 1.35
            h = tree.ray_cast(Vector((.116 + x, y, .30)), -Z)
        return h[0], h[1]
    lev = [.255, .232, .209, .186, .163, .141, .121, .100, .086, .072]
    for q in range(len(lev)):
        w = .017 + .002 * (q % 2)
        for k in (1, -1):
            p, nn = front(lev[q], k * w)
            e = loft([(p - nn * .001, nn.orthogonal().normalized(), nn.cross(nn.orthogonal()).normalized(), .0052, .0052, 2),
                      (p + nn * .0022, nn.orthogonal().normalized(), nn.cross(nn.orthogonal()).normalized(), .0045, .0045, 2)], 10)
            add(e, 2)
            if q + 1 < len(lev):                       # cordón cruzado
                b, nb = front(lev[q + 1], -k * w)
                mid, nm = front((lev[q] + lev[q + 1]) / 2, 0)
                pts = [p + nn * .003, p.lerp(mid, .5) + nn * .0045, mid + nm * (.0050 + .0018 * (k > 0)), b.lerp(mid, .5) + nb * .0045, b + nb * .003]
                add(tube([(v, .0021, .0021) for v in pts], 6, 2, nn), 3)
    p0, n0 = front(lev[0], 0)
    for k in (1, -1):                                   # moño metido
        add(tube([(p0 + n0 * .004, .002, .002), (p0 + n0 * .010 + X * k * .016 + Z * .006, .0022, .0022), (p0 + n0 * .006 + X * k * .024 - Z * .010, .002, .002), (p0 + n0 * .005 + X * k * .010 - Z * .012, .002, .002)], 6, 2, n0), 3)
    # refuerzos cosidos: puntera, talón, tobillo y tira de la caña
    add(G.patch(tree, (.122, -.150, .055), (0, -.55, .8), (0, .8, .55), .072, .050, .0016), 0)
    add(G.patch(tree, (.114, .085, .085), (0, 1, .1), Z, .056, .085, .0018), 0)
    add(G.patch(tree, (.114, .080, .225), (0, 1, 0), Z, .026, .095, .0022), 0)
    for k in (1, -1):
        add(G.patch(tree, (.115 + k * .045, .030, .115), (k, 0, .05), Z, .060, .058, .0020, .0015), 0)
        add(G.patch(tree, (.114 + k * .045, .018, .215), (k, -.1, 0), Z, .055, .085, .0012), 4)
    bpy.data.objects.remove(up, do_unlink=True)
    ob = to_object("body_boots", mirrored(parts), "01_BODY_VARIANTS")
    out, pos = [], 0                                    # mirrored() intercala cada parte con su espejo
    for v, f in parts:
        out += mats[pos:pos + len(f)] * 2
        pos += len(f)
    ob["mats"] = out
    return ob


NAMES = {1: "thumb", 2: "index", 3: "middle", 4: "ring", 5: "pinky"}
FINGERS = {}                                            # articulaciones de la mano izquierda, las llena hands_mesh()


def add_fingers(rig):
    """Tres huesos por dedo. Girar en +X cierra el dedo hacia la palma, en las dos manos."""
    activate(rig); bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    for side, s in ((1, "_L"), (-1, "_R")):
        m = lambda v: Vector((v.x * side, v.y, v.z))
        for f in NAMES.values():
            c = FINGERS[f]
            to = FINGERS["palm"] if f != "thumb" else (FINGERS["palm"] * .8 - FINGERS["thumb_dir"] * .6).normalized()
            for k in range(3):
                b = eb.new("%s_%d%s" % (f, k + 1, s)); b.head, b.tail = m(c[k]), m(c[k + 1])
                b.align_roll(m(to)); b.parent = eb["hand" + s] if k == 0 else eb["%s_%d%s" % (f, k, s)]; b.use_connect = k > 0
    for n, up in (("prop_weapon", "hand_R"), ("prop_round", "prop_weapon"), ("prop_breech", "prop_weapon"), ("prop_bolt", "prop_weapon")):       # arma, proyectil y cierre: quietos = pegados a la mano derecha
        b = eb.new(n); b.head, b.tail = eb["hand_R"].head, eb["hand_R"].tail; b.matrix = eb["hand_R"].matrix.copy(); b.length = .03; b.parent = eb[up]
    bpy.ops.object.mode_set(mode="OBJECT")
    for n in ("prop_weapon", "prop_round", "prop_breech", "prop_bolt"):
        rig.data.bones[n].use_deform = False


def hands_mesh():
    """Mano real de la base humana, con los dedos cerrados como para empuñar, vestida con un guante de combate."""
    raw = H.shape({}, .25, .5)
    ref = H.reference(raw)
    co = H.to_world(raw, ref)
    _, uv, faces, fuv, group = H.read_obj(os.path.join(H.CORE, "3dobjs", "base.obj"))
    joint = {}
    for k, gname in enumerate(group):
        if gname.startswith("joint-l-hand") or gname.startswith("joint-l-finger"):
            joint.setdefault(gname[8:], set()).update(faces[k])
    joint = {k: Vector(co[sorted(v)].mean(0)) for k, v in joint.items()}
    W = joint["hand"]
    keep = [k for k in range(len(faces)) if group[k] == "body" and (Vector(co[faces[k]].mean(0)) - W).dot((joint["finger-3-1"] - W).normalized()) > -.045 and co[faces[k][0]][0] > W.x - .06]
    ob = H.mesh_from("hand_src", co, uv, faces, fuv, keep)
    basis = lambda w, m, th: (lambda d: (lambda f: Matrix((d, f, d.cross(f))).transposed())((th - w - d * (th - w).dot(d)).normalized()))((m - w).normalized())
    S = basis(W, joint["finger-3-1"], joint["finger-2-1"])
    pts = [v.co.copy() for v in ob.data.vertices]
    chains = {f: [joint["finger-%d-%d" % (f, k)] for k in (1, 2, 3, 4)] for f in range(1, 6)}

    def near(p):
        best = min(((seg_dist(p, c[k], c[k + 1]), f) for f, c in chains.items() for k in range(3)))
        return best
    bend = {1: (10, 8, 10), 2: (14, 22, 14), 3: (17, 24, 15), 4: (20, 25, 15), 5: (23, 25, 15)}      # reposo suelto: cada arma cierra los dedos con sus huesos
    dS, fS, pS = S.col[0].copy(), S.col[1].copy(), S.col[2].copy()
    owner = [near(p)[1] for p in pts]
    for f, c in list(chains.items()):
        idx = [i for i in range(len(pts)) if owner[i] == f]
        now = [q.copy() for q in c]
        for k in (2, 1, 0):
            d = (c[k + 1] - c[k]).normalized()
            axis = (d.cross(pS) if f > 1 else d.cross((pS * .8 - fS * .6).normalized())).normalized()
            for i in idx:
                t = ramp((pts[i] - c[k]).dot(d), -.010, .008)
                if t > 0:
                    pts[i] = c[k] + Matrix.Rotation(math.radians(bend[f][k]) * t, 3, axis) @ (pts[i] - c[k])
            now[k + 1:] = [c[k] + Matrix.Rotation(math.radians(bend[f][k]), 3, axis) @ (q - c[k]) for q in now[k + 1:]]
        chains[f] = now
    w, e = V("hand"), V("hand_end")
    d = (e - w).normalized()
    T = basis(w, e, w + d * .05 + Vector((0, -.05, 0)))
    R = T @ S.transposed()
    for v, p in zip(ob.data.vertices, pts):
        v.co = w + R @ (p - W) * .97
    for f, c in chains.items():
        FINGERS[NAMES[f]] = [w + R @ (q - W) * .97 for q in c]
    FINGERS["palm"], FINGERS["thumb_dir"] = T.col[2].copy(), T.col[1].copy()
    link(ob, "01_BODY_VARIANTS")
    activate(ob)
    m = ob.modifiers.new("s", "SUBSURF"); m.levels = 1
    bpy.ops.object.modifier_apply(modifier="s")
    ob.data.update()
    nrm = [v.normal.copy() for v in ob.data.vertices]
    for v, n in zip(ob.data.vertices, nrm):             # espesor del guante y arrugas de la muñeca
        a = (v.co - w).dot(d)
        v.co += n * (.0016 + .0022 * ramp(a, .015, -.02) + .0010 * math.sin(a * 900) * ramp(a, .02, 0))
    ob.data.update()
    tree = G.tree_of(ob)
    fwd, palm = T.col[1].copy(), T.col[2].copy()
    parts = [([v.co.copy() for v in ob.data.vertices], [tuple(q.vertices) for q in ob.data.polygons])]
    mats = [1 if q.normal.dot(palm) > .62 and (q.center - w).dot(d) > .012 else 0 for q in ob.data.polygons]   # palma de cuero

    def add(part, mat):
        parts.append(part); mats.extend([mat] * len(part[1]))
    add(G.patch(tree, w + d * .078 - palm * .03, -palm - fwd * .1, d, .072, .024, .0040, .0022, limit=.05), 2)      # protector de nudillos
    add(G.patch(tree, w + d * .045 - palm * .03, -palm, d, .056, .034, .0014, limit=.05), 0)
    ring = lambda a, g: (w + d * a, fwd, palm, .0335 + g, .0275 + g, 2.3)
    for a0, a1, g, mt in ((-.010, .008, .0012, 2),):                                   # ribete y cierre del puño
        vs, fs = loft([ring(a0, -.004), ring(a0, g - .001), ring(a1, g - .001), ring(a1, -.004)], 28)
        add((vs, fs[:-2]), mt)
    bpy.data.objects.remove(ob, do_unlink=True)
    out = to_object("body_gloves", mirrored(parts), "01_BODY_VARIANTS")
    full, pos = [], 0
    for v, f in parts:
        full += mats[pos:pos + len(f)] * 2
        pos += len(f)
    out["mats"] = full
    return out


def load_sim(kind):
    path = os.path.join(OUT, "sim_%s.blend" % kind)
    with bpy.data.libraries.load(path) as (a, b):
        b.meshes = ["sim_" + kind]
    ob = bpy.data.objects.new("body_" + kind, b.meshes[0])
    return link(ob, "01_BODY_VARIANTS")


def dress(ob, kind):
    """Bolsillos, tapetas, refuerzos y cuello cosidos sobre la tela ya arrugada."""
    tree = G.tree_of(ob)
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    parts = []
    if kind == "jacket":
        s, e, h = V("upperarm"), V("forearm"), V("hand")
        d, d2 = (e - s).normalized(), (h - e).normalized()
        out = (X - d * X.dot(d) + Vector((0, 0, .02))).normalized()
        out2 = (X - d2 * X.dot(d2)).normalized()
        back = Y - d * Y.dot(d)
        parts.append(G.patch(tree, s.lerp(e, .50) + out * .05, out, -d, .105, .125, .0042, .0060, .004))              # bolsillo del brazo
        parts.append(G.patch(tree, s.lerp(e, .50) + out * .05 - d * .050, out, -d, .110, .040, .0085, .0025))        # su tapa
        parts.append(G.patch(tree, s.lerp(e, .50) + out * .05 + d * .010, out, -d, .068, .058, .0100, .0010))        # velcro
        parts.append(G.patch(tree, e + (out * .35 + back).normalized() * .05, out * .35 + back, -d2, .100, .165, .0026, .001))  # codera
        parts.append(G.patch(tree, e.lerp(h, .88) + out2 * .04, out2 - Y * .5, d2, .032, .050, .0038))                # trabilla del puño
        for z0, z1 in ((.905, 1.17), (1.17, 1.47)):                                                              # tapeta del cierre
            parts.append(("one", G.patch(tree, (0, -.10, (z0 + z1) / 2), (0, -1, .05), Z, .046, z1 - z0, .0030, stitch=True)))
        for x, z in ((.085, 1.335),):
            parts.append(G.patch(tree, (x, -.12, z), (.25, -1, .1), (.12, 0, 1), .115, .130, .0036, .0040, .002))
            parts.append(G.patch(tree, (x, -.12, z + .055), (.25, -1, .1), (.12, 0, 1), .120, .040, .0075, .0015))
        parts.append(G.patch(tree, (.115, .02, 1.47), (.35, 0, 1), (1, 0, -.4), .150, .085, .0024))                   # canesú del hombro
        zc = [(1.488, .100, .092, .098), (1.505, .088, .082, .090), (1.525, .081, .078, .084), (1.548, .079, .078, .081), (1.556, .078, .077, .080),
              (1.556, .073, .072, .075), (1.535, .072, .071, .075), (1.500, .072, .072, .080)]
        vs, fs = loft([(Vector((0, .016, z)) + Vector((0, 0, 0)), X, Y, w, (f, b), 2.2) for z, w, f, b in zc], 56)
        for v in vs:                                    # el cuello baja y se abre adelante
            k = max(0, -(v.y - .016) / .085)
            v.z -= .018 * k ** 3
            v.x += .0016 * math.sin(v.z * 260 + v.y * 60); v.y += .0014 * math.sin(v.z * 210 + v.x * 70)
        parts.append(("one", (vs, fs[:-2])))
        zs = [q[0] for q in JACKET]
        w0, f0, b0, y0 = (float(np.interp(.90, zs, [q[i] for q in JACKET])) for i in (1, 2, 3, 4))
        vs, fs = loft([(Vector((0, y0, z)), X, Y, w0 + g, (f0 + g, b0 + g), 2.5) for z, g in ((.900, -.012), (.884, -.004), (.880, .002), (.884, .007), (.904, .008), (.912, .003), (.913, -.008))], 72)
        parts.append(("one", (vs, fs[:-2])))                                                                     # dobladillo
        u = d2.cross(Vector((0, -1, 0))).normalized()
        vs, fs = loft([(e.lerp(h, t), u, u.cross(d2).normalized(), .0385 + g, .0370 + g, 2.2) for t, g in ((.90, -.002), (.895, .006), (.91, .0075), (.985, .006), (1.0, .003), (1.0, -.006), (.96, -.008))], 36)
        parts.append((vs, fs[:-2]))                                                                              # puño
    else:
        for z, w, hh, t, pf, ln in ((.735, .165, .195, .0045, .012, .010), (.822, .172, .052, .0120, .003, 0)):         # bolsillo cargo y tapa
            parts.append(G.patch(tree, (.17, .004, z), (1, .02, .04), Z, w, hh, t, pf, ln))
        parts.append(G.patch(tree, (.17, -.050, .735), (1, -.5, .04), Z, .010, .180, .0120))                           # fuelle
        parts.append(G.patch(tree, (.108, -.08, .515), (.06, -1, 0), Z, .108, .215, .0030, .0020))                      # refuerzo de rodilla
        for z in (.575, .455):
            parts.append(G.patch(tree, (.108, -.08, z), (.06, -1, 0), Z, .102, .014, .0052))
        parts.append(G.patch(tree, (.075, .14, .870), (.15, 1, -.05), Z, .115, .125, .0030, .002))                    # bolsillos de atrás
        parts.append(G.patch(tree, (.075, .14, .925), (.15, 1, -.05), Z, .120, .038, .0062))
        parts.append(G.patch(tree, (.125, -.10, .905), (.55, -1, .0), (.45, 0, 1), .014, .130, .0036))                  # vivo del bolsillo delantero
        parts.append(("one", G.patch(tree, (0, -.10, .905), (0, -1, .02), Z, .040, .120, .0030)))
        a = V("shin").lerp(V("foot"), .69)
        vs, fs = loft([(Vector((a.x, a.y, z)), X, Y, .056 + g, .060 + g, 2.1) for z, g in ((.238, -.004), (.226, .010), (.219, .012), (.213, .008), (.212, .000), (.222, -.008))], 40)
        parts.append((vs, fs[:-2]))                                                                              # ruedo ajustado a la bota
    extra = []
    for q in parts:
        extra += [q[1]] if q[0] == "one" else mirrored([q])
    add = to_object("extra_" + kind, extra)
    base_faces = len(ob.data.polygons)
    activate(ob); add.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    ob["base_faces"] = base_faces
    return ob

# ------------------------------------------------------------------ pesos
def seg_dist(p, a, b):
    d = b - a
    t = max(0, min(1, (p - a).dot(d) / d.length_squared))
    return (p - a - d * t).length


def ramp(x, a, b):
    t = max(0., min(1., (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def limb(p, joints, names, widths):
    """Reparte 1 entre huesos encadenados: cada articulación mezcla en un ancho propio, sobre el plano que la biseca."""
    w, rest = {}, 1.0
    for i in range(1, len(names)):
        j = joints[i]
        n = ((j - joints[i - 1]).normalized() + (joints[i + 1] - j).normalized()).normalized()
        t = ramp((p - j).dot(n), -widths[i - 1], widths[i - 1])
        w[names[i - 1]] = rest * (1 - t)
        rest *= t
    w[names[-1]] = rest
    return w


def weights_for(kind, co):
    side, s = (1, "_L") if co.x >= 0 else (-1, "_R")
    p = Vector((abs(co.x), co.y, co.z))
    spine = lambda q: limb(q, [V("pelvis"), V("spine_01"), V("spine_02"), V("chest"), V("neck")], ["pelvis", "spine_01", "spine_02", "chest"], [.06, .06, .06])
    if kind == "head":
        return limb(p, [V("chest"), V("neck"), V("head"), V("head_end")], ["chest", "neck", "head"], [.025, .035])
    if kind == "hand":
        t = ramp((p - V("hand")).dot((V("hand_end") - V("forearm")).normalized()), -.035, .010)
        if t < 1:
            return {"forearm" + s: 1 - t, "hand" + s: t}
        f = min((min(seg_dist(p, FINGERS[n][k], FINGERS[n][k + 1]) for k in range(3)), n) for n in NAMES.values())[1]
        c, w, rest = FINGERS[f], {}, 1.
        names = ["hand" + s] + ["%s_%d%s" % (f, k + 1, s) for k in range(3)]
        for k in range(3):
            d = (c[k + 1] - c[k]).normalized()
            if k:
                d = (d + (c[k] - c[k - 1]).normalized()).normalized()
            g = ramp((p - c[k]).dot(d), -.009, .008)
            w[names[k]] = rest * (1 - g); rest *= g
        w[names[3]] = rest
        return w
    if kind == "boots":
        w = limb(p, [V("shin"), V("foot"), V("foot") + Vector((0, -.06, -.06))], ["shin" + s, "foot" + s], [.045])
        t = ramp(-p.y, .070, .115) if p.z < .11 else 0
        f = w["foot" + s]
        return {"shin" + s: w["shin" + s], "foot" + s: f * (1 - t), "toe" + s: f * t}
    if kind == "pants":
        leg = limb(p, [V("thigh"), V("shin"), V("foot"), V("toe")], ["thigh" + s, "shin" + s, "foot" + s], [.055, .02])
        core = spine(p)
        # la ingle pasa de pelvis a muslo por un plano inclinado: más alto por fuera que por dentro
        t = 1 - ramp(p.z - (.835 + .55 * p.x), -.065, .060)
        w = {k: v * t for k, v in leg.items()}
        c = t * .5 * (1 - ramp(p.x, 0, .022)) * ramp(p.z, .74, .80)  # junto al eje, reparte entre las dos piernas
        o = "_R" if s == "_L" else "_L"
        w["thigh" + s] -= c * leg["thigh" + s]
        w["thigh" + o] = c * leg["thigh" + s]
        for k, v in core.items():
            w[k] = w.get(k, 0) + v * (1 - t)
        return w
    core = spine(p)
    if p.z > 1.49:
        t = ramp(p.z, 1.49, 1.56) * .7
        core = {k: v * (1 - t) for k, v in core.items()}
        core["neck"] = t
    arm = limb(p, [V("upperarm"), V("forearm"), V("hand"), V("hand_end")], ["upperarm" + s, "forearm" + s, "hand" + s], [.045, .012])
    d = (V("forearm") - V("upperarm")).normalized()
    t = ramp((p - V("upperarm")).dot(Vector((.88, 0, -.10)).normalized()) + .25 * (p - V("upperarm")).dot(d), -.035, .062)
    if p.z < 1.24 and p.x < .22:
        t *= ramp(p.x, .19, .22)
    w = {k: v * t for k, v in arm.items()}
    cl = (1 - t) * .75 * ramp(p.x, .055, .15) * ramp(p.z, 1.33, 1.43)
    w["clavicle" + s] = cl
    for k, v in core.items():
        w[k] = w.get(k, 0) + v * (1 - t - cl)
    return w


def skin(ob, kind, rig):
    for v in ob.data.vertices:
        w = sorted(((k, x) for k, x in weights_for(kind, v.co).items() if x > .004), key=lambda q: -q[1])[:4]
        tot = sum(x for _, x in w)
        for k, x in w:
            (ob.vertex_groups.get(k) or ob.vertex_groups.new(name=k)).add([v.index], x / tot, "REPLACE")
    ob.parent = rig
    ob.modifiers.new("Armature", "ARMATURE").object = rig


def store_rest(ob):
    at = ob.data.attributes.new("rest", "FLOAT_VECTOR", "POINT")
    at.data.foreach_set("vector", np.array([v.co for v in ob.data.vertices], np.float32).ravel())


def tris(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def shade(ob, angle=None):
    ob.data.shade_smooth()
    if angle:
        activate(ob)
        ob.data.set_sharp_from_angle(angle=math.radians(angle))


def bake(kind, img, mat, objs, **kw):
    nt = mat.node_tree
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = img; nt.nodes.active = t
    activate(*objs)
    bpy.ops.object.bake(type=kind, margin=6, use_clear=False, **kw)
    nt.nodes.remove(t)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system, scene.unit_settings.scale_length = "METRIC", 1
    for c in COLLECTIONS:
        collection(c)
    rig = build_rig()
    build_sockets(rig)
    low = {k: dress(load_sim(k), k) for k in ("jacket", "pants")}
    low["boots"], low["gloves"] = boots_mesh(), hands_mesh()
    add_fingers(rig)
    kinds = {"jacket": "jacket", "pants": "pants", "boots": "boots", "gloves": "hand"}
    objs = list(low.values())
    for o in objs:
        while o.data.uv_layers:
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UVMap")
        shade(o, 50 if o.name in ("body_boots",) else None); store_rest(o)
    activate(*objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.0015, area_weight=.3)
    bpy.ops.object.mode_set(mode="OBJECT")

    ao = bpy.data.images.new("body_ao", 2048, 2048, alpha=False, is_data=True)
    ao.generated_color = (1, 1, 1, 1)
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising = 24, False
    scene.world = bpy.data.worlds.new("w"); scene.world.light_settings.distance = .07
    tmp = bpy.data.materials.new("tmp_bake")
    for k, o in low.items():                              # cada prenda sola: la oclusión propia, no la de la pieza que después la tape
        o.data.materials.clear(); o.data.materials.append(tmp)
        for q in objs:
            q.hide_render = q is not o
        bake("AO", ao, tmp, [o])
    for q in objs:
        q.hide_render = False
    ao.filepath_raw = os.path.join(TEX, "body_ao.png"); ao.file_format = "PNG"; ao.save()
    build_materials(build_images(), ao)
    bpy.data.materials.remove(tmp)
    use = {"jacket": ["Mat_MM14_Body"], "pants": ["Mat_MM14_Body"],
           "boots": ["Mat_Boots_Tan", "Mat_Sole", "Mat_Metal_Eyelet", "Mat_Lace_Tan", "Mat_Boots_Tan_Fabric"],
           "gloves": ["Mat_Gloves_Tan", "Mat_Gloves_Palm", "Mat_Gloves_Hard"]}
    for k, o in low.items():
        o.data.materials.clear()
        for m in use[k]:
            o.data.materials.append(bpy.data.materials[m])
        if "mats" in o:
            o.data.polygons.foreach_set("material_index", list(o["mats"]))
            del o["mats"]
        skin(o, kinds[k], rig)

    total = 0
    for k, o in low.items():
        n = tris(o); total += n
        zz = [v.co.z for v in o.data.vertices]
        bad = [v.index for v in o.data.vertices if not v.groups or abs(sum(g.weight for g in v.groups) - 1) > 1e-3]
        assert not bad, (o.name, len(bad))
        print("PIEZA %-13s tris=%5d z=%.3f..%.3f" % (o.name, n, min(zz), max(zz)))
    print("TOTAL tris=%d huesos=%d sockets=%d materiales=%d" % (total, len(rig.data.bones),
          sum(o.name.startswith("socket_") for o in bpy.data.objects), len(bpy.data.materials)))
    for i in bpy.data.images:
        if i.filepath_raw:
            i.filepath = i.filepath_raw
    path = os.path.join(OUT, "soldier_base.blend")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=path)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    print("GUARDADO", path)


if __name__ == "__main__":
    main()
