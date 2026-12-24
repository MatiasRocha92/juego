extends SceneTree

## JUG-063: la fila de la puerta delantera con seis y «Apoyo: granadas»: cada 0,5 s, quién va a
## qué sitio de la fila (o del costado), dónde está y quién ya está en su sitio.
## Uso: Godot --headless --fixed-fps 60 --path . --script res://tools/probe_stack_flank.gd

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5),
	Vector3(1, 0, -11), Vector3(-3, 0, -12)]


func _initialize() -> void:
	_run()


func _run() -> void:
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	var units: Array[Soldier] = []
	for spawn in SPAWNS:
		units.append(lab.spawn_soldier(Lab.FACTION_ID, spawn, Vector3.BACK))
	for unit in lab.player_units:
		if not units.has(unit):
			unit.global_position += Vector3(-15, 0, 0)
	for i in 10:
		await physics_frame
	var ids: Array[String] = []
	for unit in units:
		ids.append(unit.entity_id)
		lab.squads.set_entry_support(lab.squads.squad_of(unit.entity_id).squad_id, Squad.SUPPORT_FRAG)
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, Vector3(2.5, 0, 0))
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_TACTICAL}
	lab.dispatcher.submit(command)
	for frame in 14 * 60:
		await physics_frame
		if frame % 30 != 0:
			continue
		var all: Array = lab.clearing._clearings.values()
		if all.is_empty():
			continue
		var clearing: RoomClearing.Clearing = all[0]
		if clearing.step_index > 0:
			break
		var line := "[SF] %4.1f s fase %d orden %s cabeza %s flanco desde %d |" % [frame / 60.0, clearing.phase,
			clearing.stack_order, clearing.stack_head, clearing.stack_flank_from]
		for unit in units:
			var goal: Vector3 = clearing.stack.get(unit.entity_id, Vector3.INF)
			line += " %s (%.1f,%.1f)→%s%s" % [unit.entity_id.right(2), unit.global_position.x, unit.global_position.z,
				"(%.1f,%.1f)" % [goal.x, goal.z] if goal.is_finite() else "-", " mov" if unit.locomotion.is_moving else ""]
		print(line)
	print("[SF] sitios %s; apoyo %s" % [lab.clearing._clearings.values()[0].stack_slots if not lab.clearing._clearings.is_empty() else [], ""])
	quit()
