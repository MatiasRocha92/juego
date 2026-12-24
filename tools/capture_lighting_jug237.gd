extends SceneTree

## JUG-237: capturas y costo de la luz y la cámara del laboratorio de vehículos (entorno, glow, SSAO, suelo), con los
## mismos encuadres y momentos antes y después. Camino real del laboratorio: tirador de prueba (fire_test_at, 25 mm
## HEI-T con el Bradley invencible) y DEV Explotar (dev_explode_vehicle). Con ventana (GPU):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_lighting_jug237.gd -- <carpeta> [modos] [opciones]
## Modos (separados por comas; por defecto `quieto,hei,rafaga,explosion`):
## - `quieto`: el Bradley sin nada, de cerca (12 m), con la cámara de RTS a 34 y 60 m y un plano bajo del paisaje.
## - `hei`: un HEI de 25 mm en el costado, de cerca (6 m): cuadros 1, 2, 3, 6, 15 y 40; y a 34 m (cuadros 2 y 15).
## - `rafaga`: ráfaga de 25 mm HEI-T (3,3 tiros/s) de cerca (10 m, cuadros 30, 60, 90) y a 34 m (cuadro 60).
## - `explosion`: DEV Explotar de cerca (25 m; cuadros 2, 8, 30, 120, 600), a 34 m (2, 8, 30, 900), a 60 m (2, 30, 900) y
##   el casco ardiendo a 10 m (cuadro 1200).
## - `canon`: el M242 del Bradley tirando al suelo a 70 m (trazadores), de costado.
## - `medida`: cuadro medio (ventana) y GPU con la cámara de RTS a 45 m: quieto (300 cuadros), ráfaga de 25 mm (5 s),
##   explosión (pico de los primeros 2,5 s, 2,5–5 s) y casco ardiendo (15–23 s). Imprime [MEDIDA].
## Opciones (para comparar y medir lo que suma cada cosa; sin ellas, el entorno de la escena):
## - `env=viejo`: el entorno de antes de JUG-237 (cielo procedural por defecto, tonemap lineal, sin glow ni SSAO).
## - `tone=agx|aces|filmic|linear`, `exp=<n>` (exposición), `white=<n>` (blanco): otro tonemap.
## - `glow=<n>` (intensidad), `thr=<n>` (umbral HDR), `glowmode=add|screen|soft`, `sat=<n>` (saturación): otro glow.
## - `sin_glow`, `sin_ssao`, `con_ssil`, `sin_niebla`, `volfog` (niebla volumétrica), `autoexp` (auto-exposición suave).
## - `sin_arboles`, `sin_anillo`, `suelo_plano` (suelo de un color, sin texturas): para medir lo que cuesta el suelo nuevo.
## - `pared`: la pared verde oscura detrás del vehículo de las otras herramientas de captura (por defecto no).

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
## Índice del 25 mm HEI-T en VehicleLab.TEST_WEAPONS.
const HEI_WEAPON: int = 2

var _out_dir: String
var _lab: VehicleLab
var _args: PackedStringArray


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_args = OS.get_cmdline_user_args()
	_out_dir = _args[0] if not _args.is_empty() else OS.get_user_data_dir()
	var mode := _args[1] if _args.size() > 1 and not _args[1].contains("=") else "quieto,hei,rafaga,explosion"
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for m in mode.split(","):
		await _open()
		await call(m)
		await _close()
	quit()


func _open() -> void:
	seed(20261210)
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	root.add_child(_lab)
	await _physics(2)
	for node in _lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	_lab.camera_locked = true
	_apply_options()
	var v := _lab.vehicle
	v.place_on_ground(Vector3(60.0, VehicleLab.ground_height(60.0, 80.0), 80.0), 0.0)
	v.aim_angles(0.0, 0.0)
	if _args.has("pared"):
		_add_backdrop(v)
	for vol in _lab.smoke_volumes.volumes:
		vol.vary_wind = false
	_lab.set_test_invulnerable(false)
	_lab.test_distance_index = 0
	await _physics(120)


func _close() -> void:
	_lab.queue_free()
	await _physics(3)


func _option(key: String) -> String:
	for a in _args:
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return ""


## Cambia el entorno de la escena según las opciones (una copia: el recurso compartido no se toca).
func _apply_options() -> void:
	# Diagnóstico del costo del suelo: sin árboles, sin el anillo exterior o con el suelo de antes (color por vértice).
	var trees := _lab.find_child("TreeBelts", true, false) as Node3D
	if trees != null and _args.has("sin_arboles"):
		trees.visible = false
	var skirt := _lab.find_child("GroundSkirt", true, false) as Node3D
	if skirt != null and _args.has("sin_anillo"):
		skirt.visible = false
	var ground := _lab.find_child("Ground", true, false) as MeshInstance3D
	if ground != null and _args.has("suelo_plano"):
		var plain := StandardMaterial3D.new()
		plain.albedo_color = Color(0.4, 0.38, 0.28)
		plain.roughness = 1.0
		ground.material_override = plain
	var world := _lab.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world == null:
		return
	var env: Environment
	if _option("env") == "viejo":
		env = _old_environment()
		world.camera_attributes = null
		var sun := _lab.find_child("Sun", true, false) as DirectionalLight3D
		if sun != null:
			sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
			sun.light_color = Color.WHITE
			sun.light_energy = 1.0
			sun.shadow_blur = 1.0
			sun.light_angular_distance = 0.0
	else:
		env = world.environment.duplicate() as Environment
	var tone := _option("tone")
	if not tone.is_empty():
		env.tonemap_mode = {"linear": Environment.TONE_MAPPER_LINEAR, "filmic": Environment.TONE_MAPPER_FILMIC,
			"aces": Environment.TONE_MAPPER_ACES, "agx": Environment.TONE_MAPPER_AGX}.get(tone, env.tonemap_mode)
	if not _option("exp").is_empty():
		env.tonemap_exposure = float(_option("exp"))
	if not _option("white").is_empty():
		env.tonemap_white = float(_option("white"))
	if not _option("glow").is_empty():
		env.glow_intensity = float(_option("glow"))
	if not _option("thr").is_empty():
		env.glow_hdr_threshold = float(_option("thr"))
	if not _option("glowmode").is_empty():
		env.glow_blend_mode = {"add": Environment.GLOW_BLEND_MODE_ADDITIVE, "screen": Environment.GLOW_BLEND_MODE_SCREEN,
			"soft": Environment.GLOW_BLEND_MODE_SOFTLIGHT}.get(_option("glowmode"), env.glow_blend_mode)
	if not _option("sat").is_empty():
		env.adjustment_enabled = true
		env.adjustment_saturation = float(_option("sat"))
	if _args.has("sin_glow"):
		env.glow_enabled = false
	if _args.has("sin_ssao"):
		env.ssao_enabled = false
	if _args.has("con_ssil"):
		env.ssil_enabled = true
	if _args.has("sin_niebla"):
		env.fog_enabled = false
	if _args.has("volfog"):
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.004
		env.volumetric_fog_length = 96.0
	if _args.has("autoexp"):
		var attributes := CameraAttributesPractical.new()
		attributes.auto_exposure_enabled = true
		attributes.auto_exposure_speed = 0.6
		attributes.auto_exposure_scale = 0.4
		attributes.auto_exposure_min_sensitivity = 80.0
		attributes.auto_exposure_max_sensitivity = 200.0
		world.camera_attributes = attributes
	world.environment = env


## El entorno de content/maps/labs/lab_vehicle.tscn antes de JUG-237.
static func _old_environment() -> Environment:
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_density = 0.0015
	return env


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


# --- Modos ----------------------------------------------------------------------------------

func quieto() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(10.0, 3.5, 7.0), Vector3(0.0, 1.2, 0.0))
	_lab.camera.fov = 60.0
	await _settle()
	await _frozen_shot("quieto_cerca.png")
	_rts_view(v, 34.0, 35.0)
	await _settle()
	await _frozen_shot("quieto_rts34.png")
	_rts_view(v, 60.0, 35.0)
	await _settle()
	await _frozen_shot("quieto_rts60.png")
	_look(v, Vector3(22.0, 1.8, 18.0), Vector3(-10.0, 2.0, -6.0))
	_lab.camera.fov = 60.0
	await _settle()
	await _frozen_shot("quieto_paisaje.png")


## Punto del costado derecho del casco (mundo), a la altura de la chapa.
func _side_target(v: TrackedVehicle) -> Vector3:
	return v.global_transform * Vector3(1.6, 1.2, -0.3)


func hei() -> void:
	var v := _lab.vehicle
	_lab.set_test_invulnerable(true)
	var target := _side_target(v)
	var side := v.global_transform.basis.x.normalized()
	var along := v.global_transform.basis.z.normalized()
	var close_from := target + side * 6.0 + Vector3.UP * 1.2 + along * 2.5
	_look_world(close_from, target + Vector3.UP * 0.2)
	_lab.camera.fov = 60.0
	await _settle()
	_lab.fire_test_at(target, HEI_WEAPON)
	await _sequence("hei_cerca", [1, 2, 3, 6, 15, 40], func() -> void: _look_world(close_from, target + Vector3.UP * 0.2))
	await _physics(240)
	_rts_view(v, 34.0, 35.0)
	await _settle()
	_lab.fire_test_at(target, HEI_WEAPON)
	await _sequence("hei_rts34", [2, 15], func() -> void: _rts_view(v, 34.0, 35.0))


func rafaga() -> void:
	var v := _lab.vehicle
	_lab.set_test_invulnerable(true)
	var target := _side_target(v)
	var side := v.global_transform.basis.x.normalized()
	var along := v.global_transform.basis.z.normalized()
	var close_from := target + side * 10.0 + Vector3.UP * 2.0 + along * 4.0
	var aim_close := func() -> void: _look_world(close_from, target + Vector3.UP * 0.3)
	aim_close.call()
	_lab.camera.fov = 60.0
	await _settle()
	await _burst_sequence(v, "rafaga_cerca", [30, 60, 90], aim_close)
	await _physics(300)
	var aim_rts := func() -> void: _rts_view(v, 34.0, 35.0)
	aim_rts.call()
	await _settle()
	await _burst_sequence(v, "rafaga_rts34", [60], aim_rts)


## Ráfaga de 25 mm HEI-T a la cadencia del panel (3,3/s) con capturas en `frames`.
func _burst_sequence(v: TrackedVehicle, prefix: String, frames: Array, aim: Callable) -> void:
	var interval := 1.0 / VehicleLab.TEST_RATES[HEI_WEAPON]
	var timer := interval
	var at := 0
	var base := _side_target(v)
	var k := 0
	for f: int in frames:
		while at < f:
			await physics_frame
			timer += 1.0 / 60.0
			if timer >= interval:
				timer -= interval
				var spread := Vector3(0.0, sin(k * 1.7) * 0.25, cos(k * 2.3) * 0.9)
				_lab.fire_test_at(base + v.global_transform.basis * spread, HEI_WEAPON)
				k += 1
			await RenderingServer.frame_post_draw
			at += 1
		aim.call()
		await _frozen_shot("%s_c%03d.png" % [prefix, f])


func explosion() -> void:
	var v := _lab.vehicle
	var aim := func() -> void: _look(v, Vector3(24.0, 6.0, 12.0), Vector3(0.0, 5.0, 0.0))
	aim.call()
	_lab.camera.fov = 60.0
	await _settle()
	_explode()
	await _sequence("explosion_cerca", [2, 8, 30, 120, 600], aim)
	await _close()
	await _open()
	v = _lab.vehicle
	var aim34 := func() -> void: _rts_view(v, 34.0, 35.0)
	aim34.call()
	await _settle()
	_explode()
	await _sequence("explosion_rts34", [2, 8, 30, 900], aim34)
	await _close()
	await _open()
	v = _lab.vehicle
	var aim60 := func() -> void: _rts_view(v, 60.0, 35.0)
	aim60.call()
	await _settle()
	_explode()
	await _sequence("explosion_rts60", [2, 30, 900], aim60)
	await _close()
	await _open()
	v = _lab.vehicle
	var aim_fire := func() -> void: _look(v, Vector3(9.0, 3.0, 6.0), Vector3(0.0, 2.0, 0.0))
	aim_fire.call()
	_lab.camera.fov = 60.0
	await _settle()
	_explode()
	await _sequence("explosion_fuego", [1200], aim_fire)


## El M242 del Bradley tirando al suelo a 70 m (trazadores de VehicleProjectiles): de costado, cuadros 20, 40 y 70.
func canon() -> void:
	var v := _lab.vehicle
	var aim := func() -> void: _look(v, Vector3(9.0, 4.0, 10.0), Vector3(0.0, 1.0, -30.0))
	aim.call()
	_lab.camera.fov = 60.0
	await _settle()
	var list: Array[TrackedVehicle] = [v]
	_lab.select_vehicles(list)
	var target := v.global_transform * Vector3(0.0, 0.0, -70.0)
	target.y = VehicleLab.ground_height(target.x, target.z)
	_lab.order_fire(target)
	await _sequence("canon", [20, 40, 70], aim)


## Para ajustar valores rápido: quieto de cerca y paisaje, HEI de cerca (cuadro 2) y explosión de cerca (8 y 120).
func prueba() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(10.0, 3.5, 7.0), Vector3(0.0, 1.2, 0.0))
	_lab.camera.fov = 60.0
	await _settle()
	await _frozen_shot("p_quieto_cerca.png")
	_look(v, Vector3(22.0, 1.8, 18.0), Vector3(-10.0, 2.0, -6.0))
	await _settle()
	await _frozen_shot("p_quieto_paisaje.png")
	_lab.set_test_invulnerable(true)
	var target := _side_target(v)
	var close_from := target + v.global_transform.basis.x * 6.0 + Vector3.UP * 1.2 + v.global_transform.basis.z * 2.5
	_look_world(close_from, target + Vector3.UP * 0.2)
	await _settle()
	_lab.fire_test_at(target, HEI_WEAPON)
	await _sequence("p_hei", [2], func() -> void: _look_world(close_from, target + Vector3.UP * 0.2))
	await _physics(200)
	_lab.set_test_invulnerable(false)
	var aim := func() -> void: _look(v, Vector3(24.0, 6.0, 12.0), Vector3(0.0, 5.0, 0.0))
	aim.call()
	await _settle()
	_explode()
	await _sequence("p_explosion", [8, 120], aim)


func _explode() -> void:
	var fx := _lab.damage_effects
	if fx != null and "turret_toss_next" in fx:
		fx.set("turret_toss_next", 1)
	_lab.last_test_vehicle = _lab.vehicle
	_lab.dev_explode_vehicle()


func medida() -> void:
	var v := _lab.vehicle
	_rts_view(v, 45.0, 35.0)
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _physics(60)
	var base := await _frames_stats(300, viewport)
	print("[MEDIDA] quieto: cuadro medio %.2f ms (peor %.2f), GPU %.2f ms" % base)
	# Ráfaga de 25 mm (invencible, como el panel): 5 s.
	_lab.set_test_invulnerable(true)
	var interval := 1.0 / VehicleLab.TEST_RATES[HEI_WEAPON]
	var timer := interval
	var total := 0.0
	var worst := 0.0
	var gpu := 0.0
	var stamp := Time.get_ticks_usec()
	var target := _side_target(v)
	for i in 300:
		timer += 1.0 / 60.0
		if timer >= interval:
			timer -= interval
			_lab.fire_test_at(target + v.global_transform.basis * Vector3(0.0, sin(i * 0.7) * 0.25, cos(i * 1.3) * 0.9), HEI_WEAPON)
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		total += ms
		worst = maxf(worst, ms)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	print("[MEDIDA] ráfaga 25 mm: cuadro medio %.2f ms (peor %.2f), GPU %.2f ms" % [total / 300.0, worst, gpu / 300.0])
	await _physics(240)
	_lab.set_test_invulnerable(false)
	_lab.dev_repair_all()
	await _physics(60)
	_explode()
	var peak := 0.0
	var peak_gpu := 0.0
	stamp = Time.get_ticks_usec()
	for k in 150:
		await process_frame
		var now := Time.get_ticks_usec()
		peak = maxf(peak, (now - stamp) / 1000.0)
		peak_gpu = maxf(peak_gpu, RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		stamp = now
	print("[MEDIDA] explosión, pico en los primeros 2,5 s: %.2f ms (GPU pico %.2f)" % [peak, peak_gpu])
	var blast := await _frames_stats(150, viewport)
	print("[MEDIDA] explosión 2,5–5 s: cuadro medio %.2f ms (peor %.2f), GPU %.2f ms" % blast)
	await _physics(600)
	var burn := await _frames_stats(480, viewport)
	print("[MEDIDA] ardiendo 15–23 s: cuadro medio %.2f ms (peor %.2f), GPU %.2f ms" % burn)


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

## Unos cuadros para que la cámara, las sombras y el SSAO se asienten.
func _settle() -> void:
	for i in 20:
		await RenderingServer.frame_post_draw


func _rts_view(v: TrackedVehicle, distance: float, yaw_deg: float) -> void:
	var pitch := deg_to_rad(lerpf(TacticalCamera.NEAR_PITCH_DEG, TacticalCamera.FAR_PITCH_DEG,
		clampf(inverse_lerp(TacticalCamera.MIN_DISTANCE, TacticalCamera.MAX_DISTANCE, distance), 0.0, 1.0)))
	var center := v.global_transform * Vector3(0.0, 1.2, 0.0)
	var yaw := deg_to_rad(yaw_deg)
	var flat := (v.global_transform.basis * Vector3(cos(yaw), 0.0, -sin(yaw))).normalized()
	_lab.camera.fov = TacticalCamera.FOV_DEG
	_look_world(center + flat * cos(pitch) * distance + Vector3.UP * sin(pitch) * distance, center)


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
