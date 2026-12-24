class_name SimulationClock
extends Node

## Reloj de simulación de una batalla, en ticks de física (60 por segundo).
## En M1 solo numera los comandos; la pausa táctica lo detendrá más adelante.

const TICKS_PER_SECOND: int = 60

var tick: int = 0


func _physics_process(_delta: float) -> void:
	tick += 1
