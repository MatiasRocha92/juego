extends SceneTree

## JUG-301: el módulo central del HUD, de cerca: escuadrón, los tres vehículos, uno dañado y uno destruido. Uso:
##   Godot --resolution 1920x1080 --fixed-fps 60 --path . --script res://tools/capture_unit_panel.gd -- <carpeta> [prefijo]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HudCapture: GDScript = preload("res://tools/capture_bmis_hud.gd")

var _out: String
var _prefix: String = ""
var _lab: MapLab
var _sheet: Array[Image] = []


func _initialize() -> void:
	HudSettings.persistent = false
	create_timer(80.0, true, false, true).timeout.connect(func() -> void:
		push_error("La captura no terminó a tiempo")
		quit(1))
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	_prefix = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(_out)
	MapLab.pending_map = HudCapture.build_map()
	_lab = PLAY_SCENE.instantiate()
	root.add_child(_lab)
	while not _lab.is_ready_for_commands:
		await physics_frame
	_lab.perception.set_physics_process(false)
	# Lejos de la consola: si no, sale la ayuda del ratón.
	root.warp_mouse(Vector2(40, 200))
	await _wait(60)
	_lab.selection.select_squad(_lab.squads.squad_of(_lab.player_units[0].entity_id), false)
	await _keep()
	for v in _lab.vehicle_force.vehicles:
		_pick(v)
		await _keep()
	var bradley := _lab.vehicle_force.vehicles[0]
	var model := bradley.damage_model
	model._damage_component_raw("engine", model.max_health["engine"] * 0.35)
	model._damage_component_raw("fuel_upper", model.max_health["fuel_upper"] * 0.7)
	model._damage_component_raw("transmission", 9999.0)
	bradley.damage_track(1, 9999.0, bradley.to_global(Vector3(1.4, 0.3, 0)))
	_lab.wound_soldier(bradley.crew.occupant("commander"), Lab.Casualty.DOWNED)
	bradley.state.turret_yaw = 0.7
	_pick(bradley)
	await _keep()
	model.dev_explode()
	await _wait(60)
	await _keep()
	var cell := _sheet[0].get_size()
	var sheet := Image.create(cell.x * 2, cell.y * 3, false, Image.FORMAT_RGB8)
	for i in _sheet.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(_sheet[i], Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * (i % 2), cell.y * (i / 2)))
	print("[CAPTURA] ", error_string(sheet.save_png(_out.path_join(_prefix + "ficha.png"))))
	quit()


func _pick(v: TrackedVehicle) -> void:
	_lab.selection._apply([] as Array[Soldier], [v] as Array[TrackedVehicle])


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _keep() -> void:
	await _wait(30)
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	_sheet.append(picture.get_region(Rect2i(root.get_final_transform() * _lab.bmis.unit_panel.get_global_rect())))
