extends SceneTree

## RTS-036 (D139), con ventana. Laboratorio de posturas, detrás de la pared alta: dos azules en
## fila a lo largo de la cara (STACK_DISTANCE), mirando al canto este; el de detrás toca el
## hombro del de delante (Soldier.tap_shoulder). De pie y de rodillas. Uso:
##   Godot --path . --resolution 1152x648 --script res://tools/capture_tap.gd -- <carpeta_destino>
## Guarda tap_<n>.png (de pie: cuadros 1, 7 y 10 de la animación) y crouch_tap_<n>.png.

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const POST_Z: float = LabPosture.POST_Z
const FRONT_SPOT: Vector3 = Vector3(1.4, 0, POST_Z)
const FRAMES: Array[int] = [1, 7, 10]
const FPS: float = 24.0

var _lab: LabPosture


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() else OS.get_user_data_dir()
	_lab = LAB.instantiate() as LabPosture
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.postures.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	_lab.hud.visible = false
	_lab.cover_debug.visible = false
	var camera := _lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 40.0
	var leader := _lab.spawn_soldier(Lab.FACTION_ID, FRONT_SPOT, Vector3.RIGHT)
	var follower := _lab.spawn_soldier(Lab.FACTION_ID, FRONT_SPOT - Vector3.RIGHT * BoundingAdvance.STACK_DISTANCE, Vector3.RIGHT)
	await _wait(10)
	for prefix in ["", "crouch_"]:
		if prefix == "crouch_":
			leader.posture.request(Posture.Stance.CROUCHED)
			follower.posture.request(Posture.Stance.CROUCHED)
			await _wait(40)
		leader.face(Vector3.RIGHT)
		follower.face(Vector3.RIGHT)
		follower.tap_shoulder(leader, 100.0)
		await _wait(4)
		var visual := follower.visual()
		var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		visual.set_process(false)
		player.speed_scale = 0.0
		print("[CAPTURE] %s: %s" % [prefix, visual.active_animation()])
		for frame in FRAMES:
			player.seek((frame - 1) / FPS, true)
			_aim(camera, FRONT_SPOT + Vector3(-0.6, 1.6, -2.4), FRONT_SPOT + Vector3(-0.4, 1.0 if prefix else 1.3, 0))
			await _save(out_dir.path_join("%stap_%d.png" % [prefix, frame]))
		_aim(camera, FRONT_SPOT + Vector3(-0.4, 3.5, 0.01), FRONT_SPOT + Vector3(-0.4, 0, 0))
		await _save(out_dir.path_join("%stap_top.png" % prefix))
		player.speed_scale = 1.0
		visual.set_process(true)
		follower.tap_until_tick = -1
		await _wait(30)
	quit()


func _aim(camera: Camera3D, from: Vector3, at: Vector3) -> void:
	camera.global_position = from
	camera.look_at(at)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _save(path: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path.get_file(), error_string(error)])
