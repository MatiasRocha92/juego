extends SceneTree

## JUG-288: tirones (cuadros lentos) al bombardear un monte y al pegar con el TOW, con ventana y tiempo real.
##   Godot --path . --script res://tools/bench_hitches.gd -- bosque|tow [detalle]
## Imprime los cuadros más lentos, la mediana y, con `detalle`, cuánto tarda cada sistema que oye la explosión.

const SHELL_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")

var _cam: Camera3D
var _play: MapLab
var _costs: Dictionary = {}
var _frames: Array = []
var _marks: Dictionary = {}
var _recording: bool = false
var _last: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if _recording:
		_frames.append([now - _last, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, _marks.duplicate(), RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()), RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())])
		_marks.clear()
	_last = now
	if _attribute:
		_tick_nodes(_delta)
	if SmokeFluid.profile_gpu and _recording:
		var rd := RenderingServer.get_rendering_device()
		var from := 0
		var total := 0
		var count := 0
		for i in rd.get_captured_timestamps_count():
			var at := rd.get_captured_timestamp_gpu_time(i)
			if rd.get_captured_timestamp_name(i) == "smoke_sim_begin":
				from = at
			elif rd.get_captured_timestamp_name(i) == "smoke_sim_end":
				total += at - from
				count += 1
		_sim.append([total / 1000000.0, count, _play.explosions.smoke.volumes.filter(func(v: SmokeFluid) -> bool: return v.active).size()])
	return false


var _sim: Array = []


## Con `nodos`: apaga el _process y el _physics_process de cada guion y los llama desde acá para medirlos uno por uno.
var _attribute: bool = false
var _by_script: Dictionary = {}
var _own: Dictionary = {}


func _tick_nodes(delta: float) -> void:
	for node in root.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script == null:
			continue
		if node.is_processing() and node.has_method("_process"):
			node.set_process(false)
			_own[node.get_instance_id()] = [node, script.resource_path.get_file()]
		if node.is_physics_processing() and not node is CharacterBody3D and node.has_method("_physics_process"):
			node.set_physics_process(false)
			_own_physics[node.get_instance_id()] = [node, script.resource_path.get_file()]
	_call_all(_own, "_process", delta)


var _own_physics: Dictionary = {}


func _physics_step() -> void:
	if _attribute:
		_call_all(_own_physics, "_physics_process", 1.0 / Engine.physics_ticks_per_second)


func _call_all(which: Dictionary, method: String, delta: float) -> void:
	var sums := {}
	for id: int in which.keys():
		if not is_instance_id_valid(id) or not (which[id][0] as Node).is_inside_tree():
			which.erase(id)
			continue
		var t0 := Time.get_ticks_usec()
		(which[id][0] as Node).call(method, delta)
		var key: String = "%s %s" % [which[id][1], method]
		sums[key] = int(sums.get(key, 0)) + Time.get_ticks_usec() - t0
	for key: String in sums:
		if not _by_script.has(key):
			_by_script[key] = [0, 0, 0]
		var e: Array = _by_script[key]
		e[0] += sums[key]
		e[1] = maxi(e[1], sums[key])
		e[2] += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[0] if not args.is_empty() else "bosque"
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var map := MapData.create(256, "tirones")
	map.add_spawn("A", Vector3(0, 0, 90), 180.0, 4)
	var kinds: Array[String] = ["tree_broad", "tree", "tree_pine", "tree_pine_young", "tree_pine_tall"]
	var n := 0
	if mode == "bosque":
		for x in range(-40, 41, 7):
			for z in range(-50, 11, 7):
				map.add_object(kinds[n % kinds.size()], Vector3(x + (n * 7 % 5) - 2, 0, z + (n * 3 % 5) - 2), 37.0 * n)
				n += 1
	MapLab.pending_map = map
	_play = (load("res://content/maps/play/map_play.tscn") as PackedScene).instantiate() as MapLab
	root.add_child(_play)
	while _play.vehicle_force == null or _play.vehicle_force.vehicles.is_empty():
		await physics_frame
	_cam = Camera3D.new()
	_cam.far = 1500.0
	root.add_child(_cam)
	_cam.global_position = Vector3(-10, 32, 45)
	_cam.look_at(Vector3(0, 2, -15))
	_cam.make_current()
	for i in 240:
		await process_frame
	print("[tirones] %s: %d árboles" % [mode, n])
	# Para aislar costos: sin humo volumétrico, sin quebrar árboles, sin chispas y tierra.
	if args.has("sinhumo"):
		_play.explosions.smoke = null
	if args.has("sinquebrar"):
		_play.field_props.breaker.service = null
	if args.has("detalle"):
		_wrap(_play.explosions.exploded)
	_attribute = args.has("nodos")
	SmokeFluid.profile_gpu = args.has("fluido")
	physics_frame.connect(_physics_step)
	_recording = true
	await call(mode)
	_recording = false
	_report()
	quit()


## Bombardeo: doce proyectiles de 155, uno cada 0,7 s.
func bosque() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 288
	for i in 60:
		await process_frame
	for shot in 12:
		await physics_frame
		var at := _play.map.on_ground(Vector3(rng.randf_range(-32, 32), 0, rng.randf_range(-42, 2)))
		var t0 := Time.get_ticks_usec()
		_play.explosions.detonate(SHELL_155, at, "", false, Vector3(60, -250, -120))
		_marks["155 #%d" % shot] = Time.get_ticks_usec() - t0
		await create_timer(0.7).timeout
	await create_timer(3.0).timeout


## Cuatro misiles contra otro Bradley.
func tow() -> void:
	var force := _play.vehicle_force
	var v := force.vehicles[0]
	v.place_on_ground(_play.map.on_ground(Vector3(0, 0, 50)), 0.0)
	var victim := force.spawn(load("res://content/definitions/vehicles/bradley_m3a3.tres"), _play.map.on_ground(Vector3(0, 0, -40)), PI * 0.5, "BLANCO", "B")
	_cam.global_position = Vector3(-14, 8, -20)
	_cam.look_at(Vector3(0, 1, -40))
	await create_timer(2.0).timeout
	var t := v.missile_launcher
	t.fired.connect(func(_m: Transform3D, _d: MissileDefinition) -> void: _marks["sale"] = 0)
	for shot in 4:
		if t.ready_count() == 0:
			t.loaded.assign([true, true])
			t.state = VehicleMissileLauncher.State.READY
		force.missiles.last_result = {}
		if not is_instance_valid(victim) or not force.order_missile([v] as Array[TrackedVehicle], victim.global_position + Vector3.UP, victim):
			print("no tiró: ", t.last_refusal)
			break
		while force.missiles.last_result.is_empty():
			await physics_frame
		_marks["impacto %d (paso %d us, daño %s, dibujo %d)" % [shot, force.missiles.last_physics_usec, force.missiles.last_result.get("usec"), _play.explosions.last_effect_usec]] = 0
		await create_timer(1.5).timeout


func _wrap(sig: Signal) -> void:
	for c: Dictionary in sig.get_connections():
		var target: Callable = c["callable"]
		var name := "%s.%s" % [(target.get_object().get_script() as Script).resource_path.get_file() if target.get_object() != null and target.get_object().get_script() != null else "?", target.get_method()]
		sig.disconnect(target)
		sig.connect(func(report: Variant) -> void:
			var t0 := Time.get_ticks_usec()
			target.call(report)
			var cost := Time.get_ticks_usec() - t0
			if not _costs.has(name):
				_costs[name] = []
			(_costs[name] as Array).append(cost))


func _report() -> void:
	var times: Array = _frames.map(func(f: Array) -> int: return f[0])
	var sorted := times.duplicate()
	sorted.sort()
	var over := func(ms: float) -> int: return times.filter(func(t: int) -> bool: return t > ms * 1000.0).size()
	print("[tirones] %d cuadros · mediana %.1f ms · p99 %.1f · peor %.1f · más de 25 ms: %d · de 50: %d · de 100: %d" % [times.size(),
		sorted[sorted.size() / 2] / 1000.0, sorted[int(sorted.size() * 0.99)] / 1000.0, sorted[-1] / 1000.0, over.call(25.0), over.call(50.0), over.call(100.0)])
	print("[tirones] trocitos: lo más dibujado sin comprobar %.0f ms · aplazados %d" % [EjectaStreaks.worst_late * 1000.0, EjectaStreaks.deferred])
	if not _sim.is_empty():
		var busy := _sim.filter(func(e: Array) -> bool: return e[1] > 0)
		var sum := 0.0
		var top := 0.0
		var most := 0
		var calls := 0
		for e: Array in busy:
			sum += e[0]
			calls += e[1]
			top = maxf(top, e[0])
			most = maxi(most, e[2])
		print("[tirones] fluido: %.2f ms por tanda y volumen · máx por cuadro %.1f ms · tandas %d en %d cuadros · volúmenes a la vez %d" % [sum / maxi(calls, 1), top, calls, busy.size(), most])
	var gpu: Array = _frames.map(func(f: Array) -> float: return f[4])
	gpu.sort()
	var draw: Array = _frames.map(func(f: Array) -> float: return f[5])
	draw.sort()
	var phys: Array = _frames.map(func(f: Array) -> float: return f[2])
	phys.sort()
	var proc: Array = _frames.map(func(f: Array) -> float: return f[1])
	proc.sort()
	print("[tirones] física (máx por s): mediana %.1f · cálculo (máx por s): mediana %.1f" % [phys[phys.size() / 2], proc[proc.size() / 2]])
	print("[tirones] placa: mediana %.1f ms, p99 %.1f · dibujo en procesador: mediana %.1f, p99 %.1f" % [gpu[gpu.size() / 2], gpu[int(gpu.size() * 0.99)], draw[draw.size() / 2], draw[int(draw.size() * 0.99)]])
	var order := range(_frames.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _frames[a][0] > _frames[b][0])
	for i: int in order.slice(0, 16):
		var near := {}
		for k in range(maxi(i - 2, 0), mini(i + 2, _frames.size())):
			near.merge(_frames[k][3])
		print("  cuadro %d: %.1f ms (cálculo %.1f, física %.1f) %s" % [i, _frames[i][0] / 1000.0, _frames[i][1], _frames[i][2], near if not near.is_empty() else ""])
	var ids := _by_script.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return _by_script[a][0] > _by_script[b][0])
	for key: String in ids.slice(0, 22):
		print("  %-52s media %.2f ms · máx %.1f" % [key, _by_script[key][0] / 1000.0 / _by_script[key][2], _by_script[key][1] / 1000.0])
	print("  placa: %.1f ms · explosión: dibujo %.1f ms" % [RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()), _play.explosions.last_effect_usec / 1000.0])
	for name: String in _costs:
		var list: Array = _costs[name]
		var total := 0
		for c: int in list:
			total += c
		print("  %-46s media %.1f ms · máx %.1f · primeros %s" % [name, total / 1000.0 / list.size(), (list.max() as int) / 1000.0, str(list.slice(0, 6))])
