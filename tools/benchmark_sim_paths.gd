extends "res://tools/benchmark_units.gd"

## JUG-019 (percepción y FireControl): coste por llamada de las consultas optimizadas frente al
## código anterior (copiado en `tests/suites/test_sim_equivalence.gd`), medidos en el mismo
## proceso, en el mismo instante y alternando el orden, para que otro proceso que compita por la
## CPU afecte a las dos por igual. Mismo combate que el benchmark. No es la medida de aceptación.
##   Godot --headless --fixed-fps 60 --path . --script res://tools/benchmark_sim_paths.gd -- --units 100 --seconds 20 --seed 20261026

const REFERENCE := preload("res://tests/suites/test_sim_equivalence.gd")

var _reference: Variant
## nombre -> [usec nuevo, usec anterior, llamadas]
var _paths: Dictionary = {}
## Potencial de una caché entre pasos del espacio del fusil (necesitaría saber que el escenario
## no cambió): muestras cuyo perfil, transformación y alcance repiten los del paso anterior.
var _barrel_last: Dictionary = {}
var _barrel_samples: int = 0
var _barrel_repeats: int = 0


func _insert_marks() -> void:
	_reference = REFERENCE.new()
	_reference.set("_lab", _lab)


func _on_physics_frame() -> void:
	super._on_physics_frame()
	if not _measuring:
		return
	var flip := _physics_frames % 2 == 0
	var perception := _lab.perception
	for observer: Soldier in _lab.units:
		if not is_instance_valid(observer) or not observer.is_capable():
			continue
		# Un barrido de cada 12 pasos por soldado, como la percepción.
		if (_physics_frames + observer.get_instance_id()) % PerceptionService.SCAN_INTERVAL_TICKS == 0:
			_time("percepción: candidatos", flip,
				func() -> void: perception.call("_candidates", observer),
				func() -> void: _reference.call("_reference_candidates", observer))
			var candidates: Array[Soldier] = perception.call("_candidates", observer)
			_time("percepción: rayos de un barrido", flip,
				func() -> void:
					var eye := observer.get_eye_point()
					var space := observer.get_world_3d().direct_space_state
					for target in candidates:
						if not perception.call("_clear_from", space, eye, target.get_aim_point()):
							perception.call("_clear_from", space, eye, target.get_head_point()),
				func() -> void:
					for target in candidates:
						for point in [target.get_aim_point(), target.get_head_point()]:
							if _reference.call("_reference_clear", observer, point):
								break)
		var fire := observer.fire_control
		if is_instance_valid(fire.target):
			var target := fire.target
			_time("fuego: línea + punto apuntado", flip,
				func() -> void: fire.line_blocker(target),
				func() -> void:
					_reference.call("_reference_line_blocker", observer, target)
					_reference.call("_reference_aim_point", observer, target))
			_time("fuego: solo línea (espera de retroceso)", flip,
				func() -> void: fire.line_blocker(target),
				func() -> void: _reference.call("_reference_line_blocker", observer, target))
		var weapon := observer.weapon
		if weapon.get("_sample_frame") == Engine.get_physics_frames() - 1:
			var inputs := [weapon.get("_sample_key"), weapon.get("_sample_transform"), weapon.get("_sample_extra")]
			_barrel_samples += 1
			_barrel_repeats += 1 if _barrel_last.get(observer, []) == inputs else 0
			_barrel_last[observer] = inputs
		if weapon.clearance_enabled and weapon.call("_in_hands"):
			_time("arma: fusil sin repetir _in_hands", flip,
				func() -> void:
					weapon.set("_sample_frame", -1)
					weapon.call("_sample_parts", weapon.call("_space_clip"), weapon.call("_space_progress"), Vector3.ZERO, 0.0),
				func() -> void:
					weapon.set("_sample_frame", -1)
					weapon.sample_barrel(Vector3.ZERO, 0.0))
		_time("barrida: _walking_ready repetido", flip,
			func() -> void: pass,
			func() -> void: observer.scan.call("_walking_ready"))


func _time(label: String, flip: bool, current: Callable, previous: Callable) -> void:
	var row: Array = _paths.get_or_add(label, [0, 0, 0])
	for pass_index in 2:
		var run_current := (pass_index == 0) != flip
		var began := Time.get_ticks_usec()
		if run_current:
			current.call()
		else:
			previous.call()
		var spent := Time.get_ticks_usec() - began
		row[0 if run_current else 1] += spent
	row[2] += 1


func _report(_wanted: int, seconds: float, _rng_seed: int, _wall_ms: float, _alive_start: int) -> void:
	var steps := seconds * 60.0
	print("[PATHS] fusil: %d muestras del paso anterior, %d (%.1f %%) con las mismas entradas que la previa" % [
		_barrel_samples, _barrel_repeats, 100.0 * _barrel_repeats / maxf(_barrel_samples, 1.0)])
	for label: String in _paths:
		var row: Array = _paths[label]
		print("[PATHS] %-40s nuevo %6.2f us · anterior %6.2f us por llamada · %6.1f llamadas/paso · ahorro %5.3f ms/paso" % [
			label, row[0] / maxf(row[2], 1.0), row[1] / maxf(row[2], 1.0), row[2] / steps,
			(row[1] - row[0]) / steps / 1000.0])
