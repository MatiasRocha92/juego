extends SceneTree

## JUG-061 (D245): el apoyo exterior de una entrada táctica en LabHouse, con seis azules.
## Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_entry_support.gd -- <carpeta existente> [frag|smoke|suppress]
## Guarda:
## - apoyo_ventana.png: el apoyo junto a la ventana mientras los demás forman la fila (techo oculto);
## - apoyo_accion.png: el momento de lanzar o de disparar por la ventana;
## - apoyo_humo.png (con smoke): la habitación este llena de humo, desde fuera y de cerca.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5)]
const TARGET: Vector3 = Vector3(2.5, 0, 0)


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var mode: String = args[1] if args.size() > 1 else Squad.SUPPORT_SMOKE
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	var units: Array[Soldier] = [lab.player_units[0], lab.player_units[1]]
	for spawn in SPAWNS:
		units.append(lab.spawn_soldier(Lab.FACTION_ID, spawn, Vector3.BACK))
	for unit in units:
		unit.health.invulnerable = true
		lab.squads.set_entry_support(lab.squads.squad_of(unit.entity_id).squad_id, mode)
	lab.tactical_camera.center_on(LabHouse.HOUSE_CENTER + Vector3(1.5, 0, -2))
	for i in 20:
		await physics_frame
	var ids: Array[String] = []
	for unit in units:
		ids.append(unit.entity_id)
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, TARGET)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_TACTICAL}
	lab.dispatcher.submit(command)
	var acted := {"done": false}
	lab.grenades.thrown.connect(func(_id: String, _t: String, _p: Vector3) -> void: acted["done"] = true)
	for unit in units:
		unit.shot_fired.connect(func(_f: Vector3, _to: Vector3) -> void:
			if lab.clearing.is_supporting(unit.entity_id):
				acted["done"] = true)
	var shot_window := false
	for i in 40 * 60:
		await physics_frame
		lab.building.set_roof_hidden(true)
		var east_stack := false
		for unit in units:
			east_stack = east_stack or lab.clearing.describe(unit.entity_id).begins_with("despejando habitación este: en fila")
		if east_stack and not shot_window:
			shot_window = true
			await _shot(out_dir.path_join("apoyo_ventana.png"))
		if acted["done"]:
			for k in 6:
				await physics_frame
			await _shot(out_dir.path_join("apoyo_accion.png"))
			break
	if mode == Squad.SUPPORT_SMOKE:
		for i in 4 * 60:
			await physics_frame
			lab.building.set_roof_hidden(true)
		var camera := Camera3D.new()
		lab.add_child(camera)
		camera.look_at_from_position(Vector3(6.5, 3.0, -9.0), Vector3(2.5, 1.0, -1.0))
		camera.make_current()
		for i in 3:
			await physics_frame
		await _shot(out_dir.path_join("apoyo_humo.png"))
	quit()


func _shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("[CAPTURE] %s" % file.get_file())
