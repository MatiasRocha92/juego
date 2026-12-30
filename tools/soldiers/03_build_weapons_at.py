"""Fase 3 (JUG-344), lanzacohetes: RPG-7, RPG-7V2 y Carl Gustaf M4. Hijos: warhead (se oculta al disparar), muzzle_point, backblast_point.
blender -b --factory-startup --python-exit-code 1 --python tools/soldiers/03_build_weapons_at.py   -> source/weapons_at.blend"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from weapon_kit import *  # noqa: E402,F403


def vanes(g, x0, x1, y, r0, r1, mat, n=6, wide=5.):
    """Corona de aletas alrededor del cohete."""
    for i in range(n):
        a = 2 * math.pi * i / n
        d = Vector((math.sin(a), 0, math.cos(a))); w = d.cross(Vector((0, 1, 0))) * wide / 2000
        c0, c1 = g.P(x0, y), g.P(x1, y); m = g.mm / 1000
        q = [c0 + d * r0 * .7 * m, c0 + d * r0 * m, c1 + d * r1 * m, c1 + d * r0 * .7 * m]
        vs = [p + w for p in q] + [p - w for p in q]
        me = bpy.data.meshes.new("v"); me.from_pydata(vs, [], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        g.put(me, mat)


def rocket(g, tandem):
    y = 243
    if tandem:                                                      # PG-7VR: precarga adelante y ojiva de 105 mm
        g.turn(y, [(-168, 9), (-160, 18), (-116, 19)], ALU); g.turn(y, [(-116, 20), (-112, 22), (-14, 22), (-10, 25)], OLIVE)
        g.turn(y, [(-12, 25), (20, 38), (160, 74), (163, 78), (212, 78), (215, 76), (335, 75), (470, 38), (488, 32), (552, 27)], OLIVE, seg=44)
        for i in range(6):
            a = i * math.pi / 3 + .3
            g.tube([(18, y - 38 * math.cos(a), 38 * math.sin(a) * g.mm), (150, y - 73 * math.cos(a), 73 * math.sin(a) * g.mm)], 3, OLIVE, 8)
    else:                                                           # PG-7V
        g.turn(y, [(6, 13), (10, 16), (30, 16), (32, 18), (40, 18)], ALU); g.turn(y, [(40, 20), (54, 20), (56, 22)], OLIVE)
        g.turn(y, [(54, 22), (262, 64), (265, 68), (268, 69), (316, 69), (319, 67), (322, 68), (350, 67), (466, 36), (484, 31), (552, 26)], OLIVE, seg=44)
        for i in range(6):
            a = i * math.pi / 3 + .3
            g.tube([(82, y - 27 * math.cos(a), 27 * math.sin(a) * g.mm), (258, y - 63 * math.cos(a), 63 * math.sin(a) * g.mm)], 3, OLIVE, 8)
    vanes(g, 486, 546, y, 32, 50, OLIVE, 10, 7)
    g.turn(y, [(480, 36), (486, 39), (500, 39), (502, 33)], OLIVE)
    # motor y aletas dentro del tubo: se ven solo cuando el cohete sale
    g.turn(y, [(548, 26), (690, 26), (692, 28), (720, 28), (722, 26), (900, 26), (902, 29), (930, 29), (932, 22), (1120, 22), (1124, 26), (1140, 26)], OLIVE)
    vanes(g, 940, 1115, y, 22, 30, OLIVE, 4, 2)


def rpg7(name, v2):
    g = Gun(name).view(-1, .6667, 856, 425)
    wood, y = DARKWOOD if v2 else WOOD, 243
    # tubo: entra vacío de punta a punta
    g.turn(y, [(549, 34), (552, 38), (574, 38), (577, 35), (640, 35), (642, 37), (680, 37), (683, 35), (733, 35), (735, 38), (768, 38), (770, 36), (888, 36), (900, 38), (930, 48), (948, 51), (1142, 51)], METAL, seg=40)
    bore(g, 549, y, 30)
    g.turn(y, [(1140, 53), (1405, 53), (1430, 51), (1475, 45), (1505, 43), (1735, 41)], wood, seg=40)
    for x0, x1, r in ((1140, 1164, 57), (1504, 1520, 48), (1704, 1720, 47)):
        g.turn(y, [(x0, r), (x1, r)], METAL, seg=40); g.flat([(x0 + 1, y - r - 12, 4), (x1 - 3, y - r - 12, 4), (x1 - 2, y - r + 6), (x0 + 1, y - r + 6)], 12, METAL, 1.4, 3); g.disc((x0 + x1) / 2, y - r - 6, 4, -8, 8, STEEL, 10)
    g.turn(y, [(1732, 38), (1736, 40), (1750, 40), (1752, 36), (1768, 36), (1790, 41), (1948, 68), (1954, 88), (1958, 93), (1964, 93), (1970, 88)], METAL, seg=44, cap=False)
    ax = lambda t, a, r: g.P(t, y - r * math.cos(a)) + Vector((math.sin(a) * r * g.mm / 1000, 0, 0))
    g.lathe(ax, [(1969, 87.2), (1962, 84), (1950, 64), (1800, 37)], METAL, seg=44, cap=False)
    g.lathe(ax, [(1801, 38), (1800, 38)], HOLE, seg=36)
    # alza y punto de mira plegables
    g.flat([(582, 171, 4), (676, 171, 4), (679, 204), (672, 214), (586, 214), (579, 204)], 26, METAL, 2, 3)
    for x in (613, 642):
        g.both(x, 185, 6, 13, 1.4, ALU)
    g.flat([(582, 176), (582, 134, 8), (597, 105, 3), (606, 105, 3), (604, 130), (604, 176)], 15, METAL, 1.6, 3, holes=[[(588, 160), (588, 140), (597, 128), (598, 160)]])
    # visor óptico PGO-7
    k = 42                                                           # la mira va al costado izquierdo: deja sitio a la mejilla sobre el tubo
    g.flat([(960, 250), (1128, 250), (1128, 284), (960, 286)], 7, METAL, 1.4, 3, 34, holes=[pill(985, 267, 1016, 267, 6), pill(1066, 267, 1092, 267, 6)])
    for x in (968, 1108):
        g.disc(x, 267, 6, 36, 40, STEEL, 12, slot=True)
    g.flat([(1000, 180), (1088, 180), (1090, 232, 6), (1070, 244), (1016, 244), (998, 232, 6)], 30, METAL, 2, 4, k + 8); g.flat([(1006, 146), (1084, 146), (1084, 188), (1006, 188)], 26, METAL, 2, 4, k)
    g.strip([(1008, 222), (1040, 226), (1070, 212), (1086, 214)], 6, 3, METAL, 24, .8); g.disc(980, 178, 18, k - 14, k + 16, METAL, 22, ribs=22, depth=.06); g.disc(1045, 176, 15, k + 10, k + 20, METAL, 20, slot=True); g.disc(1071, 160, 7, k + 8, k + 16, STEEL, 12)
    g.flat([(972, 46, 4), (1013, 42, 4), (1040, 58), (1062, 78), (1066, 100), (1066, 148), (1006, 148), (1002, 126), (974, 122, 4)], 40, METAL, 3, 4, k, res=2)
    g.disc(992, 71, 21, k + 18, k + 25, METAL, 26); g.disc(992, 71, 14, k + 24, k + 27, METAL, 22, slot=True); g.disc(992, 71, 14, k - 18, k - 23, METAL, 22)
    g.turn(76, [(950, 21), (954, 22), (974, 22)], METAL, k, ribs=20, depth=.05); g.turn(76, [(949.4, 17), (950, 17)], LENS, k)
    g.turn(125, [(1064, 23), (1090, 23), (1092, 30), (1126, 30), (1130, 26), (1134, 34), (1140, 30), (1146, 36), (1152, 32), (1156, 38), (1165, 38)], METAL, k); g.turn(125, [(1165, 30), (1165.8, 29)], LENS, k)
    g.tube([(1106, 100, k), (1104, 78, k), (1110, 58, k), (1126, 48, k), (1140, 47, k)], 11, METAL); g.turn(47, [(1132, 14), (1136, 17), (1148, 17), (1150, 14), (1154, 18), (1160, 18)], METAL, k); g.turn(47, [(1160, 13), (1160.8, 12)], LENS, k)
    # disparador
    g.flat([(770, 270), (892, 270), (892, 300), (886, 394, 4), (812, 396, 4), (806, 350), (782, 306, 6), (770, 300)], 28, ALU, 2, 4)
    g.flat(rect(738, 274, 772, 306), 16, METAL, 2, 4); g.flat(rect(884, 274, 916, 308), 16, METAL, 2, 5)
    for x, yy, r in ((752, 293, 7), (899, 297, 8), (796, 302, 6), (852, 306, 6), (878, 294, 6), (828, 362, 10), (871, 367, 8)):
        g.both(x, yy, r, 8 if x < 760 or x > 890 else 14, 1.6, METAL, slot=r > 7)
    g.strip([(746, 296), (741, 330), (752, 362), (780, 377), (816, 387)], 7, 13, METAL)
    g.strip([(792, 300), (801, 325), (798, 346), (788, 362)], 9, 8, METAL, bevel=1.6)
    g.strip([(890, 318), (904, 326), (914, 330)], 8, 9, METAL); g.strip([(884, 368), (900, 374), (908, 366)], 7, 9, METAL)
    g.loft([((816, 394), (888, 394)), ((822, 440), (893, 440)), ((827, 490), (900, 488)), ((828, 506), (902, 504)), ((838, 513), (892, 512))], [30, 31, 32, 32, 27], wood, p=3.4, over=2.5)
    g.loft([((1034, 300), (1130, 300)), ((1036, 312), (1128, 312)), ((1048, 328), (1114, 326)), ((1049, 446), (1112, 446)), ((1056, 459), (1104, 459))], [30, 30, 30, 30, 25], wood, p=3.4, over=2.5)
    for s in (1, -1):
        for x0, yy0, x1, yy1, n in ((834, 404, 846, 498, 4), (1061, 318, 1061, 446, 4)):
            for i in range(n):
                q = i * 14.
                g.strip([(x0 + q, yy0), (x1 + q, yy1)], 3, 1.4, DARKWOOD, s * 15.6, .4, False)
        g.disc(857, 460, 8, s * 15, s * 17.4, METAL, 16, slot=True); g.disc(1081, 385, 8, s * 14.4, s * 16.6, METAL, 16, slot=True)
    if v2:                                                          # el V2 lleva riel corto y correa de tope distintos
        g.rail(690, 730, 214, METAL, rise=7)
    g.part("warhead", 550, y)
    rocket(g, v2)
    g.part()
    g.point("muzzle_point", 549, y); g.point("backblast_point", 1971, y)
    return g.build()


def carl_gustaf():
    g = Gun("carl_gustaf").view(-1, .7267, 560, 330)
    y = 212
    g.turn(y, [(55, 70), (60, 73), (80, 73), (82, 68), (1200, 68)], OLIVE, seg=56, cap=False)
    g.lathe(lambda t, a, r: g.P(t, y - r * math.cos(a)) + Vector((math.sin(a) * r * g.mm / 1000, 0, 0)), [(1200, 68), (1200, 61), (90, 60)], STEEL, seg=48, cap=False); bore(g, 55, y, 60)
    g.part("breech", 1200, y + 36, 70)                                # TC 3-22.84, fig. 2-7 y 2-18: gira hacia la izquierda sobre un perno paralelo al tubo
    g.tube([(1236, y - 82, -14), (1236, y - 96, -20), (1236, y - 112, -27)], [5, 5, 5], METAL); g.tube([(1236, y - 108, -25), (1236, y - 116, -28.5), (1236, y - 124, -32), (1236, y - 132, -35)], [7, 13, 13, 6], METAL)
    g.turn(y, [(1200, 60), (1208, 57), (1388, 84)], OLIVE, seg=56, cap=False); g.turn(y, [(1386, 86), (1392, 89), (1422, 89), (1429, 85)], METAL, seg=56, cap=False)
    ax = lambda t, a, r: g.P(t, y - r * math.cos(a)) + Vector((math.sin(a) * r * g.mm / 1000, 0, 0))
    g.lathe(ax, [(1428, 84.2), (1420, 81), (1300, 64), (1210, 52)], METAL, seg=56, cap=False)
    g.lathe(ax, [(1211, 53), (1210, 53)], HOLE, seg=40)
    g.part()
    for x0, x1 in ((315, 346), (640, 660), (980, 1005)):
        g.turn(y, [(x0, 71), (x1, 71)], METAL, seg=56)
    g.turn(y, [(1003, 71.5), (1118, 71.5)], RUBBER, seg=56); g.turn(y, [(1048, 72.2), (1052, 72.2)], METAL, seg=56)
    n = 16                                                           # almohadilla: media caña por debajo, con esquina redondeada
    vs, fs = [], []
    for j in range(13):
        x = 692 + (984 - 692) * j / 12
        up = .10 + .55 * (1 - max(0, 1 - (x - 692) / 60) ** 2) ** .5
        for i in range(n + 1):
            a = math.pi - (math.pi / 2 + up * .35) + (math.pi + up * .7) * i / n
            for r in (67, 72.5):
                vs.append(ax(x, a, r))
    w = (n + 1) * 2
    for j in range(12):
        for i in range(n):
            a = j * w + i * 2
            fs += [(a + 1, a + 3, a + w + 3, a + w + 1)]
    for i in range(n):
        fs += [(i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1), (12 * w + i * 2, 12 * w + i * 2 + 1, 12 * w + i * 2 + 3, 12 * w + i * 2 + 2)]
    for j in range(12):
        for e in (0, n * 2):
            fs.append((j * w + e, j * w + e + 1, (j + 1) * w + e + 1, (j + 1) * w + e))
    me = bpy.data.meshes.new("pad"); me.from_pydata(vs, [], fs); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); g.put(me, RUBBER)
    # manija, riel y mira
    g.flat([(240, 142, 5), (248, 137), (590, 137), (598, 144), (598, 168, 5), (520, 176), (242, 175, 5)], 36, POLY, 2.4, 4)
    g.flat([(350, 144), (362, 110, 14), (384, 80, 16), (556, 78, 18), (578, 92, 14), (596, 144)], 24, POLY, 4, 6, holes=[[(376, 142, 5), (384, 116, 8), (400, 107, 6), (546, 107, 8), (558, 118, 8), (568, 142, 5)]], res=2)
    for i in range(9):
        g.disc(402 + i * 17, 105, 7, -10, 10, POLY, 12)
    for x in (346, 586):
        g.both(x, 157, 6, 18, 1.4, METAL, slot=True)
    for x in (385, 412, 436, 460):
        g.flat(pill(x, 160, x + 12, 160, 2.4), 36.8, HOLE, .2, 0)
    g.shift = Vector((.058, 0, -.012))                               # riel y mira al costado izquierdo, a la altura del ojo con la mejilla en el tubo
    g.rail(642, 942, 143, METAL, rise=11); acog(g, 700, 128)
    g.flat([(660, 142, 4), (924, 142, 4), (924, 160, 4), (660, 160, 4)], 26, METAL, 2, 3)
    g.shift = None
    for x in (690, 880):
        g.flat([(x - 14, 146), (x + 14, 146), (x + 14, 196), (x - 14, 196)], 34, METAL, 2, 4, 40)
    # caja de mecanismo, a los dos lados
    for s in (1, -1):
        g.flat([(368, 192, 6), (376, 188), (530, 188, 8), (530, 244, 8), (524, 250), (376, 250, 6), (368, 246)], 8, METAL, 1.6, 4, s * 48)
        g.flat([(378, 204), (432, 204), (446, 216), (474, 206), (500, 206, 6), (500, 240, 6), (476, 240), (380, 238)], 5, METAL, 1.4, 4, s * 52.5); g.disc(484, 224, 15, s * 52, s * 57, METAL, 20, slot=True); g.strip([(382, 214), (440, 226), (470, 226)], 8, 3, METAL, s * 55.5, 1)
        g.strip([(90, 196), (176, 194), (182, 204), (182, 220), (176, 230), (92, 230), (86, 222), (86, 204), (90, 196)], 5, 5, METAL, s * 50, 1)
        for x in (104, 130, 156):
            g.flat(rect(x, 198, x + 12, 228), 4, METAL, 1, 3, s * 50)
    # empuñaduras
    g.flat([(85, 280), (138, 280), (142, 292), (134, 304, 4), (94, 304, 4)], 26, RUBBER, 2, 4)
    g.flat([(201, 262, 5), (290, 262, 5), (290, 282, 5), (278, 292), (212, 292), (202, 284, 5)], 32, METAL, 2.2, 4)
    g.loft([((214, 284), (282, 284)), ((221, 300), (278, 300)), ((222, 400), (280, 400)), ((221, 426), (282, 426))], [29, 28, 29, 31], POLY, p=2.8, over=2.5)
    for i in range(7):
        g.loft([((219, 312 + i * 15), (282, 312 + i * 15)), ((219, 319 + i * 15), (282, 319 + i * 15))], 31, POLY, p=2.8, over=1)
    g.flat([(418, 274), (596, 274), (596, 298, 5), (420, 300, 5)], 28, METAL, 1.6, 4)
    for x, yy in ((432, 288), (532, 286), (556, 290), (582, 288)):
        g.both(x, yy, 6, 14, 1.6, METAL, slot=True)
    g.strip([(421, 296), (423, 338), (430, 352), (448, 357), (490, 356), (518, 350)], 6, 13, METAL); g.strip([(477, 296), (479, 318), (474, 334), (462, 345)], 8, 8, METAL, bevel=1.6)
    g.loft([((512, 298), (594, 298)), ((512, 325), (585, 326)), ((520, 360), (588, 352)), ((530, 405), (598, 395)), ((536, 440), (607, 430)), ((534, 456), (608, 442)), ((542, 463), (602, 449))], [29, 30, 31, 32, 32, 32, 27], POLY, p=3, over=3)
    for s in (1, -1):
        g.flat([(534, 352, 6), (572, 346, 6), (586, 436, 6), (556, 444, 6)], 1.8, CHECK, .6, 5, s * 15.2)
    # apoyo de hombro
    g.flat([(770, 276), (872, 276), (870, 322, 6), (836, 326), (812, 334, 6), (812, 404, 4), (770, 407, 4)], 30, OLIVE, 2.2, 4); g.flat(rect(766, 272, 808, 302), 32, METAL, 1.6, 4)
    for yy in (322, 353, 374, 392):
        g.both(790, yy, 7 if yy == 322 else 9, 15, 2, METAL)
    g.strip([(892, 280), (868, 318), (856, 366), (846, 400), (828, 404), (812, 390)], 13, 24, RUBBER, bevel=2)
    # bisagra del venturi
    g.turn(y, [(1124, 72), (1146, 72), (1148, 66), (1176, 66), (1178, 71), (1202, 71)], OLIVE, seg=56)
    for s in (1, -1):
        g.flat([(1140, 194), (1192, 192), (1192, 200), (1224, 198, 5), (1226, 224, 5), (1190, 226), (1186, 230), (1140, 230)], 12, OLIVE, 2, 4, s * 50); g.disc(1160, 212, 8, s * 54, s * 60, STEEL, 16, slot=True)
    g.flat([(1146, 128), (1188, 128), (1196, 180), (1140, 180)], 30, METAL, 2, 5); g.disc(1168, 166, 13, -18, 18, METAL, slot=2)
    g.lathe(lambda t, a, r: g.P(1168, 120) + Vector((math.sin(a) * r, math.cos(a) * r, t)) * g.mm / 1000, [(18 * math.sin(q), max(.5, 18 * math.cos(q))) for q in [-1.45 + i * .29 for i in range(11)]], RUBBER, seg=24)
    g.lathe(lambda t, a, r: g.P(1168, 120) + Vector((math.sin(a) * r, math.cos(a) * r, t)) * g.mm / 1000, [(-26, 7), (-10, 7)], METAL, seg=16)
    g.flat([(1146, 262, 6), (1190, 262, 6), (1190, 292, 6), (1146, 292, 6)], 26, OLIVE, 2.4, 5)
    g.turn(284, [(590, 7), (1196, 7)], METAL); g.turn(284, [(1192, 11), (1206, 11)], RUBBER)
    # granada HEAT de 84 mm, cargada por detrás
    g.part("warhead", 1000, y)
    x, k = lambda q: 420 + (q - 1541), 1.06
    g.turn(y, [(x(1541), 6), (x(1545), 11 * k), (x(1577), 17 * k)], ALU)
    g.turn(y, [(x(1577), 18 * k), (x(1705), 52 * k), (x(1708), 54 * k), (x(1754), 54 * k)], OLIVE, seg=40)
    g.turn(y, [(x(1754), 54 * k), (x(1806), 53 * k), (x(1890), 40 * k)], METAL, seg=40); g.turn(y, [(x(1890), 39 * k), (x(1904), 38 * k)], BRASS, seg=40)
    g.turn(y, [(x(1904), 36 * k), (x(1952), 36 * k)], OLIVE, seg=40); g.turn(y, [(x(1952), 38 * k), (x(1966), 39 * k)], BRASS, seg=40)
    g.turn(y, [(x(1966), 41 * k), (x(2006), 49 * k), (x(2038), 52 * k)], METAL, seg=40); g.turn(y, [(x(2038), 52 * k), (x(2248), 52 * k), (x(2250), 49 * k), (x(2254), 55 * k), (x(2272), 55 * k)], OLIVE, seg=40)
    g.part("case", 1000, y)                                          # vaina vacía: queda en el tubo tras el disparo y se saca al recargar
    g.turn(y, [(x(2000), 50 * k), (x(2038), 52 * k), (x(2248), 52 * k), (x(2250), 49 * k), (x(2254), 55 * k), (x(2272), 55 * k)], OLIVE, seg=40)
    g.turn(y, [(x(1999), 47 * k), (x(2000.5), 47 * k)], HOLE, seg=40); g.turn(y, [(x(2271), 24), (x(2273), 24)], BRASS, seg=24)
    g.part()
    g.point("muzzle_point", 55, y); g.point("backblast_point", 1430, y)
    return g.build()


start()
rpg7("rpg7", False); rpg7("rpg7v2", True); carl_gustaf()
finish("weapons_at.blend")
