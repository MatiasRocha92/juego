extends SceneTree

## JUG-065 (D249): un azul salta un obstáculo de LabVault; capturas de lado en varios momentos del
## salto. Uso:
##   Godot --resolution 960x720 --path . --script res://tools/capture_vault.gd -- <carpeta existente> [obstáculo] [lado|frente]
## Guarda salto_<obstáculo>_<vista>_<avance>.png.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_vault.tscn")
const MOMENTS: Array[float] = [0.05, 0.25, 0.4, 0.5, 0.6, 0.75, 0.9]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var obstacle_name: String = args[1] if args.size() > 1 else "LowWall"
	var view: String = args[2] if args.size() > 2 else "lado"
	var lab: LabVault = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	var line := lab.obstacle(obstacle_name).global_position
	var unit: Soldier = lab.player_units[0]
	for other in lab.player_units:
		if other != unit:
			other.global_position += Vector3(15, 0, -15)
	unit.global_position = Vector3(line.x + 0.4, 0, line.z - 4)
	unit.face(Vector3.BACK)
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 40.0
	lab.add_child(camera)
	for i in 5:
		await physics_frame
	unit.move_to(Vector3(line.x - 0.3, 0, line.z + 4))
	var next := 0
	for frame in 6 * 60:
		await physics_frame
		if next >= MOMENTS.size():
			break
		if not unit.locomotion.is_vaulting() or unit.locomotion.vault_progress() < MOMENTS[next]:
			continue
		var at := unit.global_position
		if view == "frente":
			camera.look_at_from_position(Vector3(at.x - 2.5, 1.4, line.z + 3.2), Vector3(at.x, 0.9, line.z))
		else:
			camera.look_at_from_position(Vector3(line.x - 4.5, 1.0, line.z - 0.3), Vector3(line.x + 0.4, 0.8, line.z - 0.3))
		camera.make_current()
		await _shot(out_dir.path_join("salto_%s_%s_%02d.png" % [obstacle_name, view, roundi(MOMENTS[next] * 100)]))
		next += 1
	quit()


func _shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("[CAPTURE] %s" % file.get_file())
