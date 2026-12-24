extends SceneTree

## JUG-219: capturas de la salva de fósforo blanco del Bradley (comparables con dibujos/humo-vehiclulo.webp):
## a 0,3, 1, 3, 10 y 30 s del primer estallido, desde atrás y arriba del vehículo y de costado. Imprime
## [MEDIDA] con los pedazos, focos, luces, nubes y el tiempo de cuadro mientras vuelan los pedazos.
## Uso (con ventana, GPU):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_wp_smoke.gd -- <carpeta> [atardecer]
## `atardecer`: sol bajo y anaranjado y cielo oscuro (se ven mejor el brillo y las luces).

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
## Segundos desde el primer estallido.
const MOMENTS: Array[float] = [0.3, 1.0, 3.0, 10.0, 30.0]

var _out_dir: String
var _lab: VehicleLab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var dusk := args.has("atardecer")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	root.add_child(_lab)
	await _physics(2)
	for node in _lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	if dusk:
		_make_dusk()
	var v := _lab.vehicle
	var launcher := v.smoke_launcher
	_lab.camera_locked = true
	await _physics(90)
	var prefix := "atardecer_" if dusk else ""
	v.fire_smoke_grenades()
	var waited := 0.0
	var worst := 0.0
	var total := 0.0
	var frames := 0
	var first_burst := -1.0
	var moment_index := 0
	var stamp := Time.get_ticks_usec()
	while moment_index < MOMENTS.size():
		await physics_frame
		waited += 1.0 / Engine.physics_ticks_per_second
		var now := Time.get_ticks_usec()
		if not launcher.wp_positions.is_empty():
			var ms := (now - stamp) / 1000.0
			total += ms
			worst = maxf(worst, ms)
			frames += 1
		stamp = now
		if first_burst < 0.0 and launcher.bursts > 0:
			first_burst = waited
		if first_burst < 0.0 or waited - first_burst < MOMENTS[moment_index]:
			continue
		var tag := ("%.1f" % MOMENTS[moment_index]).replace(".", "_")
		_look(v, Vector3(4.0, 7.0, 14.0), Vector3(0.0, 2.0, -28.0))
		await _frozen_shot("%swp_atras_%ss.png" % [prefix, tag])
		_look(v, Vector3(-55.0, 6.0, -26.0), Vector3(0.0, 3.0, -30.0))
		await _frozen_shot("%swp_costado_%ss.png" % [prefix, tag])
		var visual := launcher.get_node_or_null("WhitePhosphorus") as WhitePhosphorusVisual
		print("[MEDIDA] %.1f s: pedazos en vuelo %d, ardiendo %d, focos %d (luces %d, trazos %d, fuegos %d), nubes %d, volúmenes %d" % [
			MOMENTS[moment_index], launcher.wp_positions.size(), launcher.fire_left.size(), launcher.focus_left.size(),
			visual.light_count() if visual else -1, visual.streak_count() if visual else -1,
			visual.fire_count() if visual else -1, _lab.smoke.cloud_count, _lab.smoke_volumes.active_count()])
		moment_index += 1
		stamp = Time.get_ticks_usec()
	print("[MEDIDA] cuadro mientras vuelan los pedazos: medio %.2f ms, peor %.2f ms (%d cuadros)" % [
		total / maxf(frames, 1), worst, frames])
	quit()


## Sol bajo y anaranjado, poca luz de cielo.
func _make_dusk() -> void:
	for node in _lab.find_children("*", "DirectionalLight3D", true, false):
		var sun := node as DirectionalLight3D
		sun.light_energy *= 0.25
		sun.light_color = Color(1.0, 0.62, 0.38)
		sun.rotation_degrees.x = -6.0
	for node in _lab.find_children("*", "WorldEnvironment", true, false):
		var env := (node as WorldEnvironment).environment
		if env != null:
			env.ambient_light_energy *= 0.3
			env.background_energy_multiplier *= 0.25
			env.tonemap_exposure *= 0.8


func _look(v: TrackedVehicle, from_local: Vector3, at_local: Vector3) -> void:
	var xf := v.global_transform
	_lab.camera.global_position = xf * from_local
	_lab.camera.look_at(xf * at_local, Vector3.UP)


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _frozen_shot(file_name: String) -> void:
	paused = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])
	paused = false
