extends SceneTree

## JUG-288: tirones (cuadros lentos) al bombardear un monte y al pegar con el TOW, con ventana y tiempo real.
##   Godot --path . --script res://tools/bench_hitches.gd -- bosque|tow|casa|pueblo|bodega [detalle]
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


var _render_seen: Dictionary = {}
var _line: Array[String] = []
var _said: Array[String] = []


## Lo que se imprime durante la medida se guarda para el final: escribir en la consola frena hasta 40 ms.
func _say(text: String) -> void:
	_said.append(text)


var _line_at: int = 0


## Línea de tiempo del cuadro: cada cosa con lo que pasó desde la anterior (ms).
func _event(what: String) -> void:
	var now := Time.get_ticks_usec()
	_line.append("%.1f %s" % [(now - _line_at) / 1000.0, what])
	_line_at = now


## JUG-318: lo que hizo el dibujado desde el cuadro anterior: compilaciones por origen, MB de texturas y búferes.
func _note_render() -> void:
	var now := {
		"comp_dibujo": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
		"comp_especial": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION),
		"comp_malla": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
		"comp_superficie": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
		"comp_lienzo": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS),
		"KB_textura": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1024.0,
		"KB_bufer": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1024.0,
	}
	for key: String in now:
		var change := int(now[key] - float(_render_seen.get(key, now[key])))
		if change != 0 and (not key.begins_with("KB") or absi(change) > 512):
			_marks[key] = change
	_render_seen = now


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	_note_render()
	_event("cuadro")
	if _recording:
		if now - _last > 60000:
			_say("[linea] %.1f ms: %s" % [(now - _last) / 1000.0, " ".join(_line)])
		_line.clear()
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
	# Buscar nodos nuevos cuesta: uno de cada cuatro cuadros.
	if Engine.get_process_frames() % 4 == 0:
		_adopt_nodes()
	_call_all(_own, "_process", delta)


func _adopt_nodes() -> void:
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
		if int(sums[key]) > 1500:
			_marks[key] = int(_marks.get(key, 0)) + int(sums[key])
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
	if mode == "casa" or mode == "salva":
		map = (load("res://tools/capture_bmis_hud.gd") as GDScript).build_map()
	if mode == "bodega":
		for spot: Vector3 in [Vector3(-8, 0, -14), Vector3(6, 0, -18)]:
			var item := map.add_object("cellar", spot, 0.0, {"seed": int(spot.x > 0.0)})
			item.y = MapObjectBuilder.auto_base_height(map, item)
	if mode == "pueblo":
		for spot: Vector3 in [Vector3(-14, 0, -8), Vector3(10, 0, -20), Vector3(14, 0, 6)]:
			map.add_object("house", spot, 0.0, {"seed": int(spot.x) + 100})
		map.add_road("asphalt", 6.0, PackedVector2Array([Vector2(-94, 4), Vector2(94, -2)]))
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
	if args.has("sinhud"):
		_play.bmis.visible = false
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


## JUG-309: dos bodegas; ocho de 152 en el techo de cada una, hasta que se derrumban.
func bodega() -> void:
	var heavy: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_artillery_152.tres")
	var vaults: Array = _play.structures.structures.filter(func(s: DestructibleStructure) -> bool: return s.vault != null)
	_play.structures.vault_collapsed.connect(func(_b: Building) -> void: _marks["derrumbe"] = 0)
	await create_timer(0.5).timeout
	_frames.clear()
	for shot in 16:
		await physics_frame
		var vault: CellarVault = vaults[shot % 2].vault
		var x := vault.earth.spec.half.x - 1.1
		var at := vault.building.to_global(Vector3(x, 3.0 + vault.earth.height_at(x, 0.6), 0.6))
		var t0 := Time.get_ticks_usec()
		_play.explosions.detonate(heavy, at, "", false, Vector3(60, -250, -120))
		_marks["152 #%d" % shot] = Time.get_ticks_usec() - t0
		_marks["tierra"] = vault.earth.last_start_usec + vault.earth.last_apply_usec
		await create_timer(0.8).timeout
	await create_timer(3.0).timeout
	print("[tirones] derrumbadas: %d" % vaults.filter(func(s: DestructibleStructure) -> bool: return s.vault.is_collapsed).size())


## JUG-303: el apoyo de artillería del comandante sobre tres casas y un camino.
func pueblo() -> void:
	_play.explosions.exploded.connect(func(_r: ExplosionService.ExplosionReport) -> void: _marks["cae"] = 0)
	# Para ver qué tirones no son del bombardeo.
	if OS.get_cmdline_user_args().has("sintiro"):
		await create_timer(8.0).timeout
		return
	_play.support_calls.request(SupportCallService.call_by_id("artillery"), _play.map.on_ground(Vector3(4, 0, -12)), "A", Vector3.FORWARD)
	await create_timer(22.0).timeout


## JUG-318: ocho de 155 cada 0,4 s entre soldados, vehículos y casas; cuánto tarda cada etapa y cada sistema.
func salva() -> void:
	_exact = true
	_stamps()
	var rng := RandomNumberGenerator.new()
	rng.seed = 318
	var center := _play.map.on_ground(Vector3(0, 0, -14))
	for i in _play.vehicle_force.vehicles.size():
		_play.vehicle_force.vehicles[i].place_on_ground(_play.map.on_ground(center + Vector3(-9 + i * 17, 0, 3)), 0.6)
	# Un grupo enemigo donde cae; los propios quedan donde empezaron.
	var theirs := _play.units.filter(func(s: Soldier) -> bool: return s.faction_id == "B")
	for i in mini(theirs.size(), 16):
		var around := Vector3(5.0 + (i % 4) * 3.0, 0, 0).rotated(Vector3.UP, TAU * i / 16.0)
		(theirs[i] as Soldier).global_position = _play.map.on_ground(center + around)
	await create_timer(1.5).timeout
	_frames.clear()
	await create_timer(1.5).timeout
	var calm := _frames.map(func(f: Array) -> int: return f[0])
	calm.sort()
	_say("[salva] antes de tirar: mediana %.1f ms, peor %.1f" % [calm[calm.size() / 2] / 1000.0, calm[-1] / 1000.0])
	if OS.get_cmdline_user_args().has("quien"):
		for unit in _play.units:
			for sig: Signal in [unit.went_down, unit.died, unit.health.state_changed, unit.health.incapacitated, unit.health.died,
					unit.health.health_changed, unit.health.hit_taken, unit.health.amputated]:
				_time_links(sig, unit.entity_id)
	_frames.clear()
	var takers: Array[Node] = []
	if OS.get_cmdline_user_args().has("reparto"):
		for physics: bool in [true, false]:
			var taker: Node = (load("res://tools/profile_play_perf.gd") as GDScript).get_script_constant_map()["Taker"].new()
			taker.physics = physics
			taker.process_physics_priority = -1000000
			taker.process_priority = -1000000
			root.add_child(taker)
			taker.watch(root)
			takers.append(taker)
			(physics_frame if physics else process_frame).connect(func() -> void:
				for key: String in taker.frame_costs:
					if int(taker.frame_costs[key]) > 30000:
						_say("[parón] %s %s %.0f ms" % [key, "paso" if physics else "cuadro", taker.frame_costs[key] / 1000.0])
					if int(taker.frame_costs[key]) > 2000:
						var mark := key + (" f" if physics else " c")
						_marks[mark] = int(_marks.get(mark, 0)) + int(taker.frame_costs[key])
				taker.frame_costs.clear())
		await create_timer(1.0).timeout
		for taker in takers:
			_totals("quieto", taker)
		_frames.clear()
	if OS.get_cmdline_user_args().has("rescate"):
		var ours := _play.units.filter(func(s: Soldier) -> bool: return s.faction_id == "A")
		for round in 2:
			for k in range(1, 5):
				var t0 := Time.get_ticks_usec()
				var plan := _play.care.plan_for(ours[0], ours[k])
				print("[rescate] ronda %d: plan %.1f ms (%s, %.1f m) preguntas %d" % [round, (Time.get_ticks_usec() - t0) / 1000.0, plan.candidate_id, plan.path_length, _play.cover._footing.asked])
			await create_timer(1.0).timeout
		quit()
		return
	var baked := [_play.nav_rebakes]
	physics_frame.connect(func() -> void:
		if _play.nav_rebakes != baked[0]:
			baked[0] = _play.nav_rebakes
			_say("[caminos] lanzar el horneado: %.1f ms" % (_play.last_bake_call_usec / 1000.0)))
	for link: Dictionary in _play.navigation_region.bake_finished.get_connections():
		var target: Callable = link["callable"]
		_play.navigation_region.bake_finished.disconnect(target)
		_play.navigation_region.bake_finished.connect(func() -> void:
			_event("(horneado")
			var t0 := Time.get_ticks_usec()
			target.call()
			_event("horneado)")
			_say("[caminos] al terminar, %s: %.1f ms" % [target.get_method(), (Time.get_ticks_usec() - t0) / 1000.0]))
	_say("[salva] mapa de %d m" % _play.map.size_m)
	var service := _play.explosions
	for shot in 8:
		await physics_frame
		var at := _play.map.on_ground(center + Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-8, 8)))
		var t0 := Time.get_ticks_usec()
		var got := service.detonate(SHELL_155, at, "", false, Vector3(60, -250, -120))
		var total := Time.get_ticks_usec() - t0
		_marks["155 #%d" % shot] = total
		_event("DISPARO")
		var parts: Array[String] = []
		for name: String in _costs:
			var cost: int = _costs[name][-1]
			if cost > 700:
				parts.append("%s %.1f" % [name.get_slice(".", 0), cost / 1000.0])
		_say("[salva] #%d %.1f ms: %s | %s" % [shot, total / 1000.0, service.stage_usec, ", ".join(parts)])
		_say("        onda %d · esquirlas %d en %d · miembros %d · destrozados %d · derribos %d · aturdidos %d" % [got.blast_ids.size(), got.fragment_points.values().reduce(func(sum: int, p: Array) -> int: return sum + p.size(), 0), got.fragment_hits.size(), got.amputations.size(), got.devastations.size(), got.knockdowns.size(), got.staggers.size()])
		if OS.get_cmdline_user_args().has("rayo"):
			root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 50.0, at))
			_event("rayo")
		await create_timer(0.4).timeout
	for taker in takers:
		_totals("en la salva", taker)
	await create_timer(6.0).timeout


## Lo que más cuesta: ocho proyectiles de 155 en las casas de un pueblo con dos escuadrones y vehículo.
func casa() -> void:
	var service := _play.structures
	_exact = true
	_stamps()
	var seen := [service.blast_usec_total, service.solver_usec, _play.nav_rebakes, _compiled()]
	physics_frame.connect(func() -> void:
		_marks["pasos"] = int(_marks.get("pasos", 0)) + 1
		_marks["casas"] = int(_marks.get("casas", 0)) + service.last_physics_usec
		if service.blast_usec_total != seen[0]:
			_marks["onda"] = service.blast_usec_total - int(seen[0])
			seen[0] = service.blast_usec_total
		if service.solver_usec != seen[1]:
			_marks["solver"] = int(_marks.get("solver", 0)) + service.solver_usec - int(seen[1])
			seen[1] = service.solver_usec
		if _play.nav_rebakes != seen[2]:
			_marks["horneado"] = _play.last_bake_call_usec
			seen[2] = _play.nav_rebakes)
	process_frame.connect(func() -> void:
		var compiled := _compiled()
		if compiled != seen[3]:
			_marks["compila"] = compiled - int(seen[3])
			seen[3] = compiled
		for proxy: HouseFarProxy in _proxies:
			if is_instance_valid(proxy) and proxy.rebuilds != int(_proxies[proxy]):
				_proxies[proxy] = proxy.rebuilds
				_marks["lejano"] = proxy.last_rebuild_usec)
	for proxy in root.find_children("FarProxy", "", true, false):
		_proxies[proxy] = (proxy as HouseFarProxy).rebuilds
	var houses := service.structures.filter(func(h: DestructibleStructure) -> bool: return h.building != null)
	# Que el armado de esta prueba no cuente como tirón.
	await create_timer(0.5).timeout
	_frames.clear()
	var shots := 8
	for shot in shots:
		await physics_frame
		var house: DestructibleStructure = houses[shot % mini(houses.size(), 3)]
		var box := service._bounds(house)
		var side := Vector3(-2.0 + 4.0 * (shot % 2), 0.0, box.size.z * (0.3 if shot % 3 == 0 else 0.6))
		var at := _play.map.on_ground(house.global_transform * (box.get_center() + side))
		var t0 := Time.get_ticks_usec()
		_play.explosions.detonate(SHELL_155, at, "", false, Vector3(60, -250, -120))
		_marks["155 #%d" % shot] = Time.get_ticks_usec() - t0
		await create_timer(1.4).timeout
	await create_timer(3.0).timeout


## Reparte el cuadro: guiones por paso y por cuadro, motor de física (y navegación) y dibujo.
class Stamp extends Node:
	var bench: SceneTree
	var last: bool = false
	var other: Stamp
	var at_physics: int = 0
	var at_process: int = 0

	func _ready() -> void:
		process_priority = 100000 if last else -100000
		process_physics_priority = process_priority

	func _physics_process(_delta: float) -> void:
		var now := Time.get_ticks_usec()
		bench._event("paso]" if last else "paso>")
		if last:
			_add("fis_guiones", now - other.at_physics)
		else:
			_close(now)
		at_physics = now

	func _process(_delta: float) -> void:
		var now := Time.get_ticks_usec()
		bench._event("proc]" if last else "proc>")
		if last:
			_add("cuadro_guiones", now - other.at_process)
		else:
			_close(now)
		at_process = now

	## El paso anterior terminó: lo que pasó desde su último guion es del motor.
	func _close(now: int) -> void:
		if other.at_physics > other.at_process:
			_add("fis_motor", now - other.at_physics)
			_add("fis_motor_max", maxi(now - other.at_physics - int(bench._marks.get("fis_motor_max", 0)), 0))
			other.at_physics = 0
		elif other.at_process > 0:
			_add("dibujo", now - other.at_process)
			other.at_process = 0

	func _add(what: String, usec: int) -> void:
		bench._marks[what] = int(bench._marks.get(what, 0)) + usec


func _stamps() -> void:
	var first := Stamp.new()
	var last := Stamp.new()
	first.bench = self
	last.bench = self
	last.last = true
	first.other = last
	last.other = first
	root.add_child(first)
	root.add_child(last)
	# «dibujo» partido: lo aplazado (call_deferred, relojes) antes de dibujar y el dibujado mismo.
	var draw := [0]
	RenderingServer.frame_pre_draw.connect(func() -> void:
		draw[0] = Time.get_ticks_usec()
		if last.at_process > 0:
			_marks["  aplazado"] = draw[0] - last.at_process)
	physics_frame.connect(func() -> void: _event("[paso"))
	process_frame.connect(func() -> void: _event("[proc"))
	RenderingServer.frame_pre_draw.connect(func() -> void: _event("predib"))
	RenderingServer.frame_post_draw.connect(func() -> void: _event("dib"))
	RenderingServer.frame_post_draw.connect(func() -> void: _marks["  dibujado"] = Time.get_ticks_usec() - draw[0])


func _compiled() -> int:
	var total := 0
	for kind in 5:
		total += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + kind)
	return total


var _proxies: Dictionary = {}
var _exact: bool = false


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


## Tiempo por clase de cada paso (o cuadro) desde la última vez.
func _totals(when: String, taker: Node) -> void:
	var now := Engine.get_physics_frames() if taker.physics else Engine.get_process_frames()
	var count := maxi(now - int(taker.get_meta("from", now - 60)), 1)
	taker.set_meta("from", now)
	var keys: Array = taker.totals.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return taker.totals[a] > taker.totals[b])
	var parts: Array[String] = []
	for key: String in keys.slice(0, 14):
		parts.append("%s %.2f" % [key, taker.totals[key] / 1000.0 / count])
	print("[reparto] %s, por %s (%d): %s" % [when, "paso" if taker.physics else "cuadro", count, ", ".join(parts)])
	taker.totals.clear()


## Con `quien`: cada sistema que oye una baja, si tarda más de 1 ms.
func _time_links(sig: Signal, who: String) -> void:
	for link: Dictionary in sig.get_connections():
		var target: Callable = link["callable"]
		var script := target.get_object().get_script() as Script if target.get_object() != null else null
		var name := "%s.%s" % [script.resource_path.get_file() if script != null else "?", target.get_method()]
		sig.disconnect(target)
		var timed := func(args: Array) -> void:
			var t0 := Time.get_ticks_usec()
			target.callv(args)
			var cost := Time.get_ticks_usec() - t0
			if cost > 1000:
				_say("          %s %s: %s %.1f ms" % [who, sig.get_name(), name, cost / 1000.0])
		var count := 0
		for each: Dictionary in sig.get_object().get_signal_list():
			if each["name"] == sig.get_name():
				count = (each["args"] as Array).size()
		if count == 1:
			sig.connect(func(a: Variant) -> void: timed.call([a]))
		elif count == 2:
			sig.connect(func(a: Variant, b: Variant) -> void: timed.call([a, b]))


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
	print("\n".join(_said))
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
		for k in ([i] if _exact else range(maxi(i - 2, 0), mini(i + 2, _frames.size()))):
			near.merge(_frames[k][3])
		var at_ms := 0
		for k in i:
			at_ms += _frames[k][0]
		print("  a los %.1f s, cuadro %d: %.1f ms (cálculo %.1f, física %.1f, placa %.1f, dibujo %.1f) %s" % [at_ms / 1000000.0, i, _frames[i][0] / 1000.0, _frames[i][1], _frames[i][2], _frames[i][4], _frames[i][5], near if not near.is_empty() else ""])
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
