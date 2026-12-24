extends TestSuite

## JUG-038 (D221): el clic derecho junto a una cobertura agrupa a cubierto sin tomar posiciones;
## Ctrl + clic derecho las toma (OCCUPY_COVER_LINE). Dentro de una casa, el clic agrupa
## apartados de la vista de los huecos y puertas tumbadas.
## - GA-01: clic derecho tras la pared de media altura del laboratorio de posturas: van detrás,
##   juntos (≥ 0,75 m), sin reservar puesto y de pie, sin moverse después.
## - GA-02: Ctrl + clic derecho en el mismo sitio: cada uno reserva su puesto.
## - GA-03: con un enemigo conocido al norte, un clic por el lado norte de la pared los agrupa
##   en el lado sur (el que los tapa).
## - GA-04: dentro de la casa, los sitios no se ven por ningún hueco; los de la formación de
##   siempre, sí; con clic derecho van a ellos.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
## Detrás (al sur) y delante (al norte) de la pared de media altura (x = −6, z = −10).
const BEHIND_WALL: Vector3 = Vector3(LabPosture.MID_WALL_X, 0, LabPosture.WALL_Z - 1.2)
const FRONT_OF_WALL: Vector3 = Vector3(LabPosture.MID_WALL_X, 0, LabPosture.WALL_Z + 1.2)
## Dentro de la habitación oeste de la casa, cerca de la entrada delantera (hueco).
const WEST_ROOM: Vector3 = Vector3(-2.5, 0, -1.5)

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_gather_behind_wall()
	await _check_take_positions()
	await _h.close_lab()
	await _open()
	await _check_gather_away_from_threat()
	await _h.close_lab()
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	await _open()
	await _check_gather_inside()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	# JUG-040: aquí se prueba otra mecánica; entrar despejando, en test_clearing.
	if _lab is LabHouse:
		(_lab as LabHouse).clearing.enabled = false
	_h.overview_camera()


## Dos azules nuevos en campo abierto, seleccionados.
func _pair(at: Vector3) -> Array[Soldier]:
	var pair: Array[Soldier] = [_lab.spawn_soldier(Lab.FACTION_ID, at, Vector3.BACK),
		_lab.spawn_soldier(Lab.FACTION_ID, at + Vector3(1.5, 0, 0), Vector3.BACK)]
	await _h.wait_physics(20)
	_lab.selection.clear_selection()
	for unit in pair:
		_lab.selection.select_at(_h.screen_of(unit.global_position + Vector3.UP), true)
	return pair


func _right_click(point: Vector3, ctrl: bool = false) -> void:
	var screen := _h.screen_of(point)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.ctrl_pressed = ctrl
		event.position = screen
		event.global_position = screen
		_h.viewport.push_input(event)
	await _h.wait_physics(2)


func _settle(units: Array[Soldier]) -> void:
	for frame in 12 * TICKS:
		await tree.physics_frame
		var still := true
		for unit in units:
			still = still and not unit.locomotion.is_moving and not unit.locomotion.is_braking()
		if still:
			return


func _check_gather_behind_wall() -> void:
	var pair: Array[Soldier] = await _pair(Vector3(-8, 0, -18))
	var last := _lab.dispatcher.history.size()
	await _right_click(BEHIND_WALL)
	var gathered := false
	for i in range(last, _lab.dispatcher.history.size()):
		var result: CommandResult = _lab.dispatcher.history[i]
		gathered = gathered or result.command_id.begins_with("CMD") and result.accepted_actor_ids.size() == 2
	await _settle(pair)
	var at_rest: Array[Vector3] = [pair[0].global_position, pair[1].global_position]
	await _h.wait_physics(2 * TICKS)
	var behind := true
	var standing := true
	var unreserved := true
	var still := true
	for i in pair.size():
		var unit := pair[i]
		behind = behind and unit.global_position.z < LabPosture.WALL_Z - LabPosture.WALL_DEPTH * 0.5 \
			and unit.global_position.z > LabPosture.WALL_Z - 2.0 and absf(unit.global_position.x - LabPosture.MID_WALL_X) < 2.2
		standing = standing and unit.posture.stance == Posture.Stance.STANDING
		unreserved = unreserved and _lab.cover.held_by(unit.entity_id) == null
		still = still and GroundMath.flat_distance(unit.global_position, at_rest[i]) < 0.1
	var apart := GroundMath.flat_distance(pair[0].global_position, pair[1].global_position)
	check(gathered and behind and apart >= GatherPlanner.SPACING - 0.05,
		"GA-01: con clic derecho se agrupan detrás de la pared (%s, %s; a %.2f m entre ellos)" % [
			pair[0].global_position, pair[1].global_position, apart])
	check(unreserved and standing and still,
		"GA-01: sin reservar puesto (%s), de pie (%s) y quietos después (%s)" % [unreserved, standing, still])
	_pair_cache = pair


var _pair_cache: Array[Soldier] = []


func _check_take_positions() -> void:
	var pair := _pair_cache
	await _right_click(BEHIND_WALL + Vector3(0, 0, -0.4), true)
	await _settle(pair)
	var reserved := 0
	for unit in pair:
		reserved += 1 if _lab.cover.held_by(unit.entity_id) != null else 0
	check(reserved == 2, "GA-02: con Ctrl + clic derecho cada uno toma su puesto (%d de 2)" % reserved)


func _check_gather_away_from_threat() -> void:
	var pair: Array[Soldier] = await _pair(Vector3(-8, 0, -18))
	# Lo ven al norte de la pared (el rojo del laboratorio, a z = 20).
	var hostile: Soldier = _lab.hostile_units[0]
	for unit in pair:
		unit.memory.observe(hostile.entity_id, hostile.global_position, _lab.clock.tick)
	var spots := _lab.dispatcher.gather_spots(pair, FRONT_OF_WALL)
	var south := spots.size() == 2
	for spot in spots:
		south = south and spot.z < LabPosture.WALL_Z
		# Sin pisar al azul que ya está en su puesto detrás de esa pared.
		south = south and GroundMath.flat_distance(spot, _lab.player_units[0].global_position) >= GatherPlanner.SPACING - 0.01
	check(south, "GA-03: con el enemigo al norte, un clic al norte de la pared los agrupa al sur (%s)" % [spots])


func _check_gather_inside() -> void:
	var house := _lab as LabHouse
	var pair: Array[Soldier] = [house.player_units[0], house.player_units[1]]
	_lab.selection.clear_selection()
	var space := _lab.get_world_3d().direct_space_state
	var spots := _lab.dispatcher.gather_spots(pair, WEST_ROOM)
	var viewpoints := GatherPlanner._viewpoints(house.building, "west")
	var hidden := spots.size() == 2
	for spot in spots:
		hidden = hidden and GatherPlanner.exposure(space, viewpoints, spot) == 0 and house.building.room_at(spot) == "west"
	var clear := true
	for spot in spots:
		clear = clear and GroundMath.flat_distance(spot, house.building.portal_center("front")) >= GatherPlanner.PORTAL_CLEARANCE
	# El sitio del clic, frente a la entrada, sí se ve.
	var map := _lab.navigation_region.get_navigation_map()
	var clicked_seen := GatherPlanner.exposure(space, viewpoints, NavigationServer3D.map_get_closest_point(map, WEST_ROOM))
	check(hidden and clear and clicked_seen > 0,
		"GA-04: dentro, los sitios no se ven por el hueco ni están en el marco (%s); el del clic, sí se ve (%d vistas)" % [spots, clicked_seen])
	for unit in pair:
		_lab.selection.select_at(_h.screen_of(unit.global_position + Vector3.UP), true)
	await _right_click(WEST_ROOM)
	await _settle(pair)
	var arrived := true
	for unit in pair:
		var nearest := INF
		for spot in spots:
			nearest = minf(nearest, GroundMath.flat_distance(unit.global_position, spot))
		arrived = arrived and nearest < 0.6
	check(arrived, "GA-04: con clic derecho dentro van a esos sitios")
