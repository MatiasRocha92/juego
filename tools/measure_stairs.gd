extends SceneTree

## JUG-078 (D265): cuánto se estorban en las escaleras de las casas generadas. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/measure_stairs.gd [-- semilla...]
## Por semilla: cuatro azules (invulnerables, sin enemigos) con «Entrada táctica» hacia la planta más
## alta; se sigue hasta que todos están quietos en su puesto de defensa (o MAX_SECONDS). Cada
## fotograma, quien está en la escalera, quiere andar y apenas avanza (STALL_SPEED) suma tiempo de
## atasco; cada segundo seguido de atasco se escribe con quién tiene cerca y qué hace.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const SEEDS: Array[int] = [1, 23, 2026, 7, 31337]
const MAX_SECONDS: int = 260
const STALL_SPEED: float = 0.3
const NEAR: float = 1.2
const TICKS: int = SimulationClock.TICKS_PER_SECOND

## Cuántos azules (n=<cuántos> en los argumentos; 4 por omisión).
var blues: int = 4


func _initialize() -> void:
	_run()


func _run() -> void:
	var seeds: Array[int] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("n="):
			blues = int(arg.substr(2))
		else:
			seeds.append(int(arg))
	if seeds.is_empty():
		seeds = SEEDS
	var total := 0.0
	for house_seed in seeds:
		total += await _measure(house_seed)
	print("[ESC] total atasco en escaleras: %.1f s" % total)
	LabProcedural.house_seed = -1
	quit()


func _measure(house_seed: int) -> float:
	LabProcedural.house_seed = house_seed
	var lab: LabProcedural = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	var building := lab.building
	var units: Array[Soldier] = [lab.player_units[0], lab.player_units[1]]
	for i in blues - 2:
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
	var room := building.room(target_room)
	var target := CommandInput.entry_target(building, building.to_global(room.bounds.get_center()))
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, target)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_TACTICAL}
	lab.dispatcher.submit(command)
	var stalled := {}
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS:
			print("[ESC] escalera %s: pie %s, arriba %s, ancho %.2f, %s" % [portal_id, portal.center, portal.top, portal.width, portal.sides])
	var stall_frames := 0
	var defense_stall_frames := 0
	var previous := {}
	var gave := {}
	for unit in units:
		gave[unit.entity_id] = unit.locomotion.gave_way
	var still_frames := 0
	var frames := 0
	var cleared_at := -1
	while frames < MAX_SECONDS * TICKS:
		await physics_frame
		frames += 1
		var all_still := true
		var clearing := false
		for unit in units:
			clearing = clearing or lab.clearing.is_clearing(unit.entity_id)
			var last: Vector3 = previous.get(unit.entity_id, unit.global_position)
			var speed := unit.global_position.distance_to(last) * TICKS
			previous[unit.entity_id] = unit.global_position
			var moving := unit.locomotion.is_moving or unit.has_active_order()
			all_still = all_still and not moving and speed < 0.05
			var on_stairs := RoomClearing._on_stairs(building, unit.global_position)
			var stuck := on_stairs and unit.locomotion.is_moving and not unit.locomotion.held and speed < STALL_SPEED
			stalled[unit.entity_id] = int(stalled.get(unit.entity_id, 0)) + 1 if stuck else 0
			if stuck:
				stall_frames += 1
				if not lab.clearing.is_clearing(unit.entity_id):
					defense_stall_frames += 1
			if stuck and int(stalled[unit.entity_id]) % TICKS == 0:
				var near: Array[String] = []
				for other in units:
					if other != unit and GroundMath.flat_distance(other.global_position, unit.global_position) < NEAR:
						near.append("%s(%s, %s hacia %s, sale %s, %s)" % [other.entity_id, building.to_local(other.global_position).snappedf(0.01),
							"anda" if other.locomotion.is_moving else "quieto", building.to_local(other.locomotion.target).snappedf(0.01),
							RoomClearing.blocks_stairs_exit(building, other.global_position),
							lab.clearing.describe(other.entity_id) if lab.clearing.is_clearing(other.entity_id) else "orden %s" % lab.dispatcher.order_issuer(other.entity_id)])
				print("[ESC] %d: %.0f s %s atascado %d s en la escalera en %s hacia %s; %s; cerca %s" % [house_seed, float(frames) / TICKS,
					unit.entity_id, int(stalled[unit.entity_id]) / TICKS, building.to_local(unit.global_position).snappedf(0.01),
					building.to_local(unit.locomotion.target).snappedf(0.01),
					lab.clearing.describe(unit.entity_id) if lab.clearing.is_clearing(unit.entity_id) else "orden %s" % lab.dispatcher.order_issuer(unit.entity_id),
					near])
		if not clearing and cleared_at < 0:
			cleared_at = frames
		still_frames = still_frames + 1 if all_still and not clearing else 0
		if still_frames >= 3 * TICKS:
			break
	# Si no se quedaron quietos: quién se mueve y por qué.
	if still_frames < 3 * TICKS:
		for unit in units:
			var held_post := lab.cover.held_by(unit.entity_id)
			print("[ESC]   %s en %s: anda %s hacia %s, orden %s, asomado %s, puesto %s, vigila %s" % [unit.entity_id,
				building.to_local(unit.global_position).snappedf(0.01), unit.locomotion.is_moving,
				building.to_local(unit.locomotion.target).snappedf(0.01), lab.dispatcher.order_issuer(unit.entity_id),
				unit.lean.is_active(), building.to_local(held_post.position).snappedf(0.01) if held_post != null else "no",
				building.to_local(unit.watch_point).snappedf(0.1) if unit.watch_point.is_finite() else "-"])
	var gave_total := 0
	var posts: Array[String] = []
	for unit in units:
		gave_total += unit.locomotion.gave_way - int(gave[unit.entity_id])
		var held := lab.cover.held_by(unit.entity_id)
		posts.append("%s:%s%s" % [unit.entity_id, building.room_at(unit.global_position), "" if held != null else "(sin puesto)"])
	var seconds := float(stall_frames) / TICKS
	for result in lab.dispatcher.history:
		if result.kind == "OCCUPY_COVER_LINE" or (result.issuer_id == Command.SQUAD_ISSUER_ID and result.kind == "MOVE" and result.accepted_actor_ids.size() > 1):
			print("[ESC]   orden %s %s de %s: aceptados %s, rechazos %s" % [result.command_id, result.kind, result.issuer_id,
				result.accepted_actor_ids, result.reason_by_actor])
	print("[ESC] semilla %d (%s): despeje %.1f s, todo quieto a los %.1f s; atasco en escaleras %.1f s (%.1f s yendo a defender); se apartan %d veces; %s" % [
		house_seed, lab.layout.describe(), float(cleared_at) / TICKS, float(frames) / TICKS, seconds,
		float(defense_stall_frames) / TICKS, gave_total, posts])
	lab.queue_free()
	for i in 5:
		await physics_frame
	return seconds
