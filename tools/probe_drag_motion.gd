extends SceneTree

## Mide cómo se mueve el cuerpo arrastrado (JUG-051): por paso físico, el pecho y la cadera del
## ragdoll y las manos del que arrastra. Imprime la velocidad media, cuántos pasos van a más del
## doble de la media (tirones) y la mayor aceleración. Mismo carril que `capture_drag.gd`.
## JUG-052: con `-- head <grados>`, antes de caer se le orienta para que la cabeza quede a esos
## grados de la dirección al rescatista (0: hacia él; 180: los pies hacia él). Imprime el agarre y
## cuántos pasos el extremo que no agarra queda más cerca de las manos que el que agarra (el
## cuerpo doblado por encima de sí mismo) y el mayor giro del eje del cuerpo. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/probe_drag_motion.gd [-- head 180]
## Con ventana y `shots <carpeta>`, guarda drag_NNN.png cada 15 pasos del arrastre (cámara baja
## de costado, sin la ayuda en pantalla). También imprime lo que separa de las manos lo que agarra.

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_casualty.tscn")
const SETTLE_FRAMES: int = 30
const THREAT: Vector3 = LabCasualty.DRAG_LANE_THREAT
const PARTS: Array[String] = ["chest", "hips", "foot", "hands", "node"]

var _samples: Dictionary = {}


func _initialize() -> void:
	_run()


func _run() -> void:
	var lab: LabCasualty = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	for unit in lab.hostile_units:
		_hit(lab, unit, 100.0, "test_fatal")
	var rescuer := lab.registry.get_entity("A-SOL-01") as Soldier
	var victim := lab.registry.get_entity("A-SOL-02") as Soldier
	rescuer.global_position = Vector3(-3, 0, -57)
	victim.global_position = LabCasualty.DRAG_LANE_VICTIM
	var args := OS.get_cmdline_user_args()
	if args.has("head"):
		# La cabeza cae hacia `collapse_direction()`: se busca la orientación que la deja a esos
		# grados de la dirección al destino (el carril sale hacia +X).
		var wanted := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(args[args.find("head") + 1])))
		var best := 0.0
		var best_dot := -2.0
		for step in 72:
			victim.rotation.y = deg_to_rad(step * 5.0)
			var dot := victim.collapse_direction().dot(wanted)
			if dot > best_dot:
				best_dot = dot
				best = victim.rotation.y
		victim.rotation.y = best
	for i in SETTLE_FRAMES:
		await physics_frame
	rescuer.memory.add_zone("probe", THREAT, 0.5, 1.0, lab.clock.tick)
	_hit(lab, victim, 100.0, "bullet")
	print("[PROBE] cabeza (lógica) %s" % victim.lying_head)
	var wrong_end := 0
	var start_axis := Vector3.ZERO
	var worst_turn := 0.0
	var anchor := ""
	var held_gaps: Array[float] = []
	var shots_dir: String = args[args.find("shots") + 1] if args.has("shots") else ""
	var low: Camera3D = null
	if not shots_dir.is_empty():
		low = Camera3D.new()
		low.fov = 45.0
		lab.add_child(low)
		(lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = false
	var ids: Array[String] = [rescuer.entity_id]
	var command := lab.dispatcher.create_command(Command.Kind.TREAT, CommandInput.ISSUER_ID, rescuer.faction_id, ids,
		victim.global_position, victim.entity_id)
	lab.dispatcher.submit(command)
	lab.tactical_camera.position = Vector3(0, 0, -56)
	lab.tactical_camera.use_orthographic(14.0)
	for part in PARTS:
		_samples[part] = PackedVector3Array()
	var frames := 0
	while frames < 1500:
		rescuer.memory.add_zone("probe", THREAT, 0.5, 1.0, lab.clock.tick)
		await physics_frame
		frames += 1
		var drag := lab.care.drag_of(rescuer.entity_id)
		if drag == null:
			if not (_samples["chest"] as PackedVector3Array).is_empty():
				break
			continue
		var body := victim.visual().ragdoll()
		if body == null:
			continue
		_samples["chest"].append(body.chest.global_position)
		_samples["hips"].append(body.hips.global_position)
		_samples["foot"].append(_bone_body(body, "Foot.L"))
		_samples["hands"].append(rescuer.visual().hands_point())
		_samples["node"].append(victim.global_position)
		anchor = drag.grip_anchor_id
		var hands := rescuer.visual().hands_point()
		var feet := (_bone_body(body, "Foot.L") + _bone_body(body, "Foot.R")) * 0.5
		var held := feet if drag.by_legs() else body.chest.global_position
		var other := body.chest.global_position if drag.by_legs() else feet
		wrong_end += 1 if GroundMath.flat_distance(other, hands) < GroundMath.flat_distance(held, hands) else 0
		held_gaps.append(held.distance_to(hands))
		if low != null and held_gaps.size() % 15 == 1:
			var middle := victim.global_position.lerp(rescuer.global_position, 0.5)
			low.global_position = middle + Vector3(0, 1.6, 3.2)
			low.look_at(middle + Vector3.UP * 0.2, Vector3.UP)
			low.make_current()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots_dir.path_join("drag_%03d.png" % held_gaps.size()))
		var axis := GroundMath.flat(body.chest.global_position - body.hips.global_position).normalized()
		if start_axis == Vector3.ZERO:
			start_axis = axis
			print("[PROBE] eje del cuerpo al agarrar %s, hacia el rescatista %s" % [axis, GroundMath.flat(rescuer.global_position - victim.global_position).normalized()])
		worst_turn = maxf(worst_turn, rad_to_deg(axis.angle_to(start_axis)))
	held_gaps.sort()
	print("[PROBE] pasos de arrastre: %d · agarre %s · extremo equivocado más cerca de las manos: %d · mayor giro del eje %.0f° · lo agarrado a las manos: mediana %.2f m, p90 %.2f m" % [
		(_samples["chest"] as PackedVector3Array).size(), anchor, wrong_end, worst_turn,
		held_gaps[held_gaps.size() / 2] if not held_gaps.is_empty() else -1.0,
		held_gaps[held_gaps.size() * 9 / 10] if not held_gaps.is_empty() else -1.0])
	for part in PARTS:
		_report(part, _samples[part])
	for part in ["chest", "hands", "hips", "foot"]:
		print("[PROBE] %s 0..50: %s" % [part, _series(_samples[part], 0, 50)])
		print("[PROBE] %s final: %s" % [part, _series(_samples[part], (_samples[part] as PackedVector3Array).size() - 40, 40)])
	quit()


func _bone_body(body: SoldierRagdoll, bone: String) -> Vector3:
	for child in body.simulator.get_children():
		var physical := child as PhysicalBone3D
		if physical != null and physical.bone_name == bone:
			return physical.global_position
	return Vector3.INF


func _report(part: String, points: PackedVector3Array) -> void:
	if points.size() < 3:
		print("[PROBE] %s: sin datos" % part)
		return
	var speeds: Array[float] = []
	for i in range(1, points.size()):
		speeds.append(GroundMath.flat(points[i] - points[i - 1]).length() * 60.0)
	var mean := 0.0
	for s in speeds:
		mean += s
	mean /= speeds.size()
	var jerks := 0
	var still := 0
	var max_accel := 0.0
	var max_step := 0.0
	for i in speeds.size():
		jerks += 1 if speeds[i] > 2.0 * mean and mean > 0.05 else 0
		still += 1 if speeds[i] < 0.25 * mean and mean > 0.05 else 0
		max_step = maxf(max_step, speeds[i] / 60.0)
		if i > 0:
			max_accel = maxf(max_accel, absf(speeds[i] - speeds[i - 1]) * 60.0)
	print("[PROBE] %-5s media %.2f m/s · tirones (>2x) %d · parados (<0,25x) %d · paso máx %.3f m · aceleración máx %.1f m/s²"
		% [part, mean, jerks, still, max_step, max_accel])


func _hit(lab: Lab, unit: Soldier, amount: float, damage_type: String) -> void:
	var event := lab.damage.new_event("probe", unit.entity_id, unit.get_center(), damage_type, amount, lab.clock.tick)
	event.hit_zone = "body"
	lab.damage.apply(event)


func _series(points: PackedVector3Array, from: int, count: int) -> String:
	var text := ""
	for i in range(maxi(from, 1), mini(from + count, points.size())):
		text += "%.2f " % (GroundMath.flat(points[i] - points[i - 1]).length() * 60.0)
	return text
