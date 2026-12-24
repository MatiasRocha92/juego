class_name RouteShaper
extends RefCounted

## Forma de las rutas de una orden de moverse (D143: sale de CommandDispatcher, que solo valida
## y aplica órdenes). Puntos de paso alrededor de la ruta del navmesh y reparto de huecos de
## una marcha de grupo:
## - salir del puesto hacia atrás (D130) y llegar a otro por detrás (D085);
## - punto de la columna al salir (D140) y huecos de la doble columna en el orden que llevan.
## Cálculo puro sobre el navmesh y las coberturas: no mueve a nadie ni guarda estado de órdenes.

## Punto de paso antes de un puesto generado, hacia fuera de la cobertura (D085)…
const APPROACH_DISTANCE: float = 1.2
## …salvo que ya esté a menos de esto del puesto (volver de asomarse, cambiar al de al lado).
const APPROACH_SKIP_DISTANCE: float = 2.5
## Al dejar un puesto de una pared, primero esto hacia atrás (D130).
const DEPART_DISTANCE: float = 1.2
## D145: si desde el punto de salida la ruta pasa a menos de HOLDER_CLEARANCE de un compañero
## a cubierto en sus primeros HOLDER_CHECK_LENGTH, el punto se aleja DEPART_MORE más, hasta
## DEPART_MORE_STEPS veces.
const DEPART_MORE: float = 0.6
const DEPART_MORE_STEPS: int = 2
const HOLDER_CLEARANCE: float = 1.1
const HOLDER_CHECK_LENGTH: float = 6.0
## Está en su puesto si queda a esto o menos de él.
const AT_POST_DISTANCE: float = 0.6
## JUG-075: lo que cuenta un hueco al que no hay ruta (m), para el reparto por rutas.
const UNREACHABLE_COST: float = 1000.0
## D140: en una marcha de grupo de más de FORM_UP_MIN_DISTANCE, cada uno va antes a la línea de
## su columna, FORM_UP_AHEAD por delante de donde está (así las columnas se abren al salir).
const FORM_UP_AHEAD: float = 4.0
const FORM_UP_MIN_DISTANCE: float = 12.0
## Si la ruta al punto de la columna es más larga que esto por la distancia en línea recta, no
## se pasa por él (habría que rodear algo).
const FORM_UP_MAX_DETOUR: float = 1.2

var _map: RID
var _cover: CoverService


func _init(map: RID, cover: CoverService) -> void:
	_map = map
	_cover = cover


## Punto de paso para llegar a un puesto generado por detrás (D085): APPROACH_DISTANCE hacia
## fuera de su cobertura, en el navmesh. A lo largo de una pared los puestos están cada
## metro, y la ruta más corta a uno del medio pasa por encima de los compañeros ya
## sentados; la evitación no abre hueco entre la pared y un agente quieto. INF si no hace
## falta (puesto de autor, ya cerca) o el punto no es transitable.
func approach(candidate: CoverCandidate, unit: Soldier, destination: Vector3) -> Vector3:
	if candidate == null or candidate.surface_id.is_empty() \
			or GroundMath.flat_distance(unit.global_position, destination) <= APPROACH_SKIP_DISTANCE:
		return Vector3.INF
	return _navigable(destination + candidate.normal * APPROACH_DISTANCE, CoverService.NAVMESH_TOLERANCE)


## Punto de paso para dejar el puesto actual (D130): DEPART_DISTANCE hacia fuera de su
## cobertura, en el navmesh. Es lo simétrico de `approach`: los puestos de una pared están a
## 0,8 m y la ruta más corta sale a lo largo de ella, por el sitio del compañero de al lado; la
## evitación lo encaja entre la pared y él. Por detrás, lo rodea. INF si no está en un puesto
## generado, si el destino está cerca o si el punto no es transitable.
func departure(unit: Soldier, destination: Vector3) -> Vector3:
	var held := _cover.held_by(unit.entity_id) if at_post(unit) else null
	if held == null or held.surface_id.is_empty() \
			or GroundMath.flat_distance(unit.global_position, destination) <= APPROACH_SKIP_DISTANCE:
		return Vector3.INF
	var point := _navigable(held.position + held.normal * DEPART_DISTANCE, CoverService.NAVMESH_TOLERANCE)
	# D145: si desde ahí la ruta roza a un compañero a cubierto (sale a lo largo de la fila), más
	# hacia atrás.
	for step in range(1, DEPART_MORE_STEPS + 1):
		if not point.is_finite() or not _brushes_holder(unit, point, destination):
			break
		var further := _navigable(held.position + held.normal * (DEPART_DISTANCE + DEPART_MORE * step),
			CoverService.NAVMESH_TOLERANCE)
		if not further.is_finite():
			break
		point = further
	return point


## D145: la ruta de `from` a `destination`, en sus primeros HOLDER_CHECK_LENGTH, pasa a menos de
## HOLDER_CLEARANCE del puesto reservado de otro.
func _brushes_holder(unit: Soldier, from: Vector3, destination: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(_map, from, destination, true)
	var spots := _cover.held_spots()
	var walked := 0.0
	for i in range(1, path.size()):
		if walked > HOLDER_CHECK_LENGTH:
			break
		for spot in spots:
			if spot.reserved_by != unit.entity_id \
					and GroundMath.flat_distance(spot.position, _closest_on(path[i - 1], path[i], spot.position)) < HOLDER_CLEARANCE:
				return true
		walked += GroundMath.flat_distance(path[i - 1], path[i])
	return false


static func _closest_on(a: Vector3, b: Vector3, point: Vector3) -> Vector3:
	var ab := GroundMath.flat(b - a)
	var t := clampf(GroundMath.flat(point - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return a + ab * t


## Está en el puesto que tiene reservado (a AT_POST_DISTANCE o menos).
func at_post(unit: Soldier) -> bool:
	var held := _cover.held_by(unit.entity_id) if _cover != null else null
	return held != null and GroundMath.flat_distance(unit.global_position, held.position) <= AT_POST_DISTANCE


## Dirección de llegada del grupo: el último tramo de la ruta desde su centro. Con obstáculos
## de por medio difiere mucho de la línea recta (p. ej., al entrar por un paso lateral).
func facing(units: Array[Soldier], target: Vector3) -> Vector3:
	var centroid := _centroid(units)
	var path := NavigationServer3D.map_get_path(_map, centroid, target, true)
	var from := path[path.size() - 2] if path.size() >= 2 else centroid
	var direction := GroundMath.flat(target - from)
	return Vector3.FORWARD if direction.length() < 0.1 else direction.normalized()


## D140: el punto de la línea de su columna por el que pasa `unit` al salir: FORM_UP_AHEAD por
## delante de él hacia el destino y, de lado, donde está su hueco respecto al destino. INF si
## la marcha es corta, si ya está en su columna, si el punto no es transitable o si para
## llegar hay que rodear algo o alejarse de su hueco.
func form_up(units: Array[Soldier], unit: Soldier, slot: Vector3, target: Vector3, toward_slot: Vector3) -> Vector3:
	var centroid := _centroid(units)
	var toward := GroundMath.flat(target - centroid)
	if toward.length() < FORM_UP_MIN_DISTANCE:
		return Vector3.INF
	toward = toward.normalized()
	var right := toward.cross(Vector3.UP).normalized()
	var lateral := (slot - target).dot(toward_slot.cross(Vector3.UP).normalized())
	var depth := (unit.global_position - centroid).dot(toward)
	if absf((unit.global_position - centroid).dot(right) - lateral) < FormationPlanner.COLUMN_GAP * 0.25:
		return Vector3.INF
	var point := _navigable(centroid + toward * (depth + FORM_UP_AHEAD) + right * lateral, FormationPlanner.MAX_GROUND_OFFSET)
	if not point.is_finite():
		return Vector3.INF
	var path := NavigationServer3D.map_get_path(_map, unit.global_position, point, true)
	if path.is_empty() or GroundMath.flat_distance(path[path.size() - 1], point) > FormationPlanner.MAX_PATH_END_ERROR \
			or path_length(path) > GroundMath.flat_distance(unit.global_position, point) * FORM_UP_MAX_DETOUR \
			or GroundMath.flat_distance(point, slot) >= GroundMath.flat_distance(unit.global_position, slot):
		return Vector3.INF
	return point


## D140: en el mismo orden que llevan (doble columna, FormationPlanner): los más adelantados
## hacia el destino, a la fila delantera, y en cada fila el de la izquierda a la columna
## izquierda; así nadie cruza por delante de otro para llegar a su hueco. Si sobran unidades
## (huecos que faltan), se quedan sin hueco las más retrasadas.
func assign_slots(units: Array[Soldier], slots: Array[Vector3], target: Vector3, toward_slot: Vector3) -> Dictionary:
	var centroid := _centroid(units)
	var toward := GroundMath.flat(target - centroid)
	toward = toward_slot if toward.length() < 0.1 else toward.normalized()
	# D145: «más adelantado» es el que tiene menos ruta hasta el destino (con una pared de por
	# medio, el más cercano a la esquina por la que salen), no el que está más adelante en línea
	# recta: así quien llega antes no se queda en el camino de los demás.
	var depths: Array = []
	for unit in units:
		depths.append(-path_length(NavigationServer3D.map_get_path(_map, unit.global_position, target, true)))
	var ranked_units: Array = rank_rows(units.map(func(unit: Soldier) -> Vector3: return unit.global_position),
		centroid, toward, depths)
	var ranked_slots: Array = rank_rows(slots, target, toward_slot)
	var assignment: Dictionary = {}
	for i in mini(ranked_units.size(), ranked_slots.size()):
		assignment[units[ranked_units[i]]] = slots[ranked_slots[i]]
	return assignment


## JUG-075 (D259): dentro de un edificio, a cada uno el hueco que hace mínima la suma de los
## cuadrados de lo que anda cada uno por el navmesh. En un pasillo eso no cruza a nadie: el que va
## delante va al hueco más hondo y nadie se para en el camino de otro (antes, en un rellano
## estrecho, el primero en llegar se plantaba en medio y los de detrás no pasaban). Con menos
## huecos que soldados, vacío (el que llama usa `assign_slots`).
func assign_by_paths(units: Array[Soldier], slots: Array[Vector3]) -> Dictionary:
	var assignment: Dictionary = {}
	if units.is_empty() or slots.size() < units.size():
		return assignment
	var cost: Array[PackedFloat64Array] = []
	for unit in units:
		var row := PackedFloat64Array()
		for slot in slots:
			var path := NavigationServer3D.map_get_path(_map, unit.global_position, slot, true)
			var length := path_length(path) if path.size() >= 2 and GroundMath.flat_distance(path[-1], slot) <= 0.5 \
				else UNREACHABLE_COST
			row.append(length * length)
		cost.append(row)
	var columns := min_cost_assignment(cost)
	for i in units.size():
		if columns[i] >= 0:
			assignment[units[i]] = slots[columns[i]]
	return assignment


## Asignación de coste mínimo (algoritmo húngaro): la columna de cada fila de `cost`, con tantas
## columnas como filas o más; −1 si una fila se queda sin columna.
static func min_cost_assignment(cost: Array[PackedFloat64Array]) -> PackedInt32Array:
	var n := cost.size()
	var result := PackedInt32Array()
	result.resize(n)
	result.fill(-1)
	if n == 0:
		return result
	var m := cost[0].size()
	if m < n:
		return result
	var u := PackedFloat64Array()
	u.resize(n + 1)
	u.fill(0.0)
	var v := PackedFloat64Array()
	v.resize(m + 1)
	v.fill(0.0)
	var owner := PackedInt32Array()
	owner.resize(m + 1)
	owner.fill(0)
	var way := PackedInt32Array()
	way.resize(m + 1)
	way.fill(0)
	for i in range(1, n + 1):
		owner[0] = i
		var j0 := 0
		var minv := PackedFloat64Array()
		minv.resize(m + 1)
		minv.fill(INF)
		var used: Array[bool] = []
		used.resize(m + 1)
		used.fill(false)
		while true:
			used[j0] = true
			var i0 := owner[j0]
			var delta := INF
			var j1 := 0
			for j in range(1, m + 1):
				if used[j]:
					continue
				var current := cost[i0 - 1][j - 1] - u[i0] - v[j]
				if current < minv[j]:
					minv[j] = current
					way[j] = j0
				if minv[j] < delta:
					delta = minv[j]
					j1 = j
			for j in range(m + 1):
				if used[j]:
					u[owner[j]] += delta
					v[j] -= delta
				else:
					minv[j] -= delta
			j0 = j1
			if owner[j0] == 0:
				break
		while j0 != 0:
			var previous := way[j0]
			owner[j0] = owner[previous]
			j0 = previous
	for j in range(1, m + 1):
		if owner[j] > 0:
			result[owner[j] - 1] = j - 1
	return result


## Índices de `points` por filas de FormationPlanner.COLUMNS (de delante atrás, a lo largo de
## `forward` desde `origin`, o según `depths` si se da: mayor, más adelante) y, en cada fila, de
## izquierda a derecha.
static func rank_rows(points: Array, origin: Vector3, forward: Vector3, depths: Array = []) -> Array:
	var right := forward.cross(Vector3.UP).normalized()
	var by_depth: Array = range(points.size())
	by_depth.sort_custom(func(a: int, b: int) -> bool:
		var da: float = depths[a] if not depths.is_empty() else (points[a] - origin).dot(forward)
		var db: float = depths[b] if not depths.is_empty() else (points[b] - origin).dot(forward)
		return da > db if not is_equal_approx(da, db) else a < b)
	var ranked: Array = []
	for row_start in range(0, by_depth.size(), FormationPlanner.COLUMNS):
		var row: Array = by_depth.slice(row_start, row_start + FormationPlanner.COLUMNS)
		row.sort_custom(func(a: int, b: int) -> bool:
			var la: float = (points[a] - origin).dot(right)
			var lb: float = (points[b] - origin).dot(right)
			return la < lb if not is_equal_approx(la, lb) else a < b)
		ranked.append_array(row)
	return ranked


## Longitud en el plano de una ruta.
static func path_length(path: PackedVector3Array) -> float:
	var length := 0.0
	for i in range(1, path.size()):
		length += GroundMath.flat_distance(path[i - 1], path[i])
	return length


## El punto del navmesh más cercano a `wanted`, o INF si queda a más de `tolerance`.
func _navigable(wanted: Vector3, tolerance: float) -> Vector3:
	var point := NavigationServer3D.map_get_closest_point(_map, wanted)
	return point if GroundMath.flat_distance(point, wanted) <= tolerance else Vector3.INF


static func _centroid(units: Array[Soldier]) -> Vector3:
	var centroid := Vector3.ZERO
	for unit in units:
		centroid += unit.global_position
	return centroid / maxi(units.size(), 1)
