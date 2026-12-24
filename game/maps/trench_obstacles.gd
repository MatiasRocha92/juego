class_name TrenchObstacles
extends RefCounted

## JUG-179 (D403): lo que una trinchera no puede pasar por debajo: edificios (casa, cobertizo, bodega), caminos
## (que no sean trincheras), árboles (tronco y raíces), muros, sacos, tapiales, pozos y demás cajas de al menos
## MIN_WALL_HEIGHT de alto, vallas y portones. El hueco de la trinchera (su borde de arriba) queda al menos a
## CLEARANCE de cada uno. Lo usan el trazado en la partida (TrenchPlanner) y las trincheras del creador
## (TrenchService.add_author_trenches y RoadNetwork.rebuild_trenches): las tiras que caerían debajo no se cavan.
## Antes una trinchera podía pasar bajo una casa: al caer la casa, sus cimientos quedaban sobre el hueco y los
## escombros flotaban sobre la trinchera.

const CLEARANCE: float = 0.3
const TREE_ROOTS: float = 0.6
const MIN_WALL_HEIGHT: float = 0.5
## Cada cuánto (m) se prueba a lo largo de una tira.
const SAMPLE_STEP: float = 0.25

## Huellas giradas {center: Vector2, half: Vector2, yaw: float} (como MapTerrain.cutouts).
var rects: Array[Dictionary] = []
## Caminos: [{line: PackedVector2Array (curva muestreada), half: float}].
var roads: Array[Dictionary] = []
## JUG-188 (D423): cuadrícula de GRID_CELL m: por casilla, las huellas y los tramos de camino que la tocan.
const GRID_CELL: float = 8.0
var _grid_rects: Dictionary = {}
var _grid_segments: Dictionary = {}
var _grid_ready: bool = false


static func build(map: MapData) -> TrenchObstacles:
	var out := TrenchObstacles.new()
	if map == null:
		return out
	for item in map.objects:
		var definition := MapObjectCatalog.get_definition(item.definition_id)
		if definition == null:
			continue
		var sized := MapObjectBuilder.sized_definition(item, definition)
		var yaw := deg_to_rad(item.yaw_degrees)
		match definition.kind:
			"house", "cellar", "outbuilding":
				out.rects.append({"center": Vector2(item.x, item.z), "half": MapObjectBuilder.footprint_half(item), "yaw": yaw})
			"tree":
				var radius := sized.size.x * 0.5 + TREE_ROOTS
				out.rects.append({"center": Vector2(item.x, item.z), "half": Vector2(radius, radius), "yaw": yaw})
			"fence", "box":
				if definition.kind == "box" and sized.size.y < MIN_WALL_HEIGHT:
					continue
				out.rects.append({"center": Vector2(item.x, item.z), "half": Vector2(sized.size.x, sized.size.z) * 0.5, "yaw": yaw})
			"gate":
				# El objeto está en la bisagra y la hoja sale hacia +x local.
				var along := Vector2(cos(yaw), -sin(yaw)) * sized.size.x * 0.5
				out.rects.append({"center": Vector2(item.x, item.z) + along, "half": Vector2(sized.size.x, sized.size.z) * 0.5, "yaw": yaw})
	for road in map.roads:
		if road.is_trench() or road.points.size() < 2:
			continue
		var half := road.width * 0.5 + (road.shoulder if road.kind == MapData.Road.KIND_ASPHALT else 0.0)
		out.roads.append({"line": RoadPath.sample(road.points, 0.5).positions, "half": half})
	return out


## ¿Queda `p` a menos de `reach` m de algún obstáculo?
func blocks(p: Vector3, reach: float) -> bool:
	return _blocks_in(p, reach, rects, _road_segments(roads, Rect2(), false))


## JUG-188: con listas ya filtradas (solo lo cercano). `segments`: [a, b, half] por tramo de camino.
static func _blocks_in(p: Vector3, reach: float, near_rects: Array[Dictionary], segments: Array) -> bool:
	if not near_rects.is_empty() and MapTerrain.in_cutout(near_rects, p, reach):
		return true
	var flat := Vector2(p.x, p.z)
	for segment: Array in segments:
		if Geometry2D.get_closest_point_to_segment(flat, segment[0], segment[1]).distance_to(flat) < float(segment[2]) + reach:
			return true
	return false


## Tramos de los caminos (todos, o solo los que tocan `area` si `filter`).
static func _road_segments(list: Array[Dictionary], area: Rect2, filter: bool) -> Array:
	var out: Array = []
	for road in list:
		var line: PackedVector2Array = road["line"]
		var half: float = road["half"]
		for i in range(line.size() - 1):
			if filter and not area.grow(half).intersects(Rect2(line[i], Vector2.ZERO).expand(line[i + 1])):
				continue
			out.append([line[i], line[i + 1], half])
	return out


## Tiras de `trench` cuyo hueco caería sobre un obstáculo (o a menos de CLEARANCE).
func blocked_sections(trench: Trench) -> PackedInt32Array:
	var out := PackedInt32Array()
	if rects.is_empty() and roads.is_empty():
		return out
	var reach := trench.half_top() + CLEARANCE
	# JUG-188 (D423): cada muestra mira solo los obstáculos de su casilla (antes, contra todo el mapa: 5,7 s con
	# 400 objetos y trincheras largas en cada edición del creador).
	_ensure_grid()
	for k in trench.section_count():
		var from := k * Trench.SECTION
		var to := minf((k + 1) * Trench.SECTION, trench.length)
		var steps := maxi(1, ceili((to - from) / SAMPLE_STEP))
		for n in steps + 1:
			var p := trench.point_at(lerpf(from, to, float(n) / steps))
			if reach > MAX_REACH:
				if blocks(p, reach):
					out.append(k)
					break
				continue
			var cell := Vector2i(floori(p.x / GRID_CELL), floori(p.z / GRID_CELL))
			if _blocks_in(p, reach, _grid_rects.get(cell, _EMPTY_RECTS), _grid_segments.get(cell, [])):
				out.append(k)
				break
	return out


const _EMPTY_RECTS: Array[Dictionary] = []


## Arma la cuadrícula una vez. Cada obstáculo entra en las casillas que toca su huella más MAX_REACH (lo más que
## mira una trinchera: su medio ancho de arriba más CLEARANCE), así una muestra solo consulta su propia casilla.
const MAX_REACH: float = 2.5


func _ensure_grid() -> void:
	if _grid_ready:
		return
	_grid_ready = true
	for rect in rects:
		var center: Vector2 = rect["center"]
		var radius: float = (rect["half"] as Vector2).length() + MAX_REACH
		for cell in _cells_of(Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)):
			if not _grid_rects.has(cell):
				var list: Array[Dictionary] = []
				_grid_rects[cell] = list
			(_grid_rects[cell] as Array[Dictionary]).append(rect)
	for segment: Array in _road_segments(roads, Rect2(), false):
		var area := Rect2(segment[0], Vector2.ZERO).expand(segment[1]).grow(float(segment[2]) + MAX_REACH)
		for cell in _cells_of(area):
			if not _grid_segments.has(cell):
				_grid_segments[cell] = []
			(_grid_segments[cell] as Array).append(segment)


static func _cells_of(area: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(floori(area.position.x / GRID_CELL), floori(area.end.x / GRID_CELL) + 1):
		for z in range(floori(area.position.y / GRID_CELL), floori(area.end.y / GRID_CELL) + 1):
			out.append(Vector2i(x, z))
	return out


## JUG-188 (D423): casillas de la cuadrícula que toca `trench` (para saber si cambió algo cerca).
func cells_of_trench(trench: Trench) -> Array[Vector2i]:
	var seen := {}
	var out: Array[Vector2i] = []
	var s := 0.0
	while s <= trench.length:
		var p := trench.point_at(s)
		var cell := Vector2i(floori(p.x / GRID_CELL), floori(p.z / GRID_CELL))
		if not seen.has(cell):
			seen[cell] = true
			out.append(cell)
		s += GRID_CELL * 0.5
	return out


## Huella de los obstáculos en esas casillas: si no cambia, las tiras quitadas tampoco.
func signature_of(cells: Array[Vector2i]) -> int:
	_ensure_grid()
	var out := 17
	for cell in cells:
		for rect: Dictionary in _grid_rects.get(cell, _EMPTY_RECTS):
			var center: Vector2 = rect["center"]
			var half: Vector2 = rect["half"]
			out = hash([out, center.x, center.y, half.x, half.y, float(rect["yaw"])])
		for segment: Array in _grid_segments.get(cell, []):
			out = hash([out, segment[0], segment[1], segment[2]])
	return out


## Quita (no se cavan) las tiras de `trench` que caerían sobre un obstáculo. Devuelve cuántas.
func clear_blocked(trench: Trench) -> int:
	var blocked := blocked_sections(trench)
	for k in blocked:
		trench.gone[k] = 1
	if not blocked.is_empty():
		trench.revision += 1
	return blocked.size()
