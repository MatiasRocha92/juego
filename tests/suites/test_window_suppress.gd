extends TestSuite

## JUG-064 (D248): el apoyo suprime por la ventana desde la pared, asomándose por el canto, no
## plantado delante de ella. En LabHouse, entrada táctica con seis y «Apoyo: supresión» (dos del
## apoyo), mientras suprimen la habitación este por la ventana del sur:
## - WS-01: los dos están pegados a la pared (a ≤ WALL_NEAR de su línea media), fuera del ancho de
##   la ventana y uno a cada lado (antes, 3,5 m delante de ella).
## - WS-02: solo disparan asomados (Lean inclinado) y cada bala entra en la habitación: acaba
##   dentro o pasa por el hueco (ninguna da en la fachada); disparan al menos MIN_SHOTS antes de
##   que entre nadie en la este.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const EAST_ROOM: Vector3 = Vector3(2.5, 0, 0.0)
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5),
	Vector3(1, 0, -11), Vector3(-3, 0, -12)]
const CLEAR_SECONDS: float = 60.0
const WALL_NEAR: float = 0.9
const MIN_SHOTS: int = 5

var _h: LabHarness
var _lab: LabHouse


func run() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	_lab = await _h.open() as LabHouse
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	var units: Array[Soldier] = []
	for i in SPAWNS.size():
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, SPAWNS[i], Vector3.BACK))
	for unit in _lab.player_units:
		if not units.has(unit):
			unit.global_position += Vector3(-15, 0, 0)
	await _h.wait_physics(10)
	for unit in units:
		unit.health.invulnerable = true
		_lab.squads.set_entry_support(_lab.squads.squad_of(unit.entity_id).squad_id, Squad.SUPPORT_SUPPRESS)
	var building := _lab.building
	var window := building.window("south_window")
	var center := building.to_global(window.center)
	var along := (building.global_basis * window.along()).normalized()
	var outward := (building.global_basis * window.outward_from("east")).normalized()
	var east_entered := {"done": false}
	var shots := {"inside": 0, "facade": 0, "straight": 0, "detail": []}
	for unit in units:
		unit.shot_fired.connect(func(from: Vector3, to: Vector3) -> void:
			if not _lab.clearing.is_supporting(unit.entity_id) or east_entered["done"]:
				return
			if not unit.lean.is_leaned():
				shots["straight"] += 1
			# Dentro: donde acaba la bala o, si sigue, el punto donde cruza la ventana está en su hueco.
			var into := (to - from).dot(-outward)
			var crossing := from + (to - from) * clampf((from - center).dot(outward) / maxf(into, 0.001), 0.0, 1.0)
			var offset := crossing - center
			var through := absf(offset.dot(along)) <= window.width * 0.5 and offset.y >= window.sill_height - 0.05 \
				and offset.y <= window.top_height + 0.05
			if building.room_at(to - (to - from).normalized() * 0.05) == "east" or through:
				shots["inside"] += 1
			else:
				shots["facade"] += 1
				if (shots["detail"] as Array).size() < 3:
					(shots["detail"] as Array).append("%s→%s" % [from, to]))
	var command := _h.command(Command.Kind.MOVE, _h.ids_of(units), EAST_ROOM)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_TACTICAL}
	_lab.dispatcher.submit(command)
	var positions := {}
	for frame in roundi(CLEAR_SECONDS * TICKS):
		await tree.physics_frame
		for unit in units:
			if not _lab.clearing.is_supporting(unit.entity_id) and building.room_at(unit.global_position) == "east":
				east_entered["done"] = true
			if _lab.clearing.is_supporting(unit.entity_id) and unit.fire_control.is_suppressing and not east_entered["done"]:
				positions[unit.entity_id] = unit.global_position
		if east_entered["done"]:
			break
	var placed := 0
	var sides := {}
	var where: Array[String] = []
	for entity_id: String in positions:
		var offset: Vector3 = positions[entity_id] - center
		var off_wall := absf(GroundMath.flat(offset).dot(outward))
		var beside := absf(offset.dot(along))
		where.append("%s: %.2f m de la pared, %.2f m del centro" % [entity_id, off_wall, beside])
		if off_wall <= WALL_NEAR and beside >= window.width * 0.5:
			placed += 1
			sides[signf(offset.dot(along))] = true
	check(positions.size() == 2 and placed == 2 and sides.size() == 2,
		"WS-01: suprimen %d, pegados a la pared y fuera del ancho de la ventana %d, a %d lados (%s)" % [
			positions.size(), placed, sides.size(), where])
	check(shots["inside"] >= MIN_SHOTS and shots["facade"] == 0 and shots["straight"] == 0,
		"WS-02: antes de entrar, %d balas por la ventana, %d contra la fachada %s y %d sin asomarse" % [
			shots["inside"], shots["facade"], shots["detail"], shots["straight"]])
	await _h.dispose()
