extends SceneTree

## JUG-077 (D264): defensores rojos en casas generadas, desde la cámara táctica. Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_defense.gd -- <carpeta existente>
## Por cada semilla de SEEDS: cuatro rojos con «Defender la casa» (los dos azules del laboratorio,
## apartados) y, a los SETTLE_SECONDS, def_<semilla>_p<N>.png (cada planta, sin techo).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const SEEDS: Array[int] = [2026, 42]
const DEFENDERS: int = 4
const SETTLE_SECONDS: int = 25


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
		for unit in lab.player_units:
			unit.global_position = Vector3(0, -30, 0)
			unit.process_mode = Node.PROCESS_MODE_DISABLED
		lab.add_defenders(DEFENDERS)
		for i in SETTLE_SECONDS * 60:
			await physics_frame
		for level in lab.layout.floors:
			lab.choose_level(level)
			for i in 5:
				await physics_frame
			await _shot(out_dir.path_join("def_%d_p%d.png" % [house_seed, level]))
		lab.queue_free()
		for i in 5:
			await physics_frame
	LabProcedural.house_seed = -1
	quit()


func _shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
