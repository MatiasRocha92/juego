extends SceneTree

## F0-2 (JUG-002): coste por sistema con muchos soldados en el campo de pruebas. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/benchmark_units.gd -- --units 100 [--seconds 30] [--seed N] [--no-inertia]
## Añade soldados hasta `--units` en total (la mitad por bando, en rejilla delante de cada
## línea), deja que combatan solos y mide, en cada paso físico y en cada cuadro, el tiempo
## entre marcas intercaladas en el árbol: el de cada servicio de `Services` y el de todos los
## soldados (`World`) y la presentación. Lo que falta hasta el tiempo real por paso es del motor
## (física de Jolt, evitación, esqueletos, servidores), que estas marcas no reparten. Sin
## ventana no mide el dibujado.
## JUG-019: también promedia los monitores del motor (proceso, física, navegación) y, con
## ventana, el dibujado en CPU y GPU, la preparación del cuadro, las llamadas de dibujo y los
## objetos dibujados. Diagnóstico (no son la medida de aceptación): `--no-shadows` apaga las
## sombras del sol, `--two-splits` las deja en dos cascadas, `--hide-soldiers` oculta los modelos (siguen animándose) y `--freeze-animation`
## para su presentación (`SoldierVisual` deja de procesar: ni elige ni avanza clips).
## `--upper-layer` (JUG-020) enciende la capa de torso de todos con `aim`.
## `--spikes` (JUG-019, picos): avisa de cada paso de más de SPIKE_MS con su reparto y, al final,
## compara el reparto medio del 5 % de pasos más lentos con el de la mediana.
## D195: `--camera-distance D` aleja o acerca la cámara (por defecto, la del juego); se promedia
## cuántos soldados hay en pantalla.

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const WARMUP_SECONDS: float = 5.0
const SPACING: float = 2.2
const COLUMNS: int = 10


## Marca de tiempo: guarda cuándo le tocó en el paso físico y en el cuadro.
class PerfMark extends Node:
	var physics_usec: int = 0
	var process_usec: int = 0

	func _physics_process(_delta: float) -> void:
		physics_usec = Time.get_ticks_usec()

	func _process(_delta: float) -> void:
		process_usec = Time.get_ticks_usec()


var _lab: Lab
## [nombre del tramo, marca inicial, marca final]
var _spans: Array = []
var _physics_totals: Dictionary = {}
var _process_totals: Dictionary = {}
var _physics_frames: int = 0
var _process_frames: int = 0
var _measuring: bool = false
var _tick_usec: Array[int] = []
var _last_tick_usec: int = 0
## JUG-019: suma de cada monitor del motor por cuadro medido.
var _engine_totals: Dictionary = {}
## Diagnóstico `--half-rate-animation`: reproductores que se avanzan a mano, la mitad en cada cuadro.
var _half_rate_players: Array[AnimationPlayer] = []
var _frame_index: int = 0
## Diagnóstico `--spikes`: por paso medido, [intervalo, coste físico de cada tramo, coste en cuadro
## de cada tramo] (los costes son del paso y el cuadro que caben en ese intervalo).
var _spikes: bool = false
var _tick_parts: Array = []
var _last_process_costs: PackedInt64Array = PackedInt64Array()
const SPIKE_MS: float = 30.0
## Marca al final de todos los nodos (prioridad máxima) e inicio del cuadro: separan el trabajo
## de los nodos del del motor (llamadas diferidas, navegación y evitación, Jolt, dibujado).
var _tail: PerfMark
var _physics_signal_usec: int = 0
var _process_signal_usec: int = 0
var _last_phase: PackedInt64Array = PackedInt64Array([0, 0, 0, 0])
const ENGINE_MONITORS: Dictionary = {
	"proceso (cuadro, scripts y nodos)": Performance.TIME_PROCESS,
	"física (paso, scripts y servidor)": Performance.TIME_PHYSICS_PROCESS,
	"navegación": Performance.TIME_NAVIGATION_PROCESS,
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var wanted := int(_arg(args, "--units", "30"))
	var seconds := float(_arg(args, "--seconds", "30"))
	var rng_seed := int(_arg(args, "--seed", "20261026"))
	if wanted < 12 or wanted > 200 or seconds <= 0.0:
		push_error("Benchmark: --units debe estar entre 12 y 200; --seconds debe ser positivo")
		quit(2)
		return
	# `--no-inertia`: con el movimiento de antes (D169, JUG-003).
	Locomotion.inertia_enabled = args.has("--inertia") or not args.has("--no-inertia")
	# `--no-merge`: piezas del cuerpo sin unir (D194, JUG-019), para comparar.
	SkinnedMeshMerger.enabled = not args.has("--no-merge")
	# `--one-surface`: diagnóstico del atlas de texturas (todo el cuerpo con un material).
	SkinnedMeshMerger.one_surface_diagnostic = args.has("--one-surface")
	# `--no-stride-twist`: sin girar las piernas hacia la marcha (JUG-021), para comparar.
	StrideTwist.enabled = not args.has("--no-stride-twist")
	# `--no-foot-plant`: sin pies al suelo real (JUG-022), para comparar.
	FootPlant.enabled = not args.has("--no-foot-plant")
	# `--no-aim-pose`: sin la cabeza erguida sobre la mira (JUG-023), para comparar.
	AimPose.enabled = not args.has("--no-aim-pose")
	if SkinnedMeshMerger.one_surface_diagnostic:
		print("[BENCH] diagnóstico: --one-surface")
	print("[BENCH] inercia %s, piezas del cuerpo %s" % ["encendida" if Locomotion.inertia_enabled else "apagada", "unidas" if SkinnedMeshMerger.enabled else "sin unir"])
	_lab = LAB.instantiate() as Lab
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.reseed(rng_seed)
	if not _spawn_up_to(wanted):
		quit(2)
		return
	var active_volumes := 0
	for unit: Soldier in _lab.units:
		if unit.weapon.clearance_enabled:
			active_volumes += 1
	print("[BENCH] volúmenes de fusil activos %d/%d" % [active_volumes, _lab.units.size()])
	if active_volumes != _lab.units.size():
		push_error("Benchmark integrado: hay soldados sin regla de espacio del fusil")
		quit(2)
		return
	_apply_diagnostics(args)
	var camera := _lab.tactical_camera
	camera.distance = float(_arg(args, "--camera-distance", str(TacticalCamera.DEFAULT_DISTANCE)))
	print("[BENCH] cámara a %.0f m del pivote (%.0f, %.0f), inclinación %.0f°" % [camera.distance,
		camera.position.x, camera.position.z, camera.pitch_degrees()])
	_insert_marks(args.has("--detail-presentation"))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	physics_frame.connect(_on_physics_frame)
	process_frame.connect(_on_process_frame)
	for i in roundi(WARMUP_SECONDS * 60.0):
		await physics_frame
	var alive_start := _alive()
	_measuring = true
	var started := Time.get_ticks_usec()
	for i in roundi(seconds * 60.0):
		await physics_frame
	var wall := (Time.get_ticks_usec() - started) / 1000.0
	_measuring = false
	_report(wanted, seconds, rng_seed, wall, alive_start)
	quit(0)


func _spawn_up_to(wanted: int) -> bool:
	var rejected := 0
	for faction: String in ["A", "B"]:
		var per_side := ceili(wanted / 2.0) if faction == "A" else floori(wanted / 2.0)
		var count := 0
		for unit in _lab.units:
			count += 1 if unit.faction_id == faction else 0
		var sign := -1.0 if faction == "A" else 1.0
		# La rejilla inicial puede intersectar coberturas; probar puestos posteriores.
		for i in 100:
			if count >= per_side:
				break
			var column := i % COLUMNS
			var row := i / COLUMNS
			var x := (column - (COLUMNS - 1) / 2.0) * SPACING
			var z := sign * (30.0 + row * SPACING)
			var facing := Vector3(0, 0, -sign)
			if _lab.spawn_soldier(faction, Vector3(x, 0, z), facing) != null:
				count += 1
			else:
				rejected += 1
	print("[BENCH] carga pedida %d, creada %d, puestos rechazados %d" % [wanted, _lab.units.size(), rejected])
	if _lab.units.size() != wanted:
		push_error("Benchmark incompleto: no se consiguió crear la carga pedida")
		return false
	return true


func _insert_marks(detail_presentation: bool = false) -> void:
	var services := _lab.get_node("Services")
	var children := services.get_children()
	var previous := _mark(services, 0, "inicio")
	var index := 1
	for child in children:
		var mark := _mark(services, index + 1, "tras_" + child.name)
		var start := previous
		# CasualtyCare, HelpCalls y TrafficCoordinator van con prioridad física propia, después
		# de todos los nodos de prioridad 0: sus marcas llevan la misma prioridad para medirlos.
		if child.process_physics_priority != 0:
			start = _mark(services, index, "antes_" + child.name)
			start.process_physics_priority = child.process_physics_priority
			mark.process_physics_priority = child.process_physics_priority
			index += 1
		else:
			previous = mark
		_spans.append([child.name, start, mark])
		index += 2
	var world := _lab.get_node("World")
	var world_start := _mark(world, 0, "inicio")
	var world_end := _mark(world, world.get_child_count(), "fin")
	_spans.append(["World (soldados y escenario)", world_start, world_end])
	var presentation := _lab.get_node("Presentation")
	# `--detail-presentation`: también el tramo de cada hijo de Presentation (agente de gráficos).
	if detail_presentation:
		var parts := presentation.get_children()
		var before := _mark(presentation, 0, "detalle_inicio")
		var at := 1
		for child in parts:
			var after := _mark(presentation, at + 1, "detalle_tras_" + child.name)
			_spans.append(["  Presentation/" + child.name, before, after])
			before = after
			at += 2
	var presentation_start := _mark(presentation, 0, "inicio")
	var presentation_end := _mark(presentation, presentation.get_child_count(), "fin")
	_spans.append(["Presentation (HUD, depuración)", presentation_start, presentation_end])


func _mark(parent: Node, at: int, label: String) -> PerfMark:
	var mark := PerfMark.new()
	mark.name = "PerfMark_" + label
	parent.add_child(mark)
	parent.move_child(mark, mini(at, parent.get_child_count() - 1))
	return mark


func _on_physics_frame() -> void:
	var now := Time.get_ticks_usec()
	if _spikes and _tail != null and _physics_signal_usec > 0:
		# Fases del intervalo que acaba: nodos en el paso, motor tras el paso, nodos en el cuadro, motor tras el cuadro.
		_last_phase = PackedInt64Array([_tail.physics_usec - _physics_signal_usec,
			_process_signal_usec - _tail.physics_usec, _tail.process_usec - _process_signal_usec,
			now - _tail.process_usec])
	_physics_signal_usec = now
	if _measuring:
		_physics_frames += 1
		for span in _spans:
			var cost: int = span[2].physics_usec - span[1].physics_usec
			_physics_totals[span[0]] = _physics_totals.get(span[0], 0) + maxi(cost, 0)
		if _last_tick_usec > 0:
			_tick_usec.append(now - _last_tick_usec)
			if _spikes:
				_record_tick(now - _last_tick_usec)
	_last_tick_usec = now


func _record_tick(interval: int) -> void:
	var physics := PackedInt64Array()
	for span in _spans:
		physics.append(maxi(span[2].physics_usec - span[1].physics_usec, 0))
	_tick_parts.append([interval, physics, _last_process_costs.duplicate(), _last_phase])
	if interval / 1000.0 >= SPIKE_MS:
		var parts: Array[String] = []
		for i in _spans.size():
			var cost: float = (physics[i] + (_last_process_costs[i] if i < _last_process_costs.size() else 0)) / 1000.0
			if cost >= 1.0:
				parts.append("%s %.1f" % [_spans[i][0].strip_edges().get_slice(" ", 0), cost])
		print("[SPIKE] paso %d: %.1f ms (%s; fases %.1f/%.1f/%.1f/%.1f)" % [_physics_frames, interval / 1000.0, ", ".join(parts),
			_last_phase[0] / 1000.0, _last_phase[1] / 1000.0, _last_phase[2] / 1000.0, _last_phase[3] / 1000.0])


func _on_process_frame() -> void:
	_process_signal_usec = Time.get_ticks_usec()
	_frame_index += 1
	for i in _half_rate_players.size():
		var player := _half_rate_players[i]
		if is_instance_valid(player) and (i + _frame_index) % 2 == 0:
			player.advance(2.0 / 60.0)
	if not _measuring:
		return
	_process_frames += 1
	for label: String in ENGINE_MONITORS:
		_add_engine(label, Performance.get_monitor(ENGINE_MONITORS[label]) * 1000.0)
	var viewport := root.get_viewport_rid()
	_add_engine("dibujado CPU", RenderingServer.viewport_get_measured_render_time_cpu(viewport))
	_add_engine("dibujado GPU", RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	_add_engine("preparación del cuadro CPU", RenderingServer.get_frame_setup_time_cpu())
	_add_engine("llamadas de dibujo", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_add_engine("objetos dibujados", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	_add_engine("soldados en pantalla", _on_screen())
	_add_engine("soldados con las piernas giradas", _twisted())
	_add_engine("soldados con los pies al suelo (IK)", _planted())
	_add_engine("soldados con la cabeza sobre la mira", _aiming())
	_last_process_costs.resize(_spans.size())
	for i in _spans.size():
		var span: Array = _spans[i]
		var cost: int = maxi(span[2].process_usec - span[1].process_usec, 0)
		_process_totals[span[0]] = _process_totals.get(span[0], 0) + cost
		_last_process_costs[i] = cost


func _apply_diagnostics(args: PackedStringArray) -> void:
	if args.has("--no-shadows"):
		for light: Light3D in _lab.find_children("*", "DirectionalLight3D", true, false):
			light.shadow_enabled = false
	# Diagnósticos de dibujado (JUG-019, agente de gráficos): sin 3D en la ventana, sin lienzo.
	if args.has("--no-3d"):
		root.disable_3d = true
	if args.has("--no-canvas"):
		for layer: CanvasLayer in _lab.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
	# `--hide-control NOMBRE`: oculta un solo control del HUD (Panel, SquadPanel, Minimap…).
	if args.has("--hide-control"):
		var hidden := _lab.find_child(_arg(args, "--hide-control", ""), true, false) as CanvasItem
		if hidden != null:
			hidden.visible = false
			print("[BENCH] diagnóstico: oculto %s" % hidden.get_path())
	if args.has("--two-splits"):
		for light: DirectionalLight3D in _lab.find_children("*", "DirectionalLight3D", true, false):
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for unit: Soldier in _lab.units:
		var visual := unit.visual()
		if visual == null:
			continue
		if args.has("--hide-soldiers"):
			visual.visible = false
		if args.has("--half-rate-animation"):
			for player: AnimationPlayer in visual.find_children("*", "AnimationPlayer", true, false):
				player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				_half_rate_players.append(player)
		# JUG-020: `--upper-layer` enciende la capa de torso de todos (coste del peor caso de F2-3).
		if args.has("--upper-layer") and visual.upper_layer() != null:
			visual.upper_layer().show_upper(&"aim", 0.0, 0.0)
		if args.has("--freeze-animation"):
			# `SoldierVisual` avanza su AnimationPlayer a mano (D194): apagar el reproductor no lo
			# paraba. Diagnóstico solo: sin su `_process` tampoco elige clip ni mueve el cargador.
			visual.set_process(false)
	_spikes = args.has("--spikes")
	if _spikes:
		_tail = PerfMark.new()
		_tail.name = "PerfMark_tail"
		_tail.process_physics_priority = 1 << 30
		_tail.process_priority = 1 << 30
		root.add_child(_tail)
	var flags := Array(args).filter(func(a: String) -> bool: return a in ["--no-shadows", "--no-3d", "--no-canvas", "--two-splits", "--hide-soldiers", "--freeze-animation", "--half-rate-animation", "--spikes", "--upper-layer"])
	if not flags.is_empty():
		print("[BENCH] diagnóstico: %s" % ", ".join(flags))


func _on_screen() -> int:
	var camera := _lab.tactical_camera.camera
	var count := 0
	for unit: Soldier in _lab.units:
		if is_instance_valid(unit) and camera.is_position_in_frustum(unit.get_center()):
			count += 1
	return count


## JUG-021: soldados con StrideTwist activo en este cuadro.
func _twisted() -> int:
	var count := 0
	for unit: Soldier in _lab.units:
		var visual := unit.visual() if is_instance_valid(unit) else null
		if visual != null and visual.stride_twist() != null and visual.stride_twist().active:
			count += 1
	return count


## JUG-023: soldados con AimPose activo en este cuadro.
func _aiming() -> int:
	var count := 0
	for unit: Soldier in _lab.units:
		var visual := unit.visual() if is_instance_valid(unit) else null
		if visual != null and visual.aim_pose() != null and visual.aim_pose().active:
			count += 1
	return count


## JUG-022: soldados con FootPlant activo en este cuadro.
func _planted() -> int:
	var count := 0
	for unit: Soldier in _lab.units:
		var visual := unit.visual() if is_instance_valid(unit) else null
		if visual != null and visual.foot_plant() != null and visual.foot_plant().active:
			count += 1
	return count


func _add_engine(label: String, value: float) -> void:
	_engine_totals[label] = _engine_totals.get(label, 0.0) + value


func _alive() -> int:
	var count := 0
	for unit in _lab.units:
		if not unit.is_dead():
			count += 1
	return count


func _report(wanted: int, seconds: float, rng_seed: int, wall_ms: float, alive_start: int) -> void:
	print("[BENCH] soldados %d (vivos al medir %d, al terminar %d), %.0f s simulados, semilla %d" % [
		_lab.units.size(), alive_start, _alive(), seconds, rng_seed])
	print("[BENCH] tiempo real %.0f ms: %.2f ms por paso físico (presupuesto 16,67)" % [
		wall_ms, wall_ms / maxf(seconds * 60.0, 1.0)])
	var sorted := _tick_usec.duplicate()
	sorted.sort()
	if not sorted.is_empty():
		print("[BENCH] paso a paso: mediana %.2f ms, p95 %.2f ms, máx %.2f ms" % [
			sorted[sorted.size() / 2] / 1000.0, sorted[int(sorted.size() * 0.95)] / 1000.0, sorted[-1] / 1000.0])
	var rows: Array = []
	for span in _spans:
		var name: String = span[0]
		rows.append([name, _physics_totals.get(name, 0) / maxf(_physics_frames, 1.0) / 1000.0,
			_process_totals.get(name, 0) / maxf(_process_frames, 1.0) / 1000.0])
	rows.sort_custom(func(a, b): return a[1] + a[2] > b[1] + b[2])
	for row in rows:
		if row[1] + row[2] >= 0.01:
			print("[BENCH]   %-32s física %6.2f ms/paso · cuadro %6.2f ms" % row)
	for label: String in _engine_totals:
		var average: float = _engine_totals[label] / maxf(_process_frames, 1.0)
		var unit := "" if label.begins_with("llamadas") or label.begins_with("objetos") or label.begins_with("soldados") else " ms"
		print("[BENCH]   motor: %-36s %8.2f%s por cuadro" % [label, average, unit])
	if _spikes:
		_report_spikes()


## `--spikes`: reparto medio de los pasos del 5 % más lento frente a los de alrededor de la mediana.
func _report_spikes() -> void:
	if _tick_parts.size() < 40:
		return
	var order := range(_tick_parts.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _tick_parts[a][0] < _tick_parts[b][0])
	var slow: Array = order.slice(int(order.size() * 0.95))
	var middle: Array = order.slice(int(order.size() * 0.45), int(order.size() * 0.55))
	print("[SPIKE] reparto medio (ms): 5 %% más lento (%d pasos) frente a la mediana (%d)" % [slow.size(), middle.size()])
	var slow_rows := _average_parts(slow)
	var middle_rows := _average_parts(middle)
	for i in slow_rows.size():
		if slow_rows[i][1] < 0.005 and middle_rows[i][1] < 0.005:
			continue
		print("[SPIKE]   %-34s %7.2f  %7.2f" % [slow_rows[i][0], slow_rows[i][1], middle_rows[i][1]])
	var spikes := 0
	for parts: Array in _tick_parts:
		spikes += 1 if parts[0] / 1000.0 >= SPIKE_MS else 0
	print("[SPIKE] pasos de %.0f ms o más: %d de %d" % [SPIKE_MS, spikes, _tick_parts.size()])


func _average_parts(ticks: Array) -> Array:
	var rows: Array = [["intervalo total", 0.0]]
	for span in _spans:
		rows.append([span[0] + " (paso)", 0.0])
		rows.append([span[0] + " (cuadro)", 0.0])
	rows.append(["resto (motor, dibujado)", 0.0])
	for label in ["fase: nodos en el paso", "fase: motor tras el paso", "fase: nodos en el cuadro", "fase: motor tras el cuadro"]:
		rows.append([label, 0.0])
	for index: int in ticks:
		var parts: Array = _tick_parts[index]
		var accounted := 0
		rows[0][1] += parts[0]
		for i in _spans.size():
			var process_cost: int = parts[2][i] if i < parts[2].size() else 0
			rows[1 + i * 2][1] += parts[1][i]
			rows[2 + i * 2][1] += process_cost
			accounted += parts[1][i] + process_cost
		rows[-5][1] += parts[0] - accounted
		for k in 4:
			rows[-4 + k][1] += parts[3][k]
	for row in rows:
		row[1] = row[1] / maxf(ticks.size(), 1.0) / 1000.0
	return rows


func _arg(args: PackedStringArray, name: String, fallback: String) -> String:
	var index := args.find(name)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else fallback
