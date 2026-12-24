class_name LabCombat
extends Lab

## Laboratorio de M2: arena de 64 × 64 m con una pared central de 16 m y una caja.
## Cuatro soldados del Bando A al sur y cuatro del Bando B al norte, colocados para cubrir
## los casos de prueba:
## - B-SOL-01 y B-SOL-03, a la vista de A-SOL-01…03.
## - B-SOL-02, justo detrás de la pared respecto de A-SOL-01…03.
## - B-SOL-04, en la esquina noreste, fuera del alcance de A-SOL-04 (esquina suroeste).
## Los dos bandos empiezan mirándose (A hacia +Z, B hacia −Z) y disparan a discreción a lo
## que ven.

const HOSTILE_FACTION_ID: String = "B"
const PLAYER_POSITIONS: Array[Vector3] = [
	Vector3(0, 0, -8), Vector3(-4, 0, -12), Vector3(4, 0, -12), Vector3(-28, 0, -28),
]
const HOSTILE_POSITIONS: Array[Vector3] = [
	Vector3(-20, 0, 10), Vector3(0, 0, 8), Vector3(20, 0, 10), Vector3(28, 0, 28),
]


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for spawn_position in PLAYER_POSITIONS:
		plan.append({"faction_id": FACTION_ID, "position": spawn_position, "facing": Vector3.BACK})
	for spawn_position in HOSTILE_POSITIONS:
		plan.append({"faction_id": HOSTILE_FACTION_ID, "position": spawn_position, "facing": Vector3.FORWARD})
	return plan


func _ready_text() -> String:
	return "Laboratorio de combate listo: %d soldados del Bando %s contra %d del Bando %s." % [
		player_units.size(), FACTION_ID, hostile_units.size(), HOSTILE_FACTION_ID]
