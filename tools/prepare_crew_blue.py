"""JUG-228: tripulante de blindados del bando azul a partir de «SE Gunner Late (War Thunder Crew)».

Modelo de Sketchfab de KojfDiscord, CC-BY-4.0 (ver assets/characters/crew_blue_origen.cfg). Es una malla
estática sin esqueleto; este script la pesa al MISMO esqueleto que soldier_blue.glb (InfantryRig) para que
use las mismas animaciones.

Uso (desde la raíz del proyecto):
  blender --background --factory-startup --python-exit-code 1 --python tools/prepare_crew_blue.py
  ... -- --out <carpeta>      escribe todo en otra carpeta (revisión)
  ... -- --preview <carpeta>  además renderiza en Blender el tripulante junto al soldado en varias poses
  ... -- --ratio 0.75         reducción de las caras libres (1 = sin reducir)
  ... -- --debug-tapes        imprime la distancia de la superficie a los ejes de las cintas

Lee SOLO el GLB original (modelos_3d/soldados/ucraniano/se_gunner_late_war_thunder_crew.glb, no se toca) y
assets/characters/source/soldier_blue_lod.blend (esqueleto, pesos de las manos y material; tampoco se
escribe). Escribe:
  assets/characters/crew_blue.glb             esqueleto InfantryRig (sin acciones) y una malla con piel.
  assets/characters/source/crew_blue_atlas_*.png, crew_blue.blend (revisión) y prepare_crew_blue.json.

Pasos:
1. Junta las dos mallas, escala x SCALE (1,668 m -> 1,754 m con el casco) y apoya las suelas en z = 0
   (Blender: Z arriba, frente -Y, como el soldado).
2. Quita las manos abiertas del modelo (en la pose del fusil quedarían sin agarrar) y reduce las caras
   libres (no la cabeza ni bordes abiertos ni capas de ropa en contacto); normales copiadas de la malla sin
   reducir.
3. Pesos propios por distancia a los huesos, con los huesos permitidos según la pieza (cabeza con casco y
   auriculares, torso, brazo con sus parches sueltos, pantalón, bota), suavizado por vecinos y por cercanía;
   cabeza y casco rígidos con Head; 4 huesos como máximo. Rodillas y tobillos se centran solos en la sección
   del pantalón y de la bota; hombros, codos, muñecas y caderas son medidas a mano (LANDMARKS).
4. Cintas amarillas de identificación (los dos brazos y el muslo izquierdo) pintadas en la textura al
   hornear: una banda a lo largo del hueso, solo en la manga o en el pantalón izquierdo.
5. Lleva la malla de la pose del modelo (brazos en A) a la pose de reposo del esqueleto (la del fusil): por
   cada hueso, una transformación pose->reposo (giro, y estiramiento a lo largo del hueso en brazos, piernas
   y columna para que codos, rodillas y hombros caigan en las articulaciones del esqueleto). Cada vértice se
   lleva con la inversa de la mezcla de sus huesos, así que el esqueleto en la pose del modelo devuelve
   exactamente la malla original (se comprueba). Normales igual.
6. Manos del soldado azul (las que agarran el fusil, con sus pesos) en lugar de las quitadas.
7. Pantalón a verde oliva (manteniendo pliegues y sombras de la tela); el parche con la bandera sueca del
   brazo se tapa con tela de al lado.
8. Atlas de ATLAS_SIZE con un material (color, ORM y normales), horneado con Cycles como
   tools/optimize_soldier_meshes.py.
"""

import bmesh
import bpy
import json
import math
import sys
from pathlib import Path

import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


SOURCE_GLB = ROOT / "modelos_3d/soldados/ucraniano/se_gunner_late_war_thunder_crew.glb"
SOLDIER_BLEND = ROOT / "assets/characters/source/soldier_blue_lod.blend"
OUT = Path(arg("--out", "")) if "--out" in ARGS else None
PREVIEW = Path(arg("--preview", "")) if "--preview" in ARGS else None
RATIO = float(arg("--ratio", "0.5"))
ATLAS_SIZE = int(arg("--size", "2048"))
## 1,67 m (con el casco de tanquista) -> 1,77 m.
SCALE = 1.06
PACK_MARGIN = 0.004
BAKE_MARGIN = 8
BAKE_SAMPLES = 4
LAYER_CONTACT = 0.015
## Radio del cilindro de la cinta alrededor del hueso (m, pose del modelo): toda la manga o el pantalón.
TAPE_RADIUS = {"Arm": 0.14, "Leg": 0.13}
## Radio del suavizado de pesos por cercanía (capas de ropa superpuestas, cintas).
WEIGHT_NEAR = 0.035
## Una pieza suelta del torso cuyo centro está a menos de esto del brazo (y más cerca del brazo que de la
## columna) es de la manga.
SLEEVE_PIECE_DISTANCE = 0.10
## Piezas de la malla del cuerpo que empiezan por encima de esto (m, modelo original) van con la cabeza.
HEAD_PIECE_MIN_Z = 1.415
## La tela del original sale brillante como plástico en Godot: rugosidad mínima del atlas.
ROUGHNESS_MIN = 0.6
TAPE_COLOR = (0.80, 0.52, 0.02, 1.0)  # amarillo de las cintas (lineal)
OLIVE = (0.085, 0.095, 0.032)         # verde oliva (lineal, ≈ sRGB 82 87 50)
## Brazo, muslo: tramo del hueso (fracción desde su cabeza) que cubre la cinta.
TAPES = {"ArmUpper.L": (0.40, 0.66), "ArmUpper.R": (0.40, 0.66), "LegUpper.L": (0.46, 0.58)}
## Parche con bandera y escudo de la manga en la textura del cuerpo (píxeles, origen arriba a la izquierda) y
## de dónde se copia tela para taparlo (desplazamiento en x).
PATCH_BOX = (392, 52, 446, 138)
PATCH_CLONE_DX = -64
## Piel de las manos del modelo en la textura del cuerpo (píxeles, origen arriba a la izquierda).
CREW_SKIN_BOX = (760, 40, 990, 200)

## Articulaciones del modelo original (metros, Blender, antes de escalar), medidas sobre la malla
## (logs/jug228/blender/landmarks_*.png). Lado derecho = espejo del izquierdo.
LANDMARKS = {
    "hips": (0.0, 0.01, 0.905), "spine": (0.0, 0.02, 1.02), "chest": (0.0, 0.03, 1.24),
    "neck": (0.0, 0.03, 1.375), "head": (0.0, 0.02, 1.455), "head_top": (0.0, 0.0, 1.668),
    "clavicle.L": (0.06, 0.03, 1.38), "shoulder.L": (0.17, 0.06, 1.273), "elbow.L": (0.353, -0.032, 1.133),
    "wrist.L": (0.484, -0.222, 1.056), "hand_tip.L": (0.50, -0.36, 1.0),
    "hip.L": (0.078, 0.01, 0.905), "knee.L": (0.145, -0.03, 0.51), "ankle.L": (0.175, 0.06, 0.11),
    "toe.L": (0.175, -0.13, 0.03),
}
## Hueso -> (cabeza, cola) en el modelo; estira a lo largo del hueso salvo cabeza, manos y pies.
BONE_LANDMARKS = {
    "Hips": ("hips", "spine"), "Spine": ("spine", "chest"), "Chest": ("chest", "neck"),
    "Neck": ("neck", "head"), "Head": ("head", "head_top"),
    "Clavicle.%s": ("clavicle.%s", "shoulder.%s"), "ArmUpper.%s": ("shoulder.%s", "elbow.%s"),
    "ArmLower.%s": ("elbow.%s", "wrist.%s"), "Hand.%s": ("wrist.%s", "hand_tip.%s"),
    "LegUpper.%s": ("hip.%s", "knee.%s"), "LegLower.%s": ("knee.%s", "ankle.%s"), "Foot.%s": ("ankle.%s", "toe.%s"),
}
RIGID = {"Head", "Hand.L", "Hand.R", "Foot.L", "Foot.R"}
CLASSES = ["head", "torso", "arm", "pants", "leg", "boot", "hand"]
TORSO = ["Hips", "Spine", "Chest", "Neck", "Clavicle.L", "Clavicle.R"]


def landmark(name):
    if name in LANDMARKS:
        return Vector(LANDMARKS[name])
    if name.endswith(".R"):
        x, y, z = LANDMARKS[name[:-2] + ".L"]
        return Vector((-x, y, z))
    return Vector(LANDMARKS[name])


def select_only(objects, active):
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = active


def apply_modifier(ob, modifier):
    select_only([ob], ob)
    bpy.ops.object.modifier_move_to_index(modifier=modifier.name, index=0)
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def triangles(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# ---------------------------------------------------------------------------------------------- huesos

def bone_frames(rig):
    """Por hueso deformante: matriz 4x4 reposo->pose del modelo (numpy) y datos para informar."""
    bones = rig.data.bones
    crew_points = {}
    for key, (head, tail) in BONE_LANDMARKS.items():
        for side in (("L", "R") if "%s" in key else ("",)):
            name = key % side if side else key
            h = landmark(head % side if side else head) * SCALE
            t = landmark(tail % side if side else tail) * SCALE
            crew_points[name] = (h, t)
    matrices = {}
    report = {}
    for bone in bones:
        if not bone.use_deform:
            continue
        if bone.name not in crew_points:
            matrices[bone.name] = np.eye(4)
            continue
        h_rig, t_rig = Vector(bone.head_local), Vector(bone.tail_local)
        h_crew, t_crew = crew_points[bone.name]
        f_rig, f_crew = _secondary(bone.name, rig, crew_points)
        rig_frame = _frame(t_rig - h_rig, f_rig)
        crew_frame = _frame(t_crew - h_crew, f_crew)
        rotation = crew_frame @ rig_frame.transposed()
        k = 1.0 if bone.name in RIGID else (t_crew - h_crew).length / (t_rig - h_rig).length
        y = (t_rig - h_rig).normalized()
        stretch = Matrix.Identity(3)
        for i in range(3):
            for j in range(3):
                stretch[i][j] += (k - 1.0) * y[i] * y[j]
        linear = rotation @ stretch
        m = Matrix.Translation(h_crew) @ linear.to_4x4() @ Matrix.Translation(-h_rig)
        matrices[bone.name] = np.array(m)
        report[bone.name] = {"stretch": round(k, 3), "turn_deg": round(math.degrees(rotation.to_quaternion().angle), 1)}
    # La mano sigue al antebrazo, sin estirar: la del soldado ya está en su pose de reposo.
    for side in ("L", "R"):
        lower = Matrix(matrices["ArmLower." + side].tolist())
        wrist_rig = Vector(bones["Hand." + side].head_local)
        rot = lower.to_3x3().normalized()
        m = Matrix.Translation(lower @ wrist_rig) @ rot.to_4x4() @ Matrix.Translation(-wrist_rig)
        matrices["Hand." + side] = np.array(m)
    return matrices, crew_points, report


def _frame(axis, normal):
    """Base con Y a lo largo del hueso y X en `normal` (eje de la articulación), ortogonalizado."""
    y = axis.normalized()
    x = (normal - normal.dot(y) * y).normalized()
    z = x.cross(y)
    return Matrix((x, y, z)).transposed()


def _secondary(name, rig, crew_points):
    """Eje alrededor del que se dobla la articulación, la misma idea en el esqueleto y en el modelo, para que
    el giro alrededor del hueso no se tuerza."""
    if name.startswith(("ArmUpper", "ArmLower", "Hand")):
        side = name[-1]
        bones = rig.data.bones
        s_r = Vector(bones["ArmUpper." + side].head_local)
        e_r = Vector(bones["ArmLower." + side].head_local)
        w_r = Vector(bones["Hand." + side].head_local)
        # Esqueleto: normal del plano hombro-codo-muñeca. Modelo (brazo casi recto): el codo se dobla
        # hacia adelante y arriba.
        n_r = (e_r - s_r).cross(w_r - e_r).normalized()
        s_c, e_c = crew_points["ArmUpper." + side]
        d_c = (e_c - s_c).normalized()
        n_c = d_c.cross(Vector((0.0, -1.0, 1.0))).normalized()
        return n_r, n_c
    if name.startswith(("LegUpper", "LegLower")):
        return Vector((1.0, 0.0, 0.0)), Vector((1.0, 0.0, 0.0))
    if name.startswith("Foot"):
        return Vector((1.0, 0.0, 0.0)), Vector((1.0, 0.0, 0.0))
    if name.startswith("Clavicle"):
        return Vector((0.0, -1.0, 0.0)), Vector((0.0, -1.0, 0.0))
    return Vector((1.0, 0.0, 0.0)), Vector((1.0, 0.0, 0.0))


def _hull_centre(tree, point, axis, reach=0.3, rays=24):
    """Centro de la sección de un tubo (manga, pantalón, bota) en `point`, perpendicular a `axis`: punto medio de
    los impactos más externos de rayos que vienen de afuera hacia el eje. None si casi no hay impactos."""
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    hits = []
    for k in range(rays):
        ang = 2.0 * math.pi * k / rays
        d = u * math.cos(ang) + v * math.sin(ang)
        hit = tree.ray_cast(point + d * reach, -d, reach)[0]
        if hit is not None:
            hits.append(hit)
    if len(hits) < rays * 2 // 3:
        return None
    pts = np.array(hits)
    # Punto medio de los extremos en dos direcciones perpendiculares (no lo sesgan los pliegues).
    rel = pts - np.array(point)
    cu, cv = rel @ np.array(u), rel @ np.array(v)
    return point + u * ((cu.max() + cu.min()) / 2) + v * ((cv.max() + cv.min()) / 2)


def refine_landmarks(ob, face_class):
    """Pone rodillas y tobillos en el centro de la sección del pantalón o de la bota (rayos desde afuera). Hombros,
    codos, muñecas y caderas quedan como se midieron: en la pose en A, con capas de ropa superpuestas, el
    centro automático se corre. Devuelve cuánto se movió cada uno (m)."""
    me = ob.data
    verts = [v.co for v in me.vertices]
    moved = {}

    def tree_for(classes, side):
        polys = [p.vertices for p in me.polygons if face_class[p.index] in classes and (p.center.x >= 0.0) == (side == "L")]
        return BVHTree.FromPolygons(verts, polys)

    def update(name, new):
        moved[name] = round((new - landmark(name) * SCALE).length + moved.get(name, 0.0), 4)
        LANDMARKS[name] = tuple(new / SCALE)

    for side in ("L", "R"):
        legs = tree_for(("pants", "leg"), side)
        boots = tree_for(("boot",), side)
        up = Vector((0.0, 0.0, 1.0))
        for key, tree, dz in (("knee", legs, 0.0), ("ankle", boots, 0.0)):
            name = key + "." + side
            p = landmark(name) * SCALE
            c = _hull_centre(tree, p, up)
            if c is not None:
                update(name, c)
    return moved


def blend_matrices(weights, names, matrices):
    """weights (V x B) -> matrices mezcladas (V x 4 x 4)."""
    stack = np.stack([matrices[n] for n in names])
    return np.einsum("vb,bij->vij", weights, stack)


# ---------------------------------------------------------------------------------------------- malla

def import_crew():
    bpy.ops.import_scene.gltf(filepath=str(SOURCE_GLB))
    body, head = bpy.data.objects["Object_3"], bpy.data.objects["Object_2"]
    for ob, part in ((body, 0), (head, 1)):
        attr = ob.data.attributes.new("_part", "INT", "FACE")
        attr.data.foreach_set("value", [part] * len(ob.data.polygons))
        mw = ob.matrix_world.copy()
        ob.parent = None
        ob.matrix_world = mw
    select_only([body, head], body)
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for ob in [o for o in bpy.data.objects if o.type == "EMPTY"]:
        bpy.data.objects.remove(ob)
    body.name = "crew_blue"
    body.data.name = "crew_blue"
    return body


def classify(ob):
    """Clase por pieza suelta (componente conexo), en coordenadas del modelo original."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    uv = bm.loops.layers.uv.active
    part = bm.faces.layers.int["_part"]
    face_class = [""] * len(bm.faces)
    face_comp = [0] * len(bm.faces)
    seen = set()
    comp = 0
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, faces = [f], []
        seen.add(f.index)
        while stack:
            g = stack.pop()
            faces.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        co = np.array([v.co for g in faces for v in g.verts])
        us = np.array([l[uv].uv[0] % 1.0 if l[uv].uv[0] != 1.0 else 1.0 for g in faces for l in g.loops])
        xmin, xmax = co[:, 0].min(), co[:, 0].max()
        zmax = co[:, 2].max()
        if faces[0][part] == 1 or co[:, 2].min() >= HEAD_PIECE_MIN_Z:
            # La cabeza (malla aparte) y lo que va sobre ella en la malla del cuerpo: casco,
            # auriculares, micrófono. Si siguieran al cuello, el pelo atravesaría el casco.
            cls = "head"
        elif min(abs(xmin), abs(xmax)) > 0.42 and xmin * xmax > 0 and us.min() >= 0.70:
            cls = "hand"
        elif zmax < 0.17:
            cls = "boot"
        elif zmax < 0.92:
            # Pantalón y sus bolsillos y solapas sueltos: las piernas. Verde oliva solo la tela del
            # pantalón (la columna izquierda de la textura del cuerpo).
            cls = "pants" if us.max() < 0.33 else "leg"
        elif max(abs(xmin), abs(xmax)) > 0.30:
            cls = "arm"
        else:
            cls = "torso"
        for g in faces:
            face_class[g.index] = cls
            face_comp[g.index] = comp
        comp += 1
    bm.free()
    return face_class, face_comp


def delete_faces(ob, indices):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in indices], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


def store_face_ints(ob, name, values):
    attr = ob.data.attributes.get(name) or ob.data.attributes.new(name, "INT", "FACE")
    attr.data.foreach_set("value", values)


def face_ints(ob, name):
    values = [0] * len(ob.data.polygons)
    ob.data.attributes[name].data.foreach_get("value", values)
    return values


def decimate(ob, face_class, face_comp):
    """Colapso de las caras libres a RATIO; cabeza, bordes abiertos y capas en contacto se conservan."""
    me = ob.data
    keep = [0.0] * len(me.vertices)
    edge_faces = {}
    for poly in me.polygons:
        for key in poly.edge_keys:
            edge_faces[key] = edge_faces.get(key, 0) + 1
        if face_class[poly.index] == "head":
            for i in poly.vertices:
                keep[i] = 1.0
    for key, n in edge_faces.items():
        if n == 1:
            keep[key[0]] = keep[key[1]] = 1.0
    # Capas: vértices a menos de LAYER_CONTACT de otra pieza.
    vert_comp = [0] * len(me.vertices)
    for poly in me.polygons:
        for i in poly.vertices:
            vert_comp[i] = face_comp[poly.index]
    tree = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons])
    for v in me.vertices:
        if keep[v.index] >= 1.0:
            continue
        for hit in tree.find_nearest_range(v.co, LAYER_CONTACT):
            if face_comp[hit[2]] != vert_comp[v.index]:
                keep[v.index] = 1.0
                break
    group = ob.vertex_groups.new(name="_keep")
    for i, w in enumerate(keep):
        if w > 0.0:
            group.add([i], w, "REPLACE")
    kept = sum(1 for p in me.polygons if all(keep[i] >= 1.0 for i in p.vertices)) / max(len(me.polygons), 1)
    reference = ob.copy()
    reference.data = me.copy()
    bpy.context.scene.collection.objects.link(reference)
    mod = ob.modifiers.new("_decimate", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = kept + (1.0 - kept) * RATIO
    mod.vertex_group = group.name
    mod.invert_vertex_group = True
    mod.vertex_group_factor = 1.0
    apply_modifier(ob, mod)
    ob.vertex_groups.remove(ob.vertex_groups["_keep"])
    transfer = ob.modifiers.new("_normals", "DATA_TRANSFER")
    transfer.object = reference
    transfer.use_loop_data = True
    transfer.data_types_loops = {"CUSTOM_NORMAL"}
    transfer.loop_mapping = "POLYINTERP_NEAREST"
    apply_modifier(ob, transfer)
    bpy.data.objects.remove(reference)


def _segment_distance(points, a, b):
    ab = b - a
    t = np.clip(((points - a) @ ab) / max(ab @ ab, 1e-9), 0.0, 1.0)
    closest = a + t[:, None] * ab
    return np.linalg.norm(points - closest, axis=1)


def sleeve_pieces(ob, face_class, face_comp, crew_points):
    """Piezas sueltas del torso que van sobre la manga (parches, bolsillos, solapas): pasan a ser del brazo, si no
    se quedan quietas cuando el brazo se mueve. Devuelve la lista de clases corregida y cuántas piezas cambió."""
    me = ob.data
    centres = {}
    for poly in me.polygons:
        if face_class[poly.index] == "torso":
            centres.setdefault(face_comp[poly.index], []).append(np.array(poly.center))
    changed = {}
    for comp, pts in centres.items():
        c = np.mean(pts, axis=0)[None, :]
        side = "L" if c[0, 0] >= 0.0 else "R"
        arm = min(_segment_distance(c, np.array(crew_points[b + side][0]), np.array(crew_points[b + side][1]))[0]
                  for b in ("ArmUpper.", "ArmLower."))
        torso = min(_segment_distance(c, np.array(crew_points[b][0]), np.array(crew_points[b][1]))[0]
                    for b in ("Spine", "Chest", "Neck"))
        if arm < SLEEVE_PIECE_DISTANCE and arm < torso:
            changed[comp] = len(pts)
    out = [("arm" if face_comp[i] in changed and c == "torso" else c) for i, c in enumerate(face_class)]
    return out, len(changed)


def allowed_bones(cls, side):
    if cls == "head":
        return ["Chest", "Neck", "Head"]
    if cls == "arm":
        return ["Chest", "Clavicle." + side, "ArmUpper." + side, "ArmLower." + side, "Hand." + side]
    if cls in ("pants", "leg"):
        return ["Hips", "Spine", "LegUpper." + side, "LegLower." + side]
    if cls == "boot":
        return ["LegLower." + side, "Foot." + side]
    return TORSO


def compute_weights(ob, face_class, face_comp, crew_points):
    """Pesos (V x B) por distancia a los huesos del modelo, con los huesos permitidos de cada pieza; suavizados
    por vecinos de la malla y por cercanía (las capas de ropa y las cintas se mueven con lo que tienen debajo)."""
    me = ob.data
    names = list(crew_points.keys())
    co = np.array([v.co for v in me.vertices])
    n = len(co)
    comp_x = {}
    for poly in me.polygons:
        comp_x.setdefault(face_comp[poly.index], []).append(poly.center.x)
    comp_side = {c: ("L" if np.mean(xs) >= 0.0 else "R") for c, xs in comp_x.items()}
    allowed = np.zeros((n, len(names)), dtype=bool)
    for poly in me.polygons:
        cls = face_class[poly.index]
        side = comp_side[face_comp[poly.index]]
        for i in poly.vertices:
            bones = allowed_bones(cls, side)
            allowed[i] |= np.array([nm in bones for nm in names])
    dist = np.stack([_segment_distance(co, np.array(crew_points[nm][0]), np.array(crew_points[nm][1])) for nm in names], axis=1)
    w = 1.0 / (dist + 0.01) ** 4
    w[~allowed] = 0.0
    w /= w.sum(axis=1, keepdims=True)
    neighbours = [[] for _ in range(n)]
    for e in me.edges:
        a, b = e.vertices
        neighbours[a].append(b)
        neighbours[b].append(a)
    from mathutils.kdtree import KDTree
    tree = KDTree(n)
    for i, p in enumerate(co):
        tree.insert(p, i)
    tree.balance()
    near = [[j for (_, j, _) in tree.find_range(p, WEIGHT_NEAR)] for p in co]
    for groups in (neighbours, near):
        for _ in range(3):
            avg = np.array([w[g].mean(axis=0) if g else w[i] for i, g in enumerate(groups)])
            w = 0.5 * w + 0.5 * avg
            w[~allowed] = 0.0
            w /= w.sum(axis=1, keepdims=True)
    # Cabeza, casco y auriculares por encima de la base del hueso Head: rígidos con Head (si no, el pelo atraviesa el casco).
    head_only = np.zeros(n, dtype=bool)
    for poly in me.polygons:
        if face_class[poly.index] == "head":
            head_only[list(poly.vertices)] = True
    head_only &= co[:, 2] >= crew_points["Head"][0][2]
    w[head_only] = 0.0
    w[head_only, names.index("Head")] = 1.0
    return limit_weights(w), names


def limit_weights(w, count=4, floor=0.02):
    order = np.argsort(-w, axis=1)
    out = np.zeros_like(w)
    rows = np.arange(len(w))[:, None]
    top = order[:, :count]
    out[rows, top] = w[rows, top]
    out[out < floor] = 0.0
    return out / out.sum(axis=1, keepdims=True)


def write_groups(ob, weights, names):
    for nm in names:
        if nm not in ob.vertex_groups:
            ob.vertex_groups.new(name=nm)
    for j, nm in enumerate(names):
        group = ob.vertex_groups[nm]
        for i in np.nonzero(weights[:, j])[0]:
            group.add([int(i)], float(weights[i, j]), "REPLACE")


def read_groups(ob, names):
    w = np.zeros((len(ob.data.vertices), len(names)))
    index = {g.index: names.index(g.name) for g in ob.vertex_groups if g.name in names}
    for v in ob.data.vertices:
        for g in v.groups:
            if g.group in index:
                w[v.index, index[g.group]] = g.weight
    s = w.sum(axis=1, keepdims=True)
    s[s == 0.0] = 1.0
    return w / s


def mark_tapes(ob, face_class):
    """Cintas pintadas en la textura: guarda la posición de cada vértice en la pose del modelo (`_crew_pos`) y
    en qué caras se pueden pintar (`_tape_ok`: manga para las del brazo; pantalón del lado izquierdo para la del
    muslo). El material dibuja la cinta donde
    esa posición cae dentro del tramo del hueso (bordes rectos, sin geometría nueva ni capas que se crucen)."""
    me = ob.data
    pos = me.attributes.new("_crew_pos", "FLOAT_VECTOR", "POINT")
    pos.data.foreach_set("vector", [c for v in me.vertices for c in v.co])
    ok = me.color_attributes.new("_tape_ok", "FLOAT_COLOR", "CORNER")
    values = np.zeros((len(me.loops), 4), dtype=np.float32)
    for poly in me.polygons:
        cls = face_class[poly.index]
        # R: manga (cintas del brazo); G: pantalón (cinta del muslo); B: lado izquierdo.
        values[list(poly.loop_indices)] = (float(cls == "arm"), float(cls in ("pants", "leg")),
                                           float(poly.center.x >= 0.0), 1.0)
    ok.data.foreach_set("color", values.ravel())


def tape_shader(mat, crew_points):
    """Base Color = cinta amarilla donde `_crew_pos` cae entre los cortes de TAPES (y `_tape_ok`)."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    socket = bsdf.inputs["Base Color"]
    source = socket.links[0].from_socket
    pos = nodes.new("ShaderNodeAttribute")
    pos.attribute_name = "_crew_pos"
    ok = nodes.new("ShaderNodeAttribute")
    ok.attribute_name = "_tape_ok"
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(ok.outputs["Color"], split.inputs["Color"])
    total = None
    for bone, (t0, t1) in TAPES.items():
        h, t = crew_points[bone]
        axis = (t - h).normalized()
        length = (t - h).length
        rel = nodes.new("ShaderNodeVectorMath")
        rel.operation = "SUBTRACT"
        links.new(pos.outputs["Vector"], rel.inputs[0])
        rel.inputs[1].default_value = tuple(h)
        along = nodes.new("ShaderNodeVectorMath")
        along.operation = "DOT_PRODUCT"
        links.new(rel.outputs["Vector"], along.inputs[0])
        along.inputs[1].default_value = tuple(axis)
        proj = nodes.new("ShaderNodeVectorMath")
        proj.operation = "SCALE"
        proj.inputs[0].default_value = tuple(axis)
        links.new(along.outputs["Value"], proj.inputs["Scale"])
        perp = nodes.new("ShaderNodeVectorMath")
        perp.operation = "SUBTRACT"
        links.new(rel.outputs["Vector"], perp.inputs[0])
        links.new(proj.outputs["Vector"], perp.inputs[1])
        radial = nodes.new("ShaderNodeVectorMath")
        radial.operation = "LENGTH"
        links.new(perp.outputs["Vector"], radial.inputs[0])
        tests = []
        for value_socket, op, limit in ((along.outputs["Value"], "GREATER_THAN", t0 * length),
                                        (along.outputs["Value"], "LESS_THAN", t1 * length),
                                        (radial.outputs["Value"], "LESS_THAN", TAPE_RADIUS[bone[:3]])):
            test = nodes.new("ShaderNodeMath")
            test.operation = op
            links.new(value_socket, test.inputs[0])
            test.inputs[1].default_value = limit
            tests.append(test)
        both = nodes.new("ShaderNodeMath")
        both.operation = "MULTIPLY"
        links.new(tests[0].outputs[0], both.inputs[0])
        links.new(tests[1].outputs[0], both.inputs[1])
        inside = nodes.new("ShaderNodeMath")
        inside.operation = "MULTIPLY"
        links.new(both.outputs[0], inside.inputs[0])
        links.new(tests[2].outputs[0], inside.inputs[1])
        # Solo en las caras permitidas: manga (R) o pantalón izquierdo (G * B).
        if bone.startswith("Arm"):
            allowed = split.outputs["Red"]
        else:
            left_leg = nodes.new("ShaderNodeMath")
            left_leg.operation = "MULTIPLY"
            links.new(split.outputs["Green"], left_leg.inputs[0])
            links.new(split.outputs["Blue"], left_leg.inputs[1])
            allowed = left_leg.outputs[0]
        band = nodes.new("ShaderNodeMath")
        band.operation = "MULTIPLY"
        links.new(inside.outputs[0], band.inputs[0])
        links.new(allowed, band.inputs[1])
        if total is None:
            total = band
        else:
            merged = nodes.new("ShaderNodeMath")
            merged.operation = "MAXIMUM"
            links.new(total.outputs[0], merged.inputs[0])
            links.new(band.outputs[0], merged.inputs[1])
            total = merged
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    links.new(total.outputs[0], mix.inputs["Factor"])
    links.new(source, mix.inputs["A"])
    mix.inputs["B"].default_value = TAPE_COLOR
    links.new(mix.outputs["Result"], socket)


def transfer_groups(target, source):
    mod = target.modifiers.new("_weights", "DATA_TRANSFER")
    mod.object = source
    mod.use_vert_data = True
    mod.data_types_verts = {"VGROUP_WEIGHTS"}
    mod.vert_mapping = "POLYINTERP_NEAREST"
    mod.layers_vgroup_select_src = "ALL"
    mod.layers_vgroup_select_dst = "NAME"
    select_only([target], target)
    bpy.ops.object.datalayout_transfer(modifier=mod.name)
    apply_modifier(target, mod)


def unpose(ob, names, matrices):
    """Lleva la malla de la pose del modelo a la de reposo del esqueleto (inversa de la mezcla de huesos)."""
    me = ob.data
    w = read_groups(ob, names)
    blended = blend_matrices(w, names, matrices)
    inverse = np.linalg.inv(blended)
    co = np.array([v.co for v in me.vertices])
    homo = np.c_[co, np.ones(len(co))]
    rest = np.einsum("vij,vj->vi", inverse, homo)[:, :3]
    normals = np.array([n.vector for n in me.corner_normals])
    loop_vert = np.array([l.vertex_index for l in me.loops])
    # Normales: inversa transpuesta de la parte lineal, es decir la transpuesta de la mezcla.
    linear_t = np.transpose(blended[:, :3, :3], (0, 2, 1))
    rest_normals = np.einsum("lij,lj->li", linear_t[loop_vert], normals)
    rest_normals /= np.linalg.norm(rest_normals, axis=1, keepdims=True)
    for v, p in zip(me.vertices, rest):
        v.co = p
    me.normals_split_custom_set([tuple(n) for n in rest_normals])
    # Comprobación: la mezcla de huesos en la pose del modelo devuelve la malla original.
    back = np.einsum("vij,vj->vi", blended, np.c_[rest, np.ones(len(rest))])[:, :3]
    return float(np.abs(back - co).max())


def soldier_hands(soldier_meshes, names):
    """Caras de las manos del soldado (todos sus vértices con la mano como hueso principal), en reposo."""
    parts = []
    for src in soldier_meshes:
        hand_groups = {g.index for g in src.vertex_groups if g.name in ("Hand.L", "Hand.R")}
        main = {}
        for v in src.data.vertices:
            if v.groups:
                g = max(v.groups, key=lambda x: x.weight)
                main[v.index] = g.group in hand_groups and g.weight >= 0.5
        faces = [p.index for p in src.data.polygons if all(main.get(i, False) for i in p.vertices)
                 and _is_skin(src, p)]
        if not faces:
            continue
        copy = src.copy()
        copy.data = src.data.copy()
        copy.modifiers.clear()
        copy.parent = None
        bpy.context.scene.collection.objects.link(copy)
        bm = bmesh.new()
        bm.from_mesh(copy.data)
        bm.faces.ensure_lookup_table()
        keep = set(faces)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
        bm.to_mesh(copy.data)
        bm.free()
        parts.append(copy)
    return parts


_SKIN_PIXELS = {}


def _is_skin(ob, poly):
    """La cara es piel (no la manga): color del atlas del soldado en el centro de su UV."""
    mat = ob.data.materials[poly.material_index]
    image = next(n.image for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image
                 and n.image.colorspace_settings.name == "sRGB")
    if image.name not in _SKIN_PIXELS:
        w, h = image.size
        _SKIN_PIXELS[image.name] = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)
    px = _SKIN_PIXELS[image.name]
    h, w = px.shape[:2]
    uv = ob.data.uv_layers.active.data
    u = sum(uv[i].uv[0] for i in poly.loop_indices) / poly.loop_total
    v = sum(uv[i].uv[1] for i in poly.loop_indices) / poly.loop_total
    r, g, b = px[min(h - 1, max(0, int(v * h))), min(w - 1, max(0, int(u * w))), :3]
    return r > 0.12 and r > g * 1.15 and r > b * 1.35


def tint_hands(soldier_mat, crew_image, hand_parts):
    """Las manos del soldado (más morenas) al tono de piel de las manos del modelo: multiplica su color."""
    w, h = crew_image.size
    px = np.array(crew_image.pixels[:], dtype=np.float32).reshape(h, w, 4)
    x0, y0, x1, y1 = CREW_SKIN_BOX
    crew_skin = px[h - y1:h - y0, x0:x1, :3].reshape(-1, 3).mean(axis=0)
    samples = []
    for ob in hand_parts:
        for poly in ob.data.polygons:
            if poly.material_index < len(ob.data.materials) and ob.data.materials[poly.material_index] == soldier_mat:
                image = next(n.image for n in soldier_mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image
                             and n.image.colorspace_settings.name == "sRGB")
                spx = _SKIN_PIXELS[image.name]
                sh, sw = spx.shape[:2]
                uv = ob.data.uv_layers.active.data
                u = sum(uv[i].uv[0] for i in poly.loop_indices) / poly.loop_total
                v = sum(uv[i].uv[1] for i in poly.loop_indices) / poly.loop_total
                samples.append(spx[min(sh - 1, int(v * sh)), min(sw - 1, int(u * sw)), :3])
    soldier_skin = np.mean(samples, axis=0)
    to_linear = lambda c: np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    crew_lin, soldier_lin = to_linear(crew_skin), to_linear(soldier_skin)
    soldier_lum = float(soldier_lin @ np.array([0.2126, 0.7152, 0.0722]))
    # Tono de la piel del modelo con la luz y los pliegues de la mano del soldado.
    nodes, links = soldier_mat.node_tree.nodes, soldier_mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    socket = bsdf.inputs["Base Color"]
    source = socket.links[0].from_socket
    gray = nodes.new("ShaderNodeRGBToBW")
    links.new(source, gray.inputs["Color"])
    factor = nodes.new("ShaderNodeMath")
    factor.operation = "MULTIPLY_ADD"
    factor.inputs[1].default_value = 0.65 / soldier_lum
    factor.inputs[2].default_value = 0.35
    links.new(gray.outputs["Val"], factor.inputs[0])
    skin = nodes.new("ShaderNodeVectorMath")
    skin.operation = "SCALE"
    skin.inputs[0].default_value = tuple(float(x) for x in crew_lin)
    links.new(factor.outputs["Value"], skin.inputs["Scale"])
    links.new(skin.outputs["Vector"], socket)
    return {"crew_skin_srgb": [round(float(x), 3) for x in crew_skin], "soldier_skin_srgb": [round(float(x), 3) for x in soldier_skin]}


def recolor_material(mat, mean_lum):
    """Base Color = textura, o verde oliva con la luz de la tela donde el atributo _recolor vale 1."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    socket = bsdf.inputs["Base Color"]
    source = socket.links[0].from_socket
    attr = nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "_recolor"
    gray = nodes.new("ShaderNodeRGBToBW")
    links.new(source, gray.inputs["Color"])
    factor = nodes.new("ShaderNodeMath")
    factor.operation = "MULTIPLY_ADD"
    factor.inputs[1].default_value = 0.45 / mean_lum
    factor.inputs[2].default_value = 0.55
    links.new(gray.outputs["Val"], factor.inputs[0])
    olive = nodes.new("ShaderNodeVectorMath")
    olive.operation = "SCALE"
    olive.inputs[0].default_value = OLIVE
    links.new(factor.outputs["Value"], olive.inputs["Scale"])
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    links.new(attr.outputs["Fac"], mix.inputs["Factor"])
    links.new(source, mix.inputs["A"])
    links.new(olive.outputs["Vector"], mix.inputs["B"])
    links.new(mix.outputs["Result"], socket)


def hide_patch(image):
    """Tapa el parche con bandera de la manga con tela copiada de al lado (mismo dibujo de camuflaje)."""
    w, h = image.size
    px = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)
    x0, y0, x1, y1 = PATCH_BOX
    rows = slice(h - y1, h - y0)
    px[rows, x0:x1] = px[rows, x0 + PATCH_CLONE_DX:x1 + PATCH_CLONE_DX]
    image.pixels.foreach_set(px.ravel())
    image.update()


def texture_mean_luminance(image, u_max):
    w, h = image.size
    px = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)[:, : int(w * u_max), :3]
    return float((px @ np.array([0.2126, 0.7152, 0.0722])).mean())


# ---------------------------------------------------------------------------------------------- atlas

def pack_atlas_uv(ob):
    me = ob.data
    source = me.uv_layers.active
    atlas = me.uv_layers.new(name="Atlas")
    me.uv_layers.active = atlas
    select_only([ob], ob)
    bpy.context.scene.tool_settings.use_uv_select_sync = True
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM", rotate=True, scale=True,
                            margin_method="FRACTION", margin=PACK_MARGIN, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    for layer in me.uv_layers:
        layer.active_render = layer.name != "Atlas"
    me.uv_layers.active = me.uv_layers["Atlas"]


def new_image(name, color, non_color):
    image = bpy.data.images.new(name, ATLAS_SIZE, ATLAS_SIZE, alpha=False, float_buffer=False)
    image.generated_color = color
    image.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return image


def bake(ob, materials, image, bake_type, **kwargs):
    for mat in materials:
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.name = "_bake_target"
        node.image = image
        for other in mat.node_tree.nodes:
            other.select = False
        node.select = True
        mat.node_tree.nodes.active = node
    select_only([ob], ob)
    bpy.ops.object.bake(type=bake_type, margin=BAKE_MARGIN, margin_type="EXTEND", use_clear=True, uv_layer="Atlas", **kwargs)
    for mat in materials:
        mat.node_tree.nodes.remove(mat.node_tree.nodes["_bake_target"])


def atlas_material(color, orm, normal):
    mat = bpy.data.materials.new("crew_blue_atlas")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = color
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    orm_tex = nodes.new("ShaderNodeTexImage")
    orm_tex.image = orm
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(orm_tex.outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
    links.new(split.outputs["Blue"], bsdf.inputs["Metallic"])
    normal_tex = nodes.new("ShaderNodeTexImage")
    normal_tex.image = normal
    normal_map = nodes.new("ShaderNodeNormalMap")
    links.new(normal_tex.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def bake_atlas(ob, out_dir):
    materials = [s.material for s in ob.material_slots if s.material]
    pack_atlas_uv(ob)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = BAKE_SAMPLES
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    color = new_image("crew_blue_atlas_color", (0.5, 0.5, 0.5, 1.0), False)
    bake(ob, materials, color, "DIFFUSE", pass_filter={"COLOR"})
    roughness = new_image("_crew_roughness", (0.5, 0.5, 0.5, 1.0), True)
    bake(ob, materials, roughness, "ROUGHNESS")
    normal = new_image("crew_blue_atlas_normal", (0.5, 0.5, 1.0, 1.0), True)
    bake(ob, materials, normal, "NORMAL", normal_space="TANGENT")
    orm = new_image("crew_blue_atlas_orm", (1.0, 0.5, 0.0, 1.0), True)
    pixels = np.empty(ATLAS_SIZE * ATLAS_SIZE * 4, dtype=np.float32)
    roughness.pixels.foreach_get(pixels)
    pixels = pixels.reshape(-1, 4)
    out = np.zeros_like(pixels)
    out[:, 0] = 1.0
    # Tela y piel mates: el original (especular-brillo) deja zonas casi espejadas.
    out[:, 1] = np.clip(pixels[:, 0], ROUGHNESS_MIN, 1.0)
    out[:, 3] = 1.0
    orm.pixels.foreach_set(out.ravel())
    rough_mean = float(pixels[:, 0].mean())
    bpy.data.images.remove(roughness)
    for image in (color, orm, normal):
        image.filepath_raw = str(out_dir / f"{image.name}.png")
        image.file_format = "PNG"
        image.save()
        image.pack()
    mat = atlas_material(color, orm, normal)
    me = ob.data
    me.materials.clear()
    me.materials.append(mat)
    for p in me.polygons:
        p.material_index = 0
    for layer in [l for l in me.uv_layers if l.name != "Atlas"]:
        me.uv_layers.remove(layer)
    me.uv_layers["Atlas"].name = "UVMap"
    me.uv_layers[0].active_render = True
    scene.render.engine = "BLENDER_EEVEE"
    return rough_mean


# ---------------------------------------------------------------------------------------------- vista previa

def preview(rig, crew, soldier_meshes, out_dir):
    """Tripulante y soldado (a su derecha) en reposo y en varias acciones (render de Blender, sin iluminar)."""
    out_dir.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x, scene.render.resolution_y = 1600, 900
    # El soldado, al lado: una copia de su esqueleto desplazada 0,9 m.
    rig2 = rig.copy()
    rig2.data = rig.data
    scene.collection.objects.link(rig2)
    rig2.location.x = 0.9
    for src in soldier_meshes:
        src.parent = rig2
        for m in src.modifiers:
            if m.type == "ARMATURE":
                m.object = rig2
    cam_data = bpy.data.cameras.new("preview")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 3.7
    cam = bpy.data.objects.new("preview", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    # Vista: (posición, giro, escala ortográfica, con el soldado al lado).
    views = {"front": ((0.45, -6.0, 0.95), (math.pi / 2, 0.0, 0.0), 3.7, True),
             "back": ((0.45, 6.0, 0.95), (math.pi / 2, 0.0, math.pi), 3.7, True),
             "side": ((6.0, 0.0, 0.95), (math.pi / 2, 0.0, math.pi / 2), 2.4, False),
             "arm_L": ((3.0, -0.25, 1.25), (math.pi / 2, 0.0, math.pi / 2), 0.9, False),
             "arm_R": ((-3.0, -0.25, 1.25), (math.pi / 2, 0.0, -math.pi / 2), 0.9, False),
             "upper_front": ((0.0, -3.0, 1.3), (math.pi / 2, 0.0, 0.0), 1.0, False),
             "legs_front": ((0.0, -3.0, 0.5), (math.pi / 2, 0.0, 0.0), 1.1, False)}
    poses = [("rest", None, 0)] + [(a, a, f) for a, f in (("walk", 6), ("crouch_idle", 0), ("aim", 0), ("run", 4), ("prone_idle", 0))]
    for label, action_name, frame in poses:
        for r in (rig, rig2):
            if r.animation_data is None:
                r.animation_data_create()
            act = bpy.data.actions.get(action_name) if action_name else None
            r.animation_data.action = act
            if act is not None and r.animation_data.action_slot is None and len(act.slots) > 0:
                r.animation_data.action_slot = act.slots[0]
            if act is None:
                for pb in r.pose.bones:
                    pb.matrix_basis = Matrix.Identity(4)
        scene.frame_set(frame)
        for view, (loc, rot, ortho, with_soldier) in views.items():
            if label == "prone_idle" and view not in ("front", "side"):
                continue
            for src in soldier_meshes:
                src.hide_render = not with_soldier
            cam_data.ortho_scale = ortho
            cam.location = loc
            cam.rotation_euler = rot
            scene.render.filepath = str(out_dir / f"crew_{label}_{view}.png")
            bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------------------------- principal

def main():
    bpy.ops.wm.open_mainfile(filepath=str(SOLDIER_BLEND))
    scene = bpy.context.scene
    rig = bpy.data.objects["InfantryRig"]
    if rig.animation_data:
        rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    soldier_meshes = [ob for ob in scene.objects if ob.type == "MESH" and ob.parent == rig
                      and not any(g.name in ("Weapon", "Magazine") for g in ob.vertex_groups)]
    for ob in [o for o in scene.objects if o.type == "MESH" and o not in soldier_meshes]:
        bpy.data.objects.remove(ob)
    report = {"source": str(SOURCE_GLB.relative_to(ROOT)), "scale": SCALE, "ratio": RATIO, "size": ATLAS_SIZE}

    crew = import_crew()
    report["triangles_original"] = triangles(crew)
    report["materials_original"] = [m.name for m in crew.data.materials]
    face_class, face_comp = classify(crew)
    hands = [i for i, c in enumerate(face_class) if c == "hand"]
    keep_faces = [i for i, c in enumerate(face_class) if c != "hand"]
    store_face_ints(crew, "_class", [CLASSES.index(c) for c in face_class])
    store_face_ints(crew, "_comp", face_comp)
    delete_faces(crew, hands)
    report["hand_triangles_removed"] = len(hands)
    # Escala y suelas en z = 0.
    floor = min(v.co.z for v in crew.data.vertices) * SCALE
    crew.data.transform(Matrix.Translation((0.0, 0.0, -floor)) @ Matrix.Scale(SCALE, 4))
    report["height_m"] = round(max(v.co.z for v in crew.data.vertices), 3)
    for key in LANDMARKS:
        x, y, z = LANDMARKS[key]
        LANDMARKS[key] = (x, y, z - floor / SCALE)

    classes = CLASSES
    face_class = [classes[i] for i in face_ints(crew, "_class")]
    face_comp = face_ints(crew, "_comp")
    decimate(crew, face_class, face_comp)
    face_class = [classes[i] for i in face_ints(crew, "_class")]
    face_comp = face_ints(crew, "_comp")

    report["landmarks_moved_m"] = refine_landmarks(crew, face_class)
    matrices, crew_points, report["bones"] = bone_frames(rig)
    report["landmarks"] = {k: [round(x, 4) for x in v] for k, v in LANDMARKS.items()}
    # Pantalón a verde oliva: atributo por esquina que lee el material al hornear.
    recolor = crew.data.color_attributes.new("_recolor", "FLOAT_COLOR", "CORNER")
    values = np.zeros((len(crew.data.loops), 4), dtype=np.float32)
    for poly in crew.data.polygons:
        if face_class[poly.index] == "pants":
            values[list(poly.loop_indices)] = 1.0
    recolor.data.foreach_set("color", values.ravel())

    face_class, report["sleeve_pieces"] = sleeve_pieces(crew, face_class, face_comp, crew_points)
    store_face_ints(crew, "_class", [CLASSES.index(c) for c in face_class])
    mark_tapes(crew, face_class)
    if "--debug-tapes" in ARGS:
        tree = BVHTree.FromPolygons([v.co for v in crew.data.vertices], [p.vertices for p in crew.data.polygons])
        for bone, (t0, t1) in list(TAPES.items()) + [("ArmLower.L", (0.4, 0.6)), ("ArmLower.R", (0.4, 0.6)), ("LegLower.L", (0.4, 0.6))]:
            h, t = crew_points[bone]
            c = h + (t - h) * ((t0 + t1) / 2)
            ax = (t - h).normalized()
            for ang in range(0, 360, 45):
                d = Matrix.Rotation(math.radians(ang), 3, ax) @ ax.orthogonal().normalized()
                hit, n, idx, dist = tree.ray_cast(c + d * 0.3, -d, 0.3)
                print("TAPEDBG", bone, ang, None if hit is None else (face_class[idx], round((hit - c).length, 3)))
            side = bone[-1]
            classes = ("arm",) if bone.startswith("Arm") else ("pants", "leg")
            sub = BVHTree.FromPolygons([v.co for v in crew.data.vertices], [p.vertices for p in crew.data.polygons
                                       if face_class[p.index] in classes and (p.center.x >= 0) == (side == "L")])
            for f in (0.2, 0.5, 0.8):
                q = h + (t - h) * f
                hc = _hull_centre(sub, q, ax)
                print("HULLDBG", bone, f, tuple(round(x, 3) for x in q), None if hc is None else tuple(round(x, 3) for x in (hc - q)))
    weights, names = compute_weights(crew, face_class, face_comp, crew_points)
    write_groups(crew, weights, names)

    report["unpose_error_m"] = unpose(crew, names, matrices)

    hand_parts = soldier_hands(soldier_meshes, names)
    report["hand_triangles_added"] = sum(triangles(h) for h in hand_parts)
    crew_body_image = bpy.data.images["Image_0"]
    report["hand_tint"] = tint_hands(bpy.data.materials["soldier_blue_atlas"], crew_body_image, hand_parts)
    select_only([crew] + hand_parts, crew)
    bpy.ops.object.join()
    for g in [g for g in crew.vertex_groups if g.name not in names]:
        crew.vertex_groups.remove(g)
    # Como mucho 4 huesos por vértice (glTF/Godot), normalizados.
    select_only([crew], crew)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

    body_image = next(n.image for m in crew.data.materials if m and m.name.startswith("28621f35")
                      for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image and n.image.name == "Image_0")
    mean_lum = texture_mean_luminance(body_image, 0.31)
    hide_patch(body_image)
    for mat in crew.data.materials:
        if mat and mat.name.startswith("28621f35"):
            recolor_material(mat, mean_lum)
            tape_shader(mat, crew_points)
    report["pants_mean_luminance"] = round(mean_lum, 4)

    out_dir = OUT if OUT is not None else ROOT / "assets/characters/source"
    out_dir.mkdir(parents=True, exist_ok=True)
    report["materials_before_atlas"] = [m.name for m in crew.data.materials if m]
    report["roughness_mean_raw"] = bake_atlas(crew, out_dir)
    for attr in ("_recolor", "_tape_ok"):
        if attr in crew.data.color_attributes:
            crew.data.color_attributes.remove(crew.data.color_attributes[attr])
    for attr in ("_part", "_class", "_comp", "_crew_pos"):
        if attr in crew.data.attributes:
            crew.data.attributes.remove(crew.data.attributes[attr])

    crew.parent = rig
    arm = crew.modifiers.new("Armature", "ARMATURE")
    arm.object = rig
    report["triangles"] = triangles(crew)
    report["vertices"] = len(crew.data.vertices)
    report["materials"] = [m.name for m in crew.data.materials]
    report["vertex_groups"] = [g.name for g in crew.vertex_groups]
    max_influences = max(len([g for g in v.groups if g.weight > 0.0]) for v in crew.data.vertices)
    report["max_influences"] = max_influences

    glb_dir = OUT if OUT is not None else ROOT / "assets/characters"
    bpy.context.preferences.filepaths.save_version = 0
    soldier_hidden = []
    for ob in soldier_meshes:
        ob.hide_render = True
        soldier_hidden.append(ob)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / "crew_blue.blend"), copy=True)
    select_only([rig, crew], rig)
    bpy.ops.export_scene.gltf(filepath=str(glb_dir / "crew_blue.glb"),
        export_format="GLB", use_selection=True, export_apply=False, export_animations=False,
        export_def_bones=True, export_materials="EXPORT", export_yup=True)
    print("PREPARE_CREW_BLUE", json.dumps(report))
    (out_dir / "prepare_crew_blue.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    if PREVIEW is not None:
        # Desde el .blend guardado (el exportador de glTF deja la escena tocada).
        bpy.ops.wm.open_mainfile(filepath=str(out_dir / "crew_blue.blend"))
        soldier_meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("blue uniform")]
        for ob in soldier_meshes:
            ob.hide_render = False
        preview(bpy.data.objects["InfantryRig"], bpy.data.objects["crew_blue"], soldier_meshes, PREVIEW)


main()
