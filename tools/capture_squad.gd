extends SceneTree

## Captura la orden de ocupar la línea de cobertura (RTS-003, etapa 3) con ventana. La orden
## entra como la daría el jugador: los 4 de A seleccionados y Ctrl + clic derecho junto a la
## pared baja oeste. Fuego autónomo apagado. Uso:
##   Godot --path . --script res://tools/capture_squad.gd -- <carpeta_destino>
## Guarda:
##   squad_ordered.png — justo tras la orden: marcas verdes en los puestos asignados, cruces
##                       azules (reservadas) y la línea del registro con la orden
##   squad_arrived.png — los 4 a cubierto, cada uno en su puesto; el registro con el final

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const LINE_POINT: Vector3 = Vector3(-8, 0, -16.9)
const MAX_WAIT_FRAMES: int = 60 * 30

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabCover = LAB_SCENE.instantiate()
	lab.ready_for_commands.connect(func() -> void: lab.autonomous_fire.enabled = false, CONNECT_ONE_SHOT)
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.selection.select_in_rect(Rect2(Vector2.ZERO, Vector2(root.size)), false)
	var screen := lab.tactical_camera.camera.unproject_position(LINE_POINT)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.ctrl_pressed = true
		event.position = screen
		event.global_position = screen
		root.push_input(event)
	await physics_frame
	await physics_frame
	for i in 10:
		await process_frame
	await _save("squad_ordered.png")

	for i in MAX_WAIT_FRAMES:
		if lab.player_units.all(func(unit: Soldier) -> bool: return lab.cover.is_in_cover(unit)):
			break
		await physics_frame
	for i in 30:
		await process_frame
	await _save("squad_arrived.png")
	quit()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
