extends SceneTree

## Mide el acomodo para la RCP (JUG-051): el herido cae con ragdoll, se le pone boca abajo y el
## rescatista lo da vuelta. Imprime, cada 6 cuadros, el paso del acomodo, el frente del pecho (y,
## 1 arriba), la influencia del ragdoll, la inclinación del rescatista y lo que separa cada mano
## (pose ya modificada) de donde agarra, con el agarre y el hombro respecto al rescatista (a su
## derecha, hacia delante y de alto). Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/probe_cpr_roll.gd [-- supine] [idle N] [fall N]
## Con ventana y `-- shots <carpeta>`, guarda además roll_NNN.png cada 8 cuadros del acomodo,
## con una cámara baja desde la cabeza del herido y sin la ayuda en pantalla.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")

var _hands: Array[Vector3] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var prone := not args.has("supine")
	var shots_dir: String = args[args.find("shots") + 1] if args.has("shots") else ""
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	for unit in lab.units:
		unit.supplies.charges = 0
	var rescuer := lab.registry.get_entity("A-SOL-01") as Soldier
	var victim := lab.registry.get_entity("A-SOL-02") as Soldier
	for i in int(args[args.find("idle") + 1]) if args.has("idle") else 0:
		await physics_frame
	_hit(lab, victim, 100.0, "head", "test_short_critical")
	for i in int(args[args.find("fall") + 1]) if args.has("fall") else 60:
		await physics_frame
	var visual := victim.visual()
	print("[ROLL] frente al caer %.2f" % _front(visual.ragdoll().chest).y)
	if prone == (_front(visual.ragdoll().chest).y > -0.5):
		flip_prone(visual.ragdoll())  # boca abajo (o, con «supine», boca arriba)
	for i in 40:
		await physics_frame
	print("[ROLL] frente inicial %.2f" % _front(visual.ragdoll().chest).y)
	var across := victim.get_facing().cross(Vector3.UP).normalized()
	rescuer.global_position = CasualtyCare.chest_point(victim) + across * CasualtyCare.CPR_HAND_REACH
	var ids: Array[String] = [rescuer.entity_id]
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.CPR, CommandInput.ISSUER_ID, rescuer.faction_id, ids,
		victim.global_position, victim.entity_id))
	var skeleton := rescuer.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	skeleton.skeleton_updated.connect(func() -> void:
		_hands = [_bone(skeleton, "Hand.L"), _bone(skeleton, "Hand.R"), _bone(skeleton, "ArmUpper.L"), _bone(skeleton, "ArmUpper.R")])
	var right := rescuer.get_facing().cross(Vector3.UP).normalized()
	if not shots_dir.is_empty():
		var low := Camera3D.new()
		low.fov = 40.0
		lab.add_child(low)
		var chest_at := CasualtyCare.chest_point(victim)
		low.global_position = chest_at + victim.get_facing() * 2.2 - across * 0.8 + Vector3.UP * 1.3
		low.look_at(chest_at + Vector3.UP * 0.3, Vector3.UP)
		low.make_current()
		(lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = false
	var worst_grip := 0.0
	var steps := {}
	for frame in 420:
		await process_frame
		var step := visual.arrange_step()
		steps[step] = int(steps.get(step, 0)) + 1
		var body := visual.ragdoll()
		var grips := visual.arrange_grips(rescuer.get_facing().cross(Vector3.UP).normalized())
		var gaps := ""
		if grips.size() == 2 and _hands.size() >= 4 and rescuer.visual().cpr_reach() != null \
				and rescuer.visual().cpr_reach().influence >= 1.0:
			for i in 2:
				var gap := _hands[i].distance_to(grips[i] + Vector3.UP * SoldierVisual.WRISTS_ABOVE_CHEST)
				gaps += "%.2f " % gap
				worst_grip = maxf(worst_grip, gap) if step == "roll" else worst_grip
			for i in 2:
				var f := rescuer.get_facing()
				right = f.cross(Vector3.UP).normalized()
				var o := rescuer.global_position
				gaps += "[agarre der %.2f del %.2f alto %.2f | hombro der %.2f del %.2f alto %.2f] " % [
					(grips[i] - o).dot(right), (grips[i] - o).dot(f), grips[i].y,
					(_hands[2 + i] - o).dot(right), (_hands[2 + i] - o).dot(f), _hands[2 + i].y]
		if not shots_dir.is_empty() and frame % 8 == 0 and frame >= 84 and frame <= 260:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots_dir.path_join("roll_%03d.png" % frame))
		if body != null and args.has("debug") and step == "roll" and frame % 3 == 0:
			var axis: Vector3 = visual.call("_spine_axis") * float(visual.get("_roll_sign"))
			print("[DBG] %3d frente %.2f w_pecho %.2f w_cadera %.2f alto pecho %.2f cadera %.2f brazos %.2f %.2f" % [frame,
				_front(body.chest).y, body.chest.angular_velocity.dot(axis), body.hips.angular_velocity.dot(axis),
				body.chest.global_position.y, body.hips.global_position.y,
				_named(body, "ArmUpper.L").global_position.y, _named(body, "ArmUpper.R").global_position.y])
		if frame % 6 == 0:
			var lean := rescuer.visual().cpr_lean()
			print("[ROLL] %3d %-6s frente %s influencia %s anim %s inclinación %s manos-agarre %s" % [frame, step,
				"%.2f" % _front(body.chest).y if body != null else "-",
				"%.2f" % body.get_influence() if body != null else "-",
				rescuer.visual().active_animation(), "%.0f° (falta %.2f)" % [lean.lean_degrees(), lean.shortfall()] if lean != null else "-", gaps])
	print("[ROLL] pasos: %s · peor mano-agarre dándolo vuelta: %.2f m · derecha %s" % [steps, worst_grip, right])
	quit()


## Gira todos los cuerpos 180° sobre el eje largo (de la cadera al pecho), por la cadera.
static func flip_prone(body: SoldierRagdoll) -> void:
	var pivot := body.hips.global_position
	var axis := GroundMath.flat(body.chest.global_position - pivot).normalized()
	var turn := Transform3D(Basis(axis, PI), Vector3.ZERO)
	for child in body.simulator.get_children():
		var bone := child as PhysicalBone3D
		if bone == null:
			continue
		var local := bone.global_transform
		local.origin -= pivot
		local = turn * local
		local.origin += pivot + Vector3.UP * 0.05
		bone.global_transform = local
		bone.linear_velocity = Vector3.ZERO
		bone.angular_velocity = Vector3.ZERO


static func _named(body: SoldierRagdoll, bone: String) -> PhysicalBone3D:
	for child in body.simulator.get_children():
		if child is PhysicalBone3D and (child as PhysicalBone3D).bone_name == bone:
			return child
	return body.chest


static func _front(body: PhysicalBone3D) -> Vector3:
	return (body.global_basis * (body.body_offset.basis.inverse() * Vector3.BACK)).normalized()


func _bone(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _hit(lab: Lab, unit: Soldier, amount: float, zone: String, damage_type: String) -> void:
	var event := lab.damage.new_event("probe", unit.entity_id, unit.get_center(), damage_type, amount, lab.clock.tick)
	event.hit_zone = zone
	lab.damage.apply(event)
