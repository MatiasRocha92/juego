class_name PeekController
extends Node

## Asomo desde una cobertura que no deja disparar (doc 03 §2 y §4). AutonomousCover lo pide
## cuando un soldado se queda en su cobertura sin línea de tiro desde el punto. El asomo
## son órdenes normales del dispatcher con el emisor `auto`:
## 1. OUT: MOVE (preciso) al canto, detrás del extremo de la cobertura por el que se asoma:
##    el punto de asomo del candidato desde el que se ve a más amenazas recordadas es donde
##    quedan sus ojos inclinado (D134); se para a lo que se desplazan los ojos al inclinarse;
## 2. LEANING: en el canto toma la postura del asomo (de rodillas si está suprimido; de pie si
##    no), se lleva el fusil al hombro, mira hacia la amenaza (o hacia donde protege la
##    cobertura) y se inclina hacia el canto (Lean; por la izquierda, antes pasa el fusil al
##    hombro izquierdo). Si el tronco no cabe, no se asoma;
## 3. AIMING: inclinado, quieto durante un tiempo; AutonomousFire dispara si ve a alguien;
## 4. BACK: deshace la inclinación y, ya derecho, TAKE_COVER de vuelta al mismo candidato (la
##    reserva no se pierde: CoverService cuenta los puntos de asomo como parte del puesto).
## Solo asoma lo que se inclina: la cabeza, un hombro y el fusil (Lean ajusta el cuerpo
## físico). Antes de D134 salía del todo a 0,8 m más allá del extremo.
## Se vuelve antes de tiempo si queda inmovilizado, pasa a alto el fuego o el camino se
## bloquea. Una orden del jugador corta el asomo en el acto. Suprimido, el asomo es más
## corto; inmovilizado o en alto el fuego, no empieza.
## Además, un asomo de observación (`try_observe`, D091): desde una cobertura alta, sin
## necesitar amenazas recordadas, para mirar; inclinado mira hacia donde protege la cobertura.
## JUG-046 (D230): en la postura que eligió tras esa cobertura; de rodillas, alternando con uno
## de pie.
## Lo pide PostureController con su ciclo de observar. JUG-039 (D222): los asomos de observación
## alternan uno de solo la cabeza (`Lean.start(side, true)`: mira, no dispara) y uno completo.
## Supresión moderada y turnos (D095): suprimido sin inmovilizar, el asomo es corto y el
## enfriamiento antes del siguiente se sortea entre 3 y 6 s. Suprimido, nadie empieza un
## asomo mientras un compañero a menos de TURN_RADIUS está saliendo o asomado: el asomo en
## curso es su turno, y se libera al volver, al cancelarse o al caer. Si el puesto desaparece
## (CoverService.remove), el asomo se cancela.
## P-5 (JUG-058, D242): turnos por abertura. El hueco de una puerta o ventana de un edificio
## (`opening_of`) es de uno solo: aunque nadie esté suprimido, mientras un compañero sale, está
## asomado o aún se endereza por ese mismo hueco, nadie más empieza a asomarse por él. El hueco
## del asomo sale de su punto, así que no hay un estado aparte: solo se apunta cuándo hubo ojos
## por última vez en cada hueco (`_eyes_tick`). Vigilancia continua: si un hueco con puesto lleva
## WATCH_DUE_SECONDS sin nadie asomado, `watch_due` lo dice y PostureController asoma a uno por
## él, para que no pasen más de WATCH_GAP_SECONDS sin ojos. Nadie cambia de lado del hueco: cada
## uno se asoma desde su puesto por el canto de su lado; cruzar el hueco bajo fuego lo expone
## (el usuario, doc 16).

enum Phase { OUT, LEANING, AIMING, BACK }

const PHASE_TEXT: Dictionary = {Phase.OUT: "yendo al canto", Phase.LEANING: "asomándose", Phase.AIMING: "asomado",
	Phase.BACK: "volviendo"}
const PEEK_SECONDS: float = 3.0
const SUPPRESSED_PEEK_SECONDS: float = 1.5
## Tras volver, tiempo antes de poder asomarse otra vez.
const COOLDOWN_SECONDS: float = 2.0
## Suprimido, el enfriamiento se sortea en este intervalo (D095).
const SUPPRESSED_COOLDOWN_MIN_SECONDS: float = 3.0
const SUPPRESSED_COOLDOWN_MAX_SECONDS: float = 6.0
const TURN_RADIUS: float = 10.0
## D134: a esto o menos del sitio del canto ya está en él: se inclina sin moverse.
const AT_CORNER_DISTANCE: float = 0.15
## JUG-039: asomando solo la cabeza, lo menos que quedan los pies detrás del canto (m).
const HEAD_FEET_CLEARANCE: float = 0.07
## Fracción de la distancia de llegada que se pide de más al ir al canto (para en el sitio).
const ARRIVE_OVERSHOOT: float = 0.9
## Lo más que gira desde el frente de la cobertura para mirar a una amenaza al asomarse (75°).
const MAX_LOOK_ANGLE: float = 1.31
## Mientras se inclina, el fusil sigue al hombro al menos esto (ticks).
const HOLD_TICKS: int = 30
## JUG-046: hasta dónde mira, desde el punto de asomo y hacia delante, si de rodillas algo le tapa
## la vista que de pie no (m).
const LOW_VIEW_RANGE: float = 12.0
const WORLD_LAYER_MASK: int = 1
## P-5 (D242): lo más que queda un hueco con puesto sin nadie asomado (s), y cuándo se pide ya un
## asomo por él (s): entre el barrido que lo pide, ir al canto (cerca de 1 m desde el puesto), la
## postura y la inclinación se van unos 2 s (medido con `tools/probe_opening_watch.gd`).
const WATCH_GAP_SECONDS: float = 6.0
const WATCH_DUE_SECONDS: float = 3.0
## Un punto de asomo es de un hueco si queda a esta distancia o menos del plano de la pared (m) y
## dentro del ancho del marco más este margen (m).
const OPENING_DEPTH: float = 1.0
const OPENING_MARGIN: float = 0.2

var enabled: bool = true
## Asomos empezados en total (para pruebas y medidas).
var started_count: int = 0
## De ellos, asomos de observación.
var observe_count: int = 0
## Asomos que no empezaron porque un compañero cercano tenía el turno.
var turn_waits: int = 0
## Asomos cancelados porque su puesto desapareció.
var cancelled_count: int = 0
## D134: asomos que no se inclinaron porque el tronco no cabía.
var blocked_count: int = 0
## P-5: asomos que no empezaron porque un compañero tenía el turno de ese hueco.
var opening_turn_waits: int = 0
## P-5: asomos pedidos porque el hueco llevaba demasiado sin ojos.
var watch_count: int = 0
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _clock: SimulationClock
var _rng := RandomNumberGenerator.new()
## entity_id -> {candidate_id, point (donde quedan los ojos inclinado), spot (donde se para),
## toward (hacia el canto), look, stance, phase, until_tick, leaned, returning}.
var _peeks: Dictionary = {}
var _cooldown_until: Dictionary = {}
## entity_id -> cuántos asomos de observación lleva: se alternan los puntos de asomo.
var _observe_count: Dictionary = {}
## P-5: "bando|hueco" -> último tick en que alguien de ese bando estaba asomado por él.
var _eyes_tick: Dictionary = {}


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, clock: SimulationClock,
		cover: CoverService = null) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_clock = clock
	dispatcher.command_resolved.connect(_on_command_resolved)
	if cover != null:
		cover.candidate_removed.connect(_on_candidate_removed)


## Siembra los enfriamientos bajo supresión (Lab.reseed, D086).
func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed


func watch_unit(soldier: Soldier) -> void:
	soldier.order_finished.connect(func(entity_id: String, outcome: OrderOutcome.Kind) -> void:
		_after_order_finished.call_deferred(entity_id, outcome))
	soldier.went_down.connect(func(entity_id: String, _killer_id: String) -> void: _end(entity_id))


func is_peeking(entity_id: String) -> bool:
	return _peeks.has(entity_id)


## Fase del asomo en curso, o -1 si no se asoma.
func phase_of(entity_id: String) -> int:
	return _peeks[entity_id]["phase"] if _peeks.has(entity_id) else -1


## «asomado desde CV-09», o "" si no se asoma.
func describe(entity_id: String) -> String:
	if not _peeks.has(entity_id):
		return ""
	var peek: Dictionary = _peeks[entity_id]
	return "%s (%s)" % [PHASE_TEXT[peek["phase"]], peek["candidate_id"]]


## Empieza a asomarse desde `candidate` si puede y algún punto de asomo tiene línea de tiro
## a una amenaza recordada. Devuelve si empezó.
func try_start(soldier: Soldier, candidate: CoverCandidate, threats: Array[ThreatRecord],
		evaluator: CoverEvaluator) -> bool:
	if not enabled or soldier.locomotion.is_braking() or soldier.posture.is_prone_committed() or is_peeking(soldier.entity_id) or candidate.peek_positions.is_empty():
		return false
	if _clock.tick < _cooldown_until.get(soldier.entity_id, 0):
		return false
	if not AutonomousFire.may_fire_on_own(soldier) or soldier.suppression.is_pinned() or soldier.weapon.is_out_of_ammo():
		return false
	if _turn_taken(soldier):
		return false
	var best_point := Vector3.ZERO
	var best_opportunity := 0.0
	for point in candidate.peek_positions:
		if crosses_room(candidate.position, point):
			continue
		var opportunity := evaluator.opportunity_at(point, threats)
		if opportunity > best_opportunity:
			best_point = point
			best_opportunity = opportunity
	if best_opportunity <= 0.0:
		return false
	if _opening_taken(soldier, best_point):
		return false
	if not _begin(soldier, candidate, best_point, _look_toward(candidate, best_point, threats)):
		return false
	started_count += 1
	return true


## Se asoma a mirar desde `candidate` sin amenazas que lo justifiquen (D091), alternando sus
## puntos de asomo. Mismas condiciones que `try_start` y, como AutonomousCover antes de
## llamar a `try_start`, nunca con una orden del jugador en curso (ni cubriendo en un avance
## por saltos). Mira hacia donde protege la cobertura. Devuelve si empezó.
func try_observe(soldier: Soldier, candidate: CoverCandidate, stance: Posture.Stance = Posture.Stance.STANDING) -> bool:
	if not enabled or soldier.locomotion.is_braking() or soldier.posture.is_prone_committed() or is_peeking(soldier.entity_id) or candidate.peek_positions.is_empty():
		return false
	if _dispatcher.has_player_order(soldier.entity_id):
		return false
	if _clock.tick < _cooldown_until.get(soldier.entity_id, 0):
		return false
	if not AutonomousFire.may_fire_on_own(soldier) or soldier.suppression.is_pinned() or soldier.weapon.is_out_of_ammo():
		return false
	if _turn_taken(soldier):
		return false
	var count: int = _observe_count.get(soldier.entity_id, 0)
	var sides := candidate.peek_positions.size()
	# D223 (usuario): sin amenazas conocidas, solo la cabeza; recordando alguna, de costado,
	# inclinándose con el fusil al hombro. Si la cabeza ve a alguien, sigue el asomo completo.
	var head_only := soldier.memory.strongest(AutonomousCover.MAX_THREATS).is_empty()
	# JUG-046: quien eligió estar de rodillas se asoma de rodillas, salvo si de rodillas algo más
	# adelante (una pared baja) le tapa la vista.
	var point := candidate.peek_positions[count % sides]
	# P-5: si el hueco de su puesto lleva demasiado sin ojos, se asoma por él.
	var watch_point: Variant = _overdue_point(soldier, candidate)
	if watch_point != null:
		point = watch_point
	if _opening_taken(soldier, point):
		return false
	var peek_stance := stance
	if peek_stance == Posture.Stance.CROUCHED and not _low_view_clear(soldier, candidate, point):
		peek_stance = Posture.Stance.STANDING
	if not _begin(soldier, candidate, point, -candidate.normal, head_only, peek_stance):
		return false
	_observe_count[soldier.entity_id] = count + 1
	started_count += 1
	observe_count += 1
	if watch_point != null:
		watch_count += 1
	return true


## JUG-077 (D264): `to` cae en otra habitación de un edificio (o fuera) que `from`. Un asomo no
## cruza una puerta: en una casa generada, un puesto del pasillo junto a una puerta tenía su punto
## de asomo al otro lado, y el defensor tumbaba la puerta y entraba en la otra habitación para
## «asomarse».
func crosses_room(from: Vector3, to: Vector3) -> bool:
	for building in _dispatcher.buildings:
		if is_instance_valid(building) and (building.contains(from) or building.contains(to)):
			return building.room_at(from) != building.room_at(to)
	return false


## P-5 (D242): el hueco (puerta o ventana de un edificio) por el que se asoma desde `point`, como
## "edificio:abertura", o "" si el punto no está en el hueco de ninguna abertura. JUG-059: las
## ventanas, que no son portales, también.
func opening_of(point: Vector3) -> String:
	for building in _dispatcher.buildings:
		if not is_instance_valid(building):
			continue
		var local := building.to_local(point)
		for portal_id in building.portal_ids():
			var portal := building.portal(portal_id)
			var offset := local - portal.center
			if absf(offset.dot(portal.normal)) <= OPENING_DEPTH and absf(offset.dot(portal.along())) <= portal.width * 0.5 + OPENING_MARGIN \
					and offset.y > -0.5 and offset.y < portal.height:
				return "%d:%s" % [building.get_instance_id(), portal_id]
		# JUG-059: también las ventanas (por encima del alféizar se mira igual que por un hueco).
		for window_id in building.window_ids():
			var window := building.window(window_id)
			var offset := local - window.center
			if absf(offset.dot(window.normal)) <= OPENING_DEPTH and absf(offset.dot(window.along())) <= window.width * 0.5 + OPENING_MARGIN \
					and offset.y > -0.5 and offset.y < window.top_height:
				return "%d:%s" % [building.get_instance_id(), window_id]
	return ""


## P-5: el hueco de su puesto (si alguno de sus puntos de asomo da a uno) lleva WATCH_DUE_SECONDS
## sin nadie de su bando asomado por él.
func watch_due(soldier: Soldier, candidate: CoverCandidate) -> bool:
	return enabled and _overdue_point(soldier, candidate) != null


## P-5: el punto de asomo de `candidate` que da a un hueco sin ojos desde hace WATCH_DUE_SECONDS, o
## null. El reloj de un hueco empieza la primera vez que se pregunta por él: quien llega al puesto
## acaba de ver el hueco al acercarse, y se asoma con su ciclo o pasado ese tiempo.
func _overdue_point(soldier: Soldier, candidate: CoverCandidate) -> Variant:
	var due := roundi(WATCH_DUE_SECONDS * SimulationClock.TICKS_PER_SECOND)
	for point in candidate.peek_positions:
		var opening := opening_of(point)
		if opening.is_empty() or crosses_room(candidate.position, point):
			continue
		# JUG-078 (D265): un defensor no se asoma por el hueco de una puerta (se pondría en el
		# umbral, el embudo fatal): la vigila desde dentro; por las ventanas, sí.
		if soldier.watch_point.is_finite() and _is_portal_opening(opening):
			continue
		var key := "%s|%s" % [soldier.faction_id, opening]
		if not _eyes_tick.has(key):
			_eyes_tick[key] = _clock.tick
		elif _clock.tick - int(_eyes_tick[key]) >= due:
			return point
	return null


## JUG-078: `opening` ("edificio:abertura", de `opening_of`) es una puerta o hueco, no una ventana.
func _is_portal_opening(opening: String) -> bool:
	var parts := opening.split(":", true, 1)
	for building in _dispatcher.buildings:
		if is_instance_valid(building) and str(building.get_instance_id()) == parts[0]:
			return building.portal_ids().has(parts[1])
	return false


## P-5: otro de su bando sale, está asomado o aún se endereza por el hueco de `point`: es su turno.
func _opening_taken(soldier: Soldier, point: Vector3) -> bool:
	var opening := opening_of(point)
	if opening.is_empty():
		return false
	for entity_id: String in _peeks:
		var peek: Dictionary = _peeks[entity_id]
		if entity_id == soldier.entity_id or peek.get("opening", "") != opening:
			continue
		var other := _registry.get_entity(entity_id) as Soldier
		if other == null or other.faction_id != soldier.faction_id:
			continue
		if peek["phase"] != Phase.BACK or other.lean.is_active():
			opening_turn_waits += 1
			return true
	return false


## JUG-046: si de rodillas, desde `point` y hacia delante, ve tan lejos como de pie (hasta
## LOW_VIEW_RANGE).
func _low_view_clear(soldier: Soldier, candidate: CoverCandidate, point: Vector3) -> bool:
	var space := soldier.get_world_3d().direct_space_state
	var front := -GroundMath.flat(candidate.normal).normalized() * LOW_VIEW_RANGE
	var reach := {}
	for stance in [Posture.Stance.CROUCHED, Posture.Stance.STANDING]:
		var eye: Vector3 = point + Vector3.UP * Posture.EYE_HEIGHTS[stance]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + front, WORLD_LAYER_MASK))
		reach[stance] = LOW_VIEW_RANGE if hit.is_empty() else GroundMath.flat_distance(eye, hit["position"])
	return reach[Posture.Stance.CROUCHED] >= reach[Posture.Stance.STANDING] - 0.5


## D134: hacia dónde se inclina para asomarse por `point` (el canto queda hacia ahí desde el
## puesto), en el plano y normalizado; cero si el punto no queda a un lado del puesto.
static func lean_direction(candidate: CoverCandidate, point: Vector3) -> Vector3:
	var offset := GroundMath.flat(point - candidate.position)
	var normal := GroundMath.flat(candidate.normal).normalized()
	offset -= normal * offset.dot(normal)
	return offset.normalized() if offset.length() > 0.05 else Vector3.ZERO


## D134: dónde se para para asomarse por `point` con la postura `stance`: detrás del canto, a lo
## que se desplazan los ojos al inclinarse, así que inclinado los ojos quedan en `point`. JUG-039:
## asomando solo la cabeza (`head_only`) se inclina menos y se para más cerca del canto, pero con
## los pies al menos HEAD_FEET_CLEARANCE detrás (el canto está a CoverVolume.PEEK_BEYOND antes de
## `point`); los ojos quedan algo antes de `point`, aún más allá del canto.
static func corner_spot(candidate: CoverCandidate, point: Vector3, stance: Posture.Stance,
		head_only: bool = false) -> Vector3:
	var eye: Vector2 = Lean.OFFSETS[stance][&"eye"]
	var back := eye.x
	if head_only:
		back = maxf(eye.x * Lean.head_depth(stance), CoverVolume.PEEK_BEYOND + HEAD_FEET_CLEARANCE)
	return point - lean_direction(candidate, point) * back


## D134: va al canto (si no está ya en él) y, al llegar, se inclina. Suprimido, de rodillas;
## JUG-046: también si eligió estar de rodillas (`chosen`).
func _begin(soldier: Soldier, candidate: CoverCandidate, point: Vector3, look: Vector3,
		head_only: bool = false, chosen: Posture.Stance = Posture.Stance.STANDING) -> bool:
	var toward := lean_direction(candidate, point)
	if toward.is_zero_approx():
		return false
	var stance := Posture.Stance.CROUCHED if soldier.suppression.is_suppressed() or chosen == Posture.Stance.CROUCHED \
		else Posture.Stance.STANDING
	var spot := corner_spot(candidate, point, stance, head_only)
	if crosses_room(candidate.position, spot):
		return false
	var peek := {"candidate_id": candidate.candidate_id, "point": point, "spot": spot, "toward": toward,
		"look": look, "stance": stance, "phase": Phase.OUT, "until_tick": 0, "leaned": false, "head_only": head_only,
		"opening": opening_of(point)}
	if GroundMath.reach_distance(soldier.global_position, spot) <= AT_CORNER_DISTANCE and not soldier.locomotion.is_moving:
		peek["phase"] = Phase.LEANING
		_peeks[soldier.entity_id] = peek
		return true
	# La marcha para a PRECISE_ARRIVE_DISTANCE de su destino: se le pide un poco más allá, en la
	# dirección en que llega, para que se pare en el sitio y no unos centímetros antes (los ojos
	# no pasarían del canto).
	var approach := GroundMath.flat(spot - soldier.global_position).normalized()
	var target := spot + approach * Locomotion.PRECISE_ARRIVE_DISTANCE * ARRIVE_OVERSHOOT
	var actor_ids: Array[String] = [soldier.entity_id]
	var command := _dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID,
		soldier.faction_id, actor_ids, target)
	command.parameters[Command.PRECISE_PARAMETER] = true
	var result := _dispatcher.submit(command)
	if result.accepted_actor_ids.is_empty():
		return false
	_peeks[soldier.entity_id] = peek
	return true


## Hacia dónde mira al asomarse: hacia la amenaza más segura, sin girarse más de MAX_LOOK_ANGLE
## desde el frente de la cobertura (de espaldas a ella no se asoma nadie).
static func _look_toward(candidate: CoverCandidate, point: Vector3, threats: Array[ThreatRecord]) -> Vector3:
	var front := -GroundMath.flat(candidate.normal).normalized()
	var best: ThreatRecord = null
	for threat in threats:
		if best == null or threat.confidence > best.confidence:
			best = threat
	if best == null:
		return front
	var wanted := GroundMath.flat(best.last_position - point)
	if wanted.length() < 0.01:
		return front
	var angle := clampf(front.signed_angle_to(wanted, Vector3.UP), -MAX_LOOK_ANGLE, MAX_LOOK_ANGLE)
	return front.rotated(Vector3.UP, angle)


func _physics_process(_delta: float) -> void:
	for entity_id: String in _peeks.keys():
		var peek: Dictionary = _peeks[entity_id]
		var soldier := _registry.get_entity(entity_id) as Soldier
		if soldier == null:
			_peeks.erase(entity_id)
			continue
		# P-5: ojos en el hueco.
		if not (peek["opening"] as String).is_empty() and soldier.lean.is_leaned():
			_eyes_tick["%s|%s" % [soldier.faction_id, peek["opening"]]] = _clock.tick
		match peek["phase"]:
			Phase.LEANING:
				_step_leaning(soldier, peek)
			Phase.BACK:
				_step_back(soldier, peek)
				continue
		if not _peeks.has(entity_id) or peek["phase"] == Phase.BACK:
			continue
		# JUG-039: primero los ojos, luego el arma. Si asomando solo la cabeza ve a un enemigo,
		# vuelve derecho y se asoma del todo por el mismo canto, para dispararle.
		if peek["phase"] == Phase.AIMING and peek.get("head_only", false) and _sees_hostile(soldier):
			peek["head_only"] = false
			peek["leaned"] = false
			peek["phase"] = Phase.LEANING
			soldier.lean.stop()
			continue
		var must_hide := not AutonomousFire.may_fire_on_own(soldier) or soldier.suppression.is_pinned() \
			or soldier.weapon.is_reloading() or soldier.weapon.is_waiting_to_reload() \
			or soldier.lean.is_leaned() and soldier.weapon.barrel_blocked
		var time_up: bool = peek["phase"] == Phase.AIMING and _clock.tick >= peek["until_tick"]
		if must_hide or time_up:
			_return(soldier)


## D134: en el canto. Toma la postura del asomo, baja el fusil a la guardia alta con el cañón
## arriba (no se mete en la pared), mira hacia donde se asoma y se inclina hacia el canto; al
## inclinarse se lo lleva al hombro, e inclinado del todo empieza a apuntar.
func _step_leaning(soldier: Soldier, peek: Dictionary) -> void:
	var lean := soldier.lean
	var fire := soldier.fire_control
	if peek["leaned"]:
		# JUG-039: solo la cabeza, un vistazo corto con el fusil en guardia alta.
		var head_only: bool = peek.get("head_only", false)
		if lean.is_leaned():
			peek["phase"] = Phase.AIMING
			var seconds := SUPPRESSED_PEEK_SECONDS if soldier.suppression.is_suppressed() or head_only else PEEK_SECONDS
			peek["until_tick"] = _clock.tick + int(seconds * SimulationClock.TICKS_PER_SECOND)
			if not head_only:
				fire.hold_aim(peek["until_tick"])
		elif not lean.is_active():
			_return(soldier)
		elif lean.phase == Lean.Phase.LEAN_OUT and not head_only:
			fire.hold_aim(_clock.tick + HOLD_TICKS)
		return
	if soldier.locomotion.is_moving or lean.is_active():
		return
	var posture := soldier.posture
	if posture.stance != peek["stance"] or posture.is_transitioning():
		posture.request(peek["stance"])
		return
	if fire.is_shouldered() and not fire.is_busy():
		fire.lower_aim()
	if fire.is_lowering() or fire.is_raising():
		return
	soldier.face(peek["look"])
	var right := soldier.get_facing().cross(Vector3.UP)
	var toward_side := 1 if right.dot(peek["toward"]) >= 0.0 else -1
	if not lean.start(toward_side, peek.get("head_only", false)):
		# Sin sitio para el tronco (otra pared, el canto de otra caja): no se asoma.
		blocked_count += 1
		_end(soldier.entity_id)
		return
	peek["leaned"] = true


static func _sees_hostile(soldier: Soldier) -> bool:
	for record in soldier.memory.records():
		if record.is_visible:
			return true
	return false


## D134: vuelve del canto (deshace la inclinación) y después a su puesto.
func _step_back(soldier: Soldier, peek: Dictionary) -> void:
	if soldier.lean.is_active() or peek.get("returning", false):
		return
	peek["returning"] = true
	var candidate_id: String = peek["candidate_id"]
	var actor_ids: Array[String] = [soldier.entity_id]
	var result := _dispatcher.submit(_dispatcher.create_command(Command.Kind.TAKE_COVER,
		Command.AUTONOMOUS_ISSUER_ID, soldier.faction_id, actor_ids, Vector3.ZERO, candidate_id))
	if result.accepted_actor_ids.is_empty() or not soldier.locomotion.is_moving:
		_end(soldier.entity_id)


## Diferido: un final de orden llega en mitad de otra orden (la que la sustituye), y una
## orden del jugador ya habrá cortado el asomo cuando esto se ejecute.
func _after_order_finished(entity_id: String, outcome: OrderOutcome.Kind) -> void:
	if not _peeks.has(entity_id):
		return
	var soldier := _registry.get_entity(entity_id) as Soldier
	if soldier == null:
		_peeks.erase(entity_id)
		return
	var peek: Dictionary = _peeks[entity_id]
	match peek["phase"]:
		Phase.OUT:
			if outcome == OrderOutcome.Kind.ARRIVED:
				# D134: en el canto; se inclina en `_step_leaning`.
				peek["phase"] = Phase.LEANING
			elif not soldier.locomotion.is_moving:
				_return(soldier)
		Phase.BACK:
			# Llegó, o el camino de vuelta se bloqueó: AutonomousCover decide desde ahí.
			if peek.get("returning", false) and not soldier.locomotion.is_moving:
				_end(entity_id)


## Vuelve: deshace la inclinación (si la hay) y, ya derecho, a su puesto (`_step_back`).
func _return(soldier: Soldier) -> void:
	var peek: Dictionary = _peeks[soldier.entity_id]
	peek["phase"] = Phase.BACK
	if soldier.lean.is_active():
		soldier.lean.stop()
		soldier.fire_control.release_aim()


## Suprimido, un compañero a menos de TURN_RADIUS que está saliendo o asomado tiene el turno
## (D095). Sin supresión no hay turnos: dos que se miran a la vez se encuentran antes, y con
## turnos siempre los duelos se alargaban (de 25 a 29,5 s de media).
func _turn_taken(soldier: Soldier) -> bool:
	if not soldier.suppression.is_suppressed():
		return false
	for entity_id: String in _peeks:
		if entity_id == soldier.entity_id or _peeks[entity_id]["phase"] == Phase.BACK:
			continue
		var other := _registry.get_entity(entity_id) as Soldier
		if other != null and other.faction_id == soldier.faction_id \
				and GroundMath.reach_distance(other.global_position, soldier.global_position) < TURN_RADIUS:
			turn_waits += 1
			return true
	return false


func _end(entity_id: String) -> void:
	if not _peeks.erase(entity_id):
		return
	var seconds := COOLDOWN_SECONDS
	var soldier := _registry.get_entity(entity_id) as Soldier
	if soldier != null:
		# D134: quien deja de asomarse (orden del jugador, puesto perdido) vuelve del canto.
		soldier.lean.stop()
		if soldier.suppression.is_suppressed():
			seconds = _rng.randf_range(SUPPRESSED_COOLDOWN_MIN_SECONDS, SUPPRESSED_COOLDOWN_MAX_SECONDS)
	_cooldown_until[entity_id] = _clock.tick + int(seconds * SimulationClock.TICKS_PER_SECOND)


## El puesto del asomo dejó de existir (D095): se cancela. Si aún iba al punto de asomo, se
## detiene; desde ahí decide AutonomousCover.
func _on_candidate_removed(candidate_id: String) -> void:
	for entity_id: String in _peeks.keys():
		if _peeks[entity_id]["candidate_id"] != candidate_id:
			continue
		var soldier := _registry.get_entity(entity_id) as Soldier
		var going_out: bool = _peeks[entity_id]["phase"] == Phase.OUT
		_end(entity_id)
		cancelled_count += 1
		if soldier != null and soldier.is_capable() and going_out and soldier.locomotion.is_moving:
			var actor_ids: Array[String] = [entity_id]
			_dispatcher.submit(_dispatcher.create_command(Command.Kind.STOP, Command.AUTONOMOUS_ISSUER_ID,
				soldier.faction_id, actor_ids))


## Una orden que no sea propia corta el asomo: el jugador manda.
func _on_command_resolved(result: CommandResult) -> void:
	if result.issuer_id == Command.AUTONOMOUS_ISSUER_ID:
		return
	for actor_id in result.accepted_actor_ids:
		if result.kind != Command.Kind.keys()[Command.Kind.SET_FIRE_STANCE]:
			_end(actor_id)
