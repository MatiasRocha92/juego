class_name SoundOcclusion
extends RefCounted

## Fuentes dentro de edificios (doc 20 §6, JUG-182 «S-4», JUG-197). Dice si un sonido sale de dentro de
## un edificio y cuántas paredes lo separan del punto de escucha, con la misma regla que el oído de los
## soldados (D269, `WallCount`): cada pared cuenta como el doble de distancia, como mucho MAX_WALLS.
## Una puerta abierta o tumbada, una ventana o una brecha cerca de la fuente, con línea libre hasta el
## punto de escucha, resta una pared (el sonido sale por ahí, más claro).
##
## Solo lee: la lista de edificios, su grafo (habitaciones, portales, ventanas, puertas) y rayos de la
## física. Nunca escribe en la simulación ni usa la semilla de la batalla. No comparte estado con la IA:
## tiene su propia consulta de rayos.
##
## Costo:
## - Buscar el edificio es una consulta a una rejilla de celdas de GRID_CELL_M (se rehace sola cuando
##   cambia la lista de edificios).
## - Los rayos se tiran solo para fuentes que están dentro de un edificio, y el resultado se guarda
##   CACHE_SECONDS por edificio, revisión del edificio, celda de la fuente y celda del oyente. Con la
##   puerta tumbada o una brecha nueva sube la revisión del edificio y se vuelve a calcular.
##
## S-4b (JUG-198): casas en el medio. `evaluate_between` cuenta las paredes de los OTROS edificios que
## corta la línea de la fuente al oído (la fuente puede estar afuera, en la calle). Primero busca los
## edificios candidatos recorriendo la rejilla a lo largo de la línea y recortando la línea a la planta
## de cada uno; solo tira rayos dentro de esas plantas, y no tira si la línea pasa por encima del techo.
## El resultado se guarda CACHE_SECONDS por celda de la fuente, del oyente y altura del oído.
##
## Las paredes se cuentan con `WallCount.crossings`: cada pared que se cruza, aunque la casa sea un solo
## cuerpo (la del laboratorio de sonido). Para casas con un cuerpo por pared da lo mismo que el oído.
##
## S-4c (JUG-200): el sonido dobla las esquinas. Si hay casas que tapan la línea, `evaluate_between`
## busca además el RODEO más barato en planta: caminos de la fuente al oído que pasan por las esquinas de
## las casas que tapan (1 o 2 dobleces; las esquinas de como mucho MAX_DETOUR_BUILDINGS casas), sin
## atravesar ninguna casa cercana. El rodeo cuesta, en «paredes equivalentes» (cada una = el doble de
## distancia, D269):
##   log2(largo del rodeo / línea recta) + por cada esquina BEND_MIN_WALLS + BEND_WALLS_PER_90 × giro/90°.
## Si cuesta menos que las paredes de la línea recta, gana el rodeo (lo aplica SoundService: más
## distancia, menos agudos, sin apagado, un poco más de eco de calle y la demora del camino más largo).
## Todo en planta y sin rayos: rectángulos de las casas y segmentos.

## Cómo sale el sonido del edificio.
enum Opening { NONE, DOOR, WINDOW, BREACH, HOLE }

const OPENING_TEXT: PackedStringArray = ["", "la puerta", "la ventana", "la brecha", "el hueco"]
## Como mucho se cuentan estas paredes (el sonido del jugador nunca desaparece del todo por paredes).
const MAX_WALLS: int = 3
## Altura de la fuente sobre su punto (m): como los pasos de HearingService; una explosión en el suelo
## no choca con el piso.
const SOURCE_LIFT_M: float = 0.3
## Altura del oído sobre el punto de escucha (m): la de HearingService.EAR_HEIGHT.
const EAR_HEIGHT_M: float = 1.6
## Una abertura sirve si está a menos de esto de la fuente, en planta (m).
const OPENING_NEAR_M: float = 6.0
## Aberturas que se prueban como mucho (las más cercanas).
const MAX_OPENINGS_CHECKED: int = 4
## Hacia fuera de la abertura (m): el rayo empieza del otro lado del marco.
const OPENING_OUTSET_M: float = 0.3
## Margen alrededor de las habitaciones (m): el rayo se corta al salir del edificio, para no contar el
## terreno ni otras casas lejanas.
const EXIT_MARGIN_M: float = 1.0
const CACHE_SECONDS: float = 0.25
const SOURCE_CELL_M: float = 1.0
const LISTENER_CELL_M: float = 4.0
const MAX_CACHE_ENTRIES: int = 512
const GRID_CELL_M: float = 32.0
## S-4b: celda de la fuente para la caché de las casas en el medio (m) y de la altura del oído (m).
const BETWEEN_SOURCE_CELL_M: float = 2.0
const EAR_CELL_M: float = 2.0
## Lo que puede subir un techo por encima de la habitación más alta (m): si la línea va más alta que
## esto en toda la planta, pasa por encima del edificio y no se tiran rayos.
const ROOF_ALLOWANCE_M: float = 3.0
## Difracción simple (S-4b): las casas en el medio cuentan entero hasta BLOCKED_FULL_M de distancia en
## el suelo y cada vez menos hasta nada en BLOCKED_END_M (la banda lejana: de lejos el sonido llega
## por encima de los techos). Más allá no se buscan casas (ni rayos).
const BLOCKED_FULL_M: float = 100.0
const BLOCKED_END_M: float = 300.0
## Oído para las casas en el medio: sube con la cámara (vista desde arriba, la línea pasa por encima
## de las casas cercanas al punto de escucha): EAR_HEIGHT_M + EAR_LIFT_SHARE × alto de la cámara,
## como mucho EAR_LIFT_MAX_M más. Con la cámara normal (unos 25 m de alto) el oído queda a ~4 m: las
## casas siguen tapando; con la cámara muy alta, las cercanas al punto de escucha dejan de tapar.
const EAR_LIFT_SHARE: float = 0.1
const EAR_LIFT_MAX_M: float = 10.0
## Con las casas en el medio, suena apagado desde media pared efectiva (paredes × su parte).
const BLOCKED_MUFFLE_FROM: float = 0.5
## S-4c (JUG-200), rodeos por las esquinas:
## - planta de cada casa para los rodeos: sus habitaciones más este margen (m). Las esquinas del rodeo
##   quedan en la planta con EXIT_MARGIN_M (1 m afuera de las paredes);
const DETOUR_MARGIN_M: float = 0.3
## - casas que tapan cuyas esquinas se prueban, como mucho (las primeras de la línea);
const MAX_DETOUR_BUILDINGS: int = 4
## - costo de cada esquina (paredes equivalentes): un mínimo (la «sombra» de la casa) más una parte por
##   lo que gira el camino (a 90°, BEND_WALLS_PER_90 más);
const BEND_MIN_WALLS: float = 0.35
const BEND_WALLS_PER_90: float = 0.5
## - un tramo atraviesa una casa si recorre más de esto dentro de su planta (m).
const DETOUR_TOUCH_M: float = 0.05
const LN2: float = 0.6931471805599453


## Lo que se sabe de un edificio: su planta (en su espacio), la inversa de su transformación y la caché.
class BuildingInfo:
	extends RefCounted
	var building: Building
	var revision: int = -1
	var to_local := Transform3D.IDENTITY
	## Planta de las habitaciones (x, z mínimos y máximos) con EXIT_MARGIN_M, en el espacio del edificio.
	var min_x: float = 0.0
	var max_x: float = 0.0
	var min_z: float = 0.0
	var max_z: float = 0.0
	## Vector4i(celda de la fuente x, z, y; celda del oyente) → Vector3(paredes, abertura, vence).
	var cache: Dictionary = {}
	## Habitación → sus aberturas (PackedVector4Array: punto en el espacio del edificio y tipo).
	var openings: Dictionary = {}
	## Alto de la habitación más alta (en su espacio) y marca de la última búsqueda de candidatos.
	var top_y: float = 0.0
	var stamp: int = 0
	## S-4c: caja en el mundo (x, z) de la planta de los rodeos, para descartar rápido; y si la fuente o
	## el oído están dentro de esa planta (entonces no cuenta en los tramos que salen de ellos).
	var world_min := Vector2.ZERO
	var world_max := Vector2.ZERO
	var holds_source: bool = false
	var holds_ear: bool = false


## Resultado del último `evaluate` (sin crear objetos por evento).
var last_inside: bool = false
var last_walls: int = 0
var last_opening: Opening = Opening.NONE
## El punto de escucha está sobre el mismo edificio (la cámara mira adentro): sin paredes.
var last_listener_over: bool = false
var last_building: Building
## Medidas: evaluaciones de fuentes dentro, aciertos de la caché y rayos tirados.
var evaluations: int = 0
var cache_hits: int = 0
var rays: int = 0
## Tiempo total dentro de `evaluate` y `evaluate_between` (µs), lo anota SoundService.
var busy_usec: int = 0

## Resultado del último `evaluate_between` (S-4b): paredes de otros edificios en la línea (como mucho
## el tope pedido), cuántos edificios las ponen y cuántos se saltaron porque la línea pasa por encima
## de su techo.
var last_blocked_walls: int = 0
var last_blocked_buildings: int = 0
var last_over_roofs: int = 0
## Medidas de S-4b: búsquedas, aciertos de la caché y edificios candidatos revisados.
var between_evaluations: int = 0
var between_hits: int = 0
var between_candidates: int = 0
## Parte de `busy_usec` que fue de las casas en el medio (µs), lo anota SoundService.
var between_busy_usec: int = 0

## S-4c (JUG-200): resultado del último `evaluate_between` sobre el rodeo: si hay uno que cuesta menos
## que atravesar las paredes, su costo (paredes equivalentes), los metros de más y las esquinas (1 o 2).
var last_detour: bool = false
var last_detour_walls: float = 0.0
var last_detour_extra_m: float = 0.0
var last_detour_bends: int = 0
## Si se buscan rodeos (las pruebas de S-4b lo apagan para medir la regla de las paredes sola).
var detours_enabled: bool = true
## Medidas de S-4c: búsquedas de rodeo, tramos probados y tiempo dentro de la búsqueda (µs; es parte
## de `between_busy_usec`).
var detour_searches: int = 0
var detour_segments: int = 0
var detour_busy_usec: int = 0

var _query := WallCount.make_crossing_query()
var _infos: Dictionary = {}
var _grid: Dictionary = {}
var _grid_count: int = -1
var _between_cache: Dictionary = {}
## S-4c: misma clave que `_between_cache` → Vector3(costo, metros de más, esquinas) si hay rodeo.
var _detour_cache: Dictionary = {}
var _stamp: int = 0
var _found: Array[BuildingInfo] = []
var _blockers: Array[BuildingInfo] = []
var _obstacles: Array[BuildingInfo] = []
var _corners := PackedVector2Array()


## Mira si `source` está dentro de alguno de `buildings` y, si lo está, cuántas paredes hay hasta el
## oído en `listener_ground` y si sale por una abertura. `world_node`: un nodo 3D del mundo, del que se
## toma el espacio de la física solo si hacen falta rayos (null o fuera del árbol: sin paredes).
## Resultado en `last_*`. Devuelve `last_inside`.
func evaluate(buildings: Array[Building], source: Vector3, listener_ground: Vector3, clock: float,
		world_node: Node3D) -> bool:
	last_inside = false
	last_walls = 0
	last_opening = Opening.NONE
	last_listener_over = false
	last_building = null
	if buildings.is_empty():
		return false
	if buildings.size() != _grid_count:
		_rebuild_grid(buildings)
	var cell: Variant = _grid.get(Vector2i(floori(source.x / GRID_CELL_M), floori(source.z / GRID_CELL_M)))
	if cell == null:
		return false
	for info: BuildingInfo in cell:
		var building := info.building
		if not is_instance_valid(building):
			_grid_count = -1
			continue
		if info.revision != building.revision:
			_refresh(info)
		var local := info.to_local * source
		if local.x < info.min_x or local.x > info.max_x or local.z < info.min_z or local.z > info.max_z:
			continue
		var room := building.room_at(source)
		if room == Building.OUTSIDE:
			continue
		last_inside = true
		last_building = building
		_occlusion(info, room, source, local, listener_ground, clock, world_node)
		return true
	return false


## Distancia equivalente por las paredes (D269): el doble por cada una que queda tras la abertura.
func effective_walls() -> int:
	return maxi(last_walls - (1 if last_opening != Opening.NONE else 0), 0)


## Cuánto cuentan las casas en el medio a `ground_m` metros (1 cerca … 0 desde BLOCKED_END_M).
static func blocked_share(ground_m: float) -> float:
	return clampf((BLOCKED_END_M - ground_m) / (BLOCKED_END_M - BLOCKED_FULL_M), 0.0, 1.0)


## Altura del oído para las casas en el medio con la cámara a `camera_height` m.
static func between_ear_height(camera_height: float) -> float:
	return EAR_HEIGHT_M + minf(EAR_LIFT_SHARE * maxf(camera_height, 0.0), EAR_LIFT_MAX_M)


func clear() -> void:
	_infos.clear()
	_grid.clear()
	_grid_count = -1
	_between_cache.clear()
	_detour_cache.clear()


## S-4b (JUG-198): paredes de los edificios que hay entre `source` y el oído (`listener_ground` +
## `ear_height`), sin contar `skip` (el edificio donde está la fuente, que ya contó `evaluate`) ni el
## edificio sobre el que está el punto de escucha (la cámara mira adentro). Cuenta como mucho `limit`.
## Resultado en `last_blocked_walls`, `last_blocked_buildings` y `last_over_roofs`; devuelve las paredes.
func evaluate_between(buildings: Array[Building], source: Vector3, listener_ground: Vector3, ear_height: float,
		skip: Building, clock: float, world_node: Node3D, limit: int) -> int:
	last_blocked_walls = 0
	last_blocked_buildings = 0
	last_over_roofs = 0
	last_detour = false
	last_detour_walls = 0.0
	last_detour_extra_m = 0.0
	last_detour_bends = 0
	if buildings.is_empty() or limit <= 0 or world_node == null or not world_node.is_inside_tree():
		return 0
	if buildings.size() != _grid_count:
		_rebuild_grid(buildings)
	between_evaluations += 1
	var key := Vector4i(floori(source.x / BETWEEN_SOURCE_CELL_M), floori(source.z / BETWEEN_SOURCE_CELL_M),
		(floori(source.y / BETWEEN_SOURCE_CELL_M) & 0xFF) | ((floori(ear_height / EAR_CELL_M) & 0xFF) << 8) | (limit << 16),
		(floori(listener_ground.x / LISTENER_CELL_M) & 0xFFFF) << 16 | (floori(listener_ground.z / LISTENER_CELL_M) & 0xFFFF))
	var cached: Variant = _between_cache.get(key)
	if cached != null and (cached as Vector4).w > clock:
		between_hits += 1
		last_blocked_walls = int((cached as Vector4).x)
		last_blocked_buildings = int((cached as Vector4).y)
		last_over_roofs = int((cached as Vector4).z)
		if last_blocked_walls > 0:
			var detour: Variant = _detour_cache.get(key)
			if detour != null:
				last_detour = true
				last_detour_walls = (detour as Vector3).x
				last_detour_extra_m = (detour as Vector3).y
				last_detour_bends = int((detour as Vector3).z)
		return last_blocked_walls
	var from := source + Vector3.UP * SOURCE_LIFT_M
	var ear := listener_ground + Vector3.UP * ear_height
	_collect_along(Vector2(from.x, from.z), Vector2(ear.x, ear.z))
	_blockers.clear()
	var over: BuildingInfo = null
	var space: PhysicsDirectSpaceState3D = null
	for info in _found:
		var building := info.building
		if not is_instance_valid(building) or building == skip:
			continue
		if info.revision != building.revision:
			_refresh(info)
		between_candidates += 1
		var a := info.to_local * from
		var b := info.to_local * ear
		# El punto de escucha sobre este edificio: la cámara mira adentro, no tapa.
		if b.x >= info.min_x and b.x <= info.max_x and b.z >= info.min_z and b.z <= info.max_z:
			over = info
			continue
		var span := _footprint_span(info, a, b)
		if span.x > span.y:
			continue
		var p0 := from.lerp(ear, span.x)
		var p1 := from.lerp(ear, span.y)
		# Por encima del techo en toda la planta: el sonido pasa por arriba (sin rayos).
		if minf(p0.y, p1.y) > building.global_position.y + info.top_y + ROOF_ALLOWANCE_M:
			last_over_roofs += 1
			continue
		# Con el tope ya alcanzado, las demás casas en la línea se cuentan sin rayos (para el texto).
		if last_blocked_walls >= limit:
			last_blocked_buildings += 1
			_blockers.append(info)
			continue
		if space == null:
			space = world_node.get_world_3d().direct_space_state
		var walls := _count(space, p0, p1, limit - last_blocked_walls)
		if walls > 0:
			last_blocked_walls += walls
			last_blocked_buildings += 1
			_blockers.append(info)
		elif minf(p0.y, p1.y) > building.global_position.y + info.top_y:
			# Más alta que las paredes en toda la planta y sin tocar nada: pasó por encima del techo.
			last_over_roofs += 1
	if last_blocked_walls > 0 and detours_enabled:
		var t0 := Time.get_ticks_usec()
		_find_detour(Vector2(from.x, from.z), Vector2(ear.x, ear.z), skip, over)
		detour_busy_usec += Time.get_ticks_usec() - t0
	if _between_cache.size() >= MAX_CACHE_ENTRIES * 2:
		_between_cache.clear()
		_detour_cache.clear()
	_between_cache[key] = Vector4(last_blocked_walls, last_blocked_buildings, last_over_roofs, clock + CACHE_SECONDS)
	# El rodeo, aparte y solo cuando lo hay (vence con la entrada de arriba: se lee solo desde ella).
	if last_detour:
		_detour_cache[key] = Vector3(last_detour_walls, last_detour_extra_m, last_detour_bends)
	else:
		_detour_cache.erase(key)
	return last_blocked_walls


## S-4c (JUG-200): el rodeo más barato de `s` a `l` (en planta, mundo x–z) por las esquinas de las casas
## que tapan (`_blockers`), con 1 o 2 dobleces, sin atravesar ninguna casa cercana (las de la línea y
## las de la celda de cada esquina). Si cuesta menos que las paredes de la línea recta, lo deja en
## `last_detour*`. `skip`: el edificio de la fuente; `over`: el que tiene el punto de escucha encima
## (ninguno de los dos tapa: los cuenta S-4 o no cuentan).
func _find_detour(s: Vector2, l: Vector2, skip: Building, over: BuildingInfo) -> void:
	var direct := s.distance_to(l)
	if direct < 0.5 or _blockers.is_empty():
		return
	detour_searches += 1
	# Obstáculos: las casas de la línea y las de la celda de cada esquina (sin repetir).
	_stamp += 1
	_obstacles.clear()
	for info in _found:
		_add_obstacle(info, skip, over)
	_corners.clear()
	for index in mini(_blockers.size(), MAX_DETOUR_BUILDINGS):
		var info := _blockers[index]
		var to_global := info.building.global_transform
		for corner: Vector3 in [Vector3(info.min_x, 0, info.min_z), Vector3(info.max_x, 0, info.min_z),
				Vector3(info.max_x, 0, info.max_z), Vector3(info.min_x, 0, info.max_z)]:
			var p := to_global * corner
			var at := Vector2(p.x, p.z)
			_corners.append(at)
			var bucket: Variant = _grid.get(Vector2i(floori(at.x / GRID_CELL_M), floori(at.y / GRID_CELL_M)))
			if bucket != null:
				for other: BuildingInfo in bucket:
					_add_obstacle(other, skip, over)
	for info in _obstacles:
		info.holds_source = _holds(info, s)
		info.holds_ear = _holds(info, l)
	# Esquinas útiles: fuera de toda casa, y que no pasen ya el mejor costo ni con el camino más corto
	# posible por ellas (S → esquina → oído, con el giro mínimo).
	var best := float(last_blocked_walls)
	var useful := PackedInt32Array()
	var to_source := PackedFloat32Array()
	var to_ear := PackedFloat32Array()
	to_source.resize(_corners.size())
	to_ear.resize(_corners.size())
	for i in _corners.size():
		var c := _corners[i]
		to_source[i] = s.distance_to(c)
		to_ear[i] = c.distance_to(l)
		if BEND_MIN_WALLS + log((to_source[i] + to_ear[i]) / direct) / LN2 >= best or _inside_any(c):
			continue
		useful.append(i)
	if useful.is_empty():
		return
	# Tramos desde la fuente y hasta el oído: 1 = libre, 0 = atraviesa una casa.
	var from_source := PackedByteArray()
	var into_ear := PackedByteArray()
	from_source.resize(useful.size())
	into_ear.resize(useful.size())
	var best_extra := 0.0
	var best_bends := 0
	for k in useful.size():
		var i := useful[k]
		var c := _corners[i]
		from_source[k] = 1 if _clear(s, c, true, false) else 0
		into_ear[k] = 1 if _clear(c, l, false, true) else 0
		if from_source[k] == 1 and into_ear[k] == 1:
			var length := to_source[i] + to_ear[i]
			var cost := _bend_cost(s, c, l) + log(length / direct) / LN2
			if cost < best:
				best = cost
				best_extra = length - direct
				best_bends = 1
	# Dos dobleces: S → esquina a → esquina b → oído (rodear una casa por un costado, o una fila).
	for a in useful.size():
		if from_source[a] == 0:
			continue
		var ca := _corners[useful[a]]
		for b in useful.size():
			if b == a or into_ear[b] == 0:
				continue
			var cb := _corners[useful[b]]
			var length := to_source[useful[a]] + ca.distance_to(cb) + to_ear[useful[b]]
			var cost := _bend_cost(s, ca, cb) + _bend_cost(ca, cb, l) + log(length / direct) / LN2
			if cost >= best or not _clear(ca, cb, false, false):
				continue
			best = cost
			best_extra = length - direct
			best_bends = 2
	if best_bends > 0:
		last_detour = true
		last_detour_walls = best
		last_detour_extra_m = best_extra
		last_detour_bends = best_bends


## Costo de la esquina `c` entre `previous` y `next` (paredes equivalentes): BEND_MIN_WALLS más lo que
## gira el camino.
static func _bend_cost(previous: Vector2, c: Vector2, next: Vector2) -> float:
	var turn := absf((c - previous).angle_to(next - c))
	return BEND_MIN_WALLS + BEND_WALLS_PER_90 * turn / (PI * 0.5)


func _add_obstacle(info: BuildingInfo, skip: Building, over: BuildingInfo) -> void:
	if info.stamp == _stamp or info == over or not is_instance_valid(info.building) or info.building == skip:
		return
	info.stamp = _stamp
	if info.revision != info.building.revision:
		_refresh(info)
	_obstacles.append(info)


## Si el punto `p` (planta, mundo) cae dentro de la planta de rodeo de `info`.
static func _holds(info: BuildingInfo, p: Vector2) -> bool:
	if p.x < info.world_min.x or p.x > info.world_max.x or p.y < info.world_min.y or p.y > info.world_max.y:
		return false
	var local := info.to_local * Vector3(p.x, 0.0, p.y)
	var shrink := EXIT_MARGIN_M - DETOUR_MARGIN_M
	return local.x > info.min_x + shrink and local.x < info.max_x - shrink \
		and local.z > info.min_z + shrink and local.z < info.max_z - shrink


func _inside_any(p: Vector2) -> bool:
	for info in _obstacles:
		if _holds(info, p):
			return true
	return false


## Si el tramo de `a` a `b` (planta, mundo) no atraviesa ninguna casa cercana. `from_source`/`to_ear`:
## el tramo sale de la fuente o llega al oído (no cuentan las casas que los tienen dentro de su planta,
## como un tirador pegado a una pared).
func _clear(a: Vector2, b: Vector2, from_source: bool, to_ear: bool) -> bool:
	detour_segments += 1
	var low := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	var high := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
	var length := a.distance_to(b)
	var shrink := EXIT_MARGIN_M - DETOUR_MARGIN_M
	for info in _obstacles:
		if high.x < info.world_min.x or low.x > info.world_max.x or high.y < info.world_min.y or low.y > info.world_max.y:
			continue
		if (from_source and info.holds_source) or (to_ear and info.holds_ear):
			continue
		var span := _span(info.to_local * Vector3(a.x, 0.0, a.y), info.to_local * Vector3(b.x, 0.0, b.y),
			info.min_x + shrink, info.max_x - shrink, info.min_z + shrink, info.max_z - shrink)
		if (span.y - span.x) * length > DETOUR_TOUCH_M:
			return false
	return true


## Parte (0–1) de la línea de `a` a `b` (en el espacio del edificio) que cae dentro de su planta:
## Vector2(desde, hasta); si desde > hasta, no la toca.
static func _footprint_span(info: BuildingInfo, a: Vector3, b: Vector3) -> Vector2:
	return _span(a, b, info.min_x, info.max_x, info.min_z, info.max_z)


## Parte (0–1) de la línea de `a` a `b` dentro del rectángulo x–z dado: Vector2(desde, hasta).
static func _span(a: Vector3, b: Vector3, min_x: float, max_x: float, min_z: float, max_z: float) -> Vector2:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for axis in 2:
		var p := a.x if axis == 0 else a.z
		var q := d.x if axis == 0 else d.z
		var low := min_x if axis == 0 else min_z
		var high := max_x if axis == 0 else max_z
		if absf(q) < 0.000001:
			if p < low or p > high:
				return Vector2(1.0, 0.0)
			continue
		var u := (low - p) / q
		var v := (high - p) / q
		if u > v:
			var swap := u
			u = v
			v = swap
		t0 = maxf(t0, u)
		t1 = minf(t1, v)
		if t0 > t1:
			return Vector2(1.0, 0.0)
	return Vector2(t0, t1)


## Edificios de la rejilla en las celdas que toca la línea de `from` a `to` (en planta), sin repetir;
## quedan en `_found`. Recorre las celdas una por una a lo largo de la línea.
func _collect_along(from: Vector2, to: Vector2) -> void:
	_found.clear()
	_stamp += 1
	var cell := Vector2i(floori(from.x / GRID_CELL_M), floori(from.y / GRID_CELL_M))
	var last := Vector2i(floori(to.x / GRID_CELL_M), floori(to.y / GRID_CELL_M))
	var d := to - from
	var step := Vector2i(1 if d.x > 0.0 else -1, 1 if d.y > 0.0 else -1)
	var next_x := INF
	var next_z := INF
	var delta_x := INF
	var delta_z := INF
	if absf(d.x) > 0.000001:
		next_x = ((cell.x + (1 if d.x > 0.0 else 0)) * GRID_CELL_M - from.x) / d.x
		delta_x = GRID_CELL_M / absf(d.x)
	if absf(d.y) > 0.000001:
		next_z = ((cell.y + (1 if d.y > 0.0 else 0)) * GRID_CELL_M - from.y) / d.y
		delta_z = GRID_CELL_M / absf(d.y)
	var steps := absi(last.x - cell.x) + absi(last.y - cell.y)
	for i in steps + 1:
		var bucket: Variant = _grid.get(cell)
		if bucket != null:
			for info: BuildingInfo in bucket:
				if info.stamp != _stamp:
					info.stamp = _stamp
					_found.append(info)
		if next_x < next_z:
			cell.x += step.x
			next_x += delta_x
		else:
			cell.y += step.y
			next_z += delta_z


func _occlusion(info: BuildingInfo, room: String, source: Vector3, local: Vector3, listener_ground: Vector3,
		clock: float, world_node: Node3D) -> void:
	var ear := listener_ground + Vector3.UP * EAR_HEIGHT_M
	var ear_local := info.to_local * ear
	if ear_local.x >= info.min_x and ear_local.x <= info.max_x and ear_local.z >= info.min_z and ear_local.z <= info.max_z:
		last_listener_over = true
		return
	if world_node == null or not world_node.is_inside_tree():
		return
	evaluations += 1
	var key := Vector4i(floori(local.x / SOURCE_CELL_M), floori(local.z / SOURCE_CELL_M), floori(local.y / SOURCE_CELL_M),
		(floori(listener_ground.x / LISTENER_CELL_M) & 0xFFFF) << 16 | (floori(listener_ground.z / LISTENER_CELL_M) & 0xFFFF))
	var cached: Variant = info.cache.get(key)
	if cached != null and (cached as Vector3).z > clock:
		cache_hits += 1
		last_walls = int((cached as Vector3).x)
		last_opening = int((cached as Vector3).y) as Opening
		return
	var space := world_node.get_world_3d().direct_space_state
	var from := source + Vector3.UP * SOURCE_LIFT_M
	last_walls = _count(space, from, _clip(info, from, ear))
	if last_walls > 0:
		last_opening = _find_opening(info, room, local, ear, space)
	if info.cache.size() >= MAX_CACHE_ENTRIES:
		info.cache.clear()
	info.cache[key] = Vector3(last_walls, last_opening, clock + CACHE_SECONDS)


func _count(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, limit: int = MAX_WALLS) -> int:
	var walls := WallCount.crossings(space, _query, from, to, limit)
	rays += walls + (1 if walls < limit else 0)
	return walls


## La abertura más cercana de la habitación de la fuente con línea libre hasta el oído (o NONE).
func _find_opening(info: BuildingInfo, room: String, local: Vector3, ear: Vector3,
		space: PhysicsDirectSpaceState3D) -> Opening:
	var openings: PackedVector4Array = info.openings.get(room, PackedVector4Array())
	if not info.openings.has(room):
		openings = _room_openings(info.building, room)
		info.openings[room] = openings
	# Las cercanas, de la más cercana a la más lejana (pocas: orden por inserción).
	var near: Array[Vector4] = []
	var distances := PackedFloat32Array()
	var near_sq := OPENING_NEAR_M * OPENING_NEAR_M
	for opening in openings:
		var dx := opening.x - local.x
		var dz := opening.z - local.z
		var distance_sq := dx * dx + dz * dz
		if distance_sq > near_sq:
			continue
		var at := distances.size()
		while at > 0 and distances[at - 1] > distance_sq:
			at -= 1
		distances.insert(at, distance_sq)
		near.insert(at, opening)
	if near.is_empty():
		return Opening.NONE
	var to_global := info.building.global_transform
	for i in mini(near.size(), MAX_OPENINGS_CHECKED):
		var from: Vector3 = to_global * Vector3(near[i].x, near[i].y, near[i].z)
		if _count(space, from, _clip(info, from, ear)) == 0:
			return int(near[i].w) as Opening
	return Opening.NONE


## Aberturas de una habitación (en el espacio del edificio, del lado de afuera del marco), con su tipo
## en `w`: puertas abiertas o tumbadas, huecos, brechas y ventanas. Se guardan hasta que cambia la
## revisión del edificio.
static func _room_openings(building: Building, room: String) -> PackedVector4Array:
	var out := PackedVector4Array()
	for portal_id in building.portals_of(room):
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS or portal.door == Building.DoorState.CLOSED:
			continue
		var outward := portal.normal if portal.sides[0] == room else -portal.normal
		var at := portal.center + Vector3.UP * (portal.height * 0.5) + outward * OPENING_OUTSET_M
		var kind := Opening.HOLE
		if portal_id.begins_with(StructureService.BREACH_PREFIX):
			kind = Opening.BREACH
		elif portal.kind == Building.PortalKind.DOOR:
			kind = Opening.DOOR
		out.append(Vector4(at.x, at.y, at.z, kind))
	for window_id in building.windows_of(room):
		var window := building.window(window_id)
		var at := window.center + Vector3.UP * ((window.sill_height + window.top_height) * 0.5) 			+ window.outward_from(room) * OPENING_OUTSET_M
		out.append(Vector4(at.x, at.y, at.z, Opening.WINDOW))
	return out


## El tramo de `from` hacia `to` hasta que sale de la planta del edificio (con su margen): así no se
## cuentan el terreno ni las casas lejanas, solo las paredes de este edificio.
func _clip(info: BuildingInfo, from: Vector3, to: Vector3) -> Vector3:
	var a := info.to_local * from
	var b := info.to_local * to
	var d := b - a
	var t := 1.0
	if d.x > 0.0:
		t = minf(t, (info.max_x - a.x) / d.x)
	elif d.x < 0.0:
		t = minf(t, (info.min_x - a.x) / d.x)
	if d.z > 0.0:
		t = minf(t, (info.max_z - a.z) / d.z)
	elif d.z < 0.0:
		t = minf(t, (info.min_z - a.z) / d.z)
	return from.lerp(to, clampf(t, 0.0, 1.0))


func _refresh(info: BuildingInfo) -> void:
	var building := info.building
	info.revision = building.revision
	info.to_local = building.global_transform.affine_inverse()
	info.cache.clear()
	info.openings.clear()
	_between_cache.clear()
	_detour_cache.clear()
	info.top_y = 0.0
	var first := true
	for room_id in building.room_ids():
		var bounds := building.room(room_id).bounds
		info.top_y = maxf(info.top_y, bounds.end.y)
		if first:
			info.min_x = bounds.position.x
			info.max_x = bounds.end.x
			info.min_z = bounds.position.z
			info.max_z = bounds.end.z
			first = false
		else:
			info.min_x = minf(info.min_x, bounds.position.x)
			info.max_x = maxf(info.max_x, bounds.end.x)
			info.min_z = minf(info.min_z, bounds.position.z)
			info.max_z = maxf(info.max_z, bounds.end.z)
	info.min_x -= EXIT_MARGIN_M
	info.max_x += EXIT_MARGIN_M
	info.min_z -= EXIT_MARGIN_M
	info.max_z += EXIT_MARGIN_M
	# S-4c: caja en el mundo de la planta de los rodeos.
	var shrink := EXIT_MARGIN_M - DETOUR_MARGIN_M
	var to_global := building.global_transform
	info.world_min = Vector2(INF, INF)
	info.world_max = Vector2(-INF, -INF)
	for corner: Vector3 in [Vector3(info.min_x + shrink, 0, info.min_z + shrink), Vector3(info.max_x - shrink, 0, info.min_z + shrink),
			Vector3(info.min_x + shrink, 0, info.max_z - shrink), Vector3(info.max_x - shrink, 0, info.max_z - shrink)]:
		var p := to_global * corner
		info.world_min = Vector2(minf(info.world_min.x, p.x), minf(info.world_min.y, p.z))
		info.world_max = Vector2(maxf(info.world_max.x, p.x), maxf(info.world_max.y, p.z))


## Rejilla en planta: cada celda guarda los edificios que la tocan.
func _rebuild_grid(buildings: Array[Building]) -> void:
	_grid.clear()
	var alive: Dictionary = {}
	for building in buildings:
		if not is_instance_valid(building) or not building.is_inside_tree():
			continue
		var id := building.get_instance_id()
		var info: BuildingInfo = _infos.get(id)
		if info == null:
			info = BuildingInfo.new()
			info.building = building
		alive[id] = info
		_refresh(info)
		var to_global := building.global_transform
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for corner in [Vector3(info.min_x, 0, info.min_z), Vector3(info.max_x, 0, info.min_z),
				Vector3(info.min_x, 0, info.max_z), Vector3(info.max_x, 0, info.max_z)]:
			var p: Vector3 = to_global * corner
			low = Vector2(minf(low.x, p.x), minf(low.y, p.z))
			high = Vector2(maxf(high.x, p.x), maxf(high.y, p.z))
		for gx in range(floori(low.x / GRID_CELL_M), floori(high.x / GRID_CELL_M) + 1):
			for gz in range(floori(low.y / GRID_CELL_M), floori(high.y / GRID_CELL_M) + 1):
				var key := Vector2i(gx, gz)
				if not _grid.has(key):
					_grid[key] = []
				(_grid[key] as Array).append(info)
	_infos = alive
	_grid_count = buildings.size()
