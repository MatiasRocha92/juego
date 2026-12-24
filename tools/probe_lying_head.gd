extends SceneTree

## Mide hacia dónde queda la cabeza al caer (JUG-052): para cada soldado del laboratorio, abatido,
## compara el eje del cuerpo físico (de la cadera al pecho, en el plano) con la dirección que da
## la lógica (`Soldier.lying_head`). Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/probe_lying_head.gd

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")


func _initialize() -> void:
	_run()


func _run() -> void:
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	for unit in lab.units:
		unit.supplies.charges = 0
	var worst := 0.0
	var angles: Array[float] = []
	for unit in lab.units:
		var event := lab.damage.new_event("probe", unit.entity_id, unit.get_center(), "test_short_critical", 100.0, lab.clock.tick)
		event.hit_zone = "head"
		lab.damage.apply(event)
	for i in 150:
		await physics_frame
	for unit in lab.units:
		var body := unit.visual().ragdoll() if unit.visual() != null else null
		if body == null:
			continue
		var axis := GroundMath.flat(body.chest.global_position - body.hips.global_position).normalized()
		var angle := rad_to_deg(axis.angle_to(unit.lying_head))
		angles.append(angle)
		worst = maxf(worst, angle)
		print("[HEAD] %s: cuerpo %s, lógica %s, %.0f°" % [unit.entity_id, axis, unit.lying_head, angle])
	angles.sort()
	print("[HEAD] %d cuerpos: mediana %.0f°, peor %.0f°, más de 90°: %d" % [angles.size(),
		angles[angles.size() / 2] if not angles.is_empty() else 0.0, worst, angles.filter(func(a: float) -> bool: return a > 90.0).size()])
	quit()
