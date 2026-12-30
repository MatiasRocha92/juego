extends SceneTree

## JUG-297: capturas del HUD BMIS en una partida con caminos, casas, árboles y lomas. Uso:
##   Godot --resolution 1920x1080 --fixed-fps 60 --path . --script res://tools/capture_bmis_hud.gd -- <carpeta> [prefijo] [tamaño 0–100]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")

var _out: String
var _prefix: String = ""


func _initialize() -> void:
	HudSettings.persistent = false
	# Si algo falla a mitad de camino, no queda la ventana abierta.
	create_timer(80.0, true, false, true).timeout.connect(func() -> void:
		push_error("La captura no terminó a tiempo")
		quit(1))
	_run()


static func build_map() -> MapData:
	var map := MapData.create(192, "hud_captura")
	map.display_name = "Bravo-4"
	for iz in map.side():
		for ix in map.side():
			var p := map.vertex_position(ix, iz)
			var hill := 7.0 * exp(-Vector2(p.x - 55, p.z + 50).length_squared() / 900.0) + 4.0 * exp(-Vector2(p.x + 65, p.z + 45).length_squared() / 700.0)
			map.set_height(ix, iz, hill + 0.5 * sin(p.x * 0.05) * cos(p.z * 0.06))
	map.add_road("asphalt", 6.0, PackedVector2Array([Vector2(-94, 10), Vector2(-40, 4), Vector2(10, -6), Vector2(94, -14)]))
	map.add_road("dirt", 4.0, PackedVector2Array([Vector2(8, -6), Vector2(16, 30), Vector2(4, 62), Vector2(10, 94)]))
	for spot: Vector3 in [Vector3(-26, 0, -14), Vector3(-6, 0, -26), Vector3(30, 0, 14), Vector3(34, 0, 38), Vector3(-34, 0, 26)]:
		map.add_object("house", spot, 0.0, {"seed": int(spot.x) + 100})
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 70:
		var at := Vector3(rng.randf_range(-90, 90), 0, rng.randf_range(-90, -45))
		map.add_object(["tree", "tree_pine", "tree_broad", "tree_pine_tall"][i % 4], at, rng.randf() * 360.0)
	map.add_spawn("A", Vector3(-4, 0, 34), 0.0, 6)
	map.add_spawn("A", Vector3(-14, 0, 40), 0.0, 5)
	map.add_spawn("B", Vector3(20, 0, -70), 180.0, 6)
	return map


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else OS.get_user_data_dir()
	_prefix = args[1] if args.size() > 1 else ""
	if args.size() > 2:
		HudSettings.shared().set_size_percent(int(args[2]))
	DirAccess.make_dir_recursive_absolute(_out)
	MapLab.pending_map = build_map()
	var lab: MapLab = PLAY_SCENE.instantiate()
	root.add_child(lab)
	while not lab.is_ready_for_commands:
		await physics_frame
	print("[CAPTURA] relieve del mapa: %.0f ms" % lab.bmis.monitor.map.topo_msec)
	lab.perception.set_physics_process(false)
	lab.tactical_camera.center_on(Vector3(-4, 0, 26))
	lab.tactical_camera.rotate_yaw(-20.0)
	for i in 90:
		await physics_frame
	await _shot("1_sin_seleccion")
	lab.selection.select_squad(lab.squads.squad_of(lab.player_units[0].entity_id), false)
	lab.command_input.set_fire_stance(Soldier.FireStance.HOLD_FIRE)
	await _wait(30)
	await _shot("2_escuadron")
	var v := lab.vehicle_force.vehicles[0]
	lab.selection._apply([] as Array[Soldier], [v] as Array[TrackedVehicle])
	v.damage_model._damage_component_raw("engine", v.damage_model.max_health["engine"] * 0.7)
	v.damage_model._damage_component_raw("transmission", 9999.0)
	lab.tactical_camera.center_on(v.global_position + Vector3(0, 0, -10))
	lab.bmis.state.cycle_zoom()
	lab.vehicle_force.order_move([v], Vector3(0, 0, 10))
	await _wait(90)
	await _shot("3_vehiculo")
	HudSettings.shared().set_show_tools(true)
	lab.squad_panel.collapsed = false
	await _wait(20)
	await _shot("4_pruebas_y_escuadrones")
	HudSettings.shared().set_show_tools(false)
	lab.squad_panel.collapsed = true
	lab.game_menu.open()
	await _shot("5_menu")
	lab.game_menu.find_child("Tabs", true, false).current_tab = 2
	await _shot("6_menu_interfaz")
	lab.game_menu.close()
	await _shot_medevac(lab, v)
	quit()


## JUG-298: evacuación médica: con la camilla en camino y ya atendiendo a bordo.
func _shot_medevac(lab: MapLab, v: TrackedVehicle) -> void:
	lab.vehicle_force.order_stop([v])
	await _wait(120)
	for i in 2:
		var victim := lab.player_units[i]
		victim.global_position = lab.map.on_ground(v.to_global(Vector3(5.0 + i * 2.0, 0.0, 9.0 + i * 2.0)))
		await _wait(3)
		lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	lab.tactical_camera.center_on(v.to_global(Vector3(2, 0, 4)))
	lab.vehicle_force.order_medevac([v])
	for i in 60 * 20:
		await physics_frame
		if not lab.care.drags().is_empty():
			break
	await _wait(60)
	await _shot("7_evacuacion_camilla")
	for i in 60 * 40:
		await physics_frame
		if v.crew.medevac.loaded_count > 0 and v.crew.medevac.patient() != null:
			break
	await _shot("8_evacuacion_a_bordo")


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(shot_name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join("%s%s.png" % [_prefix, shot_name])
	print("[CAPTURA] %s -> %s" % [path, error_string(root.get_texture().get_image().save_png(path))])
