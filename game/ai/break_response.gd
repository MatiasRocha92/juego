class_name BreakResponse
extends Node

## F6-6 (D278): qué hace un soldado con la moral quebrada (MoraleService.broke). Si tiene una orden
## del jugador, la cumple (el jugador manda: memoria de control). Si no:
## - **Retirada:** busca, entre RETREAT_DIRECTIONS direcciones a RETREAT_DISTANCES m, el punto
##   transitable con menos peligro conocido (ThreatMap, solo lo que él recuerda), y a igualdad el
##   más lejano de las amenazas; si el peligro allí es menor que SAFE_DANGER, va corriendo (orden
##   autónoma). Lo reintenta cada CHECK_SECONDS mientras siga quebrado y en peligro.
## - **Rendición:** si no hay adónde retirarse (o ya no le queda) y ve a un enemigo a menos de
##   SURRENDER_DISTANCE sin ningún compañero capaz a menos de ALONE_RADIUS, se rinde: se para, baja
##   el arma (alto el fuego) y queda `Soldier.surrendered` (no acepta órdenes y nadie le ataca).
##   Es definitivo. Aviso «[MORAL] … se rinde».
## Al rehacerse (MoraleService.rallied) deja de retirarse; vuelve a lo suyo.

const CHECK_SECONDS: float = 1.0
const RETREAT_DIRECTIONS: int = 12
const RETREAT_DISTANCES: Array[float] = [12.0, 20.0, 30.0]
const SAFE_DANGER: float = 0.5
## Ya en un sitio así de seguro no hace falta moverse.
const SAFE_HERE: float = 0.2
const SURRENDER_DISTANCE: float = 20.0
const ALONE_RADIUS: float = 15.0
const MAX_SNAP: float = 2.0
const SEARCH_POINTS: int = 3
const AWAY_DOT: float = 0.3
const TEXT_RETREAT: String = "[MORAL] %s se retira (peligro %.2f → %.2f)"
const TEXT_SURRENDER: String = "[MORAL] %s se rinde"

var enabled: bool = true
## Para pruebas: veces que alguien se retiró / se rindió.
var retreat_count: int = 0
var surrender_count: int = 0
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _clock: SimulationClock
var _threat_map: ThreatMap
var _map: RID
## entity_id -> Soldier quebrados que se vigilan.
var _broken: Dictionary = {}
## JUG-318: quebrados que esperan su turno: se atiende a uno por paso (una explosión quiebra a varios a la vez).
var _waiting: Array[Soldier] = []
## La búsqueda en marcha (una a la vez), de a SEARCH_POINTS puntos por paso: entera costaba 20 ms.
var _search: RetreatSearch
## entity_id -> punto al que se retira.
var retreat_target: Dictionary = {}


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, clock: SimulationClock, threat_map: ThreatMap,
		morale: MoraleService) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_clock = clock
	_threat_map = threat_map
	morale.broke.connect(_on_broke)
	morale.rallied.connect(_on_rallied)


func set_navigation_map(map: RID) -> void:
	_map = map


func is_retreating(entity_id: String) -> bool:
	return retreat_target.has(entity_id)


func _on_broke(soldier: Soldier) -> void:
	_broken[soldier.entity_id] = soldier
	_wait_turn(soldier)


func _on_rallied(soldier: Soldier) -> void:
	_broken.erase(soldier.entity_id)
	retreat_target.erase(soldier.entity_id)


func _physics_process(_delta: float) -> void:
	if not enabled or _clock == null:
		return
	if _clock.tick % roundi(CHECK_SECONDS * SimulationClock.TICKS_PER_SECOND) == 0:
		_check_all()
	if _search != null:
		_continue_search()
		return
	while not _waiting.is_empty():
		var next: Variant = _waiting.pop_front()
		if is_instance_valid(next) and _broken.has((next as Soldier).entity_id):
			_respond(next)
			return


func _wait_turn(soldier: Soldier) -> void:
	if not _waiting.has(soldier) and (_search == null or _search.soldier != soldier):
		_waiting.append(soldier)


func _check_all() -> void:
	for entity_id: String in _broken.keys():
		var soldier := _broken[entity_id] as Soldier
		if not is_instance_valid(soldier) or not soldier.is_capable() or soldier.surrendered:
			_broken.erase(entity_id)
			retreat_target.erase(entity_id)
			continue
		_wait_turn(soldier)


func _respond(soldier: Soldier) -> void:
	if not _can_respond(soldier):
		return
	var threats := soldier.memory.strongest(ThreatMap.MAX_THREATS)
	if threats.is_empty():
		return
	var space := soldier.get_world_3d().direct_space_state
	var here := _threat_map.danger_from(threats, space, soldier.global_position)
	var moving_away := retreat_target.has(soldier.entity_id) and soldier.locomotion.is_moving
	if moving_away:
		return
	if here <= SAFE_HERE:
		retreat_target.erase(soldier.entity_id)
		return
	_search = RetreatSearch.new(soldier, threats)
	_search.here = here


func _continue_search() -> void:
	var soldier := _search.soldier
	# Mientras buscaba cayó, se rehízo o el jugador le dio una orden: ya no hace falta.
	if not is_instance_valid(soldier) or not _can_respond(soldier) or not _broken.has(soldier.entity_id):
		_search = null
		return
	var space := soldier.get_world_3d().direct_space_state
	for k in SEARCH_POINTS:
		if not _search.is_done():
			_advance(_search, space)
	if _search.is_done():
		var search := _search
		_search = null
		_decide(soldier, search, space)


func _can_respond(soldier: Soldier) -> bool:
	return enabled and _map.is_valid() and soldier.is_capable() and not soldier.surrendered \
		and not _dispatcher.has_player_order(soldier.entity_id)


## Con el mejor punto ya elegido: se va, o si no hay adónde, quizá se rinde.
func _decide(soldier: Soldier, search: RetreatSearch, space: PhysicsDirectSpaceState3D) -> void:
	var spot := search.best
	var here := search.here
	if spot.is_finite():
		var after := _threat_map.danger_from(search.threats, space, spot)
		if after < SAFE_DANGER and after < here:
			var command := _dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID, soldier.faction_id,
				[soldier.entity_id] as Array[String], spot)
			command.parameters = {Command.SPRINT_PARAMETER: true}
			var result := _dispatcher.submit(command)
			if not result.accepted_actor_ids.is_empty():
				retreat_target[soldier.entity_id] = spot
				retreat_count += 1
				_dispatcher.notify(TEXT_RETREAT % [soldier.entity_id, here, after])
				return
	if _should_surrender(soldier):
		_surrender(soldier)


## Punto de retirada (también el del repliegue que ordena el jugador, JUG-302): el de menos peligro conocido; a igualdad, el más lejos de las amenazas.
## Con `only_away`, solo hacia el lado contrario de la amenaza más fuerte.
func retreat_spot(soldier: Soldier, threats: Array[ThreatRecord], space: PhysicsDirectSpaceState3D, only_away: bool = false) -> Vector3:
	var search := RetreatSearch.new(soldier, threats, only_away)
	while not search.is_done():
		_advance(search, space)
	return search.best


## JUG-318: mira el siguiente punto de la búsqueda (el del suelo transitable más cercano cuesta 0,45 ms).
func _advance(search: RetreatSearch, space: PhysicsDirectSpaceState3D) -> void:
	var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * (search.next / RETREAT_DISTANCES.size()) / RETREAT_DIRECTIONS)
	var distance := RETREAT_DISTANCES[search.next % RETREAT_DISTANCES.size()]
	search.next += 1
	var origin := search.origin
	var threats := search.threats
	if search.only_away and direction.dot(GroundMath.flat(origin - threats[0].last_position).normalized()) < AWAY_DOT:
		return
	var wanted := origin + direction * distance
	var point := NavigationServer3D.map_get_closest_point(_map, wanted)
	if GroundMath.flat_distance(point, wanted) > MAX_SNAP:
		return
	var danger := _threat_map.danger_from(threats, space, point)
	var far := INF
	for record in threats:
		far = minf(far, GroundMath.flat_distance(point, record.last_position))
	# El camino, lo más caro, solo si el punto mejora al mejor: el elegido es el mismo.
	if (danger < search.danger - 0.05 or (absf(danger - search.danger) <= 0.05 and far > search.far)) \
			and FormationPlanner.is_reachable(_map, origin, point):
		search.best = point
		search.danger = danger
		search.far = far


## Búsqueda de un punto de retirada, repartida en varios pasos.
class RetreatSearch extends RefCounted:
	var soldier: Soldier
	var threats: Array[ThreatRecord]
	var only_away: bool
	var origin: Vector3
	## Peligro donde está, al empezar.
	var here: float = 0.0
	var next: int = 0
	var best := Vector3.INF
	var danger: float = INF
	var far: float = -INF

	func _init(who: Soldier, from: Array[ThreatRecord], away: bool = false) -> void:
		soldier = who
		threats = from
		only_away = away
		origin = who.global_position

	func is_done() -> bool:
		return next >= RETREAT_DIRECTIONS * RETREAT_DISTANCES.size()


func _should_surrender(soldier: Soldier) -> bool:
	var enemy_close := false
	for record in soldier.memory.visible_records():
		var enemy := _registry.get_entity(record.entity_id) as Soldier
		if enemy != null and enemy.is_capable() and not enemy.surrendered \
				and enemy.global_position.distance_to(soldier.global_position) <= SURRENDER_DISTANCE:
			enemy_close = true
	if not enemy_close:
		return false
	for other in _registry.soldiers():
		if other != soldier and other.faction_id == soldier.faction_id and other.is_capable() and not other.surrendered \
				and other.global_position.distance_to(soldier.global_position) <= ALONE_RADIUS:
			return false
	return true


func _surrender(soldier: Soldier) -> void:
	soldier.surrendered = true
	soldier.fire_stance = Soldier.FireStance.HOLD_FIRE
	soldier.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	soldier.locomotion.stop(OrderOutcome.Kind.CANCELLED)
	soldier.watch_point = Vector3.INF
	_broken.erase(soldier.entity_id)
	retreat_target.erase(soldier.entity_id)
	surrender_count += 1
	_dispatcher.notify(TEXT_SURRENDER % soldier.entity_id)
