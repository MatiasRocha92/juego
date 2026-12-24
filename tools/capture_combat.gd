extends SceneTree

## Captura el laboratorio de combate con ventana para revisar la parte visual. Uso:
##   Godot --path . --script res://tools/capture_combat.gd -- <carpeta_destino>
## Guarda:
##   combat_overview.png  — estado inicial: Bando A (azul) arriba, Bando B (rojo) abajo,
##                          cada uno con el visor oscuro mirando al otro
##   combat_firing.png    — fuego a discreción de los dos bandos (trazos amarillos)
##   combat_rejected.png  — clic derecho sobre B-SOL-02, oculto tras la pared: marca roja
##   combat_selected.png  — A-SOL-01 seleccionado: ficha en el HUD y sus líneas de visión
##   combat_debug_all.png — F3: líneas de visión de los 8
##   combat_aftermath.png — tras cesar el fuego, con F3: abatidos grises y tumbados, líneas
##                          naranjas a la última posición recordada

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_combat.tscn")
const MAX_WAIT_FRAMES: int = 60 * 30
const QUIET_FRAMES: int = 60 * 3

var _out_dir: String
var _last_shot_frame: int = 0
var _frame: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabCombat = LAB_SCENE.instantiate()
	lab.ready_for_commands.connect(func() -> void: lab.autonomous_fire.enabled = false, CONNECT_ONE_SHOT)
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	await _settle()
	await _save("combat_overview.png")
	var cam := lab.tactical_camera.camera
	lab.selection.select_at(cam.unproject_position(lab.player_units[0].get_center()), false)
	await _settle()
	await _settle()
	await _save("combat_selected.png")
	lab.selection.clear_selection()
	lab.sight_debug.show_all = true
	await _settle()
	await _save("combat_debug_all.png")
	lab.sight_debug.show_all = false
	# Guardar la imagen bloquea el render; tras el bloqueo llega un frame con un delta largo
	# que acabaría el tween del trazo antes de dibujarlo.
	await _settle()

	for unit in lab.units:
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: _last_shot_frame = maxi(_frame, 1))
	lab.autonomous_fire.enabled = true
	# Los trazos duran 0,12 s y el tiroteo apenas un segundo: se captura en el frame del
	# primer disparo.
	while _last_shot_frame == 0 and _frame < MAX_WAIT_FRAMES:
		await physics_frame
		_frame += 1
	await process_frame
	await _save("combat_firing.png")

	lab.selection.select_in_rect(Rect2(Vector2.ZERO, Vector2(root.size)), false)
	_right_click(cam.unproject_position(lab.hostile_units[1].get_center()))
	await _settle()
	await _save("combat_rejected.png")

	while _frame - _last_shot_frame < QUIET_FRAMES and _frame < MAX_WAIT_FRAMES:
		await physics_frame
		_frame += 1
	lab.sight_debug.show_all = true
	await _settle()
	await _save("combat_aftermath.png")
	quit()


func _settle() -> void:
	for i in 10:
		await process_frame


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])


func _right_click(position: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.position = position
		root.push_input(event)
