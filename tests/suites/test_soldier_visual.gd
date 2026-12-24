extends TestSuite

## ART-001: los ciclos no se congelan y la muerte activa una caída física real. D104: el
## abatido queda tendido con la animación de caída (sin ragdoll, sigue a su nodo) y, tratado,
## se levanta.
const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")


func _init() -> void:
	# Mide la animación cuadro a cuadro (D194).
	full_rate_animation = true


func run() -> void:
	await _check_back_support()
	var harness := LabHarness.new(tree, LAB_SCENE)
	var lab := await harness.open() as LabPosture
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	lab.peek.enabled = false
	# La pose tendida sin gesto de ayuda (D110; el gesto lo prueba test_help_calls).
	lab.help_calls.enabled = false
	var soldier := lab.player_units[0] as Soldier
	var visual := soldier.get_node("SoldierVisual") as SoldierVisual
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	check(player != null, "ART-05: el soldado tiene reproductor de animación")
	if player == null:
		await harness.close_lab()
		return
	for motion in SoldierVisual.LOOP_ANIMATIONS:
		check(player.has_animation(motion) and player.get_animation(motion).loop_mode == Animation.LOOP_LINEAR,
			"ART-06: %s se repite continuamente" % motion)
	var skeleton := visual.find_child("Skeleton3D", true, false) as Skeleton3D
	# ART-011: 22 con el hueso del cargador.
	check(skeleton.get_bone_count() == 22 and skeleton.find_bone("Head") >= 0 and skeleton.find_bone("Head_2") < 0
			and skeleton.find_bone("Foot.L") >= 0 and skeleton.find_bone("Hand.R") >= 0
			and skeleton.find_bone("Magazine") >= 0,
		"ART2-01: esqueleto de %d huesos con cabeza, manos y pies" % skeleton.get_bone_count())
	for motion in [SoldierVisual.DOWN_ANIMATION, SoldierVisual.GET_UP_ANIMATION, &"grip", &"fire", &"crouch_transition"]:
		check(player.has_animation(motion), "ART2-01: animación %s" % motion)
	var model := visual.model_node()
	check(is_equal_approx(absf(model.rotation.y), PI),
		"ART-07: frente visual alineado con el frente lógico")
	# ART4-01 (D111): el fusil es un objeto aparte, en la mano; el modelo del soldado no lo lleva.
	var prop := visual.weapon_prop()
	var rifle_meshes := model.find_children("Receiver*", "MeshInstance3D", true, false)
	check(prop != null and prop.is_held() and prop.freeze and rifle_meshes.is_empty()
			and prop.collision_layer == 0 and prop.collision_mask == 1,
		"ART4-01: fusil propio en la mano (capa 0, máscara 1); el soldado no tiene mallas del fusil (%d)" % rifle_meshes.size())
	if prop != null:
		var hand := skeleton.get_bone_global_pose(skeleton.find_bone("Hand.R")).origin
		var hand_world := skeleton.global_transform * hand
		check(prop.global_position.distance_to(hand_world) < 0.45,
			"ART4-01: el fusil está en las manos (%.2f m de la mano derecha)" % prop.global_position.distance_to(hand_world))
		# ART6-01 (D113): diestro. El fusil y la mano derecha (la del gatillo) a su derecha.
		var right := soldier.get_facing().cross(Vector3.UP).normalized()
		var rifle_side := (prop.global_position - soldier.global_position).dot(right)
		var hand_side := (hand_world - soldier.global_position).dot(right)
		check(rifle_side > 0.04 and hand_side > 0.04,
			"ART6-01: fusil (%.2f m) y mano derecha (%.2f m) a la derecha del soldado" % [rifle_side, hand_side])
	# Lejos del muro que tiene delante: el fusil que cae debe llegar al suelo, no apoyarse en él.
	soldier.global_position += Vector3(0, 0, -3)
	await tree.physics_frame
	var event := lab.damage.new_event("test", soldier.entity_id, soldier.get_center(),
		"test", soldier.health.max_health, lab.clock.tick)
	check(lab.damage.apply(event) and not soldier.is_capable(),
		"ART-08: la caída pasa por DamageService y HealthComponent")
	# JUG-048 (D232, pedido del usuario): abatido, el cuerpo cae y queda tendido como ragdoll.
	check(visual.is_lying() and visual.ragdoll() != null,
		"VIS-01: abatido, tendido y con ragdoll («%s» debajo)" % player.assigned_animation)
	var down_selectable := _selectable(lab, soldier)
	check(down_selectable == "clic no, rectángulo no", "SEL-01: abatido no se selecciona (%s)" % down_selectable)
	await _check_get_up(lab, soldier, visual, player)
	soldier = lab.player_units[1] as Soldier
	visual = soldier.get_node("SoldierVisual") as SoldierVisual
	event = lab.damage.new_event("test", soldier.entity_id, soldier.get_center(),
		"test_fatal", soldier.health.max_health, lab.clock.tick)
	check(lab.damage.apply(event) and soldier.is_dead(), "ART-08: la muerte directa pasa por DamageService")
	check(visual.weapon_prop().is_loose(), "ART4-03: con la muerte directa, el fusil se suelta")
	var simulator := visual.find_child("DeathRagdoll", true, false) as PhysicalBoneSimulator3D
	check(simulator != null and simulator.is_simulating_physics(),
		"ART-09: la muerte activa PhysicalBoneSimulator3D")
	if simulator != null:
		var hips := simulator.get_node("Physical_Hips") as PhysicalBone3D
		check(hips.get_bone_id() >= 0, "ART-10: la cadera física está unida al esqueleto")
		var start_height := hips.global_position.y
		for i in 75:
			await tree.physics_frame
		check(hips.global_position.y < start_height - .35,
			"ART-11: la cadera cae por gravedad (%.2f → %.2f m)" % [start_height, hips.global_position.y])
	await harness.close_lab()


## ART-012: los cuerpos actuales no se apoyan sobre la mochila del rig anterior.
## Medir el eje cadera–cuello permite detectar la inclinación aunque la cadera esté baja.
func _check_back_support() -> void:
	for scene: PackedScene in [SoldierVisual.BLUE_SCENE, SoldierVisual.RED_SCENE]:
		var model := scene.instantiate() as Node3D
		tree.root.add_child(model)
		var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
		var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for motion: StringName in [&"down", &"lying", &"dragged"]:
			player.play(motion, 0.0)
			var duration := player.get_animation(motion).length
			player.seek(duration if motion == &"down" else duration * 0.5, true)
			player.pause()
			await tree.process_frame
			var hips := skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
			var neck := skeleton.get_bone_global_pose(skeleton.find_bone("Neck")).origin
			var axis := (neck - hips).normalized()
			var angle := rad_to_deg(asin(clampf(absf(axis.y), 0.0, 1.0)))
			check(angle <= 15.0,
				"ART12-01: %s %s, torso a %.1f° del suelo" % [scene.resource_path.get_file(), motion, angle])
		model.queue_free()
		await tree.process_frame


## SEL-01 (D111): si se selecciona con un clic y con un rectángulo sobre su centro en pantalla.
func _selectable(lab: Lab, soldier: Soldier) -> String:
	var point := lab.tactical_camera.camera.unproject_position(soldier.get_center())
	lab.selection.select_at(point, false)
	var by_click := lab.selection.selected_units().has(soldier)
	lab.selection.select_in_rect(Rect2(point - Vector2(20, 20), Vector2(40, 40)), false)
	var by_rect := lab.selection.selected_units().has(soldier)
	lab.selection.clear_selection()
	return "clic %s, rectángulo %s" % ["sí" if by_click else "no", "sí" if by_rect else "no"]


func skeleton_of(visual: SoldierVisual) -> Skeleton3D:
	return visual.find_child("Skeleton3D", true, false) as Skeleton3D


## VIS-02: tratado, se levanta (la caída al revés) y vuelve a las animaciones normales.
func _check_get_up(lab: Lab, soldier: Soldier, visual: SoldierVisual, player: AnimationPlayer) -> void:
	var max_gap := 0.0
	# La caída (1,25 s) y la entrada de la variación (0,3 s).
	for i in 120:
		await tree.physics_frame
		max_gap = maxf(max_gap, GroundMath.flat_distance(visual.hips_point(), soldier.global_position))
	# JUG-048 (D232): con ragdoll, sin pose tendida fija (ni su variación); el cuerpo se queda
	# quieto en el suelo, con la cadera cerca del nodo (SoldierVisual.HIPS_TETHER más lo que
	# resbala hasta pararse).
	var variation := visual.find_child("LyingPoseVariation", true, false) as LyingPoseVariation
	var body := visual.ragdoll()
	# JUG-049: el tronco cae del todo; se espera hasta 4 s más a que se quede quieto.
	for i in 240:
		if body == null or body.hips.linear_velocity.length() < 0.1:
			break
		await tree.physics_frame
		max_gap = maxf(max_gap, GroundMath.flat_distance(visual.hips_point(), soldier.global_position))
	check(body != null and not variation.active and body.hips.linear_velocity.length() < 0.1,
		"ART2-04: tras caer, tendido con ragdoll, sin la variación de la pose y quieto (%.2f m/s)" % [
			body.hips.linear_velocity.length() if body != null else -1.0])
	check(max_gap < 0.5 and visual.hips_point().y < 0.5,
		"ART2-04: la cadera queda cerca del nodo (máx. %.2f m) y en el suelo (%.2f m)" % [max_gap, visual.hips_point().y])
	# ART4-02 (D111): tendido sobre la espalda, no apoyado en las manos. Se mide la
	# articulación de la cadera, que está dentro de la pelvis, a unos 0,15 m de su cara inferior.
	# ART-012: la espalda horizontal del azul apoya primero las bolsas de la cintura:
	# Blender mide su cadera a 0,332 m, con vértices de Hips/Spine a 0–2 mm del suelo.
	# El rojo queda a 0,226 m. La inclinación se comprueba aparte en ART12-01:
	# la altura de la articulación por sí sola no detectaba la mochila imaginaria.
	var ground := soldier.global_position.y
	check(visual.hips_point().y - ground <= 0.36,
		"ART4-02: articulación de la cadera tendida a %.2f m del suelo" % (visual.hips_point().y - ground))
	# ART4-03: el fusil se soltó al caer y quedó en reposo en el suelo, con física.
	var prop := visual.weapon_prop()
	for i in 240:
		if prop.is_resting():
			break
		await tree.physics_frame
	var rifle_height := prop.global_position.y - ground
	check(prop.is_loose() and not prop.freeze and prop.is_resting() and rifle_height >= 0.0 and rifle_height <= 0.2,
		"ART4-03: fusil suelto y en reposo a %.2f m del suelo" % rifle_height)
	# VIS-03 (D105; JUG-048, D232): la pose tendida la da el ragdoll (ya no se espeja la mitad):
	# el pecho y la cabeza, apoyados en el suelo como la cadera.
	var model := visual.model_node()
	var head := (body.simulator.get_node("Physical_Head") as Node3D).global_position.y - ground if body != null else INF
	var chest := body.chest.global_position.y - ground if body != null else INF
	check(model.scale.x == 1.0 and chest < 0.35 and head < 0.35,
		"VIS-03: tendido con ragdoll, sin espejar; pecho a %.2f m y cabeza a %.2f m del suelo" % [chest, head])
	check(soldier.health.start_treatment("test").is_empty(), "VIS-02: empieza el tratamiento")
	for i in roundi(HealthComponent.TREATMENT_SECONDS * SimulationClock.TICKS_PER_SECOND) + 1:
		await tree.physics_frame
	check(soldier.health.complete_treatment() and soldier.is_capable() and not visual.is_lying(),
		"VIS-02: tratado, se levanta")
	await tree.process_frame
	check(player.assigned_animation == SoldierVisual.GET_UP_ANIMATION, "ART2-04: se levanta con «get_up» («%s»)" % player.assigned_animation)
	max_gap = 0.0
	var faded := false
	for i in 120:
		await tree.process_frame
		# JUG-048: primero el ragdoll se funde con `get_up` (RAGDOLL_FADE_SECONDS); desde ahí, la
		# animación sobre el nodo.
		faded = faded or visual.ragdoll() == null
		if player.assigned_animation == SoldierVisual.GET_UP_ANIMATION and visual.ragdoll() == null:
			max_gap = maxf(max_gap, GroundMath.flat_distance(visual.hips_point(), soldier.global_position))
	check(faded and max_gap < 0.15,
		"ART2-04: al levantarse, el ragdoll se quita y la cadera sigue sobre el nodo (máx. %.2f m)" % max_gap)
	# ART4-04, ART4-08 y REC-01 (D111, D112): camina hasta el fusil, que no se mueve hasta
	# que la mano lo toma, y lo recoge; mientras tanto la orden espera.
	soldier.move_to(soldier.global_position + Vector3(4, 0, 0))
	var rifle_start := prop.global_position
	var rifle_shift := 0.0
	var grab_gap := -1.0
	var animations: Dictionary = {}
	var phases: Dictionary = {}
	var always_held := true
	var frames := 0
	# SLG-03 (D114): de la mano al hombro, el fusil se mueve sin saltos (respecto al soldado).
	var steps := RifleSteps.new()
	while soldier.is_recovering() and frames < 600:
		await tree.physics_frame
		frames += 1
		if not prop.is_loose():
			steps.add(soldier, prop, "%s@%.2f %s" % [player.current_animation, player.current_animation_position, WeaponProp.State.keys()[prop.state]])
		phases[soldier.recovery.phase] = true
		animations[player.assigned_animation] = true
		if soldier.is_recovering():
			always_held = always_held and soldier.locomotion.held
		if prop.is_loose():
			rifle_shift = maxf(rifle_shift, prop.global_position.distance_to(rifle_start))
		elif grab_gap < 0.0:
			grab_gap = prop.grab_offset.origin.length()
	check(phases.has(SoldierRecovery.Phase.FETCHING) and animations.has(SoldierVisual.WALK_EMPTY_ANIMATION)
			and animations.has(SoldierVisual.PICKUP_ANIMATION),
		"ART4-08: se levanta, camina con las manos vacías hasta el fusil y lo recoge (%s)" % [animations.keys()])
	check(rifle_shift < 0.01 and grab_gap >= 0.0 and grab_gap <= 0.12,
		"ART4-08: el fusil no se mueve hasta que la mano lo toma (%.3f m) y la mano llega a él (%.2f m)" % [rifle_shift, grab_gap])
	check(not soldier.is_recovering() and always_held and soldier.locomotion.is_moving,
		"REC-01: mientras se recupera, la orden espera (%d ticks) y sigue en pie" % frames)
	for i in 30:
		if prop.is_held() and not visual.is_picking_up():
			break
		await tree.process_frame
	check(prop.is_held() and prop.freeze and not visual.is_picking_up(),
		"ART4-04: al terminar, el fusil vuelve a la mano")
	for i in 20:
		await tree.process_frame
		steps.add(soldier, prop, "%s@%.2f %s" % [player.current_animation, player.current_animation_position, WeaponProp.State.keys()[prop.state]])
	check(steps.frames > 60 and steps.max_step < RifleSteps.JUMP_DISTANCE and steps.max_turn < RifleSteps.JUMP_DEGREES,
		"SLG-03: del suelo al hombro sin saltos (%d fotogramas; máx. %.3f m y %.1f° por fotograma; peor: %s; saltos: %s)" % [
			steps.frames, steps.max_step, steps.max_turn, steps.worst, steps.jumps])
	# ART4-09 (D112): la trazadora sale de la boca del fusil. D148: el AK-24 azul mide 0,80 m,
	# así que su boca está a unos 0,40 m del centro (antes se pedía más de 0,4).
	var muzzle := soldier.visual_muzzle_point()
	var rifle_axis := prop.global_basis.z.normalized()
	check(muzzle.is_finite() and (muzzle - prop.global_position).dot(rifle_axis) > 0.35,
		"ART4-09: la boca está en el extremo delantero del fusil (%.2f m del centro)" % (muzzle - prop.global_position).dot(rifle_axis))
	var up_selectable := _selectable(lab, soldier)
	check(up_selectable == "clic sí, rectángulo sí", "SEL-01: tratado y en pie, se selecciona (%s)" % up_selectable)
	soldier.move_to(soldier.global_position + Vector3(4, 0, 0))
	# ART2-05: herido que camina, cojea.
	for i in 10:
		await tree.process_frame
	check(soldier.health.state == HealthComponent.State.WOUNDED_MOBILE and player.assigned_animation == &"wounded_walk",
		"ART2-05: herido caminando, «%s»" % player.assigned_animation)
	# ART3-02 (D108): de espaldas, su propia animación.
	soldier.locomotion.face_backward = true
	for i in 3:
		await tree.process_frame
	check(player.assigned_animation == &"walk_back", "ART3-02: de espaldas, «%s»" % player.assigned_animation)
	soldier.locomotion.face_backward = false
	soldier.stop()
	for i in 30:
		await tree.process_frame
	check(player.assigned_animation != SoldierVisual.DOWN_ANIMATION and soldier.collision_layer != 0,
		"VIS-02: de pie, con la animación «%s» y colisión" % player.assigned_animation)
	check(model.scale.x == 1.0 and model.position.is_zero_approx(), "VIS-03: de pie, sin espejar ni desplazar el modelo")
