extends SceneTree

## Captura el laboratorio de posturas (RTS-006, etapa 1) con ventana. Sin IA: las posturas
## se piden a mano. Uso:
##   Godot --path . --script res://tools/capture_posture.gd -- <carpeta_destino>
## Guarda:
##   posture_standing.png — los dos azules de pie tras sus paredes, con F3: el rojo los ve;
##   posture_crouched.png — agachados: tras la de 1,3 m desaparece la línea verde del rojo
##                          hacia él; tras la de 1,0 m sigue, porque asoma la cabeza.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const SETTLE_FRAMES: int = 60

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabPosture = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.peek.enabled = false
	lab.tactical_camera.position = Vector3(0, 0, -6)
	lab.tactical_camera.use_orthographic(22.0)
	lab.tactical_camera.rotate_yaw(160.0)
	var key := InputEventKey.new()
	key.keycode = KEY_F10
	key.shift_pressed = true
	key.pressed = true
	root.push_input(key)
	for i in SETTLE_FRAMES:
		await physics_frame
	await _save("posture_standing.png")
	for unit in lab.player_units:
		unit.posture.request(Posture.Stance.CROUCHED)
	for i in SETTLE_FRAMES:
		await physics_frame
	await _save("posture_crouched.png")
	quit()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
