extends TestSuite

## JUG-073 (D258): despeje repartido y puestos al momento, en LabTwoStorey (pasillo con escalera y
## cuatro habitaciones a sus lados; arriba rellano y tres habitaciones). Desde JUG-075 (D259) el
## despeje sube por la escalera: la orden despeja las 9 habitaciones de las dos plantas.
## - SC-01: cuatro azules, «Entrada táctica» de la casa: despejan las cinco habitaciones de abajo
##   (a tiempo, como en JUG-073), luego las cuatro de arriba, y la orden termina con todos dentro;
##   JUG-078 (D265): y después defendiendo la casa (cada uno quieto en su puesto).
## - SC-02: ya dentro se reparten: llega a haber dos habitaciones despejándose a la vez, cada una
##   por un equipo de al menos dos.
## - SC-03: no se estorban: poco tiempo atascados (con orden de andar, pero casi parados; patear
##   una puerta no cuenta) y ninguna fila agota su tiempo.
## - SC-04: las filas de dentro se forman deprisa: los puestos se deciden al llegar a la puerta,
##   con quien está más cerca y del lado por el que llegan.
## - SC-05: con tres no se reparten (equipos de dos como poco).
## - SC-06: entrada agresiva con cuatro (granadas en cada puerta): se reparten igual, despejan las
##   9 y ninguna granada alcanza a un azul (tampoco a los del otro equipo, aunque llegue después de
##   planearla: JUG-075).

const SCENE: PackedScene = preload("res://content/maps/labs/lab_two_storey.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const HALL: Vector3 = Vector3(-0.7, 0.0, 0.0)
const EXTRA_SPAWNS: Array[Vector3] = [Vector3(-4.5, 0, -9), Vector3(-0.5, 0, -10)]
const GROUND_ROOMS: Array[String] = ["hall", "kitchen", "living", "workshop", "bedroom"]
const ALL_ROOMS: int = 9
## Con orden de andar y a menos de esto, está atascado (m/s).
const STALL_SPEED: float = 0.25
const MAX_SECONDS: float = 150.0
## Límites de SC-03 y SC-04.
## Antes de JUG-073 (logs/jug073/jug073_baseline.log): cuatro, 74,7 s y 20,9 s atascados con dos filas
## agotadas; tres, 55,2 s.
## JUG-075 (logs/jug075): la planta baja sigue con el límite de JUG-073 (45 s con cuatro); la casa
## entera, medida al terminar (salen de arriba al pasillo de abajo, el destino de la orden).
const MAX_STALLED_SECONDS: float = 8.0
const MAX_INTERIOR_STACK_SECONDS: float = 5.0
const MAX_STAIRS_STACK_SECONDS: float = 10.0
## Arriba el equipo puede venir por el rellano (1,5 m de ancho) desde el otro extremo.
const MAX_UPPER_STACK_SECONDS: float = 7.0
## Arriba y bajando al final se va en fila de a uno por un pasillo de 0,57 m junto a la escalera.
const MAX_HOUSE_STALLED_SECONDS: float = 20.0
const MAX_FOUR_SECONDS: float = 45.0
const MAX_FOUR_HOUSE_SECONDS: float = 80.0
const MAX_THREE_HOUSE_SECONDS: float = 90.0
const MAX_AGGRESSIVE_SECONDS: float = 140.0

var _h: LabHarness
var _lab: LabTwoStorey
var _cleared: Array[String] = []
var _cleared_at: Array[float] = []
var _frames: int = 0


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	await _open()
	await _check_four()
	await _h.close_lab()
	await _open()
	await _check_three()
	await _h.close_lab()
	await _open()
	await _check_aggressive()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open() as LabTwoStorey
	_h.overview_camera()
	_cleared.clear()
	_cleared_at.clear()
	_lab.clearing.room_cleared.connect(func(_command_id: String, _building: Building, room_id: String) -> void:
		_cleared.append(room_id)
		_cleared_at.append(float(_frames) / TICKS))


## Cuándo quedó despejada la última habitación de la planta baja (s; INF si falta alguna).
func _ground_seconds() -> float:
	var latest := 0.0
	for room_id in GROUND_ROOMS:
		var at := _cleared.find(room_id)
		if at < 0:
			return INF
		latest = maxf(latest, _cleared_at[at])
	return latest


func _blues(count: int) -> Array[Soldier]:
	var units: Array[Soldier] = [_lab.player_units[0], _lab.player_units[1]]
	for i in range(2, count):
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, EXTRA_SPAWNS[i - 2], Vector3.BACK))
	await _h.wait_physics(10)
	for unit in units:
		unit.health.invulnerable = true
	return units


## Da la orden y la sigue hasta que termina: {seconds, stalled, parallel, teams_min, done}.
func _clear_house(units: Array[Soldier], mode: String = Command.CLEAR_TACTICAL) -> Dictionary:
	var command := _h.command(Command.Kind.MOVE, _h.ids_of(units), HALL)
	command.parameters = {Command.CLEAR_PARAMETER: mode}
	var result := _lab.dispatcher.submit(command)
	var stalled := 0
	var stalled_ground := 0
	var parallel := 0
	var smallest := 99
	var previous: Dictionary = {}
	var frames := 0
	_frames = 0
	var done := false
	while frames < roundi(MAX_SECONDS * TICKS):
		await tree.physics_frame
		frames += 1
		_frames = frames
		var busy := false
		for unit in units:
			busy = busy or _lab.dispatcher.has_player_order(unit.entity_id)
			var last: Vector3 = previous.get(unit.entity_id, unit.global_position)
			var speed := GroundMath.flat_distance(unit.global_position, last) * TICKS
			previous[unit.entity_id] = unit.global_position
			# Patear una puerta cerrada (`held`) no es estorbarse.
			if unit.locomotion.is_moving and not unit.locomotion.held and speed < STALL_SPEED \
					and _lab.clearing.is_clearing(unit.entity_id):
				stalled += 1
				stalled_ground += 1 if not _ground_seconds() < INF else 0
		if _lab.clearing.has_method("active_teams"):
			var teams: Array = _lab.clearing.call("active_teams", command.command_id)
			parallel = maxi(parallel, teams.size())
			if teams.size() >= 2:
				for team: Dictionary in teams:
					smallest = mini(smallest, int(team["size"]))
		if not busy:
			done = true
			break
	return {"accepted": result.accepted_actor_ids.size(), "seconds": float(frames) / TICKS,
		"stalled": float(stalled) / TICKS, "stalled_ground": float(stalled_ground) / TICKS, "parallel": parallel, "smallest": smallest, "done": done}


func _check_four() -> void:
	var units := await _blues(4)
	var report := await _clear_house(units)
	# JUG-078 (D265): al terminar, a defender la casa (antes: todos abajo, agrupados en el destino).
	var arrived := await _h.wait_defending(units, _lab.building)
	var ground := _ground_seconds()
	check(report["done"] and _distinct(_cleared) == ALL_ROOMS and arrived == units.size() and ground <= MAX_FOUR_SECONDS
			and report["seconds"] <= MAX_FOUR_HOUSE_SECONDS,
		"SC-01: cuatro despejan la planta baja en %.1f s (máx. %.0f) y la casa en %.1f s (máx. %.0f; %s; %d defendiendo la casa al terminar)" % [
			ground, MAX_FOUR_SECONDS, report["seconds"], MAX_FOUR_HOUSE_SECONDS, _cleared, arrived])
	check(report["parallel"] >= 2 and report["smallest"] >= 2,
		"SC-02: se reparten: hasta %d habitaciones a la vez, equipos de %d o más" % [report["parallel"], report["smallest"]])
	check(report["stalled_ground"] <= MAX_STALLED_SECONDS and report["stalled"] <= MAX_HOUSE_STALLED_SECONDS
			and _lab.clearing.stack_timeouts == 0,
		"SC-03: atascados %.1f s en la planta baja (máx. %.1f) y %.1f s en toda la casa (máx. %.1f), filas agotadas %d" % [
			report["stalled_ground"], MAX_STALLED_SECONDS, report["stalled"], MAX_HOUSE_STALLED_SECONDS, _lab.clearing.stack_timeouts])
	var ground_stack := 0.0
	var upper := 0.0
	for room_id: String in _lab.clearing.interior_stack_by_room:
		var seconds: float = _lab.clearing.interior_stack_by_room[room_id]
		if _lab.building.room(room_id).level == 0:
			ground_stack = maxf(ground_stack, seconds)
		else:
			upper = maxf(upper, seconds)
	var stairs: float = _lab.clearing.max_stairs_stack_seconds
	check(ground_stack > 0.0 and ground_stack <= MAX_INTERIOR_STACK_SECONDS and upper > 0.0 and upper <= MAX_UPPER_STACK_SECONDS
			and stairs > 0.0 and stairs <= MAX_STAIRS_STACK_SECONDS,
		"SC-04: la fila más lenta de dentro se forma abajo en %.1f s (máx. %.1f), arriba en %.1f s (máx. %.1f) y en la escalera en %.1f s (máx. %.1f) (%s)" % [
			ground_stack, MAX_INTERIOR_STACK_SECONDS, upper, MAX_UPPER_STACK_SECONDS, stairs, MAX_STAIRS_STACK_SECONDS,
			_lab.clearing.interior_stack_by_room])


func _check_three() -> void:
	var units := await _blues(3)
	var report := await _clear_house(units)
	check(report["done"] and report["parallel"] == 1 and _distinct(_cleared) == ALL_ROOMS
			and report["seconds"] <= MAX_THREE_HOUSE_SECONDS,
		"SC-05: con tres no se reparten (hasta %d a la vez) y despejan %d habitaciones en %.1f s (máx. %.0f; planta baja en %.1f s)" % [
			report["parallel"], _distinct(_cleared), report["seconds"], MAX_THREE_HOUSE_SECONDS, _ground_seconds()])


func _check_aggressive() -> void:
	var units := await _blues(4)
	var hits := [0]
	var grenades := 0
	for unit in units:
		unit.health.invulnerable = false
		grenades += unit.grenades
		var hurt := unit
		unit.health.hit_taken.connect(func(event: DamageEvent) -> void:
			hits[0] += 1
			print("  [SC] %s alcanzado por %s (%s, %.1f) en %s, impacto %s, moviéndose %s; %s" % [hurt.entity_id, event.source_id,
				event.damage_type, event.amount, hurt.global_position.snappedf(0.01), event.impact_position.snappedf(0.01),
				hurt.locomotion.is_moving, _lab.clearing.describe(hurt.entity_id)]))
	var report := await _clear_house(units, Command.CLEAR_AGGRESSIVE)
	var thrown := grenades
	for unit in units:
		thrown -= unit.grenades
	check(report["done"] and report["parallel"] >= 2 and _distinct(_cleared) == ALL_ROOMS and thrown > 0 and hits[0] == 0
			and report["seconds"] <= MAX_AGGRESSIVE_SECONDS,
		"SC-06: agresiva: %d habitaciones en %.1f s (máx. %.0f), hasta %d a la vez, %d granadas, %d impactos en azules" % [
			_distinct(_cleared), report["seconds"], MAX_AGGRESSIVE_SECONDS, report["parallel"], thrown, hits[0]])


static func _distinct(rooms: Array[String]) -> int:
	var seen := {}
	for room_id in rooms:
		seen[room_id] = true
	return seen.size()
