class_name CellarStructure
extends RefCounted

## JUG-309 (D623): grafo de destrucción de una bodega (el de las casas, StructureBuilder, no sabe de cuellos ni de bóvedas):
## paredes de la bóveda, la losa que la tapa, y encima la entrada (frente con su remate y sus hombros, paredes del cuello
## y su techo). Marco de la casa, con el suelo de la bóveda en y = 0.
## La losa sobre las paredes y el rellano de la puerta (`stays`) quedan cuando se derrumba lo demás.

const T: float = HouseGenerator.WALL_THICKNESS
const LEVEL: float = HouseGenerator.FLOOR_HEIGHT
const ROOF_PIECE: float = 1.2


static func graph_of(layout: HouseGenerator.HouseLayout) -> StructureGraph:
	var graph := StructureGraph.new()
	var spec := layout.cellar
	var walls: Array[Dictionary] = []
	for wall in layout.walls:
		walls.append_array(StructureBuilder._wall_pieces(wall, layout))
	StructureBuilder._trim_overlaps(walls)
	for piece in walls:
		var box: AABB = piece["box"]
		if box.size.x > 0.05 and box.size.y > 0.05 and box.size.z > 0.05:
			graph.add_element(piece["name"], piece["kind"], piece["level"], box, piece["material"])
	_add_slab(graph, layout)
	var sides := _add_neck_walls(graph, spec)
	_add_front(graph, spec)
	graph.connect_touching()
	_add_neck_roof(graph, layout, sides)
	graph.strict_support = true
	graph.calibrate()
	return graph


## Si la losa con el centro en `center` (x, z) queda en pie tras el derrumbe.
static func stays(layout: HouseGenerator.HouseLayout, center: Vector2) -> bool:
	var inner := layout.cellar.half - Vector2.ONE * T
	if absf(center.x) > inner.x or absf(center.y) > inner.y:
		return true
	return center.x < layout.stairs[0].x1 and center.y < layout.stairs[0].top_z


static func _add_slab(graph: StructureGraph, layout: HouseGenerator.HouseLayout) -> void:
	var half := layout.cellar.half
	var hole := layout.stairs[0].hole()
	var thick := HouseGenerator.SLAB_THICKNESS
	var xs := StructureBuilder._cuts(-half.x, half.x, [-half.x + T, half.x - T, hole.end.x])
	var zs := StructureBuilder._cuts(-half.y, half.y, [-half.y + T, half.y - T, hole.position.y, hole.end.y])
	for iz in zs.size() - 1:
		for ix in xs.size() - 1:
			var cell := Rect2(xs[ix], zs[iz], xs[ix + 1] - xs[ix], zs[iz + 1] - zs[iz])
			if hole.grow(-0.01).has_point(cell.get_center()):
				continue
			graph.add_element("Slab1_%d_%d" % [ix, iz], StructureGraph.Kind.SLAB, 1, AABB(Vector3(cell.position.x, LEVEL - thick, cell.position.y),
				Vector3(cell.size.x, thick, cell.size.y)), StructureBuilder.SLAB)


## Paredes del cuello: el tramo llano y dos paños que bajan con el techo. Devuelve los de cada lado.
static func _add_neck_walls(graph: StructureGraph, spec: CellarSpec) -> Array[PackedInt32Array]:
	var sides: Array[PackedInt32Array] = []
	var from := spec.behind_front()
	for side in 2:
		var x := spec.neck.position.x if side == 0 else spec.neck.end.x - T
		var list := PackedInt32Array()
		list.append(graph.add_element("NeckFlat%d" % side, StructureGraph.Kind.WALL, 1, AABB(Vector3(x, LEVEL, from),
			Vector3(T, spec.ceiling, spec.bend_z - from)), StructureBuilder.BRICK))
		for k in 2:
			var z0 := lerpf(spec.bend_z, spec.end_z, k * 0.5)
			var z1 := lerpf(spec.bend_z, spec.end_z, (k + 1) * 0.5)
			var high := spec.roof_under(z0)
			var polygon := PackedVector2Array([Vector2(z0, LEVEL), Vector2(z1, LEVEL), Vector2(z1, LEVEL + spec.roof_under(z1)), Vector2(z0, LEVEL + high)])
			list.append(graph.add_element("NeckSlope%d_%d" % [side, k], StructureGraph.Kind.WALL, 1, AABB(Vector3(x, LEVEL, z0),
				Vector3(T, high, z1 - z0)), StructureBuilder.BRICK, Transform3D.IDENTITY, polygon))
		sides.append(list)
	return sides


static func _add_front(graph: StructureGraph, spec: CellarSpec) -> void:
	var z := spec.neck.position.y
	var top := spec.top_line()
	if not top.is_empty():
		var polygon := PackedVector2Array([Vector2(top[0].x, LEVEL + spec.ceiling), Vector2(top[-1].x, LEVEL + spec.ceiling)])
		var high := 0.0
		for k in range(top.size() - 1, -1, -1):
			polygon.append(Vector2(top[k].x, LEVEL + top[k].y))
			high = maxf(high, top[k].y)
		graph.add_element("FrontTop", StructureGraph.Kind.WALL, 1, AABB(Vector3(top[0].x, LEVEL + spec.ceiling, z),
			Vector3(top[-1].x - top[0].x, high - spec.ceiling, T)), StructureBuilder.BRICK, Transform3D.IDENTITY, polygon)
	if not spec.front:
		return
	var long := spec.shoulder_length()
	for side in 2:
		var sign := -1.0 if side == 0 else 1.0
		var edge := spec.neck.position.x if side == 0 else spec.neck.end.x
		for k in 2:
			var a := long * k * 0.5
			var b := long * (k + 1) * 0.5
			var x0 := minf(edge + sign * a, edge + sign * b)
			var high := spec.shoulder(a)
			var low := spec.shoulder(b)
			var polygon := PackedVector2Array([Vector2(x0, LEVEL), Vector2(x0 + b - a, LEVEL), Vector2(x0 + b - a, LEVEL + (low if sign > 0.0 else high)),
				Vector2(x0, LEVEL + (high if sign > 0.0 else low))])
			var i := graph.add_element("Shoulder%d_%d" % [side, k], StructureGraph.Kind.WALL, 1, AABB(Vector3(x0, LEVEL, z), Vector3(b - a, high, T)),
				StructureBuilder.BRICK, Transform3D.IDENTITY, polygon)
			# El de afuera apoya en la tierra.
			if side == 0:
				graph.grounded[i] = 1


static func _add_neck_roof(graph: StructureGraph, layout: HouseGenerator.HouseLayout, sides: Array[PackedInt32Array]) -> void:
	var spec := layout.cellar
	var material := StructureBuilder.SLAB if spec.front or layout.roof_surface == "render" else StructureBuilder.ROOF
	var side := 0.0 if spec.front else 0.1
	var x0 := spec.neck.position.x - side
	var width := spec.neck.size.x + side * 2.0
	var thick := CellarSpec.ROOF_THICKNESS
	var start := spec.roof_start()
	var flat := graph.add_element("NeckRoof_0", StructureGraph.Kind.ROOF, 1, AABB(Vector3(x0, LEVEL + spec.ceiling, start),
		Vector3(width, thick, spec.bend_z - start)), material)
	for list in sides:
		graph.join(flat, list[0], 1, T * (spec.bend_z - spec.behind_front()))
	# Lo que sobresale por delante apoya en la pared del frente.
	for i in graph.element_count():
		if graph.names[i].begins_with("L1S") and start < spec.behind_front() - 0.01:
			graph.join(flat, i, 1, T * graph.boxes[i].size.x)
	var slope := spec.slope()
	var cosine := 1.0 / sqrt(1.0 + slope * slope)
	var along := Vector3(0.0, -slope * cosine, cosine)
	var frame := Transform3D(Basis(Vector3.RIGHT, along.cross(Vector3.RIGHT), along), Vector3(x0, LEVEL + spec.ceiling, spec.bend_z))
	var length := (spec.roof_end() - spec.bend_z) / cosine
	var count := ceili(length / ROOF_PIECE)
	var before := flat
	for k in count:
		var piece := AABB(Vector3(0.0, 0.0, length * k / count), Vector3(width, thick * cosine, length / count))
		var i := graph.add_element("NeckRoof_%d" % (k + 1), StructureGraph.Kind.ROOF, 1, piece, material, frame)
		var z0 := spec.bend_z + piece.position.z * cosine
		var z1 := spec.bend_z + piece.end.z * cosine
		graph.join(i, before, 2, width * thick)
		for list in sides:
			for w in list.slice(1):
				var wall := graph.boxes[w]
				graph.join(i, w, 1, T * (minf(z1, wall.end.z) - maxf(z0, wall.position.z)))
		before = i
