extends SceneTree

## JUG-125: de dónde sale el coste del humo (con ventana: necesita GPU). Explota 155 mm en campo abierto y
## mide, con la cámara cerca (humo en toda la pantalla), a media distancia y lejos:
## - tiempo de GPU del cuadro (viewport), y de la simulación (marcas de tiempo smoke_sim_*);
## - lo mismo con el dibujo del humo oculto (para separar dibujo de simulación);
## - tiempo de CPU del cuadro.
## Uso: Godot --resolution 1600x900 --path . --script res://tools/profile_smoke.gd [-- three | grenade]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const A155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SmokeFluid.profile_gpu = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	# JUG-136: suelo liso como antes (las medidas siguen siendo comparables); `ground`: los suelos pintados.
	MapLab.pending_map = MapLab.explosion_lab_map(OS.get_cmdline_user_args().has("ground"))
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	var args := OS.get_cmdline_user_args()
	var three := args.has("three")
	if args.has("noshadow"):
		SmokeFluid.cloud_shadow = false
	if args.has("nofire"):
		SmokeFluid.fire_enabled = false
	if args.has("nogas"):
		lab.explosions.gas = null
	# JUG-136: `fine`: rejilla fina del humo (0,375 m).
	if args.has("fine") and lab.explosions.smoke != null:
		lab.explosions.smoke.set_fine_grid(true)
	if args.has("nosmoke"):
		lab.explosions.smoke = null
	var at := lab.map.on_ground(Vector3(14, 0, 12))
	var vp := lab.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var cam := Camera3D.new()
	lab.add_child(cam)
	cam.make_current()
	cam.look_at_from_position(at + Vector3(-60, 30, 60), at, Vector3.UP)
	for f in 30:
		await process_frame
	var base := await _measure(lab, vp, 60)
	print("[PROF] sin humo: cuadro %.2f ms (%.0f fps), GPU viewport %.2f ms" % [base.y, 1000.0 / base.y, base.x])
	# JUG-139: `grenade`: tres granadas de humo en vez de explosiones, medidas a los 15 s (nube formada).
	if args.has("grenade"):
		lab.smoke.add_cloud(at)
		lab.smoke.add_cloud(lab.map.on_ground(at + Vector3(10, 0, -6)))
		lab.smoke.add_cloud(lab.map.on_ground(at + Vector3(-8, 0, 8)))
		await _wait_seconds(15.0)
	else:
		lab.explosions.detonate(A155, at)
	if three and not args.has("grenade"):
		lab.explosions.detonate(A155, at + Vector3(30, 0, 0))
		lab.explosions.detonate(A155, at + Vector3(-28, 0, 22))
	# JUG-127: `six`: seis explosiones a 50 m entre sí (cada una pide su volumen) y si alguna se borra.
	if args.has("six"):
		var spots := [Vector3(55, 0, 0), Vector3(-55, 0, 0), Vector3(0, 0, 55), Vector3(0, 0, -55), Vector3(55, 0, 55)]
		for o: Vector3 in spots:
			lab.explosions.detonate(A155, lab.map.on_ground(at + o))
		await _wait_seconds(1.0)
		var with_smoke := 0
		for v in lab.smoke_volumes.volumes:
			if v.active:
				with_smoke += 1
		print("[PROF] seis explosiones separadas: %d volúmenes, %d con humo" % [lab.smoke_volumes.volumes.size(), with_smoke])
	await _wait_seconds(float(args[args.find("wait") + 1]) if args.has("wait") else 0.5)
	print("[PROF] volúmenes activos: %d" % lab.smoke_volumes.active_count())
	var views := {"cerca (humo en toda la pantalla)": at + Vector3(-6, 4, 6), "media (25 m)": at + Vector3(-18, 10, 18),
		"lejos (vista RTS, 60 m)": at + Vector3(-40, 40, 40)}
	for label: String in views:
		cam.look_at_from_position(views[label], at + Vector3(0, 4, 0), Vector3.UP)
		await _wait_seconds(0.1)
		var full := await _measure(lab, vp, 60)
		_set_drawn(lab, false)
		await _wait_seconds(0.05)
		var hidden := await _measure(lab, vp, 60)
		_set_drawn(lab, true)
		print("[PROF] %s: cuadro %.2f ms (%.0f fps; oculto el dibujo %.2f ms); GPU viewport %.2f ms; simulación GPU %.2f ms/cuadro; proceso %.2f ms, física %.2f ms, gas viejo %.2f ms/paso" % [
			label, full.y, 1000.0 / full.y, hidden.y, full.x, full.z, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, lab.gas.last_step_usec / 1000.0])
	quit()


func _wait_seconds(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _set_drawn(lab: MapLab, drawn: bool) -> void:
	for v in lab.smoke_volumes.volumes:
		for c in v.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = drawn and v.active


## x: GPU del viewport (ms), y: CPU del cuadro (ms), z: simulación en GPU por cuadro (ms).
func _measure(lab: MapLab, vp: RID, frames: int) -> Vector3:
	var rd := RenderingServer.get_rendering_device()
	var gas0 := lab.gas.step_usec
	var streak0 := EjectaStreaks.total_usec
	var v0 := EjectaStreaks.visits
	var s0 := EjectaStreaks.sweeps
	var su0 := EjectaStreaks.sweep_usec
	var u0 := EjectaStreaks.uploads
	var fluid0 := SmokeFluid.total_process_usec
	var phys0 := 0.0
	var gpu := 0.0
	var cpu := 0.0
	var sim := 0.0
	for f in frames:
		var t0 := Time.get_ticks_usec()
		await process_frame
		cpu += (Time.get_ticks_usec() - t0) / 1000.0
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		phys0 += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		var begin := -1.0
		for i in rd.get_captured_timestamps_count():
			var name := rd.get_captured_timestamp_name(i)
			if name == "smoke_sim_begin":
				begin = rd.get_captured_timestamp_gpu_time(i)
			elif name == "smoke_sim_end" and begin >= 0.0:
				sim += (rd.get_captured_timestamp_gpu_time(i) - begin) / 1000000.0
				begin = -1.0
	print("[PROF]   CPU por cuadro: gas viejo %.2f ms, trocitos %.2f ms, volúmenes de humo %.2f ms, física total %.2f ms" % [
		(lab.gas.step_usec - gas0) / 1000.0 / frames, (EjectaStreaks.total_usec - streak0) / 1000.0 / frames,
		(SmokeFluid.total_process_usec - fluid0) / 1000.0 / frames, phys0 / frames])
	print("[PROF]   trocitos por cuadro: %.0f visitas, %.0f barridos (%.2f ms), %.0f subidas" % [
		float(EjectaStreaks.visits - v0) / frames, float(EjectaStreaks.sweeps - s0) / frames,
		(EjectaStreaks.sweep_usec - su0) / 1000.0 / frames, float(EjectaStreaks.uploads - u0) / frames])
	return Vector3(gpu / frames, cpu / frames, sim / frames)
