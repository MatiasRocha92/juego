extends TestSuite

## JUG-085 (D272): en la entrada agresiva, la IA decide dónde lanzar granada. Casas generadas; cuatro
## azules (invulnerables) despejan hasta la planta más alta, como PRC-02.
## - AF-01: sin enemigos ni nada oído, solo se lanza por las escaleras (como mucho una por tramo);
##   antes caía una en cada habitación.
## - AF-02: si oyen ruido en una habitación de la planta baja (zona oída en su memoria, repetida cada
##   NOISE_SECONDS mientras no la despejan), deciden lanzarle una granada antes de entrar
##   (`RoomClearing.suspected_rooms`; si no hay vuelo limpio ni dónde cubrirse, entran sin ella,
##   como siempre desde D229) y ninguna a otra habitación.
## - AF-03: el despeje agresivo sin enemigos es más rápido que antes (máx. MAX_SECONDS_PER_ROOM
##   por habitación; antes, 11,3 s de media en estas casas, `logs/jug085/measure0.log`).

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const SEEDS: Array[int] = [1, 2026, 31337]
const MAX_SECONDS: float = 240.0
const NOISE_SECONDS: float = 2.0
const MAX_SECONDS_PER_ROOM: float = 9.0

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	var quiet: Array[String] = []
	var quiet_ok := true
	var seconds := 0.0
	var rooms := 0
	var noisy: Array[String] = []
	var noisy_ok := true
	for house_seed in SEEDS:
		var a := await _case(house_seed, false)
		quiet.append("semilla %d: %d granadas para %d tramos, %.1f s, %d habitaciones" % [house_seed, a["thrown"], a["flights"], a["seconds"], a["rooms"]])
		quiet_ok = quiet_ok and a["done"] and a["thrown"] <= a["flights"] and a["suspected"].is_empty()
		seconds += a["seconds"]
		rooms += a["rooms"]
		var b := await _case(house_seed, true)
		noisy.append("semilla %d: ruido en %s, granada decidida en %s, lanzada allí %s" % [house_seed, b["noisy_room"], b["suspected"],
			b["hit_noisy"]])
		noisy_ok = noisy_ok and b["suspected"] == [b["noisy_room"]]
	await _h.dispose()
	LabProcedural.house_seed = -1
	check(quiet_ok, "AF-01: sin enemigos, granadas solo por las escaleras (%s)" % [quiet])
	check(noisy_ok, "AF-02: con ruido en una habitación, le lanzan una granada (%s)" % [noisy])
	check(seconds / maxf(rooms, 1) <= MAX_SECONDS_PER_ROOM,
		"AF-03: agresiva sin enemigos en %.1f s por habitación (máx. %.1f; antes 11,3)" % [seconds / maxf(rooms, 1), MAX_SECONDS_PER_ROOM])


func _case(house_seed: int, noise: bool) -> Dictionary:
	LabProcedural.house_seed = house_seed
	var lab := await _h.open() as LabProcedural
	var building := lab.building
	var units: Array[Soldier] = [lab.player_units[0], lab.player_units[1]]
	for i in 2:
		units.append(lab.spawn_soldier(Lab.FACTION_ID, lab.outside_front(LabProcedural.SPAWN_DISTANCE + 1.6 + floori(i / 2.0) * 1.6,
			-0.9 if i % 2 == 0 else 0.9), building.global_basis * Vector3.BACK, true))
	await _h.wait_physics(10)
	var ids: Array[String] = []
	for unit in units:
		unit.health.invulnerable = true
		ids.append(unit.entity_id)
	var flights := 0
	for portal_id in building.portal_ids():
		if building.portal(portal_id).kind == Building.PortalKind.STAIRS:
			flights += 1
	var top := building.top_level()
	var target_room := ""
	var noisy_room := ""
	for room_id in building.room_ids():
		if building.room(room_id).level == top and (target_room.is_empty() or not room_id.ends_with("_hall")):
			target_room = room_id
		if building.room(room_id).level == 0 and not room_id.ends_with("_hall") and noisy_room.is_empty():
			noisy_room = room_id
	var noise_point := building.to_global(building.room(noisy_room).bounds.get_center())
	var targets: Array[String] = []
	var on_thrown := func(_grenade_id: String, _thrower_id: String, target: Vector3) -> void:
		targets.append(building.room_at(target))
	lab.grenades.thrown.connect(on_thrown)
	var thrown_before := lab.grenades.thrown_count
	var target := CommandInput.entry_target(building, building.to_global(building.room(target_room).bounds.get_center()))
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, target)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_AGGRESSIVE}
	lab.dispatcher.submit(command)
	var frames := 0
	var done := false
	while frames < roundi(MAX_SECONDS * SimulationClock.TICKS_PER_SECOND):
		await tree.physics_frame
		frames += 1
		if noise and frames % roundi(NOISE_SECONDS * SimulationClock.TICKS_PER_SECOND) == 1 and not targets.has(noisy_room):
			for unit in units:
				unit.memory.hear(noise_point, 1.0, lab.clock.tick)
		var busy := false
		for unit in units:
			busy = busy or lab.clearing.is_clearing(unit.entity_id)
		if not busy and frames > SimulationClock.TICKS_PER_SECOND:
			done = true
			break
	var result := {"done": done, "thrown": lab.grenades.thrown_count - thrown_before, "flights": flights,
		"seconds": float(frames) / SimulationClock.TICKS_PER_SECOND, "rooms": building.room_ids().size(),
		"noisy_room": noisy_room, "hit_noisy": targets.has(noisy_room), "suspected": lab.clearing.suspected_rooms.duplicate()}
	await _h.close_lab()
	return result
