"""Base humana realista (JUG-342): malla, formas y pieles CC0 de MakeHuman, puestas a la escala del Armature_Soldier.

Fuentes en modelos_3d/makehuman_cc0/ (core = malla base y formas; skins02 = pieles; eyebrows01 = cejas). Ver LICENCIA.md allí.
No se usan las barbas de bodyparts05 marcadas AGPL3 en su archivo; el pelo de barba y cabeza se genera acá.
"""
import os

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MH = os.path.join(ROOT, "modelos_3d", "makehuman_cc0")
CORE = os.path.join(MH, "core")
SKINS = os.path.join(MH, "skins02", "skins")
SCALE = None   # se calcula una sola vez para que todas las caras compartan medida

_obj = {}


def read_obj(path):
    if path in _obj:
        return _obj[path]
    v, vt, f, ft, g, fg = [], [], [], [], "", []
    for line in open(path, encoding="utf8", errors="ignore"):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            g = p[1]
        elif p[0] == "f":
            c = [q.split("/") for q in p[1:]]
            f.append([int(q[0]) - 1 for q in c])
            ft.append([int(q[1]) - 1 if len(q) > 1 and q[1] else 0 for q in c])
            fg.append(g)
    _obj[path] = (np.array(v), np.array(vt) if vt else np.zeros((1, 2)), f, ft, fg)
    return _obj[path]


def target(co, name, w):
    path = os.path.join(CORE, "targets", name + ".target")
    for line in open(path, encoding="utf8", errors="ignore"):
        if line[0] in "#\n":
            continue
        p = line.split()
        co[int(p[0])] += w * np.array([float(p[1]), float(p[2]), float(p[3])])


def shape(mods, age=.25, muscle=.45):
    """Vértices crudos (decímetros, Y arriba) de un hombre con las formas pedidas; mods = {"nose/nose-hump-incr": .4}."""
    v, *_ = read_obj(os.path.join(CORE, "3dobjs", "base.obj"))
    co = v.copy()
    for a, w in (("young", 1 - age), ("old", age)):
        target(co, "macrodetails/caucasian-male-" + a, w)
        target(co, "macrodetails/universal-male-%s-averagemuscle-averageweight" % a, w * (1 - muscle))
        target(co, "macrodetails/universal-male-%s-maxmuscle-averageweight" % a, w * muscle)
    for name, w in mods.items():
        names = [name.replace("*", s) for s in "lr"] if "*" in name else [name]
        for n in names:
            target(co, n, w)
    return co


def to_world(co, ref):
    """Decímetros Y arriba -> metros Z arriba, frente -Y, con la cabeza sobre el hueso head."""
    out = np.stack([co[:, 0], -co[:, 2], co[:, 1]], 1)
    scale, off = ref
    return out * scale + off


def reference(co, head_top=1.800, eye_y=None):
    """Escala uniforme: del mentón a la coronilla 0,232 m; coronilla en head_top."""
    w = np.stack([co[:, 0], -co[:, 2], co[:, 1]], 1)
    body = w[:13380]
    top = body[:, 2].max()
    lens = w[14598:14742]                          # globos oculares auxiliares
    eye_z = lens[:, 2].mean()
    scale = .118 / (top - eye_z)                   # de los ojos a la coronilla: 11,8 cm en un hombre de 1,80
    off = np.array([0, 0, head_top - top * scale])
    off[1] = -.066 - lens[:, 1].mean() * scale     # los ojos, 7,4 cm delante del eje del hueso
    return scale, off


def mesh_from(name, co, uv, faces, fuv, keep):
    used = sorted({i for k in keep for i in faces[k]})
    remap = {o: n for n, o in enumerate(used)}
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(co[i]) for i in used], [], [[remap[i] for i in faces[k]] for k in keep])
    layer = me.uv_layers.new(name="UVMap")
    flat = [uv[t] for k in keep for t in fuv[k]]
    layer.data.foreach_set("uv", np.array(flat, dtype=np.float32).ravel())
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.update()
    ob = bpy.data.objects.new(name, me)
    ob["src"] = used
    return ob


def body_part(name, co, test):
    """Caras del cuerpo cuyo centro cumple test(x, y, z)."""
    _, uv, f, ft, fg = read_obj(os.path.join(CORE, "3dobjs", "base.obj"))
    keep = [k for k in range(len(f)) if fg[k] == "body" and test(*co[f[k]].mean(0))]
    return mesh_from(name, co, uv, f, ft, keep)


def clothes(folder, raw, ref, name):
    """Accesorio .mhclo pegado a la forma actual."""
    mh = next(os.path.join(folder, n) for n in os.listdir(folder) if n.endswith(".mhclo"))
    obj, scale, rows, on = None, {}, [], False
    for line in open(mh, encoding="utf8", errors="ignore"):
        p = line.split()
        if not p or p[0].startswith("#"):
            continue
        if p[0] == "obj_file":
            obj = p[1]
        elif p[0] in ("x_scale", "y_scale", "z_scale"):
            scale["xyz".index(p[0][0])] = abs(raw[int(p[1])] - raw[int(p[2])])["xyz".index(p[0][0])] / float(p[3])
        elif p[0] == "verts":
            on = True
        elif on:
            if not p[0].lstrip("-").isdigit():
                break
            rows.append(p)
    s = np.array([scale[i] for i in range(3)])
    co = np.array([raw[int(p[0])] if len(p) == 1 else
                   sum(raw[int(p[i])] * float(p[3 + i]) for i in range(3)) + np.array([float(x) for x in p[6:9]]) * s for p in rows])
    _, uv, f, ft, _ = read_obj(os.path.join(folder, obj))
    return mesh_from(name, to_world(co, ref), uv, f, ft, range(len(f)))


# ------------------------------------------------------------------ pelo por mechones
def strands(name, skin, density, length, direction, count, width=.0011, lift=.35, seed=1, clump=.25, curl=.15, coords=None):
    """Mechones de tres tramos plantados sobre la piel. density/length/direction son funciones del punto (Vector).
    Con coords (una posición por vértice, p. ej. en la cara neutra) las funciones reciben esa y density puede ser una lista."""
    rng = np.random.default_rng(seed)
    me = skin.data
    me.calc_loop_triangles()
    tri = np.array([t.vertices for t in me.loop_triangles])
    co = np.array([v.co for v in me.vertices])
    no = np.array([v.normal for v in me.vertices])
    a, b, c = co[tri[:, 0]], co[tri[:, 1]], co[tri[:, 2]]
    dens = np.array(density if coords is not None else [density(Vector(p)) for p in co])
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) * .5 * dens[tri].mean(1)
    if area.sum() <= 0:
        raise ValueError("pelo sin zona: " + name)
    pick = rng.choice(len(tri), count, p=area / area.sum())
    r1, r2 = np.sqrt(rng.random(count)), rng.random(count)
    w = np.stack([1 - r1, r1 * (1 - r2), r1 * r2], 1)
    pts = (co[tri[pick]] * w[..., None]).sum(1)
    key = (np.array(coords)[tri[pick]] * w[..., None]).sum(1) if coords is not None else pts
    nrm = (no[tri[pick]] * w[..., None]).sum(1)
    tree = BVHTree.FromObject(skin, bpy.context.evaluated_depsgraph_get()) if skin.users_scene else BVHTree.FromPolygons(
        [tuple(p) for p in co], [tuple(int(i) for i in t) for t in tri])
    verts, faces, uvs = [], [], []
    for i in range(count):
        p, n = Vector(pts[i]), Vector(nrm[i]).normalized()
        L = length(Vector(key[i])) * rng.uniform(.65, 1.2)
        if L < .001:
            continue
        d = direction(Vector(key[i])).normalized()
        d = (d - n * d.dot(n)).normalized() + Vector(rng.normal(0, clump, 3))
        d.normalize()
        side = n.cross(d).normalized()
        q, last = p - n * .0006, None
        u0 = rng.random()
        bend = Vector(rng.normal(0, curl, 3))
        for k in range(4):
            t = k / 3
            wd = width * (1 - .75 * t) * rng.uniform(.8, 1.2)
            base = len(verts)
            verts += [tuple(q - side * wd), tuple(q + side * wd)]
            uvs += [(u0, t), (u0 + .02, t)]
            if last is not None:
                faces.append((base, base + 1, last + 1, last))
            last = base
            step = (d + n * lift * (1 - t) + bend * t).normalized() * (L / 3)
            q = q + step
            hit = tree.find_nearest(q)
            if hit[0] is not None and (q - hit[0]).dot(hit[1]) < .0008:   # no se mete en la piel
                q = hit[0] + hit[1] * .0011
    m = bpy.data.meshes.new(name)
    m.from_pydata(verts, [], faces)
    lay = m.uv_layers.new(name="UVMap")
    for loop in m.loops:
        lay.data[loop.index].uv = uvs[loop.vertex_index]
    m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
    # las normales copian las de la piel: el pelo se ilumina como volumen y no como láminas
    ob = bpy.data.objects.new(name, m)
    normals = []
    for v in m.vertices:
        h = tree.find_nearest(v.co)
        normals.append((h[1] * .8 + m.vertices[v.index].normal * .2).normalized() if h[1] else v.normal)
    m.normals_split_custom_set_from_vertices(normals)
    return ob


def smooth_box(p, lo, hi, soft):
    r = 1.0
    for i in range(3):
        if lo[i] is not None:
            r *= min(1, max(0, (p[i] - lo[i]) / soft + .5))
        if hi[i] is not None:
            r *= min(1, max(0, (hi[i] - p[i]) / soft + .5))
    return r
