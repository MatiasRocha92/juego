extends SceneTree

## JUG-302, JUG-303: páginas de la matriz, blanco por señalar, panel de comandante y apoyos cayendo. Uso:
##   Godot --resolution 1920x1080 --fixed-fps 60 --path . --script res://tools/capture_hud_orders.gd -- <carpeta> [prefijo]
## También mide el cuadro (mediana y peor) con la cortina de humo y la artillería.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HudCapture: GDScript = preload("res://tools/capture_bmis_hud.gd")

var _out: String
var _prefix: String = ""
var _lab: MapLab


func _initialize() -> void:
	HudSettings.persistent = false
	create_timer(95.0, true, false, true).timeout.connect(func() -> void:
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
	_lab.tactical_camera.center_on(Vector3(-4, 0, 22))
	_lab.selection.select_squad(_lab.squads.squad_of(_lab.player_units[0].entity_id), false)
	_lab.infantry_orders.set_march(Command.GAIT_TACTICAL)
	await _wait(90)
	var hud := _lab.bmis
	var sheet: Array[Image] = []
	for page: StringName in [BmisActionMatrix.INFANTRY, BmisActionMatrix.MARCH, BmisActionMatrix.CQB, BmisActionMatrix.HEAL, BmisActionMatrix.SQUADS, BmisActionMatrix.VEHICLE]:
		hud.matrix.show_page(page)
		sheet.append(await _shot(hud.matrix))
	var cell := sheet[0].get_size()
	var pages := Image.create(cell.x * 3, cell.y * 2, false, Image.FORMAT_RGB8)
	for i in sheet.size():
		@warning_ignore("integer_division")
		pages.blit_rect(sheet[i], Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * (i % 3), cell.y * (i / 3)))
	pages.save_png(_out.path_join(_prefix + "paginas.png"))
	hud.matrix.show_page(BmisActionMatrix.INFANTRY)
	var spot := _lab.map.on_ground(Vector3(6, 0, 16))
	_lab.infantry_orders.arm_grenade(GrenadeOrders.FRAG)
	root.warp_mouse(_lab.tactical_camera.camera.unproject_position(spot) * root.get_final_transform().get_scale())
	await _wait(12)
	_lab.target_picker._preview(_lab.target_picker.ray(_lab.tactical_camera.camera.unproject_position(spot)))
	_lab.target_picker.set_physics_process(false)
	_lab.target_picker.visible = true
	await _save("granada.png")
	_lab.target_picker.set_physics_process(true)
	_lab.target_picker.cancel()
	var front := LabField.facing_of("A")
	print("[CAPTURA] humo %s · artillería %s" % [_lab.support_calls.request(SupportCallService.call_by_id("smoke_screen"), _lab.map.on_ground(Vector3(-4, 0, 4)), "A", front),
		_lab.support_calls.request(SupportCallService.call_by_id("artillery"), _lab.map.on_ground(Vector3(10, 0, -22)), "A", front)])
	_lab.tactical_camera.center_on(Vector3(0, 0, -8))
	_lab.tactical_camera.zoom(-6)
	hud.commander.press(SupportCallService.call_by_id("mortars"))
	_lab.target_picker.set_physics_process(false)
	_lab.target_picker._preview(_lab.target_picker.ray(_lab.tactical_camera.camera.unproject_position(_lab.map.on_ground(Vector3(2, 0, 12)))))
	await _save("comandante.png")
	_lab.target_picker.set_physics_process(true)
	_lab.target_picker.cancel()
	var times := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	# Por reloj de simulación: sin sincronía vertical hay muchos cuadros por segundo.
	var start_tick := _lab.clock.tick
	var shot := false
	while _lab.clock.tick - start_tick < 60 * 19:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		if times[-1] > 30.0:
			print("[MEDIDA] a los %.1f s: %.1f ms" % [(_lab.clock.tick - start_tick) / 60.0, times[-1]])
		last = now
		if not shot and _lab.clock.tick - start_tick >= 60 * 12:
			shot = true
			await _save("cortina.png")
			last = Time.get_ticks_usec()
	times.sort()
	print("[MEDIDA] cuadro: mediana %.1f ms, 99 %% %.1f ms, peor %.1f ms" % [times[times.size() / 2], times[int(times.size() * 0.99)], times[-1]])
	await _save("apoyos.png")
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(part: Control) -> Image:
	await _wait(12)
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	return picture.get_region(Rect2i(root.get_final_transform() * part.get_global_rect()))


func _save(file: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	print("[CAPTURA] ", file, " ", error_string(root.get_texture().get_image().save_png(_out.path_join(_prefix + file))))
