class_name VehicleNavigation
extends RefCounted

## JUG-217: navegación propia de los vehículos (la de los soldados tiene radio 0,5 m y deja pasar por
## puertas y entre muebles). Rejilla de celdas de CELL_SIZE m sobre `bounds`, evaluada al pedirla
## (perezosa): una celda es transitable si el centro del vehículo puede estar ahí con `clearance` m de
## lugar alrededor:
## - pendiente: el terreno (`ground_height`, sin casas ni techos) no sube ni baja más de MAX_SLOPE_DEG
##   entre el centro y un anillo de 16 puntos a `clearance` y `clearance` / 2;
## - obstáculos: un cilindro de radio `clearance` entre BELLY_CLEARANCE y BODY_HEIGHT m sobre el suelo más
##   alto del anillo no toca nada de OBSTACLE_MASK (casas, muros, árboles, bloques, escombros grandes).
##   Lo bajo (escalón de 0,3 m, zanjas chicas, baches) no lo bloquea: el vehículo lo pasa.
## `find_path` hace A* (8 vecinos, sin cortar esquinas) desde la celda libre más cercana al vehículo
## hasta la más cercana al destino, alisa la ruta (tramos rectos mientras no toquen celdas bloqueadas) y
## aparta cada esquina CORNER_PUSH m hacia afuera (el vehículo corta un poco las curvas).
## Invalidar: quien cambia la geometría (destrucción, cráteres, trincheras, obstáculos del laboratorio)
## llama a `invalidate_area(caja)`: las celdas de la caja se vuelven a evaluar, sube `revision` y los
## conductores cuya ruta pasa por la caja la recalculan (AGENTS: geometría táctica modificada invalida
## la navegación). Bloqueos temporales (`add_temporary_block`): un conductor que se trabó marca el lugar
## para rodearlo al reintentar. `vehicles`: los vehículos que comparten esta navegación (para cederse
## el paso). Las consultas al espacio físico se hacen en el paso de física (los conductores planifican
## ahí, de a uno por paso: `claim_plan`).

## JUG-280: una celda donde solo estorban árboles que el vehículo puede voltear (`pushable`) es BRUSH: se pasa, pero cuesta
## BRUSH_COST veces más (rodea el monte si el rodeo es corto).

signal changed(area: AABB)

const CELL_SIZE: float = 1.0
## Radio libre alrededor del centro del vehículo (m): media anchura del Bradley (1,8) más 1 m.
const DEFAULT_CLEARANCE: float = 2.8
const MAX_SLOPE_DEG: float = 25.0
## Lo que el casco deja pasar por debajo (m) y hasta dónde llega arriba (m).
const BELLY_CLEARANCE: float = 0.45
const BODY_HEIGHT: float = 3.0
## Mundo (1) y obstáculos (7): lo mismo que pisan las ruedas. No los soldados ni otros vehículos.
const OBSTACLE_MASK: int = TrackedVehicle.GROUND_MASK
const MAX_EXPANSIONS: int = 60000
## Peso de la heurística (≥ 1: algo más directo, muchas menos celdas abiertas).
const HEURISTIC_WEIGHT: float = 1.15
## Buscar lugar libre: alrededor del destino y del vehículo (m).
const SNAP_GOAL_RADIUS: float = 12.0
const SNAP_START_RADIUS: float = 8.0
## Paso con el que se revisa un tramo recto al alisar (m).
const SEGMENT_STEP: float = 0.5
## Cuánto se aparta cada esquina de la ruta hacia afuera (m).
const CORNER_PUSH: float = 1.5
## Esquinas de más de esto (grados) se apartan hasta que el vehículo pueda girar en el lugar sin tocar
## nada (radio `pivot_radius`: media diagonal del casco más margen).
const SHARP_CORNER_DEG: float = 45.0
const PIVOT_MARGIN: float = 1.1
## Cambios recientes que se recuerdan (para ver si tocan una ruta).
const CHANGE_HISTORY: int = 32

enum Cell { UNKNOWN, FREE, BLOCKED, BRUSH }

const BRUSH_COST: float = 2.5
const MAX_HITS: int = 24

const DX: PackedInt32Array = [1, -1, 0, 0, 1, 1, -1, -1]
const DZ: PackedInt32Array = [0, 0, 1, -1, 1, -1, 1, -1]
const STEP_COST: PackedFloat32Array = [1.0, 1.0, 1.0, 1.0, 1.4142135, 1.4142135, 1.4142135, 1.4142135]

var world: World3D
var bounds := Rect2()
var clearance: float = DEFAULT_CLEARANCE
## Radio que barre el casco al girar en el lugar (m): `clearance` + PIVOT_MARGIN.
var pivot_radius: float = DEFAULT_CLEARANCE + PIVOT_MARGIN
## Altura del terreno sin edificios (x, z) -> y. Sin ella se usa un rayo hacia abajo (ve los techos).
var ground_height: Callable
## (cuerpo) -> bool: si el vehículo lo voltea o aplasta al pasar.
var pushable: Callable
## Sube con cada cambio de geometría.
var revision: int = 0
## Vehículos que usan esta navegación (se ceden el paso entre ellos).
var vehicles: Array[TrackedVehicle] = []
## Medidas: celdas evaluadas en total, celdas abiertas y tiempo de la última búsqueda (µs).
var cells_sampled: int = 0
var last_expanded: int = 0
var last_plan_usec: int = 0
var plans: int = 0
## Por qué falló la última búsqueda ("" si no falló).
var last_failure: String = ""

var _width: int = 0
var _depth: int = 0
var _cells := PackedByteArray()
var _g := PackedFloat32Array()
var _parent := PackedInt32Array()
var _seen := PackedInt32Array()
var _closed := PackedInt32Array()
var _stamp: int = 0
## Bloqueos temporales: {center: Vector3, radius: float, until: int (cuadro de física)}.
var _blocks: Array[Dictionary] = []
## Bloqueos de la búsqueda en curso (x, z, radio, 0).
var _avoid: Array[Vector4] = []
var _changes: Array[Array] = []
var _shape := CylinderShape3D.new()
var _pivot_shape := CylinderShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _slope_tan: float = 0.0
var _ring := PackedVector2Array()
var _plan_frame: int = -1


## `area`: rectángulo del mapa en el plano (x, z). `height`: (x: float, z: float) -> float.
func setup(world_3d: World3D, area: Rect2, height: Callable = Callable(), radius: float = DEFAULT_CLEARANCE) -> void:
	world = world_3d
	bounds = area
	ground_height = height
	clearance = radius
	_width = maxi(1, ceili(area.size.x / CELL_SIZE))
	_depth = maxi(1, ceili(area.size.y / CELL_SIZE))
	var total := _width * _depth
	_cells = PackedByteArray()
	_cells.resize(total)
	_g.resize(total)
	_parent.resize(total)
	_seen.resize(total)
	_seen.fill(0)
	_closed.resize(total)
	_closed.fill(0)
	_slope_tan = tan(deg_to_rad(MAX_SLOPE_DEG))
	_shape.radius = clearance
	pivot_radius = clearance + PIVOT_MARGIN
	_pivot_shape.radius = pivot_radius
	_pivot_shape.height = BODY_HEIGHT - BELLY_CLEARANCE
	_shape.height = BODY_HEIGHT - BELLY_CLEARANCE
	_query.shape = _shape
	_query.collision_mask = OBSTACLE_MASK
	_ring = PackedVector2Array()
	for k in 8:
		var angle := TAU * k / 8.0
		_ring.append(Vector2(cos(angle), sin(angle)) * clearance)
		_ring.append(Vector2(cos(angle + TAU / 16.0), sin(angle + TAU / 16.0)) * clearance * 0.5)


# --- Cambios de geometría -----------------------------------------------------------------------

## La geometría cambió dentro de `area`: sus celdas (más el radio libre) se vuelven a evaluar.
func invalidate_area(area: AABB) -> void:
	var grown := area.grow(clearance + CELL_SIZE)
	var from := _cell_coords(Vector2(grown.position.x, grown.position.z))
	var to := _cell_coords(Vector2(grown.end.x, grown.end.z))
	for iz in range(maxi(from.y, 0), mini(to.y, _depth - 1) + 1):
		for ix in range(maxi(from.x, 0), mini(to.x, _width - 1) + 1):
			_cells[iz * _width + ix] = Cell.UNKNOWN
	_note_change(grown)


## Todo puede haber cambiado (por ejemplo, un mapa recargado).
func invalidate_all() -> void:
	_cells.fill(Cell.UNKNOWN)
	_note_change(AABB(Vector3(bounds.position.x, -1000.0, bounds.position.y), Vector3(bounds.size.x, 2000.0, bounds.size.y)))


## Cajas que cambiaron después de la revisión `since` (una caja infinita si ya no se recuerda).
func changes_since(since: int) -> Array[AABB]:
	var areas: Array[AABB] = []
	if revision - since > _changes.size():
		areas.append(AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6)))
		return areas
	for change in _changes:
		if int(change[0]) > since:
			areas.append(change[1])
	return areas


## Un lugar que hay que rodear por un rato: el centro del vehículo no pasa a menos de `radius` m de
## `center` durante `seconds` s (un conductor que se trabó ahí).
func add_temporary_block(center: Vector3, radius: float, seconds: float) -> void:
	_blocks.append({"center": center, "radius": radius,
		"until": Engine.get_physics_frames() + int(seconds * Engine.physics_ticks_per_second)})
	_note_change(AABB(center - Vector3(radius, 2.0, radius), Vector3(radius, 2.0, radius) * 2.0))


func temporary_block_count() -> int:
	_expire_blocks()
	return _blocks.size()


## Un solo plan por paso de física entre todos los conductores (reparte el costo).
func claim_plan() -> bool:
	var frame := Engine.get_physics_frames()
	if frame == _plan_frame:
		return false
	_plan_frame = frame
	return true


# --- Consultas ------------------------------------------------------------------------------

## Ruta de `from` a `to` (sin `from`; el último punto es el destino o el lugar libre más cercano a
## él). Vacía si no hay camino: el motivo queda en `last_failure`. `avoid`: (x, z, radio, 0) que el
## centro del vehículo no debe pisar en esta búsqueda (otros vehículos detenidos).
func find_path(from: Vector3, to: Vector3, avoid: Array[Vector4] = []) -> PackedVector3Array:
	var started := Time.get_ticks_usec()
	plans += 1
	last_failure = ""
	last_expanded = 0
	_avoid = avoid
	_expire_blocks()
	var result := PackedVector3Array()
	if not _contains(Vector2(to.x, to.z)):
		last_failure = "el destino está fuera del mapa"
	else:
		var start_cell := _nearest_free_cell(_cell_coords(Vector2(from.x, from.z)), SNAP_START_RADIUS)
		var goal_cell := _nearest_free_cell(_cell_coords(Vector2(to.x, to.z)), SNAP_GOAL_RADIUS)
		if start_cell < 0:
			last_failure = "no hay lugar libre alrededor del vehículo"
		elif goal_cell < 0:
			last_failure = "no hay lugar para el vehículo cerca del destino"
		else:
			var cells := _astar(start_cell, goal_cell)
			if cells.is_empty():
				if last_failure.is_empty():
					last_failure = "no hay camino hasta el destino"
			else:
				var goal := to if _cell_index(_cell_coords(Vector2(to.x, to.z))) == goal_cell else _cell_point(goal_cell)
				result = _smooth(from, cells, goal, start_cell != _cell_index(_cell_coords(Vector2(from.x, from.z))))
	_avoid = []
	last_plan_usec = Time.get_ticks_usec() - started
	return result


## Lugar libre más cercano a `point` a no más de `radius` m (Vector3.INF si no hay).
func nearest_free(point: Vector3, radius: float = SNAP_GOAL_RADIUS) -> Vector3:
	_expire_blocks()
	# Primero, un lugar sin árboles.
	var cell := _nearest_free_cell(_cell_coords(Vector2(point.x, point.z)), radius, false)
	if cell < 0:
		cell = _nearest_free_cell(_cell_coords(Vector2(point.x, point.z)), radius)
	if cell < 0:
		return Vector3.INF
	if cell == _cell_index(_cell_coords(Vector2(point.x, point.z))):
		return point
	return _cell_point(cell)


## El centro del vehículo puede estar en `point`.
func is_free(point: Vector3) -> bool:
	_expire_blocks()
	var coords := _cell_coords(Vector2(point.x, point.z))
	return _in_grid(coords) and _passable(coords.x, coords.y)


## El tramo recto de `a` a `b` no pasa por celdas bloqueadas.
func segment_free(a: Vector3, b: Vector3) -> bool:
	_expire_blocks()
	return _segment_free(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2.INF, 0.0)


func height_at(x: float, z: float) -> float:
	if ground_height.is_valid():
		return ground_height.call(x, z)
	if world == null:
		return 0.0
	_ray.from = Vector3(x, 500.0, z)
	_ray.to = Vector3(x, -500.0, z)
	_ray.collision_mask = OBSTACLE_MASK
	var hit := world.direct_space_state.intersect_ray(_ray)
	return NAN if hit.is_empty() else (hit["position"] as Vector3).y


# --- Rejilla ----------------------------------------------------------------------------------

func _cell_coords(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x - bounds.position.x) / CELL_SIZE), floori((point.y - bounds.position.y) / CELL_SIZE))


func _cell_index(coords: Vector2i) -> int:
	return coords.y * _width + coords.x if _in_grid(coords) else -1


func _in_grid(coords: Vector2i) -> bool:
	return coords.x >= 0 and coords.y >= 0 and coords.x < _width and coords.y < _depth


func _contains(point: Vector2) -> bool:
	return _in_grid(_cell_coords(point))


func _cell_center(ix: int, iz: int) -> Vector2:
	return Vector2(bounds.position.x + (ix + 0.5) * CELL_SIZE, bounds.position.y + (iz + 0.5) * CELL_SIZE)


func _cell_point(index: int) -> Vector3:
	var center := _cell_center(index % _width, index / _width)
	return Vector3(center.x, height_at(center.x, center.y), center.y)


func _passable(ix: int, iz: int) -> bool:
	var index := iz * _width + ix
	var state := _cells[index]
	if state == Cell.UNKNOWN:
		state = _sample(ix, iz)
		_cells[index] = state
	if state == Cell.BLOCKED:
		return false
	if _blocks.is_empty() and _avoid.is_empty():
		return true
	var center := _cell_center(ix, iz)
	for block in _blocks:
		var c: Vector3 = block["center"]
		if center.distance_squared_to(Vector2(c.x, c.z)) < pow(float(block["radius"]), 2.0):
			return false
	for disk in _avoid:
		if center.distance_squared_to(Vector2(disk.x, disk.y)) < disk.z * disk.z:
			return false
	return true


## Evalúa la celda: pendiente del terreno y obstáculos dentro del radio libre.
func _sample(ix: int, iz: int) -> int:
	cells_sampled += 1
	var center := _cell_center(ix, iz)
	var hc := height_at(center.x, center.y)
	if is_nan(hc):
		return Cell.BLOCKED
	var top := hc
	for offset in _ring:
		var h := height_at(center.x + offset.x, center.y + offset.y)
		if is_nan(h) or absf(h - hc) > _slope_tan * offset.length():
			return Cell.BLOCKED
		top = maxf(top, h)
	if world == null:
		return Cell.FREE
	_query.transform = Transform3D(Basis.IDENTITY, Vector3(center.x, top + BELLY_CLEARANCE + _shape.height * 0.5, center.y))
	return _state_of_query()


func _state_of_query() -> int:
	var can_push := pushable.is_valid()
	var hits := world.direct_space_state.intersect_shape(_query, MAX_HITS if can_push else 1)
	if hits.is_empty():
		return Cell.FREE
	if not can_push or hits.size() >= MAX_HITS:
		return Cell.BLOCKED
	for hit in hits:
		if not pushable.call(hit["collider"]):
			return Cell.BLOCKED
	return Cell.BRUSH


## En `point` el vehículo puede girar en el lugar: nada en un círculo de `pivot_radius` (sin contar lo
## bajo que pasa por debajo del casco).
func _pivot_clear(point: Vector2) -> bool:
	if world == null:
		return true
	var top := height_at(point.x, point.y)
	for offset in _ring:
		top = maxf(top, height_at(point.x + offset.x, point.y + offset.y))
	_query.shape = _pivot_shape
	_query.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, top + BELLY_CLEARANCE + _pivot_shape.height * 0.5, point.y))
	var clear := _state_of_query() != Cell.BLOCKED
	_query.shape = _shape
	return clear


## Celda transitable más cercana a `coords` (por anillos), o −1.
func _nearest_free_cell(coords: Vector2i, radius: float, brush: bool = true) -> int:
	var rings := ceili(radius / CELL_SIZE)
	for r in rings + 1:
		var best := -1
		var best_d := INF
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var c := coords + Vector2i(dx, dz)
				if not _in_grid(c) or dx * dx + dz * dz > (rings + 0.5) * (rings + 0.5):
					continue
				var d := float(dx * dx + dz * dz)
				if d < best_d and _passable(c.x, c.y) and (brush or not _is_brush(c.x, c.y)):
					best_d = d
					best = _cell_index(c)
		if best >= 0:
			return best
	return -1


## Hay árboles para voltear (después de `_passable`, que la evalúa).
func _is_brush(ix: int, iz: int) -> bool:
	return _cells[iz * _width + ix] == Cell.BRUSH


func _heuristic(a: int, goal_x: int, goal_z: int) -> float:
	var dx := absi(a % _width - goal_x)
	var dz := absi(a / _width - goal_z)
	return (maxi(dx, dz) + 0.41421356 * mini(dx, dz)) * HEURISTIC_WEIGHT


## A* entre dos celdas libres; devuelve las celdas de la ruta (incluidas las dos) o vacío.
func _astar(start: int, goal: int) -> PackedInt32Array:
	_stamp += 1
	var goal_x := goal % _width
	var goal_z := goal / _width
	var heap_f := PackedFloat32Array()
	var heap_i := PackedInt32Array()
	_g[start] = 0.0
	_seen[start] = _stamp
	_parent[start] = -1
	_heap_push(heap_f, heap_i, _heuristic(start, goal_x, goal_z), start)
	var found := false
	while not heap_i.is_empty():
		var current := _heap_pop(heap_f, heap_i)
		if _closed[current] == _stamp:
			continue
		_closed[current] = _stamp
		if current == goal:
			found = true
			break
		last_expanded += 1
		if last_expanded > MAX_EXPANSIONS:
			last_failure = "ruta demasiado larga (más de %d celdas)" % MAX_EXPANSIONS
			return PackedInt32Array()
		var cx := current % _width
		var cz := current / _width
		var base_g := _g[current]
		for k in 8:
			var nx := cx + DX[k]
			var nz := cz + DZ[k]
			if nx < 0 or nz < 0 or nx >= _width or nz >= _depth:
				continue
			var n := nz * _width + nx
			if _closed[n] == _stamp or not _passable(nx, nz):
				continue
			# En diagonal, sin cortar la esquina de una celda bloqueada.
			if k >= 4 and (not _passable(cx + DX[k], cz) or not _passable(cx, cz + DZ[k])):
				continue
			var g := base_g + STEP_COST[k] * (BRUSH_COST if _cells[n] == Cell.BRUSH else 1.0)
			if _seen[n] != _stamp or g < _g[n]:
				_seen[n] = _stamp
				_g[n] = g
				_parent[n] = current
				_heap_push(heap_f, heap_i, g + _heuristic(n, goal_x, goal_z), n)
	if not found:
		return PackedInt32Array()
	var cells := PackedInt32Array()
	var at := goal
	while at >= 0:
		cells.append(at)
		at = _parent[at] if at != start else -1
	cells.reverse()
	return cells


static func _heap_push(keys: PackedFloat32Array, values: PackedInt32Array, key: float, value: int) -> void:
	keys.append(key)
	values.append(value)
	var i := keys.size() - 1
	while i > 0:
		var parent := (i - 1) >> 1
		if keys[parent] <= keys[i]:
			break
		var tk := keys[parent]
		keys[parent] = keys[i]
		keys[i] = tk
		var tv := values[parent]
		values[parent] = values[i]
		values[i] = tv
		i = parent


static func _heap_pop(keys: PackedFloat32Array, values: PackedInt32Array) -> int:
	var top := values[0]
	var last := keys.size() - 1
	keys[0] = keys[last]
	values[0] = values[last]
	keys.resize(last)
	values.resize(last)
	var i := 0
	while true:
		var left := 2 * i + 1
		if left >= last:
			break
		var smallest := left
		if left + 1 < last and keys[left + 1] < keys[left]:
			smallest = left + 1
		if keys[i] <= keys[smallest]:
			break
		var tk := keys[smallest]
		keys[smallest] = keys[i]
		keys[i] = tk
		var tv := values[smallest]
		values[smallest] = values[i]
		values[i] = tv
		i = smallest
	return top


## Tramo recto libre (cada SEGMENT_STEP m en una celda transitable). Cerca de `skip` (el vehículo, si
## arrancó en una celda bloqueada) no se revisa.
## Con `brush`, los árboles que se voltean no cortan el tramo.
func _segment_free(a: Vector2, b: Vector2, skip: Vector2, skip_radius: float, brush: bool = false) -> bool:
	var length := a.distance_to(b)
	var steps := maxi(1, ceili(length / SEGMENT_STEP))
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		if skip.is_finite() and p.distance_to(skip) < skip_radius:
			continue
		var c := _cell_coords(p)
		if not _in_grid(c) or not _passable(c.x, c.y) or (not brush and _is_brush(c.x, c.y)):
			return false
	return true


## Ruta alisada: tramos rectos lo más largos posible y esquinas apartadas hacia afuera.
func _smooth(from: Vector3, cells: PackedInt32Array, goal: Vector3, start_blocked: bool) -> PackedVector3Array:
	var points: Array[Vector2] = [Vector2(from.x, from.z)]
	for i in range(1, cells.size() - 1):
		points.append(_cell_center(cells[i] % _width, cells[i] / _width))
	points.append(Vector2(goal.x, goal.z))
	var skip := Vector2(from.x, from.z) if start_blocked else Vector2.INF
	var skip_radius := SNAP_START_RADIUS + CELL_SIZE if start_blocked else 0.0
	var kept: Array[Vector2] = [points[0]]
	var anchor := points[0]
	# Un tramo recto atraviesa árboles solo si la ruta, celda por celda, ya los atravesaba ahí.
	var any_brush := false
	var last_brush := -1
	var anchor_at := 0
	for j in range(1, points.size()):
		if _cells[cells[mini(j, cells.size() - 1)]] == Cell.BRUSH:
			last_brush = j
			any_brush = true
		if j >= 2 and not _segment_free(anchor, points[j], skip, skip_radius, last_brush >= anchor_at):
			anchor_at = j - 1
			anchor = points[j - 1]
			kept.append(anchor)
	kept.append(points[points.size() - 1])
	# Esquinas hacia afuera (si el lugar y los dos tramos siguen libres).
	for i in range(1, kept.size() - 1):
		var incoming := (kept[i] - kept[i - 1]).normalized()
		var outgoing := (kept[i + 1] - kept[i]).normalized()
		var bisector := outgoing - incoming
		if bisector.length() < 0.05:
			continue
		# Esquina cerrada: el vehículo casi se detiene y gira sobre sí mismo; su casco barre un círculo
		# de `pivot_radius`: la esquina se aparta hasta que ese círculo quede libre.
		var sharp := absf(incoming.angle_to(outgoing)) > deg_to_rad(SHARP_CORNER_DEG)
		var pushes: Array[float] = [CORNER_PUSH]
		if sharp:
			pushes = [0.0, CORNER_PUSH, CORNER_PUSH + 1.0, CORNER_PUSH + 2.0, CORNER_PUSH + 3.0]
		var chosen := Vector2.INF
		for push in pushes:
			var pushed := kept[i] - bisector.normalized() * push
			if not _segment_free(kept[i - 1], pushed, skip, skip_radius, any_brush) or not _segment_free(pushed, kept[i + 1], skip, skip_radius, any_brush):
				continue
			if not chosen.is_finite() or not sharp or _pivot_clear(pushed):
				chosen = pushed
			if not sharp or _pivot_clear(pushed):
				break
		if chosen.is_finite():
			kept[i] = chosen
	var path := PackedVector3Array()
	for i in range(1, kept.size()):
		var p := kept[i]
		path.append(Vector3(p.x, height_at(p.x, p.y), p.y))
	path[path.size() - 1] = Vector3(goal.x, height_at(goal.x, goal.z), goal.z)
	return path


func _expire_blocks() -> void:
	var frame := Engine.get_physics_frames()
	for i in range(_blocks.size() - 1, -1, -1):
		if int(_blocks[i]["until"]) < frame:
			_blocks.remove_at(i)


func _note_change(area: AABB) -> void:
	revision += 1
	_changes.append([revision, area])
	if _changes.size() > CHANGE_HISTORY:
		_changes.pop_front()
	changed.emit(area)
