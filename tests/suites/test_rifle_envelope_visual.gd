extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_weapon_space.tscn")

func run() -> void:
	var h := LabHarness.new(tree, LAB)
	var lab := await h.open()
	lab.autonomous_fire.enabled = false
	for unit: Soldier in lab.units:
		unit.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
		unit.locomotion.stop()
		unit.global_position = Vector3(12, 0, 12)
		unit.face(Vector3.FORWARD)
		var visual := unit.get_node("SoldierVisual") as SoldierVisual
		visual.set_process(false)
		var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var rig := visual.find_child("Skeleton3D", true, false) as Skeleton3D
		var prop := visual.weapon_prop()
		var weapon_bone := rig.find_bone("Weapon")
		for clip: StringName in [&"idle_compressed", &"walk_compressed", &"crouch_idle_compressed", &"raise_compressed", &"crouch_raise_compressed"]:
			check(player.has_animation(clip), "REV-01 %s: existe %s" % [unit.faction_id, clip])
			if not player.has_animation(clip):
				continue
			var max_hand_error := 0.0
			var inside := true
			var stance := Posture.Stance.CROUCHED if String(clip).begins_with("crouch") else Posture.Stance.STANDING
			var box := RifleEnvelope.bounds(unit.faction_id, stance, true)
			if "raise" in String(clip):
				box = box.merge(RifleEnvelope.bounds(unit.faction_id, stance))
			# Incluye tiempos entre claves; solo múltiplos de 1/4 ocultaban el error
			# de interpolación de muñeca del primer encare con pocas muestras.
			for fraction in [0.0, .137, .25, .319, .5, .583, .75, .817, .953, 1.0]:
				player.play(clip, 0)
				player.seek(player.current_animation_length * fraction, true)
				player.pause()
				rig.force_update_all_bone_transforms()
				for settle in 3:
					await tree.process_frame
				var moved := rig.get_bone_global_pose(weapon_bone) * rig.get_bone_global_rest(weapon_bone).affine_inverse()
				for code in ["L", "R"]:
					var hand := rig.find_bone("Hand." + code)
					var model: Dictionary = RifleEnvelope.DATA["blue" if unit.faction_id == "A" else "red"]
					var wrist: Array = model["wrists"][code]
					var expected := moved * Vector3(wrist[0], wrist[1], wrist[2])
					max_hand_error = maxf(max_hand_error, expected.distance_to(rig.get_bone_global_pose(hand).origin))
				for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
					var transform := unit.global_transform.affine_inverse() * mesh.global_transform
					for vertex: Vector3 in mesh.mesh.get_faces():
						if not box.grow(.005).has_point(transform * vertex):
							inside = false
			check(max_hand_error < .03, "REV-02 %s %s: manos siguen fusil (%.4f m)" % [unit.faction_id, clip, max_hand_error])
			check(inside, "REV-03 %s %s: geometría exportada dentro de envolvente física" % [unit.faction_id, clip])
	await h.close_lab()
	await h.dispose()
