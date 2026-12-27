extends SceneTree

## JUG-299: capturas de la vista del artillero en el mapa de capture_bmis_hud. Uso:
##   Godot --resolution 1920x1080 --path . --script res://tools/capture_gunner_view.gd -- <carpeta> [prefijo]
## Informa también el tiempo de cuadro con la vista abierta y con el monitor chico en POV.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HudCapture: GDScript = preload("res://tools/capture_bmis_hud.gd")

var _out: String
var _prefix: String = ""
var _lab: MapLab
var _view: GunnerView


func _initialize() -> void:
	HudSettings.persistent = false
	create_timer(100.0, true, false, true).timeout.connect(func() -> void:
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
	_view = _lab.bmis.gunner_view
	var v := _lab.vehicle_force.vehicles[0]
	v.place_on_ground(_lab.map.on_ground(Vector3(2, 0, 52)), 0.05)
	var spots: Array[Vector3] = [Vector3(-9, 0, -4), Vector3(22, 0, 2)]
	for i in 2:
		var enemy := _lab.vehicle_force.vehicles[1 + i]
		enemy.place_on_ground(_lab.map.on_ground(spots[i]), 1.1 + i)
	for i in mini(_lab.units.size(), 17):
		var soldier := _lab.units[i]
		if soldier.faction_id == MapLab.HOSTILE_FACTION_ID:
			soldier.global_position = _lab.map.on_ground(Vector3(-2 + (i % 4) * 2.2, 0, 8 - (i % 3) * 3))
		else:
			# Los propios, a los costados: no en la línea de tiro.
			soldier.global_position = _lab.map.on_ground(Vector3(-24 + i * 1.8, 0, 36 + (i % 3) * 2))
	await _wait(60)
	_lab.selection._apply([] as Array[Soldier], [v] as Array[TrackedVehicle])
	await _frame_time("mapa de la batalla")
	_lab.bmis.monitor.keys["Pov"].pressed.emit()
	await _frame_time("con POV en el monitor chico")
	await _shot("0_pov_chico")
	_lab.bmis.monitor.keys["Map"].pressed.emit()
	for round_index in 3:
		var began := Time.get_ticks_usec()
		var refusal := _view.open(v)
		_view.set_aiming(false)
		_view.set_process_input(false)
		var frames := PackedStringArray(["%.1f" % ((Time.get_ticks_usec() - began) / 1000.0)])
		for i in 8:
			var from := Time.get_ticks_usec()
			await process_frame
			frames.append("%.1f" % ((Time.get_ticks_usec() - from) / 1000.0))
		print("[CAPTURA] abrir %d «%s»: %s ms" % [round_index, refusal, " ".join(frames)])
		if round_index < 2:
			_view.close()
			await _wait(20)
	_look_at(_lab.vehicle_force.vehicles[1].global_position + Vector3.UP * 1.0)
	await _wait(60)
	await _frame_time("mira 1x")
	await _shot("1_termica_1x")
	_view.state.step_zoom(1)
	await _wait(40)
	await _shot("2_termica_4x")
	await _sequences()
	_view.state.toggle_polarity()
	await _wait(5)
	await _shot("3_negro_caliente")
	_view.state.toggle_polarity()
	_view.control.set_trigger(true)
	await _wait(34)
	_view.control.set_trigger(false)
	await _shot("4_disparando")
	_view.state.step_zoom(-1)
	_view.state.cycle_vision()
	await _wait(40)
	await _shot("5_noche")
	_view.state.cycle_vision()
	await _wait(5)
	await _shot("6_dia")
	_view.state.cycle_vision()
	_view.state.select_source(BmisState.Source.MAP)
	await _wait(5)
	await _shot("7_mapa")
	_view.state.select_source(BmisState.Source.POV)
	await _wait(5)
	await _shot("8_conductor")
	_view.close()
	await _wait(5)
	await _shot("9_vuelta")
	_lab.set_controlled_faction(MapLab.HOSTILE_FACTION_ID)
	print("[CAPTURA] abrir rojo: %s" % _view.open(_lab.vehicle_force.vehicles[2]))
	_view.set_aiming(false)
	_look_at(v.global_position + Vector3.UP)
	await _wait(60)
	_view.state.step_zoom(1)
	_view.set_aiming(false)
	await _wait(40)
	await _shot("10_rojo_4x")
	quit()


## Cuadro por cuadro: dos tiros seguidos y un giro de la torreta (láminas de 6 × 4).
func _sequences() -> void:
	_view.control.set_trigger(true)
	await _sheet("tiro", 24, func(_i: int) -> void: pass)
	_view.control.set_trigger(false)
	await _wait(90)
	# El salto de la imagen es al azar: acá se pide uno para verlo.
	_view.effects.shot(1.0, 1.0)
	_view.effects._roll_to = 0.3
	await _wait(3)
	await _shot("11_salto", 0)
	await _wait(9)
	await _shot("12_lavada", 0)
	await _wait(90)
	for i in 12:
		_view.control.turn(0.012, 0.0)
		await _wait(1)
	await _shot("13_giro_4x", 0)
	_look_at(_lab.vehicle_force.vehicles[1].global_position + Vector3.UP * 1.0)
	_view.state.step_zoom(-1)
	await _wait(30)
	await _sheet("giro", 24, func(i: int) -> void: _view.control.turn(0.045 if i < 14 else 0.0, 0.0))
	await _wait(60)
	_look_at(_lab.vehicle_force.vehicles[1].global_position + Vector3.UP * 1.0)
	_view.state.step_zoom(1)
	await _wait(60)


func _sheet(sheet_name: String, count: int, each: Callable) -> void:
	var cell := Vector2i(480, 270)
	var sheet := Image.create_empty(cell.x * 6, cell.y * 4, false, Image.FORMAT_RGB8)
	for i in count:
		each.call(i)
		await physics_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		@warning_ignore("integer_division")
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, cell), Vector2i(i % 6, i / 6) * cell)
	print("[CAPTURA] %s -> %s" % [sheet_name, error_string(sheet.save_png(_out.path_join("%ssec_%s.png" % [_prefix, sheet_name])))])


func _look_at(point: Vector3) -> void:
	var control := _view.control
	var way := point - control.sight_position(control.vehicle.global_transform)
	control.yaw = atan2(-way.x, -way.z)
	control.pitch = asin(way.normalized().y)
	control.view_yaw = control.yaw
	control.view_pitch = control.pitch


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _frame_time(what: String) -> void:
	var times := PackedFloat32Array()
	for i in 90:
		var from := Time.get_ticks_usec()
		await process_frame
		if i >= 15:
			times.append((Time.get_ticks_usec() - from) / 1000.0)
	times.sort()
	print("[CAPTURA] %s: mediana %.1f ms, peor %.1f ms" % [what, times[times.size() / 2], times[-1]])


func _shot(shot_name: String, settle: int = 3) -> void:
	for i in settle:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join("%s%s.png" % [_prefix, shot_name])
	print("[CAPTURA] %s -> %s" % [path, error_string(root.get_texture().get_image().save_png(path))])
