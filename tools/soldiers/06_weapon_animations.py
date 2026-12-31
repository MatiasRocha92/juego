"""Lanzacohetes: sostener, apuntar, disparar y recargar (JUG-345), solo de pie o con una rodilla en el suelo. Fusiles y ametralladoras: recarga de pie, agachado y tendido (JUG-346). No hay capturas: se arman con brazos por IK sobre las piernas de los clips de fusil.
blender -b soldier_anims.blend --python-exit-code 1 --python tools/soldiers/06_weapon_animations.py   -> agrega los clips rpg_*, cg_* y <arma>_reload* a soldier_anims.blend y a animations.json
Los huesos prop_weapon, prop_round y prop_breech llevan el arma, el proyectil y el cierre. `events` avisa cuándo aparece o sale el proyectil."""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hold as K  # noqa: E402
from hold import V, at, mat, ramp, rot  # noqa: E402

src = os.path.dirname(bpy.data.filepath)
rig = bpy.data.objects["Armature_Soldier"]
glove = bpy.data.objects["body_gloves"]
guns = K.load(src)
H = K.Holds(src)
RH, LH = K.Hand(rig, "_R", glove), K.Hand(rig, "_L", glove)
AXIS = {"rpg7": V((0, 0, .12134)), "carl_gustaf": V((0, 0, .08575))}


MEM, CALL = {}, [0]                                                           # lado por el que gira cada mezcla: se mantiene en todo el clip


def lerp(A, B, t, key=None):
    a, qa, _ = A.decompose(); b, qb, _ = B.decompose()
    d = qa.inverted() @ qb
    if d.dot(MEM[key]) < 0 if key in MEM else d.w < 0:
        d.negate()
    if key:
        MEM[key] = d.copy()
    v = V((d.x, d.y, d.z)); L = v.length
    q = qa @ Quaternion(v / L, 2 * math.atan2(L, d.w) * t) if L > 1e-7 else qa
    return Matrix.LocRotScale(a.lerp(b, t), q, None)


def track(keys, f):
    """keys: [(cuadro, matriz, función o dict de dedos)]; mezcla suave entre las dos que rodean a f."""
    val = lambda k: k[1]() if callable(k[1]) else k[1]
    CALL[0] += 1; call = CALL[0]
    if f <= keys[0][0]:
        return val(keys[0])
    for a, b in zip(keys, keys[1:]):
        if f <= b[0]:
            t = ramp(f, a[0], b[0]) if b[0] > a[0] else 1.
            A, B = val(a), val(b)
            if isinstance(A, dict):
                n = set(A) | set(B)
                one = Quaternion()
                return {k: one.copy().slerp(one, 0) if False else Quaternion(A.get(k, one)).slerp(Quaternion(B.get(k, one)), t) for k in n}
            if isinstance(A, (int, float)):
                return A + (B - A) * t
            if isinstance(A, Vector):
                return A.lerp(B, t)
            return lerp(A, B, t, (call, a[0], b[0], len(keys)))
    return val(keys[-1])


def facing(d, up=V((0, 0, 1))):
    """Rotación del arma con el cañón hacia d."""
    y = -d.normalized(); x = y.cross(up).normalized()
    return Matrix((x, y, x.cross(y))).transposed().to_4x4()


def grab(hand, piece, d, f, c, along=.070, only=None):
    """Mano que toma una pieza suelta (proyectil o tobera) en el espacio del arma."""
    vs = [v.co + piece.location for v in piece.data.vertices]
    bvh = K.BVHTree.FromPolygons(vs, [list(p.vertices) for p in piece.data.polygons])
    M = hand.place(d, f, c, bvh, along=along)
    q = {}
    for n in ("index", "middle", "ring", "pinky"):
        q.update(hand.quats(n, hand.close(M, n, bvh)))
    q.update(hand.quats("thumb", hand.close(M, "thumb", bvh, ratio=(1, .8, .8), top=(55, 45, 50))))
    return M, q


def flat(hand, a=6):
    q = {}
    for n in K.FINGERS:
        q.update(hand.quats(n, [math.radians(a)] * 3))
    return q


out, table = {}, json.load(open(os.path.join(src, "animations.json")))
missing = []


def bake(name, base, n, step, loop=False, speed=None, events=None, props=True, extra=None):
    """step(body, f) deja la pose lista y devuelve (arma, proyectil, cierre) en matrices del mundo (proyectil y cierre como corrimiento en el espacio del arma)."""
    act, last = bpy.data.actions[base], bpy.data.actions[base].frame_range[1]
    body = K.Body(rig)
    G = GUN.copy(); Gi = G.inverted()
    poses = []; MEM.clear()
    rows, worst, locs = {b: [] for b in body.names}, 0., {b: [] for b in ("pelvis", "prop_weapon", "prop_round", "prop_breech", "prop_bolt")}
    for f in range(n):
        t = f * last / (n - 1) if loop is True else f if n <= last + 1 else f % last
        CALL[0] = 0
        body.read(act, t)
        W, S, B, T = (*step(body, f), I)[:4]
        if not props:
            W = body.world["hand_R"] @ G
        body.local["prop_weapon"] = body.world["hand_R"].inverted() @ (W @ Gi)
        body.local["prop_round"], body.local["prop_breech"], body.local["prop_bolt"] = G @ S @ Gi, G @ B @ Gi, G @ T @ Gi
        poses.append(dict(body.local))
    if props:
        K.calm(body, poses, loop is True)
    for body.local in poses:
        for b in body.names:
            q = body.local[b].to_quaternion()
            if rows[b] and rows[b][-1].dot(q) < 0:
                q.negate()
            rows[b].append(q)
        for b in locs:
            locs[b].append(body.local[b].to_translation())
    a = bpy.data.actions.get(name)
    if a:
        bpy.data.actions.remove(a)
    a = bpy.data.actions.new(name); a.use_fake_user = True
    rig.animation_data.action = a

    def curve(path, i, vals):
        if max(abs(v - (1 if path.endswith("quaternion") and i == 0 else 0)) for v in vals) < 1e-5 and "prop" not in path and "location" in path:
            return
        fc = a.fcurve_ensure_for_datablock(rig, path, index=i)
        fc.keyframe_points.add(n)
        fc.keyframe_points.foreach_set("co", [x for f, v in enumerate(vals) for x in (f, v)])
        fc.keyframe_points.foreach_set("interpolation", [1] * n); fc.update()
    for b in body.names:
        if b in ("root", "pack", "pack_low") or (not props and b.startswith("prop")):
            continue
        for i in range(4):
            curve('pose.bones["%s"].rotation_quaternion' % b, i, [q[i] for q in rows[b]])
    for b, l in locs.items():
        if not props and b.startswith("prop"):
            continue
        for i in range(3):
            curve('pose.bones["%s"].location' % b, i, [p[i] for p in l])
    info = {"frames": n, "seconds": round((n - 1) / 30, 3), "loop": bool(loop), "weapon": WEAPON, "legs": base} if props else {"frames": n, "seconds": round((n - 1) / 30, 3), "loop": bool(loop), "from": base}
    if speed:
        info.update({k: table[base][k] for k in ("speed", "direction")})
    info.update(extra or {})
    if events:
        info["events"] = events
    table[name] = info
    print("CLIP %-20s %3d cuadros" % (name, n))


def put_hands(body, W, R, L, fr, fl, name):
    body.arm("_R", R, K.POLE["_R"]); mr = body.miss
    body.arm("_L", L, K.POLE["_L"]); ml = body.miss
    body.bend(fr, fl)
    body.off_floor()
    if max(mr, ml) > .004:
        missing.append((name, round(mr * 1000), round(ml * 1000)))


def look(body, p, amount=1.):
    """Cabeza hacia un punto; el cuello acompaña."""
    e = body.world["head"].to_translation() + V((0, 0, .08))
    d = (p - e).normalized()
    yaw = max(-70, min(70, math.degrees(math.atan2(d.x, -d.y)))) * amount
    pitch = max(-20, min(48, -math.degrees(math.asin(d.z)))) * amount
    K.head_to(body, 0, 12 + pitch * .35, 0, pitch, yaw)


I = Matrix.Identity(4)
SQUARE = {"stand": 0, "crouch": 0}
for WEAPON, tag in (("rpg7", "rpg"), ("carl_gustaf", "cg")):
    g, gun = H.g[WEAPON], guns[WEAPON]
    GUN = H.gun_from_hand(WEAPON)
    GR, GL = mat(g["right"]), mat(g["left"])
    kids = {c.name.split(".")[-1]: c for c in gun.children}
    safe, trig, pull = dict(g["fingers_R"], **g["index_safe"]), dict(g["fingers_R"], **g["index_trigger"]), dict(g["fingers_R"], **g["index_pull"])
    A = AXIS[WEAPON]
    if tag == "rpg":
        round_ = kids["warhead"]
        dU, fU = rot(V((-1, 0, 0)), V((0, 0, 1)), 30), V((0, -1, 0))
        gripB = grab(LH, round_, dU, fU, at(WEAPON, (420, 243)))                  # por el cuello de la granada
    else:
        round_, breech = kids["warhead"], kids["breech"]
        hinge = breech.location.copy()
        dT, fT = V((-1, 0, 0)), V((0, -1, 0))
        case = kids["case"]
        gripV = grab(RH, case, dT, fT, at(WEAPON, (1105, 212)))                    # vaina, por el culote
        gripC = grab(RH, breech, dT, fT, at(WEAPON, (1290, 212)))                 # tobera, palma por arriba
        gripA = grab(RH, round_, dT, fT, at(WEAPON, (770, 212)))                  # proyectil, palma por arriba
        d, f = V((-.35, 0, .94)), V((-.94, 0, -.35))
        p = d.cross(f) * -1
        if p.y > 0:
            f = -f
        end = at(WEAPON, (1151, 212))
        push = Matrix.Translation(end + V((0, .016, -.045)))
        R3 = Matrix((d.normalized(), f.normalized(), (d.cross(f) * -1).normalized())).transposed() @ RH.axes.transposed()
        gripP = (Matrix.Translation(end + V((0, .020, 0)) - d.normalized() * .070) @ R3.to_4x4() @ Matrix.Translation(-RH.wrist) @ RH.rest, flat(RH, 4))      # palma contra el culote

    def aimed(body, f, breathe=1., tilt=0.):
        w = math.sin(2 * math.pi * f / 63) * .0012 * breathe
        W = K.shoulder(body, WEAPON, tilt=tilt, key=base)
        return Matrix.Translation((w * .5, 0, w)) @ W

    def carried(body, f):
        """Al hombro, relajado: boca algo arriba, arma apartada de la cara, vista al frente."""
        S = body.pos("upperarm_R")
        look(body, body.pos("head") + V((0, -5, -.2)))
        back = .34 if tag == "rpg" else .30
        r = .035 if tag == "rpg" else .052
        M = Matrix.Translation(S + V((.005, 0, .075 + r))) @ facing(V((.02, -1, .17))) @ Matrix.Translation(V((0, -back, 0)) - A)
        return M

    for st, base in (("", "idle_aiming"), ("_crouch", "idle_crouching_aiming")):
        def hold(body, f):
            W = carried(body, f)
            put_hands(body, W, W @ GR, W @ GL, safe, g["fingers_L"], tag + "_hold" + st)
            return W, I, I
        bake(tag + "_hold" + st, base, 64, hold, True)

        def aim(body, f):
            W = aimed(body, f)
            if f == 0:
                print("  apoyo %s%s: cuello %s° a la derecha, %s° adelante, cabeza %s°; separación del hombro %.0f mm, corrido %.0f mm" % (tag, st, *body.fit[1:4], body.fit[4] * 1000, body.fit[5] * 1000))
            put_hands(body, W, W @ GR, W @ GL, trig, g["fingers_L"], tag + "_aim" + st)
            return W, I, I
        bake(tag + "_aim" + st, base, 64, aim, True)

        def fire(body, f):
            k = max(0., f - 5) / 5.5
            kick = (k * math.exp(1 - k)) if f > 5 else 0.                          # golpe corto y vuelta: sin retroceso, sacude por el gas
            body.turn("spine_01", V((1, 0, 0)), -2.2 * kick)
            W = aimed(body, 0, 0, tilt=1.8 * kick)
            W = Matrix.Translation((0, .012 * kick, .004 * kick)) @ W
            put_hands(body, W, W @ GR, W @ GL, track([(0, trig), (4, pull), (12, pull), (20, trig)], f), g["fingers_L"], tag + "_fire" + st)
            return W, I, I
        bake(tag + "_fire" + st, base, 32, fire, events=[{"frame": 5, "event": "fire"}, {"frame": 5, "event": "round_out"}])

        if tag == "rpg":
            def reload(body, f):
                lean = track([(0, 0.), (20, 1.), (150, 1.), (178, 0.)], f)
                body.turn("spine_02", V((1, 0, 0)), 8 * lean)
                S = (body.pos("upperarm_R") + body.pos("upperarm_L")) / 2
                C = Matrix.Translation(S)
                down = C @ Matrix.Translation((-.150, -.200, -.250)) @ facing(V((.34, -.62, .70)))
                b2 = K.Body(rig); b2.local = dict(body.local); b2.fk()
                up = aimed(b2, f)
                W = track([(0, up), (22, down), (150, down), (178, up)], f)
                off = lambda s: Matrix.Translation((0, -s, 0))
                back = C @ Matrix.Translation((.150, .170, .115))
                rest = back @ facing(V((.1, .25, 1.))) @ Matrix.Translation(-at(WEAPON, (420, 243)))   # cohete en el tubo de la espalda
                Rd = track([(0, rest), (50, rest), (68, C @ Matrix.Translation((.20, -.30, .10)) @ facing(V((.35, -.45, .8))) @ Matrix.Translation(-at(WEAPON, (420, 243)))),
                            (86, lambda: W @ off(.415)), (106, lambda: W @ off(.165)), (118, lambda: W @ off(.165)), (134, lambda: W @ I)], f)
                L = track([(0, lambda: W @ GL), (22, lambda: W @ GL), (46, lambda: Rd @ gripB[0]), (138, lambda: Rd @ gripB[0]), (158, lambda: W @ GL)], f)
                fl = track([(0, g["fingers_L"]), (24, g["fingers_L"]), (30, flat(LH)), (43, flat(LH)), (48, gripB[1]), (137, gripB[1]), (142, flat(LH)), (152, flat(LH)), (158, g["fingers_L"])], f)
                cock = dict(safe); cock["thumb_1_R"] = tuple(Quaternion((1, 0, 0), .1)); cock["thumb_2_R"] = tuple(Quaternion((1, 0, 0), .9))
                fr = track([(0, trig), (10, safe), (140, safe), (146, cock), (150, cock), (156, safe), (170, safe), (180, trig)], f)
                h = track([(0, 0.), (18, 1.), (152, 1.), (172, 0.)], f)
                see = track([(0, W @ V((0, -.3, .12))), (30, S + V((.25, -.5, -.15))), (50, S + V((.3, -.5, -.05))), (80, W @ V((0, -.35, .12))), (140, W @ V((0, -.2, .12)))], f)
                nk, hd = b2.world["neck"].to_quaternion(), b2.world["head"].to_quaternion()
                look(body, see)
                body.set_rot("neck", nk.slerp(body.world["neck"].to_quaternion(), h).to_matrix()); q = body.world["head"].to_quaternion()
                body.set_rot("head", hd.slerp(q, h).to_matrix())
                put_hands(body, W, W @ GR, L, fr, fl, "%s_reload%s@%d" % (tag, st, f))
                return W, W.inverted() @ Rd, I
            bake(tag + "_reload" + st, base, 196, reload, events=[{"frame": 0, "event": "round_out"}, {"frame": 47, "event": "round_in_hand"}, {"frame": 134, "event": "round_seated"}, {"frame": 148, "event": "cocked"}])
        else:
            def reload(body, f):
                now, f = f, f if f <= 62 else max(62, f - 40)                    # 40 cuadros con la tobera abierta para sacar la vaina
                lean = track([(0, 0.), (22, 1.), (186, 1.), (212, 0.)], f)
                body.turn("spine_02", V((1, 0, 0)), 7 * lean)
                S = (body.pos("upperarm_R") + body.pos("upperarm_L")) / 2
                C = Matrix.Translation(S)
                down = C @ Matrix.Translation((.030, -.290, -.250)) @ facing(V((.74, -.66, -.10)))
                b2 = K.Body(rig); b2.local = dict(body.local); b2.fk()
                up = aimed(b2, f)
                W = track([(0, up), (26, down), (184, down), (212, up)], f)
                ang = track([(0, 0.), (44, 0.), (62, 108.), (152, 108.), (168, 0.)], f)
                B = Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(ang), 4, "Y") @ Matrix.Translation(-hinge)
                off = lambda s: Matrix.Translation((0, s, 0))
                mid = Matrix.Translation(-at(WEAPON, (770, 212)))
                rest = C @ Matrix.Translation((-.215, .190, .105)) @ facing(V((0, -.2, 1.))) @ mid
                Rd = track([(0, rest), (88, rest), (102, C @ Matrix.Translation((-.42, -.05, .10)) @ facing(V((.3, -.8, .4))) @ mid),
                            (116, lambda: W @ off(.60)), (132, lambda: W @ off(.38)), (139, lambda: W @ off(.38)), (150, lambda: W @ I)], f)
                R = track([(0, lambda: W @ GR), (26, lambda: W @ GR), (42, lambda: W @ B @ gripC[0]), (62, lambda: W @ B @ gripC[0]), (84, lambda: Rd @ gripA[0]), (132, lambda: Rd @ gripA[0]),
                           (139, lambda: Rd @ gripP[0]), (150, lambda: Rd @ off(.036) @ gripP[0]), (158, lambda: W @ B @ gripC[0]), (169, lambda: W @ B @ gripC[0]), (184, lambda: W @ GR)], f)
                fr = track([(0, trig), (10, safe), (28, safe), (33, flat(RH)), (40, flat(RH)), (44, gripC[1]), (62, gripC[1]), (67, flat(RH)), (80, flat(RH)), (86, gripA[1]), (131, gripA[1]), (137, gripP[1]), (151, gripP[1]),
                            (158, gripC[1]), (169, gripC[1]), (174, flat(RH)), (180, flat(RH)), (186, safe), (204, safe), (214, trig)], f)
                if now <= 124:
                    if now > 62:
                        Vc = track([(62, W), (72, lambda: W @ off(.10)), (77, lambda: W @ off(.10)), (90, lambda: W @ off(.40))], now)
                        R = track([(62, lambda: W @ B @ gripC[0]), (75, lambda: Vc @ gripV[0]), (91, lambda: Vc @ gripV[0]), (103, lambda: C @ Matrix.Translation((-.42, -.05, -.12)) @ W.to_quaternion().to_matrix().to_4x4() @ Matrix.Translation(-gripV[0].to_translation()) @ gripV[0]), (124, lambda: rest @ gripA[0])], now)
                        fr = track([(62, gripC[1]), (67, flat(RH)), (72, flat(RH)), (77, gripV[1]), (89, gripV[1]), (92, flat(RH)), (119, flat(RH)), (124, gripA[1])], now)
                    else:
                        Vc = W
                    t = max(0, now - 90) / 30                                    # soltada: cae al piso
                    Rd = Matrix.Translation((-.35 * t, .1 * t, -4.9 * t * t)) @ (Vc @ Matrix.Rotation(-3.5 * t, 4, "X"))
                    if now >= OUT:
                        Rd = rest
                h = track([(0, 0.), (18, 1.), (190, 1.), (208, 0.)], f)
                see = track([(0, W @ V((0, -.2, .1))), (34, W @ V((0, .5, .08))), (62, W @ V((0, .5, .08))), (84, S + V((-.45, -.35, -.05))), (110, W @ V((0, .55, .08))), (170, W @ V((0, .4, .08))), (190, W @ V((0, 0, .08)))], f)
                nk, hd = b2.world["neck"].to_quaternion(), b2.world["head"].to_quaternion()
                look(body, see)
                body.set_rot("neck", nk.slerp(body.world["neck"].to_quaternion(), h).to_matrix()); q = body.world["head"].to_quaternion()
                body.set_rot("head", hd.slerp(q, h).to_matrix())
                put_hands(body, W, R, W @ GL, fr, g["fingers_L"], "%s_reload%s@%d" % (tag, st, f))
                return W, W.inverted() @ Rd, B
            OUT = 90 + (10 if st else 13)
            bake(tag + "_reload" + st, base, 266, reload, events=[{"frame": 0, "event": "round_out"}, {"frame": 44, "event": "breech_open"}, {"frame": OUT, "event": "case_out"}, {"frame": 125, "event": "round_in_hand"}, {"frame": 190, "event": "round_seated"}, {"frame": 208, "event": "breech_closed"}])
    for base in ("walk_forward", "run_forward", "walk_crouching_forward"):
        n = table[base]["frames"]

        def move(body, f):
            W = carried(body, f)
            put_hands(body, W, W @ GR, W @ GL, safe, g["fingers_L"], tag + "_" + base)
            return W, I, I
        bake("%s_%s" % (tag, base), base, n, move, True, speed=True)

# ---------------------------------------------------------------- fusiles y ametralladoras
def shift(x, y, z):
    return Matrix.Translation((x, y, z))


def about(p, M):
    return Matrix.Translation(p) @ M @ Matrix.Translation(-p)


def hook(hand, p, d, back, n=.150, curl=(16, 34, 20)):
    """Dedos enganchados por delante de una palanca en p: d hacia donde apuntan, back hacia donde se tira."""
    d = d.normalized(); q = (back - d * back.dot(d)).normalized()             # la palma mira hacia atrás
    f = q.cross(d) if hand.s == "_L" else d.cross(q)
    R3 = Matrix((d, f, q)).transposed() @ hand.axes.transposed()
    M = Matrix.Translation(p - d * n - q * .010) @ R3.to_4x4() @ Matrix.Translation(-hand.wrist) @ hand.rest
    b = {}
    for k in ("index", "middle", "ring", "pinky"):
        b.update(hand.quats(k, [math.radians(a) for a in curl]))
    b.update(hand.quats("thumb", [math.radians(a) for a in (15, 20, 15)]))
    return M, b


X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
RIFLES = {"ak74m": ("ak", 0), "ak105": ("ak", 0), "mk18": ("ar", 0)}
MGS = {"pkm": (560, 236), "pkp": (600, 226), "m249": (690, 204)}               # dónde apoya la mano para abrir la tapa
STANCE = (("", "idle_aiming"), ("_crouch", "idle_crouching_aiming"), ("_prone", "prone_idle"))
for WEAPON in (*RIFLES, *MGS):
    g, gun = H.g[WEAPON], guns[WEAPON]
    GUN = H.gun_from_hand(WEAPON)
    GR, GL = mat(g["right"]), mat(g["left"])
    kids = {c.name.split(".")[-1]: c for c in gun.children}
    safe, trig, FL = dict(g["fingers_R"], **g["index_safe"]), dict(g["fingers_R"], **g["index_trigger"]), g["fingers_L"]
    bolt = kids["bolt"]
    vs = [v.co + bolt.location for v in bolt.data.vertices]
    knob = min(vs, key=lambda v: v.x)                                        # la punta de la palanca, a la derecha
    knob = sum((v for v in vs if v.x < knob.x + .006), V()) / sum(v.x < knob.x + .006 for v in vs)
    hR = hook(RH, knob + V((.004, 0, 0)), V((.80, -.60, .10)), Y)
    piece = kids.get("mag") or kids["ammo_box"]
    pv = [v.co + piece.location for v in piece.data.vertices]
    top, low = max(v.z for v in pv), min(v.z for v in pv)
    band = lambda a, b: [v for v in pv if low + (top - low) * a <= v.z <= low + (top - low) * b]
    mean = lambda q: sum(q, V()) / len(q)
    if WEAPON in RIFLES:
        axis = (mean(band(.65, .85)) - mean(band(.2, .4))).normalized()
        core = mean(band(.40, .60)); core.x = 0
        lip = V((0, min(v.y for v in band(.85, 1)), top))
        gP = grab(LH, piece, rot(V((0, -1, 0)), axis, 25), axis, core, along=.078)
        if RIFLES[WEAPON][0] == "ak":                                        # el AK gira sobre la uña de adelante; el AR sale derecho
            tip = lambda t: about(lip, Matrix.Rotation(math.radians(-34 * min(1, t * 2)), 4, "X"))
            out = lambda t: shift(0, -.03 * max(0, t - .4), -.17 * max(0, t - .4) / .6) @ tip(t)
        else:
            out = lambda t: Matrix.Translation(-axis * .17 * t)
        slap = at(WEAPON, (800, 318))
        whole = K.tree(gun)
        gS = (LH.place(V((0, -.45, .9)), V((0, .9, .45)), slap, whole, along=.085), flat(LH, 8))
    else:
        core = V((0, mean(pv).y, low))
        gP = grab(LH, piece, rot(V((-1, 0, 0)), Z, 38), rot(V((0, -1, 0)), Z, 38), core, along=.075)
        out = lambda t: shift(.16 * max(0, t - .5) * 2, 0, -.13 * min(1, t * 1.6))
        cover = kids["cover"]; pin = cover.location.copy()
        gC = grab(LH, cover, rot(V((-1, 0, 0)), Z, -20), rot(V((0, 1, 0)), Z, -20), at(WEAPON, MGS[WEAPON]), along=.085)

    for st, base in STANCE:
        prone = st == "_prone"

        def start(body):
            """Pose de puntería de la que sale y a la que vuelve."""
            if prone:
                return K.level(body.world["hand_R"] @ mat(H.d["mocap_gun"]), WEAPON)
            return H.aim(body, WEAPON, base)

        def lower(body, up, big):
            if prone:                                                        # tendido no hay lugar abajo: el arma se acuesta y el cargador mira a la izquierda
                M = up.copy(); M.translation.z += .035
                return M @ Matrix.Rotation(math.radians(-68), 4, "Y")
            S = (body.pos("upperarm_R") + body.pos("upperarm_L")) / 2
            return Matrix.Translation(S + (V((-.120, -.205, -.240)) if big else V((-.125, -.225, -.165)))) @ facing(V((.16, -.95, .14 if big else .28))) @ Matrix.Rotation(math.radians(-14), 4, "Y")

        def pouch(body):
            """De dónde sale el repuesto: bolsillo del pecho o, tendido y con la caja, el costado izquierdo."""
            C = body.world["chest"] @ body.rest["chest"].inverted()
            p = C @ (V((.215, -.125, 1.12)) if prone else V((.095, -.215, 1.175)) if WEAPON in RIFLES else V((.225, -.10, 1.10)))
            if prone:
                p.z = max(p.z, .13)
            d = (C.to_3x3() @ V((0, -1, 0))) if not prone else V((.35, -1, 0))
            d.z = 0
            return p, d

        def turn_head(body, h, see, nk, hd):
            if prone:
                return
            look(body, see)
            body.set_rot("neck", nk.slerp(body.world["neck"].to_quaternion(), h).to_matrix()); q = body.world["head"].to_quaternion()
            body.set_rot("head", hd.slerp(q, h).to_matrix())

        def around(M, f, a, b, c, d):
            """Tendido, la mano rodea el hombro por afuera al ir y venir del bolsillo: si pasa por debajo, el brazo se da vuelta."""
            if prone:
                for p, q in ((a, b), (c, d)):
                    if p < f < q:
                        M.translation.x += .24 * math.sin(math.pi * (f - p) / (q - p)) ** 2

        def begin(body, f, n, big):
            lean = track([(0, 0.), (14, 1.), (n - 18, 1.), (n - 2, 0.)], f)
            if not prone:
                body.turn("spine_02", X, (10 if big else 6) * lean)
            b2 = K.Body(rig); b2.local = dict(body.local); b2.fk()
            up = start(b2)
            down = lower(body, up, big)
            if prone and big:                                                # la tapa se abre con el arma derecha; se acuesta solo para cambiar la caja
                flat_ = up.copy(); flat_.translation.z += .035; flat_.translation += flat_.to_3x3() @ V((0, .05, 0))
                down = track([(0, flat_), (50, flat_), (62, down), (136, down), (148, flat_)], f)
            W = track([(0, up), (15, down), (n - 20, down), (n - 2, up)], f)
            k = track([(0, 1.), (15, 0.), (n - 20, 0.), (n - 2, 1.)], f)
            for b in ("spine_02", "chest"):                                  # el giro del torso de la puntería entra y sale con ella
                body.local[b] = body.local[b].lerp(b2.local[b], k)
            body.fk()
            return W, b2.world["neck"].to_quaternion(), b2.world["head"].to_quaternion(), track([(0, 0.), (12, 1.), (n - 26, 1.), (n - 8, 0.)], f)

        if WEAPON in RIFLES:
            ak = RIFLES[WEAPON][0] == "ak"
            n = 130 if ak else 116

            def reload(body, f):
                W, nk, hd, h = begin(body, f, n, False)
                p, d = pouch(body)
                PM = Matrix.Translation(p) @ facing(d) @ Matrix.Translation(-core)
                Md = track([(0, W), (24, W), (30, lambda: W @ out(.5)), (36, lambda: W @ out(1)), (47, PM), (55, PM), (69, lambda: W @ out(1)), (75, lambda: W @ out(.5)), (81, lambda: W @ I)], f)
                around(Md, f, 36, 47, 55, 69)
                turn_head(body, h, W @ V((0, -.12, -.02)), nk, hd)
                if ak:
                    L = track([(0, lambda: W @ GL), (9, lambda: W @ GL), (22, lambda: Md @ gP[0]), (84, lambda: Md @ gP[0]), (97, lambda: W @ GL)], f)
                    fl = track([(0, FL), (9, FL), (14, flat(LH, 10)), (20, flat(LH, 14)), (24, gP[1]), (83, gP[1]), (87, flat(LH, 12)), (93, flat(LH, 12)), (98, FL)], f)
                    back = track([(0, 1.), (99, 1.), (102, 0.)], f)
                    pullb = track([(0, 0.), (93, 0.), (99, 1.), (104, 1.)], f)
                    T = shift(0, .070 * back + .022 * max(0., pullb if f < 100 else 0.) * back, 0)
                    hand = lambda: W @ shift(0, .070 + .022 * pullb, 0) @ hR[0]
                    R = track([(0, lambda: W @ GR), (81, lambda: W @ GR), (92, hand), (101, hand), (112, lambda: W @ GR)], f)
                    fr = track([(0, trig), (8, safe), (82, safe), (87, flat(RH)), (92, hR[1]), (101, hR[1]), (106, flat(RH)), (112, safe), (120, safe), (128, trig)], f)
                else:
                    L = track([(0, lambda: W @ GL), (9, lambda: W @ GL), (22, lambda: Md @ gP[0]), (83, lambda: Md @ gP[0]), (90, lambda: W @ shift(.03, 0, 0) @ gS[0]), (93, lambda: W @ gS[0]), (95, lambda: W @ gS[0]), (106, lambda: W @ GL)], f)
                    fl = track([(0, FL), (9, FL), (14, flat(LH, 10)), (20, flat(LH, 14)), (24, gP[1]), (82, gP[1]), (86, gS[1]), (100, gS[1]), (107, FL)], f)
                    T = shift(0, .070 * track([(0, 1.), (93, 1.), (95, 0.)], f), 0)
                    R, fr = W @ GR, track([(0, trig), (8, safe), (106, safe), (114, trig)], f)
                put_hands(body, W, R, L, fr, fl, "%s_reload%s@%d" % (WEAPON, st, f))
                return W, W.inverted() @ Md, I, T
            bake("%s_reload%s" % (WEAPON, st), base, n, reload, events=[{"frame": 0, "event": "bolt_back"}, {"frame": 47, "event": "mag_out"}, {"frame": 54, "event": "mag_in_hand"}, {"frame": 81, "event": "mag_seated"}, {"frame": 100 if ak else 93, "event": "bolt_release"}])
        else:
            n = 240
            gB = (LH.place(V((-1, 0, 0)), V((0, 1, 0)), at(WEAPON, (870, 240)), K.tree(gun, ("warhead", "belt", "cover")), along=.095), flat(LH, 12))
            hang = -1 if WEAPON != "m249" else 1
            SLACK = [(0, 0.), (62, 0.), (74, 1.), (143, 1.), (153, 0.)]

            def reload(body, f):
                W, nk, hd, h = begin(body, f, n, True)
                now, f = f, f if f <= 137 else max(137, f - 14)                  # 14 cuadros para acomodar la cinta en la bandeja
                p, d = pouch(body)
                PM = Matrix.Translation(p) @ facing(d) @ Matrix.Translation(-mean(pv))
                ang = track([(0, 0.), (30, 0.), (48, 98.), (146, 98.), (160, 0.)], f)
                B = about(pin, Matrix.Rotation(math.radians(ang), 4, "X"))
                c0 = at(WEAPON, MGS[WEAPON])
                hold_ = min(ang, 36)                                          # la mano la levanta y la suelta; termina de caer sola
                lid = lambda: W @ Matrix.Translation(about(pin, Matrix.Rotation(math.radians(hold_), 4, "X")) @ c0 - c0) @ about(c0, Matrix.Rotation(math.radians(hold_ * .35), 4, "X")) @ gC[0]
                Md = track([(0, W), (64, W), (71, lambda: W @ out(.5)), (79, lambda: W @ out(1)), (94, PM), (104, PM), (120, lambda: W @ out(1)), (127, lambda: W @ out(.5)), (134, lambda: W @ I)], f)
                around(Md, f, 79, 94, 104, 120)
                turn_head(body, h, W @ V((0, -.12, .02)), nk, hd)
                L = track([(0, lambda: W @ GL), (12, lambda: W @ GL), (27, lid), (47, lid), (62, lambda: Md @ gP[0]), (137, lambda: Md @ gP[0]), (150, lid), (162, lid), (177, lambda: W @ GL)], f)
                fl = track([(0, FL), (12, FL), (17, flat(LH)), (24, flat(LH)), (28, gC[1]), (46, gC[1]), (51, flat(LH)), (59, flat(LH)), (63, gP[1]), (136, gP[1]), (141, flat(LH)), (147, flat(LH)), (151, flat(LH, 10)), (170, flat(LH, 10)), (178, FL)], f)
                if 137 < now < 164:
                    L = track([(137, lambda: Md @ gP[0]), (145, lambda: W @ shift(hang * .030, 0, -.020 if hang < 0 else -.05) @ gB[0]), (153, lambda: W @ gB[0]), (155, lambda: W @ gB[0]), (164, lid)], now)
                    fl = track([(137, gP[1]), (142, flat(LH, 22)), (146, flat(LH, 34)), (153, gB[1]), (164, flat(LH, 6))], now)
                pullb = track([(0, 0.), (184, 0.), (193, 1.), (195, 1.), (199, 0.)], f)
                T = shift(0, .100 * pullb, 0)
                hand = lambda: W @ shift(0, .100 * pullb, 0) @ hR[0]
                R = track([(0, lambda: W @ GR), (170, lambda: W @ GR), (182, hand), (200, hand), (211, lambda: W @ GR)], f)
                fr = track([(0, trig), (8, safe), (171, safe), (176, flat(RH)), (182, hR[1]), (199, hR[1]), (204, flat(RH)), (211, safe), (218, safe), (225, trig)], f)
                put_hands(body, W, R, L, fr, fl, "%s_reload%s@%d" % (WEAPON, st, f))
                return W, W.inverted() @ Md, B, T
            bake("%s_reload%s" % (WEAPON, st), base, n, reload, events=[{"frame": 48, "event": "cover_open"}, {"frame": 94, "event": "ammo_out"}, {"frame": 103, "event": "ammo_in_hand"}, {"frame": 134, "event": "ammo_seated"}, {"frame": 153, "event": "belt_laid"}, {"frame": 174, "event": "cover_closed"}, {"frame": 207, "event": "bolt_back"}], extra={"belt_slack": SLACK})

# ---------------------------------------------------------------- guardar en la espalda y sacar (JUG-350)
SLING = json.load(open(os.path.join(src, "slings.json")))
SWITCH, HUNG = 44, 27                                                         # duración y cuadro en el que el arma queda colgada
gA = H.g["ak74m"]
for WEAPON in ("ak74m", "ak105", "mk18", "rpg7", "carl_gustaf"):
    g = H.g[WEAPON]; GUN = H.gun_from_hand(WEAPON); GR, GL = mat(g["right"]), mat(g["left"])
    big = WEAPON in AXIS
    tag = {"rpg7": "rpg", "carl_gustaf": "cg"}.get(WEAPON, WEAPON); A = AXIS.get(WEAPON)
    q = SLING[WEAPON]; SLOT = Matrix((q[:4], q[4:8], q[8:], (0, 0, 0, 1)))
    safe, FL = dict(g["fingers_R"], **g["index_safe"]), g["fingers_L"]
    side = -1 if big else 1                                                   # el lanzacohetes lo cuelga la derecha; el fusil, la izquierda
    for st, base in (("", "idle"), ("_crouch", "idle_crouching")):
        def stow(body, f, back=False):
            k = SWITCH - 1 - f if back else f
            W0 = body.world["hand_R"] @ mat(H.d["mocap_gun"])
            NR, NL = W0 @ mat(gA["right"]), W0 @ mat(gA["left"])               # manos vacías al frente: igual para todas las armas, así se encadenan
            if big:
                nk, hd = body.world["neck"].to_quaternion(), body.world["head"].to_quaternion()
                W0 = carried(body, f); h = track([(0, 1.), (12, 0.)], k)
                body.set_rot("neck", nk.slerp(body.world["neck"].to_quaternion(), h).to_matrix()); q = body.world["head"].to_quaternion()
                body.set_rot("head", hd.slerp(q, h).to_matrix())
            C = body.world["chest"] @ body.rest["chest"].inverted()
            put = lambda x, y, dz, lean: C @ Matrix.Translation((x * side, y, SLOT.translation.z + dz)) @ Matrix.Rotation(math.radians(lean), 4, "X") @ SLOT.to_3x3().to_4x4()
            W = track([(0, W0), (10, put(.34, -.26, .06, 14)), (19, put(.40, .02, .14, 0)), (HUNG, C @ SLOT)], k)
            out_ = lerp(W @ (GR if big else GL), NR if big else NL, .5); out_.translation = C @ V((.38 * side, -.12, 1.52))      # vacía, vuelve por encima del hombro
            hold_, free = [(0, lambda: W @ (GR if big else GL)), (HUNG + 1, lambda: W @ (GR if big else GL)), (HUNG + 8, out_), (SWITCH - 1, NR if big else NL)], [(0, lambda: W @ (GL if big else GR)), (2, lambda: W @ (GL if big else GR)), (11, NL if big else NR)]
            fh = [(0, safe if big else FL), (HUNG, safe if big else FL), (HUNG + 4, flat(RH if big else LH, 12)), (SWITCH - 1, flat(RH if big else LH, 20))]
            ff = [(0, FL if big else safe), (1, FL if big else safe), (5, flat(LH if big else RH, 12)), (11, flat(LH if big else RH, 20))]
            R, L, fr, fl = (track(hold_, k), track(free, k), track(fh, k), track(ff, k)) if big else (track(free, k), track(hold_, k), track(ff, k), track(fh, k))
            put_hands(body, W, R, L, fr, fl, "%s_stow%s@%d" % (tag, st, f))
            return W, I, I
        bake("%s_stow%s" % (tag, st), base, SWITCH, stow, events=[{"frame": HUNG, "event": "stowed"}])
        bake("%s_draw%s" % (tag, st), base, SWITCH, lambda body, f: stow(body, f, True), events=[{"frame": SWITCH - 1 - HUNG, "event": "drawn"}])

# ---------------------------------------------------------------- lo que faltaba en las capturas: el otro lado y el arrastre hacia adelante
SWAP = lambda n: n[:-1] + ("R" if n[-1] == "L" else "L") if n.endswith(("_L", "_R")) else n
ARMS = ("clavicle", "upperarm", "forearm", "hand", "thumb", "index", "middle", "ring", "pinky")


def mirror(body, f):
    """Espejo de piernas, torso y cabeza. Los brazos conservan su lado respecto del pecho: el arma sigue en la derecha."""
    b = K.Body(rig); b.local = dict(body.local); b.fk()
    for n in body.names:
        if n.startswith(ARMS) or n.startswith("prop") or n == "root":
            continue
        q = (b.world[SWAP(n)].to_3x3() @ b.rest[SWAP(n)].to_3x3().inverted()).to_quaternion()
        body.set_rot(n, Quaternion((q.w, q.x, -q.y, -q.z)).to_matrix() @ body.rest[n].to_3x3())
        if n == "pelvis":
            p = b.pos(n); m = body.world[body.parent[n]] @ body.rel[n] if body.parent[n] else body.rel[n]
            body.local[n] = Matrix.LocRotScale(m.inverted() @ V((-p.x, p.y, p.z)), body.local[n].to_quaternion(), None)
            body.fk(n)
    return I, I, I


def mirror_aim(body, f):
    """Espejo en el que el cañón también apunta al otro lado, con el arma siempre a la derecha."""
    mg, ml = mat(H.d["mocap_gun"]), mat(H.d["mocap_left"])
    R = (body.world["hand_R"] @ mg).to_3x3()
    mirror(body, f)
    y = R.col[1]; z = R.col[2]
    y, z = V((-y.x, y.y, y.z)), V((-z.x, z.y, z.z))
    x = y.cross(z).normalized()
    W = Matrix.Translation((body.world["hand_R"] @ mg).to_translation()) @ Matrix((x, y, x.cross(y))).transposed().to_4x4()
    body.arm("_R", W @ mg.inverted()); body.arm("_L", W @ ml)
    return I, I, I


WEAPON = "ak74m"; GUN = H.gun_from_hand(WEAPON)
bake("taking_cover_left", "taking_cover_right", table["taking_cover_right"]["frames"], mirror, True, props=False, extra={"mirrored": True})
for name, base, loop in (("crouch_strafe_run_right", "crouch_strafe_run_left", True), ("leave_cover_right", "leave_cover_left", False)):
    e = {k: v for k, v in table[base].items() if k in ("speed", "path")}
    e["mirrored"] = True
    if "path" in e:
        e["path"] = [[-x, z] for x, z in e["path"]]
    if loop:
        d = table[base]["direction"]; e["direction"] = [-d[0], d[1]]
    bake(name, base, table[base]["frames"], mirror_aim, loop, props=False, extra=e)
bake("prone_roll_left", "prone_roll_right", table["prone_roll_right"]["frames"], mirror, props=False, extra={"mirrored": True})
for name, base, loop in (("crawl_forward_in_prone", "crawl_backwards_in_prone", True), ("prone_forward_start", "prone_backwards_stop", False)):
    n = table[base]["frames"]; act = bpy.data.actions[base]

    def back(body, f):
        body.read(act, n - 1 - f)
        return I, I, I
    e = {"reversed": True}
    if loop:
        e.update(speed=table[base]["speed"], direction=[-v for v in table[base]["direction"]])
    bake(name, base, n, back, loop, props=False, extra=e)
for n, f0, f1 in (("toss_grenade", 20, 56), ("throw_grenade", 20, 60)):
    table[n]["events"] = [{"frame": f0, "event": "grenade_in_hand"}, {"frame": f1, "event": "grenade_release"}]

DERIVED = ("crouch_strafe_run_right", "leave_cover_right", "taking_cover_left", "prone_roll_left", "crawl_forward_in_prone", "prone_forward_start")
far = {}
for n, r, l in missing:
    k = n.split("@")[0]
    far.setdefault(k, []).append((n.split("@")[-1], r, l))
for k, v in far.items():
    print("NO LLEGA", k, len(v), "cuadros; peor derecha %d mm, izquierda %d mm" % (max(q[1] for q in v), max(q[2] for q in v)), v[0][0], v[-1][0])
rig.animation_data.action = None
for t in list(rig.animation_data.nla_tracks):
    if t.name.split("_")[0] in K.PROPS or t.name in DERIVED:
        rig.animation_data.nla_tracks.remove(t)
for n in table:
    if n.split("_")[0] in K.PROPS or n in DERIVED:
        t = rig.animation_data.nla_tracks.new(); t.name = n; t.strips.new(n, 0, bpy.data.actions[n]); t.mute = True
for o in list(bpy.data.objects):
    if o.name.split(".")[0] in K.VIEW:
        bpy.data.objects.remove(o, do_unlink=True)
json.dump(table, open(os.path.join(src, "animations.json"), "w"), indent=1)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.outliner.orphans_purge(do_recursive=True)
bpy.ops.wm.save_mainfile()
