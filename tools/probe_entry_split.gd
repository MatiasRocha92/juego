extends SceneTree

## JUG-061: qué hace cada uno en una entrada táctica de LabHouse con <n> azules.
## Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/probe_entry_split.gd -- <n> [tactical|aggressive] [frag|smoke|suppress] [red|redv]
## red: un rojo invulnerable en la habitación este; redv: uno que puede caer.
## Imprime cada 2 s lo que hace cada uno (`RoomClearing.describe`, apoyo incluido), dónde está y en
## qué habitación, y al final las habitaciones despejadas, granadas, humos y disparos del apoyo.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5),
	Vector3(1, 0, -11), Vector3(-3, 0, -12), Vector3(2, 0, -12)]
const TARGET: Vector3 = Vector3(2.5, 0, 0)
const RED_IN_EAST: Vector3 = Vector3(3.8, 0, 1.8)


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if not args.is_empty() else 5
	var mode: String = args[1] if args.size() > 1 else Command.CLEAR_TACTICAL
	var support: String = args[2] if args.size() > 2 else ""
	var with_red := args.size() > 3 and args[3].begins_with("red")
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	var units: Array[Soldier] = [lab.player_units[0], lab.player_units[1]]
	for i in range(2, count):
		units.append(lab.spawn_soldier(Lab.FACTION_ID, SPAWNS[i - 2], Vector3.BACK))
	for unit in units:
		unit.health.invulnerable = true
	if not support.is_empty() and lab.squads.squad_of(units[0].entity_id) != null:
		lab.squads.set_entry_support(lab.squads.squad_of(units[0].entity_id).squad_id, support)
	var red: Soldier = null
	if with_red:
		red = lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, RED_IN_EAST, Vector3.FORWARD)
		red.health.invulnerable = args[3] == "red"
	var cleared: Array[String] = []
	lab.clearing.room_cleared.connect(func(_c: String, _b: Building, room_id: String) -> void: cleared.append(room_id))
	var shots := {"support": 0}
	for i in 20:
		await physics_frame
	var ids: Array[String] = []
	for unit in units:
		ids.append(unit.entity_id)
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, TARGET)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: mode}
	lab.dispatcher.submit(command)
	for unit in units:
		unit.shot_fired.connect(func(_f: Vector3, _t: Vector3) -> void:
			if lab.clearing.is_supporting(unit.entity_id):
				shots["support"] += 1)
	for second in range(0, 60, 2):
		for i in 120:
			await physics_frame
		var line := "[PROBE] %2d s:" % (second + 2)
		for unit in units:
			line += " | %s %s (%.1f, %.1f) %s" % [unit.entity_id.right(2), lab.building.room_at(unit.global_position).left(4),
				unit.global_position.x, unit.global_position.z, lab.clearing.describe(unit.entity_id)]
		print(line)
		var busy := false
		for unit in units:
			busy = busy or lab.dispatcher.has_player_order(unit.entity_id)
		if not busy:
			break
	print("[PROBE] despejadas %s; granadas de mano %d, de humo %d; disparos del apoyo %d; rojo %s" % [cleared,
		lab.grenades.thrown_count - lab.grenades.smoke_thrown_count, lab.grenades.smoke_thrown_count, shots["support"],
		"vivo" if red == null or red.is_capable() else "abatido"])
	quit()
