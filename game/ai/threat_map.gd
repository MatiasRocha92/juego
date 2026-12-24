class_name ThreatMap
extends Node

## F6-2 (D274): mapa de amenaza conocido. «¿Cuánto me pueden ver y disparar en este punto?», según
## lo que sabe ESTE soldado: solo las amenazas de su propia memoria (vistas, oídas o señaladas),
## desde donde las recuerda y con su confianza; nunca la posición real de un enemigo oculto
## (doc 03 §1). Lo usan las rutas de flanqueo (F6-3) y la vista F11.
## Peligro de un punto, entre 0 y 1: 1 - Π(1 - confianza_i · vista_i · alcance_i), donde
## - vista_i: 1 si desde los ojos de la amenaza recordada hay línea libre de mundo (capa 1:
##   paredes, terreno; los cuerpos no tapan) hasta el pecho de alguien en el punto; si no, 0;
## - alcance_i: 1 hasta FULL_RANGE m, bajando a 0 en ZERO_RANGE m.
## Cada rayo se guarda CACHE_SECONDS por amenaza (por dónde se la recuerda) y celda de CELL m: muchas
## consultas cercanas cuestan pocos rayos. El mundo puede cambiar (puertas, destrucción): por eso la
## caché caduca pronto.

const MAX_THREATS: int = 4
const CELL: float = 1.0
const CACHE_SECONDS: float = 2.0
const FULL_RANGE: float = 60.0
const ZERO_RANGE: float = 150.0
const EYE_HEIGHT: float = 1.6
const CHEST_HEIGHT: float = 1.2
const WORLD_LAYER_MASK: int = 1

## Rayos lanzados en total (medidas y pruebas).
var rays: int = 0
var _clock: SimulationClock
## clave (amenaza recordada + celda) -> [tick, visto (bool)].
var _cache: Dictionary = {}


func setup(clock: SimulationClock) -> void:
	_clock = clock


## Peligro conocido por `soldier` en `point` (0..1).
func danger(soldier: Soldier, point: Vector3) -> float:
	return danger_from(soldier.memory.strongest(MAX_THREATS), soldier.get_world_3d().direct_space_state, point)


## Lo mismo para una lista de amenazas (las de un soldado) y un espacio físico dado.
func danger_from(threats: Array[ThreatRecord], space: PhysicsDirectSpaceState3D, point: Vector3) -> float:
	var safe := 1.0
	for record in threats:
		var reach := _range_factor(GroundMath.flat_distance(record.last_position, point))
		if reach <= 0.0 or record.confidence <= 0.0:
			continue
		if _sees(record, space, point):
			safe *= 1.0 - clampf(record.confidence * reach, 0.0, 1.0)
	return 1.0 - safe


## Cuántas de las amenazas recordadas ven el punto (para la vista y las pruebas).
func seen_by(threats: Array[ThreatRecord], space: PhysicsDirectSpaceState3D, point: Vector3) -> int:
	var count := 0
	for record in threats:
		count += 1 if _sees(record, space, point) else 0
	return count


static func _range_factor(distance: float) -> float:
	if distance <= FULL_RANGE:
		return 1.0
	return clampf(1.0 - (distance - FULL_RANGE) / (ZERO_RANGE - FULL_RANGE), 0.0, 1.0)


func _sees(record: ThreatRecord, space: PhysicsDirectSpaceState3D, point: Vector3) -> bool:
	var key := "%s|%s|%s" % [record.key, _cell(record.last_position), _cell(point)]
	var tick := _clock.tick if _clock != null else 0
	var cached: Array = _cache.get(key, [])
	if not cached.is_empty() and tick - int(cached[0]) < roundi(CACHE_SECONDS * SimulationClock.TICKS_PER_SECOND):
		return cached[1]
	var from := record.last_position + Vector3.UP * EYE_HEIGHT
	var to := point + Vector3.UP * CHEST_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_LAYER_MASK)
	var seen := space.intersect_ray(query).is_empty()
	rays += 1
	_cache[key] = [tick, seen]
	return seen


static func _cell(point: Vector3) -> Vector3i:
	return Vector3i(floori(point.x / CELL), floori(point.y / CELL), floori(point.z / CELL))


func _physics_process(_delta: float) -> void:
	# Limpia la caché caducada cada pocos segundos (no crece sin fin).
	var limit := roundi(CACHE_SECONDS * SimulationClock.TICKS_PER_SECOND)
	if _clock == null or _clock.tick % (limit * 4) != 0:
		return
	for key: String in _cache.keys():
		if _clock.tick - int(_cache[key][0]) >= limit:
			_cache.erase(key)
