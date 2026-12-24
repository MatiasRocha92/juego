extends "res://tools/benchmark_units.gd"

## Diagnóstico JUG-011: mismo seguimiento de estados en control/variante; solo cambia
## participación de shapes del fusil de presentación mientras no está suelto.
var _states: Dictionary = {}
var _exclude: bool = false

func _initialize() -> void:
	_exclude = OS.get_cmdline_user_args().has("--exclude-held-shapes")
	super._initialize()

func _on_physics_frame() -> void:
	super._on_physics_frame()
	for unit: Soldier in _lab.units:
		var visual := unit.visual()
		if visual == null:
			continue
		var prop := visual.weapon_prop()
		if _states.get(unit.entity_id, -1) == prop.state:
			continue
		_states[unit.entity_id] = prop.state
		for child: Node in prop.get_children():
			if child is CollisionShape3D:
				var disabled := _exclude and prop.state != WeaponProp.State.LOOSE
				if child.disabled != disabled:
					child.set_deferred("disabled", disabled)

func _report(wanted: int, seconds: float, rng_seed: int, wall_ms: float, alive_start: int) -> void:
	super._report(wanted, seconds, rng_seed, wall_ms, alive_start)
	print("[HELD_SHAPES] excluir congelados %s; seguimiento de estados activo en ambas variantes" % _exclude)
