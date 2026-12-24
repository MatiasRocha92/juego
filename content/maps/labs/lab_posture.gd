class_name LabPosture
extends LabField

## Laboratorio de posturas (RTS-006): campo pequeño de 40 × 60 m. Dos azules a cubierto, uno
## tras una pared de media altura (1,3 m) y otro tras una baja (1,0 m), una pared alta (2,5 m) libre entre ellas y un rojo al
## descubierto a 30 m. Tiene las herramientas del campo de pruebas (añadir soldados y
## cambiar de bando). Las pruebas apagan la IA y piden las posturas a mano.

const POSTURE_ARENA_SIZE: Vector2 = Vector2(40, 60)
const WALL_Z: float = -10.0
const WALL_DEPTH: float = 0.6
const MID_WALL_X: float = -6.0
const LOW_WALL_X: float = 6.0
## Pared alta (2,5 m) entre las dos: desde ella solo se ve asomándose (D091).
const HIGH_WALL_X: float = 0.0
## Detrás de cada pared, a la distancia de un puesto (CoverVolume.standoff) de su cara.
const POST_Z: float = WALL_Z - WALL_DEPTH * 0.5 - CoverVolume.DEFAULT_STANDOFF
const HOSTILE_POSITION: Vector3 = Vector3(0, 0, 20)


func _build_world() -> void:
	_add_box("Ground", Vector3(0, -0.1, 0), Vector3(POSTURE_ARENA_SIZE.x, 0.2, POSTURE_ARENA_SIZE.y), 0.0, GROUND_COLOR, false)
	_add_box("MidWall", Vector3(MID_WALL_X, MID_HEIGHT * 0.5, WALL_Z), Vector3(4, MID_HEIGHT, WALL_DEPTH), 0.0,
		MID_COLOR, true)
	_add_box("LowWall", Vector3(LOW_WALL_X, LOW_HEIGHT * 0.5, WALL_Z), Vector3(4, LOW_HEIGHT, WALL_DEPTH), 0.0,
		LOW_COLOR, true)
	_add_box("HighWall", Vector3(HIGH_WALL_X, HIGH_HEIGHT * 0.5, WALL_Z), Vector3(4, HIGH_HEIGHT, WALL_DEPTH), 0.0,
		HIGH_COLOR, true)


func _spawn_plan() -> Array[Dictionary]:
	return [
		{"faction_id": FACTION_ID, "position": Vector3(MID_WALL_X, 0, POST_Z), "facing": Vector3.BACK},
		{"faction_id": FACTION_ID, "position": Vector3(LOW_WALL_X, 0, POST_Z), "facing": Vector3.BACK},
		{"faction_id": HOSTILE_FACTION_ID, "position": HOSTILE_POSITION, "facing": Vector3.FORWARD},
	]


func _ready_text() -> String:
	return "Laboratorio de posturas listo: A-SOL-01 tras una pared de 1,3 m, A-SOL-02 tras una de 1,0 m y B-SOL-01 a 30 m; la pared alta del centro (2,5 m) está libre. 1 / 2: añadir azul / rojo · Tab: cambiar de bando."
