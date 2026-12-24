extends SceneTree

## RTS-035 (D134), con ventana. Laboratorio de posturas, pared alta del centro (x de -2 a 2,
## cara del lado azul en z = -10,3). Un azul en el canto este se inclina de verdad (Lean) a la
## izquierda, de pie (con el cambio de hombro), y otro en el canto oeste a la derecha, de
## rodillas. Uso:
##   Godot --path . --resolution 1152x648 --script res://tools/capture_lean.gd -- <carpeta_destino>
## Guarda:
## - lean_left_front.png / lean_left_behind.png: de pie a la izquierda, desde donde estaría el
##   enemigo (solo asoman cabeza, hombro y fusil), desde detrás y desde arriba (`_top`);
## - lean_right_crouch_front.png / lean_right_crouch_behind.png: de rodillas a la derecha;
## - swap_left_<n>.png: cinco cuadros del cambio de hombro, de tres cuartos por delante.

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const POST_Z: float = LabPosture.POST_Z
const EAST_SPOT: Vector3 = Vector3(2.0 + 0.15 - 0.28, 0, POST_Z)
const WEST_SPOT: Vector3 = Vector3(-2.0 - 0.15 + 0.25, 0, POST_Z)
const SWAP_FRAMES: int = 5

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
	var east := _lab.spawn_soldier(Lab.FACTION_ID, EAST_SPOT, Vector3.BACK)
	var west := _lab.spawn_soldier(Lab.FACTION_ID, WEST_SPOT, Vector3.BACK)
	await _wait(10)
	west.posture.request(Posture.Stance.CROUCHED)
	await _wait(40)
	east.fire_control.hold_aim(_lab.clock.tick + 100000)
	west.fire_control.hold_aim(_lab.clock.tick + 100000)
	await _wait(30)
	# Cuadros del cambio de hombro: la animación en pausa, cuadro a cuadro.
	var visual := east.visual()
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	visual.set_process(false)
	player.play(&"swap_left", 0.0)
	player.speed_scale = 0.0
	for step in SWAP_FRAMES:
		_aim(camera, EAST_SPOT + Vector3(1.6, 1.5, 2.6), EAST_SPOT + Vector3.UP * 1.3)
		player.seek(player.get_animation(&"swap_left").length * float(step) / (SWAP_FRAMES - 1), true)
		await _save(out_dir.path_join("swap_left_%d.png" % step))
	player.speed_scale = 1.0
	visual.set_process(true)
	print("[CAPTURE] inclinarse: este %s, oeste %s" % [east.lean.start(-1), west.lean.start(1)])
	await _wait(60)
	print("[CAPTURE] este %s, oeste %s" % [east.lean.describe(), west.lean.describe()])
	_aim(camera, EAST_SPOT + Vector3(0.6, 1.6, 6.0), EAST_SPOT + Vector3(0.3, 1.3, 0))
	await _save(out_dir.path_join("lean_left_front.png"))
	_aim(camera, EAST_SPOT + Vector3(-0.8, 2.0, -2.6), EAST_SPOT + Vector3.UP * 1.3)
	await _save(out_dir.path_join("lean_left_behind.png"))
	_aim(camera, EAST_SPOT + Vector3(0.2, 6.0, 0.01), EAST_SPOT + Vector3(0.2, 0, 0))
	await _save(out_dir.path_join("lean_left_top.png"))
	_aim(camera, WEST_SPOT + Vector3(-0.6, 1.2, 6.0), WEST_SPOT + Vector3(-0.3, 0.9, 0))
	await _save(out_dir.path_join("lean_right_crouch_front.png"))
	_aim(camera, WEST_SPOT + Vector3(0.8, 1.8, -2.6), WEST_SPOT + Vector3.UP * 0.9)
	await _save(out_dir.path_join("lean_right_crouch_behind.png"))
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
