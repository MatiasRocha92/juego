extends TestSuite

## JUG-348: los soldados nuevos exportados de Blender se arman bien en Godot.
## - SV-01: los 16 roles tienen cuerpo, cabeza y arma con cinco niveles que bajan de triángulos.
## - SV-02: cada piel se enlaza por nombre con huesos que existen.
## - SV-03: cada arma tiene sus clips generales y propios, y los bucles están marcados.
## - SV-04: las caras de un escuadrón no se repiten y dependen de la semilla.
## - SV-05: la mano izquierda toma el arma en el clip (distancia mano–arma casi constante al correr).
## - SV-07 (JUG-349): ningún brazo pega saltos de un cuadro al siguiente en ningún clip, y al disparar el arma no tiembla.
## - SV-08 (JUG-349): se levanta desde boca arriba y boca abajo sin que el cuerpo salte de lugar, y termina de pie.
## - SV-09 (JUG-349): todas las animaciones exportadas tienen su botón en el laboratorio.
## - SV-10 (JUG-349): un soldado con el clip terminado (caído, por ejemplo) no gasta tiempo de proceso.
## - SV-11 (JUG-350): el antitanque lleva el fusil de su fusilero, cambia de arma y siempre queda una en la mano y otra en la espalda.
## - SV-06: la recarga del RPG avisa sus momentos, oculta el proyectil gastado y saca uno de la espalda.


func run() -> void:
	await tree.process_frame                                                   # corrida sola, la primera suite empieza antes de que exista la escena
	var skeleton: Skeleton3D = null
	var shrink := true
	var bound := true
	var clips := true
	for id: String in SoldierCatalog.roles():
		var data: Dictionary = SoldierCatalog.roles()[id]
		var soldier := SoldierV2.new()
		tree.root.add_child(soldier)
		soldier.setup(id)
		skeleton = soldier.skeleton
		for path: String in ["bodies/" + id, "heads/head_" + soldier.head, "weapons/" + String(data["weapon"])]:
			var levels := SoldierCatalog.part(path)
			var last := 1 << 30
			for level: Dictionary in levels:
				var count: int = (level["mesh"] as Mesh).get_faces().size() / 3
				shrink = shrink and count < last and count > 0
				last = count
				var skin := level["skin"] as Skin
				for i: int in skin.get_bind_count():
					bound = bound and skeleton.find_bone(skin.get_bind_name(i)) >= 0
			shrink = shrink and levels.size() == 5
		clips = clips and soldier.play(&"run_forward") and soldier.player.get_animation(soldier.player.current_animation).loop_mode == Animation.LOOP_LINEAR
		clips = clips and soldier.play(&"death_from_front") and soldier.player.get_animation(soldier.player.current_animation).loop_mode == Animation.LOOP_NONE
		soldier.free()
	check(shrink, "SV-01 cinco niveles por pieza, cada uno más liviano")
	check(bound, "SV-02 todas las pieles usan huesos del esqueleto")
	check(clips, "SV-03 cada arma tiene sus clips y sus bucles")
	var squad := SoldierCatalog.pick_heads("blue_sof", 6, 5)
	var unique: Dictionary = {}
	for face: String in squad:
		unique[face] = true
	check(unique.size() == 6 and squad == SoldierCatalog.pick_heads("blue_sof", 6, 5) and squad != SoldierCatalog.pick_heads("blue_sof", 6, 6), "SV-04 seis caras distintas y repetibles por semilla")

	var runner := SoldierV2.new()
	tree.root.add_child(runner)
	runner.setup("red_regular_gunner")
	runner.play(&"run_forward", 0.0)
	var hand := runner.skeleton.find_bone(&"hand_L")
	var gun := runner.skeleton.find_bone(&"prop_weapon")
	var low := INF
	var high := 0.0
	for i: int in 10:
		runner.player.seek(i * 0.05, true)
		var gap := (runner.skeleton.get_bone_global_pose(gun).affine_inverse() * runner.skeleton.get_bone_global_pose(hand).origin).length()
		low = minf(low, gap)
		high = maxf(high, gap)
	check(high - low < 0.01, "SV-05 la mano izquierda no se suelta al correr (%.1f mm)" % ((high - low) * 1000.0))
	runner.free()

	var rocket := SoldierV2.new()
	tree.root.add_child(rocket)
	rocket.setup("blue_regular_antitank")
	var seen: Array[StringName] = []
	rocket.clip_event.connect(func(event: StringName) -> void: seen.append(event))
	rocket.use_weapon(rocket.launcher, false, true)
	rocket.play(&"rpg_fire", 0.0)
	rocket.player.seek(1.0, true)
	rocket._process(0.0)
	check(not rocket.loaded and seen.has(&"fire"), "SV-06 al disparar el tubo queda vacío")
	rocket.play(&"rpg_reload", 0.0)
	rocket.player.seek(rocket.player.current_animation_length - 0.05, true)
	rocket._process(0.0)
	check(rocket.loaded and rocket.spare_rounds == 1 and seen.has(&"round_seated"), "SV-06 recarga con un cohete de la espalda")
	rocket.free()
	_smooth_arms()
	for fall: Array in [[&"death_from_front", false], [&"death_from_back", false], [&"death_from_front_headshot", true], [&"fallen_idle", true]]:
		_get_up(fall[0])
	var listed: Dictionary = {}
	for group: String in SoldierLab.CLIPS:
		for item: Array in SoldierLab.CLIPS[group]:
			listed[String(item[1])] = true
	for part: String in ["stow", "draw", "stow_crouch", "draw_crouch"]:             # las usa el botón de cambiar de arma
		listed[part] = true
	var missing: Array[String] = []
	for clip: String in SoldierCatalog.clips():
		if clip.begins_with("ak74m_") and not listed.has(clip.trim_prefix("ak74m_")):
			missing.append(clip)
	check(missing.is_empty(), "SV-09 todas las animaciones tienen botón %s" % [missing])

	var fallen := SoldierV2.new()
	tree.root.add_child(fallen)
	fallen.setup("blue_regular_rifleman")
	fallen.play(&"jump_down", 0.0)
	for i: int in 120:
		fallen._process(1.0 / 30.0)
	var started := Time.get_ticks_usec()
	for i: int in 100:
		fallen._process(1.0 / 30.0)
	var cost := (Time.get_ticks_usec() - started) / 100000.0
	check(not fallen.player.is_playing() and cost < 0.5, "SV-10 con el clip terminado casi no cuesta (%.3f ms)" % cost)
	fallen.free()


	var paired := true
	for id: String in SoldierCatalog.roles():
		var data: Dictionary = SoldierCatalog.roles()[id]
		if data.has("launcher"):
			paired = paired and data["weapon"] == SoldierCatalog.roles()[String(data["group"]) + "_rifleman"]["weapon"]
	check(paired, "SV-11 cada antitanque lleva el fusil de su bando y equipo")
	for id: String in ["blue_regular_antitank", "blue_sof_antitank", "red_sof_antitank"]:
		var both := SoldierV2.new()
		tree.root.add_child(both)
		both.setup(id)
		var ok := both.weapon == both.rifle and _on_back(both, both.launcher) and not _on_back(both, both.rifle) and both.play(&"prone_idle")
		var jump := 0.0
		for turn: int in 2:
			both.play(&"idle", 0.0)
			both.switch_weapon()
			var target := both.weapon
			var center := _gun_center(both, both.rifle)
			for i: int in 120:
				both._process(1.0 / 30.0)
				var now := _gun_center(both, both.rifle)
				jump = maxf(jump, now.distance_to(center))
				center = now
			ok = ok and not both.is_switching() and _on_back(both, both.rifle if target == both.launcher else both.launcher) and not _on_back(both, target)
		both.switch_weapon()
		both.play(&"run_forward")
		ok = ok and not both.is_switching() and both.weapon == both.launcher and _on_back(both, both.rifle)
		check(ok and jump < 0.25, "SV-11 %s cambia de arma sin que salte (%.0f mm por cuadro)" % [id, jump * 1000.0])
		both.free()


func _on_back(soldier: SoldierV2, gun: StringName) -> bool:
	return (soldier._guns[gun][0] as MeshInstance3D).skin.get_bind_name(0) == &"pack"


## Punto del arma tal como la dibuja su piel.
func _gun_center(soldier: SoldierV2, gun: StringName) -> Vector3:
	var mesh := soldier._guns[gun][0] as MeshInstance3D
	var skin := mesh.skin
	for i: int in skin.get_bind_count():
		if _on_back(soldier, gun) or skin.get_bind_name(i) == &"prop_weapon":
			return soldier.skeleton.get_bone_global_pose(soldier.skeleton.find_bone(skin.get_bind_name(i))) * skin.get_bind_pose(i) * mesh.mesh.get_aabb().get_center()
	return Vector3.ZERO


func _smooth_arms() -> void:
	var soldier := SoldierV2.new()
	tree.root.add_child(soldier)
	soldier.setup("blue_regular_rifleman")
	var worst := 0.0
	var where := ""
	var shake := 0.0
	for clip: StringName in soldier.player.get_animation_list():
		var animation := soldier.player.get_animation(clip)
		for bone: String in ["upperarm_L", "forearm_L", "hand_L", "upperarm_R", "forearm_R", "hand_R"]:
			for track: int in animation.get_track_count():
				if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D or animation.track_get_path(track).get_concatenated_subnames() != bone:
					continue
				for key: int in range(1, animation.track_get_key_count(track)):
					var step := (animation.track_get_key_value(track, key) as Quaternion).angle_to(animation.track_get_key_value(track, key - 1))
					step *= 1.0 / 30.0 / maxf(1.0 / 30.0, animation.track_get_key_time(track, key) - animation.track_get_key_time(track, key - 1))
					if step > worst:
						worst = step
						where = "%s %s" % [clip, bone]
					if String(clip).ends_with("firing_rifle"):
						shake = maxf(shake, step)
	check(rad_to_deg(worst) < 70.0, "SV-07 brazos sin saltos (peor %.0f° en %s)" % [rad_to_deg(worst), where])
	check(rad_to_deg(shake) < 12.0, "SV-07 al disparar los brazos no se sacuden (%.1f° por cuadro)" % rad_to_deg(shake))
	soldier.free()


func _get_up(fall: StringName) -> void:
	var soldier := SoldierV2.new()
	tree.root.add_child(soldier)
	soldier.setup("blue_regular_rifleman")
	soldier.rotation.y = 0.7
	soldier.play(fall, 0.0)
	soldier.player.seek(soldier.player.current_animation_length, true)
	var hip := soldier.skeleton.find_bone("pelvis")
	var up := soldier.is_face_up()
	var before := soldier.skeleton.global_transform * soldier.skeleton.get_bone_global_pose(hip).origin
	soldier.get_up()
	var start: Transform3D = soldier._bridge._from[hip]
	var parent := soldier.skeleton.get_bone_parent(hip)
	var after := soldier.skeleton.global_transform * soldier.skeleton.get_bone_global_pose(parent) * start.origin
	var right_clip := String(soldier.player.current_animation).ends_with("stand_up") == up
	for i: int in 300:
		soldier.player.advance(1.0 / 30.0)
	var height := soldier.skeleton.get_bone_global_pose(hip).origin.y
	check(right_clip and before.distance_to(after) < 0.01 and height > 0.8, "SV-08 %s: boca %s, se levanta en el lugar (corrido %.1f mm, cadera a %.2f m)" % [fall, "arriba" if up else "abajo", before.distance_to(after) * 1000.0, height])
	soldier.free()
