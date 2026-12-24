extends SceneTree

## Captura el avance por saltos (RTS-004, etapa 2) con ventana. La orden entra como la daría
## el jugador: los cuatro de A seleccionados y Ctrl + Alt + clic derecho delante de la fila
## 3. B dispara a discreción desde su línea. Uso:
##   Godot --path . --script res://tools/capture_bounds.gd -- <carpeta_destino>
## Guarda:
##   bounds_moving.png — un elemento salta mientras el otro suprime (trazadoras), con la
##                       ficha de un soldado de cada elemento («salta» / «cubre»);
##   bounds_done.png   — al acabar (o a los 90 s): dónde quedó cada uno y el registro.

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_bounds.tscn")
const MAX_WAIT_FRAMES: int = 60 * 30
const MAX_ADVANCE_FRAMES: int = 60 * 90
## Salto en el que se captura (el tercero ya suele ser con contacto).
const CAPTURE_BOUND: int = 3
const MOVING_FRAMES: int = 60

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabBounds = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	for i in MAX_WAIT_FRAMES:
		if lab.units.all(func(unit: Soldier) -> bool: return lab.cover.is_in_cover(unit)):
			break
		await physics_frame
	var camera := lab.tactical_camera.camera
	lab.selection.select_at(camera.unproject_position(lab.player_units[0].get_center()), false)
	for unit in lab.player_units.slice(1):
		lab.selection.select_at(camera.unproject_position(unit.get_center()), true)
	var screen := camera.unproject_position(LabBounds.OBJECTIVE)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.ctrl_pressed = true
		event.alt_pressed = true
		event.position = screen
		event.global_position = screen
		root.push_input(event)
	var captured := false
	for frame in MAX_ADVANCE_FRAMES:
		await physics_frame
		if not captured and lab.bounds.bound_count >= CAPTURE_BOUND:
			for i in MOVING_FRAMES:
				await physics_frame
			await _save("bounds_moving.png")
			captured = true
		if captured and not lab.player_units.any(func(unit: Soldier) -> bool: return lab.bounds.is_advancing(unit.entity_id)):
			break
	for i in 30:
		await physics_frame
	await _save("bounds_done.png")
	quit()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
