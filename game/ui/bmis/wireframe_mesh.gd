class_name WireframeMesh
extends RefCounted

## JUG-301 (D586): de una malla saca solo sus aristas (los bordes y donde dos caras forman ángulo) como líneas: el
## dibujo en alambre del HUD. Sirve para cualquier modelo. `edges_of` trabaja con datos sueltos y puede ir en otro hilo.

const MIN_ANGLE_DEG: float = 32.0
## Aristas más cortas que esto no se ven a ese tamaño y ensucian.
const MIN_LENGTH_M: float = 0.045
const WELD_M: float = 0.002


## Aristas (pares de puntos) repartidas en `boxes.size() + 1` grupos: las que caen en cada caja y, al final, el resto.
static func edges_of(surfaces: Array, boxes: Array[AABB]) -> Array[PackedVector3Array]:
	var limit := cos(deg_to_rad(MIN_ANGLE_DEG))
	var ids := {}
	var points := PackedVector3Array()
	# Arista (dos puntos soldados) → normal de la primera cara; las que se dibujan pasan a `keep`.
	var first := {}
	var keep := {}
	var closed := {}
	for surface: Array in surfaces:
		var vertices: PackedVector3Array = surface[0]
		var indices: PackedInt32Array = surface[1]
		var welded := PackedInt32Array()
		welded.resize(vertices.size())
		for i in vertices.size():
			var key := Vector3i((vertices[i] / WELD_M).round())
			var id: int = ids.get(key, -1)
			if id < 0:
				id = points.size()
				ids[key] = id
				points.append(vertices[i])
			welded[i] = id
		@warning_ignore("integer_division")
		for t in indices.size() / 3:
			var a := welded[indices[t * 3]]
			var b := welded[indices[t * 3 + 1]]
			var c := welded[indices[t * 3 + 2]]
			var normal := (points[b] - points[a]).cross(points[c] - points[a])
			if normal.length_squared() < 1e-14:
				continue
			normal = normal.normalized()
			for pair: Vector2i in [Vector2i(mini(a, b), maxi(a, b)), Vector2i(mini(b, c), maxi(b, c)), Vector2i(mini(a, c), maxi(a, c))]:
				if not first.has(pair):
					first[pair] = normal
				else:
					closed[pair] = true
					if (first[pair] as Vector3).dot(normal) < limit:
						keep[pair] = true
	for pair: Vector2i in first:
		if not closed.has(pair):
			keep[pair] = true
	var out: Array[PackedVector3Array] = []
	for i in boxes.size() + 1:
		out.append(PackedVector3Array())
	for pair: Vector2i in keep:
		var from := points[pair.x]
		var to := points[pair.y]
		if from.distance_squared_to(to) < MIN_LENGTH_M * MIN_LENGTH_M:
			continue
		var middle := (from + to) * 0.5
		var group := boxes.size()
		for i in boxes.size():
			if boxes[i].has_point(middle):
				group = i
				break
		out[group].append(from)
		out[group].append(to)
	return out


## Vértices e índices de cada superficie de triángulos (hilo principal: lee la malla).
static func surfaces_of(mesh: Mesh) -> Array:
	var out: Array = []
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			indices = PackedInt32Array(range(vertices.size()))
		out.append([vertices, indices])
	return out


static func lines(points: PackedVector3Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if points.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh


static func box_lines(box: AABB) -> ArrayMesh:
	var points := PackedVector3Array()
	for edge: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 4), Vector2i(1, 3), Vector2i(1, 5), Vector2i(2, 3), Vector2i(2, 6),
			Vector2i(3, 7), Vector2i(4, 5), Vector2i(4, 6), Vector2i(5, 7), Vector2i(6, 7)]:
		points.append(box.get_endpoint(edge.x))
		points.append(box.get_endpoint(edge.y))
	return lines(points)


static func ring_lines(center: Vector3, radius: float, height: float) -> ArrayMesh:
	var points := PackedVector3Array()
	for i in 32:
		var a := center + Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * i / 32.0)
		var b := center + Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * (i + 1) / 32.0)
		for y: float in [-height * 0.5, height * 0.5]:
			points.append(a + Vector3.UP * y)
			points.append(b + Vector3.UP * y)
	return lines(points)
