extends SceneTree

## JUG-314: la cámara nocturna del artillero ante explosiones, chispas y fuego. Con ventana:
##   Godot --resolution 1280x720 --fixed-fps 60 --path . --script res://tools/capture_night_vision.gd -- <carpeta> <modo>
## Modos: `he` (un 30 mm en el suelo), `chapa` (un 30 mm en un BMP), `titila` (cuadros seguidos de las chispas), `art` (un 155 mm), `rafaga` (diez 30 mm a 600/min),
## `fuego` (un vehículo ardiendo), `estalla` (un vehículo que explota), `propio` (el cañón propio), `medida` (tiempo de cuadro; sin --fixed-fps).
## Deja una hoja de 4 columnas por modo: noche_<modo>.png.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HudCapture: GDScript = preload("res://tools/capture_bmis_hud.gd")
const SHELL: VehicleWeaponDefinition = preload("res://content/definitions/vehicles/2a42_30mm_he.tres")
const A155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const CELL := Vector2i(640, 360)

var _lab: MapLab
var _view: GunnerView
var _cells: Array[Image] = []


func _initialize() -> void:
	HudSettings.persistent = false
	create_timer(100.0, true, false, true).timeout.connect(func() -> void:
		push_error("La captura no terminó a tiempo")
		quit(1))
	_run.call_deferred()


func _run() -> void:
	seed(314)
	var args := OS.get_cmdline_user_args()
	var mode := args[1]
	DirAccess.make_dir_recursive_absolute(args[0])
	MapLab.pending_map = HudCapture.build_map()
	_lab = PLAY_SCENE.instantiate()
	root.add_child(_lab)
	while not _lab.is_ready_for_commands:
		await physics_frame
	_lab.perception.set_physics_process(false)
	_view = _lab.bmis.gunner_view
	var v := _lab.vehicle_force.vehicles[0]
	v.place_on_ground(_lab.map.on_ground(Vector3(2, 0, 52)), 0.05)
	var enemy := _lab.vehicle_force.vehicles[1]
	enemy.place_on_ground(_lab.map.on_ground(Vector3(-9, 0, -4)), 1.1)
	_lab.vehicle_force.vehicles[2].place_on_ground(_lab.map.on_ground(Vector3(22, 0, 2)), 2.1)
	for i in _lab.units.size():
		_lab.units[i].global_position = _lab.map.on_ground(Vector3(-24 + i * 1.8, 0, 36 + (i % 3) * 2) if _lab.units[i].faction_id == Lab.FACTION_ID else Vector3(4 + (i % 4) * 2.2, 0, -4 - (i % 3) * 3))
	await _frames(60)
	_view.open(v)
	_view.set_aiming(false)
	_view.set_process_input(false)
	while _view.state.vision != GunnerState.Vision.NIGHT:
		_view.state.cycle_vision()
	var ground := _lab.map.on_ground(Vector3(-2, 0, 4))
	match mode:
		"he":
			_view.state.step_zoom(1)
			await _aim(ground + Vector3.UP)
			_fire(ground, Vector3(4, 5, 30))
			await _film([0.0, 0.034, 0.067, 0.134, 0.25, 0.45, 0.8, 1.6])
		"titila":
			_view.state.step_zoom(1)
			await _aim(ground + Vector3.UP)
			_fire(ground, Vector3(4, 5, 30))
			await _film([0.0, 0.4, 0.434, 0.467, 0.5, 0.534, 0.567, 0.6])
		"chapa":
			_view.state.step_zoom(1)
			await _aim(enemy.global_position + Vector3.UP)
			_fire(enemy.global_position + Vector3.UP * 1.1, Vector3(12, 1, 56))
			await _film([0.0, 0.034, 0.067, 0.134, 0.25, 0.45, 0.8, 1.6])
		"art":
			await _aim(ground + Vector3.UP)
			_lab.explosions.detonate(A155, ground)
			await _film([0.017, 0.05, 0.1, 0.2, 0.4, 0.8, 1.6, 3.0])
		"fosforo_dia":
			while _view.state.vision != GunnerState.Vision.DAY:
				_view.state.cycle_vision()
			await _aim(ground + Vector3.UP * 2.0)
			v.fire_smoke_grenades(0)
			await _film([1.8, 2.1, 2.4, 6.0])
		"fosforo":
			await _aim(ground + Vector3.UP * 2.0)
			v.fire_smoke_grenades(0)
			await _film([0.6, 1.0, 1.4, 1.8, 2.4, 3.5, 6.0, 9.0])
		"rafaga":
			_view.state.step_zoom(1)
			await _aim(ground + Vector3.UP)
			for k in 10:
				_fire(ground + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), Vector3(4, 5, 30))
				if k < 6:
					await _wait(0.1)
				else:
					await _film([0.05, 0.1])
		"fuego":
			_lab.vehicle_force.damage_effects.start_fire(enemy, Vector3(0.0, 1.8, 0.3), 1.2)
			await _aim(enemy.global_position + Vector3.UP)
			await _wait(14.0)
			await _film([0.0, 0.3])
			_view.state.step_zoom(1)
			await _wait(0.6)
			await _film([0.0, 0.1, 0.2, 0.3, 0.6, 1.0])
		"estalla":
			await _aim(enemy.global_position + Vector3.UP)
			_lab.vehicle_force.damage_effects.vehicle_explosion(enemy, Vector3(0.0, 1.2, 0.0), 2.0)
			await _film([0.03, 0.1, 0.2, 0.4, 0.8, 1.6, 3.0, 5.0])
		"propio":
			await _aim(ground + Vector3.UP * 0.4)
			_view.control.select(1)
			await _wait(2.0)
			_view.control.set_trigger(true)
			await _film([0.05, 0.1, 0.15, 0.2, 0.3, 0.4, 0.5, 0.6])
			_view.control.set_trigger(false)
		"medida155":
			# La misma salva sin hongo, con hongo y otra vez sin (los tirones que ya estaban).
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			await _aim(ground + Vector3.UP)
			_time_listeners()
			for share: float in [1.0, 1.0]:
				var shell: ExplosiveDefinition = A155
				shell.fire_mushroom = share
				await _measure("4 de 155, hongo %.0f" % share, 4, ground, true)
				await _wait(2.0)
			quit()
			return
		"medida":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			await _aim(ground + Vector3.UP)
			await _measure("quieto", 0, ground)
			await _measure("primer tiro", 1, ground)
			await _measure("ráfaga 600/min", 30, ground)
			await _measure("4 de 155", 4, ground, true)
			while _view.state.vision != GunnerState.Vision.DAY:
				_view.state.cycle_vision()
			await _wait(2.0)
			await _measure("de día, quieto", 0, ground)
			await _measure("de día, primer tiro", 1, ground)
			await _measure("de día, ráfaga 600/min", 30, ground)
			await _measure("de día, 4 de 155", 4, ground, true)
			quit()
			return
	var columns := 4
	var sheet := Image.create_empty(CELL.x * columns, CELL.y * ceili(float(_cells.size()) / columns), false, Image.FORMAT_RGB8)
	for k in _cells.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(_cells[k], Rect2i(Vector2i.ZERO, CELL), Vector2i(k % columns, k / columns) * CELL)
	print("[NOCHE] %s: %s" % [mode, error_string(sheet.save_png(args[0].path_join("noche_%s.png" % mode)))])
	quit()


func _fire(point: Vector3, from: Vector3) -> void:
	_lab.vehicle_force.projectiles.fire(SHELL, point + from.normalized() * 14.0, -from.normalized() * SHELL.muzzle_velocity, "PRUEBA", RID(), false)


func _aim(point: Vector3) -> void:
	var control := _view.control
	var way := point - control.sight_position(control.vehicle.global_transform)
	control.yaw = atan2(-way.x, -way.z)
	control.pitch = asin(way.normalized().y)
	control.view_yaw = control.yaw
	control.view_pitch = control.pitch
	await _frames(100)


func _film(moments: Array) -> void:
	var projectiles := _lab.vehicle_force.projectiles
	var before := projectiles.impact_count
	if projectiles.fired_count > before and moments[0] == 0.0:
		for i in 60:
			await physics_frame
			if projectiles.impact_count > before:
				break
		await process_frame
	var last := 0.0
	for at: float in moments:
		await _wait(at - last)
		last = at
		var speed := Engine.time_scale
		Engine.time_scale = 0.0
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		_cells.append(image)
		Engine.time_scale = speed


## Cuánto tarda cada uno de los que escuchan la explosión.
func _time_listeners() -> void:
	var service := _lab.explosions
	var calls: Array[Callable] = []
	for link in service.exploded.get_connections():
		calls.append(link["callable"])
		service.exploded.disconnect(link["callable"])
	service.exploded.connect(func(report: ExplosionService.ExplosionReport) -> void:
		var parts: Array[String] = []
		for each in calls:
			var t0 := Time.get_ticks_usec()
			each.call(report)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			if ms > 0.8:
				var who := each.get_object().get_script() as Script
				parts.append("%s %.1f" % [who.resource_path.get_file() if who != null else each.get_method(), ms])
		print("[NOCHE]    escuchan: ", ", ".join(parts)))


func _measure(what: String, shots: int, ground: Vector3, shells: bool = false) -> void:
	await _wait(1.0)
	var times := PackedFloat32Array()
	var began := Time.get_ticks_usec()
	var last := began
	var fired := 0
	var spent: Array[String] = []
	while Time.get_ticks_usec() - began < 3_000_000:
		if fired < shots and Time.get_ticks_usec() - began >= fired * (400_000 if shells else 100_000):
			fired += 1
			if shells:
				var t0 := Time.get_ticks_usec()
				_lab.explosions.detonate(A155, _lab.map.on_ground(ground + Vector3(randf_range(-12, 12), 0, randf_range(-8, 8))))
				spent.append("%.0f (dibujo %.0f)" % [(Time.get_ticks_usec() - t0) / 1000.0, _lab.explosions.last_effect_usec / 1000.0])
			else:
				_fire(ground + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), Vector3(4, 5, 30))
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		if shells and now - last > 30_000:
			spent.append("[cuadro %.0f a los %.2f s, física %.0f, proceso %.0f]" % [(now - last) / 1000.0, (now - began) / 1000000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
		last = now
	times.sort()
	print("[NOCHE] %s: mediana %.2f ms, p99 %.2f, peor %.2f" % [what, times[times.size() / 2], times[int(times.size() * 0.99)], times[-1]])
	if shells:
		print("[NOCHE]    detonar: ", ", ".join(spent))


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.001:
		await process_frame
		left -= root.get_process_delta_time()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
