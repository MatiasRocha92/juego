class_name DefenderRetreat
extends Node

## JUG-081 (D268): repliegue de los defensores de una casa. Tras cada barrido, un defensor
## (`watch_point`, sin orden del jugador, parado) se repliega a otra habitación de la casa si:
## - cayó un compañero de su habitación hace menos de ALLY_DOWN_SECONDS y sabe de enemigos dentro, o
## - ve dentro de la casa más enemigos de los que son ellos en su habitación (superado en número).
## No se repliega si ve a un enemigo en su propia habitación: dar la espalda a quien ya está dentro es
## morir; ahí pelea.
## Solo usa lo que sabe (sus registros con identidad en ThreatMemory, donde los vio por última vez;
## nunca dónde están ahora). A dónde: una habitación de la misma casa a la que se llega sin pasar por
## habitaciones donde sabe de enemigos, sin enemigos conocidos; mejor más lejos de ellos (en portales)
## y en una planta más alta. Ahí defiende la entrada por la que llega (OCCUPY_COVER_LINE propio con
## DEFEND_PARAMETER, DEFEND_ROOM_PARAMETER y WATCH_KEYS_PARAMETER), a paso táctico.
## Como mucho MAX_RETREATS veces cada uno y no antes de COOLDOWN_SECONDS desde el último.

signal retreated(entity_id: String, from_room: String, to_room: String)

const ALLY_DOWN_SECONDS: float = 4.0
const COOLDOWN_SECONDS: float = 8.0
const MAX_RETREATS: int = 2
## Puntos por portal de distancia a la habitación con enemigos más cercana, y por planta de más.
const DISTANCE_SCORE: float = 1.0
const LEVEL_SCORE: float = 0.75
## Desempate: puntos por metro de distancia (en planta) a donde vio a los enemigos.
const METRE_SCORE: float = 0.05
const RETREAT_TEXT: String = "[DEF] %s se repliega de %s a %s (%s)"

## Apagado en las pruebas que necesitan defensores quietos.
var enabled: bool = true
## Repliegues ordenados (pruebas y medidas).
var retreat_count: int = 0
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _clock: SimulationClock
## "building_id|room_id" -> tick en que cayó allí un defensor.
var _room_down: Dictionary = {}
## entity_id -> repliegues y tick del último.
var _retreats: Dictionary = {}
var _last_tick: Dictionary = {}
## entity_id -> command_id de su orden de repliegue.
var _retreat_orders: Dictionary = {}


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, perception: PerceptionService,
		clock: SimulationClock) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_clock = clock
	perception.scanned.connect(_on_scanned)


## Va camino de la habitación a la que se repliega (su orden de repliegue sigue en curso). Mientras,
## AutonomousFire no le da una orden de atacar: le cancelaba el repliegue y se quedaba disparando.
func is_retreating(entity_id: String) -> bool:
	return _retreat_orders.has(entity_id) and _dispatcher.current_order(entity_id) == _retreat_orders[entity_id]


func register(soldier: Soldier) -> void:
	soldier.health.incapacitated.connect(func(_event: DamageEvent) -> void: _on_down(soldier))


func _on_down(soldier: Soldier) -> void:
	if not soldier.watch_point.is_finite():
		return
	var building := _building_of(soldier.global_position)
	if building != null:
		_room_down[_room_key(building, building.room_at(soldier.global_position))] = _clock.tick


func _on_scanned(observer: Soldier) -> void:
	if not enabled or not observer.is_capable() or not observer.watch_point.is_finite() or observer.is_recovering() \
			or observer.locomotion.is_moving or observer.posture.stays_down() \
			or _dispatcher.has_player_order(observer.entity_id):
		return
	var id := observer.entity_id
	var ticks := SimulationClock.TICKS_PER_SECOND
	if int(_retreats.get(id, 0)) >= MAX_RETREATS \
			or (_last_tick.has(id) and _clock.tick - int(_last_tick[id]) < roundi(COOLDOWN_SECONDS * ticks)):
		return
	var building := _building_of(observer.global_position)
	if building == null:
		return
	var room := building.room_at(observer.global_position)
	if room == Building.OUTSIDE or room.is_empty():
		return
	var enemy_rooms: Dictionary = {}
	var enemy_points: Array[Vector3] = []
	var seen_inside := 0
	for record in observer.memory.records():
		if record.entity_id.is_empty():
			continue
		var enemy := _registry.get_entity(record.entity_id) as Soldier
		if enemy == null or not enemy.is_capable():
			continue
		var where := building.room_at(record.last_position)
		if where == Building.OUTSIDE or where.is_empty():
			continue
		if record.is_visible and where == room:
			return
		enemy_rooms[where] = true
		enemy_points.append(record.last_position)
		if record.is_visible:
			seen_inside += 1
	if enemy_rooms.is_empty():
		return
	var mates := _mates_in(observer, building, room)
	var reason := ""
	var down_tick: int = _room_down.get(_room_key(building, room), -1)
	if down_tick >= 0 and _clock.tick - down_tick <= roundi(ALLY_DOWN_SECONDS * ticks):
		reason = "cayó un compañero de su habitación"
	elif seen_inside > mates:
		reason = "ve %d enemigos dentro y son %d" % [seen_inside, mates]
	if reason.is_empty():
		return
	var fallback := _fallback(building, room, enemy_rooms, enemy_points)
	if fallback.is_empty():
		return
	var command := _dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, Command.AUTONOMOUS_ISSUER_ID,
		observer.faction_id, [id] as Array[String], building.to_global(building.room(fallback["room"]).bounds.get_center()))
	command.parameters = {Command.DEFEND_PARAMETER: true, Command.DEFEND_ROOM_PARAMETER: fallback["room"],
		Command.WATCH_KEYS_PARAMETER: fallback["keys"], Command.GAIT_PARAMETER: Command.GAIT_TACTICAL}
	var result := _dispatcher.submit(command)
	if result.accepted_actor_ids.is_empty():
		_last_tick[id] = _clock.tick
		return
	_retreat_orders[id] = command.command_id
	_retreats[id] = int(_retreats.get(id, 0)) + 1
	_last_tick[id] = _clock.tick
	retreat_count += 1
	_dispatcher.notify(RETREAT_TEXT % [id, building.display_name_of(room), building.display_name_of(fallback["room"]), reason])
	retreated.emit(id, room, fallback["room"])


## Capaces del bando de `soldier` que están en `room` (él incluido).
func _mates_in(soldier: Soldier, building: Building, room: String) -> int:
	var count := 0
	for other in _registry.soldiers():
		if other.faction_id == soldier.faction_id and other.is_capable() \
				and building.room_at(other.global_position) == room:
			count += 1
	return count


## A dónde se repliega desde `room` sabiendo de enemigos en `enemy_rooms` (vistos por última vez en
## `enemy_points`): {room, keys} o {} si no hay. Búsqueda por portales que se pueden pasar sin entrar
## en habitaciones con enemigos ni salir. Vale una habitación al menos tan lejos (en portales) de los
## enemigos como la suya; a igualdad, la más alejada en metros de donde los vio.
func _fallback(building: Building, room: String, enemy_rooms: Dictionary, enemy_points: Array[Vector3]) -> Dictionary:
	var came_by := {room: ""}
	var frontier: Array[String] = [room]
	var reachable: Array[String] = []
	while not frontier.is_empty():
		var next: Array[String] = []
		for current in frontier:
			for portal_id in building.portals_of(current):
				var beyond := building.other_side(portal_id, current)
				if not building.portal(portal_id).passable or beyond == Building.OUTSIDE or came_by.has(beyond) \
						or enemy_rooms.has(beyond):
					continue
				came_by[beyond] = portal_id
				next.append(beyond)
				reachable.append(beyond)
		frontier = next
	var best := ""
	var best_score := -INF
	for candidate in reachable:
		var score := _enemy_distance(building, candidate, enemy_rooms) * DISTANCE_SCORE \
			+ (building.room(candidate).level - building.room(room).level) * LEVEL_SCORE \
			+ _metres_from(building.to_global(building.room(candidate).bounds.get_center()), enemy_points) * METRE_SCORE
		if score > best_score:
			best_score = score
			best = candidate
	if best.is_empty() or _enemy_distance(building, best, enemy_rooms) < _enemy_distance(building, room, enemy_rooms):
		return {}
	var entry: String = came_by[best]
	var key := ("stairs:" if building.portal(entry).kind == Building.PortalKind.STAIRS else "portal:") + entry
	return {"room": best, "keys": [key] as Array[String]}


## Distancia en planta de `point` al más cercano de `points`.
static func _metres_from(point: Vector3, points: Array[Vector3]) -> float:
	var best := INF
	for other in points:
		best = minf(best, GroundMath.flat_distance(point, other))
	return best if best < INF else 0.0


## Portales (que se pueden pasar) de `room` a la habitación con enemigos más cercana.
static func _enemy_distance(building: Building, room: String, enemy_rooms: Dictionary) -> float:
	var best := INF
	for enemy_room: String in enemy_rooms:
		if enemy_room == room:
			return 0.0
		var route := building.room_route(room, enemy_room)
		if not route.is_empty():
			best = minf(best, route.size())
	return best if best < INF else 10.0


func _building_of(point: Vector3) -> Building:
	for building in _dispatcher.buildings:
		if building.contains(point):
			return building
	return null


static func _room_key(building: Building, room: String) -> String:
	return "%s|%s" % [building.building_id, room]
