extends SceneTree

## RTS-020 y RTS-021 (D123, D124): vista previa de puestos en el campo de pruebas, con el
## escuadrón azul seleccionado: sin teclas, con el cursor junto a los sacos terreros de su
## frente; con el escuadrón en «Avance: táctico» (D126), el primer paso del avance (desde campo abierto, el reagrupamiento). Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_cover_preview.gd -- <carpeta_destino>
## Guarda cover_preview_line.png (sin teclas), cover_preview_wall_west.png y cover_preview_wall_east.png
## (sin teclas, el cursor en cada extremo de la misma pared, D125) y cover_preview_bounds.png (avance táctico, sin teclas, cursor en el
## centro de tierra de nadie). Pulsa las teclas y mueve el cursor como el jugador.

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const LINE_POINT: Vector3 = Vector3(-9, 0, -12)
const BOUNDS_POINT: Vector3 = Vector3(0, 0, 8)
## D125: extremos oeste y este de la pared larga del este (centro (14, −25)), del lado que cubre de los rojos.
const WALL_WEST_POINT: Vector3 = Vector3(11, 0, -26.4)
const WALL_EAST_POINT: Vector3 = Vector3(17, 0, -26.4)

var _out_dir: String
var _lab: Lab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	_lab = LAB.instantiate() as Lab
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.selection.select_squad(_lab.squads.squads_of(Lab.FACTION_ID)[0], false)
	_lab.tactical_camera.center_on(Vector3(-4, 0, -12))
	_lab.tactical_camera.use_orthographic(34.0)
	await _wait(5)
	await _hover(LINE_POINT + Vector3(0, 0, -1.5))
	await _shot("cover_preview_line")
	# D125: dos puntos de la misma pared larga del este; la línea sigue al cursor.
	_lab.tactical_camera.center_on(Vector3(14, 0, -22))
	await _wait(3)
	await _hover(WALL_WEST_POINT)
	await _shot("cover_preview_wall_west")
	await _hover(WALL_EAST_POINT)
	await _shot("cover_preview_wall_east")
	var squad := _lab.squads.squads_of(Lab.FACTION_ID)[0]
	_lab.squad_panel.toggle_advance(squad.squad_id)
	_lab.tactical_camera.center_on(Vector3(0, 0, -6))
	await _wait(3)
	await _hover(BOUNDS_POINT)
	await _shot("cover_preview_bounds")
	_lab.squad_panel.toggle_advance(squad.squad_id)
	quit()


func _hover(point: Vector3) -> void:
	var pixel := _lab.tactical_camera.camera.unproject_position(point)
	root.warp_mouse(pixel)
	var motion := InputEventMouseMotion.new()
	motion.position = pixel
	motion.global_position = pixel
	Input.parse_input_event(motion)
	await _wait(20)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join("%s.png" % shot_name)
	root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s · %d puestos: %s" % [path.get_file(), _lab.cover_preview.shown.size(), _lab.cover_preview.shown.keys()])
