extends SceneTree

## JUG-004 (D170), JUG-030 (D211): los tres modos de marcha, con ventana, en el carril libre del campo
## (x = −36). Uso:
##   Godot --path . --resolution 1280x720 --script res://tools/capture_gaits.gd -- <carpeta_destino>
## Guarda `gaits.png`: una fila por modo (trotar apuntando, trotar, esprintar), con seis
## cuadros de un ciclo ya en marcha, de lado, con la cámara siguiendo al soldado. El log da
## el clip, la velocidad y la escala de reproducción de cada cuadro.

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const LANE_X: float = -36.0
const START: Vector3 = Vector3(LANE_X, 0, -50)
const FINISH: Vector3 = Vector3(LANE_X, 0, -20)
const FOLLOW: Vector3 = Vector3(-5, 1.6, 0)
const SHOTS: int = 6
## Cuadros entre capturas: unos seis por ciclo de pasos.
const EVERY_FRAMES: int = 4
## Espera en marcha antes de capturar (ya a su velocidad).
const SETTLE_FRAMES: int = 90
const TILE: Vector2i = Vector2i(320, 360)
const GAITS: Array[Array] = [
	["trotar apuntando", {Command.GAIT_PARAMETER: Command.GAIT_TACTICAL}],
	["correr", {}],
	["esprintar", {Command.SPRINT_PARAMETER: true}],
]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() else OS.get_user_data_dir()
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
	camera.fov = 30.0
	var sheet := Image.create(TILE.x * SHOTS, TILE.y * GAITS.size(), false, Image.FORMAT_RGB8)
	for row in GAITS.size():
		var gait: Array = GAITS[row]
		soldier.locomotion.stop()
		soldier.global_position = START
		soldier.velocity = Vector3.ZERO
		soldier.face(Vector3.BACK)
		for i in 30:
			await physics_frame
		var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
			[soldier.entity_id] as Array[String], FINISH)
		command.parameters = gait[1]
		lab.dispatcher.submit(command)
		for frame in SETTLE_FRAMES + SHOTS * EVERY_FRAMES:
			camera.global_position = soldier.global_position + FOLLOW
			camera.look_at(soldier.global_position + Vector3.UP * 0.95)
			var shot := frame - SETTLE_FRAMES
			if shot >= 0 and shot % EVERY_FRAMES == 0:
				await process_frame
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				# El centro de la vista, donde está el soldado.
				var size := image.get_size()
				var crop := image.get_region(Rect2i(size.x / 2 - size.y * TILE.x / TILE.y / 2, 0, size.y * TILE.x / TILE.y, size.y))
				crop.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
				var column := shot / EVERY_FRAMES
				sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(column * TILE.x, row * TILE.y))
				var visual := soldier.visual()
				print("[CAPTURE] %s #%d clip %s v %.2f m/s" % [gait[0], column, visual.active_animation(),
					visual.measured_speed()])
			await physics_frame
	var path := out_dir.path_join("gaits.png")
	print("[CAPTURE] %s -> %s" % [path.get_file(), error_string(sheet.save_png(path))])
	quit()
