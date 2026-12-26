# JUG-275 a JUG-277: dibujos (atlas) de la vegetación a partir de los modelos de Poly Haven.
# Uso: blender -b --factory-startup <modelo.blend> --python tools/vegetation_bake.py -- <carpeta de salida> <nombre>
# leafy y pine: cada ramita con hojas del modelo, de arriba y de costado (color y relieve), más ramos enteros para lejos:
#   <nombre>_atlas.png, <nombre>_relief.png y <nombre>_twigs.json (medidas). Los árboles los arma tools/tree_grow.py.
# grass_tall: tiras y manchones vistos desde arriba, hechos con matas reales, algunas secas, y su malla (json + bin).
import bpy, sys, os, json
import numpy as np

OUT, NAME = sys.argv[sys.argv.index("--") + 1:][:2]
TWIGS = {
    "leafy": {"tex": "tree_small_02_leaves", "leaf": "leaves", "twigs": ["tree_small_02_leaves_%s_LOD1" % c for c in "abcd"],
        "boughs": {4: (16, 3.0), 5: (16, 3.0), 7: (46, 5.9)}},
    "pine": {"tex": "pine_sapling_medium_twig", "leaf": "twig", "twigs": ["pine_sapling_medium_twig_%s_LOD1" % c for c in "abcdefg"],
        "boughs": {7: (16, 3.0)}},
}
# Ramos: lugar en el atlas -> (cuántas ramitas, largo en ramitas).
TILE = 512
rng = np.random.default_rng(5)
scene = bpy.context.scene


def arrays_of(obj):
    m = obj.data
    m.calc_loop_triangles()
    n = len(m.loop_triangles)
    co = np.empty(len(m.vertices) * 3, np.float32); m.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    tri = np.empty(n * 3, np.int32); m.loop_triangles.foreach_get("vertices", tri); tri = tri.reshape(-1, 3)
    loops = np.empty(n * 3, np.int32); m.loop_triangles.foreach_get("loops", loops)
    mat = np.empty(n, np.int32); m.loop_triangles.foreach_get("material_index", mat)
    layer = m.uv_layers.get("UVMap") or (m.uv_layers[0] if len(m.uv_layers) else None)
    uv = np.empty(len(m.loops) * 2, np.float32)
    if layer:
        layer.uv.foreach_get("vector", uv)
    else:
        # Las UV del pino vienen como vectores de tres números.
        uv3 = np.empty(len(m.loops) * 3, np.float32)
        m.attributes["UVMap"].data.foreach_get("vector", uv3)
        uv = uv3.reshape(-1, 3)[:, :2].copy()
    return co, tri, uv.reshape(-1, 2)[loops].reshape(-1, 3, 2), mat, [x.name if x else "" for x in m.materials]


def mesh_from(points, tri, uvs, mats, slots, name="tmp"):
    used, inv = np.unique(tri.ravel(), return_inverse=True)
    m = bpy.data.meshes.new(name)
    m.from_pydata(points[used].tolist(), [], inv.reshape(-1, 3).tolist())
    layer = m.uv_layers.new(name="UVMap")
    layer.uv.foreach_set("vector", uvs.astype(np.float32).ravel())
    for s in slots:
        m.materials.append(s)
    m.polygons.foreach_set("material_index", mats.astype(np.int32))
    m.update()
    o = bpy.data.objects.new(name, m)
    scene.collection.objects.link(o)
    return o


def image_like(*words):
    for i in bpy.data.images:
        if all(w in i.name for w in words):
            return i
    return None


def flat_material(diff, alpha, shade=0.55):
    """Color de la textura, sin luz, con las partes hundidas del racimo más oscuras."""
    m = bpy.data.materials.new("flat"); m.use_nodes = True
    t = m.node_tree; t.nodes.clear()
    out = t.nodes.new("ShaderNodeOutputMaterial"); em = t.nodes.new("ShaderNodeEmission")
    tex = t.nodes.new("ShaderNodeTexImage"); tex.image = diff
    ao = t.nodes.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 0.5; ao.samples = 8
    ramp = t.nodes.new("ShaderNodeMapRange"); ramp.inputs["To Min"].default_value = shade
    t.links.new(ao.outputs["AO"], ramp.inputs["Value"])
    mul = t.nodes.new("ShaderNodeVectorMath"); mul.operation = "SCALE"
    t.links.new(tex.outputs["Color"], mul.inputs[0]); t.links.new(ramp.outputs[0], mul.inputs["Scale"])
    t.links.new(mul.outputs[0], em.inputs["Color"])
    last = em
    if alpha is not None:
        alpha.colorspace_settings.name = "Non-Color"
        at = t.nodes.new("ShaderNodeTexImage"); at.image = alpha
        tr = t.nodes.new("ShaderNodeBsdfTransparent"); mix = t.nodes.new("ShaderNodeMixShader")
        t.links.new(at.outputs["Color"], mix.inputs[0]); t.links.new(tr.outputs[0], mix.inputs[1]); t.links.new(em.outputs[0], mix.inputs[2])
        last = mix
    t.links.new(last.outputs[0], out.inputs["Surface"])
    return m


def relief_material(alpha):
    """La normal vista desde la tarjeta, como color (para que cada hoja reciba la luz distinta)."""
    m = bpy.data.materials.new("relief"); m.use_nodes = True
    t = m.node_tree; t.nodes.clear()
    out = t.nodes.new("ShaderNodeOutputMaterial"); em = t.nodes.new("ShaderNodeEmission"); geo = t.nodes.new("ShaderNodeNewGeometry")
    mul = t.nodes.new("ShaderNodeVectorMath"); mul.operation = "MULTIPLY_ADD"
    mul.inputs[1].default_value = (0.5,) * 3; mul.inputs[2].default_value = (0.5,) * 3
    t.links.new(geo.outputs["Normal"], mul.inputs[0]); t.links.new(mul.outputs[0], em.inputs["Color"])
    last = em
    if alpha is not None:
        at = t.nodes.new("ShaderNodeTexImage"); at.image = alpha
        tr = t.nodes.new("ShaderNodeBsdfTransparent"); mix = t.nodes.new("ShaderNodeMixShader")
        t.links.new(at.outputs["Color"], mix.inputs[0]); t.links.new(tr.outputs[0], mix.inputs[1]); t.links.new(em.outputs[0], mix.inputs[2])
        last = mix
    t.links.new(last.outputs[0], out.inputs["Surface"])
    return m


def setup_render(size):
    for o in list(scene.objects):
        bpy.data.objects.remove(o)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam)
    cam.data.type = "ORTHO"; cam.data.ortho_scale = 2.0; cam.location = (0, 0, 20); cam.data.clip_end = 100
    scene.camera = cam
    scene.render.engine = "CYCLES"; scene.cycles.samples = 48; scene.cycles.use_denoising = False
    prefs = bpy.context.preferences.addons["cycles"].preferences; prefs.compute_device_type = "OPTIX"; prefs.get_devices()
    for d in prefs.devices:
        d.use = True
    scene.cycles.device = "GPU"; scene.cycles.transparent_max_bounces = 32
    scene.render.film_transparent = True; scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = size; scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"; scene.render.image_settings.color_mode = "RGBA"


def shoot(obj, view="Standard"):
    scene.view_settings.view_transform = view
    path = os.path.join(OUT, "_tile_%s.png" % NAME)
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(px)
    bpy.data.images.remove(img); os.remove(path)
    m = obj.data; bpy.data.objects.remove(obj); bpy.data.meshes.remove(m)
    return px.reshape(h, w, 4)


def bleed(px, steps=24):
    """Extiende el color de las hojas hacia lo transparente (si no, los bordes salen negros de lejos)."""
    rgb, known = px[..., :3].copy(), px[..., 3] > 0.35
    mean = rgb[known].mean(0)
    for _ in range(steps):
        acc, cnt = np.zeros_like(rgb), np.zeros(known.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            k = np.roll(known, (dy, dx), (0, 1)); acc += np.roll(rgb, (dy, dx), (0, 1)) * k[..., None]; cnt += k
        new = (~known) & (cnt > 0)
        rgb[new] = acc[new] / cnt[new][:, None]; known |= new
    rgb[~known] = mean
    return np.dstack([rgb, px[..., 3]])


def save_atlas(px, path):
    h, w = px.shape[:2]
    img = bpy.data.images.new("atlas", w, h, alpha=True); img.alpha_mode = "STRAIGHT"
    img.pixels.foreach_set(px.astype(np.float32).ravel()); img.filepath_raw = path; img.file_format = "PNG"; img.save()


class Writer:
    def __init__(self):
        self.blob = bytearray(); self.meta = {}

    def add(self, key, a, kind):
        a = np.ascontiguousarray(a, np.float32 if kind == "f" else np.int32)
        self.meta[key] = {"at": len(self.blob), "bytes": a.nbytes, "kind": kind}
        self.blob += a.tobytes()

    def save(self, extra):
        open(os.path.join(OUT, NAME + ".bin"), "wb").write(self.blob)
        json.dump({"arrays": self.meta, **extra}, open(os.path.join(OUT, NAME + ".json"), "w"), indent=1)


def bough(sources, count, length, leaf_size):
    """Un ramo: ramitas reales a los dos lados de una vara que crece hacia +Y, casi plano."""
    pos, tris, uvs, ms, at = [], [], [], [], 0
    def put(c2, t2, u2, m2):
        nonlocal at
        pos.append(c2); tris.append(t2 + at); uvs.append(u2); ms.append(m2); at += len(c2)
    def rod(a, b, thick):
        d = (b - a) / np.linalg.norm(b - a); s = np.cross(d, [0, 0, 1.0]); s /= np.linalg.norm(s); n = np.cross(s, d)
        ring = [a + s * thick, a + n * thick, a - s * thick, a - n * thick, b]
        put(np.array(ring), np.array([[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]]), np.zeros((4, 3, 2)), np.ones(4, int))
    bend = rng.normal(0, 0.12)
    spine = lambda s: np.array([bend * s * s, s, -0.12 * s * s]) * length
    rod(spine(0), spine(1), length * 0.008)
    for i in range(count):
        s = 0.12 + 0.86 * i / max(count - 1, 1); sign = 1 if i % 2 else -1
        turn = sign * (0.35 + 0.75 * (1 - s)) * rng.uniform(0.7, 1.25)
        reach = length * 0.42 * np.sin(np.pi * min(0.25 + 0.7 * s, 1)) * rng.uniform(0.1, 1.0)
        go = np.array([np.sin(turn), np.cos(turn), rng.normal(-0.1, 0.2)])
        root = spine(s); base = root + go * reach
        if reach > length * 0.08:
            rod(root, base, length * 0.004)
        c2, t2, u2, m2 = sources[rng.integers(len(sources))]
        mid = (c2.max(0) + c2.min(0)) / 2; axis = np.array([mid[0], mid[1], 0]); axis /= np.linalg.norm(axis)
        local = np.stack([np.cross(axis, [0, 0, 1.0]), axis, [0, 0, 1.0]])
        y = go / np.linalg.norm(go); x = np.cross(y, [rng.normal(0, 0.3), 0, 1.0]); x /= np.linalg.norm(x)
        world = np.stack([x, y, np.cross(x, y)])
        put(c2 @ (local.T @ world) * leaf_size * rng.uniform(0.85, 1.15) + base, t2, u2, m2)
    return np.concatenate(pos), np.concatenate(tris), np.concatenate(uvs), np.concatenate(ms)


def bake_twigs(spec):
    # Dibujo de cada clase de ramita: de arriba y de costado (color y relieve).
    alpha = image_like(spec["tex"], "alpha")
    paint = {"leaf": flat_material(image_like(spec["tex"], "diff"), alpha, 0.62)}
    bark = image_like("branch", "diff") or image_like("bark_diff") or image_like("trunk", "diff")
    paint["wood"] = flat_material(bark, None, 0.5)
    relief = {"leaf": relief_material(alpha), "wood": relief_material(None)}
    sources = []
    for name in spec["twigs"]:
        full = bpy.data.objects.get(name.replace("LOD1", "LOD0"))
        if full is None or full.type != "MESH":
            full = bpy.data.objects[name]
        c2, t2, u2, m2, n2 = arrays_of(full)
        sources.append((c2, t2, u2, np.array([0 if spec["leaf"] in n2[k] else 1 for k in m2])))
    twig = np.mean([np.ptp(s[0], 0)[:2].max() for s in sources])
    places = dict(enumerate(sources))
    for place, (count, length) in spec["boughs"].items():
        places[place] = bough(sources, count, twig * length, 1.0)
    setup_render(TILE)
    atlas = np.zeros((TILE * 4, TILE * 4, 4), np.float32); bumps = atlas.copy(); bumps[:] = (0.5, 0.5, 1, 1)
    boxes = {}
    for kind, (c2, t2, u2, m2) in places.items():
        mid, half = (c2.max(0) + c2.min(0)) / 2, (c2.max(0) - c2.min(0)) / 2 * 1.02
        boxes[str(kind)] = {"mid": mid.tolist(), "half": half.tolist()}
        r = (c2 - mid) / half
        for v, axes in enumerate(((r[:, 0], r[:, 1], r[:, 2]), (r[:, 1], r[:, 2], r[:, 0]))):
            tile = kind * 2 + v; y, x = (3 - tile // 4) * TILE, tile % 4 * TILE
            for sheet, mats, view in ((atlas, paint, "Standard"), (bumps, relief, "Raw")):
                px = bleed(shoot(mesh_from(np.stack(axes, 1), t2, u2, m2, [mats["leaf"], mats["wood"]]), view))
                if view == "Raw":
                    px[..., 3] = 1
                sheet[y:y + TILE, x:x + TILE] = px
    save_atlas(atlas, os.path.join(OUT, NAME + "_atlas.png")); save_atlas(bumps, os.path.join(OUT, NAME + "_relief.png"))
    json.dump(boxes, open(os.path.join(OUT, NAME + "_twigs.json"), "w"))
    print("@@", NAME, "ramita", round(float(twig), 3), {k: np.round(np.array(b["half"]) * 2, 2).tolist() for k, b in boxes.items()})


GRASS_WIDE = 1.2   # ancho de una tira y de un manchón (m)
GRASS_TALL = 0.6   # alto que entra en una tira (m)


def bake_grass():
    """Césped: seis tiras de costado y dos manchones de arriba, con matas de las dos especies (algunas secas)."""
    other = os.path.join(os.path.dirname(bpy.data.filepath), "..", "grass_medium_02_1k.blend", "grass_medium_02_1k.blend")
    with bpy.data.libraries.load(os.path.abspath(other)) as (have, get):
        get.objects = ["grass_medium_02_%s" % c for c in "abcde"]
    mats, kinds = {}, []
    for species in ("grass_medium_01", "grass_medium_02"):
        images = [i for i in bpy.data.images if species in i.name]
        cut = [i for i in images if "_alpha" in i.name][0]
        for dry in (False, True):
            mats[species, dry] = flat_material([i for i in images if "_diff" in i.name and ("dry" in i.name) == dry][0], cut, 0.4)
    slots = list(mats.values()); order = list(mats.keys())
    one = "grass_medium_01_%s_LOD2"
    # Mata, cuántas de cada cien, escala.
    menu = [(one % "large_a", 14, 1.5), (one % "large_b", 14, 1.6), (one % "large_c", 12, 1.5), (one % "mid_a", 14, 1.7), (one % "mid_b", 12, 1.7),
        (one % "mid_c", 10, 1.7), (one % "tall_a", 6, 1.45), (one % "tall_b", 5, 1.5), ("grass_medium_02_c", 5, 1.5), ("grass_medium_02_d", 4, 1.5), ("grass_medium_02_e", 4, 1.15)]
    for name, share, size in menu:
        c2, t2, u2, _, _ = arrays_of(bpy.data.objects[name])
        kinds.append((c2, t2, u2, name[:15], share, size))
    odds = np.array([k[4] for k in kinds], float); odds /= odds.sum()

    def scatter(count, wide, deep, round_patch):
        pos, tris, uvs, ms, at = [], [], [], [], 0
        for _ in range(count):
            c2, t2, u2, species, _, size = kinds[rng.choice(len(kinds), p=odds)]
            size *= rng.uniform(0.7, 1.15); yaw = rng.random() * 6.283
            x, y = rng.uniform(-1, 1) * wide, rng.uniform(-1, 1) * deep
            if round_patch:
                r = min(abs(rng.normal(0, 0.5)), 1.0) * wide; a = rng.random() * 6.283; x, y = r * np.cos(a), r * np.sin(a)
            size *= 1.0 - 0.45 * (abs(x) / wide) ** 3
            c, sn = np.cos(yaw), np.sin(yaw)
            pos.append(np.column_stack([(c2[:, 0] * c - c2[:, 1] * sn) * size + x, (c2[:, 0] * sn + c2[:, 1] * c) * size + y, c2[:, 2] * size]))
            tris.append(t2 + at); at += len(c2); uvs.append(u2)
            ms.append(np.full(len(t2), order.index((species, rng.random() < 0.3))))
        return np.concatenate(pos), np.concatenate(tris), np.concatenate(uvs), np.concatenate(ms)

    setup_render(512)
    atlas = np.zeros((2048, 1024, 4), np.float32)
    half = GRASS_WIDE / 2
    for i in range(6):
        scene.render.resolution_x, scene.render.resolution_y = 512, 256
        p, t, u, m = scatter(24, half * 0.82, 0.1, False)
        view = np.column_stack([p[:, 0] / half, p[:, 2] / GRASS_TALL - 0.5, -p[:, 1]])
        y, x = 2048 - 256 * (i // 2 + 1), 512 * (i % 2)
        atlas[y:y + 256, x:x + 512] = bleed(shoot(mesh_from(view, t, u, m, slots)))
    scene.render.resolution_x = scene.render.resolution_y = 512
    for i in range(2):
        p, t, u, m = scatter(85, half * 0.85, 0, True)
        atlas[2048 - 768 - 512:2048 - 768, 512 * i:512 * (i + 1)] = bleed(shoot(mesh_from(p / [half, half, 1], t, u, m, slots)))
    atlas = atlas[2048 - 1280:]
    save_atlas(atlas, os.path.join(OUT, NAME + "_atlas.png"))
    w = Writer()
    for level, strips in enumerate((9, 5)):
        P, N, U, H, index = [], [], [], [], []
        for i in range(strips):
            a = np.pi * (i + rng.uniform(-0.3, 0.3)) / strips
            side, out = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)]) * (1 if i % 2 else -1)
            mid = out * rng.uniform(-0.15, 0.4); lean = out * GRASS_TALL * rng.uniform(0.1, 0.45); k = rng.uniform(0.8, 1.05)
            tile = i % 6; x0, y0 = 0.5 * (tile % 2), 0.2 * (tile // 2)
            P += [mid - side * half, mid + side * half, mid + side * half + (lean + [0, GRASS_TALL, 0]) * k, mid - side * half + (lean + [0, GRASS_TALL, 0]) * k]
            U += [[x0 + 0.002, y0 + 0.198], [x0 + 0.498, y0 + 0.198], [x0 + 0.498, y0 + 0.002], [x0 + 0.002, y0 + 0.002]]
            H += [0, 0, 1, 1]
        for i, y in enumerate((0.07, 0.17) if level == 0 else (0.11,)):
            s = half * (1.0 if i == 0 else 0.85)
            P += [np.array(q) for q in ((-s, y, -s), (s, y, -s), (s, y, s), (-s, y, s))]
            U += [[0.5 * i + 0.002, 0.998], [0.5 * i + 0.498, 0.998], [0.5 * i + 0.498, 0.602], [0.5 * i + 0.002, 0.602]]
            H += [0.45 + 0.2 * i] * 4
        for q in range(len(P) // 4):
            index += [4 * q + j for j in (0, 2, 1, 0, 3, 2)]
        w.add("pos%d" % level, np.array(P), "f"); w.add("uv%d" % level, np.array(U), "f"); w.add("tall%d" % level, np.array(H, float), "f"); w.add("index%d" % level, np.array(index), "i")
        print("@@", NAME, "nivel", level, len(index) // 3)
    w.save({"kind": "grass", "height": GRASS_TALL})


os.makedirs(OUT, exist_ok=True)
if NAME in TWIGS:
    bake_twigs(TWIGS[NAME])
elif NAME == "grass_tall":
    bake_grass()
print("@@ listo", NAME)
