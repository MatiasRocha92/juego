class_name DebrisEvasion
extends Node

## JUG-115 (D307): reflejo de apartarse de lo que se derrumba. Nadie es tan rápido como para
## apartarse antes del primer golpe; lo que sí hace un soldado es, en el momento en que ve caer algo
## encima o al lado (justo después de la explosión), salir corriendo hacia fuera. Así el primer
## trozo puede alcanzarle, pero no se queda debajo de lo que sigue cayendo.
## - Reacciona REACTION_SECONDS después de tener algo cayendo encima.
## - Cada CHECK_TICKS mira los cuerpos de escombro que caen (StructureService.falling_debris).
## - Peligro: la caja del cuerpo en planta, ensanchada MARGIN m y desplazada lo que va a recorrer de
##   lado en DRIFT_SECONDS, si el soldado está por debajo de su parte alta.
## - Huye en la dirección que le aleja del centro de la caja (o la más parecida transitable) hasta
##   ESCAPE_CLEARANCE m fuera de ella; orden autónoma de moverse corriendo.
## - Quien tiene una orden del jugador en curso la sigue (el jugador manda); quien está herido en el
##   suelo, rendido o muerto no se mueve. Tras apartarse no vuelve a hacerlo en COOLDOWN_SECONDS.

const CHECK_TICKS: int = 2
## Tiempo de reacción: desde que tiene algo cayendo encima hasta que echa a correr. Lo que ya venía
## hacia él le alcanza; se aparta de lo que sigue cayendo.
const REACTION_SECONDS: float = 0.4
const MARGIN: float = 1.0
const DRIFT_SECONDS: float = 0.6
const ESCAPE_CLEARANCE: float = 1.5
const MAX_ESCAPE: float = 9.0
const COOLDOWN_SECONDS: float = 1.5
const MAX_SNAP: float = 1.5
## Giros (grados) de la dirección de huida que se prueban, en orden.
const TURNS: Array[float] = [0.0, 40.0, -40.0, 80.0, -80.0, 120.0, -120.0]
const TEXT_EVADE: String = "[ESCOMBRO] %s se aparta de lo que cae"

var enabled: bool = true
var disabled_factions: Array[String] = []
## Para pruebas: veces que alguien se apartó, y adónde va cada uno.
var evade_count: int = 0
var evade_target: Dictionary = {}
var _dispatcher: CommandDispatcher
var _clock: SimulationClock
var _structures: StructureService
var _map: RID
var _soldiers: Array[Soldier] = []
var _next_tick: Dictionary = {}
## entity_id -> tick en que vio caer algo encima (reacciona REACTION_SECONDS después).
var _seen_tick: Dictionary = {}


## `soldiers`: la lista de soldados del laboratorio (se comparte: los que se añadan después cuentan).
func setup(dispatcher: CommandDispatcher, clock: SimulationClock, structures: StructureService, soldiers: Array[Soldier]) -> void:
	_dispatcher = dispatcher
	_clock = clock
	_structures = structures
	_soldiers = soldiers


func set_navigation_map(map: RID) -> void:
	_map = map


func _physics_process(_delta: float) -> void:
	if not enabled or _clock == null or _structures == null or not _map.is_valid() or _clock.tick % CHECK_TICKS != 0:
		return
	var zones := _danger_zones()
	if zones.is_empty():
		_seen_tick.clear()
		return
	for soldier in _soldiers:
		if not is_instance_valid(soldier) or not soldier.is_capable() or soldier.surrendered or soldier.is_aboard() \
				or soldier.faction_id in disabled_factions or _clock.tick < int(_next_tick.get(soldier.entity_id, 0)):
			continue
		var zone := _zone_over(zones, soldier)
		if zone.size == Vector3.ZERO or _dispatcher.has_player_order(soldier.entity_id):
			_seen_tick.erase(soldier.entity_id)
			continue
		if not _seen_tick.has(soldier.entity_id):
			_seen_tick[soldier.entity_id] = _clock.tick
		if _clock.tick - int(_seen_tick[soldier.entity_id]) >= roundi(REACTION_SECONDS * SimulationClock.TICKS_PER_SECOND):
			_seen_tick.erase(soldier.entity_id)
			_evade(soldier, zone)


## Cajas de peligro de los cuerpos que caen, en el mundo (en planta ya ensanchadas y desplazadas).
func _danger_zones() -> Array[AABB]:
	var zones: Array[AABB] = []
	for body in _structures.falling_debris():
		var bounds := StructureService.loose_bounds(body)
		var drift := Vector3(body.linear_velocity.x, 0.0, body.linear_velocity.z) * DRIFT_SECONDS
		var moved := AABB(bounds.position + drift, bounds.size).merge(bounds)
		zones.append(moved.grow(MARGIN))
	return zones


## La zona que tiene encima o al lado el soldado (una caja vacía si ninguna).
func _zone_over(zones: Array[AABB], soldier: Soldier) -> AABB:
	var feet := soldier.global_position
	for zone in zones:
		var inside := feet.x >= zone.position.x and feet.x <= zone.end.x and feet.z >= zone.position.z and feet.z <= zone.end.z
		if inside and feet.y < zone.end.y:
			return zone
	return AABB()


func _evade(soldier: Soldier, zone: AABB) -> void:
	var feet := soldier.global_position
	var center := zone.get_center()
	var away := Vector3(feet.x - center.x, 0.0, feet.z - center.z)
	if away.length() < 0.05:
		away = soldier.get_facing() * -1.0
		away.y = 0.0
	away = away.normalized()
	for turn in TURNS:
		var direction := away.rotated(Vector3.UP, deg_to_rad(turn))
		var distance := minf(_exit_distance(feet, direction, zone) + ESCAPE_CLEARANCE, MAX_ESCAPE)
		var wanted := feet + direction * distance
		var point := NavigationServer3D.map_get_closest_point(_map, wanted)
		if GroundMath.flat_distance(point, wanted) > MAX_SNAP or not FormationPlanner.is_reachable(_map, feet, point):
			continue
		if _inside_flat(zone, point):
			continue
		var command := _dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID, soldier.faction_id,
			[soldier.entity_id] as Array[String], point)
		command.parameters = {Command.SPRINT_PARAMETER: true}
		if _dispatcher.submit(command).accepted_actor_ids.is_empty():
			return
		evade_target[soldier.entity_id] = point
		evade_count += 1
		_next_tick[soldier.entity_id] = _clock.tick + roundi(COOLDOWN_SECONDS * SimulationClock.TICKS_PER_SECOND)
		_dispatcher.notify(TEXT_EVADE % soldier.entity_id)
		return


## Cuánto hay que andar desde `from` en `direction` (en planta) para salir de la caja.
static func _exit_distance(from: Vector3, direction: Vector3, zone: AABB) -> float:
	var best := INF
	for axis in [0, 2]:
		var d: float = direction[axis]
		if absf(d) < 0.001:
			continue
		var edge: float = zone.end[axis] if d > 0.0 else zone.position[axis]
		best = minf(best, (edge - from[axis]) / d)
	return maxf(0.0, best) if best < INF else 0.0


static func _inside_flat(zone: AABB, point: Vector3) -> bool:
	return point.x > zone.position.x and point.x < zone.end.x and point.z > zone.position.z and point.z < zone.end.z
