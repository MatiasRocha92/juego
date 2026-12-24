extends SceneTree

## JUG-214: capturas del disparo del M242 en el laboratorio de vehículos y tiempo de cuadro con
## ventana durante una ráfaga. Uso:
##   Godot --resolution 1920x1080 --fixed-fps 60 --path . --script res://tools/capture_vehicle_gun.gd -- <carpeta>
## Guarda: 11_rafaga_vainas_aire, 12_vainas_suelo, 13a_cano_reposo, 13b_cano_retroceso,
## 14_rafaga_trazadores; e imprime [MEDIDA] con el tiempo de cuadro de una ráfaga a 200/min.
## Para sacar la foto en un instante justo se pausa el árbol (física incluida): la imagen
## muestra el estado real de la simulación en ese cuadro.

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
	_lab.with_sound = false
	root.add_child(_lab)
	await process_frame
	var v := _lab.vehicle
	await _physics(120)
	v.aim_angles(0.0, 4.0)
	await _physics(60)
	_lab.camera_locked = true
	# Ráfaga a 200/min vista desde adelante a la izquierda, a la altura del mantelete.
	_look(v, Vector3(-2.6, 2.9, -3.6), Vector3(0.0, 2.2, -0.9))
	v.gun.set_fire_mode(2)
	v.set_trigger(true)
	await _physics(18 * 3 + 9)
	await _frozen_shot("11_rafaga_vainas_aire.png")
	print("[CAPTURA] vainas en el aire %d, en el suelo %d, sobre el casco %d" % [_lab.cases.active_count(), _lab.cases.ground_count(), _lab.cases.rider_count()])
	# Ráfaga desde atrás y arriba, apenas hacia abajo: trazadores e impactos a ~70 m.
	v.aim_angles(0.0, -2.0)
	_look(v, Vector3(3.0, 5.0, 9.0), Vector3(0.0, 0.5, -45.0))
	await _physics(60)
	var shots := v.gun.shots_fired
	while v.gun.shots_fired == shots:
		await physics_frame
	await _physics(3)
	await _frozen_shot("14_rafaga_trazadores.png")
	v.aim_angles(0.0, 4.0)
	_look(v, Vector3(-2.6, 2.9, -3.6), Vector3(0.0, 2.2, -0.9))
	await _measure_burst(v)
	v.set_trigger(false)
	await _physics(420)
	# Vainas en el suelo y en el casco, de cerca.
	_look(v, Vector3(-3.4, 1.6, -3.4), Vector3(-1.2, 0.3, -2.2))
	await _frozen_shot("12_vainas_suelo.png")
	print("[CAPTURA] vainas en el suelo %d, sobre el casco %d" % [_lab.cases.ground_count(), _lab.cases.rider_count()])
	# Retroceso: el caño de costado, en reposo y en el cuadro de mayor recorrido.
	v.aim_angles(0.0, 0.0)
	await _physics(120)
	_look(v, Vector3(-2.2, 2.35, -1.6), Vector3(0.05, 2.28, -1.4))
	await _frozen_shot("13a_cano_reposo.png")
	v.gun.set_fire_mode(0)
	v.set_trigger(true)
	# `physics_frame` llega antes del paso: se espera a que el disparo ocurra y un paso más
	# (el caño llega atrás del todo ~14 ms después del disparo).
	var before := v.gun.shots_fired
	while v.gun.shots_fired == before:
		await physics_frame
	v.set_trigger(false)
	await _physics(1)
	await _frozen_shot("13b_cano_retroceso.png")
	print("[CAPTURA] retroceso en la foto: %.1f cm" % (v.gun.recoil_offset() * 100.0))
	quit()


func _look(v: TrackedVehicle, from_local: Vector3, at_local: Vector3) -> void:
	var xf := v.global_transform
	_lab.camera.global_position = xf * from_local
	_lab.camera.look_at(xf * at_local, Vector3.UP)


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


## Pausa el árbol (y la física), saca la foto y lo vuelve a poner en marcha.
func _frozen_shot(file_name: String) -> void:
	paused = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])
	paused = false


## Tiempo de cuadro con ventana (sin vsync) durante 10 s de ráfaga a 200/min.
func _measure_burst(v: TrackedVehicle) -> void:
	var total := 0.0
	var worst := 0.0
	var frames := 600
	var stamp := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		total += ms
		worst = maxf(worst, ms)
	print("[MEDIDA] ráfaga a 200/min con ventana: cuadro medio %.2f ms (%.0f fps), peor %.2f ms; disparos %d, impactos %d; llamadas de dibujo %d" % [
		total / frames, 1000.0 / (total / frames), worst, v.gun.shots_fired, _lab.projectiles.impact_count,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
