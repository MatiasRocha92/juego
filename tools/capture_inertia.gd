extends SceneTree

## JUG-003 (D169): tiras de cuadros de un soldado con inercia, con ventana, en el carril libre
## del campo (x = −36). Uso:
##   Godot --path . --resolution 1280x720 --script res://tools/capture_inertia.gd -- <carpeta_destino> [--no-inertia]
## Guarda, con el sufijo `_on` o `_off` según la inercia:
##   inertia_sprint_<s>.png  — esprint de 25 m desde quieto hasta parar, un cuadro cada 0,25 s;
##   inertia_reverse_<s>.png — esprintando, orden de volver atrás: frena, gira y vuelve.
## La cámara sigue al soldado de lado; el log da el tiempo, la velocidad y el rumbo de cada cuadro.

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const LANE_X: float = -36.0
const START: Vector3 = Vector3(LANE_X, 0, -50)
const FINISH: Vector3 = Vector3(LANE_X, 0, -25)
const EVERY_FRAMES: int = 15
const MAX_SHOTS: int = 24
const COLUMNS: int = 4
const TILE: Vector2i = Vector2i(480, 270)
## La cámara sigue al soldado de lado, a esta distancia.
const FOLLOW: Vector3 = Vector3(-8, 2.5, 0)

var _camera: Camera3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() and not args[0].begins_with("--") else OS.get_user_data_dir()
	Locomotion.inertia_enabled = not args.has("--no-inertia")
	var suffix := "on" if Locomotion.inertia_enabled else "off"
	var lab := LAB.instantiate() as LabField
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek, lab.help_calls,
			lab.contact_search]:
		service.set("enabled", false)
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var soldier := lab.player_units[0] as Soldier
	var camera := lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 35.0
	_camera = camera
	print("[CAPTURE] inercia %s" % ("encendida" if Locomotion.inertia_enabled else "apagada"))

	await _place(soldier, START)
	soldier.locomotion.move_to(FINISH, Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
	await _strip(soldier, out_dir.path_join("inertia_sprint_%s.png" % suffix), Callable())

	await _place(soldier, START)
	soldier.locomotion.move_to(FINISH, Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
	var turned := [false]
	var reverse := func(frame: int) -> void:
		if not turned[0] and frame >= 90:
			turned[0] = true
			soldier.locomotion.move_to(START, Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
	await _strip(soldier, out_dir.path_join("inertia_reverse_%s.png" % suffix), reverse)
	quit()


func _place(soldier: Soldier, at: Vector3) -> void:
	soldier.locomotion.stop()
	soldier.global_position = at
	soldier.velocity = Vector3.ZERO
	soldier.face(Vector3.BACK)
	for i in 30:
		await physics_frame


## Una tira de MAX_SHOTS cuadros, uno cada EVERY_FRAMES pasos, hasta que se para. `each_frame`
## (opcional) recibe el número de paso.
func _strip(soldier: Soldier, path: String, each_frame: Callable) -> void:
	var rows := ceili(float(MAX_SHOTS) / COLUMNS)
	var sheet := Image.create(TILE.x * COLUMNS, TILE.y * rows, false, Image.FORMAT_RGB8)
	var shots := 0
	var frame := 0
	var still := 0
	while shots < MAX_SHOTS and still < 2:
		_camera.global_position = soldier.global_position + FOLLOW
		_camera.look_at(soldier.global_position + Vector3.UP * 0.9)
		if frame % EVERY_FRAMES == 0:
			await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			image.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(image, Rect2i(Vector2i.ZERO, TILE), Vector2i(shots % COLUMNS * TILE.x, shots / COLUMNS * TILE.y))
			print("[CAPTURE] %s #%d t %.2f s v %.2f m/s z %.2f rumbo %.0f°" % [path.get_file(), shots, frame / 60.0,
				GroundMath.flat(soldier.velocity).length(), soldier.global_position.z, rad_to_deg(soldier.rotation.y)])
			shots += 1
			still += 0 if soldier.locomotion.is_moving else 1
		if each_frame.is_valid():
			each_frame.call(frame)
		await physics_frame
		frame += 1
	var error := sheet.save_png(path)
	print("[CAPTURE] %s -> %s" % [path.get_file(), error_string(error)])
