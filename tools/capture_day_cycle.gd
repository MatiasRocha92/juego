extends SceneTree

## JUG-316: la hora del día. Con ventana:
##   Godot --resolution 1280x720 --fixed-fps 60 --path . --script res://tools/capture_day_cycle.gd -- <carpeta> <modo>
## Modos: `horas` (el mismo campo a doce horas), `bajo` (cámara al ras hacia el horizonte), `art` (un 155 mm a las 0:30), `humo` (humo de día, al atardecer y de noche),
## `luz` (JUG-317: un 155 mm junto a una casa, un vehículo y soldados, con la cámara cerca; tercer argumento: hora; cuarto: forma de la explosión),
## `mira` (cámara de día, térmica y nocturna del artillero a tres horas), `panel` (el panel de la hora), `medida` (costo de mover la hora; sin --fixed-fps).

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HudCapture: GDScript = preload("res://tools/capture_bmis_hud.gd")
const A155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const CELL := Vector2i(640, 360)

var _lab: MapLab
var _cells: Array[Image] = []


func _initialize() -> void:
	HudSettings.persistent = false
	create_timer(100.0, true, false, true).timeout.connect(func() -> void:
		push_error("La captura no terminó a tiempo")
		quit(1))
	_run.call_deferred()


func _run() -> void:
	seed(316)
	var args := OS.get_cmdline_user_args()
	var mode := args[1]
	DirAccess.make_dir_recursive_absolute(args[0])
	MapLab.pending_map = HudCapture.build_map()
	_lab = PLAY_SCENE.instantiate()
	root.add_child(_lab)
	while not _lab.is_ready_for_commands:
		await physics_frame
	_lab.perception.set_physics_process(false)
	var day := _lab.day
	day.speed = 0.0
	_lab.tactical_camera.center_on(Vector3(-4, 0, 16))
	_lab.tactical_camera.rotate_yaw(-20.0)
	if mode != "panel":
		(_lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = false
	await _frames(60)
	var columns := 4
	match mode:
		"horas", "bajo":
			if mode == "bajo":
				var eye := Camera3D.new()
				root.add_child(eye)
				eye.look_at_from_position(Vector3(-30, 3.0, 45), Vector3(20, 9.0, -30))
				eye.current = true
				eye.far = 1500.0
			for hour: float in [4.6, 5.6, 6.3, 8.0, 11.4, 15.0, 18.0, 19.0, 19.7, 20.2, 20.8, 0.5]:
				day.set_hour(hour)
				await _frames(12)
				await _shot()
		"art":
			day.set_hour(0.5)
			await _frames(12)
			_lab.explosions.detonate(A155, _lab.map.on_ground(Vector3(-6, 0, 6)))
			var last := 0.0
			for at: float in [0.017, 0.05, 0.12, 0.25, 0.5, 0.9, 1.6, 4.0]:
				await _wait(at - last)
				last = at
				await _shot()
		"luz":
			day.set_hour(float(args[2]) if args.size() > 2 else 0.5)
			ExplosionEffect.forced_style = int(args[3]) if args.size() > 3 else 0
			_lab.vehicle_force.vehicles[1].place_on_ground(_lab.map.on_ground(Vector3(9, 0, -17)), 0.8)
			for i in _lab.units.size():
				_lab.units[i].global_position = _lab.map.on_ground(Vector3(-14 + i * 1.6, 0, 1.0 + (i % 3) * 1.5))
			var eye := Camera3D.new()
			root.add_child(eye)
			eye.look_at_from_position(Vector3(13, 7, 7), Vector3(-1.5, 4.0, -14))
			eye.current = true
			await _frames(30)
			_lab.explosions.detonate(A155, _lab.map.on_ground(Vector3(0, 0, -14)))
			var since := 0.0
			for at: float in [0.017, 0.05, 0.12, 0.25, 0.45, 0.7, 1.0, 1.6]:
				await _wait(at - since)
				since = at
				await _shot()
		"blanco":
			# JUG-317: humo blanco ya abierto junto a un 155 mm: alumbrado por el fuego nunca se ve blanco.
			day.set_hour(float(args[2]) if args.size() > 2 else 0.5)
			var eye := Camera3D.new()
			root.add_child(eye)
			eye.look_at_from_position(Vector3(17, 9, 12), Vector3(-1.5, 4.0, -14))
			eye.current = true
			_lab.explosions.smoke.add_smoke_grenade(_lab.map.on_ground(Vector3(-5, 0, -8)), 30.0)
			await _wait(9.0)
			await _shot()
			ExplosionEffect.forced_style = 0
			_lab.explosions.detonate(A155, _lab.map.on_ground(Vector3(0, 0, -14)))
			var since := 0.0
			for at: float in [0.03, 0.12, 0.25, 0.45, 0.7, 1.0, 1.6]:
				await _wait(at - since)
				since = at
				await _shot()
		"costo":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
			for what: Array in [[0.5, true], [0.5, false], [0.5, false], [0.5, true], [0.5, true], [0.5, false], [0.5, false], [0.5, true]]:
				day.set_hour(what[0])
				FireGlow.enabled = what[1]
				ExplosionEffect.night_reach = 0.7 if what[1] else 0.0
				await _wait(3.0)
				var times := PackedFloat32Array()
				var card := PackedFloat32Array()
				for k in 4:
					_lab.explosions.detonate(A155, _lab.map.on_ground(Vector3(-24 + k * 13, 0, -26)))
				var began := Time.get_ticks_usec()
				var last := began
				while Time.get_ticks_usec() - began < 1_300_000:
					await process_frame
					var now := Time.get_ticks_usec()
					times.append((now - last) / 1000.0)
					last = now
					card.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				times.sort()
				card.sort()
				@warning_ignore("integer_division")
				print("[HORA] %.1f h, luz nueva %s: cuadro mediana %.2f ms, p95 %.2f, peor %.2f; placa mediana %.2f, p95 %.2f" % [what[0], what[1], times[times.size() / 2], times[int(times.size() * 0.95)], times[-1], card[card.size() / 2], card[int(card.size() * 0.95)]])
				await _wait(2.5)
			quit()
			return
		"humo":
			for hour: float in [11.4, 19.7, 20.6, 0.5]:
				day.set_hour(hour)
				_lab.explosions.detonate(A155, _lab.map.on_ground(Vector3(-6, 0, 6)))
				await _wait(2.5)
				await _shot()
				await _wait(3.0)
				await _shot()
		"mira":
			columns = 3
			var v := _lab.vehicle_force.vehicles[0]
			v.place_on_ground(_lab.map.on_ground(Vector3(2, 0, 52)), 0.05)
			_lab.vehicle_force.vehicles[1].place_on_ground(_lab.map.on_ground(Vector3(-9, 0, -4)), 1.1)
			(_lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = true
			var view := _lab.bmis.gunner_view
			await _frames(60)
			view.open(v)
			view.set_aiming(false)
			view.set_process_input(false)
			await _frames(60)
			if args.size() > 2:
				# Un 155 mm a las 0:30 con la cámara nocturna.
				columns = 4
				day.set_hour(0.5)
				while view.state.vision != GunnerState.Vision.NIGHT:
					view.state.cycle_vision()
				await _wait(1.0)
				_lab.explosions.detonate(A155, _lab.map.on_ground(Vector3(4, 0, 6)))
				var last := 0.0
				for at: float in [0.017, 0.05, 0.1, 0.2, 0.4, 0.8, 1.6, 3.0]:
					await _wait(at - last)
					last = at
					await _shot()
			for hour: float in [11.4, 20.6, 0.5] if args.size() < 3 else []:
				day.set_hour(hour)
				for vision in [GunnerState.Vision.DAY, GunnerState.Vision.THERMAL, GunnerState.Vision.NIGHT]:
					while view.state.vision != vision:
						view.state.cycle_vision()
					await _frames(30)
					await _shot()
		"panel":
			columns = 2
			_lab.day_panel.open()
			for hour: float in [19.6, 0.5]:
				day.set_hour(hour)
				await _frames(12)
				await _shot(Vector2i(1280, 720))
		"medida":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			for what: Array in [["quieta, 11:24", 11.4, 0.0], ["mantener la tecla", 5.0, 2.5], ["quieta, 0:30", 0.5, 0.0], ["reloj a 10 min por segundo", 12.0, 0.1667]]:
				day.set_hour(what[1])
				await _wait(1.0)
				var times := PackedFloat32Array()
				var began := Time.get_ticks_usec()
				var last := began
				while Time.get_ticks_usec() - began < 4_000_000:
					if what[2] > 0.0:
						day.set_hour(day.hour + float(what[2]) * root.get_process_delta_time())
					await process_frame
					var now := Time.get_ticks_usec()
					times.append((now - last) / 1000.0)
					last = now
				times.sort()
				@warning_ignore("integer_division")
				print("[HORA] %s: mediana %.2f ms, p99 %.2f, peor %.2f" % [what[0], times[times.size() / 2], times[int(times.size() * 0.99)], times[-1]])
			quit()
			return
	var cell := _cells[0].get_size()
	var sheet := Image.create_empty(cell.x * columns, cell.y * ceili(float(_cells.size()) / columns), false, Image.FORMAT_RGB8)
	for k in _cells.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(_cells[k], Rect2i(Vector2i.ZERO, cell), Vector2i(k % columns, k / columns) * cell)
	print("[HORA] %s: %s" % [mode, error_string(sheet.save_png(args[0].path_join("hora_%s.png" % mode)))])
	quit()


func _shot(cell: Vector2i = CELL) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if image.get_size() != cell:
		image.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
	_cells.append(image)


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.001:
		await process_frame
		left -= root.get_process_delta_time()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
