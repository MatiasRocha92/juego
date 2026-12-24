extends SceneTree

## JUG-074 (D262): casas generadas desde la cámara táctica. Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_procedural.gd -- <carpeta existente>
## Por cada semilla de SEEDS guarda gen_<semilla>_fuera.png (con techo) y gen_<semilla>_p<N>.png
## (vista de cada planta, sin techo), y para la primera, gen_<semilla>_despeje.png (cuatro azules
## despejando, a los 35 s).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const SEEDS: Array[int] = [2026, 1, 23, 42]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	for house_seed in SEEDS:
		LabProcedural.house_seed = house_seed
		var lab: LabProcedural = LAB_SCENE.instantiate()
		root.add_child(lab)
		if not lab.is_ready_for_commands:
			await lab.ready_for_commands
		lab.tactical_camera.center_on(lab.building.global_position)
		for i in 30:
			await physics_frame
		await _shot(lab, out_dir.path_join("gen_%d_fuera.png" % house_seed))
		for level in lab.layout.floors:
			lab.choose_level(level)
			for i in 5:
				await physics_frame
			await _shot(lab, out_dir.path_join("gen_%d_p%d.png" % [house_seed, level]))
		if house_seed == SEEDS[0]:
			lab.choose_level(FloorViewPanel.AUTO)
			var units: Array[Soldier] = [lab.player_units[0], lab.player_units[1]]
			for lateral: float in [-0.9, 0.9]:
				units.append(lab.spawn_soldier(Lab.FACTION_ID, lab.outside_front(LabProcedural.SPAWN_DISTANCE + 1.6, lateral)))
			var ids: Array[String] = []
			for unit in units:
				ids.append(unit.entity_id)
			var target := CommandInput.entry_target(lab.building, lab.building.global_position)
			var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, target)
			command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_TACTICAL}
			lab.dispatcher.submit(command)
			for i in 35 * 60:
				await physics_frame
			await _shot(lab, out_dir.path_join("gen_%d_despeje.png" % house_seed))
		lab.queue_free()
		for i in 5:
			await physics_frame
	LabProcedural.house_seed = -1
	quit()


func _shot(lab: LabProcedural, file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("[CAPTURE] %s: %s, vista %s" % [file.get_file(), lab.layout.describe(), lab.view_text()])
