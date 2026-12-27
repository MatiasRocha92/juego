class_name VehicleMedevac
extends Node

## JUG-298 (D576–D578): evacuación médica con un vehículo que la admite (`VehicleDefinition.medical_evacuation`).
## El botón la empieza y el mismo botón la corta. El vehículo queda quieto con la rampa abajo mientras se junta a
## los heridos del bando a menos de COLLECT_RADIUS:
##   DISMOUNT  bajan los pasajeros, si hacen falta camilleros o asientos;
##   COLLECT   al crítico se le hace la RCP donde cayó; al abatido y al estabilizado los arrastran a la rampa y los
##             suben (CasualtyCare, Kind.EVACUATE: el mismo agarre, arrastre, plazos y fuego de cobertura de siempre);
##   BOARD     suben por su pie los heridos que caminan y, si quedan asientos, los que habían bajado;
##   CARE      rampa arriba y el vehículo libre: a bordo, un pasajero capaz (si no, el comandante) atiende de a uno.
## A bordo también se atiende mientras se junta a los demás. Escribe solo su estado: la salud la cambia
## HealthComponent, los asientos VehicleCrew, y a los de a pie los manda el despachador. Los que ya tienen orden del
## jugador no se tocan. Cada fase tiene su plazo; cancelar suelta a los camilleros y cierra la rampa.

signal message(text: String)

enum Phase { IDLE, DISMOUNT, COLLECT, BOARD, CARE }

## Heridos que se van a buscar y compañeros que pueden ir (m, desde el pie de la rampa).
const COLLECT_RADIUS: float = 40.0
const BEARER_RADIUS: float = 60.0
const RECHECK_SECONDS: float = 0.5
## Sin nadie que pueda ir a buscar a los que faltan durante esto (s): se va con los que tiene.
const STALL_SECONDS: float = 12.0
const COLLECT_TIMEOUT: float = 180.0
const DISMOUNT_TIMEOUT: float = 25.0
const BOARD_TIMEOUT: float = 45.0
## Vendar a bordo a uno que sigue en pie (s), como BuddyAid.
const DRESS_SECONDS: float = 6.0
const LYING: Array[HealthComponent.State] = [HealthComponent.State.CRITICAL, HealthComponent.State.DOWNED, HealthComponent.State.STABILIZED]

var vehicle: TrackedVehicle
var phase: Phase = Phase.IDLE
## Curas que le quedan al botiquín del vehículo (un tratamiento gasta una; la RCP y vendar, no).
var kits: int = 0
var last_outcome: String = ""
## Subidos tendidos y curados a bordo desde que empezó.
var loaded_count: int = 0
var treated_count: int = 0

var _care: CasualtyCare
var _dispatcher: CommandDispatcher
## () -> Array[Soldier]: los de la partida.
var _soldiers: Callable
var _faction_id: String = ""
var _phase_time: float = 0.0
var _recheck: float = 0.0
var _stalled: float = 0.0
## Los que iban adentro al empezar: vuelven a subir al final.
var _riders: Array[Soldier] = []
## Heridos con la evacuación anotada en CasualtyCare.
var _offered: Dictionary[String, bool] = {}
var _medic: Soldier
var _patient: Soldier
var _dress_left: float = 0.0


func setup(owner_vehicle: TrackedVehicle, faction_id: String, care: CasualtyCare, dispatcher: CommandDispatcher, soldiers: Callable) -> void:
	vehicle = owner_vehicle
	_faction_id = faction_id
	_care = care
	_dispatcher = dispatcher
	_soldiers = soldiers
	kits = vehicle.definition.medical_kits


func is_active() -> bool:
	return phase != Phase.IDLE


## Juntando heridos: el vehículo no se mueve y la rampa no se cierra.
func is_loading() -> bool:
	return phase in [Phase.DISMOUNT, Phase.COLLECT, Phase.BOARD]


## Por qué no se puede empezar ahora, o "".
func blocker() -> String:
	var crew := vehicle.crew
	if vehicle.damage_model.is_destroyed():
		return "el vehículo está destruido"
	if crew.is_evacuating():
		return "lo están abandonando"
	if crew.is_transferring():
		return "está subiendo o bajando gente"
	if casualties().is_empty() and walking().is_empty() and not _anyone_to_treat():
		return "no hay heridos a %.0f m ni a bordo" % COLLECT_RADIUS
	return ""


## Empieza. Devuelve "" o por qué no. Parar el vehículo es cosa de quien da la orden.
func start() -> String:
	if is_active():
		return "ya está en marcha"
	var reason := blocker()
	if not reason.is_empty():
		last_outcome = reason
		return reason
	loaded_count = 0
	treated_count = 0
	_riders.clear()
	var waiting := casualties()
	var on_foot := walking()
	if waiting.is_empty() and on_foot.is_empty():
		_enter(Phase.CARE)
		return ""
	for role: String in vehicle.crew.occupants:
		if role.begins_with("passenger_") and vehicle.crew.is_capable(role) and not vehicle.crew.occupant(role).health.needs_dressing():
			_riders.append(vehicle.crew.occupant(role))
	vehicle.open_ramp()
	var short := free_seats() < waiting.size() + on_foot.size()
	if not _riders.is_empty() and (short or bearers().size() < mini(waiting.size(), 2)) and vehicle.crew.dismount() > 0:
		_enter(Phase.DISMOUNT)
	else:
		_riders.clear()
		_enter(Phase.COLLECT)
	message.emit("[MED] %s: evacuación médica, %d por cargar" % [vehicle.entity_id, waiting.size() + on_foot.size()])
	return ""


## Corta lo que esté haciendo: los camilleros sueltan, los de a bordo siguen adentro y la rampa sube.
func cancel(reason: String = "cancelada") -> void:
	if not is_active():
		return
	if phase == Phase.BOARD:
		vehicle.crew.dismount_group.cancel_boarding()
	_finish(reason)


## Heridos tendidos del bando cerca de la rampa, lo más urgente primero.
func casualties() -> Array[Soldier]:
	var foot := vehicle.crew.dismount_group.ramp_foot()
	var list: Array[Soldier] = []
	for s: Soldier in _soldiers.call():
		if _is_near(s, foot, COLLECT_RADIUS) and LYING.has(s.health.state):
			list.append(s)
	list.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var ua := _urgency(a)
		var ub := _urgency(b)
		return ua < ub or ua == ub and a.entity_id < b.entity_id)
	return list


## Heridos del bando que siguen en pie cerca de la rampa y no tienen orden del jugador.
func walking() -> Array[Soldier]:
	var foot := vehicle.crew.dismount_group.ramp_foot()
	var list: Array[Soldier] = []
	for s: Soldier in _soldiers.call():
		if _is_near(s, foot, COLLECT_RADIUS) and s.health.state == HealthComponent.State.WOUNDED_MOBILE and _is_free(s):
			list.append(s)
	return list


## Los que pueden ir a buscar: capaces, cerca y sin otra cosa encargada; los sanos primero.
func bearers() -> Array[Soldier]:
	var foot := vehicle.crew.dismount_group.ramp_foot()
	var list: Array[Soldier] = []
	for s: Soldier in _soldiers.call():
		if _is_near(s, foot, BEARER_RADIUS) and s.is_capable() and _is_free(s) and not s.suppression.is_pinned():
			list.append(s)
	return list


func free_seats() -> int:
	var free := 0
	for role in vehicle.crew.roles():
		if role.begins_with("passenger_") and not vehicle.crew.occupants.has(role):
			free += 1
	return free


## A quién se atiende a bordo ahora, o null.
func patient() -> Soldier:
	return _patient


## Heridos adentro que todavía necesitan algo.
func aboard_waiting() -> int:
	var n := 0
	for role: String in vehicle.crew.occupants:
		var s := vehicle.crew.occupant(role)
		if s != null and not s.is_dead() and (LYING.has(s.health.state) or s.health.needs_dressing()):
			n += 1
	return n


func status_text() -> String:
	var what := ""
	match phase:
		Phase.IDLE:
			return ""
		Phase.DISMOUNT:
			what = "bajan los camilleros"
		Phase.COLLECT:
			what = "faltan %d por cargar" % casualties().size()
		Phase.BOARD:
			what = "subiendo"
		Phase.CARE:
			what = "atendiendo a bordo"
	if _patient != null:
		what += " · %s atiende a %s" % [_medic.entity_id, _patient.entity_id]
	return "EVAC. MÉDICA: %s · botiquín %d" % [what, kits]


func _physics_process(delta: float) -> void:
	if phase == Phase.IDLE or delta <= 0.0:
		return
	if vehicle.damage_model.is_destroyed() or vehicle.crew.is_evacuating():
		cancel("se abandona el vehículo")
		return
	_phase_time += delta
	_step_care(delta)
	_recheck -= delta
	if _recheck > 0.0:
		return
	_recheck = RECHECK_SECONDS
	match phase:
		Phase.DISMOUNT:
			if not vehicle.crew.is_dismounting() or _phase_time > DISMOUNT_TIMEOUT:
				_enter(Phase.COLLECT)
		Phase.COLLECT:
			_step_collect()
		Phase.BOARD:
			var group := vehicle.crew.dismount_group
			if not group.is_boarding():
				_leave()
			elif _phase_time > BOARD_TIMEOUT:
				group.cancel_boarding()
				_leave()
		Phase.CARE:
			if _patient == null and not _anyone_to_treat():
				_finish("terminada: %d cargado(s), %d curado(s)" % [loaded_count, treated_count])


# --- Juntar --------------------------------------------------------------------------------

func _step_collect() -> void:
	# La rampa pudo quedar a medio camino.
	vehicle.open_ramp()
	var waiting := casualties()
	_drop_offers(waiting)
	var seats := free_seats()
	if waiting.is_empty() or seats == 0 or _phase_time > COLLECT_TIMEOUT:
		if not waiting.is_empty():
			message.emit("[MED] %s: %s, quedan %d afuera" % [vehicle.entity_id, "no hay más asientos" if seats == 0 else "se acabó el tiempo", waiting.size()])
		_board()
		return
	var busy := false
	for i in mini(waiting.size(), seats):
		var victim := waiting[i]
		var attended := victim.health.is_cpr_active() or not _care.rescuer_of(victim.entity_id).is_empty() or _send_for(victim)
		busy = busy or attended
	_stalled = 0.0 if busy else _stalled + RECHECK_SECONDS
	if _stalled >= STALL_SECONDS:
		message.emit("[MED] %s: nadie puede traer a %d herido(s)" % [vehicle.entity_id, waiting.size()])
		_board()


## Manda al que llega antes a buscar a `victim` (o a reanimarlo). Falso si no puede ninguno.
func _send_for(victim: Soldier) -> bool:
	if not _offered.has(victim.entity_id):
		var evacuation := CasualtyCare.Evacuation.new()
		evacuation.label = "la rampa de %s" % vehicle.entity_id
		evacuation.route = vehicle.crew.dismount_group.route_to_ramp
		evacuation.load = _load
		_care.set_evacuation(victim.entity_id, evacuation)
		_offered[victim.entity_id] = true
	var steps: Array[Array] = [[CasualtyCare.Kind.EVACUATE, Command.Kind.EVACUATE], [CasualtyCare.Kind.TREAT, Command.Kind.TREAT]]
	if victim.health.state == HealthComponent.State.CRITICAL:
		steps = [[CasualtyCare.Kind.CPR, Command.Kind.CPR]]
	var near := bearers()
	near.erase(victim)
	near.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		return a.global_position.distance_squared_to(victim.global_position) < b.global_position.distance_squared_to(victim.global_position))
	for step in steps:
		for s in near:
			if not _care.check_start(s, victim.entity_id, step[0]).is_empty():
				continue
			# Recién bajado, lo conduce el grupo del vehículo: queda libre para esta tarea.
			if s.vehicle_group != null:
				s.vehicle_group.call(&"remove", s)
			var command := _dispatcher.create_command(step[1], Command.AUTONOMOUS_ISSUER_ID, _faction_id,
				[s.entity_id] as Array[String], victim.global_position, victim.entity_id)
			if not _dispatcher.submit(command).accepted_actor_ids.is_empty():
				return true
	return false


## Sube tendido a `victim` (lo llama CasualtyCare con el herido al pie de la rampa).
func _load(victim: Soldier) -> String:
	if not is_loading():
		return "la evacuación se canceló"
	if vehicle.ramp != null and not vehicle.ramp.is_open():
		vehicle.open_ramp()
		return CasualtyCare.LOAD_WAIT
	for role in vehicle.crew.roles():
		if role.begins_with("passenger_") and not vehicle.crew.occupants.has(role):
			victim.board_lying()
			if vehicle.crew.mount(victim, role):
				loaded_count += 1
				message.emit("[MED] %s a bordo de %s" % [victim.entity_id, vehicle.entity_id])
				return ""
	return "no quedan asientos"


## Suben los heridos que caminan y, con lo que sobra, los que habían bajado.
func _board() -> void:
	_drop_offers([] as Array[Soldier])
	var seats := free_seats()
	var list: Array[Soldier] = []
	for s: Soldier in walking() + _riders:
		if list.size() < seats and is_instance_valid(s) and s.is_capable() and not s.is_aboard() and not list.has(s) and _is_free(s):
			list.append(s)
	var group := vehicle.crew.dismount_group
	for s in list:
		group.adopt(s)
	if list.is_empty() or group.board(list) == 0:
		_leave()
		return
	_enter(Phase.BOARD)


func _leave() -> void:
	vehicle.crew.dismount_group.close_ramp_later(1.0)
	_enter(Phase.CARE)


# --- A bordo -------------------------------------------------------------------------------

func _step_care(delta: float) -> void:
	if _patient != null and (not is_instance_valid(_patient) or not is_instance_valid(_medic) or not _patient.is_aboard() \
			or _patient.is_dead() or not _medic.is_aboard() or not _medic.is_capable()):
		_stop_care("el que atendía ya no puede")
	if _patient == null:
		_begin_care()
		return
	var health := _patient.health
	if health.is_cpr_active():
		if health.complete_cpr():
			_patient = null
	elif health.is_treatment_active():
		if health.complete_treatment():
			treated_count += 1
			kits -= 1
			message.emit("[MED] %s se recupera a bordo de %s" % [_patient.entity_id, vehicle.entity_id])
			_patient = null
	elif health.needs_dressing() and _patient.is_capable():
		_dress_left -= delta
		if _dress_left <= 0.0:
			health.dress_wounds(_medic.entity_id)
			treated_count += 1
			_patient = null
	else:
		_patient = null


func _begin_care() -> void:
	var worst := _next_patient()
	if worst == null:
		return
	_medic = _find_medic(worst)
	if _medic == null:
		return
	var refused := ""
	if worst.health.state == HealthComponent.State.CRITICAL:
		refused = worst.health.start_cpr(_medic.entity_id)
	elif LYING.has(worst.health.state):
		refused = worst.health.start_treatment(_medic.entity_id)
	else:
		_dress_left = DRESS_SECONDS
	if refused.is_empty():
		_patient = worst


func _stop_care(reason: String) -> void:
	if is_instance_valid(_patient):
		_patient.health.cancel_cpr(reason)
		_patient.health.cancel_treatment()
	_patient = null
	_medic = null


## El de a bordo que más apura y al que se le puede hacer algo, o null.
func _next_patient() -> Soldier:
	var best: Soldier = null
	for role: String in vehicle.crew.occupants:
		var s := vehicle.crew.occupant(role)
		if s == null or s.is_dead():
			continue
		var health := s.health
		var able := health.needs_dressing() and s.is_capable()
		if health.state == HealthComponent.State.CRITICAL:
			able = health.cpr_blocker().is_empty()
		elif LYING.has(health.state):
			able = kits > 0 and health.treatment_blocker().is_empty()
		if able and (best == null or _urgency(s) < _urgency(best)):
			best = s
	return best


## Con alguien a quien atender y quién lo atienda (el abatido sin botiquín espera: en crítico, todavía hay RCP).
func _anyone_to_treat() -> bool:
	for role: String in vehicle.crew.occupants:
		var s := vehicle.crew.occupant(role)
		if s != null and s.health.state == HealthComponent.State.DOWNED:
			return _find_medic(s) != null
	var next := _next_patient()
	return next != null and _find_medic(next) != null


## Un pasajero capaz (mejor si está sano); si no hay, el comandante. El conductor y el artillero siguen en lo suyo.
func _find_medic(for_patient: Soldier) -> Soldier:
	var best: Soldier = null
	for role: String in vehicle.crew.occupants:
		var s := vehicle.crew.occupant(role)
		if not role.begins_with("passenger_") or s == null or s == for_patient or not s.is_capable():
			continue
		if best == null or best.health.current < s.health.current:
			best = s
	var commander := vehicle.crew.occupant("commander")
	return best if best != null or commander == null or commander == for_patient or not commander.is_capable() else commander


# --- Internos ------------------------------------------------------------------------------

func _enter(next: Phase) -> void:
	phase = next
	_phase_time = 0.0
	_recheck = 0.0
	_stalled = 0.0


func _finish(outcome: String) -> void:
	var was_loading := is_loading()
	phase = Phase.IDLE
	last_outcome = outcome
	_stop_care(outcome)
	_drop_offers([] as Array[Soldier])
	_riders.clear()
	if was_loading:
		vehicle.crew.dismount_group.close_ramp_later(1.0)
	message.emit("[MED] %s: evacuación médica: %s" % [vehicle.entity_id, outcome])


## Deja de ofrecer la evacuación a los que no están en `keep` (y corta la que estuviera en curso).
func _drop_offers(keep: Array[Soldier]) -> void:
	var ids: Array[String] = []
	for s in keep:
		ids.append(s.entity_id)
	for id: String in _offered.keys():
		if not ids.has(id):
			_care.set_evacuation(id, null)
			_offered.erase(id)


func _is_near(s: Soldier, foot: Vector3, radius: float) -> bool:
	return is_instance_valid(s) and s.faction_id == _faction_id and not s.is_aboard() and not s.surrendered and not s.is_dead() \
		and GroundMath.reach_distance(s.global_position, foot) <= radius


func _is_free(s: Soldier) -> bool:
	return not _dispatcher.has_player_order(s.entity_id) and (s.vehicle_group == null or s.vehicle_group == vehicle.crew.dismount_group)


## Menos es más urgente: críticos por lo que les queda, abatidos por el sangrado, estabilizados, y los que caminan.
static func _urgency(s: Soldier) -> float:
	var left := s.health.seconds_left()
	match s.health.state:
		HealthComponent.State.CRITICAL:
			return maxf(left, 0.0)
		HealthComponent.State.DOWNED:
			return 100.0 + (left if left >= 0.0 else 500.0)
		HealthComponent.State.STABILIZED:
			return 1000.0
	return 2000.0
