"""Ropa con pliegues reales (JUG-342): la prenda se simula con más tela que cuerpo y el sobrante se arruga solo."""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


def simulate(ob, open_test, stretch, pin_test, frames=40, inset=.016, bend=5.0, grow=-.03, seed=1):
    """open_test(p): caras que son tapa y se quitan. stretch(p): dónde estaría el punto si la prenda estuviera extendida (más larga que el cuerpo). pin_test(p): puntos cosidos (puños, cintura)."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    body = bpy.data.meshes.new("body_" + ob.name)
    bm.normal_update()
    b2 = bm.copy()
    b2.normal_update()
    for v in b2.verts:
        v.co -= v.normal * inset
    b2.to_mesh(body); b2.free()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if open_test(f.calc_center_median())], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    rng = np.random.default_rng(seed)
    for v in bm.verts:                                       # un empujón mínimo para que no se arrugue en espejo
        v.co += Vector(rng.normal(0, .0004, 3))
    bm.to_mesh(ob.data); bm.free()
    dummy = bpy.data.objects.new("dummy_" + ob.name, body)
    bpy.context.scene.collection.objects.link(dummy)
    c = dummy.modifiers.new("Collision", "COLLISION")
    dummy.collision.thickness_outer, dummy.collision.cloth_friction = .003, 12
    pin = ob.vertex_groups.new(name="pin")
    ob.shape_key_add(name="Basis"); rest = ob.shape_key_add(name="rest"); rest.value = 0
    for v in ob.data.vertices:
        rest.data[v.index].co = stretch(v.co)
        w = pin_test(v.co)
        if w > 0:
            pin.add([v.index], min(1, w), "REPLACE")
    m = ob.modifiers.new("Cloth", "CLOTH")
    s, k = m.settings, m.collision_settings
    s.quality, s.mass, s.air_damping = 8, .30, 2.0
    s.tension_stiffness = s.compression_stiffness = 22
    s.shear_stiffness, s.bending_stiffness = 9, bend
    s.tension_damping = s.compression_damping = s.shear_damping = 14
    s.bending_damping = 1.2
    s.vertex_group_mass, s.pin_stiffness = "pin", 1
    s.rest_shape_key = rest
    s.shrink_min = grow
    s.effector_weights.gravity = .75
    k.collision_quality, k.distance_min = 3, .004
    k.use_self_collision, k.self_distance_min = True, .005
    m.point_cache.frame_start, m.point_cache.frame_end = 1, frames
    sc = bpy.context.scene
    for f in range(1, frames + 1):
        sc.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.shape_key_clear(); ob.modifiers.clear(); ob.data = done
    ob.vertex_groups.clear()
    bpy.data.objects.remove(dummy, do_unlink=True)
    sc.frame_set(1)
    m = ob.modifiers.new("liso", "SMOOTH"); m.factor, m.iterations = .5, 2
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="liso")
    return ob


# ------------------------------------------------------------------ piezas cosidas encima (bolsillos, refuerzos, tapetas)
def steps(length, inner):
    """Divisiones: apretadas en el borde (canto, costura) y sueltas en el medio."""
    e = [0, .0010, .0045, .0056, .0067]
    k = max(2, int(inner))
    mid = [e[-1] + (length - 2 * e[-1]) * i / k for i in range(1, k)]
    return e + mid + [length - x for x in reversed(e)]


def patch(tree, center, out, up, w, h, thick=.0035, puff=0., lean=0., stitch=True, limit=.09):
    """Trozo de tela de w x h apoyado sobre la prenda: copia sus pliegues, tiene canto, costura hundida y algo de relleno."""
    out, up = Vector(out).normalized(), Vector(up)
    up = (up - out * up.dot(out)).normalized()
    side = up.cross(out).normalized()
    us, vs = steps(w, w / .012), steps(h, h / .012)
    verts, faces = [], []
    for j, b in enumerate(vs):
        for i, a in enumerate(us):
            o = Vector(center) + side * (a - w / 2) + up * (b - h / 2)
            hit = tree.ray_cast(o + out * limit, -out, limit * 2.2)
            if hit[0] is None or abs((hit[0] - o).dot(out)) > limit * .62:   # se sale de la prenda: dobla con ella
                hit = tree.find_nearest(o)
            q, n = hit[0], hit[1]
            if n.dot(out) < 0:
                n = -n
            n = (n * .5 + out * .5).normalized()
            edge = min(a, w - a, b, h - b)
            t = -.004 if edge < 1e-6 else thick
            if stitch and .0045 < edge < .0066:
                t = thick * .45
            t += puff * (math.sin(math.pi * a / w) * math.sin(math.pi * b / h)) ** .6 if edge > .006 else 0
            t += lean * (1 - b / h) if edge > .0005 else 0
            verts.append(q + n * t)
    m = len(us)
    for j in range(len(vs) - 1):
        for i in range(m - 1):
            a = j * m + i
            faces.append((a, a + 1, a + m + 1, a + m))
    return Patch((verts, faces))


class Patch(tuple):
    """Parte abierta con el lado visible ya orientado."""


def tree_of(ob):
    return BVHTree.FromPolygons([v.co.copy() for v in ob.data.vertices], [tuple(q.vertices) for q in ob.data.polygons])
