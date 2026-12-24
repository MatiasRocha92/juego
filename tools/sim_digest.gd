extends "res://tools/benchmark_units.gd"

## JUG-019 (percepción y FireControl): huella de la simulación para comparar dos versiones del
## código con la misma semilla. Mismo combate que el benchmark (100 soldados por defecto), sin
## marcas de tiempo. En cada paso físico resume el estado de cada soldado (posición y giro
## exactos, salud, munición, orden de fuego y blanco, guardia del fusil, barrida, memoria) y
## acumula un hash; cada segundo imprime `[DIGEST] t=<s> <hash>`. Dos corridas con el mismo
## código deben dar las mismas líneas (determinismo); una optimización que no cambia nada
## también. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/sim_digest.gd -- --units 100 --seconds 30 --seed 20261026

var _digest: int = 0
var _digest_ticks: int = 0


func _insert_marks() -> void:
	pass


func _on_physics_frame() -> void:
	var parts: PackedStringArray = []
	for unit: Soldier in _lab.units:
		if not is_instance_valid(unit):
			continue
		var target_id := unit.fire_control.target.entity_id if is_instance_valid(unit.fire_control.target) else ""
		var mask_id := unit.scan.mask_ally.entity_id if unit.scan != null and is_instance_valid(unit.scan.mask_ally) else ""
		parts.append(var_to_str([unit.entity_id, unit.global_position, unit.rotation.y, unit.health.current,
			unit.health.state, unit.fire_control.is_attacking, unit.fire_control.is_suppressing,
			unit.weapon.rounds_in_magazine, target_id, unit.weapon.barrel_blocked, unit.weapon.carry_state(),
			unit.posture.stance, unit.scan.yaw if unit.scan != null else 0.0,
			unit.scan.masked if unit.scan != null else false, mask_id, unit.scan.flank_clear if unit.scan != null else false,
			unit.memory.last_contact_position, unit.memory.last_contact_tick, unit.suppression.value,
			unit.fire_control.move_target != null, unit.fire_control.move_shot_count]))
	_digest = hash([_digest, "\n".join(parts)])
	_digest_ticks += 1
	if OS.get_cmdline_user_args().has("--dump") and _digest_ticks in [1, 2, 30, 60]:
		print("[DUMP] %d
%s" % [_digest_ticks, "
".join(parts)])
	if _digest_ticks % 60 == 0:
		print("[DIGEST] t=%d %d" % [_digest_ticks / 60, _digest])


func _report(_wanted: int, _seconds: float, _rng_seed: int, _wall_ms: float, _alive_start: int) -> void:
	print("[DIGEST] final %d ticks %d vivos %d" % [_digest, _digest_ticks, _alive()])
