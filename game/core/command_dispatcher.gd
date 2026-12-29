class_name CommandDispatcher
extends Node

## Única puerta de entrada de órdenes de una batalla. Valida cada comando, lo aplica a las
## unidades que lo aceptan y registra el resultado. Nunca mueve unidades por su cuenta.

signal command_resolved(result: CommandResult)
signal message(text: String)

const MAX_TARGET_OFFSET: float = 0.75
## JUG-295: en un mapa plano el navmesh queda justo 0,5 m sobre el suelo: con 0,5 un punto a −0,0001 se rechazaba.
const MAX_TARGET_HEIGHT_OFFSET: float = 0.55
const HISTORY_LIMIT: int = 200
const MAX_IDS_IN_SUMMARY: int = 4
## Finales que se resumen sin listar IDs: son el resultado esperado.
const QUIET_OUTCOMES: Array[OrderOutcome.Kind] = [OrderOutcome.Kind.ARRIVED, OrderOutcome.Kind.TARGET_DOWN,
	OrderOutcome.Kind.FINISHED]
const DEFAULT_SUPPRESS_SECONDS: float = 8.0
## JUG-077 (D264): veces que un defensor bloqueado de camino a su puesto lo vuelve a intentar.
const DEFEND_RETRIES: int = 3
## JUG-321: y las de quien va a un refugio: a la puerta, en la trinchera angosta, se llega en fila.
const SHELTER_RETRIES: int = 6
const MAX_SUPPRESS_SECONDS: float = 60.0

var history: Array[CommandResult] = []
## D142: turnos de salida de los que reciben a la vez una orden de moverse (opcional).
var traffic: TrafficCoordinator
## JUG-038: edificios del mapa, para agruparse dentro de sus habitaciones (los pone el laboratorio).
var buildings: Array[Building] = []
var _registry: EntityRegistry
var _clock: SimulationClock
var _cover: CoverService
var _squad: SquadController
var _bounds: BoundingAdvance
var _care: CasualtyCare
## JUG-040 (D224): entrar despejando (lo pone el laboratorio con edificios, `set_clearing`).
var _clearing: RoomClearing
## JUG-055 (D239): curación de un herido capaz (`set_buddy_aid`).
var _buddy: BuddyAid
## JUG-302: granadas por orden (`set_grenade_orders`).
var _throws: GrenadeOrders
var _map: RID
## Forma de las rutas (D143); se crea con el navmesh.
var _routes: RouteShaper
var _navigation_ready: bool = false
var _last_number: int = 0
var _processed_ids: Dictionary = {}
## Órdenes con unidades aún en curso: command_id -> {kind, issuer, quiet, pending: {id: true},
## outcomes: {Kind: [ids]}}.
var _open_orders: Dictionary = {}
## Última orden aceptada por cada unidad en curso. Un avance por saltos no está aquí: sus
## unidades tienen aquí el paso en curso, y el avance lo cierra BoundingAdvance.
var _order_by_actor: Dictionary = {}
## JUG-077 (D264): defender un edificio: entity_id -> {position, speed, left}: el puesto al que va y
## los reintentos que le quedan si la marcha se bloquea (en la escalera, detrás de un compañero).
var _defend_moves: Dictionary = {}
## F6-3 (D275): mapa de amenaza para las rutas de flanqueo (null: siempre la ruta directa).
var threat_map: ThreatMap
## Último plan de flanqueo por soldado (entity_id -> FlankRouter.Plan), para pruebas y depuración.
var flank_plans: Dictionary = {}
const FLANK_TEXT: String = "[FLANCO] %s rodea la zona batida (%s)"


func setup(registry: EntityRegistry, clock: SimulationClock, cover: CoverService = null,
		squad: SquadController = null, bounds: BoundingAdvance = null, care: CasualtyCare = null) -> void:
	_registry = registry
	_clock = clock
	_cover = cover
	_squad = squad
	_bounds = bounds
	if bounds != null:
		bounds.member_finished.connect(_close_member)
	_care = care
	if care != null:
		care.member_finished.connect(_close_member)


## JUG-055 (D239): curación de un herido capaz (la orden TREAT sobre él va aquí).
func set_buddy_aid(aid: BuddyAid) -> void:
	_buddy = aid
	aid.member_finished.connect(_close_member)


func set_clearing(clearing: RoomClearing) -> void:
	_clearing = clearing
	clearing.member_finished.connect(_close_member)


func set_grenade_orders(throws: GrenadeOrders) -> void:
	_throws = throws
	throws.member_finished.connect(_close_member)


func set_navigation_map(map: RID) -> void:
	_map = map
	_routes = RouteShaper.new(map, _cover)
	_navigation_ready = true


func watch_unit(unit: Soldier) -> void:
	unit.order_finished.connect(_on_order_finished)


func create_command(kind: Command.Kind, issuer_id: String, faction_id: String,
		actor_ids: Array[String], target_position: Vector3 = Vector3.ZERO, target_entity_id: String = "") -> Command:
	_last_number += 1
	var command := Command.new()
	command.command_id = "CMD-%04d" % _last_number
	command.issuer_id = issuer_id
	command.faction_id = faction_id
	command.issued_tick = _clock.tick
	command.actor_ids.assign(actor_ids)
	command.kind = kind
	command.target_position = target_position
	command.target_entity_id = target_entity_id
	return command


func submit(command: Command) -> CommandResult:
	var result := CommandResult.new()
	result.command_id = command.command_id
	result.kind = command.kind_name()
	result.issuer_id = command.issuer_id
	result.target_entity_id = command.target_entity_id

	if _processed_ids.has(command.command_id):
		result.reason = "comando duplicado: ya se procesó"
		for actor_id in command.actor_ids:
			result.reject(actor_id, "comando duplicado")
		return _record(result, command.is_quiet())
	_processed_ids[command.command_id] = true

	if command.actor_ids.is_empty():
		result.reason = "sin unidades seleccionadas"
		return _record(result, command.is_quiet())
	if not _navigation_ready:
		for actor_id in command.actor_ids:
			result.reject(actor_id, "la navegación todavía no está lista")
		return _record(result, command.is_quiet())

	var actors := _resolve_actors(command, result)
	# JUG-077: una orden que no se dan a sí mismos borra la entrada que vigilaban (defender la casa
	# la vuelve a poner).
	if command.issuer_id != Command.AUTONOMOUS_ISSUER_ID:
		for unit in actors:
			unit.watch_point = Vector3.INF
	# JUG-174 (D381): solo una marcha que ordenó el jugador puede entrar en un campo minado marcado.
	for unit in actors:
		unit.locomotion.minefield_pass = command.kind == Command.Kind.MOVE and command.issuer_id != Command.AUTONOMOUS_ISSUER_ID
	if not actors.is_empty():
		match command.kind:
			Command.Kind.MOVE:
				_apply_move(command, actors, result)
			Command.Kind.STOP:
				_apply_stop(actors, result)
			Command.Kind.DIVE:
				_apply_dive(actors, result)
			Command.Kind.ATTACK:
				_apply_attack(command, actors, result)
			Command.Kind.TAKE_COVER:
				_apply_take_cover(command, actors, result)
			Command.Kind.SET_FIRE_STANCE:
				_apply_fire_stance(command, actors, result)
			Command.Kind.OCCUPY_COVER_LINE:
				_apply_occupy_cover_line(command, actors, result)
			Command.Kind.SUPPRESS:
				_apply_suppress(command, actors, result)
			Command.Kind.ADVANCE_BY_BOUNDS:
				_apply_advance_by_bounds(command, actors, result)
			Command.Kind.CPR:
				_apply_aid(command, actors, result, CasualtyCare.Kind.CPR)
			Command.Kind.TREAT:
				_apply_aid(command, actors, result, CasualtyCare.Kind.TREAT)
			Command.Kind.EVACUATE:
				_apply_aid(command, actors, result, CasualtyCare.Kind.EVACUATE)
			Command.Kind.THROW:
				_apply_throw(command, actors, result)
	return _record(result, command.is_quiet())


## La unidad tiene en curso una orden que no se dio a sí misma, o está en un avance por
## saltos, o atiende a un herido (aunque se lo mandara a sí misma, D101) o cubre con fuego a
## quien lo atiende (D104): la IA no la interrumpe.
func has_player_order(entity_id: String) -> bool:
	if _care != null and (_care.is_caring(entity_id) or _care.is_covering(entity_id)):
		return true
	if _bounds != null and _bounds.is_advancing(entity_id):
		return true
	if _clearing != null and _clearing.is_clearing(entity_id):
		return true
	# JUG-055: quien cura a un compañero y el herido que espera o recibe la curación.
	if _buddy != null and _buddy.is_involved(entity_id):
		return true
	var command_id: String = _order_by_actor.get(entity_id, "")
	return _open_orders.has(command_id) and not _open_orders[command_id]["quiet"]


## La orden abierta que la unidad está cumpliendo ahora (su paso, si es parte de una orden de
## escuadrón), o "".
func current_order(entity_id: String) -> String:
	var command_id: String = _order_by_actor.get(entity_id, "")
	return command_id if _open_orders.has(command_id) and _open_orders[command_id]["pending"].has(entity_id) else ""


## Emisor de la orden en curso de la unidad (p. ej. `auto` si se la dio ella misma), o "".
func order_issuer(entity_id: String) -> String:
	var command_id: String = _order_by_actor.get(entity_id, "")
	return _open_orders[command_id]["issuer"] if _open_orders.has(command_id) else ""


## Tipo de la orden en curso de la unidad (`Command.kind_name()`, p. ej. «MOVE»), o "".
func order_kind(entity_id: String) -> String:
	var command_id: String = _order_by_actor.get(entity_id, "")
	return _open_orders[command_id]["kind"] if _open_orders.has(command_id) else ""


## ID de la orden en curso de la unidad, o "".
func order_id(entity_id: String) -> String:
	var command_id: String = _order_by_actor.get(entity_id, "")
	return command_id if _open_orders.has(command_id) else ""


## Mensaje para el registro que no proviene de un comando (p. ej., un clic fuera del terreno).
func notify(text: String) -> void:
	message.emit(text)


func _resolve_actors(command: Command, result: CommandResult) -> Array[Soldier]:
	var actors: Array[Soldier] = []
	var seen: Dictionary = {}
	for actor_id in command.actor_ids:
		if seen.has(actor_id):
			continue
		seen[actor_id] = true
		var unit := _registry.get_entity(actor_id) as Soldier
		if unit == null:
			result.reject(actor_id, "unidad desconocida")
		elif unit.faction_id != command.faction_id:
			result.reject(actor_id, "la unidad pertenece a otro bando")
		elif not unit.is_capable():
			result.reject(actor_id, "unidad abatida")
		elif unit.surrendered:
			result.reject(actor_id, "se ha rendido")
		elif unit.is_aboard():
			result.reject(actor_id, "va dentro de un vehículo")
		elif unit.vehicle_group != null and command.issuer_id == Command.AUTONOMOUS_ISSUER_ID:
			# JUG-258: recién bajado, lo conduce el grupo del vehículo (abanico, escolta, cubierta) hasta que el
			# jugador le dé una orden.
			result.reject(actor_id, "a cargo del grupo del vehículo")
		else:
			if unit.vehicle_group != null:
				unit.vehicle_group.call(&"remove", unit)
			actors.append(unit)
	actors.sort_custom(func(a: Soldier, b: Soldier) -> bool: return a.entity_id < b.entity_id)
	return actors


## JUG-038: dónde se agruparían `actors` con un clic en `point` (vista previa; no mueve nada).
## Vacío si no hay sitio para todos o no cae junto a una cobertura ni dentro de un edificio.
func gather_spots(actors: Array[Soldier], point: Vector3) -> Array[Vector3]:
	if not _navigation_ready:
		return []
	var space := get_viewport().find_world_3d().direct_space_state
	var others: Array[Vector3] = []
	for soldier in _registry.soldiers():
		if not actors.has(soldier):
			others.append(soldier.global_position)
			# D222: y su puesto, adonde vuelve (quien se asoma está lejos de él un momento).
			var held := _cover.held_by(soldier.entity_id) if _cover != null else null
			if held != null:
				others.append(held.position)
	return GatherPlanner.plan(_map, space, _cover, buildings, actors, point, actors.size(), others)


## JUG-320: soldados que no entraron en `building` porque ya está completo (con la orden que lo pedía). Quien escucha les busca
## otro sitio.
signal overflowed(command: Command, actor_ids: Array[String], building: Building)
const TEXT_FULL: String = "no entra: caben %d"


## Edificio con tope de gente al que va una orden dada en `point`, o null.
func _limited_building(point: Vector3) -> Building:
	for building in buildings:
		if building.capacity > 0 and building.contains(point):
			return building
	return null


## Soldados que ya están en `building` o van hacia él, sin contar a los de `actors`.
func occupants_of(building: Building, actors: Array[Soldier] = []) -> int:
	var count := 0
	for soldier in _registry.soldiers():
		if actors.has(soldier) or not is_instance_valid(soldier) or not soldier.is_inside_tree() or soldier.health.is_dead():
			continue
		if building.contains(soldier.global_position) or (soldier.locomotion.is_moving and building.contains(soldier.locomotion.target)):
			count += 1
	return count


func _fit_inside(command: Command, building: Building, actors: Array[Soldier], result: CommandResult) -> Array[Soldier]:
	var room := maxi(0, building.capacity - occupants_of(building, actors))
	if actors.size() <= room:
		return actors
	var sorted := actors.duplicate()
	var center := building.portal_center(building.portal_ids()[0])
	sorted.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var inside_a := building.contains(a.global_position)
		if inside_a != building.contains(b.global_position):
			return inside_a
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center))
	var left: Array[String] = []
	for k in range(room, sorted.size()):
		var unit: Soldier = sorted[k]
		result.reject(unit.entity_id, TEXT_FULL % building.capacity)
		left.append(unit.entity_id)
	sorted.resize(room)
	overflowed.emit.call_deferred(command, left, building)
	return sorted


## JUG-075: `point` (global) está dentro de un edificio.
func _inside_building(point: Vector3) -> bool:
	for building in buildings:
		if building.contains(point):
			return true
	return false


## D133: con `parameters["sprint"]` (doble clic derecho del jugador), corriendo. D134: con
## `parameters["precise"]`, llega al sitio justo.
func _apply_move(command: Command, actors: Array[Soldier], result: CommandResult) -> void:
	var speed := _speed_of(command)
	# JUG-320: en un refugio caben los que caben: entran los más cercanos; el resto, `overflowed`.
	var limited := _limited_building(command.target_position)
	if limited != null:
		actors = _fit_inside(command, limited, actors, result)
		if actors.is_empty():
			return
	# D134: al canto desde el que se asoma, al sitio justo.
	var arrive := Locomotion.PRECISE_ARRIVE_DISTANCE if command.parameters.get(Command.PRECISE_PARAMETER, false) == true \
		else Locomotion.ARRIVE_DISTANCE
	var requested := command.target_position
	var target := NavigationServer3D.map_get_closest_point(_map, requested)
	# JUG-038: agrupándose, el clic puede caer en la propia pared (la cámara la ve por encima).
	var gathered: Array[Vector3] = []
	if command.parameters.get(Command.GATHER_PARAMETER, false) == true or limited != null:
		gathered = gather_spots(actors, requested)
		if not gathered.is_empty():
			target = gathered[0]
	if gathered.is_empty() and (GroundMath.flat_distance(target, requested) > MAX_TARGET_OFFSET \
			or absf(target.y - requested.y) > MAX_TARGET_HEIGHT_OFFSET):
		for unit in actors:
			result.reject(unit.entity_id, "destino no transitable (obstáculo o fuera del mapa)")
		return

	var reachable: Array[Soldier] = []
	for unit in actors:
		if FormationPlanner.is_reachable(_map, unit.global_position, target):
			reachable.append(unit)
		else:
			result.reject(unit.entity_id, "no hay ruta hasta el destino")
	if reachable.is_empty():
		return
	if _start_clearing(command, reachable, result):
		return

	var facing := _routes.facing(reachable, target)
	var slots: Array[Vector3] = gathered if gathered.size() == reachable.size() else ([] as Array[Vector3])
	if slots.is_empty() and not gathered.is_empty():
		slots = gather_spots(reachable, requested)
	var gather_slots := not slots.is_empty()
	if slots.is_empty():
		slots = FormationPlanner.plan(_map, target, facing, reachable.size())
	# JUG-075 (D259): agrupándose dentro de un edificio, cada uno al hueco que no cruza a nadie.
	var assignment: Dictionary = {}
	if gather_slots and _inside_building(target):
		assignment = _routes.assign_by_paths(reachable, slots)
	if assignment.size() < reachable.size():
		assignment = _routes.assign_slots(reachable, slots, target, facing)
	var pending: Dictionary = {}
	var precise: bool = command.parameters.get(Command.PRECISE_PARAMETER, false) == true
	var urgent: bool = command.parameters.get(Command.URGENT_PARAMETER, false) == true
	for unit in reachable:
		if not assignment.has(unit):
			result.reject(unit.entity_id, "no hay sitio libre junto al destino")
			continue
		var slot: Vector3 = assignment[unit]
		var depart := _routes.departure(unit, slot)
		var leaving := _routes.at_post(unit)
		var was_moving := unit.locomotion.is_moving or unit.locomotion.is_braking()
		var form := _routes.form_up(reachable, unit, slot, target, facing) if reachable.size() > 1 and not precise and not urgent \
				else Vector3.INF
		# F6-3 (D275): rodeando lo batido, cada uno por su ruta (sin formar columna al salir).
		var flank := _flank_plan(command, unit, slot)
		if flank != null and flank.is_detour():
			form = Vector3.INF
		# move_to cierra antes la orden anterior de la unidad (SUPERSEDED), que aún apunta
		# al comando viejo en _order_by_actor; por eso se reasigna después. El punto de la
		# columna va después de la salida del puesto, si la hay.
		if depart.is_finite():
			unit.move_to(slot, arrive, speed, form, depart)
		else:
			unit.move_to(slot, arrive, speed, Vector3.INF, form)
		if flank != null and flank.is_detour():
			unit.locomotion.add_waypoints(flank.waypoints)
			notify(FLANK_TEXT % [unit.entity_id, flank.describe()])
		if not precise and not urgent and not was_moving:
			_take_turn(command, unit, leaving)
		_order_by_actor[unit.entity_id] = command.command_id
		if limited != null:
			_defend_moves[unit.entity_id] = {"position": slot, "speed": speed, "left": SHELTER_RETRIES, "building": limited}
		pending[unit.entity_id] = true
		result.accepted_actor_ids.append(unit.entity_id)
		result.destination_by_actor[unit.entity_id] = slot
	_open_order(command, pending)


func _apply_stop(actors: Array[Soldier], result: CommandResult) -> void:
	for unit in actors:
		unit.stop()
		result.accepted_actor_ids.append(unit.entity_id)


## JUG-029 (D210): «al suelo». Corriendo se lanza; andando frena y se tiende; quieto, se tiende.
func _apply_dive(actors: Array[Soldier], result: CommandResult) -> void:
	for unit in actors:
		var problem := unit.posture.ground_blocker()
		if problem.is_empty():
			if unit.posture.dive_blocker().is_empty():
				unit.dive()
			else:
				problem = unit.get_down()
		if not problem.is_empty():
			result.reject(unit.entity_id, problem)
			continue
		result.accepted_actor_ids.append(unit.entity_id)


## Cada unidad se comprueba por separado: alcance, munición y línea de tiro real desde su
## posición. Una unidad sin línea de tiro se rechaza; no dispara a ciegas.
func _apply_attack(command: Command, actors: Array[Soldier], result: CommandResult) -> void:
	var target := _registry.get_entity(command.target_entity_id) as Soldier
	var target_problem := ""
	if target == null:
		target_problem = "objetivo desconocido"
	elif target.faction_id == command.faction_id:
		target_problem = "el objetivo es de tu propio bando"
	elif not target.is_capable():
		target_problem = "el objetivo ya está abatido"
	elif target.surrendered:
		target_problem = "el objetivo se ha rendido"
	if not target_problem.is_empty():
		for unit in actors:
			result.reject(unit.entity_id, target_problem)
		return

	var pending: Dictionary = {}
	for unit in actors:
		var blocker := unit.fire_control.attack_blocker(target)
		# D117: agachado o tendido tras algo que de pie no tapa, se levanta para cumplirla
		# (FireControl espera sin disparar mientras cambia de postura).
		var rise := blocker == FireControl.NO_LINE and unit.posture.stance != Posture.Stance.STANDING \
			and unit.fire_control.line_clear_from(target, Posture.MUZZLE_HEIGHTS[Posture.Stance.STANDING])
		if not blocker.is_empty() and not rise:
			result.reject(unit.entity_id, blocker)
			continue
		unit.attack(target)
		if rise:
			unit.posture.request(Posture.Stance.STANDING)
		_order_by_actor[unit.entity_id] = command.command_id
		pending[unit.entity_id] = true
		result.accepted_actor_ids.append(unit.entity_id)
	_open_order(command, pending)


## Un candidato es un puesto para un soldado: la primera unidad (por ID) lo reserva y va;
## las demás se rechazan. La reserva se hace antes de mover, así nadie más la toma en ruta.
## Con `parameters["sprint"]`, va corriendo (D077).
func _apply_take_cover(command: Command, actors: Array[Soldier], result: CommandResult) -> void:
	var speed := _speed_of(command)
	var candidate := _cover.get_candidate(command.target_entity_id) if _cover != null else null
	if candidate == null:
		for unit in actors:
			result.reject(unit.entity_id, "cobertura desconocida")
		return
	var destination := NavigationServer3D.map_get_closest_point(_map, candidate.position)
	var pending: Dictionary = {}
	for unit in actors:
		if not pending.is_empty():
			result.reject(unit.entity_id, "la cobertura es para una sola unidad")
			continue
		var holder := _cover.holder_of(candidate.candidate_id)
		if not holder.is_empty() and holder != unit.entity_id:
			result.reject(unit.entity_id, "cobertura ocupada por %s" % holder)
			continue
		if GroundMath.flat_distance(destination, candidate.position) > MAX_TARGET_OFFSET \
				or not FormationPlanner.is_reachable(_map, unit.global_position, destination):
			result.reject(unit.entity_id, "no hay ruta hasta la cobertura")
			continue
		var depart := _routes.departure(unit, destination)
		var leaving := _routes.at_post(unit)
		var was_moving := unit.locomotion.is_moving or unit.locomotion.is_braking()
		_cover.reserve(candidate.candidate_id, unit.entity_id)
		unit.move_to(destination, Locomotion.PRECISE_ARRIVE_DISTANCE, speed, _routes.approach(candidate, unit, destination),
			depart)
		if not was_moving:
			_take_turn(command, unit, leaving, true)
		_order_by_actor[unit.entity_id] = command.command_id
		pending[unit.entity_id] = true
		result.accepted_actor_ids.append(unit.entity_id)
		result.destination_by_actor[unit.entity_id] = destination
	_open_order(command, pending)


## D142: quien estaba quieto espera su turno para salir (TrafficCoordinator), salvo con una
## orden autónoma (ponerse a cubierto bajo fuego no espera a nadie).
func _take_turn(command: Command, unit: Soldier, leaving: bool, to_cover: bool = false) -> void:
	if traffic != null and command.issuer_id != Command.AUTONOMOUS_ISSUER_ID:
		traffic.enlist(unit, leaving, to_cover)


## SPRINT_SPEED si la orden lleva `parameters["sprint"]` (D077, D133); TACTICAL_SPEED con
## `parameters["gait"]` (D170, D211); si no, MOVE_SPEED.
## F6-3 (D275): plan de flanqueo de `unit` hasta `slot` si la orden lo pide (o va con sigilo).
func _flank_plan(command: Command, unit: Soldier, slot: Vector3) -> FlankRouter.Plan:
	flank_plans.erase(unit.entity_id)
	var wanted: bool = command.parameters.get(Command.FLANK_PARAMETER, false) == true \
		or command.parameters.get(Command.GAIT_PARAMETER, "") == Command.GAIT_STEALTH
	if not wanted or threat_map == null:
		return null
	var threats := unit.memory.strongest(ThreatMap.MAX_THREATS)
	var plan := FlankRouter.plan(_map, threat_map, threats, unit.get_world_3d().direct_space_state, unit.global_position, slot)
	flank_plans[unit.entity_id] = plan
	return plan


static func _speed_of(command: Command) -> float:
	if command.parameters.get(Command.SPRINT_PARAMETER, false) == true:
		return Locomotion.SPRINT_SPEED
	if command.parameters.get(Command.GAIT_PARAMETER, "") == Command.GAIT_TACTICAL:
		return Locomotion.TACTICAL_SPEED
	if command.parameters.get(Command.GAIT_PARAMETER, "") == Command.GAIT_STEALTH:
		return Locomotion.STEALTH_SPEED
	return Locomotion.MOVE_SPEED


## JUG-040 (D224): si el camino entra en habitaciones que despejar, RoomClearing lleva a
## `actors` habitación a habitación y da después la orden original; la del jugador queda abierta
## hasta que RoomClearing cierra a cada uno (`member_finished`). Devuelve si empezó.
func _start_clearing(command: Command, actors: Array[Soldier], result: CommandResult) -> bool:
	if _clearing == null:
		return false
	var steps := _clearing.plan_steps(command, actors)
	if steps.is_empty():
		return false
	_clearing.start(command, actors, steps)
	var pending: Dictionary = {}
	for unit in actors:
		pending[unit.entity_id] = true
		result.accepted_actor_ids.append(unit.entity_id)
	_open_order(command, pending)
	return true


## Plan de tomar posiciones en `point` (la orden y su vista previa): dentro de un edificio, la mejor
## cobertura de esa habitación según de dónde viene el enemigo (JUG-060, D244); fuera, la línea de
## siempre.
## JUG-077: con `defend`, defender todo el edificio de `point` (`plan_defense`).
func cover_line_plan(actors: Array[Soldier], point: Vector3, defend: bool = false,
		parameters: Dictionary = {}) -> CoverLinePlan:
	for building in buildings:
		if building.contains(point):
			# JUG-081 (D268): una sola habitación y sus entradas (repliegue de un defensor).
			var room_id: String = parameters.get(Command.DEFEND_ROOM_PARAMETER, "")
			if defend and not room_id.is_empty():
				var keys: Array[String] = []
				keys.assign(parameters.get(Command.WATCH_KEYS_PARAMETER, []))
				return _squad.plan_room(actors, building, room_id, true, keys)
			if defend:
				return _squad.plan_defense(actors, building)
			return _squad.plan_room(actors, building, building.room_at(point))
	return _squad.plan_cover_line(actors, point)


## El escuadrón (las unidades de la orden) se reparte los puestos de la línea según el plan
## de SquadController. Primero se sueltan los puestos actuales de los que reciben uno: el
## reparto puede dar a uno el que ahora es de otro miembro. Luego cada uno reserva el suyo
## antes de moverse, como en TAKE_COVER. Los rechazados no se tocan. Con `parameters["sprint"]`,
## corriendo (D133).
func _apply_occupy_cover_line(command: Command, actors: Array[Soldier], result: CommandResult) -> void:
	if _cover == null or _squad == null:
		for unit in actors:
			result.reject(unit.entity_id, "este escenario no tiene órdenes de escuadrón")
		return
	var limited := _limited_building(command.target_position)
	if limited != null:
		actors = _fit_inside(command, limited, actors, result)
		if actors.is_empty():
			return
	var defend: bool = command.parameters.get(Command.DEFEND_PARAMETER, false)
	if not defend and _start_clearing(command, actors, result):
		return
	var plan := cover_line_plan(actors, command.target_position, defend, command.parameters)
	var departures: Dictionary = {}
	var leaving: Dictionary = {}
	for unit in actors:
		if plan.assignments.has(unit.entity_id):
			departures[unit.entity_id] = _routes.departure(unit, (plan.assignments[unit.entity_id] as CoverEvaluation).position)
			leaving[unit.entity_id] = _routes.at_post(unit)
			_cover.release_all(unit.entity_id)
		else:
			result.reject(unit.entity_id, plan.rejections.get(unit.entity_id, SquadController.NO_FREE_POST))
	var pending: Dictionary = {}
	for unit in actors:
		var post: CoverEvaluation = plan.assignments.get(unit.entity_id)
		if post == null:
			continue
		if not _cover.reserve(post.candidate_id, unit.entity_id):
			result.reject(unit.entity_id, "cobertura ocupada por %s" % _cover.holder_of(post.candidate_id))
			continue
		var was_moving := unit.locomotion.is_moving or unit.locomotion.is_braking()
		unit.move_to(post.position, Locomotion.PRECISE_ARRIVE_DISTANCE, _speed_of(command),
			_routes.approach(_cover.get_candidate(post.candidate_id), unit, post.position), departures[unit.entity_id])
		if not was_moving:
			_take_turn(command, unit, leaving[unit.entity_id], true)
		_order_by_actor[unit.entity_id] = command.command_id
		pending[unit.entity_id] = true
		result.accepted_actor_ids.append(unit.entity_id)
		result.destination_by_actor[unit.entity_id] = post.position
		unit.watch_point = plan.watch_points.get(unit.entity_id, Vector3.INF)
		if defend:
			_defend_moves[unit.entity_id] = {"position": post.position, "speed": _speed_of(command), "left": DEFEND_RETRIES}
	_open_order(command, pending)


## Fuego de supresión sobre una zona durante `parameters["seconds"]` (por defecto
## DEFAULT_SUPPRESS_SECONDS). Cada unidad se comprueba por separado: munición, alcance y
## que su línea llegue a la zona. La postura de fuego no lo impide: es una orden.
func _apply_suppress(command: Command, actors: Array[Soldier], result: CommandResult) -> void:
	var seconds: Variant = command.parameters.get(Command.SECONDS_PARAMETER, DEFAULT_SUPPRESS_SECONDS)
	if not (seconds is float or seconds is int) or seconds <= 0.0 or seconds > MAX_SUPPRESS_SECONDS:
		for unit in actors:
			result.reject(unit.entity_id, "duración de la supresión no válida")
		return
	var until_tick := _clock.tick + int(float(seconds) * SimulationClock.TICKS_PER_SECOND)
	var through: bool = command.parameters.get(Command.THROUGH_WALL_PARAMETER, false)
	var pending: Dictionary = {}
	for unit in actors:
		var blocker := unit.fire_control.suppress_blocker(command.target_position, through)
		if not blocker.is_empty():
			result.reject(unit.entity_id, blocker)
			continue
		unit.suppress(command.target_position, until_tick, through)
		_order_by_actor[unit.entity_id] = command.command_id
		pending[unit.entity_id] = true
		result.accepted_actor_ids.append(unit.entity_id)
	_open_order(command, pending)


## Avance por saltos hacia `target_position` (RTS-004): se valida el destino como en MOVE y
## BoundingAdvance comprueba que haya un primer salto; rechaza a todos o a ninguno. Las
## unidades aceptadas dejan lo que hacían y la orden queda abierta hasta que BoundingAdvance
## cierra a cada una (`member_finished`).
func _apply_advance_by_bounds(command: Command, actors: Array[Soldier], result: CommandResult) -> void:
	if _cover == null or _squad == null or _bounds == null:
		for unit in actors:
			result.reject(unit.entity_id, "este escenario no tiene órdenes de escuadrón")
		return
	var requested := command.target_position
	var target := NavigationServer3D.map_get_closest_point(_map, requested)
	if GroundMath.flat_distance(target, requested) > MAX_TARGET_OFFSET \
			or absf(target.y - requested.y) > MAX_TARGET_HEIGHT_OFFSET:
		for unit in actors:
			result.reject(unit.entity_id, "destino no transitable (obstáculo o fuera del mapa)")
		return
	var reachable: Array[Soldier] = []
	for unit in actors:
		if FormationPlanner.is_reachable(_map, unit.global_position, target):
			reachable.append(unit)
		else:
			result.reject(unit.entity_id, "no hay ruta hasta el destino")
	command.target_position = target
	var rejections := _bounds.start(command, reachable)
	var pending: Dictionary = {}
	for unit in reachable:
		if rejections.has(unit.entity_id):
			result.reject(unit.entity_id, rejections[unit.entity_id])
			continue
		unit.locomotion.stop(OrderOutcome.Kind.SUPERSEDED)
		unit.fire_control.cancel(OrderOutcome.Kind.SUPERSEDED)
		pending[unit.entity_id] = true
		result.accepted_actor_ids.append(unit.entity_id)
	_open_order(command, pending)


## RCP (D101) o tratamiento (D102) al compañero `target_entity_id`: va el primero por ID que
## pueda (CasualtyCare.check_start: estado adecuado, sin reserva de otro, botiquín para el
## tratamiento, con ruta y a tiempo); los demás se rechazan. Como un avance, la orden queda
## abierta hasta que CasualtyCare la cierra.
func _apply_aid(command: Command, actors: Array[Soldier], result: CommandResult, kind: CasualtyCare.Kind) -> void:
	# JUG-055 (D239): tratar a un herido que sigue en pie es curarle las heridas (BuddyAid).
	var patient := _registry.get_entity(command.target_entity_id) as Soldier
	if kind == CasualtyCare.Kind.TREAT and _buddy != null and patient != null and patient.is_capable():
		_apply_buddy_aid(command, actors, result, patient)
		return
	if _care == null:
		for unit in actors:
			result.reject(unit.entity_id, "este escenario no tiene atención a heridos")
		return
	# Con varios seleccionados (p. ej., el escuadrón) va el que puede y llega antes (D123);
	# empate por ID. Los demás quedan con SINGLE_RESCUER.
	var victim := _registry.get_entity(command.target_entity_id) as Soldier
	var best: Soldier = null
	var best_eta := INF
	var able: Array[Soldier] = []
	for unit in actors:
		var blocker := _care.check_start(unit, command.target_entity_id, kind)
		if not blocker.is_empty():
			result.reject(unit.entity_id, blocker)
			continue
		able.append(unit)
		var eta := _care.eta_seconds(unit, victim)
		if kind == CasualtyCare.Kind.CPR:
			eta += _care.cpr_spot_seconds(unit, victim)
		if best == null or eta < best_eta:
			best = unit
			best_eta = eta
	var pending: Dictionary = {}
	for unit in able:
		if unit != best:
			result.reject(unit.entity_id, CasualtyCare.SINGLE_RESCUER % best.entity_id)
	if best != null:
		_care.begin(command.command_id, best, command.target_entity_id, kind)
		pending[best.entity_id] = true
		result.accepted_actor_ids.append(best.entity_id)
	_open_order(command, pending)


## JUG-055 (D239): curar al herido capaz `patient`: va el seleccionado que puede y llega antes por
## la ruta (empate por ID); los demás se rechazan. La orden queda abierta hasta que BuddyAid la
## cierra.
func _apply_buddy_aid(command: Command, actors: Array[Soldier], result: CommandResult, patient: Soldier) -> void:
	var refused := _buddy.patient_blocker(patient, false)
	var best: Soldier = null
	var best_length := INF
	var able: Array[Soldier] = []
	for unit in actors:
		var blocker := refused if unit != patient else "no puede curarse a sí mismo"
		if blocker.is_empty():
			blocker = _buddy.helper_blocker(unit, patient, false)
		if not blocker.is_empty():
			result.reject(unit.entity_id, blocker)
			continue
		able.append(unit)
		var length := _buddy.path_length(unit, patient)
		if best == null or length < best_length or (length == best_length and unit.entity_id < best.entity_id):
			best = unit
			best_length = length
	var pending: Dictionary = {}
	for unit in able:
		if unit != best:
			result.reject(unit.entity_id, BuddyAid.SINGLE_HELPER % best.entity_id)
	if best != null:
		_buddy.begin(command.command_id, best, patient)
		pending[best.entity_id] = true
		result.accepted_actor_ids.append(best.entity_id)
	_open_order(command, pending)


## JUG-302: una granada a `target_position`: la lanza el más cercano que puede (empate por ID); los demás quedan
## con el motivo. GrenadeOrders cierra la orden.
func _apply_throw(command: Command, actors: Array[Soldier], result: CommandResult) -> void:
	var kind := GrenadeOrders.kind_of(command.parameters.get(Command.GRENADE_PARAMETER, GrenadeOrders.FRAG))
	var best: Soldier = null
	var best_distance := INF
	var able: Array[Soldier] = []
	for unit in actors:
		var blocker := "este escenario no tiene granadas" if _throws == null else _throws.blocker(unit, command.target_position, kind)
		if not blocker.is_empty():
			result.reject(unit.entity_id, blocker)
			continue
		able.append(unit)
		var distance := GroundMath.flat_distance(unit.global_position, command.target_position)
		if distance < best_distance:
			best = unit
			best_distance = distance
	var pending: Dictionary = {}
	for unit in able:
		if unit != best:
			result.reject(unit.entity_id, GrenadeOrders.SINGLE_THROWER % best.entity_id)
	if best != null:
		best.locomotion.stop(OrderOutcome.Kind.SUPERSEDED)
		best.fire_control.cancel(OrderOutcome.Kind.SUPERSEDED)
		_throws.begin(command.command_id, best, command.target_position, kind)
		_order_by_actor[best.entity_id] = command.command_id
		pending[best.entity_id] = true
		result.accepted_actor_ids.append(best.entity_id)
	_open_order(command, pending)


## Cambia la postura de fuego al instante: no abre una orden ni interrumpe la que haya,
## salvo un ataque que la unidad se dio a sí misma, que con alto el fuego se cancela.
func _apply_fire_stance(command: Command, actors: Array[Soldier], result: CommandResult) -> void:
	var stance: Variant = command.parameters.get(Command.STANCE_PARAMETER)
	if not stance is int or stance not in Soldier.FireStance.values():
		for unit in actors:
			result.reject(unit.entity_id, "postura de fuego desconocida")
		return
	for unit in actors:
		unit.fire_stance = stance
		if stance == Soldier.FireStance.HOLD_FIRE and unit.fire_control.is_attacking \
				and not has_player_order(unit.entity_id):
			unit.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
		result.accepted_actor_ids.append(unit.entity_id)


func _open_order(command: Command, pending: Dictionary) -> void:
	if not pending.is_empty():
		_open_orders[command.command_id] = {"kind": command.kind_name(), "pending": pending, "outcomes": {},
			"issuer": command.issuer_id, "quiet": command.is_quiet()}


## Las órdenes autónomas quedan en el historial y en `command_resolved`, pero no en el
## registro del jugador: serían una línea por soldado varias veces por segundo.
func _record(result: CommandResult, quiet: bool) -> CommandResult:
	history.append(result)
	if history.size() > HISTORY_LIMIT:
		history.pop_front()
	command_resolved.emit(result)
	if not quiet:
		message.emit(result.summary())
	return result


## Un bloqueo o quedarse sin munición se avisan en el momento; el resto se resume en una
## línea cuando todas las unidades de la orden han terminado.
func _on_order_finished(entity_id: String, outcome: OrderOutcome.Kind) -> void:
	match outcome:
		OrderOutcome.Kind.BLOCKED:
			message.emit("%s: movimiento bloqueado, sin avance durante %.0f s" % [entity_id, Locomotion.STUCK_WINDOW])
		OrderOutcome.Kind.OUT_OF_AMMO:
			message.emit("%s: sin munición" % entity_id)
	var command_id: String = _order_by_actor.get(entity_id, "")
	if not _open_orders.has(command_id):
		_defend_moves.erase(entity_id)
		return
	if _retry_shelter(entity_id, outcome) or (outcome == OrderOutcome.Kind.BLOCKED and _retry_defend(entity_id)):
		return
	_defend_moves.erase(entity_id)
	_order_by_actor.erase(entity_id)
	_close_member(command_id, entity_id, outcome)


## JUG-077 (D264): un defensor bloqueado de camino a su puesto (la reserva sigue: CoverService la
## revisa al acabar el frame) vuelve a ponerse en marcha, como mucho DEFEND_RETRIES veces; la orden
## sigue abierta. Si no, false.
func _retry_defend(entity_id: String) -> bool:
	var move: Dictionary = _defend_moves.get(entity_id, {})
	var unit := _registry.get_entity(entity_id) as Soldier
	if move.is_empty() or int(move["left"]) <= 0 or unit == null or not unit.is_capable():
		return false
	move["left"] = int(move["left"]) - 1
	unit.move_to(move["position"], Locomotion.PRECISE_ARRIVE_DISTANCE, move["speed"])
	return true


## JUG-321: quien iba a un refugio y se quedó afuera (bloqueado, o «llegado» porque un compañero se paró en su lugar)
## vuelve a intentarlo, a un lugar que siga libre; como mucho SHELTER_RETRIES veces.
func _retry_shelter(entity_id: String, outcome: OrderOutcome.Kind) -> bool:
	var move: Dictionary = _defend_moves.get(entity_id, {})
	if not move.has("building"):
		return false
	var unit := _registry.get_entity(entity_id) as Soldier
	# Sin tipo: el refugio pudo borrarse mientras tanto.
	var building: Variant = move["building"]
	if outcome not in [OrderOutcome.Kind.BLOCKED, OrderOutcome.Kind.ARRIVED] or int(move["left"]) <= 0 or unit == null or not unit.is_capable() \
			or not is_instance_valid(building) or not buildings.has(building) or (building as Building).contains(unit.global_position):
		move["left"] = 0
		return false
	move["left"] = int(move["left"]) - 1
	var free := gather_spots([unit] as Array[Soldier], move["position"])
	if not free.is_empty() and (building as Building).contains(free[0]):
		move["position"] = free[0]
	unit.move_to(move["position"], Locomotion.ARRIVE_DISTANCE, move["speed"])
	return true


## Anota el final de `entity_id` en la orden abierta `command_id` y, si era la última
## unidad en curso, la cierra con su resumen.
func _close_member(command_id: String, entity_id: String, outcome: OrderOutcome.Kind) -> void:
	if not _open_orders.has(command_id) or not _open_orders[command_id]["pending"].has(entity_id):
		return
	var entry: Dictionary = _open_orders[command_id]
	entry["pending"].erase(entity_id)
	var ids: Array = entry["outcomes"].get_or_add(outcome, [])
	ids.append(entity_id)
	if entry["pending"].is_empty():
		_open_orders.erase(command_id)
		if not entry["quiet"]:
			message.emit(_completion_summary(command_id, entry))


func _completion_summary(command_id: String, entry: Dictionary) -> String:
	var parts := PackedStringArray()
	for outcome: OrderOutcome.Kind in OrderOutcome.SUMMARY_TEXT:
		var ids: Array = entry["outcomes"].get(outcome, [])
		if ids.is_empty():
			continue
		var part := "%d %s" % [ids.size(), OrderOutcome.SUMMARY_TEXT[outcome]]
		if outcome not in QUIET_OUTCOMES and ids.size() <= MAX_IDS_IN_SUMMARY:
			ids.sort()
			part += " (%s)" % ", ".join(PackedStringArray(ids))
		parts.append(part)
	return "[CMD] %s %s terminado: %s" % [command_id, entry["kind"], ", ".join(parts)]
