"""Fase 4 (JUG-348): hornea cada conjunto a un atlas y exporta a Godot. Una parte por proceso:
blender -b source/soldier_gear.blend --python-exit-code 1 --python tools/soldiers/04_export_gltf.py -- kit BR|BS|RR|RS
                                                                                            ... -- heads 01,02,...
                                                                                            ... -- weapons ak74m,...
Salida en assets/characters/soldiers_v2/{bodies,heads,weapons}: .glb con LOD0..LOD4 (sin imágenes) y PNG de color, normal y ORM."""
import json, math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hold as K  # noqa: E402

what, arg = sys.argv[sys.argv.index("--") + 1:][:2]
SRC = os.path.dirname(bpy.data.filepath)
OUT = os.path.dirname(SRC)
rig = bpy.data.objects["Armature_Soldier"]
S = bpy.context.scene
KIT = {"BR": "blue_regular", "BS": "blue_sof", "RR": "red_regular", "RS": "red_sof"}
TAPE = ("Mat_Tape_Blue", "Mat_Tape_Yellow", "Mat_Tape_Green", "Mat_Tape_White", "Mat_Tape_Red")


def only(*obs):
    for o in S.objects:
        o.hide_render = o not in obs
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.hide_viewport = False; o.hide_set(False); o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def copy_piece(o, idx, bone=None, M=None):
    """Copia suelta en el espacio del esqueleto en reposo, con grupos de hueso y su número de pieza."""
    c = o.copy(); c.data = o.data.copy(); S.collection.objects.link(c)
    if c.data.shape_keys:
        c.shape_key_clear()
    M = M or o.matrix_world.copy()
    c.parent = None; c.modifiers.clear(); c.matrix_world = Matrix.Identity(4)
    c.data.transform(M)
    bone = bone or (o.parent_bone if o.parent_type == "BONE" else None)
    if bone:
        c.vertex_groups.clear()
        c.vertex_groups.new(name=bone).add(range(len(c.data.vertices)), 1., "REPLACE")
    me = c.data
    a = me.attributes.new("piece", "INT", "FACE"); a.data.foreach_set("value", [idx] * len(me.polygons))
    if "rest" not in me.attributes:
        at = me.attributes.new("rest", "FLOAT_VECTOR", "POINT")
        at.data.foreach_set("vector", np.array([v.co for v in o.data.vertices], np.float32).ravel())
    return c


def unwrap(c, keep=None):
    """UV «Atlas»: la propia si la pieza tiene una buena; si no, proyección por caras."""
    me = c.data
    src = me.uv_layers.get(keep) if keep else None
    uv = me.uv_layers.new(name="Atlas", do_init=False)
    if src:
        b = np.zeros(len(me.loops) * 2, np.float32)
        me.uv_layers[keep].data.foreach_get("uv", b); me.uv_layers["Atlas"].data.foreach_set("uv", b)
    me.uv_layers.active = me.uv_layers["Atlas"]
    if not src:
        only(c); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(72), island_margin=0., area_weight=.3, correct_aspect=False, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode="OBJECT")


def join(obs, name):
    only(*obs); bpy.ops.object.join()
    o = bpy.context.object; o.name = name
    o.data.uv_layers.active = o.data.uv_layers["Atlas"]; o.data.uv_layers["Atlas"].active_render = True
    return o


def loops_of(me, mask):
    """Índices de esquina de las caras marcadas."""
    st = np.zeros(len(me.polygons), np.int32); n = st.copy()
    me.polygons.foreach_get("loop_start", st); me.polygons.foreach_get("loop_total", n)
    return np.concatenate([np.arange(a, a + b) for a, b in zip(st[mask], n[mask])]) if mask.any() else np.zeros(0, np.int64)


def pack(o, size, weight, hair=None, strip=0., shape="CONCAVE"):
    """Empareja la escala, aplica el peso por cara y acomoda las islas. El pelo va aparte, a una franja de tonos."""
    me = o.data
    only(o)
    hair = np.zeros(len(me.polygons), bool) if hair is None else hair
    me.polygons.foreach_set("hide", hair); me.update()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    S.tool_settings.use_uv_select_sync = True
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    b = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers["Atlas"].data.foreach_get("uv", b); b = b.reshape(-1, 2)
    for w in np.unique(weight):
        b[loops_of(me, (weight == w) & ~hair)] *= w
    b[~np.isfinite(b)] = 0
    me.uv_layers["Atlas"].data.foreach_set("uv", b.ravel())
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=3.0 / size, shape_method=shape)
    bpy.ops.object.mode_set(mode="OBJECT")
    me.polygons.foreach_set("hide", np.zeros(len(me.polygons), bool)); me.update()
    b = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers["Atlas"].data.foreach_get("uv", b); b = b.reshape(-1, 2)
    li = loops_of(me, ~hair); real = ~hair
    lo, hi = b[li].min(0), b[li].max(0)
    b[li] = (b[li] - lo) / max(hi - lo) * (1 - strip) + (0, strip)
    me.uv_layers["Atlas"].data.foreach_set("uv", b.ravel())
    t = o.data; t.calc_loop_triangles()
    tri = np.array([x.loops for x in t.loop_triangles if real[x.polygon_index]]); p = b[tri]
    use = np.abs((p[:, 1, 0] - p[:, 0, 0]) * (p[:, 2, 1] - p[:, 0, 1]) - (p[:, 1, 1] - p[:, 0, 1]) * (p[:, 2, 0] - p[:, 0, 0])).sum() * .5
    print("ATLAS", o.name, "uso %.0f %%" % (use * 100), flush=True)


# ---------------------------------------------------------------- horneado
def cycles(samples):
    S.render.engine = "CYCLES"; S.cycles.samples = samples; S.cycles.use_denoising = False
    pr = bpy.context.preferences.addons["cycles"].preferences
    for t in ("OPTIX", "CUDA"):
        try:
            pr.compute_device_type = t; pr.get_devices()
            for d in pr.devices:
                d.use = d.type == t
            S.cycles.device = "GPU"; return
        except Exception:
            continue


def target(o, img):
    for m in o.data.materials:
        nt = m.node_tree
        n = nt.nodes.get("BAKE") or nt.nodes.new("ShaderNodeTexImage")
        n.name = "BAKE"; n.image = img; nt.nodes.active = n


def emit(o, socket, flat=None):
    """Conecta un canal del material a una emisión: así el metal y la tela se hornean igual."""
    for m in o.data.materials:
        nt = m.node_tree
        p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        e = nt.nodes.get("EMIT") or nt.nodes.new("ShaderNodeEmission"); e.name = "EMIT"
        for l in list(e.inputs["Color"].links):
            nt.links.remove(l)
        s = p.inputs[socket]
        if s.is_linked:
            nt.links.new(s.links[0].from_socket, e.inputs["Color"])
        else:
            v = s.default_value; e.inputs["Color"].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
        nt.links.new(e.outputs[0], out.inputs["Surface"])


def shaded(o):
    for m in o.data.materials:
        nt = m.node_tree
        nt.links.new(next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED").outputs[0], next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])


def image(name, size, data):
    i = bpy.data.images.new(name, size, size, alpha=False, float_buffer=False)
    i.colorspace_settings.name = "Non-Color" if data else "sRGB"
    return i


def bake_all(o, size, groups, tag, normal=1.):
    """color, rugosidad, metal, relieve y huecos. groups: listas de piezas que se ven juntas al calcular los huecos."""
    own = {}
    for m in o.data.materials:
        if m.name.startswith("Mat_Glasses_Dark"):
            next(q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = .16
    for i, m in enumerate(o.data.materials):                          # copia: no se tocan los materiales de origen
        o.data.materials[i] = own.setdefault(m.name, m.copy())
    S.render.bake.use_clear = False; S.render.bake.margin = 8 if size > 1024 else 5
    S.render.bake.margin_type = "EXTEND"
    res = {}
    only(o)
    for key, sock, data in (("color", "Base Color", False), ("rough", "Roughness", True), ("metal", "Metallic", True)):
        cycles(4); emit(o, sock); res[key] = image(tag + key, size, data); target(o, res[key])
        bpy.ops.object.bake(type="EMIT", margin=S.render.bake.margin, use_clear=False)
    shaded(o); cycles(8)
    res["normal"] = image(tag + "normal", size, True); res["normal"].generated_color = (.5, .5, 1, 1); target(o, res["normal"])
    bpy.ops.object.bake(type="NORMAL", margin=S.render.bake.margin, use_clear=False)
    cycles(48)
    res["ao"] = image(tag + "ao", size, True); res["ao"].generated_color = (1, 1, 1, 1); target(o, res["ao"])
    w = S.world or bpy.data.worlds.new("w"); S.world = w; w.light_settings.distance = .12
    ids = np.zeros(len(o.data.polygons), np.int32); o.data.attributes["piece"].data.foreach_get("value", ids)
    parts = []
    for g in groups:
        c = o.copy(); c.data = o.data.copy(); S.collection.objects.link(c); cut(c, ~np.isin(ids, g)); parts.append(c)
    for i, c in enumerate(parts):
        if not len(c.data.polygons):
            continue
        only(c)
        if i:
            parts[0].hide_render = False
        bpy.ops.object.bake(type="AO", margin=S.render.bake.margin, use_clear=False)
    for c in parts:
        bpy.data.objects.remove(c)
    px = {k: pixels(v) for k, v in res.items()}
    return px


def pixels(i):
    b = np.empty(i.size[0] * i.size[1] * 4, np.float32); i.pixels.foreach_get(b)
    return b.reshape(i.size[1], i.size[0], 4)[..., :3]


def save(arr, path, data, half=False):
    if half:
        n = arr.shape[0] // 2; arr = arr.reshape(n, 2, n, 2, 3).mean((1, 3))
    n = arr.shape[0]
    i = bpy.data.images.new("out", n, n, alpha=False); i.colorspace_settings.name = "Non-Color" if data else "sRGB"
    i.pixels.foreach_set(np.concatenate([arr, np.ones((n, n, 1), np.float32)], 2).astype(np.float32).ravel())
    i.filepath_raw = path; i.file_format = "PNG"; i.save(); bpy.data.images.remove(i)


def write_maps(px, base, half_normal=False):
    save(px["color"], base + "_color.png", False)
    save(px["normal"], base + "_normal.png", True, half_normal)
    save(np.stack([np.clip(px["ao"][..., 0], .3, 1), px["rough"][..., 0], px["metal"][..., 0]], 2), base + "_orm.png", True, True)


# ---------------------------------------------------------------- niveles de detalle
def cut(o, faces):
    """Quita las caras marcadas (y los vértices que quedan sueltos)."""
    bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(faces)[0]], context="FACES")
    bm.to_mesh(o.data); bm.free()


def islands(me):
    """Número de trozo suelto de cada vértice."""
    n = len(me.vertices); lab = np.arange(n)
    e = np.zeros(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", e); e = e.reshape(-1, 2)
    while True:
        m = np.minimum(lab[e[:, 0]], lab[e[:, 1]]); new = lab.copy()
        np.minimum.at(new, e[:, 0], m); np.minimum.at(new, e[:, 1], m)
        new = new[new]
        if (new == lab).all():
            return np.unique(lab, return_inverse=True)[1]
        lab = new


def simplify(o, tris, small, keep_hair=None):
    """Saca los trozos más chicos que `small` y baja a `tris` triángulos. keep_hair = (fracción de mechones, cuánto se ensanchan)."""
    me = o.data
    lab = islands(me); co = np.zeros(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    k = lab.max() + 1
    lo, hi = np.full((k, 3), 9., np.float32), np.full((k, 3), -9., np.float32)
    np.minimum.at(lo, lab, co); np.maximum.at(hi, lab, co)
    diag = np.linalg.norm(hi - lo, axis=1)
    fv = np.array([p.vertices[0] for p in me.polygons]); fl = lab[fv]
    hair = np.zeros(len(me.polygons), np.int32)
    if "hair" in me.attributes:
        me.attributes["hair"].data.foreach_get("value", hair)
    hair = hair == 1
    drop = (diag[fl] < small) & ~hair
    if keep_hair and hair.any():
        frac, wide = keep_hair
        drop |= hair & (np.random.default_rng(4).random(k)[fl] > frac)
        hv = np.zeros(len(co), bool); hv[[v for i in np.nonzero(hair)[0] for v in me.polygons[int(i)].vertices]] = True
        ev = np.arange(len(co)); order = np.nonzero(hv)[0]                       # los mechones son pares de vértices seguidos
        first = np.full(k, len(co)); np.minimum.at(first, lab[order], order)
        mate = first[lab[order]] + ((order - first[lab[order]]) ^ 1); ok = (mate < len(co)); ok[ok] &= lab[mate[ok]] == lab[order][ok]
        a, b = order[ok], mate[ok]; mid = (co[a] + co[b]) / 2; new = co.copy(); new[a] = mid + (co[a] - mid) * wide
        me.vertices.foreach_set("co", new.ravel())
    cut(o, drop)
    n = count(o); hn = 0
    if "hair" in o.data.attributes:
        if not hair.any():                                                      # 2 = lentes (enteros hasta el segundo nivel), 3 = casco (solo de cerca)
            q = np.zeros(len(o.data.polygons), np.int32); o.data.attributes["hair"].data.foreach_get("value", q)
            q[q > (3 if tris > 50000 else 2 if tris > 20000 else 0)] = 0; o.data.attributes["hair"].data.foreach_set("value", q)
        h = np.zeros(len(o.data.polygons), np.int32); o.data.attributes["hair"].data.foreach_get("value", h)
        hn = int(sum(len(p.vertices) - 2 for p, q in zip(o.data.polygons, h) if q))
    goal = tris                                                                   # el pelo va aparte: si no, se come los triángulos de la cara
    if n - hn > goal:
        only(o)
        if hn:                                                                  # el pelo no se decima: se separa y se vuelve a unir
            c = o.copy(); c.data = o.data.copy(); S.collection.objects.link(c); cut(c, h == 0); cut(o, h > 0)
        only(o)
        d = o.modifiers.new("d", "DECIMATE"); d.ratio = goal / max(1, n - hn); d.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="d")
        if hn:
            only(o, c); bpy.ops.object.join()
    return count(o)


def count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def finish(o, name):
    """Deja solo lo que va al juego: UV del atlas, color de máscara, un material y el esqueleto."""
    me = o.data
    for u in [u.name for u in me.uv_layers if u.name != "Atlas"]:
        me.uv_layers.remove(me.uv_layers[u])
    for a in ("rest", "piece", "stubble", "hair"):
        if a in me.attributes:
            me.attributes.remove(me.attributes[a])
    me.validate(); o.name = name; me.name = name
    o.parent = rig
    o.modifiers.new("Armature", "ARMATURE").object = rig
    return o


def export(obs, path):
    for o in S.objects:
        o.hide_set(False) if o in obs or o == rig else None
    only(rig, *obs)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False, export_skins=True, export_materials="PLACEHOLDER",
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_yup=True, export_morph=True, export_morph_normal=False, export_tangents=False,
                              export_extras=False, export_def_bones=False)
    print("GLB %-28s %6.1f MB %s" % (os.path.basename(path), os.path.getsize(path) / 1048576, [count(o) for o in obs]), flush=True)


def paint(o, masks):
    """COLOR: r = cinta, g = primer cohete de la espalda, b = segundo. masks: {canal: caras}."""
    me = o.data
    a = me.color_attributes.new("mask", "BYTE_COLOR", "CORNER"); me.color_attributes.active_color = a
    c = np.zeros((len(me.loops), 4), np.float32); c[:, 3] = 1
    for ch, f in masks.items():
        c[loops_of(me, f), ch] = 1
    a.data.foreach_set("color", c.ravel())


def materials_of(me):
    m = np.zeros(len(me.polygons), np.int32); me.polygons.foreach_get("material_index", m)
    return m, [x.name for x in me.materials]


def one_material(o, glass=None):
    me = o.data; me.materials.clear(); me.materials.append(bpy.data.materials.get("Atlas") or bpy.data.materials.new("Atlas"))
    if glass is not None and glass.any():
        me.materials.append(bpy.data.materials.get("Glass") or bpy.data.materials.new("Glass"))
    me.polygons.foreach_set("material_index", glass.astype(np.int32) if glass is not None else np.zeros(len(me.polygons), np.int32))


def levels(src, spec, stem):
    out = []
    for i, (tris, small, hair) in enumerate(spec):
        c = src.copy(); c.data = src.data.copy(); S.collection.objects.link(c)
        simplify(c, tris, small, hair); out.append(finish(c, "%s_LOD%d" % (stem, i)))
    return out


# ---------------------------------------------------------------- cuerpos
def kit(k):
    table = json.load(open(os.path.join(SRC, "loadouts.json")))
    roles = [n for n in table if n.startswith(KIT[k] + "_")]
    body = {r: [p for p in table[r] if not p.startswith(("face_", "beard_", "cover_"))] for r in roles}
    names = sorted({p for r in roles for p in body[r]})
    obs = []
    for i, n in enumerate(names):
        c = copy_piece(bpy.data.objects[n], i)
        unwrap(c, "UVMap" if "UVMap" in c.data.uv_layers else None); obs.append(c)
    full = join(obs, k)
    me = full.data
    ids = np.zeros(len(me.polygons), np.int32); me.attributes["piece"].data.foreach_get("value", ids)
    mi, mn = materials_of(me)
    big = {"jacket": 1., "pants": 1., "vest": 1.05, "helmet": 1.15, "boots": .75, "gloves": 1., "pack": .85, "round": .8, "holster": .8, "nvg": .8, "tape": .7}
    pack(full, 4096, np.array([next((v for q, v in big.items() if n.startswith(q)), .7) for n in names])[ids])
    for i, m in enumerate(me.materials):
        if m.name in TAPE:                                               # la cinta se hornea blanca: el color lo pone el juego
            c = m.copy(); me.materials[i] = c
            next(n for n in c.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            for n in c.node_tree.nodes:
                if n.type == "MIX":
                    n.inputs[6].default_value = (.8, .8, .8, 1)
    tape = np.isin(ids, [i for i, n in enumerate(names) if n.startswith("tape_")])
    if any(n.startswith("pack_medic") for n in names):                    # el distintivo sanitario conserva su color
        for i, m in enumerate(list(me.materials)):
            if m.name.split(".")[0] in TAPE:
                orig = bpy.data.materials[mn[i]]; f = (mi == i) & ~tape
                if f.any():
                    me.materials.append(orig); mi[f] = len(me.materials) - 1
        me.polygons.foreach_set("material_index", mi); mn = [x.name for x in me.materials]
    who = [[r for r in roles if n in body[r]] for n in names]
    groups = [[i for i, w in enumerate(who) if len(w) == len(roles)]] + [[i for i, w in enumerate(who) if len(w) < len(roles) and w[0] == r] for r in roles]
    os.makedirs(os.path.join(OUT, "bodies"), exist_ok=True)
    write_maps(bake_all(full, 4096, groups, k), os.path.join(OUT, "bodies", "kit_" + k))
    glass = np.array([n.startswith("Mat_Glasses_Clear") for n in mn])[mi]
    fine = np.isin(ids, [i for i, n in enumerate(names) if n.startswith(("glasses", "goggles"))])
    me.attributes.new("hair", "INT", "FACE").data.foreach_set("value", fine.astype(np.int32) * 2 + 3 * np.isin(ids, [i for i, n in enumerate(names) if n.startswith("helmet")]))
    paint(full, {0: tape, 1: np.isin(ids, [i for i, n in enumerate(names) if n.startswith("round_1")]), 2: np.isin(ids, [i for i, n in enumerate(names) if n.startswith("round_2")])})
    one_material(full, glass)
    for r in roles:
        c = full.copy(); c.data = full.data.copy(); S.collection.objects.link(c)
        cut(c, ~np.isin(ids, [names.index(p) for p in body[r]]))
        if not (glass & np.isin(ids, [names.index(p) for p in body[r]])).any() and len(c.data.materials) > 1:
            c.data.materials.pop(index=1)
        export(levels(c, [(80000, .004, None), (30000, .010, None), (9000, .025, None), (2600, .06, None), (800, .12, None)], r), os.path.join(OUT, "bodies", r + ".glb"))


# ---------------------------------------------------------------- cabezas
def head(tag):
    parts = [bpy.data.objects[n] for n in ("face_" + tag, "beard_" + tag, "cover_" + tag) if n in bpy.data.objects]
    obs = []
    for i, p in enumerate(parts):
        c = copy_piece(p, i); unwrap(c, "UVFace" if "UVFace" in c.data.uv_layers else None); obs.append(c)
    cover = next((o for o, p in zip(obs, parts) if p.name.startswith("cover")), None)
    if cover:                                                             # la piel tapada por la tela no se dibuja
        from mathutils.bvhtree import BVHTree
        t = BVHTree.FromObject(cover, bpy.context.evaluated_depsgraph_get())
        for o in obs:
            if o != cover:
                hid = np.array([t.ray_cast(v.co - v.normal * .004, v.normal, .030)[0] is not None and t.find_nearest(v.co)[3] < .022 for v in o.data.vertices])
                cut(o, np.array([all(hid[list(p.vertices)]) for p in o.data.polygons]))
    o = join(obs, "head_" + tag); me = o.data
    mi, mn = materials_of(me)
    hair = np.array([n.startswith("Mat_Hair") for n in mn])[mi]
    a = me.attributes.new("hair", "INT", "FACE"); a.data.foreach_set("value", hair.astype(np.int32))
    w = np.array([.55 if "neck" in n else .75 if n.startswith("Mat_Eye") else 1. if n.startswith("Mat_Skin") else .6 for n in mn])[mi]
    strip = .03
    pack(o, 2048, w, hair, strip)
    if hair.any():                                                        # cada mechón toma un tono de la franja
        b = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers["UVFace"].data.foreach_get("uv", b); src = b.reshape(-1, 2).copy()
        d = b.copy(); me.uv_layers["Atlas"].data.foreach_get("uv", d); d = d.reshape(-1, 2)
        li = loops_of(me, hair); d[li, 0] = .02 + .96 * ((np.floor(src[li, 0] * 47) / 47) % 1); d[li, 1] = strip * .5
        me.uv_layers["Atlas"].data.foreach_set("uv", d.ravel())
    px = bake_all(o, 2048, [[0, 1, 2]], tag)
    n = int(2048 * strip * .8)
    if hair.any():
        m = bpy.data.materials[next(x.name for x in o.data.materials if x.name.startswith("Mat_Hair")).split(".")[0]]
        col = next(q for q in m.node_tree.nodes if q.type == "MIX").inputs[6].default_value[:3]
        tone = np.repeat(np.random.default_rng(9).uniform(.72, 1.28, 64), 32)
        lin = np.clip(np.array(col)[None] * tone[:, None], 0, 1)
        px["color"][:n] = np.where(lin <= .0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - .055)[None]
        px["rough"][:n] = .62; px["metal"][:n] = 0; px["ao"][:n] = .85; px["normal"][:n] = (.5, .5, 1)
    os.makedirs(os.path.join(OUT, "heads"), exist_ok=True)
    write_maps(px, os.path.join(OUT, "heads", "head_" + tag), True)
    paint(o, {}); one_material(o)
    export(levels(o, [(36000, 0, None), (11000, 0, (.36, 2.0)), (3000, .004, (.10, 4.)), (900, .012, (.02, 8.)), (300, .03, (.0, 1.))], "head_" + tag), os.path.join(OUT, "heads", "head_%s.glb" % tag))
    bpy.data.objects.remove(o)


# ---------------------------------------------------------------- armas
def weapons(names):
    guns = K.load(SRC); H = K.Holds(SRC); info = {}
    rest = {b.name: b.matrix_local.copy() for b in rig.data.bones}
    for name in names:
        g = guns[name]; G = H.gun_from_hand(name)
        obs = []
        for i, o in enumerate([g] + [c for c in g.children if c.type == "MESH"]):
            part = o.name.split(".")[-1] if o != g else ""
            bone = K.BONE(name, part)
            M = rest[bone] @ G @ (Matrix.Translation(o.location) if o != g else Matrix.Identity(4))
            c = copy_piece(o, i, bone, M)
            if part == "belt":
                k = [v.co.copy() for v in o.data.shape_keys.key_blocks["loose"].data]; base = [v.co.copy() for v in o.data.vertices]
                at = c.data.attributes.new("loose", "FLOAT_VECTOR", "POINT"); at.data.foreach_set("vector", np.array([M.to_3x3() @ (a - b) for a, b in zip(k, base)], np.float32).ravel())
            unwrap(c); obs.append(c)
        o = join(obs, name)
        size = 2048
        pack(o, size, np.ones(len(o.data.polygons)))
        os.makedirs(os.path.join(OUT, "weapons"), exist_ok=True)
        ids = np.zeros(len(o.data.polygons), np.int32); o.data.attributes["piece"].data.foreach_get("value", ids)
        kids = [""] + [c.name.split(".")[-1] for c in g.children if c.type == "MESH"]
        write_maps(bake_all(o, size, [list(range(len(obs)))], name), os.path.join(OUT, "weapons", name))
        paint(o, {1: np.isin(ids, [i for i, q in enumerate(kids) if q == "warhead"])}); one_material(o)      # g = proyectil, para ocultarlo tras el disparo
        spec = [(26000, .0015, None), (9000, .005, None), (2600, .014, None), (700, .035, None), (220, .07, None)]
        out = levels(o, spec, name)
        for l in out[:3]:
            if "loose" in l.data.attributes:
                d = np.zeros(len(l.data.vertices) * 3, np.float32); l.data.attributes["loose"].data.foreach_get("vector", d); d = d.reshape(-1, 3)
                if np.abs(d).max() > 1e-5:
                    l.shape_key_add(name="Basis"); key = l.shape_key_add(name="belt_loose")
                    for v in l.data.vertices:
                        key.data[v.index].co = v.co + Vector(d[v.index])
        for l in out:
            if "loose" in l.data.attributes:
                l.data.attributes.remove(l.data.attributes["loose"])
        export(out, os.path.join(OUT, "weapons", name + ".glb"))
        Y = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
        M = Y @ rest["prop_weapon"] @ G
        info[name] = {"rest": [round(v, 5) for r in (M @ Y.inverted())[:3] for v in r], "points": {c.name.split(".")[-1]: [round(v, 4) for v in Y @ c.location] for c in g.children if c.type == "EMPTY"}}
        json.dump(info[name], open(os.path.join(OUT, "weapons", name + ".json"), "w"), indent=1)
        bpy.data.objects.remove(o)


rig.data.pose_position = "REST"; bpy.context.view_layer.update()
if what == "kit":
    kit(arg)
elif what == "heads":
    for t in arg.split(","):
        head(t)
elif what == "weapons":
    weapons(arg.split(","))
