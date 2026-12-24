class_name LabProcedural
extends LabTwoStorey

## JUG-074 (D262): laboratorio de la casa generada por semilla (HouseGenerator). Cada semilla da
## otra casa: tamaño, plantas (1 a 3), pasillo, habitaciones, puertas, ventanas, escalera,
## muebles y giro. Sirve para comprobar que la IA de interiores no depende de una casa fija.
## - N: otra casa (semilla al azar). F5: la misma casa otra vez.
## - Vista por plantas como en la casa de dos plantas (panel «Ver planta», Re Pág / Av Pág / Fin).
## Los azules empiezan fuera, delante de la puerta de entrada.
## - G (JUG-077): dos rojos más entran y todos los rojos de la casa la defienden («Defender la
##   casa»: se reparten por las habitaciones y cubren por dónde entraría el enemigo).

## Semilla de la próxima casa (−1: al azar). Las pruebas la fijan antes de abrir el laboratorio;
## al generar se queda con la usada (F5 repite la casa).
static var house_seed: int = -1
const MAX_RANDOM_SEED: int = 99999
## Los azules, a esta distancia delante de la puerta de entrada (m).
const SPAWN_DISTANCE: float = 6.0
const SPAWN_SPREAD: float = 0.9
## JUG-077: rojos que añade cada G, y dónde aparecen: dentro, a esto de la puerta de entrada (m).
const DEFENDERS_PER_KEY: int = 2
const DEFENDER_SPAWN_INSIDE: float = 1.2
const DEFENDER_SPACING: float = 1.2
## F6-8 (D279): reserva del mando rojo y punto de repliegue, detrás de la casa (m desde su fondo).
const RESERVE_DISTANCE: float = 4.0
const FALLBACK_DISTANCE: float = 25.0
## JUG-083 (D270): claves de las paredes de fachada (HouseGenerator); las demás son tabiques finos.
const EXTERIOR_WALLS: Array[String] = HouseBuilder.EXTERIOR_WALLS

var layout: HouseGenerator.HouseLayout


func _build_world() -> void:
	_add_box("Ground", Vector3(0, -0.1, 0), Vector3(HOUSE_ARENA_SIZE.x, 0.2, HOUSE_ARENA_SIZE.y), 0.0, GROUND_COLOR, false)
	var used_seed := house_seed if house_seed >= 0 else randi_range(0, MAX_RANDOM_SEED)
	layout = HouseGenerator.generate(used_seed)
	house_seed = used_seed
	# WB-3 (D285): la construcción es de HouseBuilder (también la usa el creador de mapas).
	var builder := HouseBuilder.new()
	builder.layout = layout
	builder.region = navigation_region
	building = builder.build($World, "BLD-PROC-%d" % used_seed,
		Transform3D(Basis(Vector3.UP, deg_to_rad(layout.yaw_degrees)), HOUSE_CENTER))
	building.name = "House"
	dispatcher.buildings.append(building)
	var problems := building.validate()
	if not problems.is_empty():
		push_error("Casa generada inválida (%s): %s" % [layout.describe(), problems])
	_add_floor_panel()


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var front := layout.front_door
	var facing := building.global_basis * Vector3.BACK
	for offset in [-SPAWN_SPREAD, SPAWN_SPREAD]:
		plan.append({"faction_id": FACTION_ID, "position": building.to_global(front + Vector3(offset, 0, -SPAWN_DISTANCE)),
			"facing": facing})
	return plan


func _start_battle() -> void:
	super._start_battle()
	# Desde fuera de la puerta de entrada, mirando a la casa.
	tactical_camera.rotation.y = PI + deg_to_rad(layout.yaw_degrees)
	tactical_camera.center_on(building.to_global(layout.front_door + Vector3(0, 0, 2.0)))
	hud.add_log("[EDIF] casa generada, %s" % layout.describe())


## Punto (global) delante de la puerta de entrada, a `distance` m (para las pruebas y los azules
## que se añaden).
func outside_front(distance: float, lateral: float = 0.0) -> Vector3:
	return building.to_global(layout.front_door + Vector3(lateral, 0, -distance))


## JUG-077 (F6-7): `count` rojos más aparecen dentro, junto a la puerta de entrada, y todos los
## rojos capaces que hay en la casa la defienden (OCCUPY_COVER_LINE con DEFEND_PARAMETER). Devuelve
## {added: [Soldier], result: CommandResult o null}.
func add_defenders(count: int = DEFENDERS_PER_KEY) -> Dictionary:
	var added: Array[Soldier] = []
	var facing := building.global_basis * Vector3.BACK
	for i in count:
		# De dos en dos, en filas hacia dentro (juntos en el hueco se atascaban al salir).
		var lateral := (float(i % 2) - 0.5) * DEFENDER_SPACING
		var unit := spawn_soldier(LabField.HOSTILE_FACTION_ID, building.to_global(layout.front_door
			+ Vector3(lateral, 0, DEFENDER_SPAWN_INSIDE + floori(i / 2.0) * DEFENDER_SPACING)), facing)
		if unit != null:
			added.append(unit)
	var ids: Array[String] = []
	for unit in registry.soldiers():
		if unit.faction_id == LabField.HOSTILE_FACTION_ID and unit.is_capable() and building.contains(unit.global_position):
			ids.append(unit.entity_id)
	var result: CommandResult = null
	if not ids.is_empty():
		var command := dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, CommandInput.ISSUER_ID,
			LabField.HOSTILE_FACTION_ID, ids, CommandInput.entry_target(building, building.global_position))
		command.parameters = {Command.DEFEND_PARAMETER: true}
		result = dispatcher.submit(command)
	return {"added": added, "result": result}


## F6-8 (D279): el mando rojo defiende la casa: `inside` rojos aparecen dentro y `outside` detrás de la
## casa (la reserva); EnemyCommander los reparte, mira la presión y decide reforzar, contraatacar o
## replegarse a FALLBACK_DISTANCE m detrás de la casa.
func start_red_command(inside: int = 4, outside: int = 2) -> Array[Soldier]:
	var units: Array[Soldier] = []
	units.append_array(add_defenders(inside)["added"])
	var facing := building.global_basis * Vector3.BACK
	for i in outside:
		var unit := spawn_soldier(LabField.HOSTILE_FACTION_ID, behind_house(RESERVE_DISTANCE, (float(i % 2) - 0.5) * DEFENDER_SPACING
			+ floori(i / 2.0) * DEFENDER_SPACING), facing)
		if unit != null:
			units.append(unit)
	enemy_command.defend_building(building, units, behind_house(FALLBACK_DISTANCE))
	return units


## Punto (global) detrás de la casa (lado opuesto a la puerta de entrada), a `distance` m de su fondo.
func behind_house(distance: float, lateral: float = 0.0) -> Vector3:
	var back := -INF
	for room_id in building.room_ids():
		back = maxf(back, building.room(room_id).bounds.end.z)
	var local := Vector3(layout.front_door.x + lateral, 0.0, back + distance)
	return NavigationServer3D.map_get_closest_point(navigation_region.get_navigation_map(), building.to_global(local))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and (event as InputEventKey).keycode == KEY_G:
		add_defenders()
		return
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and (event as InputEventKey).keycode == KEY_M:
		start_red_command()
		return
	if event.is_pressed() and not event.is_echo() and event is InputEventKey \
			and (event as InputEventKey).keycode == KEY_N:
		house_seed = -1
		get_tree().reload_current_scene()
		return
	super._unhandled_key_input(event)


func _ready_text() -> String:
	return "Casa generada (JUG-074): cada semilla, otra casa (plantas, pasillo, habitaciones, puertas, ventanas, escalera y giro). N: otra casa · F5: la misma. Vista por plantas: botones «Ver planta» o Re Pág / Av Pág · Fin: automática. 1 / 2: añadir azul / rojo · G: dos rojos defienden la casa · M: el mando rojo defiende la casa con reserva · Tab: cambiar de bando."
