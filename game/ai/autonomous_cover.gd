class_name AutonomousCover
extends Node

## Cobertura autónoma (doc 03 §2 y §3). Tras cada barrido de percepción, un soldado vivo
## sin orden del jugador en curso:
## - vigila: si está quieto, se gira hacia las amenazas que recuerda;
## - decide, como mucho cada DECISION_INTERVAL_TICKS, si le conviene más un candidato
##   libre que su posición actual, y en ese caso emite un TAKE_COVER por el dispatcher.
## Solo usa su propia memoria de amenazas. Busca alrededor de su ancla (el último destino
## que le dio el jugador, o donde apareció), para no alejarse de donde se le mandó.
## Contra la indecisión (doc 03 §2): solo cambia si mejora en `hysteresis`, y en una
## cobertura que aún protege se queda al menos `min_hold_seconds`. Un ataque autónomo en
## curso se interrumpe para cubrirse solo si el soldado ya está suprimido; una orden del
## jugador, nunca.
## Supresión (doc 03 §4): al descubierto, bajo fuego apenas se acierta, así que quedarse
## pierde valor de tiro y no hace falta superar la histéresis para irse; inmovilizado en
## una cobertura que aún protege, no se busca otra. Quien se queda en una cobertura desde
## la que no puede disparar pide asomarse a PeekController; mientras se asoma no decide.

const DECISION_INTERVAL_TICKS: int = 30
const MAX_THREATS: int = 4
## Si el camino a una cobertura acaba bloqueado, no se vuelve a intentar durante este
## tiempo: se elige otra o se queda donde está.
const UNREACHABLE_SECONDS: float = 10.0
## JUG-077 (D264): un defensor que sabe de algún enemigo lleva el fusil al hombro hasta esto (ticks)
## después de cada barrido (sin él, el que entraba ya apuntando disparaba primero), y a más de
## DEFEND_RETURN_DISTANCE (m) de su puesto (se apartó para dejar pasar a un compañero), vuelve.
const DEFEND_AIM_TICKS: int = 45
const DEFEND_RETURN_DISTANCE: float = 0.4

## Apagado en las pruebas que no quieren que nadie se mueva ni se gire por su cuenta, y en
## la variante «sin cobertura» del laboratorio.
var enabled: bool = true
## Bandos sin IA de cobertura: las pruebas que usan a un bando como blanco fijo la apagan
## solo para él.
var disabled_factions: Array[String] = []
## Última decisión por soldado (para el HUD y las pruebas): entity_id -> CoverEvaluation
## elegida (la de quedarse si no se movió).
var last_decision: Dictionary = {}
## F6-1 (D273): última decisión de utilidad por soldado (entity_id -> UtilityDecision): opciones
## miradas con sus términos, la elegida y el motivo. La leen el HUD, la vista F10 y las pruebas.
var decisions: Dictionary = {}
## Opciones de cobertura que se guardan en cada decisión (además de quedarse).
const DECISION_OPTIONS: int = 5
## Mayor número de rayos de una decisión, para medir el coste.
var peak_rays_per_decision: int = 0
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _cover: CoverService
var _weights: CoverWeights
var _clock: SimulationClock
var _peek: PeekController
var _map: RID
var _soldiers: Array[Soldier] = []
var _anchor: Dictionary = {}
## JUG-078: defensores que vuelven a su puesto con `Locomotion.heading` puesto (se quita al llegar).
var _returning: Dictionary = {}
var _next_decision_tick: Dictionary = {}
var _arrived_tick: Dictionary = {}
## Candidato al que va cada soldado por una orden de cobertura propia.
var _heading_to: Dictionary = {}
## entity_id -> {candidate_id: tick hasta el que no se vuelve a intentar}.
var _unreachable_until: Dictionary = {}


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, perception: PerceptionService,
		cover: CoverService, weights: CoverWeights, clock: SimulationClock, peek: PeekController = null) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_cover = cover
	_weights = weights
	_clock = clock
	_peek = peek
	perception.scanned.connect(_on_scanned)
	dispatcher.command_resolved.connect(_on_command_resolved)
	cover.reservation_changed.connect(_on_reservation_changed)


func set_navigation_map(map: RID) -> void:
	_map = map


## Mueve el ancla de un soldado: ContactSearch, al llegar a cada paso de su avance (D099).
func set_anchor(entity_id: String, position: Vector3) -> void:
	_anchor[entity_id] = position


## Punto alrededor del cual busca cobertura (último destino del jugador, o donde apareció).
func anchor_of(entity_id: String) -> Vector3:
	return _anchor.get(entity_id, Vector3.ZERO)


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	_anchor[soldier.entity_id] = soldier.global_position
	soldier.order_finished.connect(_on_order_finished)
	soldier.tree_exiting.connect(func() -> void: _soldiers.erase(soldier))


func _on_scanned(observer: Soldier) -> void:
	# JUG-078: ya no defiende (otra orden borró su entrada): sin el rumbo de vuelta al puesto.
	if not observer.watch_point.is_finite() and _returning.erase(observer.entity_id):
		observer.locomotion.heading = Vector3.INF
	if not enabled or not _map.is_valid() or not observer.is_capable() or observer.locomotion.is_braking() or observer.posture.is_diving():
		return
	if observer.faction_id in disabled_factions:
		return
	if _dispatcher.has_player_order(observer.entity_id):
		return
	# JUG-067 (D251): derribado por una explosión, no se mueve hasta que el jugador se lo ordene.
	if observer.posture.stays_down():
		return
	var threats := _threats(observer)
	# JUG-077 (F6-7, D264): un defensor que no ve a ningún enemigo mira a la entrada que vigila su
	# puesto, aunque recuerde u oiga a alguien al otro lado de una pared: por ahí entrará.
	var watching := observer.watch_point.is_finite() and observer.memory.visible_records().is_empty()
	if watching and not observer.has_active_order() and not observer.lean.is_active() and not observer.is_alerted():
		var look := GroundMath.flat(_defend_look(observer, threats) - observer.global_position)
		if look.length() > 0.3:
			observer.face(look)
	if observer.watch_point.is_finite() and _defend_hold(observer, threats):
		return
	if threats.is_empty():
		return
	# JUG-078 (D265): un defensor que ve al enemigo no cambia de sitio: dentro de una casa, a pocos
	# metros, moverse es dejar de disparar (su puesto ya está a cubierto de la entrada).
	# Y no se recoloca por su cuenta (`_decide`): cambiar de sitio con el enemigo ya dentro lo dejaba
	# de espaldas o andando justo cuando entraba (HD-03). Se queda en su puesto; `_defend_hold` lo
	# devuelve si se apartó.
	if observer.watch_point.is_finite():
		if not watching and not observer.has_active_order() and not observer.lean.is_active() and not observer.is_alerted():
			observer.face(_watch_direction(observer, threats))
		return
	# D134: asomado por un canto, la inclinación va hacia el canto: no se le gira.
	if not watching and not observer.has_active_order() and not observer.lean.is_active() and not observer.is_alerted():
		observer.face(_watch_direction(observer, threats))
	if _clock.tick < _next_decision_tick.get(observer.entity_id, 0) or observer.locomotion.is_moving:
		return
	if _peek != null and _peek.is_peeking(observer.entity_id):
		return
	# Al descubierto y devolviendo el fuego sin estar suprimido, no se deja el intercambio:
	# correr hacia la cobertura es dejar de disparar. Cuando el fuego enemigo empieza a
	# suprimirlo, se va (D058).
	if observer.fire_control.is_attacking and not observer.suppression.is_suppressed() \
			and not _cover.is_in_cover(observer):
		return
	_next_decision_tick[observer.entity_id] = _clock.tick + DECISION_INTERVAL_TICKS
	_decide(observer, threats)


## JUG-078 (D265): a dónde mira un defensor que no ve a nadie: a la entrada que vigila; pero si
## recuerda a un enemigo dentro del mismo edificio, en otra habitación, a la puerta de la suya por la
## que llegaría (el primer portal del camino hasta él): ya ha entrado y no vendrá por la ventana.
## JUG-093 (D281): un enemigo conocido fuera a menos de esto (m) de una puerta a la calle va a entrar.
const ENTRY_THREAT_RADIUS: float = 8.0
## …y sabiendo que ha entrado (o va a entrar), sigue mirando a esa puerta interior esto (s) aunque
## lo olvide: lo oído caduca antes de que llegue a su habitación.
const INSIDE_ALERT_SECONDS: float = 30.0
## entity_id -> {"point": puerta interior a la que mira, "until": tick}.
var _inside_alert: Dictionary = {}


func _defend_look(soldier: Soldier, threats: Array[ThreatRecord]) -> Vector3:
	var mine := _room_of(soldier.global_position)
	if mine.is_empty():
		return soldier.watch_point
	var building: Building = mine[0]
	var best := Vector3.INF
	var best_distance := INF
	for threat in threats:
		var room_id := building.room_at(threat.last_position)
		if room_id == Building.OUTSIDE:
			# JUG-093 (D281): fuera, junto a una puerta a la calle que no cubre él (ni desde ella ni
			# desde una ventana): entrará por ahí, así que mira por dónde llegaría desde dentro.
			room_id = _entry_room_near(building, threat.last_position, mine[1])
		if room_id.is_empty() or room_id == Building.OUTSIDE or room_id == mine[1]:
			continue
		var route := building.room_route(mine[1], room_id)
		if route.is_empty():
			continue
		var distance := GroundMath.flat_distance(soldier.global_position, threat.last_position)
		if distance < best_distance:
			best_distance = distance
			best = building.portal_center(route[0])
	if best.is_finite():
		_inside_alert[soldier.entity_id] = {"point": best,
			"until": _clock.tick + roundi(INSIDE_ALERT_SECONDS * SimulationClock.TICKS_PER_SECOND)}
		return best
	var alert: Dictionary = _inside_alert.get(soldier.entity_id, {})
	if not alert.is_empty() and _clock.tick < int(alert["until"]):
		return alert["point"]
	_inside_alert.erase(soldier.entity_id)
	return soldier.watch_point


## JUG-093 (D281): la habitación por la que entraría quien está fuera en `point`: la de dentro de
## la puerta a la calle más cercana a menos de ENTRY_THREAT_RADIUS, si quien defiende `my_room` no la
## cubre (no es ni esa habitación ni la que vigila su llegada desde una ventana). "" si no.
func _entry_room_near(building: Building, point: Vector3, my_room: String) -> String:
	var local := building.to_local(point)
	var best := ""
	var best_distance := ENTRY_THREAT_RADIUS
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS or not portal.sides.has(Building.OUTSIDE):
			continue
		var distance := Vector2(local.x - portal.center.x, local.z - portal.center.z).length()
		if distance >= best_distance:
			continue
		var inside := building.other_side(portal_id, Building.OUTSIDE)
		if inside == my_room or DefensePlanner.overwatch_room(building, portal_id) == my_room:
			return ""
		best_distance = distance
		best = inside
	return best


## JUG-077 (D264): un defensor parado y sin orden: con enemigos conocidos, el fusil al hombro; lejos
## de su puesto (sin estar asomándose ni arrimándose aún), vuelve a él con un TAKE_COVER propio.
## true si lo mandó volver.
func _defend_hold(soldier: Soldier, threats: Array[ThreatRecord]) -> bool:
	if soldier.has_active_order() or soldier.locomotion.is_moving:
		return false
	if _returning.erase(soldier.entity_id):
		soldier.locomotion.heading = Vector3.INF
	# JUG-078 (D265): defendiendo, siempre con el fusil al hombro (antes, solo sabiendo de enemigos:
	# quien entraba ya apuntando disparaba primero, HD-03).
	# Asomándose no: el asomo baja el fusil a la guardia alta antes de inclinarse (subirlo aquí lo
	# dejaba parado en el canto, sin llegar a asomarse).
	if not soldier.fire_control.is_busy() and not (_peek != null and _peek.is_peeking(soldier.entity_id)) \
			and not soldier.lean.is_active():
		soldier.fire_control.hold_aim(_clock.tick + DEFEND_AIM_TICKS)
	var held := _cover.held_by(soldier.entity_id)
	if held == null or soldier.locomotion.is_giving_way() or (_peek != null and _peek.is_peeking(soldier.entity_id)) \
			or GroundMath.reach_distance(held.position, soldier.global_position) <= DEFEND_RETURN_DISTANCE:
		return false
	var actor_ids: Array[String] = [soldier.entity_id]
	var command := _dispatcher.create_command(Command.Kind.TAKE_COVER, Command.AUTONOMOUS_ISSUER_ID,
		soldier.faction_id, actor_ids, held.position, held.candidate_id)
	if _dispatcher.submit(command).accepted_actor_ids.is_empty():
		return false
	# JUG-078: vuelve mirando a su entrada, no de espaldas a ella.
	var look := GroundMath.flat(_defend_look(soldier, threats) - held.position)
	soldier.locomotion.heading = look.normalized() if look.length() > 0.3 else Vector3.INF
	_returning[soldier.entity_id] = true
	return true


func _decide(soldier: Soldier, threats: Array[ThreatRecord]) -> void:
	var evaluator := CoverEvaluator.new(soldier.get_world_3d().direct_space_state, _map, _weights)
	var held := _cover.held_by(soldier.entity_id)
	var in_cover := held != null and _cover.is_in_cover(soldier)
	var here := evaluator.evaluate_here(soldier, threats, held if in_cover else null)
	var suppression := soldier.suppression
	if in_cover:
		here.candidate_id = held.candidate_id
		var held_for: int = _clock.tick - int(_arrived_tick.get(soldier.entity_id, _clock.tick))
		var still_protects := here.protection >= _weights.protected_threshold
		var settling := held_for < _weights.min_hold_seconds * SimulationClock.TICKS_PER_SECOND
		if still_protects and (settling or suppression.is_pinned()):
			_record(soldier, here, [], -1, 0.0, "inmovilizado por el fuego; su cobertura aún protege" if suppression.is_pinned()
				else "recién llegado: se queda al menos %.0f s" % _weights.min_hold_seconds)
			_stay(soldier, here, evaluator, held, threats)
			return
	elif suppression.is_suppressed():
		here.opportunity *= 1.0 - suppression.value
		here.compute_total(_weights)
	var evaluated: Array[CoverEvaluation] = []
	var best := _best_candidate(soldier, threats, evaluator, held, evaluated)
	# Una cobertura que ya no protege (flanqueada), o estar al descubierto bajo fuego, se
	# deja ante cualquier mejora; si no, hace falta superar el margen de histéresis.
	var exposed := here.protection < _weights.protected_threshold
	var margin := 0.0 if exposed and (held != null or suppression.is_suppressed()) else _weights.hysteresis
	if best == null or best.total <= here.total + margin:
		var why := "no hay otra cobertura libre cerca"
		if best != null and best.total > here.total:
			why = "la mejora (%+.2f) no supera la histéresis %.2f" % [best.total - here.total, margin]
		elif best != null:
			why = "ninguna es mejor que donde está"
		_record(soldier, here, evaluated, -1, margin, why)
		_stay(soldier, here, evaluator, held if in_cover else null, threats)
		return
	var actor_ids: Array[String] = [soldier.entity_id]
	var command := _dispatcher.create_command(Command.Kind.TAKE_COVER, Command.AUTONOMOUS_ISSUER_ID,
		soldier.faction_id, actor_ids, best.position, best.candidate_id)
	var result := _dispatcher.submit(command)
	if not result.accepted_actor_ids.is_empty():
		_heading_to[soldier.entity_id] = best.candidate_id
		var why := "mejora %+.2f > histéresis %.2f" % [best.total - here.total, margin]
		if margin == 0.0:
			why = ("su cobertura ya no le protege" if held != null else "al descubierto bajo fuego") + ": cualquier mejora"
		_record(soldier, here, evaluated, evaluated.find(best), margin, why)
	else:
		_record(soldier, here, evaluated, -1, margin, "la orden de ir a %s fue rechazada" % best.candidate_id)
	_finish_decision(soldier, best if not result.accepted_actor_ids.is_empty() else here, evaluator)


func _best_candidate(soldier: Soldier, threats: Array[ThreatRecord], evaluator: CoverEvaluator,
		held: CoverCandidate, evaluated: Array[CoverEvaluation] = []) -> CoverEvaluation:
	var anchor: Vector3 = _anchor[soldier.entity_id]
	var nearby: Array[CoverCandidate] = []
	var unreachable: Dictionary = _unreachable_until.get(soldier.entity_id, {})
	# JUG-060 (D244): dentro de una habitación, solo la cobertura de esa habitación (no se sale por
	# la puerta a otra de fuera).
	var room := _room_of(anchor)
	# D125: los sitios de cada superficie se reparten desde el punto más cercano al soldado.
	for candidate in _cover.candidates_near(anchor, _weights.search_radius, soldier.global_position, _weights.max_per_surface):
		if candidate == held or not _cover.is_available(candidate, soldier.entity_id):
			continue
		if _clock.tick < unreachable.get(candidate.candidate_id, 0):
			continue
		if not room.is_empty() and (room[0] as Building).room_at(candidate.position) != room[1]:
			continue
		# JUG-077 (D264): un defensor tampoco se cambia a la escalera ni al hueco de una puerta.
		if soldier.watch_point.is_finite() and not room.is_empty() \
				and not SquadController._defensible(room[0] as Building, room[1], candidate.position, SquadController.DEFEND_DOOR_STANDOFF_MIN):
			continue
		if GroundMath.reach_distance(candidate.position, anchor) <= _weights.search_radius:
			nearby.append(candidate)
	# JUG-019: la distancia de cada candidato se calcula una vez (los mismos valores que antes
	# calculaba la comparación en cada llamada: mismo orden).
	var origin := soldier.global_position
	var distance_of: Dictionary = {}
	for candidate in nearby:
		distance_of[candidate] = GroundMath.reach_distance(candidate.position, origin)
	nearby.sort_custom(func(a: CoverCandidate, b: CoverCandidate) -> bool:
		return distance_of[a] < distance_of[b])
	var allies := _allies_of(soldier)
	var occupied := _occupied_points(soldier, allies)
	var best: CoverEvaluation = null
	for candidate in spread_over_surfaces(nearby, _weights.max_candidates, _weights.max_per_surface):
		var destination := NavigationServer3D.map_get_closest_point(_map, candidate.position)
		var evaluation := evaluator.evaluate_candidate(soldier, candidate, destination, threats, allies, occupied)
		if evaluation != null:
			evaluated.append(evaluation)
		if evaluation != null and (best == null or evaluation.total > best.total):
			best = evaluation
	return best


## [edificio, habitación] en que cae `point`, o [] fuera de todos.
func _room_of(point: Vector3) -> Array:
	for building in _dispatcher.buildings:
		var room_id := building.room_at(point)
		if room_id != Building.OUTSIDE:
			return [building, room_id]
	return []


## Los primeros `limit` de `sorted` (ya ordenados por cercanía) sin pasar de `per_surface`
## de cada superficie generada (D082). Los de autor no tienen superficie y no se limitan.
static func spread_over_surfaces(sorted: Array[CoverCandidate], limit: int, per_surface: int) -> Array[CoverCandidate]:
	var picked: Array[CoverCandidate] = []
	var per: Dictionary = {}
	for candidate in sorted:
		if picked.size() >= limit:
			break
		if not candidate.surface_id.is_empty():
			var count: int = per.get(candidate.surface_id, 0)
			if count >= per_surface:
				continue
			per[candidate.surface_id] = count + 1
		picked.append(candidate)
	return picked


## Se queda. Si está en su cobertura y solo puede disparar asomándose, se asoma.
func _stay(soldier: Soldier, here: CoverEvaluation, evaluator: CoverEvaluator, held: CoverCandidate,
		threats: Array[ThreatRecord]) -> void:
	if held != null and _peek != null and here.opportunity_from_peek:
		_peek.try_start(soldier, held, threats, evaluator)
	_finish_decision(soldier, here, evaluator)


## F6-1 (D273): guarda la decisión: quedarse (opción 0) y las mejores coberturas miradas.
## `chosen` es el índice en `evaluated` de la elegida, o -1 si se queda.
func _record(soldier: Soldier, here: CoverEvaluation, evaluated: Array[CoverEvaluation], chosen: int, margin: float,
		reason: String) -> void:
	var decision := UtilityDecision.new()
	decision.kind = "cobertura"
	decision.tick = _clock.tick
	decision.margin = margin
	decision.reason = reason
	decision.add("quedarse", here.total, here.terms(_weights), soldier.global_position)
	var picked: CoverEvaluation = evaluated[chosen] if chosen >= 0 else null
	var ranked := evaluated.duplicate()
	ranked.sort_custom(func(a: CoverEvaluation, b: CoverEvaluation) -> bool: return a.total > b.total)
	ranked = ranked.slice(0, DECISION_OPTIONS)
	if picked != null and not ranked.has(picked):
		ranked.append(picked)
	for evaluation: CoverEvaluation in ranked:
		decision.add(evaluation.candidate_id, evaluation.total, evaluation.terms(_weights), evaluation.position)
	decision.chosen = 0 if picked == null else 1 + ranked.find(picked)
	decisions[soldier.entity_id] = decision


func _finish_decision(soldier: Soldier, chosen: CoverEvaluation, evaluator: CoverEvaluator) -> void:
	last_decision[soldier.entity_id] = chosen
	peak_rays_per_decision = maxi(peak_rays_per_decision, evaluator.rays)


## Amenazas recordadas, las más fiables primero. Un enemigo visto caer ya no está en la
## memoria; uno que cayó sin que lo viera sigue en ella hasta olvidarlo (D042).
func _threats(soldier: Soldier) -> Array[ThreatRecord]:
	return soldier.memory.strongest(MAX_THREATS)


## Puestos reservados por otros (aunque su dueño aún vaya hacia ellos) y aliados parados.
func _occupied_points(soldier: Soldier, allies: Array[Soldier]) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for candidate in _cover.held_spots():
		if candidate.reserved_by != soldier.entity_id:
			points.append(candidate.position)
	for ally in allies:
		if ally.is_capable() and not ally.locomotion.is_moving:
			points.append(ally.global_position)
	return points


## Media de las direcciones a las amenazas, ponderada por confianza: mirar solo a la más
## fiable puede sacar a las demás del campo de visión. Si se anulan (amenazas a ambos
## lados), la más fiable.
func _watch_direction(soldier: Soldier, threats: Array[ThreatRecord]) -> Vector3:
	var sum := Vector3.ZERO
	for threat in threats:
		sum += GroundMath.flat(threat.last_position - soldier.global_position).normalized() * threat.confidence
	if sum.length() < 0.2:
		return threats[0].last_position - soldier.global_position
	return sum


func _allies_of(soldier: Soldier) -> Array[Soldier]:
	var allies: Array[Soldier] = []
	for other in _soldiers:
		if other.faction_id == soldier.faction_id and other != soldier and not other.is_aboard():
			allies.append(other)
	return allies


func _on_order_finished(entity_id: String, outcome: OrderOutcome.Kind) -> void:
	var candidate_id: String = _heading_to.get(entity_id, "")
	_heading_to.erase(entity_id)
	match outcome:
		OrderOutcome.Kind.ARRIVED:
			var held := _cover.held_by(entity_id)
			if held != null:
				_arrived_tick[entity_id] = _clock.tick
				_look_over(entity_id, held)
		OrderOutcome.Kind.BLOCKED:
			if not candidate_id.is_empty():
				var until: Dictionary = _unreachable_until.get_or_add(entity_id, {})
				until[candidate_id] = _clock.tick + int(UNREACHABLE_SECONDS * SimulationClock.TICKS_PER_SECOND)


## Quien llega a un puesto sin recordar amenazas mira por encima de la cobertura, hacia
## donde protege: llegaría mirando hacia donde caminaba (a lo largo de la pared) y no vería
## llegar a nadie por delante. Con amenazas ya se gira hacia ellas en cada barrido.
func _look_over(entity_id: String, post: CoverCandidate) -> void:
	var soldier := _registry.get_entity(entity_id) as Soldier
	if not enabled or soldier == null or soldier.faction_id in disabled_factions:
		return
	if soldier.memory.records().is_empty() and not soldier.has_active_order():
		soldier.face(-post.normal)


## El ancla es el último destino que dio el jugador (o el punto donde paró).
func _on_command_resolved(result: CommandResult) -> void:
	if result.issuer_id == Command.AUTONOMOUS_ISSUER_ID:
		return
	for actor_id in result.accepted_actor_ids:
		if result.destination_by_actor.has(actor_id):
			_anchor[actor_id] = result.destination_by_actor[actor_id]
		elif result.kind == Command.Kind.keys()[Command.Kind.STOP]:
			var unit := _registry.get_entity(actor_id) as Soldier
			if unit != null:
				_anchor[actor_id] = unit.global_position


func _on_reservation_changed(_candidate_id: String, owner_id: String) -> void:
	if owner_id.is_empty():
		return
	# Una cobertura nueva empieza su tiempo mínimo al llegar, no al reservarla.
	_arrived_tick.erase(owner_id)
