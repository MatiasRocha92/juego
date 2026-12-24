class_name LabBounds
extends Lab

## Laboratorio del avance por saltos (RTS-004, etapa 2): arena de 64 × 88 m (z de −40 a
## 48) con filas de paredes bajas (1,3 m) escalonadas entre los dos bandos, cada 14 m. Cada
## fila tiene dos paredes desplazadas a izquierda y derecha respecto a la anterior, con tres
## puestos por pared en su cara sur (protegen de quien está al norte):
## - salida de A (z = −30): paredes en x = −6 y 6; los cuatro de A aparecen en sus puestos;
## - fila 1 (z = −16): x = −9 y 5;  fila 2 (z = −2): x = −5 y 9;  fila 3 (z = 12): x = −9 y 5;
## - línea de B (z = 30): paredes en x = −6 y 6, con los puestos en la cara norte. Los tres
##   de B aparecen a 14 m por detrás y, al empezar, el laboratorio les ordena ocupar tres.
## Desde la salida, B queda a 62 m: fuera de la vista (60 m). El objetivo de las pruebas es
## la fila 3, a 20 m de B; desde la fila 2 ya no hay ningún puesto de B a menos de 12 m del
## objetivo, así que la línea del objetivo es solo la fila 3.

const HOSTILE_FACTION_ID: String = "B"
const LAB_ISSUER_ID: String = "lab"
const PLAYER_POSITIONS: Array[Vector3] = [
	Vector3(-8, 0, -30.9), Vector3(-4, 0, -30.9), Vector3(4, 0, -30.9), Vector3(8, 0, -30.9),
]
const HOSTILE_POSITIONS: Array[Vector3] = [
	Vector3(-8, 0, 44), Vector3(0, 0, 44), Vector3(8, 0, 44),
]
const HOSTILE_POSTS: Array[Vector3] = [
	Vector3(-6, 0, 30.9), Vector3(4, 0, 30.9), Vector3(8, 0, 30.9),
]
## Destino de las pruebas: delante de la fila 3.
const OBJECTIVE: Vector3 = Vector3(-2, 0, 10)
## z de los puestos de cada fila de A, de la salida a la fila 3.
const ROW_Z: Array[float] = [-30.9, -16.9, -2.9, 11.1]


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for spawn_position in PLAYER_POSITIONS:
		plan.append({"faction_id": FACTION_ID, "position": spawn_position, "facing": Vector3.BACK})
	for spawn_position in HOSTILE_POSITIONS:
		plan.append({"faction_id": HOSTILE_FACTION_ID, "position": spawn_position, "facing": Vector3.FORWARD})
	return plan


## A reserva el puesto en el que aparece (ya está en él); B va a los suyos.
func _start_battle() -> void:
	for unit in player_units:
		_take_post(unit, cover_at(unit.global_position))
	for i in hostile_units.size():
		_take_post(hostile_units[i], cover_at(HOSTILE_POSTS[i]))


func _take_post(unit: Soldier, post: CoverCandidate) -> void:
	var actor_ids: Array[String] = [unit.entity_id]
	dispatcher.submit(dispatcher.create_command(Command.Kind.TAKE_COVER, LAB_ISSUER_ID, unit.faction_id,
		actor_ids, post.position, post.candidate_id))


## El candidato cuyo punto está en `position` (a menos de 0,1 m), o null.
func cover_at(position: Vector3) -> CoverCandidate:
	for candidate in cover.candidates():
		if GroundMath.flat_distance(candidate.position, position) < 0.1:
			return candidate
	return null


## Fila (0 = salida, 3 = fila 3) del puesto en `position`, o −1 si no es un puesto de A.
static func row_of(position: Vector3) -> int:
	for row in ROW_Z.size():
		if absf(position.z - ROW_Z[row]) < 1.0:
			return row
	return -1


func _ready_text() -> String:
	return "Laboratorio de avance por saltos listo: %d soldados del Bando %s en la salida; %d del Bando %s van a su línea, a 62 m. %d coberturas. Ctrl + Alt + clic derecho: avanzar por saltos." % [
		player_units.size(), FACTION_ID, hostile_units.size(), HOSTILE_FACTION_ID, cover.candidates().size()]
