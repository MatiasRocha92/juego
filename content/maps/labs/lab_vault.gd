class_name LabVault
extends LabField

## Laboratorio de obstáculos (JUG-065, D249): campo de 40 × 50 m con obstáculos bajos que se
## saltan (VaultVolume) y dos que no, para comparar. Los azules aparecen al sur (z = −6) y el
## jugador los manda al otro lado con un clic. Tiene las herramientas del campo de pruebas
## (añadir soldados y cambiar de bando).
## - En la línea z = 0: sacos terreros (0,7 m), un muro bajo (0,9 m) y un tronco (0,5 m).
## - En la línea z = 8: una pared alta (2,2 m, se rodea), una valla (1,1 m) y un bloque bajo pero
##   grueso (1,6 m de fondo, se rodea).

const VAULT_ARENA_SIZE: Vector2 = Vector2(40, 50)
const OBSTACLE_COLOR: Color = Color(0.6, 0.55, 0.45)
const LOG_COLOR: Color = Color(0.42, 0.3, 0.2)
## [nombre, centro en el suelo, tamaño (largo en x, alto, fondo en z), color].
const LAYOUT: Array = [
	["Sandbags", Vector3(-11, 0, 0), Vector3(6, 0.7, 0.6), OBSTACLE_COLOR],
	["LowWall", Vector3(0, 0, 0), Vector3(8, 0.9, 0.3), Color(0.62, 0.58, 0.5)],
	["Log", Vector3(11, 0, 0), Vector3(6, 0.5, 0.5), LOG_COLOR],
	["HighWall", Vector3(-11, 0, 8), Vector3(6, 2.2, 0.3), HIGH_COLOR],
	["Fence", Vector3(0, 0, 8), Vector3(8, 1.1, 0.15), Color(0.5, 0.47, 0.42)],
	["ThickBlock", Vector3(11, 0, 8), Vector3(6, 0.9, 1.6), OBSTACLE_COLOR],
]
const SPAWNS: Array[Vector3] = [Vector3(-1.5, 0, -6), Vector3(-0.5, 0, -6.5), Vector3(0.5, 0, -6), Vector3(1.5, 0, -6.5)]


func _build_world() -> void:
	battle_seed = randi()
	_add_box("Ground", Vector3(0, -0.1, 0), Vector3(VAULT_ARENA_SIZE.x, 0.2, VAULT_ARENA_SIZE.y), 0.0, GROUND_COLOR, false)
	for entry: Array in LAYOUT:
		var size: Vector3 = entry[2]
		_add_box(entry[0], (entry[1] as Vector3) + Vector3.UP * size.y * 0.5, size, 0.0, entry[3], true)


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for spawn in SPAWNS:
		plan.append({"faction_id": FACTION_ID, "position": spawn, "facing": Vector3.BACK})
	return plan


## El obstáculo `obstacle_name` del trazado (su StaticBody3D), o null.
func obstacle(obstacle_name: String) -> StaticBody3D:
	return navigation_region.get_node_or_null(obstacle_name) as StaticBody3D


func map_rect() -> Rect2:
	return Rect2(-VAULT_ARENA_SIZE * 0.5, VAULT_ARENA_SIZE)


func _ready_text() -> String:
	return "Laboratorio de obstáculos listo: %d azules. Mándalos al otro lado: saltan los sacos (0,7 m), el muro bajo (0,9 m), el tronco (0,5 m) y la valla (1,1 m); la pared alta y el bloque grueso se rodean. 1 / 2: añadir azul / rojo · Tab: cambiar de bando." % player_units.size()
