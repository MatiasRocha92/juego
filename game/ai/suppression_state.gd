class_name SuppressionState
extends RefCounted

## Supresión de un soldado (doc 03 §4): presión de los disparos que le pasan cerca, aunque
## no lo hieran. Es un eje propio, independiente de la salud, la orden y la ubicación.
## Solo lo escribe SuppressionService; el resto lo lee.

enum Level { NONE, SUPPRESSED, PINNED }

const LEVEL_TEXT: Dictionary = {
	Level.NONE: "sin supresión",
	Level.SUPPRESSED: "suprimido",
	Level.PINNED: "inmovilizado",
}

## En [0, 1].
var value: float = 0.0
## Cambia con umbrales de entrada y salida distintos (ver SuppressionService).
var level: Level = Level.NONE
## Tick del último disparo que lo suprimió (el decaimiento espera un poco tras él).
var last_pressure_tick: int = -1


func is_pinned() -> bool:
	return level == Level.PINNED


func is_suppressed() -> bool:
	return level != Level.NONE


func describe() -> String:
	return "supresión %d %% (%s)" % [roundi(value * 100.0), LEVEL_TEXT[level]]
