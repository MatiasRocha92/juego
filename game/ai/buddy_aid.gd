class_name BuddyAid
extends Node

## JUG-055 (D239): un compañero cura al herido que sigue en pie. Un brazo herido no se lo puede
## vendar él solo (dispara peor y recarga más lento hasta entonces) y una pierna que se vendó él
## mismo (SelfAid) le deja el paso de herido hasta que lo cure otro. Quien cura va hasta él, se
## arrodilla a su lado (el del miembro herido) y en AID_SECONDS le cura todas las heridas
## (`HealthComponent.dress_wounds`): sin penalizaciones, y si solo lo habían herido en los
## miembros, vuelve a andar como sano.
##
## Cuándo, por sí solos (como SelfAid y la política de rescate de D121):
## - El herido: quieto, sin orden del jugador ni otra acción, y a cubierto o tranquilo (sin
##   supresión y sin enemigos a la vista).
## - Quien cura: el compañero libre más cercano por la ruta, a menos de AUTO_RANGE, sin supresión,
##   sin orden del jugador ni otra acción. Primero los de su escuadrón; si no hay ninguno, de otro
##   cuyo escuadrón no esté en rescate MANUAL. Con el del herido en MANUAL, nadie va solo.
## Por orden del jugador (TREAT sobre un herido capaz, `CommandDispatcher`): basta con que el herido
## necesite la curación, no esté ocupado y haya ruta; va el seleccionado que llega antes.
##
## Mientras dura, los dos están ocupados (`Soldier.is_tending`, y `has_player_order` en el
## dispatcher): la IA no los mueve. Una orden para cualquiera de los dos (salvo la postura de
## fuego) la interrumpe, igual que que alguno caiga, que se separen o que no llegue.
## Escribe `aid_patient_id`, `aid_helper_id`, `aid_activity` y `aid_progress` de los dos (nadie
## más); CasualtyCare pasa `aid_activity` a `care_activity` (quien cura, TREAT: arrodillado con el
## fusil colgado). El tiempo es el del reloj de simulación.

signal member_finished(command_id: String, entity_id: String, outcome: OrderOutcome.Kind)
signal aid_finished(helper_id: String, patient_id: String)

## Lo que tarda en curarlo, ya a su lado.
const AID_SECONDS: float = 6.0
const RECHECK_SECONDS: float = 0.5
## Por sí solos, quien cura está a menos de esto por la ruta.
const AUTO_RANGE: float = 30.0
## Dónde se arrodilla: a esta distancia del herido, de su lado herido (o el más cercano).
const SPOT_DISTANCE: float = 0.75
## Si el punto del lado herido queda más lejos que esto en el navmesh, el del lado de quien llega.
const SPOT_MAX_SHIFT: float = 0.3
const ARRIVE_DISTANCE: float = 0.15
## Ya a su lado: a esta distancia del punto, o en contacto (CONTACT_DISTANCE) y parado.
const SPOT_REACH: float = 0.35
const CONTACT_DISTANCE: float = 1.2
## Curando, si se separan más que esto se interrumpe.
const SEPARATED_DISTANCE: float = 1.6
## Si el herido se aleja esto del punto al que se va, se recalcula.
const REPATH_DISTANCE: float = 0.6
## Plazo para llegar.
const APPROACH_SECONDS: float = 40.0
const MAX_PATH_END_ERROR: float = 0.5
const SINGLE_HELPER: String = "va %s (la curación es para un solo soldado)"
const STARTED_TEXT: String = "[MED] %s va a curar a %s (%s)"
const FINISHED_TEXT: String = "[MED] %s curó a %s"
const INTERRUPTED_TEXT: String = "[MED] curación de %s a %s interrumpida: %s"

enum Phase { APPROACH, ACTION }

class Job:
	extends RefCounted
	var command_id: String = ""
	var helper_id: String = ""
	var patient_id: String = ""
	var phase: Phase = Phase.APPROACH
	var spot: Vector3 = Vector3.INF
	## Dónde estaba el herido al calcular el punto.
	var anchor: Vector3 = Vector3.INF
	var deadline_tick: int = -1
	var started_tick: int = -1
	var done_tick: int = -1
	## Moviéndolo esta misma clase: el SUPERSEDED de su marcha anterior no es una interrupción.
	var redirecting: bool = false


var enabled: bool = true
## Escuadrones y su política de rescate (D121); sin ellos, cualquiera del bando.
var squads: SquadRoster
## Curaciones empezadas, terminadas e interrumpidas (pruebas y medidas).
var started_count: int = 0
var finished_count: int = 0
var interrupted_count: int = 0
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _cover: CoverService
var _clock: SimulationClock
var _peek: PeekController
var _map: RID
var _soldiers: Array[Soldier] = []
## helper_id → Job; patient_id → helper_id.
var _jobs: Dictionary = {}
var _patients: Dictionary = {}
var _next_check_tick: int = 0


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, clock: SimulationClock,
		cover: CoverService = null, peek: PeekController = null) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_clock = clock
	_cover = cover
	_peek = peek
	dispatcher.command_resolved.connect(_on_command_resolved)


func set_navigation_map(map: RID) -> void:
	_map = map


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	# Al caer cualquiera de los dos se acaba en ese momento (un caído no tiene nada en curso).
	soldier.health.incapacitated.connect(func(_event: DamageEvent) -> void:
		_drop(soldier.entity_id, OrderOutcome.Kind.ACTOR_DOWN, "fuera de combate"))
	soldier.order_finished.connect(_on_order_finished)
	soldier.tree_exiting.connect(func() -> void:
		_drop(soldier.entity_id, OrderOutcome.Kind.FAILED, "ya no está")
		_soldiers.erase(soldier))


## Está en una curación, como quien cura o como herido.
func is_involved(entity_id: String) -> bool:
	return _jobs.has(entity_id) or _patients.has(entity_id)


func is_helping(entity_id: String) -> bool:
	return _jobs.has(entity_id)


## Quién cura a `patient_id`, o "".
func helper_of(patient_id: String) -> String:
	return _patients.get(patient_id, "")


## Segundos que le faltan a la curación de quien cura `helper_id` (ya curando), o -1.
func seconds_left(helper_id: String) -> float:
	var job: Job = _jobs.get(helper_id)
	if job == null or job.phase != Phase.ACTION:
		return -1.0
	return maxf(job.done_tick - _clock.tick, 0) / float(SimulationClock.TICKS_PER_SECOND)


## Lo que hace, para el HUD, o "".
func describe(entity_id: String) -> String:
	var job: Job = _jobs.get(entity_id)
	if job != null:
		if job.phase == Phase.APPROACH:
			return "yendo a curar a %s" % job.patient_id
		return "curando a %s (%.1f s)" % [job.patient_id, seconds_left(entity_id)]
	var helper: String = _patients.get(entity_id, "")
	if helper.is_empty():
		return ""
	job = _jobs[helper]
	if job.phase == Phase.APPROACH:
		return "esperando a que lo cure %s" % helper
	return "lo cura %s (%.1f s)" % [helper, seconds_left(helper)]


## Por qué no se puede curar a `patient` ahora, o "". `autonomous`: además, la regla de cuándo lo
## hacen por sí solos.
func patient_blocker(patient: Soldier, autonomous: bool) -> String:
	if patient.is_aboard():
		return "va dentro de un vehículo"
	if not patient.is_capable():
		return "el herido no está en pie: necesita tratamiento"
	if not patient.health.needs_aid():
		return "no tiene heridas que curar"
	if _patients.has(patient.entity_id):
		return "ya lo cura %s" % _patients[patient.entity_id]
	if _jobs.has(patient.entity_id) or patient.is_tending() or patient.is_recovering() or patient.is_readying_weapon():
		return "el herido está ocupado en otra acción"
	if not autonomous:
		return ""
	if patient.locomotion.is_moving or patient.locomotion.is_braking() or patient.posture.is_diving():
		return "el herido está en marcha"
	if patient.lean.is_active() or (_peek != null and _peek.is_peeking(patient.entity_id)):
		return "el herido está asomado"
	if _dispatcher.has_player_order(patient.entity_id):
		return "el herido tiene una orden del jugador"
	return _exposure(patient)


## A cubierto, o tranquilo (sin supresión ni enemigos a la vista): ""; si no, por qué no.
func _exposure(patient: Soldier) -> String:
	if _cover != null and _cover.is_in_cover(patient):
		return ""
	if patient.suppression.is_suppressed():
		return "el herido está suprimido y sin cobertura"
	if not patient.memory.visible_records().is_empty():
		return "el herido ve enemigos y está sin cobertura"
	return ""


## Por qué `helper` no puede ir a curar a `patient`, o "".
func helper_blocker(helper: Soldier, patient: Soldier, autonomous: bool) -> String:
	if helper == patient:
		return "no puede curarse a sí mismo"
	if helper.faction_id != patient.faction_id:
		return "el herido es de otro bando"
	if not helper.is_capable():
		return "fuera de combate"
	if _jobs.has(helper.entity_id) or _patients.has(helper.entity_id) or helper.is_tending() \
			or helper.is_recovering() or helper.is_readying_weapon():
		return "ocupado en otra acción"
	if autonomous:
		if _dispatcher.has_player_order(helper.entity_id):
			return "con una orden del jugador"
		if helper.suppression.is_suppressed():
			return "suprimido"
		if helper.posture.is_diving() or helper.lean.is_active() or (_peek != null and _peek.is_peeking(helper.entity_id)):
			return "asomado o lanzándose"
	if path_length(helper, patient) == INF:
		return "no hay ruta hasta el herido"
	return ""


## Largo de la ruta de `helper` hasta `patient` (0 si ya lo toca), o INF.
func path_length(helper: Soldier, patient: Soldier) -> float:
	if GroundMath.reach_distance(helper.global_position, patient.global_position) <= CONTACT_DISTANCE:
		return 0.0
	if not _map.is_valid():
		return INF
	var target := NavigationServer3D.map_get_closest_point(_map, patient.global_position)
	var path := NavigationServer3D.map_get_path(_map, helper.global_position, target, true)
	if path.is_empty() or path[path.size() - 1].distance_to(target) > MAX_PATH_END_ERROR:
		return INF
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## Arranca la curación ya validada: reserva al herido y manda a quien cura. `command_id` vacío: la
## decidieron ellos solos.
func begin(command_id: String, helper: Soldier, patient: Soldier) -> void:
	var job := Job.new()
	job.command_id = command_id
	job.helper_id = helper.entity_id
	job.patient_id = patient.entity_id
	job.deadline_tick = _clock.tick + roundi(APPROACH_SECONDS * SimulationClock.TICKS_PER_SECOND)
	_jobs[helper.entity_id] = job
	_patients[patient.entity_id] = helper.entity_id
	helper.aid_patient_id = patient.entity_id
	patient.aid_helper_id = helper.entity_id
	started_count += 1
	helper.fire_control.cancel(OrderOutcome.Kind.SUPERSEDED)
	helper.fire_control.stop_fire_on_move()
	patient.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	_dispatcher.notify(STARTED_TEXT % [helper.entity_id, patient.entity_id, wounds_text(patient)])
	_approach(job, helper, patient)


## «brazo derecho, pierna izquierda»: las heridas que le quedan por curar.
static func wounds_text(patient: Soldier) -> String:
	var parts := PackedStringArray()
	for zone: String in HealthComponent.LIMB_ZONES:
		if patient.health.wounds.get(zone, HealthComponent.Wound.DRESSED) != HealthComponent.Wound.DRESSED:
			parts.append(HealthComponent.ZONE_TEXT.get(zone, zone))
	return ", ".join(parts)


## El lado herido del herido: el del primer brazo sin curar o, si no, el de la primera pierna.
static func wounded_side(patient: Soldier) -> float:
	for zone: String in ["arm_right", "arm_left", "leg_right", "leg_left"]:
		if patient.health.wounds.get(zone, HealthComponent.Wound.DRESSED) != HealthComponent.Wound.DRESSED:
			return 1.0 if zone.ends_with("right") else -1.0
	return 1.0


## Dónde se arrodilla quien cura: junto al lado herido; si ese punto no está en el navmesh, del lado
## por el que llega.
func spot_for(helper: Soldier, patient: Soldier) -> Vector3:
	var right := GroundMath.flat(patient.global_basis.x).normalized()
	var wanted := patient.global_position + right * wounded_side(patient) * SPOT_DISTANCE
	if not _map.is_valid():
		return wanted
	var spot := NavigationServer3D.map_get_closest_point(_map, wanted)
	if GroundMath.reach_distance(spot, wanted) <= SPOT_MAX_SHIFT:
		return spot
	var toward := GroundMath.flat(helper.global_position - patient.global_position)
	toward = toward.normalized() if toward.length() > 0.01 else right
	return NavigationServer3D.map_get_closest_point(_map, patient.global_position + toward * SPOT_DISTANCE)


func _approach(job: Job, helper: Soldier, patient: Soldier) -> void:
	job.anchor = patient.global_position
	job.spot = spot_for(helper, patient)
	if GroundMath.reach_distance(helper.global_position, job.spot) <= SPOT_REACH:
		return
	job.redirecting = true
	helper.move_to(job.spot, ARRIVE_DISTANCE, Locomotion.MOVE_SPEED)
	job.redirecting = false


func _physics_process(_delta: float) -> void:
	if _clock == null:
		return
	var helper_ids: Array = _jobs.keys()
	helper_ids.sort()
	for helper_id: String in helper_ids:
		var job: Job = _jobs.get(helper_id)
		if job != null:
			_advance(job)
	if not enabled or _clock.tick < _next_check_tick:
		return
	_next_check_tick = _clock.tick + roundi(RECHECK_SECONDS * SimulationClock.TICKS_PER_SECOND)
	_respond()


## Por sí solos: a cada herido que lo necesita y puede, el compañero libre más cercano.
func _respond() -> void:
	for patient in _soldiers:
		if not patient_blocker(patient, true).is_empty():
			continue
		if squads != null and squads.rescue_policy_for(patient.entity_id) == Squad.RescuePolicy.MANUAL:
			continue
		var best := _nearest_helper(patient, true)
		if best == null and squads != null:
			best = _nearest_helper(patient, false)
		if best != null:
			begin("", best, patient)


## El compañero libre más cercano por la ruta (a menos de AUTO_RANGE) para curar a `patient`: de su
## escuadrón (`own_squad`) o de otro que no esté en rescate MANUAL. Sin escuadrones, cualquiera.
func _nearest_helper(patient: Soldier, own_squad: bool) -> Soldier:
	var best: Soldier = null
	var best_length := INF
	for helper in _soldiers:
		if helper.is_aboard():
			continue
		if squads != null:
			if squads.same_squad(helper, patient) != own_squad:
				continue
			if not own_squad and squads.rescue_policy_for(helper.entity_id) == Squad.RescuePolicy.MANUAL:
				continue
		if GroundMath.reach_distance(helper.global_position, patient.global_position) > AUTO_RANGE \
				or not helper_blocker(helper, patient, true).is_empty():
			continue
		var length := path_length(helper, patient)
		if length <= AUTO_RANGE and (best == null or length < best_length \
				or (length == best_length and helper.entity_id < best.entity_id)):
			best = helper
			best_length = length
	return best


func _advance(job: Job) -> void:
	var helper := _registry.get_entity(job.helper_id) as Soldier
	var patient := _registry.get_entity(job.patient_id) as Soldier
	if helper == null or patient == null:
		_end(job, OrderOutcome.Kind.FAILED, "ya no está")
		return
	if not patient.health.needs_dressing():
		_end(job, OrderOutcome.Kind.FAILED, "ya no tiene heridas que curar")
		return
	if job.phase == Phase.APPROACH:
		# Decidida por ellos: si mientras va el herido queda expuesto o a quien va lo suprimen, se
		# deja (el herido vuelve a poder cubrirse). Ya curando, se termina, como SelfAid.
		if job.command_id.is_empty():
			var exposed := _exposure(patient)
			if not exposed.is_empty() or helper.suppression.is_suppressed():
				_end(job, OrderOutcome.Kind.CANCELLED, exposed if not exposed.is_empty() else "quien iba está suprimido")
				return
		if GroundMath.reach_distance(patient.global_position, job.anchor) > REPATH_DISTANCE:
			_approach(job, helper, patient)
			return
		var at_spot := GroundMath.reach_distance(helper.global_position, job.spot) <= SPOT_REACH
		var touching := GroundMath.reach_distance(helper.global_position, patient.global_position) <= CONTACT_DISTANCE
		if at_spot or (touching and not helper.locomotion.is_moving):
			_start_action(job, helper, patient)
			return
		if _clock.tick >= job.deadline_tick:
			_end(job, OrderOutcome.Kind.BLOCKED, "no llega hasta el herido")
		elif not helper.locomotion.is_moving and not helper.locomotion.is_braking():
			_approach(job, helper, patient)
			if not helper.locomotion.is_moving and GroundMath.reach_distance(helper.global_position, job.spot) > SPOT_REACH:
				_end(job, OrderOutcome.Kind.BLOCKED, "no alcanza al herido")
		return
	if GroundMath.reach_distance(helper.global_position, patient.global_position) > SEPARATED_DISTANCE:
		_end(job, OrderOutcome.Kind.FAILED, "se separaron")
		return
	patient.aid_progress = clampf(float(_clock.tick - job.started_tick) / float(maxi(1, job.done_tick - job.started_tick)), 0.0, 1.0)
	if _clock.tick < job.done_tick:
		return
	patient.health.dress_wounds(helper.entity_id)
	finished_count += 1
	_dispatcher.notify(FINISHED_TEXT % [helper.entity_id, patient.entity_id])
	_end(job, OrderOutcome.Kind.FINISHED, "")
	aid_finished.emit(helper.entity_id, patient.entity_id)


## Ya a su lado: los dos se paran y se agachan, de cara; empieza a contar.
func _start_action(job: Job, helper: Soldier, patient: Soldier) -> void:
	job.redirecting = true
	if helper.locomotion.is_moving:
		helper.locomotion.stop()
	if patient.locomotion.is_moving:
		patient.locomotion.stop()
	job.redirecting = false
	job.phase = Phase.ACTION
	job.started_tick = _clock.tick
	job.done_tick = _clock.tick + roundi(AID_SECONDS * SimulationClock.TICKS_PER_SECOND)
	helper.face(patient.global_position - helper.global_position)
	if helper.posture.stance == Posture.Stance.STANDING:
		helper.posture.request(Posture.Stance.CROUCHED)
	if patient.posture.stance == Posture.Stance.STANDING:
		patient.posture.request(Posture.Stance.CROUCHED)
	helper.aid_activity = Soldier.CareActivity.TREAT
	patient.aid_progress = 0.0


func _end(job: Job, outcome: OrderOutcome.Kind, reason: String) -> void:
	if _jobs.get(job.helper_id) != job:
		return
	_jobs.erase(job.helper_id)
	if _patients.get(job.patient_id, "") == job.helper_id:
		_patients.erase(job.patient_id)
	var helper := _registry.get_entity(job.helper_id) as Soldier
	var patient := _registry.get_entity(job.patient_id) as Soldier
	if helper != null:
		helper.aid_patient_id = ""
		helper.aid_activity = Soldier.CareActivity.NONE
		if job.phase == Phase.APPROACH and helper.locomotion.is_moving \
				and outcome not in [OrderOutcome.Kind.SUPERSEDED, OrderOutcome.Kind.CANCELLED]:
			job.redirecting = true
			helper.locomotion.stop()
			job.redirecting = false
	if patient != null:
		patient.aid_helper_id = ""
		patient.aid_progress = 0.0
	if outcome != OrderOutcome.Kind.FINISHED:
		interrupted_count += 1
		_dispatcher.notify(INTERRUPTED_TEXT % [job.helper_id, job.patient_id, reason])
	if not job.command_id.is_empty():
		member_finished.emit(job.command_id, job.helper_id, outcome)


## `entity_id` cae o desaparece: se acaba la curación en la que esté.
func _drop(entity_id: String, outcome: OrderOutcome.Kind, reason: String) -> void:
	var job: Job = _jobs.get(entity_id)
	if job == null and _patients.has(entity_id):
		job = _jobs.get(_patients[entity_id])
		# Quien cura sigue en pie: su orden falla, no cae él.
		if outcome == OrderOutcome.Kind.ACTOR_DOWN:
			outcome = OrderOutcome.Kind.FAILED
			reason = "el herido cayó"
	if job != null:
		_end(job, outcome, reason)


## Mientras va: un bloqueo termina la curación; que le manden otra cosa, también (lo resuelve
## `_on_command_resolved`). Llegar no: el contacto se mira en `_advance`.
func _on_order_finished(entity_id: String, outcome: OrderOutcome.Kind) -> void:
	var job: Job = _jobs.get(entity_id)
	if job == null or job.redirecting or job.phase != Phase.APPROACH:
		return
	if outcome == OrderOutcome.Kind.BLOCKED:
		_end(job, OrderOutcome.Kind.BLOCKED, "camino bloqueado")


## Una orden para quien cura o para el herido (salvo la postura de fuego y la propia orden de
## curar) la interrumpe.
func _on_command_resolved(result: CommandResult) -> void:
	if result.kind == Command.Kind.keys()[Command.Kind.SET_FIRE_STANCE]:
		return
	var stop: bool = result.kind == Command.Kind.keys()[Command.Kind.STOP]
	for actor_id in result.accepted_actor_ids:
		var job: Job = _jobs.get(actor_id)
		if job == null and _patients.has(actor_id):
			job = _jobs.get(_patients[actor_id])
		if job != null and job.command_id != result.command_id:
			_end(job, OrderOutcome.Kind.CANCELLED if stop else OrderOutcome.Kind.SUPERSEDED,
				"detenido" if stop else "otra orden")
