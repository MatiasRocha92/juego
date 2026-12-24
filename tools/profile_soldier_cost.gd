extends "res://tools/benchmark_units.gd"

## Diagnóstico JUG-011: NO es benchmark comparable, añade muestreo y llamadas duplicadas.
var _poses: Dictionary = {}
var _pose_samples: int = 0
var _unchanged: int = 0
var _sample_usec: int = 0
var _sample_calls: int = 0
var _twist_samples: int = 0
var _twist_noop: int = 0
var _space_calls: int = 0
var _space_usec: int = 0
var _candidate_calls: int = 0
var _candidate_usec: int = 0

func _on_physics_frame() -> void:
	super._on_physics_frame()
	if not _measuring or _physics_frames % 60 != 0:
		return
	for unit: Soldier in _lab.units:
		var candidate_begin := Time.get_ticks_usec()
		_lab.perception.call("_candidates", unit)
		_candidate_usec += Time.get_ticks_usec() - candidate_begin
		_candidate_calls += 1
		var began := Time.get_ticks_usec()
		for repeat in 5:
			unit.locomotion.call("_keep_personal_space", Vector3(0, 0, 1), 1.0 / 60.0)
		_space_usec += Time.get_ticks_usec() - began
		_space_calls += 5

func _on_process_frame() -> void:
	super._on_process_frame()
	if not _measuring:
		return
	for unit: Soldier in _lab.units:
		var visual := unit.visual()
		if visual == null or not visual.weapon_prop().is_held():
			continue
		var skeleton := visual.find_child("Skeleton3D", true, false) as Skeleton3D
		var twist := skeleton.get_node("ScanTwist") as ScanTwist
		_twist_samples += 1
		_twist_noop += 1 if twist.active and is_zero_approx(unit.scan.yaw) else 0
		var bone: int = visual.get("_magazine_bone")
		if bone < 0:
			continue
		var pose := skeleton.get_bone_pose(bone)
		_pose_samples += 1
		_unchanged += 1 if _poses.has(unit.entity_id) and _poses[unit.entity_id] == pose else 0
		_poses[unit.entity_id] = pose
		if _process_frames % 60 == 0:
			var began := Time.get_ticks_usec()
			for repeat in 20:
				visual.call("_update_magazine")
			_sample_usec += Time.get_ticks_usec() - began
			_sample_calls += 20

func _report(wanted: int, seconds: float, rng_seed: int, wall_ms: float, alive_start: int) -> void:
	super._report(wanted, seconds, rng_seed, wall_ms, alive_start)
	print("[PROFILE] diagnóstico instrumentado, NO referencia de rendimiento global")
	var libraries: Dictionary = {}
	var clips: Dictionary = {}
	for unit: Soldier in _lab.units:
		var player := unit.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
		var library := player.get_animation_library("")
		libraries[library.get_instance_id()] = true
		for animation: StringName in library.get_animation_list():
			clips[library.get_animation(animation).get_instance_id()] = true
	print("[PROFILE] %d bibliotecas, %d clips distintos, memoria estática %.1f MiB" % [libraries.size(),
		clips.size(), OS.get_static_memory_usage() / 1048576.0])
	print("[PROFILE] candidatos: %d barridos duplicados sin memoria/rayos, %.3f us/barrido" % [_candidate_calls,
		float(_candidate_usec) / maxf(1.0, _candidate_calls)])
	print("[PROFILE] espacio personal: %d consultas duplicadas a 1 m/s, %.3f us/consulta" % [_space_calls,
		float(_space_usec) / maxf(1.0, _space_calls)])
	print("[PROFILE] torso: %d muestras, %d modificadores activos sin giro (%.2f %%)" % [_twist_samples,
		_twist_noop, 100.0 * _twist_noop / maxf(1.0, _twist_samples)])
	print("[PROFILE] poses %d, idénticas %d (%.2f %%)" % [_pose_samples, _unchanged,
		100.0 * _unchanged / maxf(1.0, _pose_samples)])
	print("[PROFILE] update_magazine: %d llamadas duplicadas, %.3f us/llamada" % [_sample_calls,
		float(_sample_usec) / maxf(1.0, _sample_calls)])
	var began := Time.get_ticks_usec()
	var total := 0.0
	for repeat in 1000:
		for unit: Soldier in _lab.units:
			total += unit.weapon.movement_speed_limit()
	print("[PROFILE] límite: %.3f us/consulta, checksum %.1f" % [
		float(Time.get_ticks_usec() - began) / (1000.0 * _lab.units.size()), total])
