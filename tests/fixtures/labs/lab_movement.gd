class_name LabMovement
extends Lab

## Laboratorio de M1: arena de 64 × 64 m, una pared con un único paso lateral, dos cajas,
## un corral cerrado (zona transitable pero inalcanzable) y ocho soldados del Bando A.

const SPAWN_POSITIONS: Array[Vector3] = [
	Vector3(-6, 0, -24), Vector3(-2, 0, -24), Vector3(2, 0, -24), Vector3(6, 0, -24),
	Vector3(-6, 0, -21), Vector3(-2, 0, -21), Vector3(2, 0, -21), Vector3(6, 0, -21),
]


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for spawn_position in SPAWN_POSITIONS:
		plan.append({"faction_id": FACTION_ID, "position": spawn_position})
	return plan
