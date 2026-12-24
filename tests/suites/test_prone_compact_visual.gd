extends TestSuite

const FIELD: PackedScene = preload("res://content/maps/labs/lab_field.tscn")

func run() -> void:
	var h := LabHarness.new(tree, FIELD)
	var lab := await h.open()
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek, lab.contact_search, lab.care]:
		service.set("enabled", false)
	for side in ["A", "B"]:
		var unit := lab.spawn_soldier(side, Vector3(12,0,-40), Vector3.FORWARD)
		var visual := unit.visual()
		visual.set_process(false)
		var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var rig := visual.find_child("Skeleton3D", true, false) as Skeleton3D
		var prop := visual.weapon_prop()
		for clip: StringName in [&"prone_idle_compressed", &"prone_raise_compressed", &"prone_transition_compressed", &"crouch_transition_compressed"]:
			check(player.has_animation(clip), "PCV-01 %s: clip propio %s" % [side, clip])
			if not player.has_animation(clip): continue
			var worst := 0.0
			var lowest := INF
			var inside := true
			var start_bones: Array[Transform3D] = []
			var loop_error := 0.0
			print("[PCV-LENGTH] ",clip," length=",player.get_animation(clip).length," samples=",RifleEnvelope.model(side)[clip].size())
			for t in [0.0, .137, .25, .319, .5, .583, .75, .817, .953, 1.0]:
				player.play(clip, 0)
				player.seek(player.current_animation_length * t, true)
				player.pause()
				rig.force_update_all_bone_transforms()
				visual.call("_update_magazine")
				for i in 3: await tree.process_frame
				if clip == &"prone_idle_compressed":
					for index in rig.get_bone_count():
						if t == 0.0:
							start_bones.append(rig.get_bone_global_pose(index))
						elif t == 1.0:
							var current := rig.get_bone_global_pose(index)
							loop_error = maxf(loop_error, current.origin.distance_to(start_bones[index].origin))
							for axis in 3:
								loop_error = maxf(loop_error, current.basis[axis].distance_to(start_bones[index].basis[axis]))
				var bone := rig.find_bone("Weapon")
				var moved := rig.get_bone_global_pose(bone) * rig.get_bone_global_rest(bone).affine_inverse()
				for code in ["L", "R"]:
					var wrist: Array = RifleEnvelope.DATA["blue" if side == "A" else "red"]["wrists"][code]
					var expected := moved * Vector3(wrist[0], wrist[1], wrist[2])
					worst = maxf(worst, expected.distance_to(rig.get_bone_global_pose(rig.find_bone("Hand." + code)).origin))
				var boxes: Array[AABB] = RifleEnvelope.parts(side, clip, t)["boxes"]
				for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
					var transform := unit.global_transform.affine_inverse() * mesh.global_transform
					for v: Vector3 in mesh.mesh.get_faces():
						var p := transform * v
						lowest = minf(lowest, p.y)
						var found := false
						for box in boxes:
							found = found or box.grow(.003).has_point(p)
						if not found and inside:
							print("[PCV-OUTSIDE] ",side," ",clip," t=",t," mesh=",mesh.name," p=",p)
						inside = inside and found
			check(worst < .03, "PCV-02 %s %s: manos sobre agarres, peor %.4f m" % [side, clip, worst])
			check(inside and lowest > .05, "PCV-03 %s %s: volumen contiene fusil real y no toca suelo (%.3f m)" % [side, clip, lowest])
			if clip == &"prone_idle_compressed":
				check(loop_error < .002, "PCV-04 %s: ciclo tendido cierra sin salto (%.6f)" % [side, loop_error])
	await h.close_lab()
	await h.dispose()
