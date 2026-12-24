extends SceneTree

## JUG-232: capturas y medida de la explosión del Bradley por el camino real del laboratorio de vehículos
## (VehicleDamageModel.dev_explode → VehicleDamageEffects.vehicle_explosion + ExplosionService). Con ventana (GPU):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_explosion_jug232.gd -- <carpeta> [modo] [viento m/s] [torreta]
## Modos (por defecto `todo` = cerca,rts34,rts60):
## - `cerca`: de costado a ~25 m (cuadros 1, 2, 4, 8, 15, 30, 60, 120, 240, 480 y 900).
## - `rts34` / `rts60`: cámara de RTS (fov y pitch de TacticalCamera) a 34 / 60 m (cuadros 2, 8, 30, 120, 480 y 900).
## - `lejos` (JUG-234): de costado a 80 m, la columna de humo entera (cuadros 30 a 2400).
## - `fuego` (JUG-234): el casco ardiendo a 10 m (cuadros 600, 1200, 1210 y 1800).
## - `deflagracion` (JUG-238): la munición deflagra sin explotar, de cerca y a 34 y 60 m.
## - `anim` (JUG-238): cuadros seguidos de la explosión y de la deflagración para armar animaciones.
## - `incendio` (JUG-236): incendio sin explosión (motor y tanque superior), de cerca y a 34 m.
## - `giro` (JUG-250): la explosión desde cuatro lados con la cámara de RTS a 90 m (cuadros 3, 10, 30, 90 y 240).
## - `oruga` (JUG-250): igual con la oruga derecha cortada antes (`municion`: además fuego en la munición).
## - `buscar` (JUG-250): mover, disparar una ráfaga corta y explotar (la franja negra del usuario).
## - `medida`: cuadro de la explosión y los que siguen (pico) y costo sostenido (cuadro medio de 480 cuadros con el
##   casco ardiendo), con la cámara de RTS a 45 m; imprime [MEDIDA].
## Viento: 0 por defecto (sin viento); `8` = 8 m/s hacia el este (solo en el fluido de estas capturas: wind_override).
## Simulación (JUG-242): `sim0` / `sim1` (Ground / Gasoline Explosion); sin esto, al azar.
## Torreta: `vuela` / `salta` fuerza la variante (si VehicleDamageEffects tiene `turret_toss_next`); sin esto, al azar.
## Detrás del vehículo hay una pared verde oscura (como en capture_vehicle_damage_fx.gd) para que se lea el humo.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"

var _out_dir: String
var _lab: VehicleLab
var _wind: float = 0.0
var _toss: int = -1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var mode := args[1] if args.size() > 1 else "todo"
	_wind = float(args[2]) if args.size() > 2 else 0.0
	if args.has("vuela"):
		_toss = 1
	elif args.has("salta"):
		_toss = 0
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var modes: PackedStringArray = ["cerca", "rts34", "rts60"] if mode == "todo" else mode.split(",")
	for m in modes:
		await _open()
		await call(m)
		await _close()
	quit()


func _open() -> void:
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	root.add_child(_lab)
	await _physics(2)
	for node in _lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	_lab.camera_locked = true
	var v := _lab.vehicle
	v.place_on_ground(Vector3(60.0, VehicleLab.ground_height(60.0, 80.0), 80.0), 0.0)
	v.aim_angles(0.0, 0.0)
	_add_backdrop(v)
	for vol in _lab.smoke_volumes.volumes:
		vol.vary_wind = false
	await _physics(120)


func _add_backdrop(v: TrackedVehicle) -> void:
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 30.0, 120.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.13, 0.2, 0.12)
	material.roughness = 1.0
	box.material = material
	wall.mesh = box
	_lab.add_child(wall)
	wall.global_transform = v.global_transform * Transform3D(Basis.IDENTITY, Vector3(-40.0, 13.0, -10.0))


func _close() -> void:
	_lab.queue_free()
	await _physics(3)


## El viento de estas capturas en todos los volúmenes de humo (si el fluido lo admite) y en las llamas.
func _apply_wind() -> void:
	var w := Vector3(_wind, 0.0, 0.0)
	for vol in _lab.smoke_volumes.volumes:
		if "wind_override" in vol:
			vol.set("wind_override", w)
	var fx := _lab.damage_effects
	if fx != null and "wind_override" in fx:
		fx.set("wind_override", w)


func _explode() -> void:
	_apply_wind()
	var fx := _lab.damage_effects
	if _toss >= 0 and fx != null and "turret_toss_next" in fx:
		fx.set("turret_toss_next", _toss)
	# JUG-238: `procedural` dibuja la bola de fuego de siempre en vez de la de simulación (VDB), para comparar.
	if fx != null and "use_vdb_explosion" in fx:
		fx.set("use_vdb_explosion", not OS.get_cmdline_user_args().has("procedural"))
	# JUG-242: `sim0` / `sim1` fuerza la simulación (0 Ground Explosion, 1 Gasoline Explosion); sin esto, al azar.
	for k in 4:
		if fx != null and "vdb_variant_next" in fx and OS.get_cmdline_user_args().has("sim%d" % k):
			fx.set("vdb_variant_next", k)
	# JUG-244: `fino` usa la rejilla fina del humo (celdas de 0,375 m) para comparar calidad y costo.
	if OS.get_cmdline_user_args().has("fino") and not SmokeFluid.fine_grid():
		_lab.smoke_volumes.set_fine_grid(true)
	_lab.last_test_vehicle = _lab.vehicle
	_lab.dev_explode_vehicle()
	# Diagnóstico: `sinhumo` oculta los volúmenes de humo (para ver solo las llamas).
	if OS.get_cmdline_user_args().has("sinhumo"):
		for vol in _lab.smoke_volumes.volumes:
			vol.visible = false


func cerca() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(24.0, 6.0, 12.0), Vector3(0.0, 5.0, 0.0))
	_lab.camera.fov = 60.0
	await _physics(2)
	_explode()
	await _sequence("cerca_v%d" % roundi(_wind), [1, 2, 4, 8, 15, 30, 60, 120, 240, 480, 900, 1800], func() -> void:
		_look(v, Vector3(24.0, 6.0, 12.0), Vector3(0.0, 5.0, 0.0)))


## JUG-234: de lejos y de costado (80 m), para ver la columna de humo del incendio entera (cuadros hasta 40 s).
func lejos() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(70.0, 8.0, 40.0), Vector3(0.0, 18.0, 0.0))
	_lab.camera.fov = 60.0
	await _physics(2)
	_explode()
	await _sequence("lejos_v%d" % roundi(_wind), [30, 240, 600, 1200, 1800, 2400], func() -> void:
		_look(v, Vector3(70.0, 8.0, 40.0), Vector3(0.0, 18.0, 0.0)))


## JUG-234: el casco ardiendo de cerca (10 m) a los 20–30 s: calidad de las llamas y de la torreta caída.
func fuego() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(9.0, 3.0, 6.0), Vector3(0.0, 2.0, 0.0))
	_lab.camera.fov = 60.0
	await _physics(2)
	_explode()
	await _sequence("fuego_v%d" % roundi(_wind), [600, 1200, 1210, 1800], func() -> void:
		_look(v, Vector3(9.0, 3.0, 6.0), Vector3(0.0, 2.0, 0.0)))


## JUG-236: incendio sin explosión (motor y tanque superior, sin extintor): de cerca a 12 m (cuadros 300, 900 y 1500)
## y con la cámara de RTS a 34 m (cuadro 1800); antes de los 40 s, cuando el fuego llegaría a la munición.
func incendio() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(10.0, 4.0, 6.0), Vector3(0.0, 2.0, -0.5))
	_lab.camera.fov = 60.0
	await _physics(2)
	_apply_wind()
	v.damage_model.dev_start_fire("engine")
	v.damage_model.dev_start_fire("fuel_upper")
	await _sequence("incendio_v%d" % roundi(_wind), [300, 900, 1500], func() -> void:
		_look(v, Vector3(10.0, 4.0, 6.0), Vector3(0.0, 2.0, -0.5)))
	await _sequence("incendio_rts34_v%d" % roundi(_wind), [300], func() -> void:
		_rts_view(v, 34.0, 35.0))


## JUG-238: deflagración de la munición sin explosión (dev_ignite_ammo; se cancela la explosión al azar del modelo):
## de cerca a ~12 m (cuadros 10, 60, 150, 300 y 600 desde que arranca) y con la cámara de RTS a 34 y 60 m.
func deflagracion() -> void:
	var v := _lab.vehicle
	_aim_deflagration(v)
	await _physics(2)
	await _start_deflagration(v)
	await _sequence("deflag_v%d" % roundi(_wind), [10, 60, 150, 300, 600], func() -> void:
		_aim_deflagration(v))
	await _sequence("deflag_rts34_v%d" % roundi(_wind), [30], func() -> void:
		_rts_view(v, 34.0, 35.0))
	await _sequence("deflag_rts60_v%d" % roundi(_wind), [30], func() -> void:
		_rts_view(v, 60.0, 35.0))


## JUG-238: cuadros seguidos para armar una animación (logs/jug238/anim): la explosión de cerca (300 cuadros, uno de
## cada 2) y la deflagración de cerca (240, uno de cada 2). Después: ffmpeg -framerate 30 -i anim_expl_%04d.png …
func anim() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(24.0, 6.0, 12.0), Vector3(0.0, 5.0, 0.0))
	_lab.camera.fov = 60.0
	await _physics(2)
	_explode()
	await _dump("anim_expl", 300, 2)
	await _close()
	await _open()
	v = _lab.vehicle
	_aim_deflagration(v)
	await _physics(2)
	await _start_deflagration(v)
	await _dump("anim_deflag", 240, 2)


func _aim_deflagration(v: TrackedVehicle) -> void:
	_look(v, Vector3(8.0, 4.5, 7.0), Vector3(0.0, 2.0, 0.6))
	_lab.camera.fov = 60.0


## Enciende la munición y espera a que arranque la deflagración (COOKOFF_DELAY); cancela la explosión al azar.
func _start_deflagration(v: TrackedVehicle) -> void:
	_apply_wind()
	v.damage_model.dev_ignite_ammo()
	while not v.damage_model.cookoff:
		await RenderingServer.frame_post_draw
	v.damage_model.set("_explosion_pending", -1.0)


func _dump(prefix: String, frames: int, every: int) -> void:
	for k in frames:
		await RenderingServer.frame_post_draw
		if k % every == 0:
			var path := _out_dir.path_join("%s_%04d.png" % [prefix, k / every])
			root.get_texture().get_image().save_png(path)


func rts34() -> void:
	await _rts(34.0)


func rts60() -> void:
	await _rts(60.0)


func _rts(distance: float) -> void:
	var v := _lab.vehicle
	_rts_view(v, distance, 35.0)
	await _physics(2)
	_explode()
	await _sequence("rts%d_v%d" % [roundi(distance), roundi(_wind)], [2, 8, 30, 120, 480, 900, 1800], func() -> void:
		_rts_view(v, distance, 35.0))


## JUG-250: la explosión vista desde cuatro lados con la cámara de RTS lejos (90 m): franjas o bandas raras en el mapa.
func giro() -> void:
	var v := _lab.vehicle
	_rts_view(v, 90.0, 35.0)
	await _physics(2)
	_explode()
	var at := 0
	for f: int in [3, 10, 30, 90, 240]:
		while at < f:
			await RenderingServer.frame_post_draw
			at += 1
		for yaw in [35.0, 125.0, 215.0, 305.0]:
			_rts_view(v, 90.0, yaw)
			await _frozen_shot("giro_y%03d_c%03d.png" % [roundi(yaw), f])


## JUG-250: como el giro, pero con la oruga derecha cortada y caída antes de explotar (captura del usuario).
func oruga() -> void:
	var v := _lab.vehicle
	v.damage_track(1, 99999.0, v.global_transform * Vector3(1.6, 0.4, 0.0))
	await _physics(240)
	_rts_view(v, 70.0, 35.0)
	if OS.get_cmdline_user_args().has("municion"):
		v.damage_model.dev_ignite_ammo()
		await _physics(360)
	await _physics(2)
	_explode()
	var at := 0
	for f: int in [3, 10, 30, 60, 120, 240]:
		while at < f:
			await RenderingServer.frame_post_draw
			at += 1
		for yaw in [35.0, 125.0, 215.0, 305.0]:
			_rts_view(v, 70.0, yaw)
			await _frozen_shot("oruga_y%03d_c%03d.png" % [roundi(yaw), f])


## JUG-250: la franja negra (capa de quemado sobre las chispas de la boca): mover 20 m, ráfaga corta con la torreta
## a −13° y explotar (lo que hizo el usuario); cuadros 3, 30, 120 y 300 con la cámara de RTS a 70 m.
func buscar() -> void:
	var v := _lab.vehicle
	var driver: VehicleDriver = _lab.drivers.get(v)
	if driver != null:
		driver.move_to(v.global_transform * Vector3(0.0, 0.0, -20.0))
		for k in 600:
			await physics_frame
			if not driver.is_moving():
				break
	v.aim_angles(deg_to_rad(-13.0), 0.0)
	await _physics(60)
	v.gun.set_fire_mode(2)
	v.set_trigger(true)
	await _physics(90)
	v.set_trigger(false)
	await _physics(60)
	_rts_view(v, 70.0, 35.0)
	_explode()
	await _sequence("buscar", [3, 30, 120, 300], func() -> void: _rts_view(v, 70.0, 35.0))


func medida() -> void:
	var v := _lab.vehicle
	_rts_view(v, 45.0, 35.0)
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	# Base: 240 cuadros sin nada.
	var base := await _frames_stats(240, viewport)
	print("[MEDIDA] base: cuadro medio %.2f ms (peor %.2f), GPU %.2f ms" % [base[0], base[1], base[2]])
	if OS.get_cmdline_user_args().has("segunda"):
		# Una explosión antes (shaders, tuberías y trozos de lo sólido ya armados) y reparar: se mide la segunda.
		_explode()
		await _physics(300)
		_lab.dev_repair_all()
		await _physics(240)
		print("[MEDIDA] (se mide la segunda explosión)")
	var t0 := Time.get_ticks_usec()
	_explode()
	print("[MEDIDA] dev_explode (llamada, incluye ExplosionService): %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var peak := 0.0
	var stamp := Time.get_ticks_usec()
	for k in 150:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		peak = maxf(peak, ms)
		if k < 6 or k % 30 == 0:
			print("[MEDIDA] cuadro %d tras la explosión: %.2f ms (GPU %.2f)" % [k, ms, RenderingServer.viewport_get_measured_render_time_gpu(viewport)])
	print("[MEDIDA] pico en los primeros 2,5 s: %.2f ms" % peak)
	var blast := await _frames_stats(150, viewport)
	print("[MEDIDA] 2,5–5 s: cuadro medio %.2f ms (peor %.2f), GPU %.2f ms" % [blast[0], blast[1], blast[2]])
	await _physics(600)
	var burn := await _frames_stats(480, viewport)
	var fx := _lab.damage_effects
	print("[MEDIDA] sostenido (15–23 s, casco ardiendo): cuadro medio %.2f ms (peor %.2f), GPU %.2f ms; llamas %d, fuegos %d, luces %d, pedazos %d, volúmenes %d" % [
		burn[0], burn[1], burn[2], fx.flame_count(), fx.fire_count(), fx.lights_on(), fx.debris_count(), _lab.smoke_volumes.active_count()])


func _frames_stats(frames: int, viewport: RID) -> Array[float]:
	var total := 0.0
	var worst := 0.0
	var gpu := 0.0
	var stamp := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		total += ms
		worst = maxf(worst, ms)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	var out: Array[float] = [total / frames, worst, gpu / frames]
	return out


# --- Ayudas ---------------------------------------------------------------------------------

func _rts_view(v: TrackedVehicle, distance: float, yaw_deg: float) -> void:
	var pitch := deg_to_rad(lerpf(TacticalCamera.NEAR_PITCH_DEG, TacticalCamera.FAR_PITCH_DEG,
		clampf(inverse_lerp(TacticalCamera.MIN_DISTANCE, TacticalCamera.MAX_DISTANCE, distance), 0.0, 1.0)))
	var center := v.global_transform * Vector3(0.0, 1.2, 0.0)
	var yaw := deg_to_rad(yaw_deg)
	var flat := (v.global_transform.basis * Vector3(cos(yaw), 0.0, -sin(yaw))).normalized()
	_lab.camera.fov = TacticalCamera.FOV_DEG
	_look_world(center + flat * cos(pitch) * distance + Vector3.UP * sin(pitch) * distance, center)


## Cada paso espera frame_post_draw (como capture_vehicle_damage_fx.gd); `aim` vuelve a poner la cámara.
func _sequence(prefix: String, frames: Array, aim: Callable) -> void:
	var at := 0
	for f: int in frames:
		while at < f:
			await RenderingServer.frame_post_draw
			at += 1
		aim.call()
		await _frozen_shot("%s_c%03d.png" % [prefix, f])


func _look(v: TrackedVehicle, from_local: Vector3, at_local: Vector3) -> void:
	var xf := v.global_transform
	_look_world(xf * from_local, xf * at_local)


func _look_world(from: Vector3, at: Vector3) -> void:
	_lab.camera.global_position = from
	_lab.camera.look_at(at, Vector3.UP)


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _frozen_shot(file_name: String) -> void:
	paused = true
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])
	paused = false
