"""Animaciones de los soldados nuevos (JUG-341): pasa los FBX de `animaciones/` a Armature_Soldier.

  blender --background --factory-startup --python-exit-code 1 --python tools/soldiers/05_import_animations.py
Escribe source/soldier_anims.blend (una acción y una pista NLA por clip) y source/animations.json.
Los clips que se desplazan quedan en el sitio y guardan su velocidad (m/s): en el juego mueve la simulación.
Las muertes conservan el recorrido de la cadera.
"""
import glob
import json
import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "characters", "soldiers_v2", "source")
SIDE = {"clavicle": "Shoulder", "upperarm": "Arm", "forearm": "ForeArm", "hand": "Hand", "thigh": "UpLeg", "shin": "Leg", "foot": "Foot", "toe": "ToeBase"}
MAP = {"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Spine1", "chest": "Spine2", "neck": "Neck", "head": "Head"}
for a, b in SIDE.items():
    MAP[a + "_L"], MAP[a + "_R"] = "Left" + b, "Right" + b
ALIGN = {"upperarm", "forearm", "hand", "thigh", "shin"}  # reposo distinto (T contra A): se iguala la dirección del hueso
LOOPS = {"jump_loop", "administering_cpr", "receiving_cpr", "rifle_aiming_idle", "firing_rifle", "prone_idle", "prone_firing_rifle", "fallen_idle", "taking_cover_right"}
RENAME = {"taking_cover_idle": "taking_cover_right", "prone_roll": "prone_roll_right", "emerging": "leave_cover_left"}     # el otro lado lo arma 06_weapon_animations.py
TRAVEL = {"start_walking", "idle_to_running", "rifle_start_run", "running_to_stop", "leave_cover_left"}      # arrancar y frenar: el recorrido va aparte (`path`) para que lo mueva el juego
RISE = {"stand_up", "standing_up"}                                                                    # se enlazan con cualquier caída desde el cuadro `rise`
NEXT = {"upperarm": "ForeArm", "forearm": "Hand", "hand": "HandMiddle1", "thigh": "Leg", "shin": "Foot"}


def ground_knees(rig, name, T0, worlds, hips, rot):
    """La rodilla con su protección apoya en el piso en vez de hundirse: sube la cadera y dobla las piernas con los pies en su lugar."""
    bones = rig.data.bones
    lying, want = name.startswith(("death", "prone", "receiving")), .088
    P0 = bones["pelvis"].head_local
    Y = Vector((0, 1, 0))
    L1 = {s: bones["thigh" + s].length for s in ("_L", "_R")}
    L2 = {s: bones["shin" + s].length for s in ("_L", "_R")}

    def leg(i, s):
        w = worlds[i]
        h = P0 + hips[i] + w["pelvis"] @ (T0["pelvis"].inverted() @ (bones["thigh" + s].head_local - P0))
        k = h + (w["thigh" + s] @ Y) * L1[s]
        return h, k, k + (w["shin" + s] @ Y) * L2[s]

    def solve(h, k, a, s):
        d = a - h
        dist = min(max(d.length, abs(L1[s] - L2[s]) + .002), L1[s] + L2[s] - .002)
        u = d.normalized()
        pole = (k - h) - u * (k - h).dot(u)
        pole = pole.normalized() if pole.length > 1e-4 else Vector((0, -1, 0))
        c = (L1[s] ** 2 + dist ** 2 - L2[s] ** 2) / (2 * L1[s] * dist)
        return h + u * L1[s] * c + pole * L1[s] * max(0, 1 - c * c) ** .5
    legs = [{s: leg(i, s) for s in ("_L", "_R")} for i in range(len(hips))]
    if lying:                                            # tendido: sube el cuerpo entero hasta apoyar espalda, cadera o rodillas
        need = [max(0., .135 - (P0 + hips[i]).z, .060 - min(q[s][1].z for s in q), .035 - min(q[s][2].z for s in q)) for i, q in enumerate(legs)]
    else:
        need = []
    for q in [] if lying else legs:                                       # la rodilla sube menos que la cadera: se busca la altura justa
        h = 0.
        for _ in range(12):
            low = min(solve(q[s][0] + Vector((0, 0, h)), q[s][1], q[s][2], s).z if h else q[s][1].z for s in q)
            if low >= want - .001:
                break
            h += max(.002, want - low)
        need.append(min(h, .22))
    if max(need) < .005:
        return 0.
    n = len(need)
    wide = [max(need[max(0, i - 3):i + 4]) for i in range(n)]
    lift = [sum(wide[min(n - 1, max(0, i + k))] for k in range(-3, 4)) / 7 for i in range(n)]
    for i, h in enumerate(lift):
        if h < .001:
            continue
        w = worlds[i]
        hips[i] = hips[i] + Vector((0, 0, h))
        for s, (hp, k, a) in ({} if lying else legs[i]).items():
            hp = hp + Vector((0, 0, h))
            k2 = solve(hp, k, a, s)
            for b, old, new in (("thigh" + s, w["thigh" + s] @ Y, k2 - hp), ("shin" + s, w["shin" + s] @ Y, a - k2)):
                w[b] = old.rotation_difference(new.normalized()) @ w[b]
            for b in ("thigh" + s, "shin" + s, "foot" + s):
                par = bones[b].parent.name
                q = (T0[par].inverted() @ T0[b]).inverted() @ (w[par].inverted() @ w[b])
                if i and rot[b][i - 1].dot(q) < 0:
                    q.negate()
                rot[b][i] = q
    return max(lift)


def convert(path, rig, order):
    before = set(bpy.data.objects); acts = set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    src = next(o for o in new if o.type == "ARMATURE")
    act = next(a for a in bpy.data.actions if a not in acts)
    name = os.path.splitext(os.path.basename(path))[0].lower().replace("the ", "").replace("-", "_").replace("(", "").replace(")", "").replace(" ", "_")
    name = RENAME.get(name, name)
    f0, f1 = (int(round(x)) for x in act.frame_range)
    M = src.matrix_world
    rs = M.to_quaternion()
    pre = next(b.name for b in src.data.bones if b.name.endswith("Hips"))[:-4]
    align, S0 = {}, {}
    for t in order:
        b = src.data.bones[pre + MAP[t]]
        S0[t] = rs @ b.matrix_local.to_quaternion()
        k = t[:-2]
        align[t] = Quaternion()
        if k in ALIGN:
            side = "Left" if t.endswith("_L") else "Right"
            d = (M @ src.data.bones[pre + side + NEXT[k]].head_local - M @ b.head_local).normalized()
            tb = rig.data.bones[t]
            align[t] = (tb.tail_local - tb.head_local).normalized().rotation_difference(d)
    T0 = {t: rig.data.bones[t].matrix_local.to_quaternion() for t in order}
    leg = lambda bones, a, b: (bones[a].head_local - bones[b].head_local).length
    scale = (rig.data.bones["thigh_L"].head_local.z - rig.data.bones["foot_L"].head_local.z) / (
        (M @ src.data.bones[pre + "LeftUpLeg"].head_local).z - (M @ src.data.bones[pre + "LeftFoot"].head_local).z)
    hip0s = M @ src.data.bones[pre + "Hips"].head_local
    hip0t = rig.data.bones["pelvis"].head_local
    rot, hips, worlds = {t: [] for t in order}, [], []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        world = {}
        for t in order:
            pb = src.pose.bones[pre + MAP[t]]
            world[t] = (rs @ pb.matrix.to_quaternion()) @ S0[t].inverted() @ align[t] @ T0[t]
            par = rig.data.bones[t].parent.name
            pw, p0 = (world[par], T0[par]) if par in world else (rig.data.bones[par].matrix_local.to_quaternion(),) * 2
            q = (p0.inverted() @ T0[t]).inverted() @ (pw.inverted() @ world[t])
            if rot[t] and rot[t][-1].dot(q) < 0:
                q.negate()
            rot[t].append(q)
        worlds.append(world)
        hips.append((M @ src.pose.bones[pre + "Hips"].head - hip0s) * scale)
    n = len(hips)
    dur = (n - 1) / 30
    travel = Vector((hips[-1].x - hips[0].x, hips[-1].y - hips[0].y, 0))
    moving = name.split("_")[0] in ("crawl", "moving", "walk", "run", "sprint", "walking", "strafe") or name in ("rifle_run", "reload", "crouch_strafe_run_left")   # reload recarga caminando
    if moving:
        hips = [h - travel * (i / (n - 1)) for i, h in enumerate(hips)]
    start = Vector((hips[0].x, hips[0].y, 0))
    if start.length > .15 and "cpr" not in name:         # algunos clips arrancan corridos; la RCP guarda la distancia entre los dos
        hips = [h - start for h in hips]
    path = None
    if name in TRAVEL:
        k = np.exp(-.5 * (np.arange(-12, 13) / 4.) ** 2); k /= k.sum()
        xy = np.array([(h.x, h.y) for h in hips])
        ext = np.concatenate([xy[:1] + (xy[:1] - xy[12:0:-1]), xy, xy[-1:] + (xy[-1:] - xy[-2:-14:-1])])      # sigue la velocidad de las puntas
        path = np.stack([np.convolve(ext[:, i], k, "valid") for i in (0, 1)], 1); path -= path[0]
        hips = [h - Vector((p[0], p[1], 0)) for h, p in zip(hips, path)]
    if ((moving and name != "reload") or name.startswith("idle_") and name != "idle_to_running" or name == "idle" or name in LOOPS) and n > 12:      # bucle: el final llega justo al principio
        K = min(8, n // 3)
        for i in range(K + 1):
            f = n - 1 - K + i; w = (i / K) ** 2 * (3 - 2 * i / K)
            hips[f] = hips[f] + (hips[0] - hips[n - 1]) * w if i < K else hips[0].copy()
        for t in order:
            fix = rot[t][n - 1].inverted() @ rot[t][0]
            if fix.w < 0:
                fix.negate()
            for i in range(K + 1):
                w = (i / K) ** 2 * (3 - 2 * i / K)
                q = rot[t][n - 1 - K + i] @ Quaternion().slerp(fix, w)
                rot[t][n - 1 - K + i] = q
        for f in range(n - 1 - K, n):
            for t in order:
                par = rig.data.bones[t].parent.name
                pw, p0 = (worlds[f][par], T0[par]) if par in worlds[f] else (rig.data.bones[par].matrix_local.to_quaternion(),) * 2
                worlds[f][t] = pw @ (p0.inverted() @ T0[t]) @ rot[t][f]
    lift = ground_knees(rig, name, T0, worlds, hips, rot)
    inv = T0["pelvis"].inverted()
    a = bpy.data.actions.new(name); a.use_fake_user = True
    rig.animation_data.action = a
    frames = np.arange(n, dtype=np.float32)

    def curve(path_, idx, vals):
        fc = a.fcurve_ensure_for_datablock(rig, path_, index=idx)
        fc.keyframe_points.add(n)
        co = np.empty(n * 2, np.float32); co[0::2], co[1::2] = frames, vals
        fc.keyframe_points.foreach_set("co", co)
        fc.keyframe_points.foreach_set("interpolation", np.full(n, 1, np.int32))
        fc.update()
    for t in order:
        arr = np.array([tuple(q) for q in rot[t]])
        for i in range(4):
            curve('pose.bones["%s"].rotation_quaternion' % t, i, arr[:, i])
    loc = np.array([tuple(inv @ h) for h in hips])
    for i in range(3):
        curve('pose.bones["pelvis"].location', i, loc[:, i])
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.actions.remove(act)
    info = {"frames": n, "seconds": round(dur, 3), "loop": (moving and name != "reload") or name.startswith("idle") and name != "idle_to_running" or name in LOOPS}
    if path is not None:
        info["path"] = [[round(float(x), 3), round(float(-y), 3)] for x, y in path]                 # en ejes de Godot: x, z
    if name in RISE:
        z = [(hips[i] + worlds[i]["spine_01"] @ Vector((0, .35, 0))).z for i in range(n)]
        info["rise"] = max(0, next(i for i in range(n) if z[i] > z[0] + .05) - 6)
    if lift > .005:
        info["knee_lift"] = round(lift, 3)
    if name == "braced_hang_to_crouch":                 # salir de la trinchera: cuánto sube y avanza la cadera en el clip
        d = hips[-1] - hips[0]
        info["rise"], info["advance"] = round(d.z, 3), round(-d.y, 3)
    if moving:
        info["speed"], info["direction"] = round(travel.length / dur, 3), [round(travel.normalized().x, 3), round(travel.normalized().y, 3)]
    return a, info


def combine_drag(rig, legs="walk_crouching_backward", pull="sumo_high_pull", low=32, sway=4, slow=1.7, reach=34, name="drag_wounded"):
    """Arrastrar a un herido: piernas y cadera del caminar agachado hacia atrás; espalda y brazos del tirón del sumo.
    El torso se sostiene en el mundo (no hereda el balanceo de la cadera) y tira un poco con cada paso."""
    A, S = bpy.data.actions[legs], bpy.data.actions[pull]
    n = int(A.frame_range[1] * slow) + 1
    bones = [b.name for b in rig.data.bones if b.name in MAP]
    lower = {"pelvis"} | {k + s for k in ("thigh", "shin", "foot", "toe") for s in ("_L", "_R")}

    def pose(act, f):
        rig.animation_data.action = act
        i = int(f)
        bpy.context.scene.frame_set(i, subframe=f - i)
        return {b: (rig.pose.bones[b].matrix_basis.to_quaternion(), rig.pose.bones[b].matrix.to_quaternion()) for b in bones}, rig.pose.bones["pelvis"].location.copy()
    ref = [pose(S, low - sway + sway * 2 * k / 8)[0] for k in range(9)]      # del más alto al más hundido
    rest = {b: rig.data.bones[b].matrix_local.to_quaternion() for b in bones}
    out = {b: [] for b in bones}
    locs = []
    for f in range(n):
        base, loc = pose(A, f * A.frame_range[1] / (n - 1))
        t = 4 + 3.2 * math.sin(2 * math.pi * 2 * f / (n - 1))                  # dos pasos por ciclo, dos tirones
        i, u = int(t), t - int(t)
        up = {b: (ref[i][b][0].slerp(ref[min(8, i + 1)][b][0], u), ref[i][b][1].slerp(ref[min(8, i + 1)][b][1], u)) for b in bones}
        for b in bones:
            q = base[b][0] if b in lower else up[b][0]
            if b == "spine_01":                                             # inclina la espalda respecto del mundo
                pw, p0, b0 = base["pelvis"][1], rest["pelvis"], rest["spine_01"]
                q = (p0.inverted() @ b0).inverted() @ (pw.inverted() @ up[b][1])
                q = Quaternion().slerp(q, .92)
            if b in ("upperarm_L", "upperarm_R"):                          # lleva las manos adelante, hacia los hombros del herido
                axis = up[b][1].inverted() @ Vector((1, 0, 0))
                q = q @ Quaternion(axis, math.radians(-reach))
            if b in ("neck", "head"):                                       # mira por dónde va y no al piso
                q = Quaternion().slerp(q, .35)
            if out[b] and out[b][-1].dot(q) < 0:
                q.negate()
            out[b].append(q)
        locs.append(loc)
    a = bpy.data.actions.new(name); a.use_fake_user = True
    rig.animation_data.action = a
    for b in bones:
        for i in range(4):
            fc = a.fcurve_ensure_for_datablock(rig, 'pose.bones["%s"].rotation_quaternion' % b, index=i)
            for f in range(n):
                fc.keyframe_points.insert(f, out[b][f][i], options={"FAST"}).interpolation = "LINEAR"
    for i in range(3):
        fc = a.fcurve_ensure_for_datablock(rig, 'pose.bones["pelvis"].location', index=i)
        for f in range(n):
            fc.keyframe_points.insert(f, locs[f][i], options={"FAST"}).interpolation = "LINEAR"
    return a


def main():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, "soldier_base.blend"))
    rig = bpy.data.objects["Armature_Soldier"]
    bpy.context.scene.render.fps = 30
    rig.animation_data_create()
    order = [b.name for b in rig.data.bones if b.name in MAP]
    table, acts = {}, []
    for p in sorted(glob.glob(os.path.join(ROOT, "animaciones", "*.fbx"))):
        if os.path.basename(p).startswith("Ch15"):
            continue  # el personaje de muestra: no se usa
        a, info = convert(p, rig, order)
        table[a.name] = info; acts.append(a)
    a = combine_drag(rig)
    table[a.name] = dict(table["walk_crouching_backward"], frames=int(a.frame_range[1]) + 1, seconds=round(a.frame_range[1] / 30, 3),
                         speed=round(table["walk_crouching_backward"]["speed"] * table["walk_crouching_backward"]["seconds"] * 30 / a.frame_range[1], 3), combined=["sumo_high_pull", "walk_crouching_backward"])
    acts.append(a)
    rig.animation_data.action = None
    for a in acts:
        t = rig.animation_data.nla_tracks.new(); t.name = a.name
        t.strips.new(a.name, 0, a); t.mute = True
    # control: punto más bajo de los pies y altura de la cadera en cada clip
    for a in acts:
        rig.animation_data.action = a
        lo, knee = 9, 9
        for f in range(0, table[a.name]["frames"], 5):
            bpy.context.scene.frame_set(f)
            knee = min(knee, rig.pose.bones["shin_L"].head.z, rig.pose.bones["shin_R"].head.z)
            lo = min(lo, *(rig.pose.bones[b].tail.z for b in ("toe_L", "toe_R", "foot_L", "foot_R")))
        table[a.name]["lowest_toe"], table[a.name]["lowest_knee"] = round(lo, 3), round(knee, 3)
        print("CLIP %-32s %s" % (a.name, table[a.name]))
    rig.animation_data.action = None
    json.dump(table, open(os.path.join(OUT, "animations.json"), "w"), indent=1)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "soldier_anims.blend"))
    print("CLIPS", len(acts))


main()
