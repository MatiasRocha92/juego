"""JUG-337: textura del Bradley M3A3 y de su blindaje añadido, horneada en Blender (placa de video).

  blender --background --factory-startup --python-exit-code 1 --python tools/texture_bradley.py -- [vehicle|kit|track] [reuse]

`reuse`: usa las medidas horneadas de la vez anterior (logs/bake_bradley/); sirve si solo cambió la pintura.

Entrada: source/bradley_m3a3_untextured.glb y source/armor_kit_raw.glb. Salida: bradley_m3a3.glb y armor_kit.glb con un atlas
propio (color, ORM, normales y luces). Las formas y los nodos no cambian; solo las UV y el material. Todo es procedural: la
pintura sale de medidas de la propia malla (posición, bordes, huecos). Las fotos se usaron solo como guía de cómo se gasta.
Convive con los colores del modelo original (faros, goma, interior), que se pasan al atlas nuevo.
"""
import math
import os
import sys
import time

import bpy
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DIR = os.path.join(ROOT, "assets", "vehicles", "blue", "bradley_m3a3")
TRACK = "track" in sys.argv
KIT = "kit" in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else False
REUSE = "reuse" in sys.argv
CACHE = os.path.join(ROOT, "logs", "bake_bradley", "kit" if KIT else "track" if TRACK else "vehicle")
START = time.time()
SIZE = 2048 if KIT else 512 if TRACK else 4096
SWATCH = 0.06     # franja de abajo del atlas del blindaje: acero de las rejas (compartida por todos los barrotes)
KINDS = {"Hull": 1, "Turret": 2, "Ramp": 3, "Interior": 4, "InteriorCeiling": 4, "Gun": 6, "GunBarrel": 6, "TowLauncher": 7}


def srgb(c):
    return np.array([(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c], np.float32)


GREEN, DARK, BROWN = srgb((0.33, 0.37, 0.255)), srgb((0.20, 0.235, 0.185)), srgb((0.37, 0.305, 0.215))
SAND, DUST, MUD = srgb((0.63, 0.54, 0.385)), srgb((0.53, 0.465, 0.35)), srgb((0.30, 0.24, 0.17))
METAL, PRIMER, RUST = srgb((0.46, 0.45, 0.43)), srgb((0.27, 0.17, 0.12)), srgb((0.36, 0.19, 0.09))


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t[:, None]


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(DIR, "source", "armor_kit_raw.glb" if KIT else "track_link_untextured.glb" if TRACK else "bradley_m3a3_untextured.glb"))
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        layers = o.data.uv_layers
        if KIT:
            layers[1].name = "Piece"      # el importador le cambia el nombre
        old = layers.new(name="old", do_init=False)
        values = np.empty(len(o.data.loops) * 2, np.float32)
        layers[0].data.foreach_get("uv", values)
        old.data.foreach_set("uv", values)
        layers.active_index = 0
        layers[0].active_render = True
        o.pass_index = 10 if KIT else 8 if TRACK else KINDS.get(o.name, 5)
    return meshes


def note(*what):
    print("[TEX] %5.0f s" % (time.time() - START), *what, flush=True)


def unwrap(meshes):
    """UV nuevas, sin superponer; con `reuse`, las guardadas (las medidas van con ellas)."""
    os.makedirs(CACHE, exist_ok=True)
    if REUSE:
        for o in meshes:
            o.data.uv_layers[0].data.foreach_set("uv", np.load(os.path.join(CACHE, "uv_%s.npy" % o.name)))
        return [o for o in meshes if not o.name.startswith("Open")]
    solid = make_uv(meshes)
    for o in meshes:
        values = np.empty(len(o.data.loops) * 2, np.float32)
        o.data.uv_layers[0].data.foreach_get("uv", values)
        np.save(os.path.join(CACHE, "uv_%s.npy" % o.name), values)
    note("UV listas")
    return solid


def joined(solid):
    """Copias unidas por grupo (cada pasada cuesta por objeto). Los grupos no se tapan la luz entre sí: la torreta gira y la
    rampa se abre. «kind» guarda qué era cada cara."""
    if KIT:
        key = lambda o: o.name == "KitTurret"
    else:
        key = lambda o: {1: 1, 3: 1, 2: 2, 6: 2, 7: 2, 4: 4, 5: 5, 8: 8}[o.pass_index]
    groups = {}
    for o in solid:
        c = o.copy()
        c.data = o.data.copy()
        bpy.context.scene.collection.objects.link(c)
        c.matrix_world = o.matrix_world
        a = c.data.attributes.new("kind", "FLOAT", "POINT")
        a.data.foreach_set("value", np.full(len(c.data.vertices), o.pass_index, np.float32))
        groups.setdefault(key(o), []).append(c)
    out = []
    for group in groups.values():
        bpy.ops.object.select_all(action="DESELECT")
        for c in group:
            c.select_set(True)
        bpy.context.view_layer.objects.active = group[0]
        bpy.ops.object.join()
        out.append(group[0])
    return out


def make_uv(meshes):
    solid = [o for o in meshes if not o.name.startswith("Open")]
    bpy.ops.object.select_all(action="DESELECT")
    for o in solid:
        o.select_set(True)
    bpy.context.view_layer.objects.active = solid[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=2.5 / SIZE, margin_method="FRACTION", area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    if not KIT:
        return solid
    for o in meshes:
        data = o.data.uv_layers[0].data
        if o in solid:
            for l in data:
                l.uv = (l.uv[0], SWATCH + l.uv[1] * (1 - SWATCH))
            continue
        for p in o.data.polygons:
            v = [o.data.vertices[i].co for i in p.vertices]
            edges = [(v[(i + 1) % len(v)] - v[i]) for i in range(len(v))]
            along = max(edges, key=lambda e: e.length).normalized()
            across = p.normal.cross(along)
            shift = (p.index * 0.37) % 0.6
            base = (shift + (v[0].dot(along) * 0.2) % 0.3)
            for l, c in zip(p.loop_indices, v):
                d = c - v[0]
                data[l].uv = (0.02 + base + d.dot(along) * 0.35, SWATCH * (0.5 + max(-0.4, min(0.4, d.dot(across) * 4))))
    return solid


class Baker:
    """Hornea pasadas de emisión: cada una es un color por punto de la superficie."""

    def __init__(self, solid):
        self.solid = solid
        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == "OPTIX"
        scene.cycles.device = "GPU"
        scene.render.bake.margin = 4
        scene.view_settings.view_transform = "Standard"
        self.source = solid[0].data.materials[0]
        self.textures = {n.label or n.name: n.image for n in self.source.node_tree.nodes if n.type == "TEX_IMAGE"} if self.source.node_tree else {}
        self.mat = bpy.data.materials.new("Bake")
        self.mat.use_nodes = True
        self.nt = self.mat.node_tree
        self.nt.nodes.clear()
        self.out = self.nt.nodes.new("ShaderNodeOutputMaterial")
        self.emit = self.nt.nodes.new("ShaderNodeEmission")
        self.nt.links.new(self.emit.outputs[0], self.out.inputs[0])
        self.target = self.nt.nodes.new("ShaderNodeTexImage")
        self.image = bpy.data.images.new("bake", SIZE, SIZE, alpha=True, float_buffer=True)
        self.image.colorspace_settings.name = "Non-Color"
        self.target.image = self.image
        self.nt.nodes.active = self.target
        for o in solid:
            o.data.materials.clear()
            o.data.materials.append(self.mat)

    def node(self, kind, **props):
        n = self.nt.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def link(self, a, b):
        self.nt.links.new(a, b)

    def run(self, socket, samples=1, groups=None):
        self.passes = getattr(self, "passes", 0) + 1
        path = os.path.join(CACHE, "pass_%02d.npy" % self.passes)
        if REUSE:
            return np.load(path).astype(np.float32)
        values = self.bake(socket, samples, groups)
        np.save(path, values)
        note("pasada", self.passes)
        return values

    def bake(self, socket, samples, groups):
        self.link(socket, self.emit.inputs[0])
        bpy.context.scene.cycles.samples = samples
        self.image.pixels.foreach_set(np.zeros(SIZE * SIZE * 4, np.float32))
        for group in groups or [self.solid]:
            for o in self.solid:
                o.hide_render = o not in group
                o.select_set(o in group)
            bpy.context.view_layer.objects.active = group[0]
            bpy.ops.object.bake(type="EMIT", use_clear=False, margin=4)
        px = np.empty(SIZE * SIZE * 4, np.float32)
        self.image.pixels.foreach_get(px)
        return px.reshape(-1, 4)[:, :3].copy()

    def noise(self, scale, detail, stretch=(1, 1, 1), offset=0.0):
        geo = self.node("ShaderNodeNewGeometry")
        mapping = self.node("ShaderNodeMapping")
        scale *= 6 if TRACK else 1      # un eslabón mide 15 cm
        mapping.inputs["Scale"].default_value = [scale * s for s in stretch]
        mapping.inputs["Location"].default_value = [offset] * 3
        self.link(geo.outputs["Position"], mapping.inputs[0])
        n = self.node("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = 1.0
        n.inputs["Detail"].default_value = detail
        self.link(mapping.outputs[0], n.inputs["Vector"])
        return n.outputs[0]

    def pack(self, *sockets):
        c = self.node("ShaderNodeCombineXYZ")
        for i, s in enumerate(sockets):
            self.link(s, c.inputs[i])
        return c.outputs[0]


def disc(a, b, r):
    """Alto de un tornillo de radio `r` según la distancia a su centro (a, b)."""
    return 1 - step(r * 0.75, r, np.sqrt(a * a + b * b))


def cell(x, pitch, start=0.0):
    return (x - start + pitch / 2) % pitch - pitch / 2


def main():
    meshes = load()
    solid = unwrap(meshes)
    # El color viejo, por la UV vieja.
    copies = joined(solid)
    for o in meshes:
        o.hide_render = True
    b = Baker(copies)
    images = {i.name: i for i in bpy.data.images}
    uv_old = b.node("ShaderNodeUVMap", uv_map="old")

    def old(part):
        i = next((v for k, v in images.items() if part in k), None)
        n = b.node("ShaderNodeTexImage", interpolation="Closest" if KIT else "Linear")
        n.image = i
        b.link(uv_old.outputs[0], n.inputs[0])
        return n
    geo = b.node("ShaderNodeNewGeometry")
    info = b.node("ShaderNodeAttribute", attribute_name="kind")
    one = b.node("ShaderNodeValue")
    one.outputs[0].default_value = 1.0
    if KIT:
        piece = b.node("ShaderNodeUVMap", uv_map="Piece")
        split = b.node("ShaderNodeSeparateXYZ")
        b.link(piece.outputs[0], split.inputs[0])
        ids = b.run(b.pack(info.outputs["Fac"], split.outputs[0], one.outputs[0]))
        kit_uv = b.run(uv_old.outputs[0])      # la UV vieja dice de qué es la pieza
        color = emission = alpha = None
    else:
        tex = old("color")
        ids = b.run(b.pack(info.outputs["Fac"], tex.outputs["Alpha"], one.outputs[0]))
        color = b.run(tex.outputs[0])
        emission = b.run(old("emission").outputs[0])
    mask = ids[:, 2] > 0.5
    P = b.run(geo.outputs["Position"])[mask]
    N = b.run(geo.outputs["Normal"])[mask]
    bevel = b.node("ShaderNodeBevel", samples=8)
    bevel.inputs["Radius"].default_value = 0.012
    dot = b.node("ShaderNodeVectorMath", operation="DOT_PRODUCT")
    b.link(bevel.outputs[0], dot.inputs[0])
    b.link(geo.outputs["Normal"], dot.inputs[1])
    edge = 1 - np.abs(b.run(dot.outputs["Value"], 24)[mask, 0])
    ao_node = b.node("ShaderNodeAmbientOcclusion", samples=16)
    ao_node.inputs["Distance"].default_value = 0.35
    groups = [[o] for o in copies]
    ao = b.run(ao_node.outputs["AO"], 12, groups)[mask, 0]
    n1 = b.run(b.pack(b.noise(0.75, 2.0, offset=3.1), b.noise(5.0, 6.0, offset=9.0), b.noise(38.0, 4.0)))[mask]
    n2 = b.run(b.pack(b.noise(1.0, 4.0, (16, 16, 0.8), 5.0), b.noise(170.0, 2.0), b.noise(1.7, 4.0, offset=21.0)))[mask]
    camo, grunge, chip_n = n1.T
    streak, fine, blot = n2.T
    kind = np.round(ids[mask, 0]).astype(int)
    x, y, z = P.T          # Blender: z arriba, y = −z de Godot
    nx, ny, nz = N.T
    note("texels", mask.sum(), "de", len(mask))

    height = np.zeros(len(x), np.float32)      # m
    if KIT:
        u_old = kit_uv[mask]
        steel = np.abs(u_old[:, 0] - 76 / 512) < 0.004
        dark = (np.abs(u_old[:, 0] - 156 / 512) < 0.004) & (np.abs(u_old[:, 1] - 344 / 512) < 0.01)
        lens = np.abs(u_old[:, 0] - 12 / 512) < 0.004
        number = np.floor(ids[mask, 1] * 2048)
        # Cada ladrillo, con su tono; alguno repuesto en verde.
        rnd = lambda k: np.modf(np.abs(np.sin(number * 12.9898 + k + np.round(x) * 7.1) * 43758.5453))[0].astype(np.float32)
        base = np.tile(SAND, (len(x), 1)) * (0.84 + 0.30 * rnd(1.0))[:, None]
        green = (number < 0.5) | (rnd(4.0) > 0.86)
        base[green] = GREEN
        base[steel] *= 0.72
        base[dark] = srgb((0.045, 0.05, 0.055))
        base[lens] = srgb((0.62, 0.70, 0.72))
        paint = ~(dark | lens)
        rough = np.where(dark | lens, 0.12, 0.82).astype(np.float32)
        emis = None
    else:
        c = color[mask]
        lum = c.mean(1)
        spread = c.max(1) - c.min(1)
        glow = emission[mask]
        lit = glow.max(1) > 0.02
        paint = (kind != 4) & ~lit & (spread < 0.03) & (lum > 0.022) & (lum < 0.2) & (kind != 6)
        gun = (kind == 6)
        base = c.copy()
        tone = np.clip(lum / 0.058, 0.55, 1.5) ** 0.5     # lo que el modelo tenía más claro u oscuro, sigue
        body = np.tile(GREEN, (len(x), 1))
        body = mix(body, BROWN, step(0.535, 0.55, camo + 0.03 * (grunge - 0.5)))
        body = mix(body, DARK, step(0.455, 0.44, blot + 0.03 * (grunge - 0.5)))
        base[paint] = (body * tone[:, None])[paint]
        base[gun] = srgb((0.17, 0.17, 0.165))
        if TRACK:      # acero sin pintar, con óxido y tierra; el taco de goma, oscuro
            base[:] = srgb((0.25, 0.225, 0.20)) * tone[:, None]
        rough = np.where(paint, 0.84, 0.7).astype(np.float32)
        # Tornillos y juntas de las placas del costado y del glacis, como en el M2A2/A3 real.
        side = paint & (kind == 1) & (np.abs(nx) > 0.95) & (np.abs(x) > 1.5)
        bolt = disc(cell(y, 0.30, 0.1), cell(z, 0.235, 1.06), 0.017) * side
        glacis = paint & (kind == 1) & (nz > 0.5) & (ny > 0.3)
        slope = z * 0.85 - y * 0.52
        bolt = np.maximum(bolt, disc(cell(x, 0.26, 0.05), cell(slope, 0.24, 0.02), 0.015) * glacis)
        plate = paint & (kind == 2) & (np.abs(nz) < 0.85)
        around = np.where(np.abs(nx) > np.abs(ny), y, x)
        bolt = np.maximum(bolt, disc(cell(around, 0.24, 0.0), cell(z, 0.20, 2.14), 0.014) * plate)
        height += bolt * 0.007
        seam = np.where(side, np.minimum(np.abs(np.abs(y) - 1.0), np.abs(cell(z, 0.47, 0.96))), 1.0)
        height -= (1 - step(0.002, 0.006, seam)) * 0.004
        base *= (1 - 0.45 * (1 - step(0.003, 0.012, seam)) * side)[:, None]
        ring = side & (bolt < 0.05)
        near = disc(cell(y, 0.30, 0.1), cell(z, 0.235, 1.06), 0.03) * ring
        base *= (1 - 0.35 * near)[:, None]

    # --- gasto, igual para todo lo pintado
    w = paint.astype(np.float32)
    base *= (0.86 + 0.28 * grunge)[:, None]
    base = mix(base, base * 1.25 + 0.012, w * step(0.5, 0.72, grunge) * 0.5)                      # pintura descolorida
    # bordes: primero imprimación, después metal
    worn = step(0.02, 0.16, edge) * step(0.44, 0.60, chip_n * 0.6 + grunge * 0.4)
    spots = step(0.69, 0.73, chip_n) * step(0.52, 0.66, grunge)
    chips = np.maximum(worn, spots) * w
    base = mix(base, PRIMER, chips * 0.75)
    bare = step(0.05, 0.22, edge) * step(0.52, 0.64, chip_n) * w
    base = mix(base, METAL, bare * 0.85)
    height -= np.maximum(chips, bare) * 0.0008
    # chorreado de lluvia y óxido en las caras paradas
    wall = step(0.75, 0.35, np.abs(nz))
    base = mix(base, base * 0.55, w * wall * step(0.55, 0.72, streak) * 0.55)
    base = mix(base, DUST, w * wall * step(0.58, 0.76, 1 - streak) * 0.22)
    base = mix(base, RUST, w * step(0.60, 0.74, streak) * step(0.56, 0.68, blot) * 0.5)
    # polvo en lo que mira arriba y en los huecos; barro de abajo hacia arriba
    inside = (kind == 4) if not KIT else np.zeros(len(x), bool)
    hollow = step(0.80, 0.35, ao)
    base = mix(base, MUD * 0.8, hollow * 0.55 * ~inside)
    dusty = step(0.45, 0.95, nz) * (0.22 + 0.45 * step(0.42, 0.70, grunge)) * ~inside
    base = mix(base, DUST, dusty * 0.75)
    line = 0.95 + 0.55 * (blot - 0.5) + 0.35 * (grunge - 0.5)
    mud = step(line + 0.25, line - 0.45, z) * ~inside * (0.45 if TRACK else 1)
    base = mix(base, DUST * 0.8, mud * 0.55)
    splash = step(0.52, 0.60, grunge * 0.65 + chip_n * 0.35) * step(line + 0.5, line - 0.4, z) * ~inside
    base = mix(base, MUD, splash * 0.8)
    height += splash * 0.0015 + (fine - 0.5) * 0.0005 * w + (chip_n - 0.5) * 0.0006 * w
    base *= (1.25 * (0.68 + 0.32 * ao))[:, None]      # el juego ya oscurece los huecos por su cuenta
    if not KIT:
        base[lit] = color[mask][lit]
    rough = rough + (0.95 - rough) * np.maximum(np.maximum(dusty, mud), splash)
    rough = np.clip(rough - 0.32 * bare + 0.10 * (fine - 0.5), 0.1, 1.0)
    metal = np.clip(bare * 0.55, 0, 1) * (1 - splash)

    # --- normales: la pendiente del alto en el espacio del atlas
    full = np.zeros(SIZE * SIZE, np.float32)
    full[mask] = height
    H = full.reshape(SIZE, SIZE)
    M = mask.reshape(SIZE, SIZE)
    pos = np.zeros((SIZE * SIZE, 3), np.float32)
    pos[mask] = P
    pos = pos.reshape(SIZE, SIZE, 3)

    def slope_of(axis):
        d = np.roll(H, -1, axis) - np.roll(H, 1, axis)
        dist = np.linalg.norm(np.roll(pos, -1, axis) - np.roll(pos, 1, axis), axis=2)
        ok = M & np.roll(M, -1, axis) & np.roll(M, 1, axis) & (dist < 0.03) & (dist > 1e-5)
        return np.where(ok, d / np.maximum(dist, 1e-5), 0)
    sx, sy = np.clip(slope_of(1), -1.2, 1.2), np.clip(slope_of(0), -1.2, 1.2)
    nrm = np.stack([-sx, -sy, np.ones_like(sx)], 2)
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)

    def picture(name, values, srgb_out, fill, a=None):
        out = np.ones((SIZE * SIZE, 4), np.float32)
        out[:, :3] = fill
        v = np.clip(values, 0, 1)
        if srgb_out:
            v = np.where(v <= 0.0031308, v * 12.92, 1.055 * np.maximum(v, 1e-6) ** (1 / 2.4) - 0.055)
        out[mask, :3] = v
        if a is not None:
            out[mask, 3] = a
        return out
    fill = tuple(float(v) for v in base.mean(0) ** (1 / 2.2))
    alpha = None if KIT else (ids[mask, 1] > 0.5).astype(np.float32)
    maps = {"color": picture("color", base, True, fill, alpha),
            "orm": picture("orm", np.stack([ao, rough, metal], 1), False, (1, 0.85, 0)),
            "normal": np.concatenate([nrm.reshape(-1, 3) * 0.5 + 0.5, np.ones((SIZE * SIZE, 1), np.float32)], 1).astype(np.float32)}
    if not KIT:
        maps["emission"] = picture("emission", emission[mask], True, (0, 0, 0))
    else:
        rows = int(SIZE * SWATCH)            # acero de las rejas
        rng = np.random.default_rng(337)
        g = np.zeros((rows, SIZE), np.float32)
        for k in (4, 16, 64):
            small = rng.random((max(2, rows * k // 512 + 2), k * 4)).astype(np.float32)
            yi = np.linspace(0, small.shape[0] - 1.001, rows)
            xi = np.linspace(0, small.shape[1] - 1.001, SIZE)
            y0, x0 = yi.astype(int), xi.astype(int)
            fy, fx = (yi - y0)[:, None], (xi - x0)[None, :]
            g += ((small[y0][:, x0] * (1 - fx) + small[y0][:, x0 + 1] * fx) * (1 - fy) + (small[y0 + 1][:, x0] * (1 - fx) + small[y0 + 1][:, x0 + 1] * fx) * fy) / 3
        flat = g.ravel()
        bar = np.tile(GREEN * 0.8, (flat.size, 1)) * (0.7 + 0.6 * flat)[:, None]
        bar = mix(bar, DUST, step(0.5, 0.7, flat) * 0.5)
        bar = mix(bar, RUST, step(0.42, 0.30, flat) * 0.85)
        bar = np.where(bar <= 0.0031308, bar * 12.92, 1.055 * np.maximum(bar, 1e-6) ** (1 / 2.4) - 0.055)
        maps["color"][:rows * SIZE, :3] = bar
        maps["orm"][:rows * SIZE, :3] = (1, 0.8, 0.15)

    # --- material definitivo y salida
    prefix = "bradley_kit_" if KIT else "bradley_track_" if TRACK else "bradley_"
    made = {}
    for name, px in maps.items():
        img = bpy.data.images.new(prefix + name, SIZE, SIZE, alpha=True)
        img.colorspace_settings.name = "sRGB" if name in ("color", "emission") else "Non-Color"
        img.pixels.foreach_set(px.astype(np.float32).ravel())
        if name in ("orm", "emission") and not TRACK:
            img.scale(SIZE // 2, SIZE // 2)     # no se nota y pesa la cuarta parte
        img.filepath_raw = os.path.join(CACHE, prefix + name + "_jug337.png")
        img.file_format = "PNG"
        img.save()
        made[name] = img
    m = bpy.data.materials.new("Bradley_M3A3_Kit" if KIT else "Bradley_M3A3_Atlas")
    m.use_nodes = True
    m.use_backface_culling = False
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(name):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = made[name]
        return n
    t = tex("color")
    nt.links.new(t.outputs[0], bsdf.inputs["Base Color"])
    if not KIT:
        nt.links.new(t.outputs[1], bsdf.inputs["Alpha"])
        nt.links.new(tex("emission").outputs[0], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 5.581631660461426
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex("orm").outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs[2], bsdf.inputs["Metallic"])
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex("normal").outputs[0], nmap.inputs["Color"])
    nt.links.new(nmap.outputs[0], bsdf.inputs["Normal"])
    for o in copies:
        bpy.data.objects.remove(o)
    for o in meshes:
        o.hide_render = False
        o.data.materials.clear()
        o.data.materials.append(m)
        o.data.uv_layers.remove(o.data.uv_layers["old"])
    out = os.path.join(DIR, "armor_kit.glb" if KIT else "track_link.glb" if TRACK else "bradley_m3a3.glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
    if not KIT and not TRACK:
        import importlib.util
        spec = importlib.util.spec_from_file_location("ramp", os.path.join(ROOT, "tools", "build_bradley_ramp_interior.py"))
        ramp = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(ramp)
        ramp.patch_extras(out)
    note("listo", out)


main()
