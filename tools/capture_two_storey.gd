extends SceneTree

## JUG-072 (F4-4): la casa de dos plantas desde la cámara táctica. Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_two_storey.gd -- <carpeta existente>
## Guarda dos_fuera.png (con techo), dos_baja.png (vista de la planta baja con un azul en el
## salón), dos_escalera.png (subiendo), dos_alta.png (vista de la planta alta, con el azul en la
## habitación este) y dos_rellano.png (de cerca, el hueco de la escalera y la barandilla).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_two_storey.tscn")


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabTwoStorey = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.tactical_camera.center_on(Vector3(0, 0, -1))
	for i in 30:
		await physics_frame
	await _shot(lab, out_dir.path_join("dos_fuera.png"))
	var unit := lab.player_units[0]
	var other := lab.player_units[1]
	_move(lab, other, Vector3(-4.0, 0, 2.6))
	_move(lab, unit, Vector3(4.0, 3.0, 1.0))
	var climbing_shot := false
	for i in 20 * 60:
		await physics_frame
		if not climbing_shot and unit.global_position.y > 1.2:
			climbing_shot = true
			lab.manual_level = 0
			await _shot(lab, out_dir.path_join("dos_escalera.png"))
			lab.manual_level = -1
		if i > 60 and not unit.locomotion.is_moving and not other.locomotion.is_moving:
			break
	lab.manual_level = 0
	for i in 5:
		await physics_frame
	await _shot(lab, out_dir.path_join("dos_baja.png"))
	lab.manual_level = 1
	for i in 5:
		await physics_frame
	await _shot(lab, out_dir.path_join("dos_alta.png"))
	lab.tactical_camera.center_on(Vector3(0.6, 3.0, 0.5))
	lab.tactical_camera.zoom(5)
	for i in 5:
		await physics_frame
	await _shot(lab, out_dir.path_join("dos_rellano.png"))
	quit()


func _move(lab: LabTwoStorey, unit: Soldier, target: Vector3) -> void:
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
		[unit.entity_id] as Array[String], target)
	lab.dispatcher.submit(command)


func _shot(lab: LabTwoStorey, file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	var rooms: Array[String] = []
	for unit in lab.player_units:
		rooms.append("%s en %s (y %.2f)" % [unit.entity_id, lab.building.display_name_of(lab.building.room_at(unit.global_position)),
			unit.global_position.y])
	print("[CAPTURE] %s: vista %s, %s" % [file.get_file(), lab.view_text(), ", ".join(rooms)])
