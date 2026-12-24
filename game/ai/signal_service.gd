class_name SignalService
extends Node

## Señal visual de «enemigo ahí» (D094, RTS-007 etapa 2; doc 09 §«Supresión, señales y
## asomos», SIG-02). Tras cada barrido, un soldado vivo, en su puesto y bajo supresión que
## recuerda una amenaza (vista u oída) la señala con el brazo: la de más confianza, una vez
## por observación y como mucho cada COOLDOWN_SECONDS. La reciben solo los compañeros que
## pueden ver el gesto: a menos de SIGNAL_RANGE, con el emisor en su campo de visión (o muy
## cerca) y sin escenario entre sus ojos y la cabeza del emisor. Cada receptor anota una zona
## señalada, con error de rumbo y distancia medidos desde el emisor: nunca la posición exacta.
## El gesto se emite al empezar; la animación no crea información.

signal signal_emitted(tactical_signal: TacticalSignal, receivers: Array[String], rejections: Dictionary)

const SIGNAL_RANGE: float = 30.0
const COOLDOWN_SECONDS: float = 5.0
const GESTURE_SECONDS: float = 1.5
const BEARING_ERROR_DEGREES: float = 10.0
const DISTANCE_ERROR: float = 0.25
## Radio añadido por metro de distancia del emisor a la amenaza.
const UNCERTAINTY_PER_METER: float = 0.35
const VISION_MASK: int = 1
const REJECT_RANGE: String = "fuera de alcance"
const REJECT_BACK: String = "de espaldas"
const REJECT_BLOCKED: String = "tapado"

var enabled: bool = true
var emitted_count: int = 0
var received_count: int = 0
## entity_id del emisor → su última TacticalSignal (la presentación lee el gesto de aquí).
var last_by_emitter: Dictionary = {}
var _clock: SimulationClock
var _cover: CoverService
var _soldiers: Array[Soldier] = []
var _rng := RandomNumberGenerator.new()
var _serial: int = 0
## entity_id → tick desde el que puede volver a señalar.
var _cooldown_until: Dictionary = {}
## entity_id → `source_observation` ya señaladas.
var _signaled: Dictionary = {}


func setup(perception: PerceptionService, cover: CoverService, clock: SimulationClock) -> void:
	_cover = cover
	_clock = clock
	perception.scanned.connect(_on_scanned)


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)


## Siembra los errores de las zonas señaladas (Lab.reseed, D086).
func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed


## «señalando» mientras dura el gesto de `entity_id`, o "".
func describe(entity_id: String) -> String:
	return "señalando" if is_gesturing(entity_id) else ""


func is_gesturing(entity_id: String) -> bool:
	var last: TacticalSignal = last_by_emitter.get(entity_id)
	return last != null and _clock.tick < last.expires_tick


func _on_scanned(emitter: Soldier) -> void:
	if not enabled or not emitter.is_capable() or not emitter.suppression.is_suppressed():
		return
	if _clock.tick < _cooldown_until.get(emitter.entity_id, 0) or not _cover.is_in_cover(emitter):
		return
	var threats := emitter.memory.strongest(1)
	if threats.is_empty():
		return
	var threat := threats[0]
	var observation := "%s@%d" % [threat.key, threat.observed_tick]
	var done: Dictionary = _signaled.get_or_add(emitter.entity_id, {})
	if done.has(observation):
		return
	done[observation] = true
	_cooldown_until[emitter.entity_id] = _clock.tick + roundi(COOLDOWN_SECONDS * SimulationClock.TICKS_PER_SECOND)
	_emit(emitter, threat, observation)


func _emit(emitter: Soldier, threat: ThreatRecord, observation: String) -> void:
	_serial += 1
	var tactical_signal := TacticalSignal.new()
	tactical_signal.signal_id = "SIG-%04d" % _serial
	tactical_signal.emitter_id = emitter.entity_id
	tactical_signal.position = threat.last_position
	tactical_signal.uncertainty = threat.uncertainty
	tactical_signal.confidence = threat.confidence
	tactical_signal.observed_tick = threat.observed_tick
	tactical_signal.emitted_tick = _clock.tick
	tactical_signal.expires_tick = _clock.tick + roundi(GESTURE_SECONDS * SimulationClock.TICKS_PER_SECOND)
	tactical_signal.source_observation = observation
	last_by_emitter[emitter.entity_id] = tactical_signal
	emitted_count += 1
	var receivers: Array[String] = []
	var rejections: Dictionary = {}
	var space := emitter.get_world_3d().direct_space_state
	for ally in _soldiers:
		if ally == emitter or ally.faction_id != emitter.faction_id or not ally.is_capable() or ally.is_aboard():
			continue
		var reason := _rejection(ally, emitter, space)
		if not reason.is_empty():
			rejections[ally.entity_id] = reason
			continue
		receivers.append(ally.entity_id)
		_deliver(ally, emitter, tactical_signal)
	signal_emitted.emit(tactical_signal, receivers, rejections)


## Por qué `receiver` no ve el gesto de `emitter`, o "" si lo ve.
func _rejection(receiver: Soldier, emitter: Soldier, space: PhysicsDirectSpaceState3D) -> String:
	var offset := GroundMath.flat(emitter.global_position - receiver.global_position)
	if offset.length() > SIGNAL_RANGE:
		return REJECT_RANGE
	if offset.length() > PerceptionService.AWARENESS_RADIUS \
			and rad_to_deg(receiver.get_look_direction().angle_to(offset)) > PerceptionService.FIELD_OF_VIEW_DEGREES * 0.5:
		return REJECT_BACK
	var query := PhysicsRayQueryParameters3D.create(receiver.get_eye_point(), emitter.get_head_point(), VISION_MASK)
	if not space.intersect_ray(query).is_empty():
		return REJECT_BLOCKED
	return ""


## El gesto indica una dirección y una distancia aproximadas desde el emisor.
func _deliver(receiver: Soldier, emitter: Soldier, tactical_signal: TacticalSignal) -> void:
	var offset := GroundMath.flat(tactical_signal.position - emitter.global_position)
	var distance := offset.length()
	var estimate := GroundMath.flat(tactical_signal.position)
	if not is_zero_approx(distance):
		var bearing := deg_to_rad(_rng.randf_range(-BEARING_ERROR_DEGREES, BEARING_ERROR_DEGREES))
		var estimated := distance * _rng.randf_range(1.0 - DISTANCE_ERROR, 1.0 + DISTANCE_ERROR)
		estimate = GroundMath.flat(emitter.global_position) + offset.normalized().rotated(Vector3.UP, bearing) * estimated
	var uncertainty := tactical_signal.uncertainty + distance * UNCERTAINTY_PER_METER
	receiver.memory.add_zone("signal", estimate, uncertainty, ThreatMemory.SIGNALED_CONFIDENCE, _clock.tick)
	received_count += 1
