extends SceneTree

## JUG-085: en qué se va el tiempo de un despeje. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/measure_clearing.gd [-- semilla... modo=tactical|aggressive]
## Por semilla y modo: cuatro azules (invulnerables, sin enemigos) entran con «Entrada táctica» o
## «agresiva» hasta la planta más alta, como PRC-01/02. Se mide hasta que nadie despeja (o
## MAX_SECONDS): el tiempo total, el de cada actividad (`RoomClearing.describe`, en segundos de
## soldado: cuatro esperando 1 s suman 4 s) y cuánto de él están quietos (sin avanzar).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const SEEDS: Array[int] = [1, 23, 2026, 7, 31337]
const MAX_SECONDS: int = 300
const STILL_SPEED: float = 0.3
const TICKS: int = SimulationClock.TICKS_PER_SECOND


func _initialize() -> void:
	_run()


func _run() -> void:
	var seeds: Array[int] = []
	var modes: Array[String] = [Command.CLEAR_TACTICAL, Command.CLEAR_AGGRESSIVE]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("modo="):
			modes = [arg.substr(5)] as Array[String]
		else:
			seeds.append(int(arg))
	if seeds.is_empty():
		seeds = SEEDS
	var totals := {}
	for mode in modes:
		var activity := {}
		var still := {}
		var seconds := 0.0
		var rooms := 0
		for house_seed in seeds:
			var result: Dictionary = await _measure(house_seed, mode, activity, still)
			seconds += result["seconds"]
			rooms += result["rooms"]
		totals[mode] = seconds
		print("[DESP] %s: %.1f s para %d habitaciones (%.1f s por habitación)" % [mode, seconds, rooms, seconds / maxf(rooms, 1)])
		var keys := activity.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return float(activity[a]) > float(activity[b]))
		for key: String in keys:
			print("[DESP]   %-55s %7.1f s de soldado (quietos %5.1f s)" % [key, float(activity[key]) / TICKS, float(still.get(key, 0)) / TICKS])
	LabProcedural.house_seed = -1
	quit()


func _measure(house_seed: int, mode: String, activity: Dictionary, still: Dictionary) -> Dictionary:
	LabProcedural.house_seed = house_seed
	var lab: LabProcedural = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	var building := lab.building
	var units: Array[Soldier] = [lab.player_units[0], lab.player_units[1]]
	for i in 2:
		units.append(lab.spawn_soldier(Lab.FACTION_ID, lab.outside_front(LabProcedural.SPAWN_DISTANCE + 1.6 + floori(i / 2.0) * 1.6,
			-0.9 if i % 2 == 0 else 0.9), building.global_basis * Vector3.BACK))
	for i in 10:
		await physics_frame
	var ids: Array[String] = []
	for unit in units:
		unit.health.invulnerable = true
		ids.append(unit.entity_id)
	var top := building.top_level()
	var target_room := ""
	for room_id in building.room_ids():
		if building.room(room_id).level == top and (target_room.is_empty() or not room_id.ends_with("_hall")):
			target_room = room_id
	var target := CommandInput.entry_target(building, building.to_global(building.room(target_room).bounds.get_center()))
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, target)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: mode}
	lab.dispatcher.submit(command)
	var previous := {}
	var frames := 0
	while frames < MAX_SECONDS * TICKS:
		await physics_frame
		frames += 1
		var clearing := false
		for unit in units:
			var last: Vector3 = previous.get(unit.entity_id, unit.global_position)
			var speed := unit.global_position.distance_to(last) * TICKS
			previous[unit.entity_id] = unit.global_position
			if not lab.clearing.is_clearing(unit.entity_id):
				continue
			clearing = true
			var doing := lab.clearing.describe(unit.entity_id)
			doing = doing.substr(doing.find(": ") + 2) if doing.find(": ") >= 0 else "yendo al destino"
			activity[doing] = int(activity.get(doing, 0)) + 1
			if speed < STILL_SPEED:
				still[doing] = int(still.get(doing, 0)) + 1
		if not clearing and frames > TICKS:
			break
	var rooms := building.room_ids().size()
	print("[DESP] semilla %d, %s: %.1f s, %d habitaciones" % [house_seed, mode, float(frames) / TICKS, rooms])
	lab.queue_free()
	await process_frame
	await process_frame
	return {"seconds": float(frames) / TICKS, "rooms": rooms}
