extends SceneTree

## JUG-064 (D248): los dos del apoyo suprimiendo por la ventana del sur de LabHouse, asomados por
## el canto. Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_window_suppress.gd -- <carpeta existente>
## Guarda supresion_fuera.png (de frente a la fachada) y supresion_dentro.png (desde el fondo de
## la habitación este, a los ojos, mirando a la ventana).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5),
	Vector3(1, 0, -11), Vector3(-3, 0, -12)]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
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
	for unit in units:
		unit.health.invulnerable = true
		lab.squads.set_entry_support(lab.squads.squad_of(unit.entity_id).squad_id, Squad.SUPPORT_SUPPRESS)
	for i in 10:
		await physics_frame
	var ids: Array[String] = []
	for unit in units:
		ids.append(unit.entity_id)
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, Vector3(2.5, 0, 0))
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_TACTICAL}
	lab.dispatcher.submit(command)
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	var window := lab.building.to_global(lab.building.window("south_window").center)
	for frame in 40 * 60:
		await physics_frame
		lab.building.set_roof_hidden(true)
		var leaned := 0
		for unit in units:
			if lab.clearing.is_supporting(unit.entity_id) and unit.lean.is_leaned() and unit.fire_control.is_suppressing:
				leaned += 1
		if leaned < 2:
			continue
		camera.look_at_from_position(Vector3(window.x, 1.8, window.z - 4.5), Vector3(window.x, 1.1, window.z))
		camera.make_current()
		await _shot(out_dir.path_join("supresion_fuera.png"))
		camera.look_at_from_position(Vector3(window.x, 1.6, window.z + 5.2), Vector3(window.x, 1.3, window.z))
		await _shot(out_dir.path_join("supresion_dentro.png"))
		break
	quit()


func _shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("[CAPTURE] %s" % file.get_file())
