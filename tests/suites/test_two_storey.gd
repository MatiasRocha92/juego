extends TestSuite

## JUG-072 (F4-4, D257): casa de dos plantas con escalera (LabTwoStorey).
## - TS-01: grafo válido: 9 habitaciones en dos plantas, la escalera une el pasillo con el rellano,
##   y en el mismo punto en planta la habitación depende de la altura.
## - TS-02: con la orden del jugador (MOVE), un azul de fuera sube a la habitación este de arriba.
## - TS-03: desde ahí, a un punto justo debajo (dormitorio de abajo): baja por la escalera (no da la
##   orden por cumplida al instante) y queda en el suelo, sin flotar.
## - TS-04: agruparse (clic derecho dentro) en una habitación de arriba: todos los puestos en ella o,
##   desde JUG-075 (D259), como hay habitaciones sin despejar por el camino, despejan subiendo; en
##   los dos casos llegan todos a ella.
## - TS-05: vista por plantas: con un azul arriba se ve la alta; con otro abajo, la baja, y el
##   forjado ya no recibe los clics (el rayo llega al suelo de abajo).
## - TS-06: el despeje pasa por la escalera (JUG-075, D259; antes se quedaba abajo): el plan desde
##   fuera hasta la habitación este de arriba recorre las 9 habitaciones de las dos plantas.
## - TS-07: botones «Ver planta» (JUG-076, D260): «Planta baja» y «Planta alta» fijan la vista y
##   marcan su botón; «Auto» vuelve a la automática; Re Pág también marca el botón. Desde fuera, con
##   una planta elegida se quita el techo, y en «Auto» vuelve (toda la casa).

const SCENE: PackedScene = preload("res://content/maps/labs/lab_two_storey.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const UPPER_EAST: Vector3 = Vector3(4.0, 3.0, 1.0)
const BELOW: Vector3 = Vector3(4.0, 0.0, 1.0)
const UPPER_SW: Vector3 = Vector3(-3.8, 3.0, -2.0)
const QUIET_SECONDS: float = 2.0

var _h: LabHarness
var _lab: LabTwoStorey


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	_lab = await _h.open() as LabTwoStorey
	_check_graph()
	await _check_up_and_down()
	await _check_gather()
	await _h.close_lab()
	_lab = await _h.open() as LabTwoStorey
	await _check_view()
	await _check_panel()
	_check_clearing()
	await _h.dispose()


func _check_graph() -> void:
	var b := _lab.building
	var stairs := b.portal("stairs")
	var levels := {0: 0, 1: 0}
	for room_id in b.room_ids():
		levels[b.room(room_id).level] += 1
	check(b.validate().is_empty() and b.room_ids().size() == 9 and levels[0] == 5 and levels[1] == 4,
		"TS-01: casa válida (%s), %d habitaciones: %d abajo y %d arriba" % [b.validate(), b.room_ids().size(), levels[0], levels[1]])
	check(stairs.kind == Building.PortalKind.STAIRS and stairs.sides == (["hall", "landing"] as Array[String]),
		"TS-01: la escalera une %s" % [stairs.sides])
	check(b.room_at(BELOW) == "bedroom" and b.room_at(UPPER_EAST) == "upper_east" and b.level_at(UPPER_EAST) == 1,
		"TS-01: en el mismo punto en planta, abajo %s y arriba %s" % [b.room_at(BELOW), b.room_at(UPPER_EAST)])


## Espera a que `unit` lleve QUIET_SECONDS quieto (el despeje lo para un momento en cada
## habitación), como mucho `seconds`; devuelve cuándo se paró la última vez (s).
func _wait_stop(unit: Soldier, seconds: float) -> float:
	var ticks := 0
	var still := 0
	while ticks < roundi(seconds * TICKS) and still < roundi(QUIET_SECONDS * TICKS):
		await tree.physics_frame
		ticks += 1
		still = still + 1 if not unit.locomotion.is_moving and not unit.locomotion.is_braking() else 0
	return float(ticks - still) / TICKS


func _move(unit: Soldier, target: Vector3, parameters: Dictionary = {}) -> CommandResult:
	var command := _h.command(Command.Kind.MOVE, [unit.entity_id] as Array[String], target)
	command.parameters = parameters
	return _lab.dispatcher.submit(command)


func _check_up_and_down() -> void:
	var unit := _lab.player_units[0] as Soldier
	var accepted := _move(unit, UPPER_EAST).accepted_actor_ids.has(unit.entity_id)
	var seconds := await _wait_stop(unit, 30.0)
	var room := _lab.building.room_at(unit.global_position)
	check(accepted and room == "upper_east" and absf(unit.global_position.y - 3.0) < 0.05,
		"TS-02: sube a la habitación este de arriba (%s, y %.2f, %.1f s)" % [_lab.building.display_name_of(room), unit.global_position.y, seconds])
	accepted = _move(unit, BELOW).accepted_actor_ids.has(unit.entity_id)
	seconds = await _wait_stop(unit, 30.0)
	for i in 30:
		await tree.physics_frame
	room = _lab.building.room_at(unit.global_position)
	check(accepted and seconds > 3.0 and room == "bedroom",
		"TS-03: al punto de debajo baja por la escalera (%s, %.1f s)" % [_lab.building.display_name_of(room), seconds])
	check(absf(unit.global_position.y) < 0.02,
		"TS-03: queda en el suelo de abajo (y %.3f)" % unit.global_position.y)


func _check_gather() -> void:
	var ids: Array[String] = []
	for unit in _lab.player_units:
		ids.append(unit.entity_id)
	var command := _h.command(Command.Kind.MOVE, ids, UPPER_SW)
	command.parameters = {Command.GATHER_PARAMETER: true}
	var result := _lab.dispatcher.submit(command)
	var rooms: Array[String] = []
	var all_there := result.accepted_actor_ids.size() == ids.size()
	var clearing := true
	for entity_id in ids:
		var spot: Vector3 = result.destination_by_actor.get(entity_id, Vector3.INF)
		var room := _lab.building.room_at(spot) if spot.is_finite() else "-"
		rooms.append(room)
		all_there = all_there and room == "upper_sw"
		clearing = clearing and _lab.clearing.is_clearing(entity_id)
	check(result.accepted_actor_ids.size() == ids.size() and (all_there or clearing),
		"TS-04: agrupados arriba, puestos en %s (despejando por el camino: %s)" % [rooms, clearing])
	for unit in _lab.player_units:
		await _wait_stop(unit, 30.0)
	var arrived: Array[String] = []
	for unit in _lab.player_units:
		arrived.append(_lab.building.room_at(unit.global_position))
	check(arrived.count("upper_sw") == ids.size(), "TS-04: llegan arriba (%s)" % [arrived])


## Rayo de la interfaz desde lo alto del salón, sin lo oculto: dónde da (y).
func _click_height() -> float:
	var space := _lab.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(-4.0, 20.0, 1.0), Vector3(-4.0, -1.0, 1.0), 1,
		Building.hidden_roof_rids([_lab.building] as Array[Building]))
	var hit := space.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


func _check_view() -> void:
	var b := _lab.building
	var outside_view := b.view_level()
	var up := _lab.player_units[0] as Soldier
	var down := _lab.player_units[1] as Soldier
	_move(up, UPPER_EAST)
	await _wait_stop(up, 30.0)
	await tree.physics_frame
	var upper_view := b.view_level()
	var upper_click := _click_height()
	_move(down, Vector3(-3.8, 0.0, 1.5))
	await _wait_stop(down, 30.0)
	await tree.physics_frame
	var lower_view := b.view_level()
	var lower_click := _click_height()
	var slab := _lab.navigation_region.get_node("SlabWest") as StaticBody3D
	var slab_shown := (slab.get_child(1) as MeshInstance3D).visible
	check(outside_view == 1 and upper_view == 1 and lower_view == 0 and not slab_shown,
		"TS-05: vista sin nadie dentro %d, con uno arriba %d, con otro abajo %d (forjado visible: %s)" % [
			outside_view, upper_view, lower_view, slab_shown])
	check(absf(upper_click - 3.0) < 0.05,
		"TS-05: con la alta a la vista, el clic da arriba (y %.2f)" % upper_click)
	check(absf(lower_click) < 0.05, "TS-05: con la baja a la vista, el clic llega al suelo de abajo (y %.2f)" % lower_click)
	_lab.manual_level = 1
	await tree.physics_frame
	check(b.view_level() == 1, "TS-05: Re Pág (a mano) vuelve a la alta (%d)" % b.view_level())
	_lab.manual_level = -1


func _check_panel() -> void:
	# TS-05 deja `manual_level` a mano; el panel lo refleja en el siguiente paso.
	await tree.physics_frame
	var b := _lab.building
	var panel := _lab.floor_panel
	var lower := panel.button_of(0)
	var upper := panel.button_of(1)
	var auto := panel.button_of(FloorViewPanel.AUTO)
	check(panel.is_inside_tree() and lower != null and upper != null and auto != null and auto.button_pressed,
		"TS-07: panel con «Auto», «%s» y «%s»; empieza en «Auto»" % [lower.text if lower else "-", upper.text if upper else "-"])
	lower.pressed.emit()
	await tree.physics_frame
	var lower_ok := b.view_level() == 0 and lower.button_pressed and not auto.button_pressed
	upper.pressed.emit()
	await tree.physics_frame
	var upper_ok := b.view_level() == 1 and upper.button_pressed and not lower.button_pressed
	auto.pressed.emit()
	await tree.physics_frame
	var auto_ok := _lab.manual_level == -1 and auto.button_pressed and b.view_level() == 0
	check(lower_ok and upper_ok and auto_ok,
		"TS-07: baja %s, alta %s, auto %s (con uno arriba y otro abajo, auto enseña la baja)" % [lower_ok, upper_ok, auto_ok])
	var key := InputEventKey.new()
	key.keycode = KEY_PAGEUP
	key.pressed = true
	_lab._unhandled_key_input(key)
	await tree.physics_frame
	check(b.view_level() == 1 and upper.button_pressed, "TS-07: Re Pág marca «%s» (vista %d)" % [upper.text, b.view_level()])
	for unit in _lab.player_units:
		(unit as Soldier).global_position = Vector3(-0.5, 0.0, -9.0) + Vector3(unit.get_index() * 1.0, 0, 0)
	auto.pressed.emit()
	await tree.physics_frame
	await tree.physics_frame
	var roof_auto := b.is_roof_hidden()
	lower.pressed.emit()
	await tree.physics_frame
	var roof_lower := b.is_roof_hidden()
	upper.pressed.emit()
	await tree.physics_frame
	var roof_upper := b.is_roof_hidden()
	auto.pressed.emit()
	await tree.physics_frame
	check(not roof_auto and roof_lower and roof_upper and not b.is_roof_hidden() and _lab.view_text() == "toda la casa",
		"TS-07: desde fuera, techo quitado: auto %s, baja %s, alta %s; de vuelta en auto: %s" % [
			roof_auto, roof_lower, roof_upper, _lab.view_text()])


func _check_clearing() -> void:
	var steps := _lab.clearing.building_steps(Vector3(-0.5, 0, -9), UPPER_EAST)
	var rooms: Array[String] = []
	for step in steps:
		rooms.append(step.room_id)
	var all_rooms := true
	for room_id in _lab.building.room_ids():
		all_rooms = all_rooms and rooms.has(room_id)
	check(all_rooms and rooms.size() == _lab.building.room_ids().size() and rooms.has("landing"),
		"TS-06: el despeje sube por la escalera (%s)" % [rooms])
