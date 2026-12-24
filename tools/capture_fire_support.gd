extends SceneTree

## Captura el fuego de supresión (RTS-004, etapa 1) con ventana. La orden entra como la daría
## el jugador: A-SOL-01 y A-SOL-02 seleccionados y Alt + clic derecho sobre B-SOL-01, que
## está tras su pared baja. Fuego autónomo e IA de cobertura apagados. Uso:
##   Godot --path . --script res://tools/capture_fire_support.gd -- <carpeta_destino>
## Guarda:
##   suppress_firing.png — trazadoras hacia la zona, fichas «suprimiendo zona (N s)» y, con F3,
##                         la línea de lo que recuerda cada uno; el registro con la orden

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const SHOOTER_IDS: Array[String] = ["A-SOL-01", "A-SOL-02"]
const MAX_WAIT_FRAMES: int = 60 * 30
const FIRING_FRAMES: int = 60 * 2

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabCover = LAB_SCENE.instantiate()
	lab.ready_for_commands.connect(func() -> void:
		lab.autonomous_fire.enabled = false
		lab.autonomous_cover.enabled = false, CONNECT_ONE_SHOT)
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	for i in MAX_WAIT_FRAMES:
		if lab.hostile_units.all(func(unit: Soldier) -> bool: return lab.cover.is_in_cover(unit)):
			break
		await physics_frame
	var camera := lab.tactical_camera.camera
	for shooter_id in SHOOTER_IDS:
		var shooter := lab.registry.get_entity(shooter_id) as Soldier
		lab.selection.select_at(camera.unproject_position(shooter.get_center()), true)
	var screen := camera.unproject_position(lab.hostile_units[0].get_center())
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.alt_pressed = true
		event.position = screen
		event.global_position = screen
		root.push_input(event)
	for i in FIRING_FRAMES:
		await physics_frame
	lab.sight_debug.show_all = true
	for i in 3:
		await process_frame
	await _save("suppress_firing.png")
	print("[CAPTURE] supresión de %s: %.2f" % [lab.hostile_units[0].entity_id, lab.hostile_units[0].suppression.value])
	quit()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
