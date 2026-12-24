class_name LabCover
extends Lab

## Laboratorio de M3: arena de 64 × 104 m (z de −40 a 64). Cuatro soldados del Bando A
## aparecen al descubierto, 6 m por delante de una línea de coberturas que les queda a la
## espalda. Tres del Bando B aparecen a 66 m, fuera de la vista, y al empezar el
## laboratorio les ordena ocupar puestos de su propia línea de coberturas (mientras andan
## por orden no disparan). Llegan por detrás de sus paredes, que los tapan en los últimos
## metros, cuando A ya los ve: A tiene tiempo de cubrirse. Al llegar, B sigue con la misma
## IA que A (cambiar de puesto, asomarse, disparar): el tiroteo es de cobertura contra
## cobertura, a unos 54 m.
## La línea de A (z = −16) tiene:
## - dos paredes bajas (1,3 m) que tapan cadera y pecho pero dejan disparar por encima;
## - una pared alta en el centro, que tapa todo y no deja disparar;
## - un pilar al sureste, orientado para cubrir de amenazas que lleguen por el flanco este.
## La de B (z = 36) es la misma girada 180° alrededor del centro de la arena (0, 10): el
## pilar le queda al noroeste. Sus puntos están en `World/NorthCoverPoints`, que se ordena
## después de `World/CoverPoints`: los de A siguen siendo CV-01 a CV-10 y los de B,
## CV-11 a CV-20. F6 apaga o enciende la IA de cobertura de los dos bandos: es la
## variante «sin cobertura» comparable.

const HOSTILE_FACTION_ID: String = "B"
const LAB_ISSUER_ID: String = "lab"
const PLAYER_POSITIONS: Array[Vector3] = [
	Vector3(-6, 0, -10), Vector3(-2, 0, -10), Vector3(2, 0, -10), Vector3(6, 0, -10),
]
const HOSTILE_POSITIONS: Array[Vector3] = [
	Vector3(-10, 0, 56), Vector3(0, 0, 56), Vector3(10, 0, 56),
]
## Línea al descubierto a 40 m de A. Las pruebas y herramientas colocan ahí a B para medir
## a A contra un enemigo sin cobertura, o para un duelo en igualdad: es la simétrica
## (giro de 180° alrededor de (0, 10)) de donde aparecen A-SOL-01 a A-SOL-03, y cada
## B-SOL-0N queda frente a A-SOL-0N. Con A-SOL-04 fuera, el terreno es el mismo para los dos.
const HOSTILE_LINE: Array[Vector3] = [
	Vector3(6, 0, 30), Vector3(2, 0, 30), Vector3(-2, 0, 30),
]
## Puesto que el laboratorio ordena ocupar a cada soldado de B al empezar: tras las paredes
## bajas, desde donde ve a A por encima. Tras la pared alta no vería a nadie, y un soldado
## sin amenazas recordadas no decide nada (ni asomarse).
const HOSTILE_POSTS: Array[Vector3] = [
	Vector3(-10, 0, 36.9), Vector3(-6, 0, 36.9), Vector3(8, 0, 36.9),
]


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for spawn_position in PLAYER_POSITIONS:
		plan.append({"faction_id": FACTION_ID, "position": spawn_position, "facing": Vector3.BACK})
	for spawn_position in HOSTILE_POSITIONS:
		plan.append({"faction_id": HOSTILE_FACTION_ID, "position": spawn_position, "facing": Vector3.FORWARD})
	return plan


## Cada soldado de B recibe su TAKE_COVER: reserva su puesto antes de salir, y al llegar
## ese puesto es su ancla.
func _start_battle() -> void:
	for i in hostile_units.size():
		var post := cover_at(HOSTILE_POSTS[i])
		var actor_ids: Array[String] = [hostile_units[i].entity_id]
		dispatcher.submit(dispatcher.create_command(Command.Kind.TAKE_COVER, LAB_ISSUER_ID, HOSTILE_FACTION_ID,
			actor_ids, post.position, post.candidate_id))


## El candidato cuyo punto está en `position` (a menos de 0,1 m), o null.
func cover_at(position: Vector3) -> CoverCandidate:
	for candidate in cover.candidates():
		if GroundMath.flat_distance(candidate.position, position) < 0.1:
			return candidate
	return null


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_F6:
		autonomous_cover.enabled = not autonomous_cover.enabled
		hud.add_log("IA de cobertura %s" % ("activada" if autonomous_cover.enabled else "desactivada"))
		get_viewport().set_input_as_handled()
		return
	super(event)


func _ready_text() -> String:
	return "Laboratorio de cobertura listo: %d soldados del Bando %s; %d del Bando %s van a sus coberturas del norte. %d coberturas. F6: IA de cobertura." % [
		player_units.size(), FACTION_ID, hostile_units.size(), HOSTILE_FACTION_ID, cover.candidates().size()]
