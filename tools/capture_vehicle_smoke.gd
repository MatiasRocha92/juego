extends SceneTree

## JUG-216: capturas de la pantalla de humo del Bradley (salva de 8 granadas M76) con el humo volumétrico,
## y del humo de motor. Arma en el laboratorio de vehículos lo que el mapa debe tener (SolidField,
## SmokeVolumes, SmokeService) y se lo pasa al vehículo con `set_smoke_services`. Uso (con ventana, GPU):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_vehicle_smoke.gd -- <carpeta>
## Guarda 21_salva_1s, 22_salva_3s, 23_salva_10s (desde atrás y arriba), 24_frente_10s (desde 120 m
## adelante: el vehículo no se ve), 25_humo_motor (andando con el humo de motor), e imprime [MEDIDA] con el
## tiempo de cuadro mientras la cortina está en el aire.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"

var _out_dir: String
var _lab: VehicleLab
var _smoke: SmokeService
var _volumes: SmokeVolumes


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	root.add_child(_lab)
	await _physics(2)
	# El laboratorio ya arma SolidField, SmokeVolumes y SmokeService (JUG-216) y se los pasa al vehículo.
	_smoke = _lab.smoke
	_volumes = _lab.smoke_volumes
	var volumetric := not _volumes.volumes.is_empty()
	print("[CAPTURA] humo volumétrico: %s" % ("sí" if volumetric else "no (sin GPU)"))
	var v := _lab.vehicle
	_lab.camera_locked = true
	await _physics(90)
	_look(v, Vector3(4.0, 7.0, 14.0), Vector3(0.0, 2.0, -28.0))
	await _frozen_shot("20_antes.png")
	v.fire_smoke_grenades()
	await _physics(60)
	await _frozen_shot("21_salva_1s.png")
	await _physics(120)
	await _frozen_shot("22_salva_3s.png")
	var frame := await _measure(240)
	await _physics(180)
	await _frozen_shot("23_salva_10s.png")
	_look(v, Vector3(10.0, 3.0, -120.0), Vector3(0.0, 2.0, 0.0))
	await _frozen_shot("24_frente_10s.png")
	print("[MEDIDA] cortina en el aire: cuadro medio %.2f ms, peor %.2f ms; nubes %d, volúmenes activos %d" % [
		frame.x, frame.y, _smoke.cloud_count, _volumes.active_count()])
	# Humo de motor andando, lejos de la cortina.
	v.place_on_ground(Vector3(60.0, VehicleLab.ground_height(60.0, 80.0), 80.0), 0.0)
	await _physics(30)
	v.set_engine_smoke(true)
	v.set_drive(0.6, 0.0)
	await _physics(60 * 8)
	_look(v, Vector3(12.0, 6.0, 10.0), Vector3(0.0, 1.5, 12.0))
	await _frozen_shot("25_humo_motor.png")
	print("[CAPTURA] nubes de motor: %d" % v.smoke_launcher.engine_clouds)
	quit()


func _look(v: TrackedVehicle, from_local: Vector3, at_local: Vector3) -> void:
	var xf := v.global_transform
	_lab.camera.global_position = xf * from_local
	_lab.camera.look_at(xf * at_local, Vector3.UP)


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


## Tiempo de cuadro con ventana durante `frames` cuadros (ms): media y peor.
func _measure(frames: int) -> Vector2:
	var total := 0.0
	var worst := 0.0
	var stamp := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		total += ms
		worst = maxf(worst, ms)
	return Vector2(total / frames, worst)


func _frozen_shot(file_name: String) -> void:
	paused = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])
	paused = false
