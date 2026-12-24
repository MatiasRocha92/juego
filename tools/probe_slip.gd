extends SceneTree

## JUG-026 (D207): cuánto patinan en la partida el talón y la punta apoyados (a menos de CONTACT de
## lo más bajo) de un azul que anda recto a una velocidad, y hacia dónde: «hacia delante» positivo
## es que el clip va lento para esa velocidad (subir su STRIDE_SPEEDS), negativo que va rápido. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/probe_slip.gd -- <m/s>

const CONTACT: float = 0.005
const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")


func _initialize() -> void:
	_run()


func _run() -> void:
	SoldierVisual.animation_lod_enabled = false
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek, lab.contact_search]:
		service.set("enabled", false)
	for speed: float in [float(OS.get_cmdline_user_args()[0])]:
		var unit := lab.spawn_soldier(Lab.FACTION_ID, Vector3(14, 0, -10), Vector3.BACK)
		for i in 30:
			await physics_frame
		unit.move_to(Vector3(14, 0, 14), Locomotion.ARRIVE_DISTANCE, speed)
		var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
		var soles: Dictionary = FootPlant.SOLES_DATA[unit.faction_id]["soles"]
		var bones: Array[int] = []
		var points: Array[Vector3] = []
		for bone_name: String in ["Foot.L", "Foot.R"]:
			for p: Array in soles[bone_name]:
				bones.append(skeleton.find_bone(bone_name))
				points.append(Vector3(p[0], p[1], p[2]))
		var samples: Array = []
		var clips := {}
		for i in 240:
			await process_frame
			if not unit.locomotion.is_moving or unit.global_position.z > 10:
				break
			if i < 60:
				continue
			clips[unit.visual().active_animation()] = true
			var feet: Array[Vector3] = []
			for k in bones.size():
				feet.append(skeleton.global_transform * (skeleton.get_bone_global_pose(bones[k]) * points[k]))
			samples.append(feet)
		var floor_y := INF
		for feet: Array in samples:
			for p: Vector3 in feet:
				floor_y = minf(floor_y, p.y)
		var slip := 0.0
		var count := 0
		var signed := 0.0
		for i in range(1, samples.size()):
			for k in samples[i].size():
				if samples[i][k].y < floor_y + CONTACT and samples[i - 1][k].y < floor_y + CONTACT:
					slip += Vector2(samples[i][k].x - samples[i - 1][k].x, samples[i][k].z - samples[i - 1][k].z).length()
					signed += samples[i][k].z - samples[i - 1][k].z
					count += 1
		print("[SLIP] %.1f m/s %s: %.2f m/s, hacia delante %+.2f m/s (%d)" % [speed, clips.keys(), slip / maxf(count, 1) * 60.0, signed / maxf(count, 1) * 60.0, count])
	quit()
