extends SceneTree

## JUG-211: capturas del laboratorio de vehículos y coste por cuadro con ventana. Uso:
##   Godot --resolution 1920x1080 --path . --script res://tools/capture_vehicles.gd -- <carpeta>
## Guarda: 01_quieto, 02_lomas_ruedas, 03_baches_costado, 04_torreta_menos20, 05_torreta_mas65,
## 06_oruga_cortada, 07_oruga_cortada_costado, 08_cuatro_vehiculos; e imprime [MEDIDA] con el tiempo de
## cuadro (sin vsync) y las llamadas de dibujo con 1 y con 4 vehículos.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"

var _out_dir: String
var _lab: VehicleLab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	root.add_child(_lab)
	await process_frame
	var v := _lab.vehicle
	await _physics(120)
	_lab.camera_mode = 0
	_set_orbit(0.7, 0.32, 13.0)
	await _shot("01_quieto.png")
	_report_frame("1 vehículo quieto")
	var single: Array[TrackedVehicle] = [v]
	await _measure("1 vehículo", single)
	# Lomas: sobre la loma chica de (22, −22) y en la fila de baches.
	v.place_on_ground(Vector3(19.0, VehicleLab.ground_height(19.0, -18.0), -18.0), 0.6)
	await _physics(150)
	_set_orbit(1.4, 0.25, 12.0)
	await _shot("02_lomas_ruedas.png")
	v.place_on_ground(Vector3(VehicleLab.BUMPS_X, VehicleLab.ground_height(VehicleLab.BUMPS_X, -21.2), -21.2), 0.0)
	await _physics(150)
	_lab.camera_mode = 1
	await _shot("03_baches_costado.png")
	print("[CAPTURA] compresiones en los baches: %s" % [v.state.wheel_compression])
	# Torreta girada con el cañón a −20 y +65 (con el arco de límites).
	v.place_on_ground(Vector3(0.0, 0.0, 0.0), 0.0)
	await _physics(90)
	v.show_limits = true
	v.aim_angles(90.0, -20.0)
	await _physics(200)
	_lab.camera_mode = 0
	_set_orbit(-0.2, 0.15, 11.0)
	await _shot("04_torreta_menos20.png")
	v.aim_angles(90.0, 65.0)
	await _physics(240)
	await _shot("05_torreta_mas65.png")
	print("[CAPTURA] torreta %.1f°, cañón %.1f°" % [rad_to_deg(v.state.turret_yaw), rad_to_deg(v.state.gun_pitch)])
	v.show_limits = false
	v.aim_angles(0.0, 0.0)
	# Oruga cortada.
	var side := v.global_transform * Vector3(v.rig.track_x(-1) - 1.2, 0.0, 0.3)
	side.y = VehicleLab.ground_height(side.x, side.z)
	_lab.explosive_index = 2
	_lab.blast_at(side)
	await _physics(30)
	_lab.camera_mode = 1
	await _shot("06b_oruga_cayendo.png")
	var loose := v.loose_tracks[0]
	var waited := 0
	while loose != null and not loose.is_settled and waited < 1000:
		await physics_frame
		waited += 1
	await _physics(240)
	_lab.camera_mode = 0
	_set_orbit(1.1, 0.35, 12.0)
	await _shot("06_oruga_cortada.png")
	_lab.camera_mode = 1
	await _shot("07_oruga_cortada_costado.png")
	# Cuatro vehículos andando.
	_lab.repair()
	var vehicles: Array[TrackedVehicle] = [v]
	for spot: Vector3 in [Vector3(-8.0, 0.0, 0.0), Vector3(8.0, 0.0, 0.0), Vector3(0.0, 0.0, 9.0)]:
		vehicles.append(_lab.spawn_vehicle(spot, 0.0, "CAP-%d" % vehicles.size()))
	await _physics(60)
	await _measure("4 vehículos", vehicles)
	_lab.camera_mode = 0
	_set_orbit(0.8, 0.5, 30.0)
	await _shot("08_cuatro_vehiculos.png")
	quit()


func _set_orbit(yaw: float, pitch: float, distance: float) -> void:
	_lab._orbit_yaw = yaw
	_lab._orbit_pitch = pitch
	_lab._orbit_distance = distance


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])


func _report_frame(label: String) -> void:
	print("[MEDIDA] %s: llamadas de dibujo %d, objetos %d, primitivas %d" % [label,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


## Con los vehículos andando y girando la torreta: tiempo de cuadro con ventana (sin vsync).
func _measure(label: String, vehicles: Array[TrackedVehicle]) -> void:
	for v in vehicles:
		v.set_drive(0.5, 0.4)
		v.aim_angles(120.0, 15.0)
	for i in 60:
		await process_frame
	var total := 0.0
	var worst := 0.0
	var scripts := 0.0
	var stamp := Time.get_ticks_usec()
	var frames := 240
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		total += ms
		worst = maxf(worst, ms)
		for v in vehicles:
			scripts += (v.last_physics_usec + v.last_visual_usec) / 1000.0
	for v in vehicles:
		v.set_drive(0.0, 0.0)
	print("[MEDIDA] %s andando: cuadro promedio %.2f ms (peor %.2f), scripts de los vehículos %.3f ms/cuadro" % [
		label, total / frames, worst, scripts / frames])
	_report_frame(label)
