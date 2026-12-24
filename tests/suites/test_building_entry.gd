extends TestSuite

## JUG-042 (D226): menú de la casa y entrada agresiva en LabHouse (habitación oeste con el hueco
## delantero; la este, tras la puerta interior cerrada).
## - BE-01: con soldados seleccionados, un clic izquierdo en la casa no vacía la selección y abre
##   el menú con «Entrar», «Entrada táctica» y «Entrada agresiva»; sin selección, solo lo dice.
## - BE-02: «Entrar»: entran sin despejar y se agrupan dentro.
## - BE-03: «Entrada táctica» a la oeste: despejan la oeste y después la este (toda la casa), sin
##   granadas, aunque el escuadrón tenga «Despejar: no»; JUG-078 (D265): después la defienden.
## - BE-04: «Entrada agresiva»: una granada en cada habitación antes de entrar en ella (en la
##   este, tras tumbar la puerta interior); la explosión no alcanza a ningún azul; entran seguido
##   (el segundo a ≤ 1,2 s del primero) y disparan a las esquinas. JUG-085 (D272): la agresiva
##   solo lanza granada y dispara a los rincones donde sospecha que hay alguien: aquí oyen ruido en
##   las dos habitaciones durante la prueba.
## - BE-05: sin granadas, la agresiva entra sin ella y despeja igual.
## - GRN-01: la granada no atraviesa paredes, entra por el hueco y explota a los FUSE_SECONDS.
## - BE-06 (JUG-043, D227): cuatro azules, entrada táctica: nadie se queda bloqueado, toda la casa
##   en menos de MAX_TACTICAL_SECONDS (con la evitación de un compañero quieto inventándole
##   velocidad, el tercero se quedaba 3 s bloqueado en la puerta interior).
## - BE-08 (JUG-045, D229): con la granada en el centro de la habitación, quien espera pegado al
##   marco a la vista de la explosión se va a un sitio tapado por la pared, de su lado (sin cruzar
##   el hueco abierto); quien ya está tapado no se mueve.
## - BE-07 (JUG-043): quietos en la fila miran a la puerta, no a la pared; el último de la fila
##   (si llega a esperar quieto) hacia atrás.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const WEST_ROOM: Vector3 = Vector3(-2.5, 0, 0.5)
const EXTRA_SPAWNS: Array[Vector3] = [Vector3(-4.5, 0, -9), Vector3(-0.5, 0, -10)]
const MAX_SECOND_ENTRY_SECONDS: float = 1.2
## Con cuatro, la orden entera (dos habitaciones y agruparse) tardaba 24,5 s con un atasco de 3 s
## en la puerta interior; sin él, unos 20 s.
const MAX_TACTICAL_SECONDS: float = 23.0
const FRONT_DOOR: Vector3 = Vector3(-2.5, 0, -3)
const FACING_DOOR_DEGREES: float = 45.0
const FACING_BACK_DEGREES: float = 120.0

var _h: LabHarness
var _lab: LabHouse
var _cleared: Array[String] = []
var _blasts: Array[ExplosionService.ExplosionReport] = []
var _blast_ticks: Array[int] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	await _open()
	await _check_menu()
	await _h.close_lab()
	await _open()
	await _check_enter()
	await _h.close_lab()
	await _open()
	await _check_tactical()
	await _h.close_lab()
	await _open()
	await _check_aggressive()
	await _h.close_lab()
	await _open()
	await _check_without_grenades()
	await _h.close_lab()
	await _open()
	await _check_grenade_flight()
	await _h.close_lab()
	await _open()
	await _check_tactical_four()
	await _h.close_lab()
	await _open()
	await _check_take_cover()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open() as LabHouse
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	_lab.peek.enabled = false
	_h.overview_camera()
	_cleared.clear()
	_blasts.clear()
	_blast_ticks.clear()
	_lab.clearing.room_cleared.connect(func(_command_id: String, _building: Building, room_id: String) -> void:
		_cleared.append(room_id))
	_lab.explosions.exploded.connect(func(report: ExplosionService.ExplosionReport) -> void:
		_blasts.append(report)
		_blast_ticks.append(_lab.clock.tick))


func _blues(count: int) -> Array[Soldier]:
	var units: Array[Soldier] = [_lab.player_units[0], _lab.player_units[1]]
	for i in range(2, count):
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, EXTRA_SPAWNS[i - 2], Vector3.BACK))
	await _h.wait_physics(10)
	_lab.selection.select_squad(_lab.squads.squad_of(units[0].entity_id), false)
	return units


func _until_done(units: Array[Soldier], seconds: float) -> void:
	for frame in roundi(seconds * TICKS):
		await tree.physics_frame
		var busy := false
		for unit in units:
			busy = busy or _lab.dispatcher.has_player_order(unit.entity_id)
		if not busy:
			return


func _inside(units: Array[Soldier], room_id: String) -> int:
	var count := 0
	for unit in units:
		count += 1 if _lab.building.room_at(unit.global_position) == room_id else 0
	return count


func _check_menu() -> void:
	var units := await _blues(2)
	var opened: Array = []
	_lab.selection.building_clicked.connect(func(building: Building, _point: Vector3, _screen: Vector2) -> void:
		opened.append(building))
	_h.click(_h.screen_of(Vector3(-2.5, 2.8, 0)))
	await _h.wait_physics(3)
	var kept := _lab.selection.selected_ids().size()
	var items: Array[String] = []
	for i in _lab.building_menu.item_count:
		if not _lab.building_menu.is_item_separator(i):
			items.append(_lab.building_menu.get_item_text(i))
	check(opened.size() == 1 and opened[0] == _lab.building and kept == units.size() and _lab.building_menu.visible
		and items == (["Entrar", "Entrada táctica", "Entrada agresiva (granadas)", "Defender la casa"] as Array[String]),
		"BE-01: clic en la casa: la selección sigue (%d) y se abre el menú (%s)" % [kept, items])
	# Una pared de fuera también es la casa; fuera de ella, el clic vacía la selección como siempre.
	var wall := {"position": Vector3(-1.0, 1.0, -3.12), "normal": Vector3.BACK * -1.0}
	var outside := {"position": Vector3(-1.0, 0.0, -8.0), "normal": Vector3.UP}
	check(SelectionController.building_at_hit(_lab.dispatcher.buildings, wall) == _lab.building
		and SelectionController.building_at_hit(_lab.dispatcher.buildings, outside) == null,
		"BE-01: la pared de fuera cuenta como la casa; el suelo de fuera, no")
	_lab.building_menu.hide()
	_lab.selection.clear_selection()
	_lab.building_menu.open_at(_lab.building, WEST_ROOM, Vector2(400, 300))
	var disabled := 0
	for i in _lab.building_menu.item_count:
		disabled += 1 if _lab.building_menu.is_item_disabled(i) and not _lab.building_menu.is_item_separator(i) else 0
	check(disabled == 1 and _lab.building_menu.choose(1) == null,
		"BE-01: sin selección, el menú solo dice que hay que seleccionar soldados")


func _check_enter() -> void:
	var units := await _blues(2)
	_lab.building_menu.open_at(_lab.building, WEST_ROOM, Vector2(400, 300))
	var result := _lab.building_menu.choose(0)
	await _h.wait_physics(2)
	var clearing := false
	for unit in units:
		clearing = clearing or _lab.clearing.is_clearing(unit.entity_id)
	await _until_done(units, 20.0)
	check(result != null and result.accepted_actor_ids.size() == 2 and not clearing and _cleared.is_empty()
		and _inside(units, "west") == 2, "BE-02: «Entrar»: entran sin despejar (%d dentro)" % _inside(units, "west"))


func _check_tactical() -> void:
	var units := await _blues(2)
	_lab.squads.set_clear_rooms(_lab.squads.squad_of(units[0].entity_id).squad_id, false)
	_lab.building_menu.open_at(_lab.building, WEST_ROOM, Vector2(400, 300))
	_lab.building_menu.choose(1)
	await _until_done(units, 70.0)
	# JUG-078 (D265): al terminar la defienden (antes: volvían a la oeste, el destino, agrupados).
	var defending := await _h.wait_defending(units, _lab.building)
	check(_cleared == (["west", "east"] as Array[String]) and _lab.grenades.thrown_count == 0 and defending == 2,
		"BE-03: «Entrada táctica»: despejan la oeste y la este, sin granadas, y la defienden (%s, %d granadas, %d defendiendo)"
			% [_cleared, _lab.grenades.thrown_count, defending])


func _check_aggressive() -> void:
	var units := await _blues(4)
	var shots := {"count": 0}
	for unit in units:
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots["count"] += 1)
	_lab.building_menu.open_at(_lab.building, WEST_ROOM, Vector2(400, 300))
	_lab.building_menu.choose(2)
	var noise: Array[Vector3] = []
	for room_id in ["west", "east"]:
		var center: Vector3 = _lab.building.to_global(_lab.building.room(room_id).bounds.get_center())
		center.y = _lab.building.global_position.y
		noise.append(center)
	var first_entry := {}
	var previous_room := {}
	for frame in 90 * TICKS:
		await tree.physics_frame
		if frame % TICKS == 0 and frame < 60 * TICKS:
			for unit in units:
				for point in noise:
					if _lab.building.room_at(point) not in _cleared:
						unit.memory.hear(point, 1.0, _lab.clock.tick)
		for unit in units:
			var room := _lab.building.room_at(unit.global_position)
			if room != previous_room.get(unit.entity_id, room):
				(first_entry.get_or_add(room, []) as Array).append(_lab.clock.tick)
			previous_room[unit.entity_id] = room
		var busy := false
		for unit in units:
			busy = busy or _lab.dispatcher.has_player_order(unit.entity_id)
		if not busy and frame > 10:
			break
	var blue_hits := 0
	var blast_rooms: Array[String] = []
	for report in _blasts:
		blast_rooms.append(_lab.building.room_at(report.origin))
		for unit in units:
			blue_hits += report.hits_on(unit.entity_id) + (1 if report.blast_ids.has(unit.entity_id) else 0)
	check(_cleared == (["west", "east"] as Array[String]) and _lab.grenades.thrown_count == 2
		and blast_rooms == (["west", "east"] as Array[String]),
		"BE-04: una granada en cada habitación (%s, %d lanzadas) y las dos despejadas (%s)"
			% [blast_rooms, _lab.grenades.thrown_count, _cleared])
	var west_entries: Array = first_entry.get("west", [])
	var entered_after: bool = _blast_ticks.size() >= 1 and not west_entries.is_empty() and west_entries[0] > _blast_ticks[0]
	check(entered_after and blue_hits == 0,
		"BE-04: nadie entra antes de la explosión y no alcanza a ningún azul (%d impactos)" % blue_hits)
	var gap: float = (west_entries[1] - west_entries[0]) / float(TICKS) if west_entries.size() >= 2 else INF
	check(gap <= MAX_SECOND_ENTRY_SECONDS and shots["count"] > 0,
		"BE-04: entran seguido (el segundo a %.2f s del primero) y disparan a las esquinas (%d disparos)" % [gap, shots["count"]])


func _check_without_grenades() -> void:
	var units := await _blues(2)
	for unit in units:
		unit.grenades = 0
	_lab.building_menu.open_at(_lab.building, WEST_ROOM, Vector2(400, 300))
	_lab.building_menu.choose(2)
	await _until_done(units, 70.0)
	check(_lab.grenades.thrown_count == 0 and _cleared == (["west", "east"] as Array[String]),
		"BE-05: sin granadas, la agresiva entra sin ella y despeja igual (%s)" % [_cleared])


func _check_grenade_flight() -> void:
	var thrower := _lab.player_units[0]
	# La que rebota en la pared vuelve hacia él: aquí se prueba el vuelo, no la herida.
	thrower.health.invulnerable = true
	await _h.wait_physics(5)
	# Contra la pared sur de la habitación este (sin hueco): no la atraviesa. JUG-059 (D243): antes
	# se lanzaba en x = 2,5, donde ahora está la ventana del sur (por ella entra, como debe); se lanza
	# en x = 1,2, un tramo de pared maciza entre la puerta delantera y la ventana. Lo que se prueba no
	# cambia.
	thrower.global_position = Vector3(1.2, 0, -6)
	await _h.wait_physics(5)
	var wall_id := _lab.grenades.throw(thrower, Vector3(1.2, 0, -1))
	var thrown_tick := _lab.clock.tick
	while _lab.grenades.is_live(wall_id):
		await tree.physics_frame
	var fuse := (_lab.clock.tick - thrown_tick) / float(TICKS)
	var wall_room := _lab.building.room_at(_blasts.back().origin) if not _blasts.is_empty() else "?"
	# Por el hueco delantero, a la habitación oeste.
	thrower.global_position = Vector3(-2.5, 0, -4.2)
	await _h.wait_physics(5)
	var door_id := _lab.grenades.throw(thrower, Vector3(-2.5, 0, 0.5))
	while _lab.grenades.is_live(door_id):
		await tree.physics_frame
	var door_room := _lab.building.room_at(_blasts.back().origin)
	check(wall_room == Building.OUTSIDE and door_room == "west" and absf(fuse - GrenadeService.FUSE_SECONDS) <= 2.0 / TICKS
		and thrower.grenades == GrenadeService.CARRIED - 2,
		"GRN-01: contra la pared se queda fuera (%s), por el hueco entra (%s), explota a %.2f s; quedan %d"
			% [wall_room, door_room, fuse, thrower.grenades])
	check(_lab.grenades.throw(thrower, Vector3(-2.5, 0, 0.5)).is_empty(), "GRN-01: sin granadas no lanza")


func _check_tactical_four() -> void:
	var units := await _blues(4)
	var blocked: Array[String] = []
	_lab.dispatcher.message.connect(func(text: String) -> void:
		if text.contains("bloqueado"):
			blocked.append(text))
	_lab.building_menu.open_at(_lab.building, WEST_ROOM, Vector2(400, 300))
	_lab.building_menu.choose(1)
	var start := _lab.clock.tick
	# Ángulo (grados) de cada uno con la puerta delantera la última vez que estaba quieto en la fila.
	var stack_angles := {}
	for frame in 60 * TICKS:
		await tree.physics_frame
		var busy := false
		for unit in units:
			busy = busy or _lab.dispatcher.has_player_order(unit.entity_id)
			var still: bool = not unit.locomotion.is_moving and not unit.locomotion.is_braking()
			if still and _cleared.is_empty() and _lab.clearing.describe(unit.entity_id).ends_with("en fila junto a la entrada"):
				var to_door := GroundMath.flat(FRONT_DOOR - unit.global_position).normalized()
				stack_angles[unit.entity_id] = rad_to_deg(unit.get_facing().angle_to(to_door))
		if not busy and frame > 10:
			break
	var seconds := (_lab.clock.tick - start) / float(TICKS)
	check(blocked.is_empty() and _cleared == (["west", "east"] as Array[String]) and seconds <= MAX_TACTICAL_SECONDS,
		"BE-06: cuatro, entrada táctica: sin bloqueos (%s), las dos despejadas (%s) en %.1f s (≤ %.0f)"
			% [blocked, _cleared, seconds, MAX_TACTICAL_SECONDS])
	var toward := 0
	var back := 0
	for angle: float in stack_angles.values():
		toward += 1 if angle <= FACING_DOOR_DEGREES else 0
		back += 1 if angle >= FACING_BACK_DEGREES else 0
	# El cuarto completa la fila y entran enseguida: puede no llegar a esperar quieto.
	check(toward >= 3 and back <= 1 and toward + back == stack_angles.size(),
		"BE-07: en la fila miran a la puerta; como mucho el último, hacia atrás (%s)" % [stack_angles])


func _check_take_cover() -> void:
	var units := await _blues(3)
	var step := RoomClearing.Step.new()
	step.building = _lab.building
	step.portal_id = "front"
	step.room_id = "west"
	step.from_room = Building.OUTSIDE
	var clearing := RoomClearing.Clearing.new()
	clearing.command_id = "TEST-COVER"
	clearing.faction_id = Lab.FACTION_ID
	clearing.mode = Command.CLEAR_AGGRESSIVE
	clearing.steps = [step] as Array[RoomClearing.Step]
	for unit in units:
		clearing.members.append(unit.entity_id)
	# El hueco delantero va de x = −3,1 a −1,9 (z = −3): dos pegados al marco, a la vista, y otro
	# lejos en la pared este, tapado.
	var east_exposed := Vector3(-1.6, 0, -3.7)
	var west_exposed := Vector3(-3.4, 0, -3.7)
	var covered := Vector3(0.4, 0, -3.7)
	clearing.stack[units[0].entity_id] = east_exposed
	clearing.stack[units[1].entity_id] = west_exposed
	clearing.stack[units[2].entity_id] = covered
	var space := _lab.building.get_world_3d().direct_space_state
	var shelters: Dictionary = _lab.clearing._shelters(clearing, Vector3(-2.5, 0, 0.3), space)
	var east: Vector3 = shelters.get(units[0].entity_id, Vector3.INF)
	var west: Vector3 = shelters.get(units[1].entity_id, Vector3.INF)
	var still: Vector3 = shelters.get(units[2].entity_id, Vector3.INF)
	check(east.is_finite() and west.is_finite() and still.is_finite()
		and GroundMath.flat_distance(east, east_exposed) > 0.1 and east.x > -1.9
		and GroundMath.flat_distance(west, west_exposed) > 0.1 and west.x < -3.1
		and GroundMath.flat_distance(still, covered) <= 0.1,
		"BE-08: los dos del marco se cubren de su lado (%s, %s); el que ya está tapado no se mueve (%s)" % [east, west, still])
	# BE-09 (JUG-047, D231): con todos los sitios de la pared de su lado ocupados, busca una
	# cobertura más lejos que lo tape de la explosión, de su lado y a un camino razonable.
	var taken := _lab.clearing._side_spots(step.building, step.portal_id, step.from_room, 1.0, true)
	var exposed := Vector3(-1.6, 0, -6.0)
	var blast := Vector3(-2.5, 0, 0.3)
	var origins: Array[Vector3] = [blast + Vector3.UP * ExplosionService.ORIGIN_LIFT]
	var far: Vector3 = _lab.clearing._far_shelter(clearing, origins, exposed, taken, false, space)
	var apart := far.is_finite()
	for spot in taken:
		apart = apart and GroundMath.flat_distance(spot, far) >= RoomClearing.STACK_SPACING * 0.9
	check(apart and _lab.clearing._shielded(clearing, origins, far, space)
		and RoomClearing._side_of(step, far) == RoomClearing._side_of(step, exposed)
		and _lab.clearing._path_length(exposed, far) <= RoomClearing.SHELTER_MAX_PATH,
		"BE-09: sin sitio en la pared (%d ocupados), se cubre en una cobertura más lejos (%s)" % [taken.size(), far])
