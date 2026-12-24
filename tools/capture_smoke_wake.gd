extends SceneTree

## JUG-222: capturas del humo que reacciona a cuerpos que lo cruzan y al disparo. Con ventana (GPU):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_smoke_wake.gd -- <carpeta> <modo>
##     [sin|sin_apartar]
## Modos:
## - `pluma`: el Bradley cruza de través la pluma de una granada de mano a 5 m del bote (la parte más espesa,
##   a ras del suelo).
## - `fosforo`: el Bradley tira su salva y arranca: cruza la cortina de fósforo a los ~3–5 s, cuando está
##   espesa y baja.
## - `canon`: el Bradley quieto junto a la pluma dispara el cañón hacia ella (0, 0,2 y 1 s).
## - `parado` (JUG-223): el Bradley quieto en la pluma a 5 m del bote desde antes de tirarla (20 y 25 s).
## - `soldado`: un soldado corre de través por la pluma a 4 m del bote (laboratorio de explosiones).
## Momentos: antes, adentro, saliendo, 1 s y 3 s después; vistas baja de costado (viento arriba), baja desde
## atrás (por el camino) y desde arriba. `sin` al final: lo mismo sin empuje (el antes); `sin_apartar`: con
## empuje pero borrando el humo de adentro del cuerpo en vez de apartarlo (JUG-222); tools/side_by_side.gd
## junta los pares. Imprime [MEDIDA] con el tiempo de cuadro mientras el cuerpo está en el humo.

const VEHICLE_LAB: String = "res://content/maps/labs/lab_vehicle.tscn"
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")

var _out_dir: String
var _camera: Camera3D
var _frame_total: float = 0.0
var _frame_worst: float = 0.0
var _frames: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var mode := args[1] if args.size() > 1 else "pluma"
	# `sin`: sin el empuje de los cuerpos ni la onda del cañón (para comparar antes y después).
	if args.has("sin"):
		SmokeVolumes.push_bodies = false
	# JUG-223 `sin_apartar`: los cuerpos son obstáculo pero borran el humo de las celdas que ocupan (JUG-222).
	if args.has("sin_apartar"):
		SmokeFluid.push_smoke_aside = false
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if mode == "soldado":
		await _soldier()
	else:
		await _vehicle(mode)
	print("[MEDIDA] %s: cuadro con el cuerpo en el humo: medio %.2f ms, peor %.2f ms (%d cuadros)" % [
		mode, _frame_total / maxf(_frames, 1), _frame_worst, _frames])
	quit()


func _vehicle(mode: String) -> void:
	var lab: VehicleLab = (load(VEHICLE_LAB) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	root.add_child(lab)
	await _physics(2)
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	lab.camera_locked = true
	_camera = lab.camera
	var v := lab.vehicle
	var wind := Vector3(SmokeFluid.DEFAULT_WIND.x, 0.0, SmokeFluid.DEFAULT_WIND.z).normalized()
	# El camino va de través al viento: la pluma lo cruza de costado.
	var fwd := wind.cross(Vector3.UP).normalized()
	var start := v.global_position
	v.place_on_ground(Vector3(start.x, VehicleLab.ground_height(start.x, start.z), start.z), atan2(-fwd.x, -fwd.z))
	await _physics(90)
	start = v.global_position
	var cross := start + fwd * 32.0
	cross.y = VehicleLab.ground_height(cross.x, cross.z)
	var side_dir := -wind
	if mode == "parado":
		v.place_on_ground(cross, atan2(-fwd.x, -fwd.z))
		await _physics(60)
		var bote_p := cross - wind * 5.0
		bote_p.y = VehicleLab.ground_height(bote_p.x, bote_p.z)
		lab.smoke.add_cloud(bote_p)
		await _physics(60 * 20)
		var side_p := cross + side_dir * 17.0 - fwd * 6.0 + Vector3.UP * 2.2
		var back_p := cross - fwd * 24.0 + side_dir * 3.0 + Vector3.UP * 2.6
		await _views("parado_20s", side_p, back_p, cross + Vector3.UP * 30.0, cross, fwd)
		await _physics(60 * 5)
		await _views("parado_25s", side_p, back_p, cross + Vector3.UP * 30.0, cross, fwd)
		return
	if mode == "fosforo":
		# La salva sale hacia adelante de la torreta: el vehículo arranca enseguida y la cruza a los ~4 s.
		v.fire_smoke_grenades()
		v.set_drive(1.0, 0.0)
	else:
		var bote := cross - wind * (5.0 if mode == "pluma" else 6.0)
		bote.y = VehicleLab.ground_height(bote.x, bote.z)
		lab.smoke.add_cloud(bote)
		await _physics(60 * 20)
	var above := cross + Vector3.UP * 30.0
	# Con el fósforo la cortina es ancha: la cámara de costado va más lejos para quedar fuera.
	var low_side := cross + side_dir * (55.0 if mode == "fosforo" else 17.0) - fwd * 6.0 + Vector3.UP * (4.0 if mode == "fosforo" else 2.2)
	var low_back := cross - fwd * 24.0 + side_dir * 3.0 + Vector3.UP * 2.6
	if mode == "canon":
		v.set_drive(0.4, 0.0)
		while (v.global_position - cross).dot(fwd) < -14.0:
			await physics_frame
		v.set_drive(0.0, 0.0)
		v.set_brake(true)
		await _physics(180)
		print("[MEDIDA] canon: vehículo a %.1f m del medio de la pluma, rapidez %.2f m/s" % [
			(v.global_position - cross).dot(fwd), v.linear_velocity.length()])
		await _shot("canon_antes_costado", low_side, cross)
		var shots := v.gun.shots_fired
		v.set_trigger(true)
		for i in 30:
			await physics_frame
			if v.gun.shots_fired > shots:
				break
		v.set_trigger(false)
		await _shot("canon_0_0s_costado", low_side, cross)
		await _physics(12)
		await _shot("canon_0_2s_costado", low_side, cross)
		await _physics(48)
		await _shot("canon_1_0s_costado", low_side, cross)
		await _shot("canon_1_0s_arriba", above, cross, fwd)
		return
	if mode != "fosforo":
		v.set_drive(0.7, 0.0)
	var marks: Array = [[-9.0, "antes"], [0.0, "adentro"], [6.0, "saliendo"]]
	for mark: Array in marks:
		var guard := 0
		while (v.global_position - cross).dot(fwd) < float(mark[0]) and guard < 60 * 20:
			guard += 1
			await _timed_frame()
		print("[MEDIDA] %s %s: a %.1f m del cruce, %.1f m/s" % [mode, mark[1],
			(v.global_position - cross).dot(fwd), v.linear_velocity.length()])
		await _views("%s_%s" % [mode, mark[1]], low_side, low_back, above, cross, fwd)
	for i in 60:
		await _timed_frame()
	await _views("%s_1s_despues" % mode, low_side, low_back, above, cross, fwd)
	for i in 120:
		await _timed_frame()
	await _views("%s_3s_despues" % mode, low_side, low_back, above, cross, fwd)


func _views(prefix: String, low_side: Vector3, low_back: Vector3, above: Vector3, cross: Vector3, fwd: Vector3) -> void:
	await _shot(prefix + "_costado", low_side, cross + Vector3.UP * 1.0)
	await _shot(prefix + "_atras", low_back, cross + Vector3.UP * 1.0)
	await _shot(prefix + "_arriba", above, cross, fwd)


func _soldier() -> void:
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	_camera = Camera3D.new()
	_camera.fov = 50.0
	lab.add_child(_camera)
	_camera.make_current()
	var soldier: Soldier = lab.registry.soldiers()[0]
	var wind := Vector3(SmokeFluid.DEFAULT_WIND.x, 0.0, SmokeFluid.DEFAULT_WIND.z).normalized()
	var across := wind.cross(Vector3.UP).normalized()
	# El soldado corre de través a la pluma, a 4 m del bote (la parte más espesa).
	var start := soldier.global_position
	var cross := start + across * 12.0
	var bote := lab.map.on_ground(cross - wind * 4.0)
	lab.smoke.add_cloud(bote)
	await _physics(60 * 15)
	var finish := lab.map.on_ground(start + across * 26.0)
	soldier.move_to(finish, 0.5, Locomotion.SPRINT_SPEED)
	# Bajas a 10–12 m (de costado, viento arriba y algo al costado del bote; desde atrás por su camino) y desde
	# arriba a 12 m.
	var low_side := cross - wind * 11.0 - across * 4.0 + Vector3.UP * 1.8
	var low_back := cross - across * 12.0 - wind * 2.0 + Vector3.UP * 2.2
	var above := cross + Vector3.UP * 12.0
	var marks: Array = [[-6.0, "antes"], [0.0, "adentro"], [4.0, "saliendo"]]
	for mark: Array in marks:
		var guard := 0
		while (soldier.global_position - cross).dot(across) < float(mark[0]) and guard < 600:
			guard += 1
			await _timed_frame()
		print("[MEDIDA] soldado %s: a %.1f m del medio de la pluma, rapidez %.1f m/s" % [mark[1],
			(soldier.global_position - cross).dot(across), soldier.velocity.length()])
		await _views("soldado_%s" % mark[1], low_side, low_back, above, cross, across)
	for i in 60:
		await _timed_frame()
	await _views("soldado_1s_despues", low_side, low_back, above, cross, across)
	for i in 120:
		await _timed_frame()
	await _views("soldado_3s_despues", low_side, low_back, above, cross, across)


func _timed_frame() -> void:
	var stamp := Time.get_ticks_usec()
	await process_frame
	var ms := (Time.get_ticks_usec() - stamp) / 1000.0
	_frame_total += ms
	_frame_worst = maxf(_frame_worst, ms)
	_frames += 1


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _shot(file_name: String, from: Vector3, at: Vector3, up: Vector3 = Vector3.UP) -> void:
	_camera.look_at_from_position(from, at, up)
	paused = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name + ".png")
	root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s" % path)
	paused = false
