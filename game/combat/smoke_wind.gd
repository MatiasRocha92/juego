class_name SmokeWind
extends RefCounted

## JUG-218: el viento que lleva el humo cambia de dirección despacio (ráfagas lentas): la pluma de una granada
## serpentea y se curva hacia un lado u otro (dibujos/humo.png, vista aérea). Es un hecho del mundo, igual
## para la simulación y el dibujo: una función pura del tiempo de simulación y de una semilla.
## - SmokeService (lo que tapa la vista) la usa con el reloj de simulación para correr sus nubes.
## - SmokeFluid (el dibujo) la usa con el mismo reloj (`now()`), así la pluma que se ve y la que tapa coinciden.
## El viento base (dirección y fuerza media) lo pone cada uno (SmokeService.drift, SmokeFluid.DEFAULT_WIND);
## aquí solo el giro y la fuerza relativa.

## Semilla del viento (las herramientas la cambian para ver curvas distintas).
static var seed: int = 1
## 0: viento fijo (pruebas que miden con el viento quieto); 1: el que cambia.
static var variation: float = 1.0
## Reloj de simulación de la batalla (lo registra SmokeService.setup). Sin él, los cuadros de física.
static var clock: SimulationClock

## Vaivén grande (grados y período en s), temblor más rápido encima y ráfagas de fuerza (fracción y período).
const SWING_DEG: float = 18.0
const SWING_PERIOD: float = 70.0
const FLUTTER_DEG: float = 7.0
const FLUTTER_PERIOD: float = 19.0
const GUST: float = 0.18
const GUST_PERIOD: float = 11.0

static var _phase_seed: int = -1
static var _phases := PackedFloat32Array([0.0, 0.0, 0.0])


## Segundos de simulación ahora.
static func now() -> float:
	if is_instance_valid(clock):
		return clock.tick / float(SimulationClock.TICKS_PER_SECOND)
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)


## Giro del viento respecto del base (rad, alrededor de la vertical) a los `seconds`.
static func yaw_at(seconds: float) -> float:
	_ensure_phases()
	var swing := sin(TAU * seconds / SWING_PERIOD + _phases[0]) * deg_to_rad(SWING_DEG)
	var flutter := sin(TAU * seconds / FLUTTER_PERIOD + _phases[1]) * deg_to_rad(FLUTTER_DEG)
	return (swing + flutter) * variation


## Fuerza relativa del viento (1: la media) a los `seconds`.
static func speed_at(seconds: float) -> float:
	_ensure_phases()
	return 1.0 + sin(TAU * seconds / GUST_PERIOD + _phases[2]) * GUST * variation


## El viento base `base` girado y escalado como sopla a los `seconds`.
static func apply(base: Vector3, seconds: float) -> Vector3:
	if variation == 0.0:
		return base
	return Basis(Vector3.UP, yaw_at(seconds)) * base * speed_at(seconds)


static func _ensure_phases() -> void:
	if _phase_seed == seed:
		return
	_phase_seed = seed
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in 3:
		_phases[i] = rng.randf_range(0.0, TAU)
