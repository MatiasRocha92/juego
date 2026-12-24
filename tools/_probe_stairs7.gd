extends SceneTree
const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
func _initialize() -> void:
	_run()
func _run() -> void:
	LabProcedural.house_seed = 7
	var lab: LabProcedural = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	var b := lab.building
	var u: Soldier = lab.player_units[0]
	var v: Soldier = lab.player_units[1]
	v.global_position = b.to_global(Vector3(4, 0, 4))
	for start in [Vector3(-0.07, 2.49, -2.2), Vector3(-0.15, 2.99, -3.05), Vector3(-0.27, 2.0, -1.45)]:
		u.global_position = b.to_global(start)
		u.velocity = Vector3.ZERO
		for i in 20:
			await physics_frame
		var down := b.to_global(Vector3(1.33, 0.3, 2.1))
		var up := b.to_global(Vector3(-1.35, 3.3, 3.675))
		for goal in [down, up]:
			u.global_position = b.to_global(start)
			for i in 5:
				await physics_frame
			var cmd := lab.dispatcher.create_command(Command.Kind.MOVE, "test", Lab.FACTION_ID, [u.entity_id] as Array[String], goal)
			lab.dispatcher.submit(cmd)
			var t0 := 0
			for i in 360:
				await physics_frame
				t0 += 1
				if not u.locomotion.is_moving:
					break
			print("from ", start, " to ", b.to_local(goal), " -> ", b.to_local(u.global_position), " after ", t0, " frames, moving ", u.locomotion.is_moving)
	quit()
