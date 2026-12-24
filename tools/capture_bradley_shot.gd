extends SceneTree

## JUG-224: capturas cuadro a cuadro del disparo del M242 del Bradley y del impacto del 25 mm (HEI-T), para
## compararlas con dibujos/frames-disparo-bradley.png, disparo-bradley-humo.png, bradley-firing-dust.jpg y
## explosion-25mm.png. Con ventana (GPU):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_bradley_shot.gd -- <carpeta> [modo]
## Modos (por defecto `todo`; varios separados por comas):
## - `costado`: un tiro desde el costado (cuadros 0, 1, 2, 3, 6, 12, 30, 60, 120, 180, 240 y 300 después del disparo).
## - `atras`: un tiro desde atrás y arriba de la torreta (cuadros 0, 1, 3, 12, 45 y 120).
## - `cerca`: la boca de cerca, de costado, en reposo y en el cuadro del disparo (dónde nace el trazador).
## - `rafaga`: 3 s a 200/min desde el costado (1 s, 3 s y 6 s): el humo se acumula.
## - `impacto`: un tiro al suelo a ~22 m, visto de costado a ~11 m del impacto (cuadros 0, 1, 2, 4, 8, 20 y 60;
##   imprime cuántas chispas hay en el aire a los 8 cuadros).
## - `medida`: ráfaga sostenida de 10 s a 200/min con impactos a ~60 m: tiempo de cuadro, CPU y GPU del dibujo
##   (RenderingServer.viewport_get_measured_render_time_*). Con `sin` al final: sin los efectos nuevos
##   (fogonazo, humo de boca, chispas y destello del impacto) para comparar.
## Las capturas congelan el árbol (paused) mientras se guarda la imagen. Detrás del vehículo (del lado contrario a la
## cámara de costado) se pone una pared verde oscura de 80 × 14 m a 30 m, como la línea de árboles de las fotos:
## el humo gris claro contra el suelo claro del laboratorio casi no se distingue.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"

var _out_dir: String
var _lab: VehicleLab


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var mode := args[1] if args.size() > 1 else "todo"
	if args.has("sin"):
		MuzzleEffect.enabled = false
		SmokeVolumes.muzzle_smoke = false
		ShellImpactEffect.enabled = false
	# `sin_humo` / `sin_impacto` (medida): sin el humo de boca o sin el destello y las chispas del impacto.
	if args.has("sin_humo"):
		SmokeVolumes.muzzle_smoke = false
	if args.has("sin_impacto"):
		ShellImpactEffect.enabled = false
	# `sin_empuje`: sin la onda de boca de JUG-222 (para ver solo el humo de los gases).
	if args.has("sin_empuje"):
		SmokeVolumes.push_bodies = false
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var modes: PackedStringArray = ["cerca", "costado", "atras", "rafaga", "impacto"] if mode == "todo" else mode.split(",")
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
	# Un llano del laboratorio, de cara a −Z (sin lomas ni obstáculos delante).
	v.place_on_ground(Vector3(60.0, VehicleLab.ground_height(60.0, 80.0), 80.0), 0.0)
	v.aim_angles(0.0, 0.0)
	_add_backdrop(v)
	await _physics(120)


func _add_backdrop(v: TrackedVehicle) -> void:
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 14.0, 80.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.13, 0.2, 0.12)
	material.roughness = 1.0
	box.material = material
	wall.mesh = box
	_lab.add_child(wall)
	wall.global_transform = v.global_transform * Transform3D(Basis.IDENTITY, Vector3(-30.0, 6.0, -10.0))


func _close() -> void:
	_lab.queue_free()
	await _physics(3)


func cerca() -> void:
	var v := _lab.vehicle
	var muzzle := v.muzzle_position()
	_look_world(muzzle + v.global_transform.basis.x * 1.6 + Vector3.UP * 0.15, muzzle)
	await _frozen_shot("00_boca_reposo.png")
	await _shoot()
	await _frozen_shot("01_boca_disparo_c0.png")
	await process_frame
	await _frozen_shot("02_boca_disparo_c1.png")


func costado() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(13.0, 2.5, -6.0), Vector3(0.0, 2.0, -7.5))
	await _frozen_shot("10_costado_antes.png")
	await _shoot()
	await _sequence("11_costado", [0, 1, 2, 3, 6, 12, 30, 60, 120, 180, 240, 300])


func atras() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(1.4, 4.6, 4.0), Vector3(0.0, 1.5, -30.0))
	await _shoot()
	await _sequence("20_atras", [0, 1, 3, 12, 45, 120])


func rafaga() -> void:
	var v := _lab.vehicle
	_look(v, Vector3(13.0, 2.5, -6.0), Vector3(0.0, 2.0, -7.5))
	v.gun.set_fire_mode(2)
	v.set_trigger(true)
	await _physics(60)
	await _frozen_shot("30_rafaga_1s.png")
	await _physics(120)
	v.set_trigger(false)
	await _frozen_shot("31_rafaga_3s.png")
	await _physics(180)
	await _frozen_shot("32_rafaga_6s.png")


func impacto() -> void:
	var v := _lab.vehicle
	# 2,3 m de alto: −5,5° pega a ~24 m.
	v.aim_angles(0.0, -5.5)
	await _physics(90)
	var hit := v.global_transform * Vector3(0.0, 0.0, -26.0)
	_look_world(hit + v.global_transform.basis.x * 11.0 + Vector3.UP * 2.0 + v.global_transform.basis.z * 2.0, hit + Vector3.UP * 1.0)
	var before := _lab.projectiles.impact_count
	v.gun.set_fire_mode(0)
	v.set_trigger(true)
	for i in 120:
		await physics_frame
		if _lab.projectiles.impact_count > before:
			break
	v.set_trigger(false)
	print("[CAPTURA] impacto en %s (a %.1f m de la boca)" % [_lab.projectiles.last_impact_point,
		_lab.projectiles.last_impact_point.distance_to(v.muzzle_position())])
	await _sequence("40_impacto", [0, 1, 2, 4, 8])
	var effect := _lab.projectiles.impact_effect
	var points := effect._sparks.positions()
	var high := 0
	for p in points:
		if p.y > _lab.projectiles.last_impact_point.y + 0.5:
			high += 1
	print("[CAPTURA] chispas vivas %d, en el aire (>0,5 m) %d, en reposo %d" % [effect.spark_count(), high, effect._sparks.resting_count()])
	await _sequence("40_impacto_b", [12, 52])


func medida() -> void:
	var v := _lab.vehicle
	v.aim_angles(0.0, -2.0)
	await _physics(60)
	_look(v, Vector3(20.0, 6.0, 6.0), Vector3(0.0, 1.5, -30.0))
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _physics(30)
	v.gun.set_fire_mode(2)
	v.set_trigger(true)
	# El primer segundo arma el humo; se mide del 2.º al 10.º.
	await _physics(120)
	var frames := 480
	var total := 0.0
	var worst := 0.0
	var gpu := 0.0
	var cpu := 0.0
	var stamp := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		total += ms
		worst = maxf(worst, ms)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	v.set_trigger(false)
	print("[MEDIDA] ráfaga 200/min %s: cuadro medio %.2f ms (peor %.2f), dibujo GPU %.2f ms, dibujo CPU %.2f ms; disparos %d, impactos %d, volúmenes activos %d, chispas vivas %d" % [
		" ".join(OS.get_cmdline_user_args().slice(2)) if OS.get_cmdline_user_args().size() > 2 else "con efectos nuevos", total / frames, worst, gpu / frames,
		cpu / frames, v.gun.shots_fired, _lab.projectiles.impact_count, _lab.smoke_volumes.active_count(),
		_lab.projectiles.impact_effect.spark_count() if _lab.projectiles.impact_effect != null else 0])


## Dispara un tiro y vuelve en el primer cuadro dibujado después del disparo.
func _shoot() -> void:
	var gun := _lab.vehicle.gun
	gun.set_fire_mode(0)
	var before := gun.shots_fired
	gun.set_trigger(true)
	for i in 30:
		await physics_frame
		if gun.shots_fired > before:
			break
	gun.set_trigger(false)


## Capturas en los cuadros dados (contados desde ahora).
func _sequence(prefix: String, frames: Array) -> void:
	var at := 0
	for f: int in frames:
		while at < f:
			await process_frame
			at += 1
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
