extends TestSuite

## JUG-040 (D224): entrar despejando (RoomClearing) en LabHouse: entrada delantera (hueco, al sur
## de la habitación oeste), puerta interior cerrada hacia la habitación este.
## - CQB-01: cuatro azules a la habitación oeste: forman fila junto a la pared (no delante del
##   hueco), entran de uno en uno con el fusil al hombro, sin pararse en el umbral, los dos
##   primeros a lados opuestos; la habitación se despeja y la orden termina con todos dentro.
## - CQB-02: dos azules a la habitación este: despejan la oeste, después tumban la interior y
##   despejan la este; nadie entra en la este antes de despejar la oeste.
## - CQB-03: con un rojo dentro, la habitación no se da por despejada mientras siga en pie; lo
##   abaten y entonces sí.
## - CQB-04: corriendo (doble clic) o con «Despejar: no», cruzan sin despejar.
## - CQB-05: una orden nueva (STOP) en mitad del despeje lo termina.
## - CQB-06: Ctrl + clic derecho dentro desde fuera: despejan y después toman los puestos de las
##   aberturas (D222).
## - CQB-07 (JUG-041): llegando de cualquier lado, la fila de cuatro se forma sin atascarse
##   (nadie tiene que meterse entre dos compañeros).
## - CQB-08 (JUG-044, D228): la fila va del lado del marco con más pared, venga de donde venga
##   el escuadrón, nunca pasada la esquina de la casa. JUG-045 (D229): uno espera al otro lado
##   para entrar cruzados solo si una puerta cerrada tapa el hueco: en el hueco delantero, todos
##   en la fila; en la puerta interior, uno al otro lado.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const WEST_ROOM: Vector3 = Vector3(-2.5, 0, 0.5)
const EAST_ROOM: Vector3 = Vector3(2.5, 0, 0.0)
## Cerca de la puerta delantera, del lado de fuera.
const EXTRA_SPAWNS: Array[Vector3] = [Vector3(-4.5, 0, -9), Vector3(-0.5, 0, -10)]
## En la esquina de la pared de entrada que no se ve desde la puerta (la «esquina dura»).
const RED_IN_WEST: Vector3 = Vector3(-4.2, 0, -2.2)
## Un soldado que avanza menos que esto por segundo está parado (m/s).
const STILL_SPEED: float = 0.3
const MAX_THRESHOLD_STOP_SECONDS: float = 0.5
const RAISED_AFTER_CROSSING: float = 0.5
## CQB-07: de dónde llegan los cuatro, en metros desde el centro del hueco delantero: (a lo largo
## del marco, hacia fuera). En columna de frente, en línea, desde el lado de la fila y cruzados.
const APPROACHES: Dictionary = {
	"en columna": [Vector2(0, 5), Vector2(0, 6.5), Vector2(0, 8), Vector2(0, 9.5)],
	"en línea": [Vector2(-3, 5), Vector2(-1, 5), Vector2(1, 5), Vector2(3, 5)],
	"por la pared": [Vector2(-4, 1.5), Vector2(-5.5, 1.5), Vector2(-7, 1.5), Vector2(-8.5, 1.5)],
	"cruzados": [Vector2(-2.5, 3), Vector2(3, 6), Vector2(-4, 8), Vector2(2, 4)],
}
## Una fila de cuatro se forma en esto (s) sin agotar STACK_TIMEOUT_SECONDS.
const MAX_STACK_SECONDS: float = 8.0

var _h: LabHarness
var _lab: LabHouse
var _cleared: Array[String] = []
var _cleared_ticks: Array[int] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	await _open()
	_check_stack_sides()
	await _check_four_clear_west()
	await _h.close_lab()
	await _open()
	await _check_two_rooms()
	await _h.close_lab()
	await _open()
	await _check_enemy_inside()
	await _h.close_lab()
	await _open()
	await _check_without_clearing()
	await _h.close_lab()
	await _open()
	await _check_stop()
	await _h.close_lab()
	await _open()
	await _check_take_positions()
	for approach in APPROACHES:
		await _h.close_lab()
		await _open()
		await _check_stack_forms(approach)
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open() as LabHouse
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	_lab.peek.enabled = false
	_h.overview_camera()
	_cleared.clear()
	_cleared_ticks.clear()
	_lab.clearing.room_cleared.connect(func(_command_id: String, _building: Building, room_id: String) -> void:
		_cleared.append(room_id)
		_cleared_ticks.append(_lab.clock.tick))


func _blues(count: int) -> Array[Soldier]:
	var units: Array[Soldier] = [_lab.player_units[0], _lab.player_units[1]]
	for i in range(2, count):
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, EXTRA_SPAWNS[i - 2], Vector3.BACK))
	await _h.wait_physics(10)
	for unit in units:
		unit.health.invulnerable = true
	return units


func _order(kind: Command.Kind, units: Array[Soldier], target: Vector3, parameters: Dictionary = {}) -> CommandResult:
	var command := _h.command(kind, _h.ids_of(units), target)
	command.parameters = parameters
	return _lab.dispatcher.submit(command)


## Hasta que nadie tenga la orden del jugador en curso (o `seconds`).
func _until_done(units: Array[Soldier], seconds: float) -> void:
	for frame in roundi(seconds * TICKS):
		await tree.physics_frame
		var busy := false
		for unit in units:
			busy = busy or _lab.dispatcher.has_player_order(unit.entity_id)
		if not busy:
			return


func _local(position: Vector3) -> Vector3:
	var portal := _lab.building.portal("front")
	return _lab.building.to_local(position) - portal.center


func _check_four_clear_west() -> void:
	var units := await _blues(4)
	var result := _order(Command.Kind.MOVE, units, WEST_ROOM)
	var portal := _lab.building.portal("front")
	var shouldered_crossings := 0
	var crossings := 0
	var longest_stop := 0
	var stops: Dictionary = {}
	var previous_room: Dictionary = {}
	var previous_position: Dictionary = {}
	var stack_in_front := 0
	var in_front: Dictionary = {}
	var crossed_at: Dictionary = {}
	var raised: Dictionary = {}
	var sides_at_clear: Array[float] = []
	for frame in 40 * TICKS:
		await tree.physics_frame
		for unit in units:
			var room := _lab.building.room_at(unit.global_position)
			if previous_room.get(unit.entity_id, "") == Building.OUTSIDE and room == "west":
				crossings += 1
				crossed_at[unit.entity_id] = frame
			# Con el fusil arriba como mucho RAISED_AFTER_CROSSING después de cruzar: quien esperaba
			# detrás de un compañero no le apuntaba (D131) y lo sube al arrancar. Se mira la guardia
			# del arma (`is_shouldered` da falso si un compañero va delante).
			if crossed_at.has(unit.entity_id) and not raised.has(unit.entity_id) \
					and frame - crossed_at[unit.entity_id] <= roundi(RAISED_AFTER_CROSSING * TICKS) \
					and unit.weapon.carry_target() == WeaponComponent.Carry.AIM and not unit.weapon.is_carry_transitioning():
				raised[unit.entity_id] = true
				shouldered_crossings += 1
			previous_room[unit.entity_id] = room
			var local := _local(unit.global_position)
			var speed := GroundMath.flat_distance(unit.global_position, previous_position.get(unit.entity_id, unit.global_position)) * TICKS
			previous_position[unit.entity_id] = unit.global_position
			var in_threshold := absf(local.dot(portal.normal)) < 0.6 and absf(local.dot(portal.along())) < portal.width * 0.5
			if in_threshold and speed < STILL_SPEED and frame > 0:
				stops[unit.entity_id] = stops.get(unit.entity_id, 0) + 1
				longest_stop = maxi(longest_stop, stops[unit.entity_id])
			else:
				stops[unit.entity_id] = 0
			# En la fila, nadie parado (≥ 0,25 s) delante del hueco (a menos de medio ancho del eje, fuera).
			if _lab.clearing.describe(unit.entity_id).contains("en fila") and speed < STILL_SPEED \
					and local.dot(portal.normal) < -0.6 and absf(local.dot(portal.along())) < portal.width * 0.5:
				in_front[unit.entity_id] = in_front.get(unit.entity_id, 0) + 1
				stack_in_front = maxi(stack_in_front, in_front[unit.entity_id])
			else:
				in_front[unit.entity_id] = 0
		if sides_at_clear.is_empty() and not _cleared.is_empty():
			for unit in units:
				sides_at_clear.append(_local(unit.global_position).dot(portal.along()))
		if not _cleared.is_empty() and frame % 10 == 0:
			var busy := false
			for unit in units:
				busy = busy or _lab.dispatcher.has_player_order(unit.entity_id)
			if not busy:
				break
	check(result.accepted_actor_ids.size() == 4 and _cleared == (["west"] as Array[String]),
		"CQB-01: los cuatro aceptan la orden y despejan la habitación oeste (%s)" % [_cleared])
	check(stack_in_front < TICKS / 4, "CQB-01: en la fila nadie se para delante del hueco (como mucho %d cuadros seguidos)" % stack_in_front)
	check(crossings == 4 and shouldered_crossings == 4,
		"CQB-01: entran los cuatro con el fusil arriba (a ≤ 0,5 s de cruzar: %d de %d)" % [shouldered_crossings, crossings])
	check(longest_stop <= roundi(MAX_THRESHOLD_STOP_SECONDS * TICKS),
		"CQB-01: nadie se para en el umbral más de %.1f s (como mucho %.2f s)" % [MAX_THRESHOLD_STOP_SECONDS, longest_stop / float(TICKS)])
	var left := 0
	var right := 0
	for side in sides_at_clear:
		left += 1 if side < -0.5 else 0
		right += 1 if side > 0.5 else 0
	check(left >= 2 and right >= 2, "CQB-01: al despejar, dos a cada lado de la entrada (%s)" % [sides_at_clear])
	var inside := 0
	for unit in units:
		inside += 1 if _lab.building.room_at(unit.global_position) == "west" else 0
	var closed := true
	for unit in units:
		closed = closed and not _lab.dispatcher.has_player_order(unit.entity_id)
	check(inside == 4 and closed, "CQB-01: la orden termina con los cuatro dentro (%d) y libres (%s)" % [inside, closed])


func _check_stack_sides() -> void:
	var front := _lab.building.portal("front")
	var center := _lab.building.to_global(front.center)
	for near in [Vector3(-7, 0, -8), Vector3(3, 0, -8)]:
		var spots := _lab.clearing.stack_spots(_lab.building, "front", Building.OUTSIDE, near, 4)
		var west := 0
		var against_wall := 0
		for spot in spots:
			west += 1 if spot.x < center.x else 0
			# La pared sur va de x = −5,125 a 5,125: más allá, la fila queda al descubierto.
			against_wall += 1 if absf(spot.x) < LabHouse.HALF_X else 0
		check(spots.size() == 4 and west == 0 and against_wall == 4,
			"CQB-08: llegando por %s, los cuatro del lado con pared, nadie cruza el hueco abierto (%d al oeste), todos contra la pared (%d)"
				% ["el oeste" if near.x < 0 else "el este", west, against_wall])
	var single := _lab.clearing.stack_spots(_lab.building, "front", Building.OUTSIDE, Vector3(-7, 0, -8), 1)
	check(single.size() == 1 and single[0].x > center.x, "CQB-08: uno solo, del lado con más pared (%s)" % [single])
	var inner := _lab.clearing.stack_spots(_lab.building, "inner", "west", Vector3(-2, 0, 2), 4)
	var north := 0
	for spot in inner:
		north += 1 if spot.z > LabHouse.INNER_DOOR_Z else 0
	check(inner.size() == 4 and north == 1, "CQB-08: en la puerta interior, uno al norte (el lado corto) y tres al sur (%d al norte)" % north)


func _check_two_rooms() -> void:
	var units := await _blues(2)
	_order(Command.Kind.MOVE, units, EAST_ROOM)
	var east_before_west := 0
	for frame in 60 * TICKS:
		await tree.physics_frame
		for unit in units:
			if _lab.building.room_at(unit.global_position) == "east" and not _cleared.has("west"):
				east_before_west += 1
		if _cleared.size() == 2:
			break
	await _until_done(units, 10.0)
	var in_east := 0
	for unit in units:
		in_east += 1 if _lab.building.room_at(unit.global_position) == "east" else 0
	check(_cleared == (["west", "east"] as Array[String]) and _lab.building.door_state("inner") == Building.DoorState.BROKEN,
		"CQB-02: despejan la oeste, tumban la interior y despejan la este (%s)" % [_cleared])
	check(east_before_west == 0 and in_east == 2,
		"CQB-02: nadie entra en la este antes de despejar la oeste (%d cuadros); terminan dentro (%d)" % [east_before_west, in_east])


func _check_enemy_inside() -> void:
	var units := await _blues(2)
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, RED_IN_WEST, Vector3.FORWARD)
	red.fire_stance = Soldier.FireStance.HOLD_FIRE
	await _h.wait_physics(5)
	_order(Command.Kind.MOVE, units, WEST_ROOM)
	var down_tick := -1
	var cleared_while_up := false
	for frame in 40 * TICKS:
		await tree.physics_frame
		if down_tick < 0 and not red.is_capable():
			down_tick = _lab.clock.tick
		cleared_while_up = cleared_while_up or (not _cleared.is_empty() and red.is_capable())
		if not _cleared.is_empty():
			break
	check(not cleared_while_up and down_tick >= 0 and _cleared == (["west"] as Array[String]) and _cleared_ticks[0] > down_tick,
		"CQB-03: con un rojo dentro no se despeja hasta abatirlo (abatido en %d, despejada en %s)" % [down_tick, _cleared_ticks])


func _check_without_clearing() -> void:
	var units := await _blues(2)
	_order(Command.Kind.MOVE, units, WEST_ROOM, {Command.SPRINT_PARAMETER: true})
	await _h.wait_physics(2)
	var clearing_sprint := false
	for unit in units:
		clearing_sprint = clearing_sprint or _lab.clearing.is_clearing(unit.entity_id)
	await _until_done(units, 15.0)
	check(not clearing_sprint and _cleared.is_empty(), "CQB-04: corriendo cruzan sin despejar")
	# De vuelta fuera y con «Despejar: no».
	_order(Command.Kind.MOVE, units, Vector3(-2.5, 0, -9), {Command.SPRINT_PARAMETER: true})
	await _until_done(units, 15.0)
	var squad := _lab.squads.squad_of(units[0].entity_id)
	_lab.squads.set_clear_rooms(squad.squad_id, false)
	_order(Command.Kind.MOVE, units, WEST_ROOM)
	await _h.wait_physics(2)
	var clearing_off := false
	for unit in units:
		clearing_off = clearing_off or _lab.clearing.is_clearing(unit.entity_id)
	await _until_done(units, 15.0)
	var inside := 0
	for unit in units:
		inside += 1 if _lab.building.room_at(unit.global_position) == "west" else 0
	check(not clearing_off and _cleared.is_empty() and inside == 2,
		"CQB-04: con «Despejar: no» cruzan sin despejar (%d dentro)" % inside)


func _check_stop() -> void:
	var units := await _blues(2)
	_order(Command.Kind.MOVE, units, WEST_ROOM)
	await _h.wait_physics(2 * TICKS)
	var was_clearing := _lab.clearing.is_clearing(units[0].entity_id)
	_order(Command.Kind.STOP, units, Vector3.ZERO)
	await _h.wait_physics(2)
	var still := false
	var ordered := false
	for unit in units:
		still = still or _lab.clearing.is_clearing(unit.entity_id)
		ordered = ordered or _lab.dispatcher.has_player_order(unit.entity_id)
	check(was_clearing and not still and not ordered, "CQB-05: STOP en mitad del despeje lo termina (despejaba: %s)" % was_clearing)


func _check_take_positions() -> void:
	var units := await _blues(2)
	_order(Command.Kind.OCCUPY_COVER_LINE, units, WEST_ROOM)
	await _until_done(units, 40.0)
	var posts := 0
	for unit in units:
		var held := _lab.cover.held_by(unit.entity_id)
		posts += 1 if held != null and _lab.building.room_at(held.position) == "west" else 0
	check(_cleared == (["west"] as Array[String]) and posts == 2,
		"CQB-06: con Ctrl despejan y después toman los puestos de las aberturas (%s, %d puestos)" % [_cleared, posts])


func _check_stack_forms(approach: String) -> void:
	var units := await _blues(4)
	var portal := _lab.building.portal("front")
	var outward := -(_lab.building.global_basis * portal.normal)
	var along := _lab.building.global_basis * portal.along()
	var center := _lab.building.portal_center("front")
	var offsets: Array = APPROACHES[approach]
	for i in units.size():
		var offset: Vector2 = offsets[i]
		units[i].global_position = center + along * offset.x + outward * offset.y
		units[i].velocity = Vector3.ZERO
	await _h.wait_physics(10)
	var timeouts := _lab.clearing.stack_timeouts
	_order(Command.Kind.MOVE, units, WEST_ROOM)
	for frame in 20 * TICKS:
		await tree.physics_frame
		if not _lab.clearing.describe(units[0].entity_id).contains("en fila") and frame > 2:
			break
	var seconds := _lab.clearing.last_stack_seconds
	check(_lab.clearing.stack_timeouts == timeouts and seconds <= MAX_STACK_SECONDS,
		"CQB-07: %s, la fila de cuatro se forma sin atascarse (%.1f s, %d agotadas)" % [approach, seconds,
			_lab.clearing.stack_timeouts - timeouts])
