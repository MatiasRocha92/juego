extends SceneTree

## JUG-187: rendimiento de la partida (MapLab) en escenarios fijos. El usuario (01/12/2026): «coloco un objeto y
## cae como loco el rendimiento… hay explosiones en las trincheras y cae el rendimiento».
## Uso (con ventana, para contar el dibujado):
##   Godot --path . --script res://tools/profile_play_perf.gd -- --scenario blast|combat|objects|road
##        [--size 128|256|512] [--house] [--seed N] [--attribute] [--seconds S] [--tag nombre]
## - blast: red de trincheras con uniones (T y cruz); morteros de 82 mm y obuses de 152 mm sobre tramos, uniones,
##   junto a la casa (`--house`) y lejos; 3 s de medida tras cada uno.
## - combat: dos escuadrones por bando a 60 m, con cobertura entre medio; `--seconds` (60) de combate solo.
## - objects: mapa de 256 m con 300 objetos y 20 casas: carga, 10 s quieto, paneo y 6 morteros entre las casas.
## Mide cada cuadro (de _process a _process): media, cuadros/s, peor, percentil 99, cuadros de más de 20 y 33 ms;
## y en el peor cuadro, el reparto de los monitores (proceso, física, navegación, dibujado CPU/GPU).
## `--attribute`: además reparte el tiempo de los scripts por clase. Para eso toma el _physics_process y el
## _process de cada nodo con script y los llama él, en el mismo orden (prioridad y árbol). Cambia un poco el
## orden respecto de los procesos internos del motor: solo para repartir, no para la medida limpia.
## Semilla fija (`--seed`, por defecto 20261201): el reparto de las explosiones y de los soldados es el mismo.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MORTAR: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const HOWITZER: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
## Clases que se encienden o apagan el proceso solas: no se toman (cuentan como «sin repartir»).
const SELF_TOGGLING: Array[String] = ["MapTerrain", "RoadNetwork", "DevastationVisual", "SoldierVisual"]

var _args: Dictionary = {}
var _frames: PackedFloat32Array = PackedFloat32Array()
var _frame_parts: Array = []
var _last_usec: int = 0
var _recording: bool = false
var _lab: MapLab
var _vp_rid: RID
var _phys_taker: Taker = null
var _proc_taker: Taker = null
var _sf_chunks: int = 0
var _sf_usec: int = 0


## Toma los _physics_process (o _process) de los nodos con script y los llama en orden, midiendo por clase.
class Taker extends Node:
	var physics: bool = true
	var entries: Array = []
	var pending: Array = []
	var dirty: bool = false
	var totals: Dictionary = {}
	var frame_costs: Dictionary = {}
	var frame_total_usec: int = 0

	func watch(root: Node) -> void:
		_scan(root)
		root.get_tree().node_added.connect(func(node: Node) -> void: pending.append(node))

	func _scan(node: Node) -> void:
		_consider(node)
		for child in node.get_children():
			_scan(child)

	func _consider(candidate: Variant) -> void:
		if not is_instance_valid(candidate):
			return
		var node := candidate as Node
		if node == self or node is Taker or not node.is_inside_tree():
			return
		var script := node.get_script() as Script
		if script == null:
			return
		var method := "_physics_process" if physics else "_process"
		var found := false
		for entry: Dictionary in script.get_script_method_list():
			if entry["name"] == method:
				found = true
				break
		if not found:
			return
		var key := String(script.get_global_name())
		if key.is_empty():
			key = script.resource_path.get_file().get_basename()
		if SELF_TOGGLING.has(key):
			return
		if physics and not node.is_physics_processing():
			return
		if not physics and not node.is_processing():
			return
		if physics:
			node.set_physics_process(false)
		else:
			node.set_process(false)
		entries.append([node, key])
		dirty = true

	func _tick(delta: float) -> void:
		for i in pending.size():
			_consider(pending[i])
		pending.clear()
		if dirty:
			entries = entries.filter(func(e: Array) -> bool: return is_instance_valid(e[0]))
			entries.sort_custom(func(a: Array, b: Array) -> bool:
				var pa: int = (a[0] as Node).process_physics_priority if physics else (a[0] as Node).process_priority
				var pb: int = (b[0] as Node).process_physics_priority if physics else (b[0] as Node).process_priority
				if pa != pb:
					return pa < pb
				return (b[0] as Node).is_greater_than(a[0]))
			dirty = false
		frame_costs.clear()
		var t_all := Time.get_ticks_usec()
		for e: Array in entries:
			if not is_instance_valid(e[0]):
				continue
			var node := e[0] as Node
			if not node.is_inside_tree() or not node.can_process():
				continue
			var t0 := Time.get_ticks_usec()
			if physics:
				node._physics_process(delta)
			else:
				node._process(delta)
			var cost := Time.get_ticks_usec() - t0
			frame_costs[e[1]] = int(frame_costs.get(e[1], 0)) + cost
		frame_total_usec = Time.get_ticks_usec() - t_all
		for key: String in frame_costs:
			totals[key] = int(totals.get(key, 0)) + int(frame_costs[key])
		dirty = dirty or entries.any(func(e: Array) -> bool: return not is_instance_valid(e[0]))

	func _physics_process(delta: float) -> void:
		if physics:
			_tick(delta)

	func _process(delta: float) -> void:
		if not physics:
			_tick(delta)


## Marca del final de los cuadros: cuenta el cuadro y su reparto.
class FrameClock extends Node:
	var owner_tree: Object

	func _process(_delta: float) -> void:
		owner_tree.call("_on_frame")


func _initialize() -> void:
	_parse_args()
	_run.call_deferred()


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	_args = {"scenario": "blast", "size": 128, "house": false, "seed": 20261201, "attribute": false, "seconds": 60.0, "tag": "", "houses": 20, "props": 300}
	var i := 0
	while i < args.size():
		match args[i]:
			"--scenario": _args["scenario"] = args[i + 1]; i += 1
			"--size": _args["size"] = int(args[i + 1]); i += 1
			"--seed": _args["seed"] = int(args[i + 1]); i += 1
			"--seconds": _args["seconds"] = float(args[i + 1]); i += 1
			"--tag": _args["tag"] = args[i + 1]; i += 1
			"--houses": _args["houses"] = int(args[i + 1]); i += 1
			"--props": _args["props"] = int(args[i + 1]); i += 1
			"--house": _args["house"] = true
			"--attribute": _args["attribute"] = true
		i += 1


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	seed(int(_args["seed"]))
	var scenario: String = _args["scenario"]
	var map: MapData
	match scenario:
		"combat": map = _combat_map()
		"objects": map = _objects_map()
		"road": map = _road_map(int(_args["size"]))
		_: map = _blast_map(int(_args["size"]), bool(_args["house"]))
	print("[PERF] escenario %s, mapa %d m, casa %s, semilla %d, objetos %d" % [scenario, map.size_m, _args["house"], _args["seed"], map.objects.size()])
	MapLab.pending_map = map
	var t_load := Time.get_ticks_usec()
	var clock := FrameClock.new()
	clock.owner_tree = self
	clock.process_priority = 1000000
	root.add_child(clock)
	_recording = true
	_last_usec = Time.get_ticks_usec()
	change_scene_to_packed(PLAY_SCENE)
	for i in 3000:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	_lab = current_scene as MapLab
	var budget_at := OS.get_cmdline_user_args().find("--solid-budget")
	if budget_at >= 0:
		_lab.solids.frame_budget_usec = int(OS.get_cmdline_user_args()[budget_at + 1])
	if OS.get_cmdline_user_args().has("--signals"):
		_wrap_signals(_lab.damage, [&"damage_applied"])
		_wrap_health(_lab)
	var load_ms := (Time.get_ticks_usec() - t_load) / 1000.0
	_report("carga (hasta lista)", load_ms)
	_vp_rid = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp_rid, true)
	if bool(_args["attribute"]):
		_phys_taker = Taker.new()
		_phys_taker.physics = true
		_phys_taker.process_physics_priority = -1000000
		root.add_child(_phys_taker)
		_phys_taker.watch(root)
		_proc_taker = Taker.new()
		_proc_taker.physics = false
		_proc_taker.process_priority = -1000000
		root.add_child(_proc_taker)
		_proc_taker.watch(root)
	# Se espera a que la navegación y lo inicial se asienten.
	await _wait_seconds(4.0)
	_reset()
	await _wait_seconds(5.0)
	_report("quieto 5 s", 0.0)
	match scenario:
		"combat": await _run_combat()
		"objects": await _run_objects()
		"road": await _run_road()
		_: await _run_blast()
	if _phys_taker != null:
		_print_totals("física (scripts por clase, total ms)", _phys_taker.totals)
		_print_totals("proceso (scripts por clase, total ms)", _proc_taker.totals)
	quit()


func _wait_seconds(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _reset() -> void:
	_frames.clear()
	_frame_parts.clear()
	if _phys_taker != null:
		_phys_taker.totals.clear()
		_proc_taker.totals.clear()


## Lo llama FrameClock al final de cada cuadro.
## Tiempo de detonate llamado por la herramienta desde el último cuadro (ms).
var _detonate_ms: float = 0.0


func _on_frame() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_usec) / 1000.0
	_last_usec = now
	if not _recording:
		return
	_frames.append(ms)
	var parts := {
		"proc": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"phys": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"nav": Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0,
	}
	if _vp_rid.is_valid():
		parts["render_cpu"] = RenderingServer.viewport_get_measured_render_time_cpu(_vp_rid) + RenderingServer.get_frame_setup_time_cpu()
		parts["render_gpu"] = RenderingServer.viewport_get_measured_render_time_gpu(_vp_rid)
	if _phys_taker != null:
		parts["scripts_phys"] = _phys_taker.frame_total_usec / 1000.0
		parts["scripts_proc"] = _proc_taker.frame_total_usec / 1000.0
		parts["top"] = _top(_phys_taker.frame_costs, _proc_taker.frame_costs)
	parts["det"] = _detonate_ms
	_detonate_ms = 0.0
	_frame_parts.append(parts)


func _top(phys: Dictionary, proc: Dictionary) -> String:
	var merged := {}
	for key: String in phys:
		merged["F:" + key] = phys[key]
	for key: String in proc:
		merged["P:" + key] = proc[key]
	var keys := merged.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(merged[a]) > int(merged[b]))
	var out: PackedStringArray = []
	for k in mini(keys.size(), 5):
		out.append("%s %.1f" % [keys[k], int(merged[keys[k]]) / 1000.0])
	return ", ".join(out)


## Imprime las cifras de los cuadros grabados desde el último _reset y vuelve a empezar.
## Con --signals: coste (ms) de cada receptor de las señales de daño y salud, y la peor llamada.
var _sig_costs: Dictionary = {}


func _wrap_health(node: Node) -> void:
	if node is HealthComponent:
		_wrap_signals(node, [&"health_changed", &"state_changed", &"incapacitated", &"died", &"wounds_changed",
			&"amputated", &"hit_taken"])
	for child in node.get_children():
		_wrap_health(child)


## Cambia cada conexión por una que mide la llamada original (mismo orden y mismas banderas).
func _wrap_signals(obj: Object, names: Array) -> void:
	for signal_name: StringName in names:
		var connections := obj.get_signal_connection_list(signal_name)
		for c: Dictionary in connections:
			obj.disconnect(signal_name, c["callable"])
		for c: Dictionary in connections:
			var original: Callable = c["callable"]
			var target := original.get_object()
			var label := "%s→%s.%s" % [signal_name, (target.get_script() as Script).get_global_name() if target != null and target.get_script() != null else str(target), original.get_method()]
			var timed := func(a: Variant = null, b: Variant = null) -> void:
				var args: Array = []
				if a != null:
					args.append(a)
				if b != null:
					args.append(b)
				var t0 := Time.get_ticks_usec()
				original.callv(args)
				var spent := Time.get_ticks_usec() - t0
				var e: Array = _sig_costs.get(label, [0, 0, 0])
				e[0] += 1
				e[1] += spent
				e[2] = maxi(e[2], spent)
				_sig_costs[label] = e
			obj.connect(signal_name, timed, c["flags"])


func _print_signals() -> void:
	if _sig_costs.is_empty():
		return
	var keys := _sig_costs.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(_sig_costs[a][2]) > int(_sig_costs[b][2]))
	var out: PackedStringArray = []
	for k in mini(12, keys.size()):
		var e: Array = _sig_costs[keys[k]]
		out.append("%s x%d total %.1f peor %.1f" % [keys[k], e[0], e[1] / 1000.0, e[2] / 1000.0])
	print("        señales (peor llamada): %s" % "; ".join(out))
	_sig_costs = {}


func _report(label: String, extra_ms: float) -> void:
	var n := _frames.size()
	if n == 0:
		print("[PERF] %s: sin cuadros" % label)
		return
	var sorted := _frames.duplicate()
	sorted.sort()
	var total := 0.0
	var over20 := 0
	var over33 := 0
	var worst_index := 0
	for i in n:
		total += _frames[i]
		over20 += 1 if _frames[i] > 20.0 else 0
		over33 += 1 if _frames[i] > 33.3 else 0
		if _frames[i] > _frames[worst_index]:
			worst_index = i
	var p99: float = sorted[mini(n - 1, int(floor(n * 0.99)))]
	var mean := total / n
	var line := "[PERF] %s: %d cuadros, media %.2f ms (%.0f c/s), peor %.1f ms, p99 %.1f ms, >20 ms %d, >33 ms %d" % [
		label, n, mean, 1000.0 / mean, _frames[worst_index], p99, over20, over33]
	if extra_ms > 0.0:
		line += ", %.0f ms" % extra_ms
	print(line)
	if _lab != null and _lab.solids != null:
		var sf := _lab.solids
		print("        trozos de SolidField: %d armados, %.1f ms; trocitos de tierra %.1f ms (%d barridos, %.1f ms)" % [
			sf.chunks_built - _sf_chunks, (sf.build_usec - _sf_usec) / 1000.0, EjectaStreaks.total_usec / 1000.0,
			EjectaStreaks.sweeps, EjectaStreaks.sweep_usec / 1000.0])
		_sf_chunks = sf.chunks_built
		print("        aplazados por el presupuesto: %d" % EjectaStreaks.deferred)
		EjectaStreaks.deferred = 0
		_sf_usec = sf.build_usec
		EjectaStreaks.total_usec = 0
		EjectaStreaks.visits = 0
		EjectaStreaks.sweeps = 0
		EjectaStreaks.sweep_usec = 0
		EjectaStreaks.uploads = 0
	_print_signals()
	var parts: Dictionary = _frame_parts[worst_index]
	print("        peor cuadro: %s" % _parts_text(parts))
	# Los 3 peores, con su reparto.
	var order := range(n)
	order.sort_custom(func(a: int, b: int) -> bool: return _frames[a] > _frames[b])
	for k in mini(3, n):
		var idx: int = order[k]
		var at_ms := 0.0
		for j in idx:
			at_ms += _frames[j]
		print("        #%d %.1f ms (a los %.1f s): %s" % [k + 1, _frames[idx], at_ms / 1000.0, _parts_text(_frame_parts[idx])])
	_reset()


func _parts_text(parts: Dictionary) -> String:
	var text := "proceso %.1f, física %.1f, navegación %.1f" % [parts["proc"], parts["phys"], parts["nav"]]
	if float(parts.get("det", 0.0)) > 0.0:
		text += ", detonar %.1f" % parts["det"]
	if parts.has("render_cpu"):
		text += ", dibujado CPU %.1f GPU %.1f" % [parts["render_cpu"], parts["render_gpu"]]
	if parts.has("scripts_phys"):
		text += ", scripts física %.1f proceso %.1f [%s]" % [parts["scripts_phys"], parts["scripts_proc"], parts["top"]]
	return text


func _print_totals(label: String, totals: Dictionary) -> void:
	var keys := totals.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(totals[a]) > int(totals[b]))
	var out: PackedStringArray = []
	for k in mini(keys.size(), 14):
		out.append("%s %.0f" % [keys[k], int(totals[keys[k]]) / 1000.0])
	print("[PERF] %s: %s" % [label, ", ".join(out)])


# --- Escenarios ---------------------------------------------------------------------------------------------------

## Red de trincheras (la de profile_trench_blast: tramo largo, T y cruz) cerca del centro; casa opcional al lado.
func _blast_map(size: int, house: bool) -> MapData:
	var map := MapData.create(size, "perfil_jug187_%d" % size)
	map.add_spawn("A", Vector3(-20, 0, 24), 180.0, 4)
	var lines: Array = [
		[Vector2(-14, -5), Vector2(-5, -8), Vector2(4, -5)],
		[Vector2(4, -5), Vector2(13, -8)],
		[Vector2(-2, 3), Vector2(0, -1), Vector2(-0.5, -6.3)],
		[Vector2(9, -14), Vector2(9.5, 1)],
		[Vector2(-30, 14), Vector2(-10, 18), Vector2(10, 12), Vector2(30, 17)],
	]
	for line: Array in lines:
		var points := PackedVector2Array()
		for point: Vector2 in line:
			points.append(point)
		map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], points)
	if house:
		var item := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(20, 0, -6), 0.0, {"seed": 11})
		item.y = MapObjectBuilder.auto_base_height(map, item)
	return map


const BLAST_TARGETS: Array = [
	["tramo", Vector3(-10, 0, -6.6)],
	["unión T", Vector3(4, 0, -5)],
	["cruz", Vector3(9.3, 0, -6.5)],
	["junto a la casa", Vector3(14.5, 0, -7)],
	["tramo largo", Vector3(0, 0, 15)],
	["lejos (control)", Vector3(-40, 0, -40)],
]


func _run_blast() -> void:
	var shells: Array = [] if OS.get_cmdline_user_args().has("--salvo-only") else [MORTAR, HOWITZER]
	for shell: ExplosiveDefinition in shells:
		for target: Array in BLAST_TARGETS:
			var point: Vector3 = target[1]
			_lab.tactical_camera.center_on(point)
			await _wait_seconds(0.3)
			_reset()
			var t0 := Time.get_ticks_usec()
			_lab.explosions.detonate(shell, _lab.map.on_ground(point))
			var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
			await _wait_seconds(3.0)
			_report("%s en %s (detonate %.1f ms, efecto %.1f ms)" % [shell.resource_path.get_file().get_basename(), target[0], call_ms,
				_lab.explosions.last_effect_usec / 1000.0], 0.0)
	# Salva: 6 obuses en 1,5 s sobre las uniones.
	_lab.tactical_camera.center_on(Vector3(2, 0, -5))
	await _wait_seconds(0.5)
	_reset()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_args["seed"]) + 2
	for k in 6:
		var p: Vector3 = BLAST_TARGETS[k % 4][1] + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2))
		var td := Time.get_ticks_usec()
		_lab.explosions.detonate(HOWITZER, _lab.map.on_ground(p))
		_detonate_ms += (Time.get_ticks_usec() - td) / 1000.0
		await _wait_seconds(0.25)
	await _wait_seconds(8.0)
	_report("salva de 6 obuses + 8 s (horneado incluido)", 0.0)


## JUG-191: el usuario (01/12/2026): «cuando una explosión impacta en un camino baja el rendimiento». Asfalto largo,
## camino de tierra que lo cruza y una ruta con banquina; disparos sobre cada uno, sobre el cruce y lejos (control).
func _road_map(size: int) -> MapData:
	var map := MapData.create(size, "perfil_jug191_%d" % size)
	map.add_spawn("A", Vector3(-20, 0, 40), 180.0, 4)
	var half := size * 0.5 - 4.0
	map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-half, -4), Vector2(-20, 0), Vector2(20, -3), Vector2(half, 2)]))
	map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(2, -half), Vector2(0, 0), Vector2(-3, half)]))
	map.add_road(MapData.Road.KIND_DIRT, 3.0, PackedVector2Array([Vector2(-half, 30), Vector2(-10, 25), Vector2(half, 32)]))
	return map


const ROAD_TARGETS: Array = [
	["asfalto", Vector3(-30, 0, -1.5)],
	["tierra", Vector3(1, 0, -30)],
	["cruce", Vector3(0.5, 0, -1)],
	["tierra 2", Vector3(20, 0, 28.5)],
	["asfalto otra vez", Vector3(-31, 0, -1.5)],
	["lejos (control)", Vector3(-40, 0, -40)],
]


func _run_road() -> void:
	for shell: ExplosiveDefinition in [MORTAR, HOWITZER]:
		for target: Array in ROAD_TARGETS:
			var point: Vector3 = target[1]
			_lab.tactical_camera.center_on(point)
			await _wait_seconds(0.4)
			_reset()
			var t0 := Time.get_ticks_usec()
			_lab.explosions.detonate(shell, _lab.map.on_ground(point))
			var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
			await _wait_seconds(3.0)
			_report("%s en %s (detonate %.1f ms, efecto %.1f ms)" % [shell.resource_path.get_file().get_basename(), target[0], call_ms,
				_lab.explosions.last_effect_usec / 1000.0], 0.0)


## Dos escuadrones por bando a 60 m, con sacos, muros y árboles entre medio.
func _combat_map() -> MapData:
	var map := MapData.create(128, "perfil_jug187_combate")
	map.add_spawn("A", Vector3(-10, 0, 30), 180.0, 4)
	map.add_spawn("A", Vector3(10, 0, 30), 180.0, 4)
	map.add_spawn("B", Vector3(-10, 0, -30), 0.0, 4)
	map.add_spawn("B", Vector3(10, 0, -30), 0.0, 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_args["seed"])
	for k in 14:
		var id: String = ["sandbags", "low_wall", "crate", "tree", "concrete_block"][k % 5]
		map.add_object(id, Vector3(rng.randf_range(-25, 25), 0, rng.randf_range(-22, 22)), rng.randf_range(0, 180))
	return map


func _run_combat() -> void:
	_lab.tactical_camera.center_on(Vector3.ZERO)
	_reset()
	await _wait_seconds(float(_args["seconds"]))
	var down := 0
	for soldier in _lab.units:
		if is_instance_valid(soldier) and not soldier.is_capable():
			down += 1
	_report("combate %.0f s (%d de %d fuera de combate)" % [float(_args["seconds"]), down, _lab.units.size()], 0.0)


## 256 m con 300 objetos variados y 20 casas (semilla fija).
func _objects_map() -> MapData:
	var map := MapData.create(256, "perfil_jug187_objetos")
	map.add_spawn("A", Vector3(-20, 0, 100), 180.0, 4)
	map.add_spawn("B", Vector3(20, 0, -100), 0.0, 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_args["seed"])
	var houses: Array[Vector3] = []
	for row in 4:
		for col in 5:
			if houses.size() >= int(_args["houses"]):
				break
			var p := Vector3(-80 + col * 40 + rng.randf_range(-4, 4), 0, -60 + row * 36 + rng.randf_range(-4, 4))
			houses.append(p)
			var item := map.add_object(MapObjectCatalog.HOUSE_ID, p, rng.randf_range(0, 90), {"seed": 1 + row * 5 + col})
			item.y = MapObjectBuilder.auto_base_height(map, item)
	var kinds: Array[String] = ["sandbags", "sandbags_short", "low_wall", "concrete_wall", "concrete_block", "crate", "tree",
		"fence_boards", "fence_sheet", "fence_brick", "well", "wire_concertina", "dragon_tooth", "czech_hedgehog", "tree", "tree"]
	var placed := 0
	while placed < int(_args["props"]):
		var p := Vector3(rng.randf_range(-115, 115), 0, rng.randf_range(-115, 115))
		var clear := true
		for h in houses:
			if Vector2(p.x - h.x, p.z - h.z).length() < 11.0:
				clear = false
				break
		if not clear:
			continue
		map.add_object(kinds[placed % kinds.size()], p, rng.randf_range(0, 180))
		placed += 1
	return map


func _run_objects() -> void:
	_lab.tactical_camera.center_on(Vector3(0, 0, -6))
	_reset()
	await _wait_seconds(10.0)
	_report("quieto 10 s mirando las casas", 0.0)
	for k in 120:
		_lab.tactical_camera.pan(Vector2(1, 0.3).normalized(), 1.0 / 60.0)
		await process_frame
	_report("paneo", 0.0)
	_lab.tactical_camera.center_on(Vector3(0, 0, -6))
	await _wait_seconds(0.5)
	_reset()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_args["seed"]) + 1
	for k in 6:
		var p := Vector3(-60 + k * 24 + rng.randf_range(-3, 3), 0, -40 + rng.randf_range(-3, 3))
		_lab.explosions.detonate(MORTAR if k % 2 == 0 else HOWITZER, _lab.map.on_ground(p))
		await _wait_seconds(1.0)
	await _wait_seconds(8.0)
	_report("6 explosiones entre las casas + 8 s (horneado incluido)", 0.0)
