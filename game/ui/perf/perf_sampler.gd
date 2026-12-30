class_name PerfSampler
extends Node

## JUG-327: mide cada cuadro por partes, en milisegundos. Solo lee. Las partes de la CPU salen de los bordes del cuadro:
## la señal del árbol, antes de los nodos, y un nodo con la última prioridad, después de todos.

const HISTORY: int = 240
const HITCH_MS: float = 50.0
## Cada cuántos cuadros se lee lo que tardó el humo en la placa (las marcas hay que recorrerlas).
const SMOKE_EVERY: int = 6

## Partes de la CPU, en el orden en que se muestran.
enum Part { SCRIPTS, PHYSICS, ENGINE, DRAW }

## Los últimos cuadros (ms), del más viejo al más nuevo.
var history := PackedFloat32Array()
## Escena que se mira (partida, laboratorio o creador); sin asignar, la escena actual.
var subject: Node

var _part_usec: Array[int] = [0, 0, 0, 0]
var _frames: int = 0
var _ticks: int = 0
var _gpu_ms: float = 0.0
var _smoke_ms: float = 0.0
var _smoke_reads: int = 0
var _smoke_real: float = 0.0
var _smoke_simulated: float = 0.0
var _smoke_seen: Dictionary[SmokeFluid, float] = {}
var _paused: bool = false
var _started_usec: int = 0
var _last_usec: int = 0
var _mark_usec: int = 0
var _physics_end_usec: int = 0
var _hitches: Array[int] = []
var _measured_before: bool = false


func _init() -> void:
	name = "Sampler"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1 << 30
	process_physics_priority = 1 << 30


func _enter_tree() -> void:
	get_tree().physics_frame.connect(_on_physics_frame)
	get_tree().process_frame.connect(_on_process_frame)
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	_measured_before = SmokeFluid.profile_gpu
	SmokeFluid.profile_gpu = true


func _exit_tree() -> void:
	get_tree().physics_frame.disconnect(_on_physics_frame)
	get_tree().process_frame.disconnect(_on_process_frame)
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), false)
	SmokeFluid.profile_gpu = _measured_before


## La escena de juego que se está viendo (null si no hay).
func scene() -> Node:
	return subject if is_instance_valid(subject) else get_tree().current_scene


func _on_physics_frame() -> void:
	var now := Time.get_ticks_usec()
	_close_engine(now)
	_mark_usec = now


func _physics_process(_delta: float) -> void:
	_physics_end_usec = Time.get_ticks_usec()
	_part_usec[Part.PHYSICS] += _physics_end_usec - _mark_usec
	_ticks += 1


## De un paso al siguiente (o al cuadro) trabaja el motor: choques y cuerpos (Jolt), rutas y llamadas aplazadas.
func _close_engine(now: int) -> void:
	if _physics_end_usec > 0:
		_part_usec[Part.ENGINE] += now - _physics_end_usec
	_physics_end_usec = 0


func _on_process_frame() -> void:
	var now := Time.get_ticks_usec()
	_close_engine(now)
	_mark_usec = now
	if _last_usec > 0:
		_add_frame((now - _last_usec) / 1000.0, now)
	else:
		_started_usec = now
	_last_usec = now


func _process(_delta: float) -> void:
	_part_usec[Part.SCRIPTS] += Time.get_ticks_usec() - _mark_usec


func _add_frame(ms: float, now: int) -> void:
	history.append(ms)
	if history.size() > HISTORY:
		history.remove_at(0)
	if ms > HITCH_MS:
		_hitches.append(now)
	_frames += 1
	_paused = get_tree().paused
	var viewport := get_tree().root.get_viewport_rid()
	_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	_part_usec[Part.DRAW] += roundi((RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		+ RenderingServer.get_frame_setup_time_cpu()) * 1000.0)
	if _frames % SMOKE_EVERY == 0:
		_read_smoke_gpu()
	_follow_smoke(ms / 1000.0)


func _read_smoke_gpu() -> void:
	_smoke_reads += 1
	var device := RenderingServer.get_rendering_device()
	if device == null or smoke_active() == 0:
		return
	var from := 0
	for i in device.get_captured_timestamps_count():
		var mark := device.get_captured_timestamp_name(i)
		if mark == "smoke_sim_begin":
			from = device.get_captured_timestamp_gpu_time(i)
		elif mark == "smoke_sim_end":
			_smoke_ms += (device.get_captured_timestamp_gpu_time(i) - from) / 1000000.0


func _smoke_volumes() -> SmokeVolumes:
	var from := scene()
	return from.get("smoke_volumes") as SmokeVolumes if from != null else null


func smoke_active() -> int:
	var volumes := _smoke_volumes()
	return volumes.active_count() if volumes != null else 0


## Cuánto avanzó el humo contra cuánto pasó de verdad: por debajo de 1 va en cámara lenta.
func _follow_smoke(seconds: float) -> void:
	var volumes := _smoke_volumes()
	if volumes == null or _paused:
		return
	for fluid in volumes.volumes:
		var simulated := fluid.simulated_seconds()
		if fluid.active and _smoke_seen.has(fluid):
			_smoke_real += seconds * Engine.time_scale
			_smoke_simulated += simulated - _smoke_seen[fluid]
		_smoke_seen[fluid] = simulated


## Promedios desde la última llamada; vacío si todavía no hubo cuadros.
func take() -> Dictionary:
	if _frames == 0:
		return {}
	var elapsed := maxi(_last_usec - _started_usec, 1) / 1000000.0
	var parts: Array[float] = []
	for usec in _part_usec:
		parts.append(usec / 1000.0 / _frames)
	while not _hitches.is_empty() and _last_usec - _hitches[0] > 60000000:
		_hitches.remove_at(0)
	var worst := 0.0
	for ms in history:
		worst = maxf(worst, ms)
	var result := {
		"fps": _frames / elapsed,
		"frame_ms": elapsed * 1000.0 / _frames,
		"worst_ms": worst,
		"hitches": _hitches.size(),
		"parts": parts,
		"gpu_ms": _gpu_ms / _frames,
		"smoke_gpu_ms": _smoke_ms / maxi(_smoke_reads, 1),
		# Pasos de física dados contra los que tocaban: por debajo de 1 la batalla se atrasa (la cámara lenta
		# pedida por el jugador no cuenta).
		"battle_speed": _ticks / elapsed / Engine.physics_ticks_per_second / maxf(Engine.time_scale, 0.001),
		"smoke_speed": _smoke_simulated / _smoke_real if _smoke_real > 0.05 else 1.0,
		"paused": _paused,
	}
	_part_usec = [0, 0, 0, 0]
	_frames = 0
	_ticks = 0
	_gpu_ms = 0.0
	_smoke_ms = 0.0
	_smoke_reads = 0
	_smoke_real = 0.0
	_smoke_simulated = 0.0
	_started_usec = _last_usec
	for fluid: Variant in _smoke_seen.keys():
		if not is_instance_valid(fluid):
			_smoke_seen.erase(fluid)
	return result
