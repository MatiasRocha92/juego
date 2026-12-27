class_name SightEffects
extends RefCounted

## JUG-300 (D582, D583): lo que le pasa a la imagen y al que mira cuando el vehículo dispara o gira la torreta. Copiado de
## un video real de la mira de un BTR-4 de 30 mm: con cada tiro la pantalla se va a blanco un cuadro, cae a negro ~0,15 s,
## a veces salta para arriba o para abajo con una franja de nieve, vuelve lavada y recién en 1–2 s recupera el contraste;
## al girar rápido, las líneas se ondulan y la imagen se corre. Solo dibujo: el tiro sale igual adonde marca la retícula.
##
## No dibuja nada: `GunnerView` llama a `shot()` y a `step()` y reparte los valores. Medidas en px de la lámina (2688 × 1512).

const FLASH_SECONDS: float = 0.05
const DARK_FROM: float = 0.03
const DARK_HOLD: float = 0.08
const DARK_SECONDS: float = 0.2
const WASH_SECONDS: float = 0.8
const ROLL_SECONDS: float = 0.1
const ROLL_CHANCE: float = 0.4
## En ráfaga la imagen no llega a cerrarse del todo: entre tiro y tiro se ve el blanco.
const BURST_SECONDS: float = 0.6
const BURST_DEPTH: float = 0.72
const BURST_FLASH: float = 0.35
## Giro (rad/s) desde el que las líneas empiezan a ondularse y con el que lo hacen del todo.
const SLEW_FROM: float = 0.06
const SLEW_FULL: float = 0.6
const JITTER_PX: float = 6.0
const SMEAR_SECONDS: float = 0.014
const SMEAR_MAX: float = 0.012
## Cuerpo del artillero: se balancea despacio y se amortigua en un par de vaivenes.
const SWAY_HZ: float = 1.5
const SWAY_DAMPING: float = 0.5
const SWAY_GAIN: float = 210.0
const SWAY_MAX: float = 18.0
const SWAY_RECOIL: float = 14.0
const SWAY_ROLL: float = 0.00024
const RATE_SMOOTH: float = 0.05
## Vibración del tiro: seca, se apaga en un cuarto de segundo. Vale para todo vehículo con mira, según `sight_shock` del arma.
const SHAKE_HZ: float = 11.0
const SHAKE_DAMPING: float = 0.16
const SHAKE_PX: float = 13.0
const MAX_STEP: float = 1.0 / 240.0
const SPARKS_PER_SHOT: int = 13
const MAX_SPARKS: int = 80

## Lo que se muestra ahora (0–1 salvo donde dice).
var flash: float = 0.0
var dark: float = 0.0
var wash: float = 0.0
## Salto vertical de la imagen (fracción de su alto) y nieve en la costura.
var roll: float = 0.0
var snow: float = 0.0
## Ondulación de las líneas (px) y arrastre de la imagen (fracción de la pantalla).
var jitter: float = 0.0
var smear := Vector2.ZERO
## Dónde está el monitor respecto de los ojos (px) y cuánto se inclina (rad).
var offset := Vector2.ZERO
var tilt: float = 0.0
## Restos encendidos de la pólvora: [posición 0–1, velocidad, vida, vida total].
var sparks: Array[Array] = []
var _age: float = INF
var _shock: float = 0.0
var _depth: float = 0.0
var _bright: float = 0.0
var _roll_to: float = 0.0
var _tear: float = 0.0
var _rate := Vector2.ZERO
var _sway := Vector2.ZERO
var _sway_speed := Vector2.ZERO
var _shake := Vector2.ZERO
var _shake_speed := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _init(rng_seed: int = 7) -> void:
	_rng.seed = rng_seed


## Un disparo. `shock`: cuánto pega el arma (VehicleWeaponDefinition.sight_shock). `sensor`: cuánto le afecta a la cámara
## puesta (0: la imagen no falla y solo vibra).
func shot(shock: float, sensor: float) -> void:
	var burst := _age < BURST_SECONDS
	var hit := clampf(shock * sensor, 0.0, 1.0)
	_age = 0.0
	_shock = hit
	_depth = hit * (BURST_DEPTH if burst else 1.0)
	_bright = hit * (BURST_FLASH if burst else 1.0)
	wash = maxf(wash, hit)
	_tear = maxf(_tear, hit)
	_roll_to = 0.0
	if _rng.randf() < ROLL_CHANCE * hit * hit:
		_roll_to = _rng.randf_range(0.12, 0.45) * (1.0 if _rng.randf() < 0.5 else -1.0)
	_shake_speed += Vector2(_rng.randf_range(-0.7, 0.7), -1.0) * SHAKE_PX * shock * TAU * SHAKE_HZ * 1.25
	# El retroceso también empuja el cuerpo.
	_sway_speed += Vector2(_rng.randf_range(-0.4, 0.4), 1.0) * SWAY_RECOIL * shock
	for i in roundi(SPARKS_PER_SHOT * hit * hit):
		if sparks.size() >= MAX_SPARKS:
			sparks.pop_front()
		var life := _rng.randf_range(0.35, 1.0)
		sparks.append([Vector2(_rng.randf_range(0.2, 0.95), _rng.randf_range(0.35, 1.0)),
			Vector2(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.55, 0.05)), life, life])


## Avanza `delta`. `rate`: a cuánto gira la mira (rad/s, + a la derecha y + hacia arriba); `per_radian`: anchos de
## pantalla que se corre la imagen por cada radián, según el aumento.
func step(delta: float, rate: Vector2, per_radian: float) -> void:
	if delta <= 0.0:
		return
	_age += delta
	_sensor(delta)
	var before := _rate
	_rate = _rate.lerp(rate, 1.0 - exp(-delta / RATE_SMOOTH))
	# La torreta arranca y el cuerpo queda atrás; frena y el cuerpo sigue de largo.
	_sway_speed += Vector2(_rate.x - before.x, -(_rate.y - before.y) * 0.5) * SWAY_GAIN
	var left := minf(delta, 0.1)
	while left > 0.0:
		var h := minf(left, MAX_STEP)
		left -= h
		_sway_speed += (-_sway * pow(TAU * SWAY_HZ, 2.0) - _sway_speed * 2.0 * SWAY_DAMPING * TAU * SWAY_HZ) * h
		_sway = (_sway + _sway_speed * h).limit_length(SWAY_MAX)
		_shake_speed += (-_shake * pow(TAU * SHAKE_HZ, 2.0) - _shake_speed * 2.0 * SHAKE_DAMPING * TAU * SHAKE_HZ) * h
		_shake = (_shake + _shake_speed * h).limit_length(SHAKE_PX * 1.6)
	offset = _sway + _shake
	tilt = _sway.x * SWAY_ROLL
	var slew := smoothstep(SLEW_FROM, SLEW_FULL, _rate.length())
	_tear *= exp(-delta / 0.12)
	jitter = JITTER_PX * maxf(slew, _tear)
	smear = (Vector2(_rate.x, -_rate.y) * per_radian * SMEAR_SECONDS).limit_length(SMEAR_MAX)
	_move_sparks(delta)


func _sensor(delta: float) -> void:
	flash = _bright * (1.0 - smoothstep(0.0, FLASH_SECONDS, _age))
	dark = _depth * smoothstep(DARK_FROM * 0.6, DARK_FROM, _age) * (1.0 - smoothstep(DARK_HOLD, DARK_SECONDS, _age))
	if _age > DARK_HOLD:
		wash *= exp(-delta / WASH_SECONDS)
	var jumping := _roll_to != 0.0 and _age > DARK_FROM and _age < DARK_FROM + ROLL_SECONDS
	roll = _roll_to * (1.0 - smoothstep(ROLL_SECONDS * 0.4, ROLL_SECONDS, _age - DARK_FROM)) if jumping else 0.0
	snow = _shock if jumping else 0.0


func _move_sparks(delta: float) -> void:
	for spark in sparks:
		spark[2] -= delta
		spark[1] += Vector2(0.0, 0.35) * delta
		spark[0] += spark[1] * delta
	sparks = sparks.filter(func(spark: Array) -> bool: return spark[2] > 0.0)
