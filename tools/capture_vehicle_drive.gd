extends SceneTree

## JUG-215: capturas del manejo de RTS del laboratorio de vehículos. Uso:
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_vehicle_drive.gd -- <carpeta>
## Guarda: 01_curva_35kmh_desde_arriba (steer 1 a 35 km/h sin frenar, con la trayectoria: amarillo
## antes de girar, verde girando, marcas cada segundo), 02_ruta_conductor_desde_arriba (el conductor
## sigue tres puntos con esquinas de 90°, trayectoria pintada por velocidad), 03_seleccionado_con_ruta
## (vista RTS: anillo de selección, ruta con puntos de paso y HUD con el estado de la orden) y
## 04_reversa_desde_arriba. Imprime [CAPTURA] con los números de cada tramo.
## JUG-217 (con `-- <carpeta> --jug217` solo estas): 05_ruta_rodea_obstaculos_desde_arriba (pista de
## obstáculos: ruta calculada en verde y trayectoria), 06_formacion_desde_arriba (tres vehículos en cuña),
## 07_hud_compacto (vista RTS con la línea de estado, la ayuda plegada y el panel de selección),
## 08_hud_ayuda_abierta y 09_juego_principal_vehiculo_seleccionado (partida de un mapa con el Bradley
## azul seleccionado junto a soldados y su ruta).

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"

var _out_dir: String
var _lab: VehicleLab
var _trail := ImmediateMesh.new()
var _trail_points := PackedVector3Array()
var _trail_colors := PackedColorArray()
var _trail_instance := MeshInstance3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	root.add_child(_lab)
	await process_frame
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	_trail_instance.mesh = _trail
	_trail_instance.material_override = material
	_trail_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lab.add_child(_trail_instance)
	var v := _lab.vehicle
	if not args.has("--jug217"):
		await _curve_shot(v)
		await _route_shot(v)
		await _selected_shot(v)
		await _reverse_shot(v)
	await _obstacle_shot(v)
	await _formation_shot(v)
	await _hud_shots(v)
	await _main_game_shot()
	quit()


## JUG-217: el conductor cruza la pista de obstáculos (portón, muro largo, árboles) con la navegación.
func _obstacle_shot(v: TrackedVehicle) -> void:
	_clear_trail()
	_lab.selected.clear()
	await _physics(1)
	v.place_on_ground(Vector3(-60.0, VehicleLab.ground_height(-60.0, 92.0), 92.0), 0.0)
	await _physics(60)
	var list: Array[TrackedVehicle] = [v]
	_lab.select_vehicles(list)
	var target := Vector3(-62.0, VehicleLab.ground_height(-62.0, 44.0), 44.0)
	_lab.order_move(target)
	await _physics(3)
	var driver := _lab.drivers[v]
	var planned := driver.route.duplicate()
	var start := v.global_position
	var frames := 0
	while driver.is_moving() and frames < 60 * 90:
		await physics_frame
		frames += 1
		_sample(v, Color(1.0, 0.85, 0.2), frames)
	# La ruta calculada, en verde (desde donde salió).
	var previous := start
	for point in planned:
		_trail_points.append_array([previous + Vector3.UP * 0.5, point + Vector3.UP * 0.5])
		_trail_colors.append_array([Color(0.3, 1.0, 0.4), Color(0.3, 1.0, 0.4)])
		previous = point
	_cross(target, Color.WHITE)
	_draw_trail()
	print("[CAPTURA] pista de obstáculos: %s en %.1f s, %d puntos de ruta, a %.2f m (celdas evaluadas %d, plan %d µs)" % [
		driver.status_name(), frames / 60.0, planned.size(), GroundMath.flat(target - v.global_position).length(),
		_lab.navigation.cells_sampled, _lab.navigation.last_plan_usec])
	_lab.selected.clear()
	_top_view(Vector3(-66.0, 0.0, 64.0), 66.0)
	await _shot("05_ruta_rodea_obstaculos_desde_arriba.png")


## JUG-217: tres vehículos en cuña (20 m) hacia un punto, sin cruzarse.
func _formation_shot(v: TrackedVehicle) -> void:
	_clear_trail()
	await _physics(1)
	v.place_on_ground(Vector3(40.0, VehicleLab.ground_height(40.0, 80.0), 80.0), 0.0)
	var second := _lab.spawn_vehicle(Vector3(52.0, 0.0, 84.0), 0.0, "BRADLEY-2")
	var third := _lab.spawn_vehicle(Vector3(64.0, 0.0, 80.0), 0.0, "BRADLEY-3")
	await _physics(60)
	var list: Array[TrackedVehicle] = [v, second, third]
	_lab.select_vehicles(list)
	var target := Vector3(52.0, VehicleLab.ground_height(52.0, 10.0), 10.0)
	_lab.order_move(target)
	var frames := 0
	var moving := true
	var colors: Array[Color] = [Color(1.0, 0.85, 0.2), Color(0.4, 0.8, 1.0), Color(1.0, 0.45, 0.8)]
	var last_points: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF]
	while moving and frames < 60 * 60:
		await physics_frame
		frames += 1
		moving = false
		for i in list.size():
			moving = moving or _lab.drivers[list[i]].is_moving()
			_sample_own(list[i], colors[i], frames, last_points, i)
		if frames == 60 * 6:
			_draw_trail()
			_top_view(Vector3(52.0, 0.0, 45.0), 80.0)
			await _shot("06_formacion_desde_arriba.png")
	for spot in _lab.last_spots:
		_cross(spot, Color.WHITE)
	_draw_trail()
	print("[CAPTURA] formación: %.1f s, lugares %s" % [frames / 60.0, _lab.last_spots])
	_top_view(Vector3(52.0, 0.0, 45.0), 80.0)
	await _shot("06b_formacion_llegada_desde_arriba.png")


## JUG-217: HUD compacto en vista RTS (seleccionados con una orden en curso), con la ayuda plegada y abierta.
func _hud_shots(v: TrackedVehicle) -> void:
	_clear_trail()
	_draw_trail()
	_lab.order_move(Vector3(10.0, VehicleLab.ground_height(10.0, -40.0), -40.0))
	await _physics(120)
	_lab.camera_locked = false
	_lab.camera_mode = VehicleLab.CAMERA_RTS
	_lab.tactical.center_on(Vector3(30.0, 0.0, -10.0))
	_lab.tactical.distance = 75.0
	await _shot("07_hud_compacto.png")
	_lab.toggle_help()
	await _shot("08_hud_ayuda_abierta.png")
	_lab.toggle_help()
	_lab.order_stop()
	await _physics(60)


## JUG-217: partida de un mapa con el Bradley azul seleccionado junto a dos soldados, yendo a un punto.
func _main_game_shot() -> void:
	_lab.queue_free()
	await process_frame
	var map := MapData.create(128, "jug217_captura")
	map.add_spawn("A", Vector3(-20, 0, 10), 0.0, 3)
	map.add_spawn("B", Vector3(50, 0, -55), 180.0, 2)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(-18, 0, -18), 0.0, {"seed": 4})
	house.y = MapObjectBuilder.auto_base_height(map, house)
	MapLab.pending_map = map
	var game: MapLab = (load(MapLab.PLAY_SCENE_PATH) as PackedScene).instantiate()
	root.add_child(game)
	if not game.is_ready_for_commands:
		await game.ready_for_commands
	await _physics(30)
	var force := game.vehicle_force
	var v := force.vehicles[0]
	game.tactical_camera.center_on(v.global_position + Vector3(0.0, 0.0, -12.0))
	game.tactical_camera.distance = 70.0
	await process_frame
	var size := Vector2(root.size)
	game.selection.select_in_rect(Rect2(Vector2.ZERO, size), false)
	var goal := game.map.on_ground(Vector3(-18.0, 0.0, -36.0))
	var spots := force.order_move(game.selection.selected_vehicles(), goal)
	for spot in spots:
		OrderMarker.spawn(game.markers_root, spot, true)
	await _physics(90)
	await _shot_game("09_juego_principal_vehiculo_seleccionado.png")
	print("[CAPTURA] juego principal: %d soldados y %d vehículo seleccionados; vehículo %s, ruta de %d puntos (rodea la casa: %s)" % [
		game.selection.selected_ids().size(), game.selection.selected_vehicles().size(), force.status_text(v),
		force.drivers[v].route.size(), force.drivers[v].route])
	MapLab.pending_map = null


func _shot_game(file_name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])


## Curva a 35 km/h con steer 1 en la zona llana del este del terreno.
func _curve_shot(v: TrackedVehicle) -> void:
	_clear_trail()
	v.place_on_ground(Vector3(50.0, VehicleLab.ground_height(50.0, 85.0), 85.0), 0.0)
	await _physics(60)
	var throttle := 35.0 / v.definition.max_speed_field_kmh
	v.set_drive(throttle, 0.0)
	var frames := 0
	while v.forward_speed() < 35.0 / 3.6 - 0.2 and frames < 900:
		await physics_frame
		frames += 1
		_sample(v, Color(1.0, 0.85, 0.2), frames)
	var entry := v.forward_speed()
	v.set_drive(throttle, 1.0)
	var min_speed := INF
	for i in 60 * 9:
		await physics_frame
		min_speed = minf(min_speed, v.forward_speed())
		_sample(v, Color(0.3, 1.0, 0.4), i)
	v.set_drive(0.0, 0.0)
	print("[CAPTURA] curva: entró a %.1f km/h, mínima en la curva %.1f km/h, giro %.1f °/s" % [entry * 3.6, min_speed * 3.6, rad_to_deg(absf(v.yaw_rate()))])
	_draw_trail()
	_top_view(Vector3(62.0, 0.0, 45.0), 70.0)
	await _shot("01_curva_35kmh_desde_arriba.png")
	v.set_brake(true)
	await _physics(240)
	v.set_brake(false)


## El conductor sigue una ruta de tres puntos con esquinas de 90° (trayectoria por velocidad).
func _route_shot(v: TrackedVehicle) -> void:
	_clear_trail()
	await _physics(1)
	v.place_on_ground(Vector3(50.0, VehicleLab.ground_height(50.0, 85.0), 85.0), 0.0)
	await _physics(60)
	var driver := _lab.drivers[v]
	var points: Array[Vector3] = [Vector3(50.0, 0.0, 40.0), Vector3(85.0, 0.0, 40.0), Vector3(85.0, 0.0, -5.0)]
	for point in points:
		point.y = VehicleLab.ground_height(point.x, point.z)
		driver.add_waypoint(point)
	var frames := 0
	var min_speed := INF
	while driver.is_moving() and frames < 60 * 60:
		await physics_frame
		frames += 1
		var speed := v.forward_speed()
		if driver.status == VehicleDriver.Status.MOVING and frames > 120:
			min_speed = minf(min_speed, speed)
		_sample(v, Color(1.0, 0.25, 0.2).lerp(Color(0.3, 1.0, 0.4), clampf(speed / 10.0, 0.0, 1.0)), frames)
	for point in points:
		_cross(point, Color(1.0, 1.0, 1.0))
	print("[CAPTURA] ruta: %s en %.1f s, velocidad mínima en marcha (después de arrancar) %.1f km/h, final a %.2f m" % [
		driver.status_name(), frames / 60.0, min_speed * 3.6, GroundMath.flat(points[2] - v.global_position).length()])
	_draw_trail()
	_top_view(Vector3(68.0, 0.0, 40.0), 70.0)
	await _shot("02_ruta_conductor_desde_arriba.png")


## Vista RTS: el vehículo seleccionado con una ruta de tres puntos recién ordenada.
func _selected_shot(v: TrackedVehicle) -> void:
	_clear_trail()
	_draw_trail()
	# Colocar dentro del paso de física: colocado justo después de dibujar, Jolt lo devuelve a donde estaba.
	await _physics(1)
	v.place_on_ground(Vector3(0.0, VehicleLab.ground_height(0.0, 10.0), 10.0), 0.0)
	await _physics(60)
	var list: Array[TrackedVehicle] = [v]
	_lab.select_vehicles(list)
	_lab.order_move(Vector3(0.0, VehicleLab.ground_height(0.0, -25.0), -25.0))
	_lab.order_move(Vector3(25.0, VehicleLab.ground_height(25.0, -40.0), -40.0), true)
	_lab.order_move(Vector3(45.0, VehicleLab.ground_height(45.0, -20.0), -20.0), true)
	OrderMarker.spawn(_lab, Vector3(45.0, VehicleLab.ground_height(45.0, -20.0), -20.0), true)
	await _physics(150)
	_lab.camera_locked = false
	_lab.camera_mode = VehicleLab.CAMERA_RTS
	_lab.tactical.center_on(Vector3(16.0, 0.0, -16.0))
	_lab.tactical.distance = 70.0
	await _shot("03_seleccionado_con_ruta.png")
	print("[CAPTURA] seleccionado: orden %s, faltan %.0f m, %.1f km/h, en %s, puntos %s" % [_lab.drivers[v].status_name(),
		_lab.drivers[v].remaining_distance(), v.forward_speed() * 3.6, v.global_position, _lab.drivers[v].waypoints])
	_lab.order_stop()
	await _physics(300)


## Reversa corta: destino 15 m detrás.
func _reverse_shot(v: TrackedVehicle) -> void:
	_clear_trail()
	_lab.selected.clear()
	await _physics(1)
	v.place_on_ground(Vector3(60.0, VehicleLab.ground_height(60.0, 40.0), 40.0), 0.0)
	await _physics(60)
	var driver := _lab.drivers[v]
	var target := Vector3(63.0, 0.0, 55.0)
	target.y = VehicleLab.ground_height(target.x, target.z)
	driver.move_to(target)
	var frames := 0
	while driver.is_moving() and frames < 60 * 30:
		await physics_frame
		frames += 1
		_sample(v, Color(0.4, 0.7, 1.0), frames)
	_cross(target, Color(1.0, 1.0, 1.0))
	_draw_trail()
	print("[CAPTURA] reversa: %s en %.1f s, a %.2f m" % [driver.status_name(), frames / 60.0, GroundMath.flat(target - v.global_position).length()])
	_top_view(Vector3(61.0, 0.0, 48.0), 30.0)
	await _shot("04_reversa_desde_arriba.png")


func _sample(v: TrackedVehicle, color: Color, frame: int) -> void:
	if frame % 4 != 0:
		return
	var point := v.global_position - v.global_transform.basis.y * v.rig.ground_offset + Vector3.UP * 0.3
	if not _trail_points.is_empty():
		_trail_points.append(_trail_points[_trail_points.size() - 1])
		_trail_colors.append(color)
		_trail_points.append(point)
		_trail_colors.append(color)
	else:
		_trail_points.append(point)
		_trail_colors.append(color)
	# Marca cada segundo: un trazo corto a lo ancho.
	if frame % 60 == 0:
		var side := v.global_transform.basis.x.normalized()
		_trail_points.append_array([point - side * 2.0, point + side * 2.0])
		_trail_colors.append_array([Color.WHITE, Color.WHITE])
	# Mantener pares (líneas sueltas).
	if _trail_points.size() % 2 == 1:
		_trail_points.append(point)
		_trail_colors.append(color)


func _cross(point: Vector3, color: Color) -> void:
	for corner: Vector3 in [Vector3(1.5, 0.0, 1.5), Vector3(1.5, 0.0, -1.5)]:
		_trail_points.append_array([point + corner + Vector3.UP * 0.3, point - corner + Vector3.UP * 0.3])
		_trail_colors.append_array([color, color])


func _clear_trail() -> void:
	_trail_points.clear()
	_trail_colors.clear()


func _draw_trail() -> void:
	_trail.clear_surfaces()
	if _trail_points.size() < 2:
		return
	_trail.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in _trail_points.size() - _trail_points.size() % 2:
		_trail.surface_set_color(_trail_colors[i])
		_trail.surface_add_vertex(_trail_points[i])
	_trail.surface_end()


## Cámara del laboratorio mirando hacia abajo (ortográfica, `size` m de alto visible).
func _top_view(center: Vector3, size: float) -> void:
	_lab.camera_locked = true
	_lab.camera_mode = VehicleLab.CAMERA_CHASE
	var cam := _lab.camera
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), center + Vector3.UP * 120.0)
	cam.make_current()


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])
	_lab.camera.projection = Camera3D.PROJECTION_PERSPECTIVE


## Trayectoria de un vehículo entre varios (cada uno con su último punto en `last_points[index]`).
func _sample_own(v: TrackedVehicle, color: Color, frame: int, last_points: Array[Vector3], index: int) -> void:
	if frame % 6 != 0:
		return
	var point := v.global_position - v.global_transform.basis.y * v.rig.ground_offset + Vector3.UP * 0.3
	if last_points[index].is_finite():
		_trail_points.append_array([last_points[index], point])
		_trail_colors.append_array([color, color])
	last_points[index] = point
