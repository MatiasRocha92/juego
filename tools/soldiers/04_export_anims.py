"""Fase 4 (JUG-348): todas las animaciones en un único archivo sobre Armature_Soldier, con el agarre de cada arma ya calculado.
blender -b source/soldier_anims.blend --python-exit-code 1 --python tools/soldiers/04_export_anims.py -- bake <arma|own> <carpeta temporal>
                                                                                                     -- join <carpeta temporal>
Los clips generales salen una vez por arma: «ak74m_run_forward». Los propios (recargas, lanzacohetes) y los que no llevan arma, con su nombre."""
import json, math, os, struct, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hold as K  # noqa: E402
from hold import V, mat  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
SRC = os.path.dirname(bpy.data.filepath); OUT = os.path.join(os.path.dirname(SRC), "anims")
rig = bpy.data.objects["Armature_Soldier"]
table = json.load(open(os.path.join(SRC, "animations.json")))
WEAPONS = ["ak74m", "ak105", "mk18", "pkm", "pkp", "m249", "rpg7", "carl_gustaf"]
AT = ("rpg7", "carl_gustaf")
FREE = {"administering_cpr", "receiving_cpr", "braced_hang_to_crouch", "sumo_high_pull", "drag_wounded"}      # manos ocupadas: sin arma
OLD = {"reloading", "reload", "reload_crouch", "prone_reloading"}      # capturas de recarga con fusil: solo para los fusiles; las armas usan su recarga propia
OWN = [c for c in table if c.split("_")[0] in K.PROPS]
GENERAL = [c for c in table if c not in OWN and c not in FREE]
UPRIGHT = ("walk", "run", "sprint", "strafe", "turn", "idle", "crouching", "rifle_run", "jump", "rifle_jump", "hit", "taking", "start", "leave", "crouch_strafe")
NO_AT = {"idle_aiming", "firing_rifle", "rifle_aiming_idle", "idle_crouching_aiming", "prone_firing_rifle"}      # lanzacohetes: nunca tendido, y apuntar es rpg_aim / cg_aim
Y = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
HIDE = .001


def carried(body, H, name):
    """Lanzacohetes al hombro en cualquier desplazamiento: sigue el rumbo del pecho."""
    R = body.world["chest"].to_3x3() @ body.rest["chest"].to_3x3().inverted() @ V((0, -1, 0))
    yaw = math.atan2(R.x, -R.y)
    T = Matrix.Rotation(yaw, 4, "Z")
    rpg = name == "rpg7"
    r, back, axis = (.035, .34, V((0, 0, .12134))) if rpg else (.052, .30, V((0, 0, .08575)))
    y = -V((.02, -1, .17)).normalized(); x = y.cross(V((0, 0, 1))).normalized()
    W = Matrix.Translation(body.pos("upperarm_R") + V((.005, 0, .075 + r))) @ T @ Matrix((x, y, x.cross(y))).transposed().to_4x4() @ Matrix.Translation(V((0, -back, 0)) - axis)
    g = H.g[name]
    body.arm("_R", W @ mat(g["right"]), K.POLE["_R"]); body.arm("_L", W @ mat(g["left"]), K.POLE["_L"])
    body.bend(dict(g["fingers_R"], **g["index_safe"]), g["fingers_L"]); body.off_floor()
    return W


def shown(clip, f, weapon):
    """Qué proyectil o cargador se ve en este cuadro, según los eventos: (prop_round, vaina)."""
    ev = [e["event"] for e in table[clip].get("events", []) if e["frame"] <= f and e["event"].split("_")[0] in ("round", "mag", "ammo", "case")]
    return not (ev and ev[-1].endswith("_out")), bool(ev) and ev[-1] == "round_out"


def bake(which, tmp):
    H = K.Holds(SRC); body = K.Body(rig); names = body.names; out = {}
    clips = OWN + sorted(FREE) if which == "own" else [c for c in GENERAL if not (which in AT and c in NO_AT) and (c not in OLD or which in ("ak74m", "ak105", "mk18"))]
    for c in clips:
        n, act = table[c]["frames"], bpy.data.actions[c]
        w = table[c].get("weapon") if which == "own" else which
        rows = np.zeros((n, len(names), 8), np.float32); poses = []          # x y z w, posición, escala
        H.path = H.near = H.left = None; rigid = which != "own" and c not in K.THROW and not (which in AT and c.startswith(UPRIGHT))
        if rigid:                                                            # primera pasada: solo el recorrido del arma
            Ws, ws, Ls = [], [], []
            for f in range(n):
                H.pose(body, which, c, f, act); Ws.append(H.raw); ws.append(H.w)
            H.path, H.near = K.steady(Ws), K.ease(ws)
            for f in range(n):                                               # segunda: mano izquierda
                H.pose(body, which, c, f, act); Ls.append(body.world["hand_L"].copy())
            if min(ws) < .99:
                H.left = K.steady(Ls, 26.)
        for f in range(n):
            if c in FREE:
                body.read(act, f); body.local["prop_weapon"] = Matrix.Scale(HIDE, 4)
            elif which == "own":
                body.read(act, f)
            else:
                if which in AT and c.startswith(UPRIGHT):
                    body.read(act, f); W = carried(body, H, which)
                else:
                    W = H.pose(body, which, c, f, act)[0]
                body.local["prop_weapon"] = body.world["hand_R"].inverted() @ W @ H.gun_from_hand(which).inverted()
            poses.append(dict(body.local))
        if which != "own":
            K.calm(body, poses, table[c]["loop"])
        for f, M in enumerate(poses):
            sc = {b: 1. for b in ("prop_weapon", "prop_round", "prop_bolt")}
            if c in FREE:
                sc["prop_weapon"] = HIDE
            if w:
                a, b = shown(c, f, w)
                sc["prop_round"] = 1. if a else HIDE
                if w == "carl_gustaf":
                    M["prop_bolt"] = M["prop_round"]; sc["prop_bolt"] = 1. if b else HIDE
            for i, b in enumerate(names):
                T = body.rel[b] @ M[b]
                if not body.parent[b]:
                    T = Y @ T
                q, p = T.to_quaternion(), T.to_translation()
                rows[f, i] = (q.x, q.y, q.z, q.w, *p, sc.get(b, 1.))
        for f in range(1, n):                                                # signo continuo
            s = (rows[f, :, :4] * rows[f - 1, :, :4]).sum(1) < 0
            rows[f, s, :4] *= -1
        out[c if which == "own" else which + "." + c] = rows
    np.savez(os.path.join(tmp, which + ".npz"), **out)
    print("LISTO", which, len(out), flush=True)


def join(tmp):
    os.makedirs(OUT, exist_ok=True)
    base = os.path.join(tmp, "rig.glb")
    bpy.ops.object.select_all(action="DESELECT")
    rig.hide_viewport = False; rig.hide_set(False); rig.select_set(True); bpy.context.view_layer.objects.active = rig
    rig.animation_data_clear()
    for b in rig.pose.bones:
        b.matrix_basis = Matrix.Identity(4)
    tri = bpy.data.meshes.new("probe"); tri.from_pydata([(0, 0, 0), (.001, 0, 0), (0, .001, 0)], [], [(0, 1, 2)])   # una malla mínima: sin piel no se exporta el esqueleto
    o = bpy.data.objects.new("probe", tri); bpy.context.scene.collection.objects.link(o); o.vertex_groups.new(name="root").add([0, 1, 2], 1., "REPLACE")
    o.parent = rig; o.modifiers.new("a", "ARMATURE").object = rig; o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=base, export_format="GLB", use_selection=True, export_animations=False, export_skins=True, export_def_bones=False, export_yup=True)
    raw = open(base, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]; J = json.loads(raw[20:20 + n]); blob = bytearray(raw[20 + n + 8:])
    node = {q["name"]: i for i, q in enumerate(J["nodes"])}
    body = K.Body(rig)
    worst = 0.
    for b in body.names:                                                     # el reposo exportado tiene que coincidir con mis cuentas
        T = body.rel[b] if body.parent[b] else Y @ body.rel[b]
        t = J["nodes"][node[b]].get("translation", [0, 0, 0]); r = J["nodes"][node[b]].get("rotation", [0, 0, 0, 1]); q = T.to_quaternion()
        worst = max(worst, (T.to_translation() - Vector(t)).length, 1 - abs(q.x * r[0] + q.y * r[1] + q.z * r[2] + q.w * r[3]))
    print("REPOSO diferencia %.6f" % worst)
    if worst > 1e-4:
        raise SystemExit("el reposo no coincide")
    acc, views, anims, meta = J["accessors"], J["bufferViews"], [], {}

    def add(a, kind, norm=False, mm=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes}); blob.extend(a.tobytes())
        d = {"bufferView": len(views) - 1, "componentType": 5122 if a.dtype == np.int16 else 5126, "count": len(a), "type": kind}
        if norm:
            d["normalized"] = True
        if mm:
            d["min"], d["max"] = [float(a.min())], [float(a.max())]
        acc.append(d); return len(acc) - 1
    times = {}
    for w in ["own"] + WEAPONS:
        Z = np.load(os.path.join(tmp, w + ".npz"))
        for name in Z.files:
            r = Z[name]; n = len(r); ch, sm = [], []

            def key(b, path, arr, kind, norm=False):
                still = np.abs(arr.astype(np.float32) - arr[0]).max() < (4 if norm else 1e-5)
                a = arr[:1] if still else arr; k = len(a)
                if k not in times:
                    times[k] = add((np.arange(k) / 30).astype(np.float32), "SCALAR", mm=True)
                sm.append({"input": times[k], "output": add(a.copy(), kind, norm), "interpolation": "LINEAR"}); ch.append({"sampler": len(sm) - 1, "target": {"node": node[b], "path": path}})
            for i, b in enumerate(body.names):
                if b in ("root", "pack", "pack_low"):                         # la mochila la mueve PackSway
                    continue
                key(b, "rotation", np.clip(np.round(r[:, i, :4] * 32767), -32767, 32767).astype(np.int16), "VEC4", True)
                if b == "pelvis" or b.startswith("prop_"):
                    key(b, "translation", r[:, i, 4:7].astype(np.float32), "VEC3")
                if b in ("prop_weapon", "prop_round", "prop_bolt"):
                    key(b, "scale", np.repeat(r[:, i, 7:8], 3, 1).astype(np.float32), "VEC3")
            t = table[name.split(".")[-1]]
            name = name.replace(".prone_reloading", ".captured_reload_prone").replace(".reload", ".captured_reload") if name.split(".")[-1] in OLD else name
            name = name.replace(".", "_").replace("jump_loop", "jump_air")      # Godot cambia los puntos y recorta «_loop»
            anims.append({"name": name, "channels": ch, "samplers": sm})
            meta[name] = {k: t[k] for k in ("frames", "seconds", "loop", "speed", "direction", "events", "belt_slack", "weapon", "path", "rise") if k in t}
    J["animations"] = anims; J["buffers"][0]["byteLength"] = len(blob)
    for q in J["nodes"]:                                                     # la malla de prueba no viaja
        if q.get("name") == "probe":
            q["name"] = "_probe"
    js = json.dumps(J, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4); blob += b"\0" * (-len(blob) % 4)
    path = os.path.join(OUT, "soldier_anims.glb")
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob))); f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js); f.write(struct.pack("<II", len(blob), 0x004E4942)); f.write(blob)
    json.dump({"clips": meta, "weapons": WEAPONS}, open(os.path.join(os.path.dirname(OUT), "soldier_clips.json"), "w"))
    print("GLB soldier_anims.glb %.1f MB, %d animaciones" % (os.path.getsize(path) / 1048576, len(anims)))


bake(*args[1:3]) if args[0] == "bake" else join(args[1])
