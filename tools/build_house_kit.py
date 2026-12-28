"""JUG-306: piezas de las casas rurales (ventanas, molduras, contraventanas, puertas, techito, chimenea, canalón,
bajante, cumbrera, antena), hechas desde cero.

    blender -b --factory-startup --python tools/build_house_kit.py

Sale assets/buildings/kit/house_kit.glb: una malla por pieza, con su nombre. Metros; en Godot x va a lo largo de la
pared, y arriba y z hacia fuera. Origen de cada pieza:
  window_*, arch_*, sill_*, shutter   centro del hueco de la ventana (1,2 × 1,1 m), en el plano medio de la pared
  door_*, canopy                      pie de la puerta (hueco de 1,2 × 2,1 m), en el plano medio de la pared
  chimney_cap                         lo alto de la chimenea (0,5 × 0,5 m)
  fascia, gutter, ridge, ridge_thatch, pipe   1 m a lo largo de x (se estiran), con el borde del tejado en el origen
Los materiales son «huecos» con nombre (frame, trim, accent, shutter, door, metal, wood, roof, masonry, brick,
cement, dark, white): el juego pone el suyo en cada uno (HouseKit).
"""
import bpy, bmesh, math, os
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "buildings", "kit", "house_kit.glb")
SLOTS = ["frame", "trim", "accent", "shutter", "door", "metal", "wood", "roof", "masonry", "brick", "cement", "dark", "white"]
FACE = 0.125          # de medio de la pared a la fachada
W, H = 1.2, 1.1       # hueco de la ventana
DW, DH = 1.2, 2.1     # hueco de la puerta
bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = {}
for slot in SLOTS:
    MATS[slot] = bpy.data.materials.new(slot)


def at(x, y, z):
    """Marco de Godot (x, arriba, fuera) → Blender."""
    return Vector((x, -z, y))


class Part:
    def __init__(self, name):
        self.name, self.bm, self.slots = name, bmesh.new(), []

    def slot(self, name):
        if name not in self.slots:
            self.slots.append(name)
        return self.slots.index(name)

    def paint(self, faces, slot):
        k = self.slot(slot)
        for f in faces:
            f.material_index = k

    def box(self, slot, x0, x1, y0, y1, z0, z1, bevel=0.0, rot=0.0):
        """Caja entre esos límites; `rot` grados alrededor de z, por su centro."""
        c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)); s = Vector((x1 - x0, y1 - y0, z1 - z0))
        geo = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        r = Matrix.Rotation(math.radians(rot), 3, "Z")
        for v in geo:
            p = r @ Vector((v.co.x * s.x, v.co.y * s.y, v.co.z * s.z)) + c
            v.co = at(*p)
        faces = list({f for v in geo for f in v.link_faces})
        if bevel:
            edges = list({e for f in faces for e in f.edges})
            res = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES", profile=0.5)
            faces = list({f for v in res["verts"] for f in v.link_faces} | {f for f in faces if f.is_valid})
        self.paint(faces, slot)

    def prism(self, slot, outline, z0, z1):
        """Contorno (x, y) en sentido antihorario visto desde fuera, extruido de z0 a z1."""
        back = [self.bm.verts.new(at(x, y, z0)) for x, y in outline]
        front = [self.bm.verts.new(at(x, y, z1)) for x, y in outline]
        faces = [self.bm.faces.new(front), self.bm.faces.new(back[::-1])]
        n = len(outline)
        for i in range(n):
            j = (i + 1) % n
            faces.append(self.bm.faces.new((back[i], back[j], front[j], front[i])))
        self.paint(faces, slot)

    def prism_x(self, slot, outline):
        """Perfil (y, z) extruido 1 m a lo largo de x."""
        ends = [[self.bm.verts.new(at(x, y, z)) for y, z in outline] for x in (-0.5, 0.5)]
        n = len(outline)
        self.paint([self.bm.faces.new(ends[0]), self.bm.faces.new(ends[1][::-1])] +
                   [self.bm.faces.new((ends[0][i], ends[0][(i + 1) % n], ends[1][(i + 1) % n], ends[1][i])) for i in range(n)], slot)

    def tube(self, slot, a, b, r, seg=8, r2=None):
        a, b = at(*a), at(*b)
        d = (b - a).normalized()
        u = d.orthogonal().normalized(); v = d.cross(u)
        rings = []
        for p, rr in ((a, r), (b, r if r2 is None else r2)):
            rings.append([self.bm.verts.new(p + (u * math.cos(t) + v * math.sin(t)) * rr) for t in (2 * math.pi * k / seg for k in range(seg))])
        faces = [self.bm.faces.new((rings[0][k], rings[0][(k + 1) % seg], rings[1][(k + 1) % seg], rings[1][k])) for k in range(seg)]
        faces += [self.bm.faces.new(rings[0][::-1]), self.bm.faces.new(rings[1])]
        self.paint(faces, slot)

    def done(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        bmesh.ops.triangulate(self.bm, faces=[f for f in self.bm.faces if len(f.verts) > 4])
        mesh = bpy.data.meshes.new(self.name); self.bm.to_mesh(mesh); self.bm.free()
        for s in self.slots:
            mesh.materials.append(MATS[s])
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(self.name, mesh))
        print("@@ %-16s %4d tri  %s" % (self.name, sum(len(p.vertices) - 2 for p in mesh.polygons), " ".join(self.slots)))


def outer_frame(p, t=0.05):
    z0, z1 = 0.0, 0.075
    p.box("frame", -W / 2, W / 2, H / 2 - t, H / 2, z0, z1)
    p.box("frame", -W / 2, W / 2, -H / 2, -H / 2 + t, z0, z1)
    for s in (-1, 1):
        x = s * (W / 2 - t / 2)
        p.box("frame", x - t / 2, x + t / 2, -H / 2 + t, H / 2 - t, z0, z1)


def sash(p, x0, x1, y0, y1, t=0.042, z0=0.015, z1=0.06):
    p.box("frame", x0, x1, y1 - t, y1, z0, z1); p.box("frame", x0, x1, y0, y0 + t, z0, z1)
    p.box("frame", x0, x0 + t, y0 + t, y1 - t, z0, z1); p.box("frame", x1 - t, x1, y0 + t, y1 - t, z0, z1)


def windows():
    e, m = 0.05, 0.022
    # Dos hojas; la derecha con su ventanita de ventilar (fortochka).
    p = Part("window_two"); outer_frame(p)
    p.box("frame", -m, m, -H / 2 + e, H / 2 - e, 0.0, 0.085)
    sash(p, -W / 2 + e, -m, -H / 2 + e, H / 2 - e)
    sash(p, m, W / 2 - e, -H / 2 + e, 0.17); sash(p, m, W / 2 - e, 0.185, H / 2 - e)
    p.tube("metal", (-0.05, -0.02, 0.06), (-0.05, -0.12, 0.08), 0.009, 6)
    p.done()
    # Tres luces: una fija ancha y una hoja angosta con fortochka.
    p = Part("window_three"); outer_frame(p); k = 0.17
    p.box("frame", k - m, k + m, -H / 2 + e, H / 2 - e, 0.0, 0.085)
    sash(p, -W / 2 + e, k - m, -H / 2 + e, H / 2 - e)
    sash(p, k + m, W / 2 - e, -H / 2 + e, 0.17); sash(p, k + m, W / 2 - e, 0.185, H / 2 - e)
    p.done()
    # Seis cuadros, de casa vieja.
    p = Part("window_six"); outer_frame(p)
    p.box("frame", -m, m, -H / 2 + e, H / 2 - e, 0.0, 0.085)
    for s in (-1, 1):
        x0, x1 = (m, W / 2 - e) if s > 0 else (-W / 2 + e, -m)
        sash(p, x0, x1, -H / 2 + e, H / 2 - e)
        for y in (-0.16, 0.16):
            p.box("frame", x0 + 0.04, x1 - 0.04, y - 0.013, y + 0.013, 0.022, 0.052)
    p.done()
    # Veranda: cuadros chicos.
    p = Part("window_veranda"); outer_frame(p, 0.045)
    for i in (1, 2, 3):
        x = -W / 2 + W * i / 4
        p.box("frame", x - 0.014, x + 0.014, -H / 2 + 0.04, H / 2 - 0.04, 0.02, 0.056)
    for y in (-H / 6, H / 6):
        p.box("frame", -W / 2 + 0.04, W / 2 - 0.04, y - 0.014, y + 0.014, 0.018, 0.058)
    p.done()


def sills():
    """Vierteaguas de chapa por fuera y repisa por dentro."""
    p = Part("sill_metal"); y = -H / 2
    p.prism("metal", [(-W / 2 - 0.05, y - 0.035), (W / 2 + 0.05, y - 0.035), (W / 2 + 0.05, y + 0.004), (-W / 2 - 0.05, y + 0.004)], FACE - 0.05, FACE + 0.075)
    p.box("white", -W / 2 - 0.05, W / 2 + 0.05, y - 0.03, y + 0.006, -FACE - 0.1, 0.0, 0.006)
    p.done()


def arch_simple():
    p = Part("arch_simple"); a = 0.105; z0, z1 = FACE - 0.01, FACE + 0.032
    for s in (-1, 1):
        x = s * (W / 2 + a / 2 - 0.005)
        p.box("trim", x - a / 2, x + a / 2, -H / 2 - 0.02, H / 2, z0, z1, 0.007)
    p.box("trim", -W / 2 - a - 0.02, W / 2 + a + 0.02, H / 2 - 0.005, H / 2 + 0.125, z0, z1 + 0.008, 0.007)
    p.box("trim", -W / 2 - a - 0.06, W / 2 + a + 0.06, H / 2 + 0.125, H / 2 + 0.16, z0, z1 + 0.055, 0.008)
    p.box("trim", -W / 2 - a - 0.02, W / 2 + a + 0.02, -H / 2 - 0.13, -H / 2 - 0.035, z0, z1, 0.007)
    p.done()


def scallops(x0, x1, y, depth, n):
    """Borde de abajo con ondas talladas, de x0 a x1."""
    out = []
    for i in range(n):
        for k in range(4):
            t = (i + k / 4) / n
            out.append((x0 + (x1 - x0) * t, y - depth * abs(math.sin(math.pi * (k / 4)))))
    return out + [(x1, y)]


def arch_carved():
    p = Part("arch_carved"); a = 0.12; z0, z1 = FACE - 0.01, FACE + 0.03
    for s in (-1, 1):
        x = s * (W / 2 + a / 2 - 0.005)
        p.box("trim", x - a / 2, x + a / 2, -H / 2 - 0.02, H / 2, z0, z1, 0.007)
        for y in (-0.36, 0.0, 0.36):                       # listoncitos y rombos en los lados
            p.box("accent", x - 0.026, x + 0.026, y - 0.026, y + 0.026, z1 - 0.004, z1 + 0.012, 0.0, 45)
        for y in (-0.5, 0.5):
            p.box("trim", x - a / 2 - 0.012, x + a / 2 + 0.012, y - 0.045, y + 0.045, z0, z1 + 0.018, 0.007)
    # Frontón con ondas abajo y remate en punta.
    b = W / 2 + a + 0.05; y0 = H / 2 + 0.02
    top = [(b, y0 + 0.13), (b * 0.45, y0 + 0.19), (0.13, y0 + 0.255), (0, y0 + 0.30), (-0.13, y0 + 0.255), (-b * 0.45, y0 + 0.19), (-b, y0 + 0.13)]
    p.prism("trim", scallops(-b, b, y0, 0.045, 10) + top, z0, z1 + 0.006)
    for i in range(len(top) - 1):                           # cornisa que sigue el frontón
        (xa, ya), (xb, yb) = top[i], top[i + 1]
        ln = math.hypot(xb - xa, yb - ya); ang = math.degrees(math.atan2(ya - yb, xa - xb))
        cx, cy = (xa + xb) / 2, (ya + yb) / 2 + 0.012
        p.box("trim", cx - ln / 2 - 0.012, cx + ln / 2 + 0.012, cy - 0.017, cy + 0.017, z0, z1 + 0.05, 0.0, ang)
    for x, r in ((0, 0.05), (-0.34, 0.032), (0.34, 0.032)):
        p.box("accent", x - r, x + r, y0 + 0.115 - r, y0 + 0.115 + r, z1, z1 + 0.02, 0.0, 45)
    c = W / 2 + a
    p.prism("trim", scallops(-c, c, -H / 2 - 0.12, 0.05, 9) + [(c, -H / 2 - 0.035), (-c, -H / 2 - 0.035)], z0, z1)
    p.done()


def arch_brick():
    """Recercado de ladrillo que sobresale: dientes a los lados y dintel de ladrillos de canto."""
    p = Part("arch_brick"); z0, z1 = FACE - 0.02, FACE + 0.035; rows = 14; r = H / rows
    for s in (-1, 1):
        for k in range(rows):
            w = 0.25 if k % 4 < 2 else 0.125
            x0, x1 = (W / 2, W / 2 + w) if s > 0 else (-W / 2 - w, -W / 2)
            if k % 2 == 0:
                p.box("masonry", x0, x1, -H / 2 + k * r, -H / 2 + (k + 2) * r, z0, z1)
    n = 21; b = W / 2 + 0.25
    for i in range(n):
        x0 = -b + 2 * b * i / n; key = 0.045 if i == n // 2 else 0.0
        p.box("masonry", x0 + 0.004, x0 + 2 * b / n - 0.004, H / 2 - 0.004, H / 2 + 0.25 + key, z0, z1 + (0.012 if i % 2 == 0 else 0.0) + key * 0.4)
    p.box("masonry", -b, b, -H / 2 - 0.11, -H / 2 - 0.035, z0, z1 + 0.02)
    p.done()


def shutter():
    """Hoja derecha abierta contra la pared (la izquierda se gira)."""
    p = Part("shutter"); w, h = 0.57, H + 0.02; x0 = 0.0; z0, z1 = 0.0, 0.034
    p.box("shutter", x0, x0 + w, -h / 2, h / 2, z0, z1 - 0.012)
    s = 0.075
    for y0, y1 in ((h / 2 - s, h / 2), (-h / 2, -h / 2 + s), (-s / 2 + 0.08, s / 2 + 0.08)):
        p.box("shutter", x0 + s, x0 + w - s, y0, y1, z1 - 0.012, z1)
    p.box("shutter", x0, x0 + s, -h / 2, h / 2, z1 - 0.012, z1); p.box("shutter", x0 + w - s, x0 + w, -h / 2, h / 2, z1 - 0.012, z1)
    for y0, y1 in ((-h / 2 + s + 0.03, 0.08 - s / 2 - 0.03), (0.08 + s / 2 + 0.03, h / 2 - s - 0.03)):
        p.box("accent", x0 + s + 0.03, x0 + w - s - 0.03, y0, y1, z1 - 0.014, z1 - 0.002, 0.006)
    for y in (-0.38, 0.38):
        p.box("metal", x0 - 0.02, x0 + 0.2, y - 0.014, y + 0.014, z1, z1 + 0.006)
    p.done()


def doors():
    w, h, t = DW - 0.04, DH - 0.02, 0.025
    p = Part("door_panels")                                # relieve de las dos caras (la hoja la pone el juego)
    for s in (-1, 1):
        def box(slot, x0, x1, y0, y1, d0, d1, bevel=0.0):
            p.box(slot, x0, x1, y0, y1, *(sorted((s * d0, s * d1))), bevel)
        a, d = 0.12, t + 0.013
        for x0, x1 in ((-w / 2, -w / 2 + a), (w / 2 - a, w / 2)):
            box("door", x0, x1, 0, h, t, d)
        for y0, y1 in ((0, 0.17), (0.86, 1.0), (h - a, h)):
            box("door", -w / 2 + a, w / 2 - a, y0, y1, t, d)
        box("door", -0.05, 0.05, 0.17, 0.86, t, d)
        for x0, x1 in ((-w / 2 + a + 0.03, -0.08), (0.08, w / 2 - a - 0.03)):
            box("door", x0, x1, 0.2, 0.83, t, d - 0.003, 0.006)
        box("door", -w / 2 + a + 0.03, w / 2 - a - 0.03, 1.03, h - a - 0.03, t, d - 0.003, 0.006)
        box("metal", w / 2 - 0.085, w / 2 - 0.04, 0.93, 1.1, d, d + 0.006)
        p.tube("metal", (w / 2 - 0.062, 1.05, s * d), (w / 2 - 0.062, 1.05, s * (d + 0.05)), 0.009, 6)
        p.tube("metal", (w / 2 - 0.055, 1.05, s * (d + 0.045)), (w / 2 - 0.17, 1.05, s * (d + 0.045)), 0.009, 6)
    p.done()
    p = Part("door_casing"); a = 0.11
    for s in (-1, 1):                                       # forro del hueco y tapajuntas por las dos caras
        x = s * (DW / 2 - 0.012)
        p.box("trim", x - 0.012, x + 0.012, 0, DH, -FACE, FACE)
    p.box("trim", -DW / 2, DW / 2, DH - 0.02, DH, -FACE, FACE)
    for side in (-1, 1):
        z0, z1 = sorted((side * (FACE - 0.005), side * (FACE + 0.028)))
        for s in (-1, 1):
            x = s * (DW / 2 + a / 2 - 0.01)
            p.box("trim", x - a / 2, x + a / 2, 0, DH, z0, z1, 0.006)
        p.box("trim", -DW / 2 - a - 0.02, DW / 2 + a + 0.02, DH - 0.01, DH + 0.115, z0, z1, 0.006)
    p.done()


def canopy():
    p = Part("canopy"); w, d, y0, y1 = 0.98, 1.0, 2.30, 2.58
    for s in (-1, 1):
        x = s * (w - 0.12)
        p.box("wood", x - 0.03, x + 0.03, 1.72, y1 - 0.04, FACE, FACE + 0.06)
        for a, b in (((x, y1 - 0.06, FACE + 0.02), (x, y0 - 0.03, FACE + d - 0.08)), ((x, 1.78, FACE + 0.03), (x, y0 + 0.0, FACE + d * 0.72))):
            p.tube("wood", a, b, 0.032, 4)
    for z in (0.08, d / 2, d - 0.1):
        y = y1 + (y0 - y1) * z / d - 0.012
        p.box("wood", -w + 0.02, w - 0.02, y - 0.022, y + 0.022, FACE + z - 0.025, FACE + z + 0.025)
    n = 27; pts = []                                        # chapa ondulada
    for i in range(n * 4 + 1):
        x = -w + 2 * w * i / (n * 4); pts.append((x, 0.014 * math.cos(2 * math.pi * i / 4)))
    rows = []
    for z in (0.0, d + 0.06):
        y = y1 + (y0 - y1) * z / d + 0.03
        rows.append([p.bm.verts.new(at(x, y + e, FACE + z)) for x, e in pts])
        rows.append([p.bm.verts.new(at(x, y + e - 0.008, FACE + z)) for x, e in pts])
    faces = []
    for i in range(len(pts) - 1):
        faces.append(p.bm.faces.new((rows[0][i], rows[2][i], rows[2][i + 1], rows[0][i + 1])))
        faces.append(p.bm.faces.new((rows[1][i], rows[1][i + 1], rows[3][i + 1], rows[3][i])))
        faces.append(p.bm.faces.new((rows[2][i], rows[3][i], rows[3][i + 1], rows[2][i + 1])))
    p.paint(faces, "roof")
    p.done()


def chimney():
    p = Part("chimney_cap")
    p.box("brick", -0.30, 0.30, -0.34, -0.26, -0.30, 0.30)
    p.box("brick", -0.285, 0.285, -0.10, -0.02, -0.285, 0.285); p.box("brick", -0.32, 0.32, -0.02, 0.06, -0.32, 0.32)
    p.box("cement", -0.30, 0.30, 0.06, 0.10, -0.30, 0.30, 0.015)
    p.box("dark", -0.14, 0.14, 0.095, 0.104, -0.14, 0.14)
    for x in (-0.2, 0.2):
        for z in (-0.2, 0.2):
            p.tube("metal", (x, 0.09, z), (x, 0.34, z), 0.008, 5)
    q = [p.bm.verts.new(at(x, 0.33, z)) for x, z in ((-0.33, -0.33), (0.33, -0.33), (0.33, 0.33), (-0.33, 0.33))]
    tip = p.bm.verts.new(at(0, 0.5, 0))
    p.paint([p.bm.faces.new((q[i], q[(i + 1) % 4], tip)) for i in range(4)] + [p.bm.faces.new(q)], "metal")
    p.done()


def edges():
    p = Part("fascia"); p.box("trim", -0.5, 0.5, -0.15, 0.012, -0.03, 0.0); p.done()
    p = Part("gutter"); r, seg = 0.062, 7; c = (-0.035, 0.066)
    rings = []
    for x in (-0.5, 0.5):
        outer = [p.bm.verts.new(at(x, c[0] - r * math.sin(math.pi * k / seg), c[1] + r * math.cos(math.pi * k / seg))) for k in range(seg + 1)]
        inner = [p.bm.verts.new(at(x, c[0] - (r - 0.006) * math.sin(math.pi * k / seg), c[1] + (r - 0.006) * math.cos(math.pi * k / seg))) for k in range(seg + 1)]
        rings.append((outer, inner))
    faces = []
    for k in range(seg):
        faces.append(p.bm.faces.new((rings[0][0][k], rings[1][0][k], rings[1][0][k + 1], rings[0][0][k + 1])))
        faces.append(p.bm.faces.new((rings[0][1][k], rings[0][1][k + 1], rings[1][1][k + 1], rings[1][1][k])))
        for (o, i) in rings:
            faces.append(p.bm.faces.new((o[k], o[k + 1], i[k + 1], i[k])))
    for k in (0, seg):
        faces.append(p.bm.faces.new((rings[0][0][k], rings[0][1][k], rings[1][1][k], rings[1][0][k])))
    p.paint(faces, "metal"); p.done()
    for name, r, slot, drop in (("ridge", 0.1, "metal", 0.03), ("ridge_thatch", 0.2, "roof", 0.06)):
        p = Part(name); seg = 8
        rings = [[p.bm.verts.new(at(x, r * math.sin(math.pi * k / seg) * 0.62 - drop, r * math.cos(math.pi * k / seg))) for k in range(seg + 1)] for x in (-0.5, 0.5)]
        p.paint([p.bm.faces.new((rings[0][k], rings[0][k + 1], rings[1][k + 1], rings[1][k])) for k in range(seg)] +
                [p.bm.faces.new(rings[0]), p.bm.faces.new(rings[1])] + [p.bm.faces.new((rings[0][0], rings[0][-1], rings[1][-1], rings[1][0]))], slot)
        p.done()
    # Borde grueso de la paja: cae recto y redondeado por abajo.
    p = Part("eave_thatch"); p.prism_x("roof", [(0.03, -0.12), (0.0, 0.03), (-0.1, 0.075), (-0.24, 0.05), (-0.27, -0.02), (-0.24, -0.3)]); p.done()
    p = Part("pipe"); p.tube("metal", (-0.5, 0, 0), (0.5, 0, 0), 0.045, 8); p.done()


def antenna():
    p = Part("antenna")
    p.tube("metal", (0, -0.6, 0), (0, 1.9, 0), 0.017, 6)
    p.tube("metal", (-0.45, 1.75, 0), (0.55, 1.75, 0), 0.011, 5)
    for k in range(7):
        x = -0.4 + k * 0.15; h = 0.34 - 0.022 * k
        p.tube("metal", (x, 1.75, -h), (x, 1.75, h), 0.006, 4)
    p.tube("metal", (-0.25, 1.3, 0), (0.3, 1.3, 0), 0.011, 5)
    for x in (-0.22, 0.05, 0.27):
        p.tube("metal", (x, 1.3, -0.62), (x, 1.3, 0.62), 0.008, 4)
    p.done()


windows(); sills(); arch_simple(); arch_carved(); arch_brick(); shutter(); doors(); canopy(); chimney(); edges(); antenna()
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_apply=True, export_texcoords=False)
print("@@ salida", os.path.getsize(OUT))
