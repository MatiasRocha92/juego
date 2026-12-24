class_name HearingService
extends Node

## Oído (D093, RTS-007 etapa 1; doc 03 §1: «oír un disparo produce una zona aproximada»).
## Cada disparo se oye hasta HEARING_RANGE. Quien no ve al tirador en su último barrido recibe
## en su memoria una zona: rumbo con error de ±BEARING_ERROR_DEGREES y distancia con error de
## ±DISTANCE_ERROR, sorteados con la semilla de la batalla. La zona no identifica al tirador y
## nunca es su posición exacta (SIG-01). Cada tirador se procesa como mucho cada
## SHOOTER_INTERVAL_TICKS: una ráfaga es un solo ruido. Esa limitación usa el ID del tirador,
## pero el oyente no lo recibe.
## JUG-082 (D269): la zona lleva la altura del suelo de quien hizo el ruido (se oye si es arriba o
## abajo; antes quedaba a la altura 0 y la cobertura no veía a un tirador de la planta de arriba).
## Pasos: quien anda hace ruido cada FOOTSTEP_INTERVAL_TICKS, que se oye más lejos cuanto más deprisa
## va (`footstep_reach`): por debajo de SILENT_SPEED (el paso sigiloso) no se oye. Cada pared o suelo
## entre los dos (rayo del mundo, como mucho MAX_WALLS) divide el alcance entre WALL_DIVISOR; a través
## de una pared el rumbo y la distancia se estiman peor (MUFFLED_*). Mismas reglas que un disparo: solo
## enemigos que no lo ven, una zona sin identidad, nunca su posición. Sorteo aparte (`_step_rng`): no
## cambia la secuencia de los disparos.

const HEARING_RANGE: float = 150.0
const BEARING_ERROR_DEGREES: float = 15.0
const DISTANCE_ERROR: float = 0.3
## Radio de la zona por metro de distancia: cubre el error máximo de rumbo y distancia
## (|1,3·e^(i·15°) − 1| ≈ 0,42).
const UNCERTAINTY_PER_METER: float = 0.45
const SHOOTER_INTERVAL_TICKS: int = 30
## JUG-082 (D269): pasos. Velocidad (m/s, en planta) por debajo de la cual no se oyen, y alcance (m)
## a cada velocidad de FOOTSTEP_SPEEDS (entre medias, lineal; por encima, el último).
const FOOTSTEP_INTERVAL_TICKS: int = 30
const SILENT_SPEED: float = 1.6
const FOOTSTEP_SPEEDS: Array[float] = [1.6, 2.5, 3.5, 6.0]
const FOOTSTEP_REACHES: Array[float] = [3.0, 6.0, 10.0, 20.0]
const WALL_DIVISOR: float = 2.0
const MAX_WALLS: int = 3
const MUFFLED_BEARING_ERROR_DEGREES: float = 35.0
const MUFFLED_DISTANCE_ERROR: float = 0.5
## |1,5·e^(i·35°) − 1| ≈ 0,9.
const MUFFLED_UNCERTAINTY_PER_METER: float = 0.95
## De dónde sale el ruido de los pasos y a qué altura se oye (sobre el suelo de cada uno).
const STEP_SOURCE_HEIGHT: float = 0.3
const EAR_HEIGHT: float = 1.6
const STEP_SEED_OFFSET: int = 82

var enabled: bool = true
## Alcance en uso; las pruebas lo acortan para comprobar el límite.
var hearing_range: float = HEARING_RANGE
## Zonas escritas en memorias (pruebas y medidas). Las de pasos, aparte.
var heard_count: int = 0
var footsteps_heard: int = 0
var _clock: SimulationClock
var _soldiers: Array[Soldier] = []
var _rng := RandomNumberGenerator.new()
var _step_rng := RandomNumberGenerator.new()
## entity_id del tirador → tick desde el que vuelve a oírse.
var _next_tick: Dictionary = {}
## entity_id → tick de su próximo paso que se oye.
var _next_step: Dictionary = {}
var _wall_query: PhysicsRayQueryParameters3D


func setup(clock: SimulationClock) -> void:
	_clock = clock


## Siembra los errores de estimación (Lab.reseed, D086).
func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed
	_step_rng.seed = rng_seed + STEP_SEED_OFFSET
	_next_tick.clear()
	_next_step.clear()


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	soldier.shot_fired.connect(func(from: Vector3, _to: Vector3) -> void: _on_shot(soldier, from))
	soldier.tree_exiting.connect(func() -> void: _soldiers.erase(soldier))


## JUG-082 (D269): hasta dónde se oyen (m, sin paredes) los pasos de quien va a `speed` m/s.
static func footstep_reach(speed: float) -> float:
	if speed < SILENT_SPEED:
		return 0.0
	for i in range(1, FOOTSTEP_SPEEDS.size()):
		if speed <= FOOTSTEP_SPEEDS[i]:
			var t := inverse_lerp(FOOTSTEP_SPEEDS[i - 1], FOOTSTEP_SPEEDS[i], speed)
			return lerpf(FOOTSTEP_REACHES[i - 1], FOOTSTEP_REACHES[i], t)
	return FOOTSTEP_REACHES.back()


func _physics_process(_delta: float) -> void:
	if not enabled or _clock == null:
		return
	for source in _soldiers:
		if not source.is_capable() or source.is_aboard() or _clock.tick < int(_next_step.get(source.entity_id, 0)):
			continue
		var reach := footstep_reach(GroundMath.flat(source.velocity).length())
		if reach <= 0.0:
			continue
		_next_step[source.entity_id] = _clock.tick + FOOTSTEP_INTERVAL_TICKS
		_steps(source, reach)


func _on_shot(shooter: Soldier, origin: Vector3) -> void:
	if not enabled or _clock.tick < _next_tick.get(shooter.entity_id, 0):
		return
	_next_tick[shooter.entity_id] = _clock.tick + SHOOTER_INTERVAL_TICKS
	_spread(shooter, origin, hearing_range)


## JUG-037 (D220): otro ruido de un soldado (la patada a una puerta) que se oye hasta `reach`
## metros (como mucho el alcance en uso), con los mismos errores que un disparo.
func hear_noise(source: Soldier, origin: Vector3, reach: float) -> void:
	if enabled:
		_spread(source, origin, minf(reach, hearing_range))


func _spread(shooter: Soldier, origin: Vector3, reach: float) -> void:
	for listener in _soldiers:
		if listener.faction_id == shooter.faction_id or not listener.is_capable() or listener.is_aboard():
			continue
		var offset := GroundMath.flat(origin - listener.global_position)
		var distance := offset.length()
		if distance > reach or is_zero_approx(distance):
			continue
		var known := listener.memory.get_record(shooter.entity_id)
		if known != null and known.is_visible:
			continue
		var bearing := deg_to_rad(_rng.randf_range(-BEARING_ERROR_DEGREES, BEARING_ERROR_DEGREES))
		var estimated := distance * _rng.randf_range(1.0 - DISTANCE_ERROR, 1.0 + DISTANCE_ERROR)
		var estimate := GroundMath.flat(listener.global_position) + offset.normalized().rotated(Vector3.UP, bearing) * estimated
		# JUG-082 (D269): a la altura del suelo de quien hizo el ruido.
		estimate.y = shooter.global_position.y
		listener.memory.hear(estimate, distance * UNCERTAINTY_PER_METER, _clock.tick)
		heard_count += 1


## JUG-082 (D269): los pasos de `source`, que sin paredes se oyen hasta `reach` metros.
func _steps(source: Soldier, reach: float) -> void:
	var origin := source.global_position
	for listener in _soldiers:
		if listener.faction_id == source.faction_id or not listener.is_capable() or listener.is_aboard():
			continue
		var offset := GroundMath.flat(origin - listener.global_position)
		var distance := offset.length()
		if distance > reach or is_zero_approx(distance):
			continue
		var known := listener.memory.get_record(source.entity_id)
		if known != null and known.is_visible:
			continue
		var walls := _walls_between(listener.get_world_3d().direct_space_state, listener.global_position + Vector3.UP * EAR_HEIGHT,
			origin + Vector3.UP * STEP_SOURCE_HEIGHT)
		if distance * pow(WALL_DIVISOR, walls) > reach:
			continue
		var muffled := walls > 0
		var bearing_error := MUFFLED_BEARING_ERROR_DEGREES if muffled else BEARING_ERROR_DEGREES
		var distance_error := MUFFLED_DISTANCE_ERROR if muffled else DISTANCE_ERROR
		var bearing := deg_to_rad(_step_rng.randf_range(-bearing_error, bearing_error))
		var estimated := distance * _step_rng.randf_range(1.0 - distance_error, 1.0 + distance_error)
		var estimate := GroundMath.flat(listener.global_position) + offset.normalized().rotated(Vector3.UP, bearing) * estimated
		estimate.y = origin.y
		listener.memory.hear(estimate, distance * (MUFFLED_UNCERTAINTY_PER_METER if muffled else UNCERTAINTY_PER_METER), _clock.tick)
		footsteps_heard += 1


## Paredes y suelos (cuerpos del mundo, capa de la vista) que corta la línea de `from` a `to`; como
## mucho MAX_WALLS + 1 (con más ya no se oye). JUG-197: la cuenta es la de `WallCount`, la misma que
## usa el sonido del jugador; la consulta es solo de este servicio (no comparten estado).
func _walls_between(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> int:
	if _wall_query == null:
		_wall_query = WallCount.make_query()
	return WallCount.between(space, _wall_query, from, to, MAX_WALLS + 1)
