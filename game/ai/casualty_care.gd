class_name CasualtyCare
extends Node

## Atención a compañeros caídos (doc 09; D101 RCP, D102 tratamiento y rescate). Uno por batalla.
## Dos acciones: RCP al crítico (orden CPR) y tratamiento al abatido (orden TREAT). La orden
## (del jugador o propia, emisor `auto`) la valida el dispatcher con `check_start` y la
## arranca aquí con `begin`: se reserva la víctima para un solo rescatista y este corre hasta
## ella. En contacto, HealthComponent.start_cpr o, con una carga de botiquín reservada
## (la suya o, si no tiene, la del herido; transacción con ID), start_treatment. Si se
## acepta, el rescatista se para, se agacha y la hace; al cumplirse, complete_*: estabilizado.
## Antes de tratar, RescuePlanner elige la cobertura a 50 m a la que arrastrarlo (o por qué
## no). Con destino (D103): el rescatista corre al punto de agarre (DragRelation.DRAG_DISTANCE
## por la ruta de pareja hacia el destino), replanifica al llegar, agarra el chaleco
## GRIP_SECONDS, reserva el puesto y lo arrastra de espaldas por el navmesh de pareja
## (DragRelation mueve al herido). Al llegar, o si se bloquea o el plazo ya no alcanza, lo
## suelta y lo trata donde quedó. Si el puesto desaparece, replanifica con los plazos de
## siempre. Sin destino, lo trata en el sitio.
## Corre con prioridad de física alta, después de los soldados: en cada tick se resuelven
## primero los daños y vencimientos, después el inicio y después el final, y un rescatista
## abatido en el mismo tick ya no completa nada (doc 09, orden de resolución).
## La orden termina (`member_finished`) al estabilizar (FINISHED), si la víctima muere o la
## acción no se acepta (FAILED), si el camino se bloquea (BLOCKED), con un STOP (CANCELLED), otra
## orden (SUPERSEDED) o si el rescatista cae (ACTOR_DOWN). Una acción interrumpida se cancela
## en HealthComponent (la RCP aplica su política de plazo) y la carga reservada se libera.
## Si el abatido empeora a crítico mientras lo tratan, el mismo rescatista pasa a la RCP.
## Respuesta propia (D102): cuando alguien cae, y cada RECHECK_SECONDS mientras siga sin nadie,
## va el compañero capaz y no inmovilizado que sabe de la caída (la vio, oyó o vio al
## abatido pedir ayuda, D110; está muy cerca o ve el cuerpo) y llega antes, con tiempo para la acción. Primero
## los más urgentes. Si un rescatista cae, el siguiente espera RETRY_SECONDS, y tras
## MAX_RESCUERS_LOST se abandona (sin cadenas de rescatistas). Si no hay nadie, se dice por
## qué una vez por episodio. Respeta `enabled` y los de AutonomousCover, como ContactSearch.
## D121: la política de rescate del escuadrón del herido (SquadRoster) decide si hay respuesta
## propia. MANUAL: ninguna (se avisa una vez y espera la orden del jugador). PRUDENT: solo los
## de su escuadrón (si en él no queda nadie capaz, de otro que no esté en manual), no
## suprimidos, y si una amenaza que conoce el compañero ve al herido, solo
## si alguien puede cubrirlo con fuego. IMMEDIATE (o sin escuadrones): lo de D102.

signal member_finished(command_id: String, entity_id: String, outcome: OrderOutcome.Kind)

## JUG-298 (D577): EVACUATE lo arrastra hasta la rampa de un vehículo y lo sube (`set_evacuation`).
enum Kind { CPR, TREAT, EVACUATE }
## LOAD: junto a la rampa con el herido, esperando a poder subirlo.
enum Phase { APPROACH, GRIP, DRAG, ACTION, LOAD }

## Distancia en el plano a la que el rescatista toca a la víctima.
const CONTACT_DISTANCE: float = 1.2
const CONTACT_HEIGHT: float = 0.5
## A dónde se le manda: más cerca que el contacto, para que lo alcance antes de frenar.
const APPROACH_ARRIVE_DISTANCE: float = 0.8
const ETA_MARGIN_SECONDS: float = 0.25
## Margen sobre carrera + tratamiento frente al sangrado que queda.
const TREAT_MARGIN_SECONDS: float = 1.0
## Sin línea de vista se nota la caída de quien está muy cerca; con ella, hasta PERCEIVE_RANGE.
const NEAR_RANGE: float = 6.0
const PERCEIVE_RANGE: float = 60.0
## El abatido consciente pide ayuda (HelpCalls, D110): cada llamada se oye hasta aquí (doc 09: estímulo local).
const CALL_RANGE: float = 20.0
## Altura del cuerpo en el suelo a la que se mira.
const LYING_HEIGHT: float = 0.4
## Altura de la mano levantada en el gesto de ayuda (D110; en la animación, de 1,2 a 1,4 m).
const HAND_HEIGHT: float = 1.1
## Quien sabe de un compañero caído sin estabilizar a esta distancia no avanza hacia el
## contacto (ContactSearch, D102).
const HOLD_RADIUS: float = 50.0
const RECHECK_SECONDS: float = 0.25
const RETRY_SECONDS: float = 3.0
const MAX_RESCUERS_LOST: int = 2
const MAX_PATH_END_ERROR: float = 0.5
const WORLD_LAYER_MASK: int = 1
const PHYSICS_PRIORITY: int = 10
## Agarre del chaleco antes de arrastrar (D103; D115: 0,7 s, la animación `grip` de 17 fotogramas).
const GRIP_SECONDS: float = 0.7
## A esta distancia del punto de agarre ya puede agarrar.
const GRIP_REACH: float = 0.4
const GRIP_ARRIVE_DISTANCE: float = 0.25
## Llegada al final de la ruta de pareja arrastrando (el herido queda detrás, en el punto de reposo del plan).
const DRAG_ARRIVE_DISTANCE: float = 0.3
## Una ruta de arrastre más corta que esto no compensa: se trata en el sitio.
const MIN_DRAG_LENGTH: float = 1.5
## Los demás seleccionados de una orden de RCP o tratamiento (%s: quien va).
const SINGLE_RESCUER: String = "va %s (la atención es para un solo soldado)"
const NO_SUPPLIES: String = "sin botiquín (ni él ni el herido)"
const ACTION_TEXT: Dictionary = {Kind.CPR: "RCP", Kind.TREAT: "tratamiento", Kind.EVACUATE: "la evacuación de"}
const ARRIVED_TEXT: String = "en el destino"
## Fuego de cobertura del rescate (D104): duración de la supresión, con margen y límites.
const COVER_FIRE_MARGIN_SECONDS: float = 2.0
const COVER_FIRE_MIN_SECONDS: float = 3.0
## Tope de 12 s y munición mínima de quien cubre (D105): una supresión de 19 s vació a uno y la
## pelea acabó en tablas entre dos soldados sin munición.
const COVER_FIRE_MAX_SECONDS: float = 12.0
const COVER_FIRE_MIN_ROUNDS: int = 45
## Lado protegido (D105): altura de quien atiende de rodillas, distancia al herido de los puntos
## que se prueban (8 direcciones) y margen para que el punto quede en contacto.
const KNEEL_HEIGHT: float = 0.9
const TREAT_SPOT_DISTANCE: float = 0.8
const TREAT_SPOT_DIRECTIONS: int = 8
const TREAT_SPOT_MARGIN: float = 0.15
## Llegada al lado elegido.
const TREAT_SPOT_ARRIVE_DISTANCE: float = 0.25
## RCP sobre el pecho (D113): el pecho del herido tendido está a CHEST_FROM_HIPS de su nodo (la
## cadera) hacia la cabeza, que apunta a su frente. Quien reanima se arrodilla a un lado, de
## cara al pecho, a CPR_HAND_REACH (donde la animación «cpr» pone las manos) y llega con
## precisión. Si el punto exacto no está en el navmesh, se acerca como antes.
const CHEST_FROM_HIPS: float = 0.28
const CPR_HAND_REACH: float = 0.42
const CPR_SPOT_ARRIVE_DISTANCE: float = 0.05
const CPR_SPOT_MAX_SHIFT: float = 0.1
## Lo que suma a la carrera ir del contacto (1,2 m) al lado del pecho: hasta 1,7 m, el último
## metro frenando (unos 0,35 s).
const CPR_SPOT_SECONDS: float = 0.4
## Rescate prudente (D121): amenazas recordadas con menos confianza no cuentan como «lo ven».
const PRUDENT_MIN_CONFIDENCE: float = 0.3
const OTHER_SQUAD: String = "de otro escuadrón"
const SUPPRESSED: String = "suprimido"
const EXPOSED: String = "expuesto sin fuego de cobertura"
## Sitios por fila de cada cara de cobertura que se planean para un rescate (D125).
const RESCUE_SITES_PER_SURFACE: int = 2
## Lo que contesta `Evacuation.load` mientras la rampa todavía no está abajo.
const LOAD_WAIT: String = "esperar"


## JUG-298: a dónde y cómo se evacua a un herido. La atención no sabe de vehículos: los datos los pone quien evacua.
class Evacuation:
	var label: String = ""
	## (desde: Vector3) -> Array[Vector3]: puntos por los que pasar; el último, el pie de la rampa.
	var route: Callable
	## (herido: Soldier) -> String: lo sube. "" si subió, LOAD_WAIT si hay que esperar, o por qué no se puede.
	var load: Callable


class Job:
	var command_id: String = ""
	var rescuer_id: String = ""
	var victim_id: String = ""
	var kind: Kind = Kind.CPR
	var phase: Phase = Phase.APPROACH
	## Carga de botiquín reservada (tratamiento): de quién y con qué transacción.
	var kit_owner_id: String = ""
	var transaction_id: String = ""
	var plan: RescuePlanner.Plan = null
	## Arrastre (D103): relación en curso, puesto de destino, fin del agarre y si ya no toca
	## arrastrar (hecho, descartado o interrumpido).
	var drag: DragRelation = null
	var destination_id: String = ""
	var grip_end_tick: int = -1
	var drag_done: bool = false
	var regripped: bool = false
	## Compañero que lo cubre con fuego (D104), o "".
	var supporter_id: String = ""
	## Ya se buscó quién lo cubra en esta fase (se vuelve a buscar al empezar el arrastre o el
	## tratamiento tras la RCP, si ya no lo cubre nadie).
	var cover_requested: bool = false
	## Estabilizado sin botiquín (D105): solo se le pone a cubierto (arrastre) y pide evacuación.
	var shelter_only: bool = false
	## Lado del herido desde el que tratarlo (D105), o INF.
	var treat_spot: Vector3 = Vector3.INF

	## Debe arrastrar antes de tratar.
	func wants_drag() -> bool:
		return kind != Kind.CPR and plan != null and not plan.in_place and not drag_done


var enabled: bool = true
## JUG-298: herido (ID) → Evacuation, mientras alguien organiza su evacuación.
var _evacuations: Dictionary = {}
## Escuadrones y su política de rescate (D121); sin ellos, IMMEDIATE.
var squads: SquadRoster
## Avisos de rescate manual dados (pruebas).
var manual_notice_count: int = 0
## Acciones empezadas y víctimas estabilizadas (pruebas y medidas).
var cpr_started_count: int = 0
var treatment_started_count: int = 0
var stabilized_count: int = 0
var treated_count: int = 0
## Arrastres empezados (D103).
var drag_count: int = 0
## Coberturas con fuego dadas a un rescate (D104).
var cover_fire_count: int = 0
## Estabilizados sin botiquín puestos a cubierto (D105); victim_id → episodio.
var sheltered_count: int = 0
## Compañeros que se enteraron de una caída por una llamada de ayuda, oída o vista (D110).
var help_heard_count: int = 0
var help_seen_count: int = 0
var _sheltered: Dictionary = {}
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _clock: SimulationClock
var _cover_ai: AutonomousCover
var _peek: PeekController
var _cover: CoverService
var _map: RID
var _pair_map: RID
var _soldiers: Array[Soldier] = []
## rescuer_id → Job.
var _jobs: Dictionary = {}
## victim_id → rescuer_id.
var _reserved: Dictionary = {}
## victim_id → tick de la próxima búsqueda de alguien que vaya.
var _waiting: Dictionary = {}
## victim_id → episode_id en el que ya se dijo que nadie puede ir (o que se abandona).
var _reported: Dictionary = {}
## rescuer_id → episode_id de la víctima de la que lo apartó una orden: no se le vuelve a mandar.
var _relieved: Dictionary = {}
## victim_id → {"episode": episode_id, "ids": {ally_id: true}}: quién sabe de esa caída.
var _aware: Dictionary = {}
## victim_id → {"episode": episode_id, "count": rescatistas abatidos atendiéndolo}.
var _lost: Dictionary = {}
## supporter_id → {"rescuer": rescuer_id, "command": command_id}: quién cubre a quién (D104).
var _covering: Dictionary = {}
var _transaction_serial: int = 0


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, clock: SimulationClock,
		cover_ai: AutonomousCover = null, peek: PeekController = null, cover: CoverService = null) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_clock = clock
	_cover_ai = cover_ai
	_peek = peek
	_cover = cover
	process_physics_priority = PHYSICS_PRIORITY
	dispatcher.command_resolved.connect(_on_command_resolved)
	if cover != null:
		cover.candidate_removed.connect(_on_candidate_removed)


## `pair_map`: navmesh de pareja para arrastrar (D103); si no es válido, se arrastra por `map`.
func set_navigation_map(map: RID, pair_map: RID = RID()) -> void:
	_map = map
	_pair_map = pair_map


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	soldier.tree_exiting.connect(func() -> void: _soldiers.erase(soldier))
	soldier.went_down.connect(func(entity_id: String, _killer_id: String) -> void:
		_on_down(entity_id))
	soldier.health.state_changed.connect(func(state: HealthComponent.State) -> void:
		_on_health_state(soldier, state))
	soldier.order_finished.connect(_on_order_finished)


func is_caring(entity_id: String) -> bool:
	return _jobs.has(entity_id)


## Cubre con fuego a un rescatista (D104): la IA no lo interrumpe.
func is_covering(entity_id: String) -> bool:
	return _covering.has(entity_id)


## A quién cubre `entity_id` (rescatista), o "".
func rescuer_covered_by(entity_id: String) -> String:
	var entry: Dictionary = _covering.get(entity_id, {})
	return entry.get("rescuer", "")


## JUG-298: desde ahora `victim_id` se puede evacuar (Kind.EVACUATE) por ahí; null lo quita.
func set_evacuation(victim_id: String, evacuation: Evacuation) -> void:
	if evacuation == null:
		_evacuations.erase(victim_id)
		var job: Job = _jobs.get(rescuer_of(victim_id))
		if job != null and job.kind == Kind.EVACUATE:
			var rescuer := _registry.get_entity(job.rescuer_id) as Soldier
			_end(job, OrderOutcome.Kind.CANCELLED, "se cortó la evacuación")
			if rescuer != null:
				rescuer.locomotion.stop()
	else:
		_evacuations[victim_id] = evacuation


## Quién tiene reservada a `victim_id`, o "".
func rescuer_of(victim_id: String) -> String:
	return _reserved.get(victim_id, "")


## Plan de dónde tratar del rescatista `entity_id` (tratamiento), o null.
func plan_of(entity_id: String) -> RescuePlanner.Plan:
	var job: Job = _jobs.get(entity_id)
	return job.plan if job != null else null


## Arrastre en curso del rescatista `entity_id`, o null.
func drag_of(entity_id: String) -> DragRelation:
	var job: Job = _jobs.get(entity_id)
	return job.drag if job != null else null


## Todos los arrastres en curso (presentación e invariantes).
func drags() -> Array[DragRelation]:
	var result: Array[DragRelation] = []
	for job: Job in _jobs.values():
		if job.drag != null:
			result.append(job.drag)
	return result


## Acción que necesita el herido: RCP si está crítico, tratamiento si no.
static func kind_for(victim: Soldier) -> Kind:
	return Kind.CPR if victim.health.state == HealthComponent.State.CRITICAL else Kind.TREAT


## «corriendo a reanimar a X», «corriendo a atender a X», «haciendo RCP a X (1.4 s)» o
## «tratando a X (2.0 s)», o "".
func describe(entity_id: String) -> String:
	var job: Job = _jobs.get(entity_id)
	if job == null:
		return ""
	if job.phase == Phase.APPROACH:
		if job.shelter_only:
			return "yendo a poner a cubierto a %s" % job.victim_id
		if job.kind == Kind.EVACUATE:
			return "yendo a cargar a %s" % job.victim_id
		return ("corriendo a reanimar a %s" if job.kind == Kind.CPR else "corriendo a atender a %s") % job.victim_id
	if job.phase == Phase.GRIP:
		var held := _registry.get_entity(job.victim_id) as Soldier
		return "agarrando a %s %s" % [job.victim_id, DragRelation.anchor_text(grip_anchor(job.plan, held))]
	var victim := _registry.get_entity(job.victim_id) as Soldier
	if job.phase == Phase.LOAD:
		return "subiendo a %s" % job.victim_id
	if job.phase == Phase.DRAG:
		var rescuer := _registry.get_entity(job.rescuer_id) as Soldier
		return "arrastrando a %s a %s (%.0f m)" % [job.victim_id, job.destination_id if job.kind != Kind.EVACUATE else job.plan.candidate_id, rescuer.locomotion.remaining_path_length()]
	if job.kind == Kind.CPR:
		return "haciendo RCP a %s (%.1f s)" % [job.victim_id, victim.health.cpr_seconds_left()]
	return "tratando a %s (%.1f s)" % [job.victim_id, victim.health.treatment_seconds_left()]


## El soldado sabe de un compañero caído, sin estabilizar, a menos de HOLD_RADIUS: no debe
## avanzar dejándolo atrás (ContactSearch).
func knows_casualty_near(soldier: Soldier) -> bool:
	for victim_id: String in _aware:
		var entry: Dictionary = _aware[victim_id]
		if not entry["ids"].has(soldier.entity_id):
			continue
		var victim := _registry.get_entity(victim_id) as Soldier
		if victim != null and victim.health.episode_id == entry["episode"] \
				and victim.health.state in [HealthComponent.State.DOWNED, HealthComponent.State.CRITICAL] \
				and GroundMath.reach_distance(victim.global_position, soldier.global_position) <= HOLD_RADIUS:
			return true
	return false


## Por qué `rescuer` no puede ir a hacer `kind` a `victim_id`, o "" si puede.
func check_start(rescuer: Soldier, victim_id: String, kind: Kind) -> String:
	var victim := _registry.get_entity(victim_id) as Soldier
	if victim == null:
		return "herido desconocido"
	if victim.faction_id != rescuer.faction_id:
		return "el herido es de otro bando"
	if victim == rescuer:
		return "no puede atenderse a sí mismo"
	var holder := rescuer_of(victim_id)
	if not holder.is_empty() and holder != rescuer.entity_id:
		return "ya lo atiende %s" % holder
	if kind == Kind.EVACUATE:
		return evacuation_blocker(rescuer, victim)
	var blocker := victim.health.cpr_blocker() if kind == Kind.CPR else victim.health.treatment_blocker()
	if not blocker.is_empty():
		return blocker
	var eta := eta_seconds(rescuer, victim)
	if eta == INF:
		return "no hay ruta hasta el herido"
	if kind == Kind.TREAT and _kit_owner(rescuer, victim) == null:
		# Sin botiquín, al estabilizado aún se le puede poner a cubierto (D105).
		if not is_stabilized(victim):
			return NO_SUPPLIES
		return shelter_blocker(rescuer, victim)
	var left := victim.health.seconds_left()
	if left < 0.0:
		return ""
	if kind == Kind.CPR:
		eta += cpr_spot_seconds(rescuer, victim)
	if kind == Kind.CPR and eta >= left:
		return "no llega a tiempo (%.1f s de carrera, quedan %.1f s)" % [eta, left]
	if kind == Kind.TREAT and eta + HealthComponent.TREATMENT_SECONDS + TREAT_MARGIN_SECONDS >= left:
		return "no llega a tiempo (%.1f s de carrera + %.0f s de tratamiento, sangra %.1f s)" % [eta,
			HealthComponent.TREATMENT_SECONDS, left]
	return ""


## JUG-298: por qué `rescuer` no puede cargar a `victim` ahora, o "". El crítico necesita antes la RCP.
func evacuation_blocker(rescuer: Soldier, victim: Soldier) -> String:
	if not _evacuations.has(victim.entity_id):
		return "no hay evacuación en marcha para %s" % victim.entity_id
	if victim.health.state != HealthComponent.State.DOWNED and not is_stabilized(victim):
		return "está crítico: necesita RCP" if victim.health.state == HealthComponent.State.CRITICAL else "no está abatido"
	if victim.health.is_treatment_active():
		return "lo están tratando"
	var eta := eta_seconds(rescuer, victim)
	if eta == INF:
		return "no hay ruta hasta el herido"
	var plan := evacuation_plan(victim)
	if plan.in_place and plan.path_length == INF:
		return plan.reason
	var left := victim.health.seconds_left()
	if left >= 0.0 and eta + grip_seconds(rescuer) + plan.drag_seconds >= left:
		return "no llega a tiempo (%.0f s de carga, sangra %.0f s)" % [eta + plan.drag_seconds, left]
	return ""


## JUG-298: el arrastre de `victim` hasta el pie de la rampa. `in_place` si ya está al lado (`path_length` 0) o si no
## hay por dónde (INF).
func evacuation_plan(victim: Soldier) -> RescuePlanner.Plan:
	var plan := RescuePlanner.Plan.new()
	var evacuation: Evacuation = _evacuations.get(victim.entity_id)
	if evacuation == null:
		plan.path_length = INF
		plan.reason = "la evacuación se canceló"
		return plan
	plan.candidate_id = evacuation.label
	var stops: Array[Vector3] = evacuation.route.call(victim.global_position)
	var foot := stops[stops.size() - 1]
	plan.destination = foot
	plan.drag_end = foot
	plan.rest_point = foot
	if GroundMath.reach_distance(victim.global_position, foot) <= MIN_DRAG_LENGTH:
		plan.reason = "ya está junto a la rampa"
		return plan
	var drag_map := _pair_map if _pair_map.is_valid() else _map
	var from := NavigationServer3D.map_get_closest_point(drag_map, victim.global_position)
	if GroundMath.reach_distance(from, victim.global_position) > RescuePlanner.PAIR_END_TOLERANCE:
		drag_map = _map
		from = NavigationServer3D.map_get_closest_point(drag_map, victim.global_position)
	for stop in stops:
		var to := NavigationServer3D.map_get_closest_point(drag_map, stop)
		var leg := NavigationServer3D.map_get_path(drag_map, from, to, true)
		if leg.is_empty() or GroundMath.reach_distance(leg[leg.size() - 1], stop) > MAX_PATH_END_ERROR * 2.0:
			plan.path_length = INF
			plan.reason = "no hay por dónde llevarlo hasta la rampa"
			return plan
		if not plan.pair_path.is_empty():
			leg = leg.slice(1)
		plan.pair_path.append_array(leg)
		from = to
	plan.in_place = false
	plan.path_length = RescuePlanner.path_length(plan.pair_path)
	plan.drag_seconds = plan.path_length / RescuePlanner.DRAG_SPEED
	return plan


## El plan que toca según lo que se le va a hacer.
func _plan(job: Job, rescuer: Soldier, victim: Soldier) -> RescuePlanner.Plan:
	return evacuation_plan(victim) if job.kind == Kind.EVACUATE else plan_for(rescuer, victim)


static func is_stabilized(victim: Soldier) -> bool:
	return victim.health.state == HealthComponent.State.STABILIZED


## Ponerlo a cubierto (D105, doc 09: «tratar primero en el lugar y después evacuar»; «si falta
## botiquín, la IA solicita abastecimiento o evacuación y lo explica»): un estabilizado sin
## botiquín a mano solo puede moverse una vez por episodio, y solo si hay una cobertura que lo
## proteja de lo que sabe `rescuer`. "" si se puede, o el motivo.
func shelter_blocker(rescuer: Soldier, victim: Soldier) -> String:
	if _sheltered.get(victim.entity_id, "") == victim.health.episode_id:
		return "%s; ya se le puso a cubierto" % NO_SUPPLIES
	var plan := plan_for(rescuer, victim)
	if plan.in_place:
		return "%s; ponerlo a cubierto: %s" % [NO_SUPPLIES, plan.reason]
	return ""


## Segundos que tardaría `rescuer` en tocar a `victim` corriendo, con margen; 0 si ya lo toca
## e INF sin ruta.
func eta_seconds(rescuer: Soldier, victim: Soldier) -> float:
	if _in_contact(rescuer, victim):
		return 0.0
	if not _map.is_valid():
		return INF
	var target := NavigationServer3D.map_get_closest_point(_map, victim.global_position)
	var path := NavigationServer3D.map_get_path(_map, rescuer.global_position, target, true)
	if path.is_empty() or path[path.size() - 1].distance_to(target) > MAX_PATH_END_ERROR:
		return INF
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	var speed := Locomotion.SPRINT_SPEED * rescuer.health.speed_factor()
	return maxf(0.0, length - CONTACT_DISTANCE) / speed + ETA_MARGIN_SECONDS


## Plan de dónde tratar a `victim` con lo que sabe `rescuer` (RescuePlanner).
func plan_for(rescuer: Soldier, victim: Soldier) -> RescuePlanner.Plan:
	# D125: en cada cara, los sitios más cercanos al herido.
	var candidates: Array[CoverCandidate] = []
	if _cover != null:
		candidates = _cover.candidates_near(victim.global_position,
			RescuePlanner.RADIUS + RescuePlanner.RADIUS_REPORT_MARGIN, victim.global_position, RESCUE_SITES_PER_SURFACE)
	# Sin plazo (estabilizado, D104), el sangrado no limita el arrastre.
	var left := victim.health.seconds_left() - eta_seconds(rescuer, victim) if victim.health.seconds_left() >= 0.0 else INF
	var plan := RescuePlanner.plan(rescuer.get_world_3d().direct_space_state, _map, _pair_map, candidates, _cover,
		victim.global_position, known_threats(rescuer, victim), left, rescuer.entity_id)
	if not plan.in_place and plan.path_length < MIN_DRAG_LENGTH:
		plan.in_place = true
		plan.reason = "%s a %.1f m: no compensa arrastrarlo" % [plan.candidate_id, plan.path_length]
	return plan


## D138: lo que saben el rescatista y el herido (de dónde le dispararon; se lo dice al
## llegar): las RescuePlanner.MAX_THREATS más seguras, sin repetir la misma amenaza.
static func known_threats(rescuer: Soldier, victim: Soldier) -> Array[ThreatRecord]:
	var by_key: Dictionary = {}
	for record: ThreatRecord in rescuer.memory.records() + victim.memory.records():
		if not by_key.has(record.key) or record.confidence > (by_key[record.key] as ThreatRecord).confidence:
			by_key[record.key] = record
	var all: Array[ThreatRecord] = []
	all.assign(by_key.values())
	all.sort_custom(func(a: ThreatRecord, b: ThreatRecord) -> bool:
		return a.confidence > b.confidence if a.confidence != b.confidence else a.key < b.key)
	return all.slice(0, RescuePlanner.MAX_THREATS)


## Punto de agarre: la distancia del agarre (DragRelation.distance_for) por la ruta de pareja
## desde el herido hacia el destino. El rescatista lo agarra desde ahí y retrocede hacia el destino.
static func grip_point(plan: RescuePlanner.Plan, victim: Soldier) -> Vector3:
	var samples := RescuePlanner.sample_path(plan.pair_path, DragRelation.distance_for(grip_anchor(plan, victim)))
	return samples[0] if not samples.is_empty() else plan.destination


## JUG-052 (D236): por dónde lo agarra: según hacia dónde tiene la cabeza y hacia dónde sale la
## ruta (su primer metro).
static func grip_anchor(plan: RescuePlanner.Plan, victim: Soldier) -> String:
	if victim == null or plan == null:
		return DragRelation.GRIP_ANCHOR_ID
	var samples := RescuePlanner.sample_path(plan.pair_path, DragRelation.DRAG_DISTANCE)
	var ahead: Vector3 = samples[0] if not samples.is_empty() else plan.destination
	return DragRelation.choose_anchor(victim, ahead - victim.global_position)


## Arranca la orden ya validada (`check_start`): reserva, deja lo que hacía y corre.
func begin(command_id: String, rescuer: Soldier, victim_id: String, kind: Kind) -> void:
	if _jobs.has(rescuer.entity_id):
		_end(_jobs[rescuer.entity_id], OrderOutcome.Kind.SUPERSEDED, "otra orden")
	var victim := _registry.get_entity(victim_id) as Soldier
	rescuer.locomotion.stop(OrderOutcome.Kind.SUPERSEDED)
	rescuer.fire_control.cancel(OrderOutcome.Kind.SUPERSEDED)
	var job := Job.new()
	job.command_id = command_id
	job.rescuer_id = rescuer.entity_id
	job.victim_id = victim_id
	job.kind = kind
	if kind != Kind.CPR:
		job.plan = _plan(job, rescuer, victim)
		job.shelter_only = kind == Kind.TREAT and is_stabilized(victim) and _kit_owner(rescuer, victim) == null
	_jobs[rescuer.entity_id] = job
	_reserved[victim_id] = rescuer.entity_id
	_waiting.erase(victim_id)
	rescuer.care_victim_id = victim_id
	_approach(job, rescuer, victim)


## Corre al punto de agarre (si toca arrastrar) o al herido; nada si ya está.
func _approach(job: Job, rescuer: Soldier, victim: Soldier) -> void:
	if job.wants_drag():
		var grip := grip_point(job.plan, victim)
		if GroundMath.reach_distance(rescuer.global_position, grip) > GRIP_REACH:
			_move(job, rescuer, NavigationServer3D.map_get_closest_point(_map, grip), GRIP_ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
		return
	# Tratamiento: se arrodilla en el lado que menos ven las amenazas que conoce (D105). RCP:
	# junto al pecho, en el lado que menos ven o el más cercano (D113).
	job.treat_spot = Vector3.INF
	if not job.shelter_only and job.kind != Kind.EVACUATE:
		job.treat_spot = treat_spot(rescuer, victim) if job.kind == Kind.TREAT else cpr_spot(rescuer, victim)
	if job.treat_spot.is_finite():
		if GroundMath.reach_distance(rescuer.global_position, job.treat_spot) > _spot_arrive_distance(job):
			_move(job, rescuer, job.treat_spot, _spot_arrive_distance(job) * 0.5, Locomotion.SPRINT_SPEED)
		return
	if not _in_contact(rescuer, victim):
		var target := NavigationServer3D.map_get_closest_point(_map, victim.global_position)
		_move(job, rescuer, target, APPROACH_ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)


## Orden de moverse propia de la atención. Si ya se movía, el SUPERSEDED de su movimiento
## anterior no es una interrupción (fase de paso mientras se da).
func _move(job: Job, rescuer: Soldier, target: Vector3, arrive_distance: float, speed: float) -> void:
	var phase := job.phase
	job.phase = Phase.GRIP
	rescuer.move_to(target, arrive_distance, speed)
	job.phase = phase


## Cambia de plan sobre la marcha: para lo que estuviera haciendo sin que cuente como
## interrupción (fase de paso) y vuelve a acercarse según el plan nuevo.
func _redirect(job: Job, rescuer: Soldier, victim: Soldier) -> void:
	job.phase = Phase.GRIP
	rescuer.locomotion.stop()
	job.phase = Phase.APPROACH
	_approach(job, rescuer, victim)


func _physics_process(_delta: float) -> void:
	var rescuer_ids: Array = _jobs.keys()
	rescuer_ids.sort()
	for rescuer_id: String in rescuer_ids:
		var job: Job = _jobs.get(rescuer_id)
		if job != null:
			_advance(job)
	_respond()
	_refresh_care_activity()


## Presentación (D107): qué hace cada soldado en una atención, según la fase de su trabajo.
func _refresh_care_activity() -> void:
	var activity: Dictionary = {}
	var legs: Dictionary = {}
	for job: Job in _jobs.values():
		match job.phase:
			Phase.GRIP, Phase.LOAD:
				activity[job.rescuer_id] = Soldier.CareActivity.GRIP
			Phase.DRAG:
				activity[job.rescuer_id] = Soldier.CareActivity.DRAG
				if job.drag != null:
					activity[job.victim_id] = Soldier.CareActivity.DRAGGED
					legs[job.victim_id] = job.drag.by_legs()
			Phase.ACTION:
				activity[job.rescuer_id] = Soldier.CareActivity.CPR if job.kind == Kind.CPR else Soldier.CareActivity.TREAT
	for soldier in _soldiers:
		# JUG-054: quien se venda él mismo (SelfAid), BANDAGE. JUG-055: quien cura a un compañero
		# capaz (BuddyAid), lo que diga BuddyAid.
		var own := Soldier.CareActivity.BANDAGE if not soldier.bandaging_zone.is_empty() else soldier.aid_activity
		soldier.care_activity = activity.get(soldier.entity_id, own)
		soldier.dragged_by_legs = legs.get(soldier.entity_id, false)


func _advance(job: Job) -> void:
	var rescuer := _registry.get_entity(job.rescuer_id) as Soldier
	var victim := _registry.get_entity(job.victim_id) as Soldier
	if rescuer == null or victim == null:
		_end(job, OrderOutcome.Kind.FAILED, "ya no está")
		return
	if not job.cover_requested:
		job.cover_requested = true
		_request_cover_fire(job, rescuer, victim)
		if _jobs.get(job.rescuer_id) != job:
			return
	match job.phase:
		Phase.APPROACH:
			if job.wants_drag():
				if GroundMath.reach_distance(rescuer.global_position, grip_point(job.plan, victim)) > GRIP_REACH:
					if not rescuer.locomotion.is_moving:
						_end(job, OrderOutcome.Kind.BLOCKED, "no alcanza el punto de agarre")
					return
				if _ready_to_grip(job, rescuer, victim):
					_start_grip(job, rescuer, victim)
					return
				if job.wants_drag():
					return
			if job.kind == Kind.EVACUATE:
				if _in_contact(rescuer, victim):
					_begin_load(job, rescuer, victim)
				elif not rescuer.locomotion.is_moving:
					_end(job, OrderOutcome.Kind.BLOCKED, "no alcanza al herido")
				return
			if job.shelter_only and _kit_owner(rescuer, victim) == null:
				_finish_shelter(job, rescuer, victim)
				return
			if job.treat_spot.is_finite() and rescuer.locomotion.is_moving \
					and GroundMath.reach_distance(rescuer.global_position, job.treat_spot) > _spot_arrive_distance(job):
				return
			if not _in_contact(rescuer, victim):
				if not rescuer.locomotion.is_moving:
					_end(job, OrderOutcome.Kind.BLOCKED, "no alcanza al herido")
				return
			var left := victim.health.seconds_left()
			var refused := _start_action(job, rescuer, victim)
			if not refused.is_empty():
				_end(job, OrderOutcome.Kind.FAILED, refused)
				return
			# Antes de parar: el CANCELLED de Locomotion ya no es una interrupción.
			job.phase = Phase.ACTION
			rescuer.locomotion.stop()
			var toward := chest_point(victim) if job.kind == Kind.CPR else victim.global_position
			rescuer.face(toward - rescuer.global_position)
			rescuer.posture.request(Posture.Stance.CROUCHED)
			if job.kind == Kind.CPR:
				cpr_started_count += 1
				# JUG-052 (D236): para la RCP lo dejan boca arriba con la cabeza hacia donde mira
				# (D235); un arrastre después lo agarra según eso.
				victim.lying_head = victim.get_facing()
				_dispatcher.notify("[MED] %s empieza RCP a %s (quedan %.1f s del plazo)" % [rescuer.entity_id, victim.entity_id, left])
			else:
				treatment_started_count += 1
				var bleed := "sangra %.0f s" % left if left >= 0.0 else "estabilizado"
				_dispatcher.notify("[MED] %s empieza a tratar a %s (%s, botiquín de %s); destino: %s" % [
					rescuer.entity_id, victim.entity_id, bleed, job.kit_owner_id, job.plan.describe()])
		Phase.GRIP:
			if _clock.tick >= job.grip_end_tick:
				_start_drag(job, rescuer, victim)
		Phase.DRAG:
			if not rescuer.is_capable():
				return
			var blocked := job.drag.step(rescuer.get_world_3d().direct_space_state, rescuer, victim)
			if not blocked.is_empty():
				_finish_drag(job, rescuer, victim, blocked)
				return
			var speed := RescuePlanner.DRAG_SPEED * rescuer.health.speed_factor()
			var needed := rescuer.locomotion.remaining_path_length() / speed + HealthComponent.TREATMENT_SECONDS + TREAT_MARGIN_SECONDS
			if victim.health.seconds_left() >= 0.0 and victim.health.seconds_left() <= needed \
					and not (job.kind == Kind.EVACUATE and _kit_owner(rescuer, victim) == null):
				# JUG-298: no llega vivo a la rampa: se lo trata acá.
				if job.kind == Kind.EVACUATE:
					job.kind = Kind.TREAT
				_finish_drag(job, rescuer, victim, "el arrastre ya no cabe en el sangrado")
		Phase.LOAD:
			if not rescuer.is_capable():
				return
			var evacuation: Evacuation = _evacuations.get(job.victim_id)
			var answer: String = evacuation.load.call(victim) if evacuation != null else "la evacuación se canceló"
			if answer.is_empty():
				_end(job, OrderOutcome.Kind.FINISHED, "a bordo")
			elif answer != LOAD_WAIT:
				_end(job, OrderOutcome.Kind.FAILED, answer)
		Phase.ACTION:
			if not rescuer.is_capable():
				return
			if job.kind == Kind.CPR:
				victim.health.complete_cpr()
			else:
				victim.health.complete_treatment()


## En el punto de agarre: replanifica con el plazo y las amenazas de ahora. Devuelve si puede
## agarrar ya; si el plan cambió, deja al rescatista yendo al punto nuevo (una sola vez) o
## marca que se trata en el sitio.
func _ready_to_grip(job: Job, rescuer: Soldier, victim: Soldier) -> bool:
	if job.regripped:
		return true
	var previous := job.plan.candidate_id
	job.plan = _plan(job, rescuer, victim)
	if job.plan.in_place:
		job.drag_done = true
		return false
	if job.plan.candidate_id == previous:
		return true
	job.regripped = true
	if GroundMath.reach_distance(rescuer.global_position, grip_point(job.plan, victim)) <= GRIP_REACH:
		return true
	_approach(job, rescuer, victim)
	return false


## JUG-298: con el herido al pie de la rampa, espera a poder subirlo (Phase.LOAD).
func _begin_load(job: Job, rescuer: Soldier, victim: Soldier) -> void:
	# Antes de parar: el CANCELLED de Locomotion ya no es una interrupción.
	job.phase = Phase.LOAD
	rescuer.locomotion.stop()
	rescuer.face(victim.global_position - rescuer.global_position)


func _start_grip(job: Job, rescuer: Soldier, victim: Soldier) -> void:
	# Antes de parar: el CANCELLED de Locomotion ya no es una interrupción.
	job.phase = Phase.GRIP
	rescuer.locomotion.stop()
	rescuer.face(victim.global_position - rescuer.global_position)
	job.grip_end_tick = _clock.tick + roundi(grip_seconds(rescuer) * SimulationClock.TICKS_PER_SECOND)


## D115: primero se cuelga el fusil a la espalda (si aún no lo lleva ahí) y después agarra el
## chaleco; no echa a andar hasta tener las dos manos libres y el agarre hecho.
static func grip_seconds(rescuer: Soldier) -> float:
	return GRIP_SECONDS + (0.0 if rescuer.weapon_slung else Soldier.SLING_SECONDS)


## Reserva el puesto, crea la relación y echa a andar de espaldas por el navmesh de pareja. Si
## el puesto ya no se puede reservar, lo trata donde está.
func _start_drag(job: Job, rescuer: Soldier, victim: Soldier) -> void:
	var evacuating := job.kind == Kind.EVACUATE
	if not evacuating and _cover != null and not _cover.reserve(job.plan.candidate_id, rescuer.entity_id):
		job.drag_done = true
		job.phase = Phase.APPROACH
		_dispatcher.notify("[MED] %s no arrastra a %s: %s ya no está libre" % [rescuer.entity_id, victim.entity_id, job.plan.candidate_id])
		return
	job.destination_id = "" if evacuating else job.plan.candidate_id
	job.drag = DragRelation.new()
	job.drag.start(rescuer, victim, grip_anchor(job.plan, victim))
	# JUG-052: el primer paso, ya: agarra hasta GRIP_REACH del punto de agarre y, por las piernas
	# (1,4 m), el herido quedaba un tick a más del límite (1,6 m). Si no pasa, lo dice el paso
	# siguiente.
	job.drag.step(rescuer.get_world_3d().direct_space_state, rescuer, victim)
	job.phase = Phase.DRAG
	drag_count += 1
	if _pair_map.is_valid():
		rescuer.agent.set_navigation_map(_pair_map)
	rescuer.locomotion.face_backward = true
	_move(job, rescuer, job.plan.drag_end, DRAG_ARRIVE_DISTANCE, RescuePlanner.DRAG_SPEED)
	if evacuating:
		var stops: Array[Vector3] = (_evacuations[victim.entity_id] as Evacuation).route.call(victim.global_position)
		stops.pop_back()
		rescuer.locomotion.add_waypoints(stops)
	_dispatcher.notify("[MED] %s agarra a %s %s: a %s, %.0f m (≈ %.0f s)" % [rescuer.entity_id,
		victim.entity_id, DragRelation.anchor_text(job.drag.grip_anchor_id), job.plan.candidate_id, job.plan.path_length, job.plan.drag_seconds])


## Puesto a cubierto un estabilizado sin botiquín (D105): termina la orden y el herido pide
## evacuación, que aún no existe (doc 09: tienda médica y helicóptero, M7–M8).
func _finish_shelter(job: Job, rescuer: Soldier, victim: Soldier) -> void:
	var threats := rescuer.memory.strongest(RescuePlanner.MAX_THREATS)
	var protection := RescuePlanner.lying_protection(rescuer.get_world_3d().direct_space_state, victim.global_position, threats)
	_sheltered[victim.entity_id] = victim.health.episode_id
	sheltered_count += 1
	_dispatcher.notify("[MED] %s deja a %s a cubierto (protegido %d %%); sin botiquín: %s pide evacuación" % [
		rescuer.entity_id, victim.entity_id, roundi(protection * 100.0), victim.entity_id])
	_end(job, OrderOutcome.Kind.FINISHED, "a cubierto")


## Termina el arrastre sin terminar la orden: suelta al herido donde está (su última posición
## válida) y lo trata allí, acercándose si hace falta.
func _finish_drag(job: Job, rescuer: Soldier, victim: Soldier, reason: String) -> void:
	var threats := rescuer.memory.strongest(RescuePlanner.MAX_THREATS)
	var protection := RescuePlanner.lying_protection(rescuer.get_world_3d().direct_space_state, victim.global_position, threats)
	_release_drag(job, rescuer, reason == ARRIVED_TEXT)
	job.drag_done = true
	_dispatcher.notify("[MED] %s suelta a %s (%s; protegido %d %%)" % [rescuer.entity_id, victim.entity_id, reason,
		roundi(protection * 100.0)])
	if job.kind == Kind.EVACUATE:
		_begin_load(job, rescuer, victim)
		return
	_redirect(job, rescuer, victim)


## Deshace la relación: el agente vuelve a su mapa y deja de ir de espaldas. Sin
## `keep_destination`, suelta también el puesto si no ha llegado a él.
func _release_drag(job: Job, rescuer: Soldier, keep_destination: bool = false) -> void:
	if job.drag == null:
		return
	job.drag = null
	rescuer.locomotion.face_backward = false
	if _map.is_valid():
		rescuer.agent.set_navigation_map(_map)
	if not keep_destination and _cover != null and not job.destination_id.is_empty():
		_cover.release(job.destination_id, rescuer.entity_id)
	job.destination_id = ""


## Empieza la acción en contacto; "" o el motivo. El tratamiento reserva antes una carga.
func _start_action(job: Job, rescuer: Soldier, victim: Soldier) -> String:
	if job.kind == Kind.CPR:
		return victim.health.start_cpr(rescuer.entity_id)
	var owner := _kit_owner(rescuer, victim)
	if owner == null:
		return NO_SUPPLIES
	_transaction_serial += 1
	var transaction_id := "TX-%04d" % _transaction_serial
	if not owner.supplies.reserve(transaction_id):
		return NO_SUPPLIES
	var refused := victim.health.start_treatment(rescuer.entity_id)
	if not refused.is_empty():
		owner.supplies.release(transaction_id)
		return refused
	job.kit_owner_id = owner.entity_id
	job.transaction_id = transaction_id
	return ""


## Botiquín con una carga libre: el del rescatista o, si no, el del herido; null si ninguno.
func _kit_owner(rescuer: Soldier, victim: Soldier) -> Soldier:
	if rescuer.supplies.available() > 0:
		return rescuer
	if victim.supplies.available() > 0:
		return victim
	return null


func _release_kit(job: Job) -> void:
	if job.transaction_id.is_empty():
		return
	var owner := _registry.get_entity(job.kit_owner_id) as Soldier
	if owner != null:
		owner.supplies.release(job.transaction_id)
	job.transaction_id = ""
	job.kit_owner_id = ""


func _in_contact(rescuer: Soldier, victim: Soldier) -> bool:
	return GroundMath.reach_distance(rescuer.global_position, victim.global_position) <= CONTACT_DISTANCE \
		and absf(rescuer.global_position.y - victim.global_position.y) <= CONTACT_HEIGHT


## Cierra la orden: libera la reserva y la carga del botiquín, cancela la acción si estaba en
## curso y, si aún iba corriendo por esta orden, para al rescatista.
func _end(job: Job, outcome: OrderOutcome.Kind, reason: String) -> void:
	if _jobs.get(job.rescuer_id) != job:
		return
	_jobs.erase(job.rescuer_id)
	if _reserved.get(job.victim_id, "") == job.rescuer_id:
		_reserved.erase(job.victim_id)
	_release_kit(job)
	if rescuer_covered_by(job.supporter_id) == job.rescuer_id:
		_release_cover_fire(job.supporter_id)
	var rescuer := _registry.get_entity(job.rescuer_id) as Soldier
	var victim := _registry.get_entity(job.victim_id) as Soldier
	if rescuer != null:
		rescuer.care_victim_id = ""
		if job.drag != null:
			# El herido queda en su última posición válida. Con otra orden (SUPERSEDED), el puesto
			# de destino no se suelta aquí: la orden nueva puede acabar de reservar ese mismo
			# puesto (una línea de cobertura); si no lo usa, CoverService lo suelta solo al no ir a él.
			_release_drag(job, rescuer, outcome == OrderOutcome.Kind.SUPERSEDED)
			_dispatcher.notify("[MED] %s suelta a %s (%s)" % [job.rescuer_id, job.victim_id, reason])
		if job.phase in [Phase.APPROACH, Phase.DRAG] and rescuer.locomotion.is_moving \
				and outcome not in [OrderOutcome.Kind.SUPERSEDED, OrderOutcome.Kind.CANCELLED]:
			rescuer.locomotion.stop()
	var action: String = ACTION_TEXT[job.kind]
	if victim != null and job.phase == Phase.ACTION and job.kind == Kind.CPR and victim.health.is_cpr_active():
		victim.health.cancel_cpr(reason)
		_dispatcher.notify("[MED] RCP de %s a %s interrumpida: %s" % [job.rescuer_id, job.victim_id, reason])
	elif victim != null and job.phase == Phase.ACTION and job.kind == Kind.TREAT and victim.health.is_treatment_active():
		victim.health.cancel_treatment()
		_dispatcher.notify("[MED] tratamiento de %s a %s interrumpido: %s" % [job.rescuer_id, job.victim_id, reason])
	elif outcome == OrderOutcome.Kind.FAILED:
		_dispatcher.notify("[MED] %s no completa %s a %s: %s" % [job.rescuer_id, action, job.victim_id, reason])
	if victim != null and outcome in [OrderOutcome.Kind.SUPERSEDED, OrderOutcome.Kind.CANCELLED]:
		_relieved[job.rescuer_id] = victim.health.episode_id
	if victim != null and _needs_help(victim) and not victim.is_aboard():
		var wait := 0
		if outcome == OrderOutcome.Kind.ACTOR_DOWN:
			_count_lost(victim)
			wait = roundi(RETRY_SECONDS * SimulationClock.TICKS_PER_SECOND)
		_waiting[job.victim_id] = _clock.tick + wait
	member_finished.emit(job.command_id, job.rescuer_id, outcome)


## Abatido o estabilizado (D104) sin tratamiento en curso, o crítico con la RCP aún posible.
func _needs_help(victim: Soldier) -> bool:
	match victim.health.state:
		HealthComponent.State.DOWNED, HealthComponent.State.STABILIZED:
			return not victim.health.is_treatment_active()
		HealthComponent.State.CRITICAL:
			return victim.health.cpr_blocker().is_empty()
	return false


func _count_lost(victim: Soldier) -> void:
	var entry: Dictionary = _lost.get(victim.entity_id, {})
	if entry.get("episode", "") != victim.health.episode_id:
		entry = {"episode": victim.health.episode_id, "count": 0}
		_lost[victim.entity_id] = entry
	entry["count"] += 1


func _rescuers_lost(victim: Soldier) -> int:
	var entry: Dictionary = _lost.get(victim.entity_id, {})
	return entry["count"] if entry.get("episode", "") == victim.health.episode_id else 0


func _job_for_victim(victim_id: String) -> Job:
	var rescuer_id: String = _reserved.get(victim_id, "")
	return _jobs.get(rescuer_id) if not rescuer_id.is_empty() else null


func _on_health_state(soldier: Soldier, state: HealthComponent.State) -> void:
	var job := _job_for_victim(soldier.entity_id)
	match state:
		HealthComponent.State.DOWNED, HealthComponent.State.CRITICAL:
			# Quién lo ve caer: el cuerpo aún está en pie.
			_refresh_awareness(soldier, true)
			if job == null:
				_waiting[soldier.entity_id] = _clock.tick
			elif job.kind != Kind.CPR and state == HealthComponent.State.CRITICAL:
				# Empeora mientras lo tratan, lo arrastran o van a por él: el mismo pasa a la
				# RCP, en el sitio (lo suelta si lo arrastraba).
				_release_kit(job)
				var rescuer := _registry.get_entity(job.rescuer_id) as Soldier
				if job.drag != null:
					_release_drag(job, rescuer)
				job.kind = Kind.CPR
				job.plan = null
				_dispatcher.notify("[MED] %s empeora a crítico: %s pasa a la RCP" % [soldier.entity_id, job.rescuer_id])
				if job.phase in [Phase.GRIP, Phase.DRAG, Phase.LOAD] or job.phase == Phase.APPROACH and rescuer.locomotion.is_moving:
					_redirect(job, rescuer, soldier)
				else:
					job.phase = Phase.APPROACH
			elif job.kind == Kind.TREAT and job.phase == Phase.ACTION and not soldier.health.is_treatment_active():
				# Un estabilizado en tratamiento recibe un disparo (D104): vuelve a abatido, el
				# tratamiento se perdió; el mismo rescatista empieza otra vez.
				_release_kit(job)
				job.phase = Phase.APPROACH
				_dispatcher.notify("[MED] %s vuelve a caer: %s empieza de nuevo" % [soldier.entity_id, job.rescuer_id])
		HealthComponent.State.STABILIZED:
			_waiting.erase(soldier.entity_id)
			if job == null:
				return
			stabilized_count += 1
			var rescuer := _registry.get_entity(job.rescuer_id) as Soldier
			if rescuer != null and rescuer.is_capable() and _evacuations.has(soldier.entity_id):
				var way := evacuation_plan(soldier)
				if not way.in_place or way.path_length < INF:
					_dispatcher.notify("[MED] %s estabilizado por %s (RCP); lo lleva a %s" % [soldier.entity_id, job.rescuer_id, way.candidate_id])
					job.kind = Kind.EVACUATE
					job.phase = Phase.APPROACH
					job.plan = way
					_approach(job, rescuer, soldier)
					return
			if rescuer != null and rescuer.is_capable() and _kit_owner(rescuer, soldier) != null:
				# RCP + tratamiento (D104): la misma orden sigue hasta levantarlo.
				_dispatcher.notify("[MED] %s estabilizado por %s (RCP); sigue con el tratamiento" % [soldier.entity_id, job.rescuer_id])
				job.kind = Kind.TREAT
				job.phase = Phase.APPROACH
				job.plan = plan_for(rescuer, soldier)
				_approach(job, rescuer, soldier)
				return
			_dispatcher.notify("[MED] %s estabilizado por %s (RCP)" % [soldier.entity_id, job.rescuer_id])
			# Sin botiquín a mano queda en el suelo: otro con botiquín puede tratarlo (`_needs_help`).
			_end(job, OrderOutcome.Kind.FINISHED, "")
		HealthComponent.State.WOUNDED_MOBILE:
			if job == null or job.kind != Kind.TREAT:
				return
			var owner := _registry.get_entity(job.kit_owner_id) as Soldier
			owner.supplies.commit(job.transaction_id)
			var kit := "botiquín de %s (%s)" % [job.kit_owner_id, job.transaction_id]
			job.transaction_id = ""
			treated_count += 1
			_dispatcher.notify("[MED] %s tratado por %s: se levanta herido (%s)" % [soldier.entity_id, job.rescuer_id, kit])
			_end(job, OrderOutcome.Kind.FINISHED, "")
		HealthComponent.State.DEAD:
			_waiting.erase(soldier.entity_id)
			if job != null:
				_end(job, OrderOutcome.Kind.FAILED, "el herido murió")


## `entity_id` deja de cubrir (cayó o terminó su supresión): el rescate que cubría puede
## buscar otro en su próximo tick.
func _supporter_gone(entity_id: String) -> void:
	var rescuer_id := rescuer_covered_by(entity_id)
	if rescuer_id.is_empty():
		return
	_covering.erase(entity_id)
	var job: Job = _jobs.get(rescuer_id)
	if job != null and job.supporter_id == entity_id:
		job.supporter_id = ""
		job.cover_requested = false


## El rescatista cae: su acción se interrumpe (si era víctima reservada, ya lo trata la salud).
func _on_down(entity_id: String) -> void:
	_supporter_gone(entity_id)
	var job: Job = _jobs.get(entity_id)
	if job != null:
		_end(job, OrderOutcome.Kind.ACTOR_DOWN, "rescatista abatido")


## Mientras va corriendo: un bloqueo termina la orden; que otro lo pare o le mande otra cosa,
## también. ARRIVED no: el contacto se comprueba en `_advance`.
func _on_order_finished(entity_id: String, outcome: OrderOutcome.Kind) -> void:
	# Quien cubría terminó su supresión (o se la cambiaron): el rescate busca otro.
	_supporter_gone(entity_id)
	var job: Job = _jobs.get(entity_id)
	if job == null:
		return
	if job.phase == Phase.DRAG:
		var rescuer := _registry.get_entity(entity_id) as Soldier
		var victim := _registry.get_entity(job.victim_id) as Soldier
		match outcome:
			OrderOutcome.Kind.ARRIVED:
				_finish_drag(job, rescuer, victim, ARRIVED_TEXT)
			OrderOutcome.Kind.BLOCKED:
				_finish_drag(job, rescuer, victim, "camino bloqueado")
			OrderOutcome.Kind.CANCELLED, OrderOutcome.Kind.SUPERSEDED:
				_end(job, outcome, "otra orden")
		return
	if job.phase != Phase.APPROACH:
		return
	match outcome:
		OrderOutcome.Kind.BLOCKED:
			_end(job, OrderOutcome.Kind.BLOCKED, "camino bloqueado")
		OrderOutcome.Kind.CANCELLED, OrderOutcome.Kind.SUPERSEDED:
			_end(job, outcome, "otra orden")


## El puesto de destino de un rescate desaparece (MED-11; la destrucción de M5 usará lo mismo):
## replanifica desde donde está el herido, con sus plazos de siempre. Con otro destino sigue
## hacia él (arrastrando, si ya lo arrastraba); sin él, lo trata donde está.
func _on_candidate_removed(candidate_id: String) -> void:
	var rescuer_ids: Array = _jobs.keys()
	rescuer_ids.sort()
	for rescuer_id: String in rescuer_ids:
		var job: Job = _jobs.get(rescuer_id)
		if job == null or not job.wants_drag() or job.plan.candidate_id != candidate_id:
			continue
		var rescuer := _registry.get_entity(rescuer_id) as Soldier
		var victim := _registry.get_entity(job.victim_id) as Soldier
		job.plan = plan_for(rescuer, victim)
		job.regripped = true
		_dispatcher.notify("[MED] el destino %s de %s ya no existe: %s" % [candidate_id, rescuer_id, job.plan.describe()])
		if job.phase != Phase.DRAG:
			_redirect(job, rescuer, victim)
		elif job.plan.in_place:
			_finish_drag(job, rescuer, victim, "destino perdido")
		elif _cover.reserve(job.plan.candidate_id, rescuer_id):
			job.destination_id = job.plan.candidate_id
			_move(job, rescuer, job.plan.drag_end, DRAG_ARRIVE_DISTANCE, RescuePlanner.DRAG_SPEED)
		else:
			_finish_drag(job, rescuer, victim, "destino perdido")


## Cualquier otra orden aceptada (salvo la postura de fuego) saca de la atención: STOP la cancela.
func _on_command_resolved(result: CommandResult) -> void:
	if result.kind == Command.Kind.keys()[Command.Kind.SET_FIRE_STANCE]:
		return
	var stop: bool = result.kind == Command.Kind.keys()[Command.Kind.STOP]
	for actor_id in result.accepted_actor_ids:
		var job: Job = _jobs.get(actor_id)
		if job != null and job.command_id != result.command_id:
			_end(job, OrderOutcome.Kind.CANCELLED if stop else OrderOutcome.Kind.SUPERSEDED,
				"detenido" if stop else "otra orden")


# --- Fuego de cobertura (D104) -----------------------------------------------------------------

## Si el rescatista conoce alguna amenaza y aún no lo cubre nadie, el compañero libre más
## cercano que llegue con su línea a una amenaza que él mismo recuerda la suprime mientras
## dura el rescate (doc 09, puntos 3 y 9: apoyo). Nunca con lo que no sabe ese compañero.
func _request_cover_fire(job: Job, rescuer: Soldier, victim: Soldier) -> void:
	if _covering.has(job.supporter_id) or rescuer.memory.strongest(1).is_empty():
		return
	job.supporter_id = ""
	var seconds := clampf(_rescue_seconds(job, rescuer, victim), COVER_FIRE_MIN_SECONDS, COVER_FIRE_MAX_SECONDS)
	var allies: Array[Soldier] = []
	for ally in _soldiers:
		if ally != rescuer and ally != victim and ally.faction_id == rescuer.faction_id and not ally.is_aboard() and _can_cover(ally):
			allies.append(ally)
	allies.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var da := GroundMath.reach_distance(a.global_position, rescuer.global_position)
		var db := GroundMath.reach_distance(b.global_position, rescuer.global_position)
		return da < db or da == db and a.entity_id < b.entity_id)
	for ally in allies:
		for threat in ally.memory.strongest(RescuePlanner.MAX_THREATS):
			if not ally.fire_control.suppress_blocker(threat.last_position).is_empty():
				continue
			var actor_ids: Array[String] = [ally.entity_id]
			var command := _dispatcher.create_command(Command.Kind.SUPPRESS, Command.AUTONOMOUS_ISSUER_ID,
				ally.faction_id, actor_ids, threat.last_position)
			command.parameters = {Command.SECONDS_PARAMETER: seconds}
			if _dispatcher.submit(command).accepted_actor_ids.is_empty():
				continue
			_covering[ally.entity_id] = {"rescuer": rescuer.entity_id, "command": command.command_id}
			job.supporter_id = ally.entity_id
			cover_fire_count += 1
			_dispatcher.notify("[MED] %s cubre a %s: suprime la zona de su amenaza (%.0f s)" % [ally.entity_id,
				rescuer.entity_id, seconds])
			return


## Libre para cubrir: capaz, sin otra atención ni cobertura, sin orden del jugador, no
## inmovilizado ni asomado, con fuego a discreción y al menos COVER_FIRE_MIN_ROUNDS balas (D105).
func _can_cover(ally: Soldier) -> bool:
	return ally.is_capable() and not _jobs.has(ally.entity_id) and not _covering.has(ally.entity_id) \
		and not _dispatcher.has_player_order(ally.entity_id) and not ally.suppression.is_pinned() \
		and (_peek == null or not _peek.is_peeking(ally.entity_id)) \
		and ally.fire_stance == Soldier.FireStance.FIRE_AT_WILL \
		and ally.weapon.rounds_in_magazine + ally.weapon.reserve_rounds >= COVER_FIRE_MIN_ROUNDS


## Lo que falta del rescate, aproximado: carrera, agarre y arrastre si toca, y la acción.
func _rescue_seconds(job: Job, rescuer: Soldier, victim: Soldier) -> float:
	var seconds := eta_seconds(rescuer, victim) if job.phase == Phase.APPROACH else 0.0
	if seconds == INF:
		seconds = 0.0
	if job.wants_drag() or job.drag != null:
		seconds += grip_seconds(rescuer) + job.plan.drag_seconds
	seconds += HealthComponent.CPR_SECONDS if job.kind == Kind.CPR else HealthComponent.TREATMENT_SECONDS
	return seconds + COVER_FIRE_MARGIN_SECONDS


## Deja de cubrir: si sigue con la supresión que se le dio para esto, la termina.
func _release_cover_fire(supporter_id: String) -> void:
	var entry: Dictionary = _covering.get(supporter_id, {})
	if entry.is_empty():
		return
	_covering.erase(supporter_id)
	var supporter := _registry.get_entity(supporter_id) as Soldier
	if supporter != null and _dispatcher.order_id(supporter_id) == entry["command"] and supporter.fire_control.is_busy():
		supporter.fire_control.cancel(OrderOutcome.Kind.CANCELLED)


# --- Quién sabe de cada caída ------------------------------------------------------------------

## Añade a los compañeros que ahora notan la caída de `victim`. Se conserva durante el episodio.
func _refresh_awareness(victim: Soldier, falling: bool = false) -> void:
	var entry: Dictionary = _aware.get(victim.entity_id, {})
	if entry.get("episode", "") != victim.health.episode_id:
		entry = {"episode": victim.health.episode_id, "ids": {}}
		_aware[victim.entity_id] = entry
	var ids: Dictionary = entry["ids"]
	for ally in _soldiers:
		if ally == victim or ally.faction_id != victim.faction_id or not ally.is_capable() or ally.is_aboard() or ids.has(ally.entity_id):
			continue
		if _notices(ally, victim, falling):
			ids[ally.entity_id] = true


func knows_of(soldier: Soldier, victim: Soldier) -> bool:
	var entry: Dictionary = _aware.get(victim.entity_id, {})
	return entry.get("episode", "") == victim.health.episode_id and entry["ids"].has(soldier.entity_id)


## Lo nota quien está muy cerca o quien lo ve desde los ojos sin atravesar el escenario: al
## caer, el cuerpo en pie; después, en el suelo. Oírlo pedir ayuda va aparte (`on_help_called`).
func _notices(ally: Soldier, victim: Soldier, falling: bool) -> bool:
	var distance := GroundMath.reach_distance(ally.global_position, victim.global_position)
	if distance <= NEAR_RANGE:
		return true
	if distance > PERCEIVE_RANGE:
		return false
	var target := victim.get_center() if falling else victim.global_position + Vector3.UP * LYING_HEIGHT
	return _sees(ally, target)


func _sees(ally: Soldier, target: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(ally.get_eye_point(), target, WORLD_LAYER_MASK)
	return ally.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## D110: el abatido empieza un gesto de ayuda (HelpCalls). Se enteran los compañeros capaces
## que lo oyen (≤ CALL_RANGE, sin línea de vista) o que ven la mano levantada (≤ PERCEIVE_RANGE).
## Una línea en el registro si alguien se entera así.
func on_help_called(victim: Soldier) -> void:
	_refresh_awareness(victim)
	var ids: Dictionary = _aware[victim.entity_id]["ids"]
	var heard := PackedStringArray()
	var saw := PackedStringArray()
	var hand := victim.global_position + Vector3.UP * HAND_HEIGHT
	for ally in _soldiers:
		if ally == victim or ally.faction_id != victim.faction_id or not ally.is_capable() or ally.is_aboard() or ids.has(ally.entity_id):
			continue
		var distance := GroundMath.reach_distance(ally.global_position, victim.global_position)
		if distance <= CALL_RANGE:
			heard.append(ally.entity_id)
		elif distance <= PERCEIVE_RANGE and _sees(ally, hand):
			saw.append(ally.entity_id)
		else:
			continue
		ids[ally.entity_id] = true
	help_heard_count += heard.size()
	help_seen_count += saw.size()
	if heard.is_empty() and saw.is_empty():
		return
	var parts := PackedStringArray()
	if not heard.is_empty():
		parts.append("lo oyen %s" % ", ".join(heard))
	if not saw.is_empty():
		parts.append("lo ven %s" % ", ".join(saw))
	_dispatcher.notify("[MED] %s pide ayuda: %s" % [victim.entity_id, "; ".join(parts)])


# --- Respuesta propia ------------------------------------------------------------------------

func _active_for(faction_id: String) -> bool:
	return enabled and _map.is_valid() and (_cover_ai == null
		or _cover_ai.enabled and not faction_id in _cover_ai.disabled_factions)


func _respond() -> void:
	if _waiting.is_empty():
		return
	var due: Array[Soldier] = []
	for victim_id: String in _waiting.keys():
		var victim := _registry.get_entity(victim_id) as Soldier
		if victim == null or not _needs_help(victim) or _reserved.has(victim_id):
			_waiting.erase(victim_id)
		elif _clock.tick >= _waiting[victim_id] and _active_for(victim.faction_id):
			due.append(victim)
	# Primero el más urgente (el crítico tiene segundos); empate por ID.
	due.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		# Sin plazo (estabilizado), el último.
		var left_a := a.health.seconds_left() if a.health.seconds_left() >= 0.0 else INF
		var left_b := b.health.seconds_left() if b.health.seconds_left() >= 0.0 else INF
		return left_a < left_b or left_a == left_b and a.entity_id < b.entity_id)
	for victim in due:
		if _rescuers_lost(victim) >= MAX_RESCUERS_LOST:
			_waiting.erase(victim.entity_id)
			_report(victim, "[MED] se abandona el rescate de %s: %d rescatistas abatidos" % [victim.entity_id, MAX_RESCUERS_LOST])
			continue
		# El estabilizado no tiene prisa y ponerlo a cubierto pide un plan por compañero: más espaciado.
		var recheck := RETRY_SECONDS if is_stabilized(victim) else RECHECK_SECONDS
		_waiting[victim.entity_id] = _clock.tick + roundi(recheck * SimulationClock.TICKS_PER_SECOND)
		_refresh_awareness(victim)
		var kind := kind_for(victim)
		# JUG-298: lo lleva la evacuación (que lo hace tratar en el sitio si no llega vivo a la rampa).
		if kind == Kind.TREAT and _evacuations.has(victim.entity_id):
			continue
		var policy := rescue_policy_for(victim)
		if policy == Squad.RescuePolicy.MANUAL:
			_notify_manual(victim)
			continue
		var reasons: Dictionary = {}
		var best := _best_responder(victim, kind, reasons, policy)
		if best == null:
			_report_nobody(victim, kind, reasons)
			continue
		var actor_ids: Array[String] = [best.entity_id]
		var command := _dispatcher.create_command(Command.Kind.CPR if kind == Kind.CPR else Command.Kind.TREAT,
			Command.AUTONOMOUS_ISSUER_ID, victim.faction_id, actor_ids, victim.global_position, victim.entity_id)
		_dispatcher.submit(command)


## Lado del herido desde el que atenderlo (D105): entre puntos a TREAT_SPOT_DISTANCE alrededor
## del herido (en el navmesh y en contacto), el que menos ven de rodillas las amenazas que conoce
## `rescuer` (por confianza); empate, el más cercano a él. Sin amenazas, el herido mismo (INF).
func treat_spot(rescuer: Soldier, victim: Soldier) -> Vector3:
	var threats := rescuer.memory.strongest(RescuePlanner.MAX_THREATS)
	if threats.is_empty() or not _map.is_valid():
		return Vector3.INF
	var space := rescuer.get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_score := INF
	for i in TREAT_SPOT_DIRECTIONS:
		var angle := TAU * i / TREAT_SPOT_DIRECTIONS
		var spot := victim.global_position + Vector3(cos(angle), 0.0, sin(angle)) * TREAT_SPOT_DISTANCE
		spot = NavigationServer3D.map_get_closest_point(_map, spot)
		if GroundMath.reach_distance(spot, victim.global_position) > CONTACT_DISTANCE - TREAT_SPOT_MARGIN \
				or absf(spot.y - victim.global_position.y) > CONTACT_HEIGHT:
			continue
		var score := _spot_score(rescuer, threats, space, spot)
		if score < best_score:
			best_score = score
			best = spot
	return best


## Dónde se arrodilla quien reanima (D113): a un lado del pecho del herido, a CPR_HAND_REACH,
## en el que menos ven las amenazas que conoce `rescuer`; empate (o sin amenazas), el más
## cercano a él. INF si ningún lado está en el navmesh.
func cpr_spot(rescuer: Soldier, victim: Soldier) -> Vector3:
	if not _map.is_valid():
		return Vector3.INF
	var chest := chest_point(victim)
	var across := victim.get_facing().cross(Vector3.UP).normalized()
	var threats := rescuer.memory.strongest(RescuePlanner.MAX_THREATS)
	var space := rescuer.get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_score := INF
	for side in [1.0, -1.0]:
		var wanted: Vector3 = chest + across * side * CPR_HAND_REACH
		var spot := NavigationServer3D.map_get_closest_point(_map, wanted)
		if GroundMath.reach_distance(spot, wanted) > CPR_SPOT_MAX_SHIFT or absf(spot.y - victim.global_position.y) > CONTACT_HEIGHT:
			continue
		var score := _spot_score(rescuer, threats, space, spot)
		if score < best_score:
			best_score = score
			best = spot
	return best


## Lo que suma a la carrera ir desde el contacto hasta un lado del pecho (D113); nada si ya
## está en uno.
func cpr_spot_seconds(rescuer: Soldier, victim: Soldier) -> float:
	var chest := chest_point(victim)
	var across := victim.get_facing().cross(Vector3.UP).normalized()
	for side in [1.0, -1.0]:
		var spot: Vector3 = chest + across * side * CPR_HAND_REACH
		if GroundMath.reach_distance(rescuer.global_position, spot) <= CPR_SPOT_ARRIVE_DISTANCE:
			return 0.0
	return CPR_SPOT_SECONDS


## Pecho del herido tendido (D113), en el suelo bajo él.
static func chest_point(victim: Soldier) -> Vector3:
	return victim.global_position + victim.get_facing() * CHEST_FROM_HIPS


## Cuánto ven de rodillas en `spot` las amenazas (por confianza; pesa cien veces más) más la
## distancia desde `rescuer`: menor es mejor.
func _spot_score(rescuer: Soldier, threats: Array[ThreatRecord], space: PhysicsDirectSpaceState3D, spot: Vector3) -> float:
	var seen := 0.0
	for threat in threats:
		var eye := threat.last_position + Vector3.UP * Soldier.EYE_HEIGHT
		var query := PhysicsRayQueryParameters3D.create(eye, spot + Vector3.UP * KNEEL_HEIGHT, WORLD_LAYER_MASK)
		if space.intersect_ray(query).is_empty():
			seen += threat.confidence
	return seen * 100.0 + GroundMath.reach_distance(spot, rescuer.global_position)


func _spot_arrive_distance(job: Job) -> float:
	return CPR_SPOT_ARRIVE_DISTANCE if job.kind == Kind.CPR else TREAT_SPOT_ARRIVE_DISTANCE


## El compañero que llega antes entre los que pueden ir; empate por ID. `reasons` recoge, por
## motivo, cuántos se descartaron (para el registro).
func _best_responder(victim: Soldier, kind: Kind, reasons: Dictionary,
		policy: Squad.RescuePolicy = Squad.RescuePolicy.IMMEDIATE) -> Soldier:
	var best: Soldier = null
	var best_eta := INF
	var left := victim.health.seconds_left() if victim.health.seconds_left() >= 0.0 else INF
	var action_seconds := HealthComponent.TREATMENT_SECONDS + TREAT_MARGIN_SECONDS if kind == Kind.TREAT else 0.0
	# JUG-258: adentro de un vehículo lo atiende su tripulación (evacuación del vehículo), no los de afuera.
	if victim.is_aboard():
		reasons["va dentro de un vehículo"] = 1
		return null
	for soldier in _soldiers:
		if soldier == victim or soldier.faction_id != victim.faction_id or not soldier.is_capable() or soldier.is_aboard():
			continue
		var reason := _unavailable(soldier, victim, kind, policy)
		if reason.is_empty():
			var eta := eta_seconds(soldier, victim)
			if kind == Kind.CPR:
				eta += cpr_spot_seconds(soldier, victim)
			if eta + action_seconds >= left:
				reason = "lejos"
			elif eta < best_eta or eta == best_eta and soldier.entity_id < best.entity_id:
				best = soldier
				best_eta = eta
				continue
			else:
				continue
		reasons[reason] = reasons.get(reason, 0) + 1
	return best


func _unavailable(soldier: Soldier, victim: Soldier, kind: Kind,
		policy: Squad.RescuePolicy = Squad.RescuePolicy.IMMEDIATE) -> String:
	var prudent := policy == Squad.RescuePolicy.PRUDENT
	# D121: la primera implementación de doc 09 usa el mismo escuadrón. Si en el del herido no
	# queda nadie capaz, coopera otro escuadrón cercano, salvo que el suyo esté en manual.
	if prudent and squads != null and not squads.same_squad(soldier, victim):
		var own := squads.squad_of(victim.entity_id)
		if own != null and not squads.capable_members(own).is_empty() \
				or squads.rescue_policy_for(soldier.entity_id) == Squad.RescuePolicy.MANUAL:
			return OTHER_SQUAD
	if _jobs.has(soldier.entity_id):
		return "atendiendo a otro"
	if _relieved.get(soldier.entity_id, "") == victim.health.episode_id:
		return "relevado"
	if _dispatcher.has_player_order(soldier.entity_id):
		return "con órdenes"
	# IMMEDIATE: suprimido sí va (en combate casi todos lo están); inmovilizado, no (D102).
	# PRUDENT (D121): suprimido tampoco.
	if soldier.suppression.is_pinned():
		return "inmovilizado"
	if prudent and soldier.suppression.is_suppressed():
		return SUPPRESSED
	if _peek != null and _peek.is_peeking(soldier.entity_id):
		return "asomado"
	if not knows_of(soldier, victim):
		return "no lo sabe"
	if kind == Kind.TREAT and _kit_owner(soldier, victim) == null:
		if not is_stabilized(victim) or not shelter_blocker(soldier, victim).is_empty():
			return "sin botiquín"
	if prudent and not _covered_enough(soldier, victim):
		return EXPOSED
	return ""


## Política de rescate del escuadrón de `victim` (D121); IMMEDIATE sin escuadrones.
func rescue_policy_for(victim: Soldier) -> Squad.RescuePolicy:
	return squads.rescue_policy_for(victim.entity_id) if squads != null else Squad.RescuePolicy.IMMEDIATE


## Rescate prudente (D121): ninguna amenaza que recuerda `rescuer` (con confianza ≥
## PRUDENT_MIN_CONFIDENCE) ve al herido de rodillas, o algún compañero libre puede suprimir
## alguna de las que él mismo recuerda (el fuego de cobertura de D104 se pedirá al empezar).
func _covered_enough(rescuer: Soldier, victim: Soldier) -> bool:
	var space := rescuer.get_world_3d().direct_space_state
	var spot := victim.global_position + Vector3.UP * KNEEL_HEIGHT
	var exposed := false
	for threat in rescuer.memory.strongest(RescuePlanner.MAX_THREATS):
		if threat.confidence < PRUDENT_MIN_CONFIDENCE:
			continue
		var eye := threat.last_position + Vector3.UP * Soldier.EYE_HEIGHT
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, spot, WORLD_LAYER_MASK)).is_empty():
			exposed = true
			break
	if not exposed:
		return true
	for ally in _soldiers:
		if ally == rescuer or ally == victim or ally.faction_id != rescuer.faction_id or ally.is_aboard() or not _can_cover(ally):
			continue
		for threat in ally.memory.strongest(RescuePlanner.MAX_THREATS):
			if ally.fire_control.suppress_blocker(threat.last_position).is_empty():
				return true
	return false


## Rescate manual (D121): un aviso por episodio en el registro; el herido sigue esperando por si
## el jugador cambia la política o da la orden.
func _notify_manual(victim: Soldier) -> void:
	var squad := squads.squad_of(victim.entity_id) if squads != null else null
	var key := "%s:manual" % victim.health.episode_id
	if _reported.get(victim.entity_id, "") == key:
		return
	_reported[victim.entity_id] = key
	manual_notice_count += 1
	_dispatcher.notify("[MED] %s %s (%s, rescate manual): espera tu orden" % [victim.entity_id,
		victim.health.describe(), squad.display_name() if squad != null else "sin escuadrón"])


func _report_nobody(victim: Soldier, kind: Kind, reasons: Dictionary) -> void:
	var parts := PackedStringArray()
	var keys: Array = reasons.keys()
	keys.sort()
	for reason: String in keys:
		parts.append("%d %s" % [reasons[reason], reason])
	var verb := "reanimar" if kind == Kind.CPR else "atender"
	# Estabilizado y nadie con botiquín: lo explica y pide evacuación (doc 09; D105).
	var evacuation := "; %s pide evacuación" % victim.entity_id if is_stabilized(victim) and reasons.has("sin botiquín") else ""
	_report(victim, "[MED] por ahora nadie puede ir a %s a %s (%s)%s" % [verb, victim.entity_id,
		", ".join(parts) if not parts.is_empty() else "sin compañeros capaces", evacuation])


## Una línea por episodio de la víctima.
func _report(victim: Soldier, text: String) -> void:
	var key := "%s:%s" % [victim.health.episode_id, text.get_slice("(", 0)]
	if _reported.get(victim.entity_id, "") == key:
		return
	_reported[victim.entity_id] = key
	_dispatcher.notify(text)
