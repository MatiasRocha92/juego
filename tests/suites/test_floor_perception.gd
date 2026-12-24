extends TestSuite

## JUG-074 (D262): vista y amenazas entre plantas, en casas generadas (LabProcedural) de 2 y 3
## plantas, no en una casa fija. La línea de vista es la de PerceptionService (`_has_sight`), sin
## el campo de visión (que depende de hacia dónde barre la mirada).
## - FP-01: desde una ventana de arriba se ve a un rojo en la calle, y él a él.
## - FP-02: el forjado tapa: desde arriba no se ve a uno de la planta de abajo, casi debajo.
## - FP-03: por el hueco de la escalera se ven el de arriba (pasado el final del tramo) y el de
##   abajo (antes del pie).
## - FP-04: amenazas probables (`SquadController._probable_threats`): las de las ventanas de arriba
##   en el suelo de fuera; el rellano tiene la de su escalera, en el pie del tramo.
## - FP-05: tomar posiciones (OCCUPY_COVER_LINE, Ctrl + clic derecho) en una habitación de arriba
##   con ventana, desde la calle: tres azules suben y todos sus puestos quedan en ella.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
## 2 plantas girada 90°, 3 plantas girada 180°, 3 plantas sin girar.
const SEEDS: Array[int] = [1, 23, 2026]
const STREET_DISTANCE: float = 10.0
const INSIDE_WINDOW: float = 0.9
const BELOW_OFFSET: float = 1.5
const STAIRS_MARGIN: float = 1.0
const UPPER_POSTS_SECONDS: int = 60

var _h: LabHarness
var _lab: LabProcedural
var _blue: Soldier
var _red: Soldier


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	for house_seed in SEEDS:
		LabProcedural.house_seed = house_seed
		_lab = await _h.open() as LabProcedural
		_blue = _lab.player_units[0]
		_red = _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, _lab.outside_front(12.0), Vector3.FORWARD, true)
		for unit in _lab.player_units:
			unit.health.invulnerable = true
		await _check_window()
		await _check_slab()
		await _check_stairs()
		_check_probable()
		await _check_upper_posts()
		await _h.close_lab()
	await _h.dispose()
	LabProcedural.house_seed = -1


## Pone a `unit` en `local` (de la casa), parado y mirando hacia `look_at_local`.
func _place(unit: Soldier, local: Vector3, look_at_local: Vector3) -> void:
	var building := _lab.building
	unit.global_position = building.to_global(local)
	unit.velocity = Vector3.ZERO
	unit.face(GroundMath.flat(building.to_global(look_at_local) - unit.global_position).normalized())


## Ve y es visto (en los dos sentidos) tras asentarse.
func _sight() -> Array[bool]:
	await _h.wait_physics(3)
	return [_lab.perception._has_sight(_blue, _red), _lab.perception._has_sight(_red, _blue)]


func _check_window() -> void:
	var window: HouseGenerator.WindowSpec = null
	for candidate in _lab.layout.windows:
		if candidate.center.y >= HouseGenerator.FLOOR_HEIGHT - 0.01:
			window = candidate
			break
	if window == null:
		check(false, "FP-01: %s: sin ventana arriba" % _lab.layout.describe())
		return
	var inside := window.center - window.normal * INSIDE_WINDOW
	var street := window.center + window.normal * STREET_DISTANCE
	street.y = 0.0
	_place(_blue, inside, street)
	_place(_red, street, inside)
	var seen := await _sight()
	check(seen[0] and seen[1],
		"FP-01: %s: desde la ventana %s (planta %d) ve al de la calle %s; él lo ve %s" % [_lab.layout.describe(), window.window_id,
			roundi(window.center.y / HouseGenerator.FLOOR_HEIGHT), seen[0], seen[1]])


func _check_slab() -> void:
	var room: HouseGenerator.RoomSpec = null
	for candidate in _lab.layout.rooms:
		if candidate.level == 1 and not candidate.is_hall:
			room = candidate
			break
	var center := Vector3(room.rect.get_center().x, HouseGenerator.FLOOR_HEIGHT, room.rect.get_center().y)
	var below := center + Vector3(BELOW_OFFSET, -HouseGenerator.FLOOR_HEIGHT, 0)
	_place(_blue, center, below)
	_place(_red, below, center)
	var seen := await _sight()
	check(not seen[0] and not seen[1] and _lab.building.level_at(_red.global_position) == 0,
		"FP-02: %s: el forjado tapa: desde %s no ve al de abajo (%s) ni él a él (%s)" % [_lab.layout.describe(), room.room_id,
			seen[0], seen[1]])


func _check_stairs() -> void:
	var stair: HouseGenerator.StairSpec = _lab.layout.stairs[0]
	var run_sign := signf(stair.top_z - stair.foot_z)
	var base := stair.level * HouseGenerator.FLOOR_HEIGHT
	var top := Vector3(stair.center_x(), base + HouseGenerator.FLOOR_HEIGHT, stair.top_z + run_sign * STAIRS_MARGIN)
	var foot := Vector3(stair.center_x(), base, stair.foot_z - run_sign * STAIRS_MARGIN)
	_place(_blue, top, foot)
	_place(_red, foot, top)
	var seen := await _sight()
	check(seen[0] and seen[1] and _lab.building.level_at(_blue.global_position) == stair.level + 1,
		"FP-03: %s: por la escalera %s, el de arriba ve al del pie %s y él a él %s" % [_lab.layout.describe(), stair.portal_id,
			seen[0], seen[1]])


func _check_probable() -> void:
	var building := _lab.building
	var floating: Array[String] = []
	var upper_windows := 0
	for room_id in building.room_ids():
		if building.room(room_id).level == 0:
			continue
		var openings := SquadController._probable_threats(building, room_id)
		for key: String in openings:
			if not key.begins_with("window:"):
				continue
			upper_windows += 1
			for threat: ThreatRecord in openings[key]:
				if absf(building.to_local(threat.last_position).y) > 0.01:
					floating.append(key)
	var stair: HouseGenerator.StairSpec = _lab.layout.stairs[0]
	var landing := "L%d_hall" % (stair.level + 1)
	var landing_threats := SquadController._probable_threats(building, landing)
	var stairs_key := "stairs:" + stair.portal_id
	var at_foot := false
	if landing_threats.has(stairs_key):
		var first: ThreatRecord = landing_threats[stairs_key][0]
		var local := building.to_local(first.last_position)
		at_foot = absf(local.y - stair.level * HouseGenerator.FLOOR_HEIGHT) < 0.01 and absf(local.z - stair.foot_z) < 0.01
	check(upper_windows > 0 and floating.is_empty() and at_foot,
		"FP-04: %s: %d ventanas de arriba, amenazas en el aire %s; el rellano %s vigila el pie de la escalera %s" % [
			_lab.layout.describe(), upper_windows, floating, landing, at_foot])


func _check_upper_posts() -> void:
	var building := _lab.building
	var room_id := ""
	for window in _lab.layout.windows:
		var candidate := building.room_at(building.to_global(window.center - window.normal * INSIDE_WINDOW + Vector3(0, 0.2, 0)))
		if building.room(candidate) != null and building.room(candidate).level >= 1 and not candidate.ends_with("_hall"):
			room_id = candidate
			break
	if room_id.is_empty():
		check(false, "FP-05: %s: sin habitación de arriba con ventana" % _lab.layout.describe())
		return
	# Sin enemigos a la vista: el rojo, bajo tierra y quieto.
	_red.global_position = Vector3(0, -30, 0)
	_red.process_mode = Node.PROCESS_MODE_DISABLED
	for unit in _lab.player_units:
		unit.memory.forget(_red.entity_id)
	var units: Array[Soldier] = [_lab.player_units[0], _lab.player_units[1],
		_lab.spawn_soldier(Lab.FACTION_ID, _lab.outside_front(4.0, 1.0), Vector3.FORWARD, true)]
	for i in 2:
		units[i].global_position = _lab.outside_front(4.0, -1.0 + i)
		units[i].velocity = Vector3.ZERO
	await _h.wait_physics(10)
	var room := building.room(room_id)
	var target := building.to_global(room.bounds.get_center() - Vector3(0, room.bounds.size.y * 0.5 - 0.2, 0))
	_lab.dispatcher.submit(_h.command(Command.Kind.OCCUPY_COVER_LINE, _h.ids_of(units), target))
	var frames := 0
	while frames < UPPER_POSTS_SECONDS * SimulationClock.TICKS_PER_SECOND:
		await tree.physics_frame
		frames += 1
		var still := frames > 2 * SimulationClock.TICKS_PER_SECOND
		for unit in units:
			still = still and not unit.locomotion.is_moving and not unit.locomotion.is_braking() \
				and _lab.cover.held_by(unit.entity_id) != null
		if still:
			break
	var rooms: Array[String] = []
	for unit in units:
		var held := _lab.cover.held_by(unit.entity_id)
		rooms.append(building.room_at(held.position) if held != null else "sin puesto")
	check(rooms.count(room_id) == units.size(),
		"FP-05: %s: puestos en %s (planta %d) desde la calle en %.1f s: %s" % [_lab.layout.describe(), room_id, room.level,
			float(frames) / SimulationClock.TICKS_PER_SECOND, rooms])
