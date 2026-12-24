class_name Concussion
extends RefCounted

## JUG-066 (D250, M4-H): conmoción por la onda de una explosión. Es un eje propio: se combina con
## la salud, la acción, la supresión y la ubicación; no los sustituye. Lo decide ExplosionService
## (`Soldier.knock_down` / `Soldier.stagger`) y solo lo avanza Soldier en cada paso físico.
## JUG-067 (D251, pedido del usuario): el derribado se queda cuerpo a tierra.
## - En el suelo (KNOCKED): la onda lo empuja `push` en PUSH_SECONDS sin atravesar nada
##   (`move_and_slide`) y queda quieto, conmocionado, hasta KNOCKED_SECONDS (la caída y 1 s).
## - Reincorporándose (TO_PRONE, TO_PRONE_SECONDS): Soldier lo pone donde quedó el cuerpo y la
##   presentación lo lleva a la pose cuerpo a tierra (dándose la vuelta si cayó boca arriba).
## - Sin fusil (UNARMED): soltó el fusil; espera tumbado hasta poder recogerlo: sin supresión o
##   con orden de moverse (`step(..., can_pick_up)`).
## - Recogiéndolo (PICKUP, PICKUP_SECONDS), tumbado.
## En esas cuatro fases cuenta como recuperándose: no dispara y la orden espera (`holds`). La
## postura es tendida «a propósito» (Posture.knocked_prone): no se levanta sin orden de moverse.
## - Aturdido (STAGGERING) hasta `end_tick`: sin caer, desde la onda; derribado, desde que puede
##   volver a disparar. Dispara con AIM_FACTOR de dispersión, anda a SPEED_FACTOR y se tambalea
##   de pie (la presentación lo lee).
## Los plazos se miden con el reloj de simulación. Abatido, se cancela (`cancel`).

enum Phase { NONE, KNOCKED, TO_PRONE, UNARMED, PICKUP, STAGGERING }
## Lo que pasa en un paso (Soldier lo atiende).
enum Event { NONE, TO_PRONE, PICKUP, DONE }

## La onda lo desplaza en este tiempo (s), frenando.
const PUSH_SECONDS: float = 0.3
## En el suelo antes de reincorporarse: la caída (hasta ~1 s) y 1 s quieto (pedido del usuario).
const KNOCKED_SECONDS: float = 2.0
## Pasar a cuerpo a tierra: lo que dura `knock_roll` (34 cuadros a 24 por segundo).
const TO_PRONE_SECONDS: float = 34.0 / 24.0
## Recoger el fusil tumbado: `prone_pickup` (30 cuadros).
const PICKUP_SECONDS: float = 30.0 / 24.0
## Aturdido: dispersión del tiro y velocidad, relativas.
const AIM_FACTOR: float = 2.5
const SPEED_FACTOR: float = 0.5

var phase: Phase = Phase.NONE
## Fin de la conmoción (tick); -1 sin conmoción.
var end_tick: int = -1
## Soltó el fusil al caer (lo decide ExplosionService) y todavía no lo recogió.
var dropped_weapon: bool = false
## Desplazamiento total de la onda (m, en el plano).
var push: Vector3 = Vector3.ZERO
## Explosiones que lo derribaron o aturdieron y fusiles recogidos tumbado (pruebas y registro).
var knockdowns: int = 0
var staggers: int = 0
var pickups: int = 0
var _phase_end_tick: int = -1
var _pushed: float = 0.0
## Derribado: lo que sigue aturdido una vez puede disparar (ticks).
var _after_ticks: int = 0


func is_active() -> bool:
	return phase != Phase.NONE


## En el suelo por la onda, todavía sin reincorporarse.
func is_knocked() -> bool:
	return phase == Phase.KNOCKED


## Derribado y todavía sin poder disparar ni seguir órdenes (cuenta como recuperándose).
func holds() -> bool:
	return phase in [Phase.KNOCKED, Phase.TO_PRONE, Phase.UNARMED, Phase.PICKUP]


func is_staggering() -> bool:
	return phase == Phase.STAGGERING


func aim_factor() -> float:
	return AIM_FACTOR if is_active() else 1.0


func speed_factor() -> float:
	return SPEED_FACTOR if is_active() else 1.0


## Lo derriba: empujado `displacement` (m, en el plano); aturdido `seconds` desde que puede volver
## a disparar.
func knock_down(tick: int, displacement: Vector3, seconds: float, drops_weapon: bool) -> void:
	phase = Phase.KNOCKED
	knockdowns += 1
	push = GroundMath.flat(displacement)
	_pushed = 0.0
	dropped_weapon = dropped_weapon or drops_weapon
	_phase_end_tick = tick + _ticks(KNOCKED_SECONDS)
	_after_ticks = maxi(_after_ticks, _ticks(seconds))
	end_tick = maxi(end_tick, _phase_end_tick)


## Lo aturde sin tirarlo `seconds` desde ahora. Un derribo en curso no se acorta.
func stagger(tick: int, seconds: float) -> void:
	staggers += 1
	end_tick = maxi(end_tick, tick + _ticks(seconds))
	if phase == Phase.NONE:
		phase = Phase.STAGGERING


func cancel() -> void:
	phase = Phase.NONE
	end_tick = -1
	push = Vector3.ZERO
	_pushed = 0.0
	_after_ticks = 0


## Un paso. `can_pick_up`: sin fusil, si ya puede recogerlo (sin supresión o con orden de moverse).
func step(body: CharacterBody3D, tick: int, delta: float, can_pick_up: bool) -> Event:
	match phase:
		Phase.KNOCKED:
			_push_step(body, delta)
			if tick >= _phase_end_tick:
				phase = Phase.TO_PRONE
				_phase_end_tick = tick + _ticks(TO_PRONE_SECONDS)
				return Event.TO_PRONE
		Phase.TO_PRONE:
			if tick >= _phase_end_tick:
				if not dropped_weapon:
					return _armed(tick)
				phase = Phase.UNARMED
		Phase.UNARMED:
			if can_pick_up:
				phase = Phase.PICKUP
				_phase_end_tick = tick + _ticks(PICKUP_SECONDS)
				return Event.PICKUP
		Phase.PICKUP:
			if tick >= _phase_end_tick:
				dropped_weapon = false
				pickups += 1
				return _armed(tick)
		Phase.STAGGERING:
			if tick >= end_tick:
				phase = Phase.NONE
				end_tick = -1
	return Event.NONE


## Ya puede disparar: aturdido lo que le quede.
func _armed(tick: int) -> Event:
	end_tick = maxi(end_tick, tick + _after_ticks)
	_after_ticks = 0
	phase = Phase.STAGGERING if tick < end_tick else Phase.NONE
	return Event.DONE


## Desplazamiento de la onda: de golpe y frenando (más al principio), sin atravesar nada.
func _push_step(body: CharacterBody3D, delta: float) -> void:
	var total := push.length()
	if total <= 0.0 or _pushed >= total:
		return
	# Velocidad que decae linealmente a cero en PUSH_SECONDS (v0 = 2·d/T), con un mínimo para que
	# el final no se alargue.
	var speed := 2.0 * total / PUSH_SECONDS * (1.0 - _pushed / total)
	var step_length := minf(maxf(speed * delta, total * delta / PUSH_SECONDS * 0.2), total - _pushed)
	var before := body.global_position
	body.velocity = push / total * step_length / delta
	body.move_and_slide()
	body.velocity = Vector3.ZERO
	var moved := GroundMath.flat(body.global_position - before).length()
	# Contra una pared no avanza: lo que falta se pierde (no la atraviesa ni insiste).
	_pushed += step_length if moved >= step_length * 0.5 else total


static func _ticks(seconds: float) -> int:
	return ceili(seconds * SimulationClock.TICKS_PER_SECOND)
