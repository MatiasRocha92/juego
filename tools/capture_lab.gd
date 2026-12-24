extends SceneTree

## Captura el laboratorio de movimiento con ventana para revisar la parte visual. Uso:
##   Godot --path . --script res://tools/capture_lab.gd -- <carpeta_destino>
## Guarda:
##   overview.png  — estado inicial
##   dragging.png  — rectángulo de arrastre sobre la primera fila
##   selected.png  — anillos en la fila seleccionada
##   ordered.png   — marcas verdes tras clic derecho al otro lado de la pared (las 8)
##   crossing.png  — unidades pasando por el paso lateral
##   arrived.png   — formación final
##   rejected.png  — marca roja y motivo tras ordenar ir dentro del corral

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_movement.tscn")
## Las filas quedan a ~27 px; un margen mayor alcanzaría también la segunda fila.
const RECT_MARGIN_PX: float = 10.0
const MAX_WAIT_FRAMES: int = 60 * 40

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabMovement = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	await _settle()
	await _save("overview.png")

	var cam := lab.tactical_camera.camera
	var rect := Rect2(cam.unproject_position(lab.units[0].get_center()), Vector2.ZERO)
	for unit in lab.units.slice(0, 4):
		rect = rect.expand(cam.unproject_position(unit.get_center()))
	rect = rect.grow(RECT_MARGIN_PX)
	_mouse_button(rect.position, true, MOUSE_BUTTON_LEFT)
	var motion := InputEventMouseMotion.new()
	motion.position = rect.end
	root.push_input(motion)
	await _settle()
	await _save("dragging.png")
	_mouse_button(rect.end, false, MOUSE_BUTTON_LEFT)
	await _settle()
	await _save("selected.png")

	lab.selection.select_in_rect(Rect2(Vector2.ZERO, Vector2(root.size)), false)
	_right_click(cam.unproject_position(Vector3(0, 0, 20)))
	await _settle()
	await _save("ordered.png")

	var frames := 0
	while frames < MAX_WAIT_FRAMES and not _any_near_gap(lab):
		await physics_frame
		frames += 1
	await _save("crossing.png")
	while frames < MAX_WAIT_FRAMES and _any_active(lab):
		await physics_frame
		frames += 1
	await _settle()
	await _save("arrived.png")

	_right_click(cam.unproject_position(Vector3(-22, 0, 18)))
	await _settle()
	await _save("rejected.png")
	quit()


func _any_near_gap(lab: LabMovement) -> bool:
	for unit in lab.units:
		if unit.global_position.x > 20.0 and absf(unit.global_position.z) < 1.5:
			return true
	return false


func _any_active(lab: LabMovement) -> bool:
	for unit in lab.units:
		if unit.has_active_order():
			return true
	return false


func _settle() -> void:
	for i in 10:
		await process_frame


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])


func _right_click(position: Vector2) -> void:
	_mouse_button(position, true, MOUSE_BUTTON_RIGHT)
	_mouse_button(position, false, MOUSE_BUTTON_RIGHT)


func _mouse_button(position: Vector2, pressed: bool, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = position
	root.push_input(event)
