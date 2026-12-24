class_name RoadJoins
extends RefCounted
## JUG-162 (D359): uniones de caminos, como las de un juego de construir ciudades.
## - En T: la punta de un camino cae sobre otro que sigue de largo. El que llega se corta en el borde del
##   que pasa (RoadNetwork._footprint_for) y las dos esquinas se redondean con un arco tangente a los dos
##   bordes (radio FILLET_* según el ancho del que llega). El parche cubre las esquinas, la boca y un poco
##   del que pasa (OVERLAP), con su material.
## - Punta con punta: un disco del medio ancho mayor tapa la cuña de afuera del codo.
## - JUG-163: cruce en X (ninguno termina ahí): el que no manda se corta debajo del otro (como siempre) y
##   las cuatro esquinas se redondean: dos parches, uno de cada lado, como dos T.
## - JUG-163: banquina a lo largo de los bordes sueltos (arcos de las esquinas y la cuña de afuera del
##   codo), con el material de la banquina del que pasa (`build_shoulder`).
## - JUG-163: nada de uniones sobre un tramo de puente (el de abajo pasa por debajo).
## Solo cuentas y mallas; los datos son MapData.roads.

const FILLET_FACTOR: float = 0.5
const FILLET_EXTRA: float = 1.0
const FILLET_MIN: float = 2.0
const FILLET_MAX: float = 6.0
## Lo más que se aleja del cruce el arco (si las calles se cruzan muy en diagonal).
const MAX_TANGENT: float = 8.0
## Cuánto entra el parche en el camino que pasa (tapa el bisel de su borde).
const OVERLAP: float = 0.45
## Distancia de la punta al eje del otro para contar como unida (más su medio ancho).
const JOIN_MARGIN: float = 0.3
const ARC_STEPS: int = 10
const GRID: float = 0.25
## Por encima de la carpeta de los dos caminos (sin parpadeo).
const LIFT: float = 0.006
const KIND_TEE: String = "tee"
const KIND_END: String = "end"
const KIND_CROSS: String = "cross"
## Cubetas para buscar los cruces de dos curvas (m).
const CROSS_BUCKET: float = 8.0
## Banquina de las uniones: un poco más baja que la de los caminos (donde se pisan, gana la del camino).
const SHOULDER_DROP: float = 0.004


class Join:
	extends RefCounted
	var kind: String = KIND_TEE
	## En T: el que pasa (`through`) y el que llega (`joining`, por su punta `end`). Punta con punta: los
	## dos (el que manda primero).
	var through: MapData.Road
	var joining: MapData.Road
	var end: int = 0
	var point := Vector2.ZERO
	var polygon := PackedVector2Array()
	## Tramos del borde que quedan sueltos (los arcos): el borde se gasta y, en la tierra, se deshilacha.
	var free_edges: Array[PackedVector2Array] = []


## Uniones del mapa. `coarse`: Callable(road) -> RoadPath.Samples cada 1 m (la caché de RoadNetwork).
static func find(map: MapData, coarse: Callable) -> Array[Join]:
	var joins: Array[Join] = []
	var ends_seen := {}
	for road in map.roads:
		# JUG-175: las trincheras no se unen con los caminos (TrenchService las une entre ellas).
		if road.points.size() < 2 or road.is_trench():
			continue
		for end in 2:
			var p := road.points[0 if end == 0 else road.points.size() - 1]
			var best: MapData.Road = null
			var best_near := Vector2(INF, 0.0)
			var best_at_end := false
			for other in map.roads:
				if other == road or other.is_trench() or other.points.size() < 2 or not RoadNetwork.bounds_of(other).has_point(p):
					continue
				var samples: RoadPath.Samples = coarse.call(other)
				var near := RoadPath.nearest(samples, p)
				if near.x > other.width * 0.5 + JOIN_MARGIN or near.x >= best_near.x:
					continue
				if bridge_at(other, samples, near.y):
					continue
				best = other
				best_near = near
				best_at_end = near.y < 1.0 or near.y > samples.length() - 1.0
			if best == null:
				continue
			if not best_at_end:
				var join := Join.new()
				join.kind = KIND_TEE
				join.through = best
				join.joining = road
				join.end = end
				join.point = p
				var arrive := _arrival(join, coarse.call(road))
				if arrive != Vector2.ZERO and _tee_polygon(join, coarse.call(best), best_near.y, arrive):
					joins.append(join)
				continue
			# Punta con punta: una vez por par.
			var a := road if RoadNetwork.outranks(road, best) else best
			var b := best if a == road else road
			var key := "%s|%s|%d|%d" % [a.road_id, b.road_id, roundi(p.x * 2.0), roundi(p.y * 2.0)]
			if ends_seen.has(key):
				continue
			ends_seen[key] = true
			var disc := Join.new()
			disc.kind = KIND_END
			disc.through = a
			disc.joining = b
			disc.point = p
			var radius := maxf(a.width, b.width) * 0.5 + 0.05
			var ring := PackedVector2Array()
			for k in 24:
				var angle := TAU * k / 24.0
				ring.append(p + Vector2(cos(angle), sin(angle)) * radius)
			disc.polygon = ring
			# JUG-163: borde suelto: lo del disco que queda fuera de los dos caminos (la cuña de afuera).
			disc.free_edges = _free_arcs(ring, [a, b], coarse)
			joins.append(disc)
	# JUG-163: cruces en X.
	for x in map.roads.size():
		var a := map.roads[x]
		if a.points.size() < 2 or a.is_trench():
			continue
		for y in range(x + 1, map.roads.size()):
			var b := map.roads[y]
			if b.points.size() < 2 or b.is_trench() or not RoadNetwork.bounds_of(a).intersects(RoadNetwork.bounds_of(b)):
				continue
			var through := a if RoadNetwork.outranks(a, b) else b
			var joining := b if through == a else a
			var st: RoadPath.Samples = coarse.call(through)
			var sj: RoadPath.Samples = coarse.call(joining)
			for hit in crossings(through, st, joining, sj):
				if bridge_at(through, st, hit.z) or bridge_at(joining, sj, hit.w):
					continue
				for s: float in [-1.0, 1.0]:
					var probe := _point_at(sj, hit.w + s * (through.width * 0.5 + 2.0))
					var arm := Join.new()
					arm.kind = KIND_CROSS
					arm.through = through
					arm.joining = joining
					arm.point = Vector2(hit.x, hit.y)
					var dir := (probe - arm.point).normalized()
					if dir.length() > 0.5 and _tee_polygon(arm, st, hit.z, dir):
						joins.append(arm)
	return joins


## JUG-163: cruces de las curvas de `a` y `b` lejos de sus puntas (una punta cerca es una T):
## Vector4(x, z, a lo largo de a, a lo largo de b).
static func crossings(a: MapData.Road, sa: RoadPath.Samples, b: MapData.Road, sb: RoadPath.Samples) -> Array[Vector4]:
	var list: Array[Vector4] = []
	var buckets := {}
	for j in range(1, sb.positions.size()):
		var q0 := sb.positions[j - 1]
		var q1 := sb.positions[j]
		for bz in range(floori(minf(q0.y, q1.y) / CROSS_BUCKET), floori(maxf(q0.y, q1.y) / CROSS_BUCKET) + 1):
			for bx in range(floori(minf(q0.x, q1.x) / CROSS_BUCKET), floori(maxf(q0.x, q1.x) / CROSS_BUCKET) + 1):
				var key := Vector2i(bx, bz)
				if not buckets.has(key):
					buckets[key] = PackedInt32Array()
				var bucket: PackedInt32Array = buckets[key]
				bucket.append(j)
				buckets[key] = bucket
	var len_a := sa.length()
	var len_b := sb.length()
	for i in range(1, sa.positions.size()):
		var p0 := sa.positions[i - 1]
		var p1 := sa.positions[i]
		var seen := {}
		for bz in range(floori(minf(p0.y, p1.y) / CROSS_BUCKET), floori(maxf(p0.y, p1.y) / CROSS_BUCKET) + 1):
			for bx in range(floori(minf(p0.x, p1.x) / CROSS_BUCKET), floori(maxf(p0.x, p1.x) / CROSS_BUCKET) + 1):
				var bucket: Variant = buckets.get(Vector2i(bx, bz))
				if bucket == null:
					continue
				for j: int in bucket:
					if seen.has(j):
						continue
					seen[j] = true
					var hit: Variant = Geometry2D.segment_intersects_segment(p0, p1, sb.positions[j - 1], sb.positions[j])
					if hit == null:
						continue
					var at: Vector2 = hit
					var along_a := sa.distances[i - 1] + p0.distance_to(at)
					var along_b := sb.distances[j - 1] + sb.positions[j - 1].distance_to(at)
					var margin_a := b.width * 0.5 + 1.5
					var margin_b := a.width * 0.5 + 1.5
					if along_a < margin_a or along_a > len_a - margin_a or along_b < margin_b or along_b > len_b - margin_b:
						continue
					var repeated := false
					for old in list:
						if Vector2(old.x, old.y).distance_to(at) < 3.0:
							repeated = true
					if not repeated:
						list.append(Vector4(at.x, at.y, along_a, along_b))
	return list


## JUG-163: ¿el punto a `along` m de la curva `samples` de `road` cae en un tramo de puente?
static func bridge_at(road: MapData.Road, samples: RoadPath.Samples, along: float) -> bool:
	if not road.has_bridge():
		return false
	var nodes := RoadBuilder.node_distances(road, samples)
	for k in nodes.size() - 1:
		if along > nodes[k] and along < nodes[k + 1]:
			return road.is_bridge(k)
	return false


## Tramos seguidos del anillo `ring` (cerrado) que quedan fuera de todos los `roads`.
static func _free_arcs(ring: PackedVector2Array, roads: Array, coarse: Callable) -> Array[PackedVector2Array]:
	var free := PackedByteArray()
	free.resize(ring.size())
	var any_inside := false
	for k in ring.size():
		var outside := true
		for road: MapData.Road in roads:
			# Adentro de la calle (no pasado la punta: la carpeta termina en la fila de la punta).
			var samples: RoadPath.Samples = coarse.call(road)
			var near := RoadPath.nearest(samples, ring[k])
			if near.x < road.width * 0.5 + 0.1 and near.y > 0.05 and near.y < samples.length() - 0.05:
				outside = false
				break
		free[k] = 1 if outside else 0
		any_inside = any_inside or not outside
	var arcs: Array[PackedVector2Array] = []
	if not any_inside:
		return arcs
	# Empieza en un punto de adentro: los tramos sueltos no se parten en la vuelta.
	var start := 0
	while free[start] != 0:
		start += 1
	var current := PackedVector2Array()
	for m in ring.size() + 1:
		var k := (start + m) % ring.size()
		if free[k] != 0:
			if current.is_empty():
				current.append(ring[(k - 1 + ring.size()) % ring.size()])
			current.append(ring[k])
		elif not current.is_empty():
			current.append(ring[k])
			arcs.append(current)
			current = PackedVector2Array()
	return arcs


## Hacia dónde se aleja de la T el camino que llega (Vector2.ZERO si es muy corto).
static func _arrival(join: Join, joining: RoadPath.Samples) -> Vector2:
	var reach := minf(join.through.width * 0.5 + 2.0, joining.length())
	var probe := _point_at(joining, reach if join.end == 0 else joining.length() - reach)
	var d_r := (probe - join.point).normalized()
	return d_r if d_r.length() > 0.5 else Vector2.ZERO


## ¿`road` llega en T (por una punta) sobre `other`? (para cortar el que llega en el borde del otro).
static func tees_onto(road: MapData.Road, other: MapData.Road, coarse: Callable) -> bool:
	if road.points.size() < 2 or other.points.size() < 2:
		return false
	var samples: RoadPath.Samples = coarse.call(other)
	for p: Vector2 in [road.points[0], road.points[road.points.size() - 1]]:
		if not RoadNetwork.bounds_of(other).has_point(p):
			continue
		var near := RoadPath.nearest(samples, p)
		if near.x <= other.width * 0.5 + JOIN_MARGIN and near.y >= 1.0 and near.y <= samples.length() - 1.0:
			return true
	return false


## Polígono de una unión en T (esquinas redondeadas y boca) con el que llega yendo hacia `d_r` desde
## `join.point`. false si los caminos van casi paralelos.
static func _tee_polygon(join: Join, through: RoadPath.Samples, along: float, d_r: Vector2) -> bool:
	var n := through.positions.size()
	var f := clampf(along, 0.0, n - 1.0)
	var i := mini(floori(f), n - 2)
	var center := through.positions[i].lerp(through.positions[i + 1], f - i)
	var tq := through.tangents[i].lerp(through.tangents[i + 1], f - i).normalized()
	var nq := Vector2(-tq.y, tq.x)
	if nq.dot(d_r) < 0.0:
		nq = -nq
	if nq.dot(d_r) < 0.25:
		return false
	var s_r := Vector2(-d_r.y, d_r.x)
	var wr := join.joining.width * 0.5
	var wq := join.through.width * 0.5
	var radius := clampf(join.joining.width * FILLET_FACTOR + FILLET_EXTRA, FILLET_MIN, FILLET_MAX)
	var edge_q := center + nq * wq
	var corners: Array = []
	for s: float in [-1.0, 1.0]:
		var a := join.point + s_r * s * wr
		var c: Variant = Geometry2D.line_intersects_line(a, d_r, edge_q, tq)
		if c == null:
			return false
		var corner: Vector2 = c
		var u1 := tq * signf(tq.dot(s_r * s))
		var u2 := d_r
		var theta := acos(clampf(u1.dot(u2), -1.0, 1.0))
		if theta < 0.05 or theta > PI - 0.05:
			return false
		var tangent := radius / tan(theta * 0.5)
		var r := radius
		if tangent > MAX_TANGENT:
			tangent = MAX_TANGENT
			r = tangent * tan(theta * 0.5)
		var t1 := corner + u1 * tangent
		var t2 := corner + u2 * tangent
		var mid := (u1 + u2).normalized()
		var origin := corner + mid * (r / sin(theta * 0.5))
		var a1 := (t1 - origin).angle()
		var a2 := (t2 - origin).angle()
		var delta := wrapf(a2 - a1, -PI, PI)
		var arc := PackedVector2Array()
		for k in ARC_STEPS + 1:
			var angle := a1 + delta * k / ARC_STEPS
			arc.append(origin + Vector2(cos(angle), sin(angle)) * r)
		corners.append(arc)
	var left: PackedVector2Array = corners[0]
	var right: PackedVector2Array = corners[1]
	var polygon := PackedVector2Array()
	polygon.append(left[0] - nq * OVERLAP)
	polygon.append_array(left)
	var back := right.duplicate()
	back.reverse()
	polygon.append_array(back)
	polygon.append(right[0] - nq * OVERLAP)
	join.polygon = polygon
	join.free_edges.clear()
	join.free_edges.append(left)
	join.free_edges.append(right)
	return Geometry2D.triangulate_polygon(polygon).size() >= 3


static func _point_at(samples: RoadPath.Samples, along: float) -> Vector2:
	var n := samples.positions.size()
	var f := clampf(along, 0.0, n - 1.0)
	var i := mini(floori(f), n - 2)
	return samples.positions[i].lerp(samples.positions[i + 1], f - i)


## ¿`p` cae adentro de alguna de las uniones?
static func covers(joins: Array[Join], p: Vector2, margin: float = 0.0) -> bool:
	for join in joins:
		if Geometry2D.is_point_in_polygon(p, join.polygon):
			return true
		if margin > 0.0:
			for k in join.polygon.size():
				var a := join.polygon[k]
				var b := join.polygon[(k + 1) % join.polygon.size()]
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < margin:
					return true
	return false


## Malla del parche (rejilla de GRID m recortada al polígono, sobre el terreno). `thickness`: la carpeta
## del camino que manda; `holes`: huecos de explosión (x, z, radio) donde no hay parche. Devuelve
## [ArrayMesh o null, caras para la colisión].
static func build_mesh(map: MapData, join: Join, thickness: float, width_m: float, holes: Array[Vector3]) -> Array:
	var polygon := join.polygon
	var low := polygon[0]
	var high := polygon[0]
	for q in polygon:
		low = Vector2(minf(low.x, q.x), minf(low.y, q.y))
		high = Vector2(maxf(high.x, q.x), maxf(high.y, q.y))
	var cols := ceili((high.x - low.x) / GRID) + 1
	var rows := ceili((high.y - low.y) / GRID) + 1
	var inside := PackedByteArray()
	inside.resize(cols * rows)
	var flat := PackedVector2Array()
	flat.resize(cols * rows)
	for r in rows:
		for c in cols:
			var q := low + Vector2(c, r) * GRID
			flat[r * cols + c] = q
			inside[r * cols + c] = 1 if Geometry2D.is_point_in_polygon(q, polygon) else 0
	# Los de afuera de una celda usada se pasan al borde del polígono (borde liso, sin escalones).
	var moved := {}
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var tangents := PackedFloat32Array()
	var faces := PackedVector3Array()
	for r in rows - 1:
		for c in cols - 1:
			var ids := [r * cols + c, r * cols + c + 1, (r + 1) * cols + c + 1, (r + 1) * cols + c]
			var count := 0
			for id: int in ids:
				count += inside[id]
			if count == 0:
				continue
			var corners: Array[Vector2] = []
			for id: int in ids:
				if inside[id] == 1:
					corners.append(flat[id])
				else:
					if not moved.has(id):
						moved[id] = _closest_on(polygon, flat[id])
					corners.append(moved[id])
			var center := (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
			var in_hole := false
			for hole in holes:
				if center.distance_to(Vector2(hole.x, hole.y)) < hole.z:
					in_hole = true
					break
			if in_hole:
				continue
			var points: Array[Vector3] = []
			for q in corners:
				points.append(Vector3(q.x, map.height_at(Vector3(q.x, 0, q.y)) + thickness + LIFT, q.y))
			for tri: Array in [[0, 2, 1], [0, 3, 2]]:
				var a: Vector3 = points[tri[0]]
				var b: Vector3 = points[tri[1]]
				var cc: Vector3 = points[tri[2]]
				var normal := (b - a).cross(cc - a)
				if normal.length() < 0.000001:
					continue
				normal = normal.normalized()
				if normal.y < 0.0:
					var swap := b
					b = cc
					cc = swap
					normal = -normal
				# Godot toma como frente el sentido horario visto desde afuera: a, c, b.
				for v: Vector3 in [a, cc, b]:
					verts.append(v)
					normals.append(normal)
					var edge := _distance_to_free(join, Vector2(v.x, v.z))
					colors.append(Color(1.0, 0.0, clampf(edge / maxf(width_m, 0.5), 0.0, 0.5), 1.0))
					uvs.append(Vector2(v.x, v.z))
					# El mapa de normales del shader necesita la tangente (+x del mundo, como la U).
					var tangent := (Vector3.RIGHT - normal * normal.x).normalized()
					tangents.append_array([tangent.x, tangent.y, tangent.z, 1.0])
					faces.append(v)
	if verts.is_empty():
		return [null, faces]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return [mesh, faces]


static func _closest_on(polygon: PackedVector2Array, p: Vector2) -> Vector2:
	var best := p
	var best_d := INF
	for k in polygon.size():
		var q := Geometry2D.get_closest_point_to_segment(p, polygon[k], polygon[(k + 1) % polygon.size()])
		var d := q.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = q
	return best


static func _distance_to_free(join: Join, p: Vector2) -> float:
	var best := INF
	for edge in join.free_edges:
		for k in range(1, edge.size()):
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, edge[k - 1], edge[k])))
	return best



## JUG-163: banquina a lo largo de los bordes sueltos de `join`, de `width` m (como RoadBuilder._shoulder:
## COLOR.b de 0 en el borde a 1 afuera; UV en metros). null si no tiene bordes sueltos.
static func build_shoulder(map: MapData, join: Join, width: float) -> ArrayMesh:
	if join.free_edges.is_empty() or width <= 0.05:
		return null
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var columns := RoadBuilder.SHOULDER_COLUMNS
	var cols := columns.size()
	for edge in join.free_edges:
		if edge.size() < 2:
			continue
		var base := verts.size()
		var along := 0.0
		for k in edge.size():
			var tangent := (edge[mini(k + 1, edge.size() - 1)] - edge[maxi(k - 1, 0)]).normalized()
			var out := Vector2(-tangent.y, tangent.x)
			if Geometry2D.is_point_in_polygon(edge[k] + out * 0.2, join.polygon):
				out = -out
			if k > 0:
				along += edge[k].distance_to(edge[k - 1])
			for c in cols:
				var t := columns[c]
				var q := edge[k] + out * (width * t - RoadBuilder.SHOULDER_UNDER)
				verts.append(Vector3(q.x, map.height_at(Vector3(q.x, 0.0, q.y)) + RoadBuilder.SHOULDER_LIFT - SHOULDER_DROP, q.y))
				normals.append(Vector3.UP)
				colors.append(Color(1.0, 0.0, t, 1.0))
				uvs.append(Vector2(width * t, along))
		for k in edge.size() - 1:
			for c in cols - 1:
				var i0 := base + k * cols + c
				var i1 := i0 + cols
				# Frente: sentido horario visto desde arriba.
				var clockwise := (verts[i1] - verts[i0]).cross(verts[i0 + 1] - verts[i0]).y < 0.0
				if clockwise:
					indices.append_array([i0, i1, i0 + 1, i0 + 1, i1, i1 + 1])
				else:
					indices.append_array([i0, i0 + 1, i1, i0 + 1, i1 + 1, i1])
	if indices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
