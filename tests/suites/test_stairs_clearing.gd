extends TestSuite

## JUG-075 (D259): el despeje recorre toda la casa por la escalera (LabTwoStorey), sin
## micromanejo: una sola «Entrada táctica».
## - ST-01: desde fuera, con destino la habitación este de arriba: despejan las 9 habitaciones
##   (la escalera, después de toda la planta baja). JUG-078 (D265): después la defienden (antes:
##   todos en la habitación de destino).
## - ST-02: desde el rellano, con destino el dormitorio de abajo: primero la planta alta, luego
##   bajan por la escalera y despejan la baja; después la defienden (antes: todos abajo).
## - ST-03: en la escalera nadie espera en los peldaños de arriba (taparía a los que suben) y la
##   fila de la escalera se forma sin agotar su tiempo.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_two_storey.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const EXTRA_SPAWNS: Array[Vector3] = [Vector3(-4.5, 0, -9), Vector3(-0.5, 0, -10)]
const UPPER_ROOMS: Array[String] = ["landing", "upper_sw", "upper_nw", "upper_east"]
const ALL_ROOMS: int = 9
const MAX_SECONDS: float = 150.0
## Medido en JUG-075 (logs/jug075): subiendo, 52–60 s; bajando, ~53 s.
const MAX_UP_SECONDS: float = 80.0
const MAX_DOWN_SECONDS: float = 80.0

var _h: LabHarness
var _lab: LabTwoStorey
var _cleared: Array[String] = []
var _upper_waits: int = 0


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	await _open()
	await _check_up()
	await _h.close_lab()
	await _open()
	await _check_down()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open() as LabTwoStorey
	_h.overview_camera()
	_cleared.clear()
	_upper_waits = 0
	_lab.clearing.room_cleared.connect(func(_command_id: String, _building: Building, room_id: String) -> void:
		_cleared.append(room_id))


func _blues() -> Array[Soldier]:
	var units: Array[Soldier] = [_lab.player_units[0], _lab.player_units[1]]
	for spawn in EXTRA_SPAWNS:
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, spawn, Vector3.BACK))
	await _h.wait_physics(10)
	for unit in units:
		unit.health.invulnerable = true
	return units


## Da la «Entrada táctica» hacia `local_target` (local al edificio) y la sigue: {seconds, done}.
func _clear(units: Array[Soldier], local_target: Vector3) -> Dictionary:
	var target := CommandInput.entry_target(_lab.building, _lab.building.to_global(local_target))
	var command := _h.command(Command.Kind.MOVE, _h.ids_of(units), target)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_TACTICAL}
	var result := _lab.dispatcher.submit(command)
	var frames := 0
	var done := false
	while frames < roundi(MAX_SECONDS * TICKS):
		await tree.physics_frame
		frames += 1
		var busy := false
		for unit in units:
			busy = busy or _lab.dispatcher.has_player_order(unit.entity_id)
			# Parado en los peldaños de arriba mientras despejan (no al pasar por ellos).
			if _lab.clearing.is_clearing(unit.entity_id) and not unit.locomotion.is_moving \
					and RoomClearing._on_upper_steps(_lab.building, unit.global_position):
				_upper_waits += 1
		if not busy:
			done = true
			break
	return {"accepted": result.accepted_actor_ids.size(), "seconds": float(frames) / TICKS, "done": done}


func _check_up() -> void:
	var units := await _blues()
	var timeouts := _lab.clearing.stack_timeouts
	var report := await _clear(units, Vector3(4.0, 3.2, 1.0))
	# JUG-078 (D265): al terminar, a defender la casa (antes: todos en la habitación de destino).
	var there := await _h.wait_defending(units, _lab.building)
	var landing := _cleared.find("landing")
	var ground_first := landing >= 0
	for room_id in _cleared.slice(0, maxi(landing, 0)):
		ground_first = ground_first and not UPPER_ROOMS.has(room_id)
	check(report["done"] and _distinct(_cleared) == ALL_ROOMS and ground_first and there == units.size()
			and report["seconds"] <= MAX_UP_SECONDS,
		"ST-01: subiendo despejan %d habitaciones en %.1f s (máx. %.0f; %s); %d defendiendo la casa" % [
			_distinct(_cleared), report["seconds"], MAX_UP_SECONDS, _cleared, there])
	check(_upper_waits == 0 and _lab.clearing.stack_timeouts - timeouts <= 1 and _lab.clearing.max_stairs_stack_seconds > 0.0,
		"ST-03: subiendo, nadie espera en lo alto de la escalera (%.1f s) y la fila de la escalera tarda %.1f s (filas agotadas %d)" % [
			float(_upper_waits) / TICKS, _lab.clearing.max_stairs_stack_seconds, _lab.clearing.stack_timeouts - timeouts])


func _check_down() -> void:
	var units := await _blues()
	for i in units.size():
		units[i].global_position = _lab.building.to_global(Vector3(-0.7, 3.0, -1.5 + i * 0.9))
	await _h.wait_physics(20)
	var report := await _clear(units, Vector3(4.0, 0.2, 1.0))
	# JUG-078 (D265): al terminar, a defender la casa (antes: todos abajo).
	var below := await _h.wait_defending(units, _lab.building)
	var hall := _cleared.find("hall")
	var upper_first := hall >= 0
	for room_id in UPPER_ROOMS:
		var at := _cleared.find(room_id)
		upper_first = upper_first and (at < 0 or at < hall)
	check(report["done"] and _distinct(_cleared) >= ALL_ROOMS - 1 and _cleared.has("bedroom") and upper_first
			and below == units.size() and report["seconds"] <= MAX_DOWN_SECONDS,
		"ST-02: bajando despejan %d habitaciones en %.1f s (máx. %.0f; %s); %d defendiendo la casa al terminar" % [
			_distinct(_cleared), report["seconds"], MAX_DOWN_SECONDS, _cleared, below])


static func _distinct(rooms: Array[String]) -> int:
	var seen := {}
	for room_id in rooms:
		seen[room_id] = true
	return seen.size()
