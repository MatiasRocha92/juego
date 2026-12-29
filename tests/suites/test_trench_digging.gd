extends TestSuite

## JUG-119 (D311): los soldados cavan las trincheras trazadas; tras muchas explosiones la trinchera
## desaparece entre los cráteres.
## - DG-01: datos: el trabajo sube poco a poco y lo cavado por etapas de DIG_STEP; lo hecho y lo que queda.
## - DG-02: una trinchera planeada sin empezar no tiene cuerpo ni recorta el terreno: solo su banda.
## - DG-03 (D313): de tres soldados la cava uno solo (el más cercano) y los otros dos reciben orden de tomar
##   posiciones en la cobertura; la obra dura job_seconds(largo); la geometría se rehace por etapas; al final
##   queda libre, junto al borde. DG-08: entre 3 y 5 s según el largo.
## - DG-04: pausa: con una orden del jugador el que cava deja la obra; lo cavado se queda y otro la sigue;
##   suprimido también la deja.
## - DG-05: cancelar (Supr): los trabajadores quedan libres, lo planeado sin empezar desaparece y lo cavado
##   se queda; Supr otra vez la borra.
## - DG-07: una orden autónoma pasajera (apartarse) solo pausa la obra; después vuelve a cavar.
## - DG-06: explosiones repetidas al lado de una trinchera: las tiras más castigadas desaparecen, allí queda
##   un cráter de suelo removido (el terreno baja) y el soldado que estaba en el fondo queda sobre el suelo;
##   con todas desaparecidas, la trinchera se quita.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_KG: float = 10.8
const DIG_TIMEOUT_FRAMES: int = 60 * 160


func run() -> void:
	_check_data()
	MapLab.pending_map = MapLab.crater_lab_map()
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	_check_planned(lab)
	await _check_digging(lab)
	await _check_pause(lab)
	await _check_cancel(lab)
	await _check_obliteration(lab)
	await h.dispose()


func _check_data() -> void:
	var trench := Trench.create("T", PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0)]))
	var k := 10
	trench.dig(k, 0.2)
	var first := trench.dug[k]
	trench.dig(k, 0.15)
	var second := trench.dug[k]
	var revision := trench.revision
	trench.dig(k, 5.0)
	var full := trench.dug[k]
	var fraction := trench.done_fraction()
	check(is_zero_approx(first) and is_equal_approx(second, Trench.DIG_STEP) and revision == 1 and is_equal_approx(full, Trench.DEPTH)
			and trench.is_section_done(k) and trench.remaining_sections() == trench.section_count() - 1 and fraction > 0.0 and fraction < 0.1,
		"DG-01: tras 0,2 m de trabajo lo cavado es %.2f; tras 0,35 m, %.2f (una etapa, revisión %d); al final %.2f; hecho %.0f %%, quedan %d de %d tiras" % [
			first, second, revision, full, fraction * 100.0, trench.remaining_sections(), trench.section_count()])
	trench.dig(3, 0.1)
	trench.wear[4] = 1.5
	trench.gone[5] = 1
	var copy := Trench.from_dict(trench.to_dict())
	var saved := is_equal_approx(copy.progress[3], 0.1) and is_zero_approx(copy.dug[3]) and is_equal_approx(copy.wear[4], 1.5) 		and copy.gone[5] == 1 and is_equal_approx(copy.dug[k], Trench.DEPTH)
	check(saved, "DG-01b: guardar y cargar conserva el trabajo a medias, el desgaste y las tiras desaparecidas %s" % saved)


func _check_planned(lab: MapLab) -> void:
	var cuts := lab.terrain.cutouts.size()
	var trench := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(-10, 0, 40)), lab.map.on_ground(Vector3(-4, 0, 40))]))
	lab.trenches.mark_dirty(trench)
	lab.trenches.rebuild(trench)
	lab.trenches._apply_cutouts()
	var planned := lab.trenches.body_of(trench) == null and lab.trenches.plan_view_of(trench) != null and lab.terrain.cutouts.size() == cuts
	lab.trenches.remove_trench(trench)
	check(planned and lab.trenches.plan_view_of(trench) == null,
		"DG-02: planeada sin empezar: sin cuerpo %s, con banda %s, recortes %d -> %d" % [
			lab.trenches.body_of(trench) == null, planned, cuts, lab.terrain.cutouts.size()])


func _diggers(lab: MapLab, count: int) -> Array[Soldier]:
	var out: Array[Soldier] = []
	for soldier in lab.player_units:
		if out.size() < count and soldier.is_capable():
			out.append(soldier)
	return out


func _check_digging(lab: MapLab) -> void:
	var seconds_ok := is_equal_approx(TrenchDigging.job_seconds(3.0), 3.0) and is_equal_approx(TrenchDigging.job_seconds(12.5), 4.0) \
		and is_equal_approx(TrenchDigging.job_seconds(40.0), 5.0)
	check(seconds_ok, "DG-08: obra de 3 m: %.1f s; de 12,5 m: %.1f s; de 40 m: %.1f s (entre 3 y 5 según el largo)" % [
		TrenchDigging.job_seconds(3.0), TrenchDigging.job_seconds(12.5), TrenchDigging.job_seconds(40.0)])
	var trench := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(0, 0, 24)), lab.map.on_ground(Vector3(8, 0, 24))]))
	lab.trenches.mark_dirty(trench)
	var squad := _diggers(lab, 3)
	var finished: Array[bool] = [false]
	var on_finished := func(done: Trench) -> void:
		if done == trench:
			finished[0] = true
	lab.digging.job_finished.connect(on_finished)
	var job := lab.digging.assign(trench, squad)
	var digger_id: String = job["digger"]
	var guards: Array = job["guards"]
	var guarding := 0
	for entity_id: String in guards:
		if lab.dispatcher.order_kind(entity_id) == "OCCUPY_COVER_LINE" or lab.dispatcher.has_player_order(entity_id):
			guarding += 1
	var digger: Soldier = null
	for soldier in squad:
		if soldier.entity_id == digger_id:
			digger = soldier
	# Lo que tiene que recorrer hasta el borde: corriendo (6 m/s) más arrancar y frenar, como mucho.
	var walk := GroundMath.flat_distance(digger.global_position, lab.digging._edge_point(trench, digger.global_position))
	var start_limit := walk / 4.0 + 1.0
	var rebuilds_before := lab.trenches.rebuilds
	var dig_start := -1
	var frames := 0
	for frame in DIG_TIMEOUT_FRAMES:
		await tree.physics_frame
		frames += 1
		if dig_start < 0 and lab.digging.is_digging(digger_id):
			dig_start = frames
		if finished[0]:
			break
	lab.digging.job_finished.disconnect(on_finished)
	var dig_seconds := (frames - dig_start) / 60.0 if dig_start >= 0 else -1.0
	for frame in 30:
		await tree.physics_frame
	var rebuilt := lab.trenches.rebuilds - rebuilds_before
	var feet := digger.global_position if digger != null else Vector3.ZERO
	var space := lab.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 3.0, feet + Vector3.DOWN * 3.0, 1))
	# Cava desde el borde, de pie en el suelo (no dentro de la zanja que cava).
	var edge := GroundMath.flat_distance(feet, lab.digging._edge_point(trench, feet))
	var in_floor := digger != null and not hit.is_empty() and absf(feet.y - (hit["position"] as Vector3).y) < 0.15 and edge < 1.2
	var expected := TrenchDigging.job_seconds(trench.length)
	check(digger != null and guards.size() == 2 and guarding == 2 and finished[0] and trench.remaining_sections() == 0
			and absf(dig_seconds - expected) < 0.3 and rebuilt < 12 * TrenchChunk.count_of(trench) and in_floor and lab.digging.workers_of(trench).is_empty()
			and dig_start >= 0 and dig_start / 60.0 < start_limit,
		("DG-03: empieza a cavar a los %.1f s (a %.1f m del borde; límite %.1f s); " % [dig_start / 60.0, walk, start_limit]) + "la cava %s solo; %d de guardia (con orden de cobertura %d); terminada %s: %.1f s cavando (esperado %.1f s para %.1f m); geometría rehecha %d veces; junto al borde, en el suelo %s" % [
			digger_id, guards.size(), guarding, finished[0], dig_seconds, expected, trench.length, rebuilt, in_floor])
	lab.trenches.remove_trench(trench)
	await _settle(lab)


## Que todos dejen sus órdenes y vuelvan a estar parados.
func _settle(lab: MapLab) -> void:
	for soldier in lab.player_units:
		var stop := lab.dispatcher.create_command(Command.Kind.STOP, CommandInput.ISSUER_ID, soldier.faction_id,
			[soldier.entity_id] as Array[String], soldier.global_position)
		lab.dispatcher.submit(stop)
	for frame in 30:
		await tree.physics_frame


func _wait_digging(lab: MapLab, entity_id: String, trench: Trench) -> bool:
	for frame in 60 * 20:
		await tree.physics_frame
		if lab.digging.is_digging(entity_id) and trench.done_fraction() > 0.05:
			return true
	return false


func _check_pause(lab: MapLab) -> void:
	var trench := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(-8, 0, 24)), lab.map.on_ground(Vector3(4, 0, 24))]))
	lab.trenches.mark_dirty(trench)
	var first := lab.player_units[0]
	lab.digging.assign(trench, [first] as Array[Soldier])
	var started := await _wait_digging(lab, first.entity_id, trench)
	# El jugador le manda moverse: deja la obra.
	var order := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, first.faction_id,
		[first.entity_id] as Array[String], lab.map.on_ground(Vector3(-5, 0, 32)))
	lab.dispatcher.submit(order)
	for frame in 3:
		await tree.physics_frame
	var left_order := not lab.digging.is_working(first.entity_id) and lab.digging.digger_of(trench).is_empty()
	var done_before := trench.done_fraction()
	# Otro la sigue y lo suprimen: la deja también.
	var second := lab.player_units[1]
	lab.digging.assign(trench, [second] as Array[Soldier])
	var started2 := await _wait_digging(lab, second.entity_id, trench)
	var kept := trench.done_fraction() >= done_before and done_before > 0.0
	second.suppression.level = SuppressionState.Level.SUPPRESSED
	for frame in 3:
		await tree.physics_frame
	var left_suppressed := not lab.digging.is_working(second.entity_id)
	second.suppression.level = SuppressionState.Level.NONE
	var mid := trench.done_fraction()
	# Un tercero la sigue; una orden autónoma pasajera solo le pausa y luego vuelve.
	var third := lab.player_units[2]
	lab.digging.assign(trench, [third] as Array[Soldier])
	await _wait_digging(lab, third.entity_id, trench)
	var nudge := lab.dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID, third.faction_id,
		[third.entity_id] as Array[String], lab.map.on_ground(Vector3(-5, 0, 30)))
	lab.dispatcher.submit(nudge)
	for frame in 3:
		await tree.physics_frame
	var paused := lab.digging.is_working(third.entity_id) and not lab.digging.is_digging(third.entity_id)
	var resumed := false
	for frame in 60 * 20:
		await tree.physics_frame
		if lab.digging.is_digging(third.entity_id) or trench.remaining_sections() == 0:
			resumed = true
			break
	check(started and left_order and started2 and kept and left_suppressed,
		"DG-04: con orden del jugador deja la obra %s; hecho %.0f %% se queda y otro la sigue %s; suprimido la deja %s (%.0f %% hecho)" % [
			left_order, done_before * 100.0, kept, left_suppressed, mid * 100.0])
	check(paused and resumed, "DG-07: una orden autónoma solo pausa la obra %s y después vuelve a cavar %s" % [paused, resumed])
	lab.digging.cancel(trench)
	lab.trenches.remove_trench(trench)
	await _settle(lab)


func _check_cancel(lab: MapLab) -> void:
	var trench := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(-8, 0, 18)), lab.map.on_ground(Vector3(4, 0, 18))]))
	lab.trenches.mark_dirty(trench)
	for k in 6:
		trench.dig(k, Trench.DEPTH)
	var workers := _diggers(lab, 1)
	lab.digging.assign(trench, workers)
	for frame in 30:
		await tree.physics_frame
	var first := lab.delete_trench(trench)
	for frame in 3:
		await tree.physics_frame
	var planned := 0
	for k in trench.section_count():
		if trench.is_section_planned(k):
			planned += 1
	var kept := lab.trenches.trenches.has(trench) and lab.trenches.body_of(trench) != null and trench.is_section_open(3)
	var free := lab.digging.workers_of(trench).is_empty()
	var second := lab.delete_trench(trench)
	for frame in 3:
		await tree.physics_frame
	var removed := not lab.trenches.trenches.has(trench)
	check(free and planned == 0 and kept and removed,
		"DG-05: «%s»: trabajadores libres %s, planeadas que quedan %d, lo cavado sigue %s; «%s»: quitada %s" % [first, free, planned, kept, second, removed])


func _check_obliteration(lab: MapLab) -> void:
	var trench := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(10, 0, 36)), lab.map.on_ground(Vector3(18, 0, 36))]))
	trench.dig_all()
	lab.trenches.mark_dirty(trench)
	for frame in 5:
		await tree.physics_frame
	var middle := trench.section_count() / 2
	var center := trench.point_at(trench.section_distance(middle))
	var ground_before := lab.map.height_at(center)
	var soldier := lab.player_units[3]
	soldier.global_position = Vector3(center.x, ground_before - Trench.DEPTH + 0.02, center.z)
	soldier.ground_changed()
	for frame in 5:
		await tree.physics_frame
	var craters_before := lab.craters.crater_count
	var beside := lab.map.on_ground(center + Vector3(0, 0, 2.0))
	var hits := 0
	while trench.gone[middle] == 0 and hits < 6:
		lab.trenches.collapse_at(beside, ARTILLERY_KG)
		hits += 1
	for frame in 5:
		await tree.physics_frame
	var gone := trench.gone[middle] != 0 and lab.trenches.sections_destroyed > 0
	var crater := lab.craters.crater_count > craters_before and lab.map.height_at(center) < ground_before - 0.1
	var lifted := soldier.global_position.y > lab.map.height_at(soldier.global_position) - 0.3
	var no_cut := lab.trenches.trench_at(center) == null or not MapTerrain.in_cutout(lab.terrain.cutouts, center)
	# Más explosiones por toda la trinchera hasta que no queda nada (también lo planeado al lado).
	var plan := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(11, 0, 39.5)), lab.map.on_ground(Vector3(17, 0, 39.5))]))
	lab.trenches.mark_dirty(plan)
	var destroyed: Array[bool] = [false]
	var on_destroyed := func(done: Trench) -> void:
		if done == trench:
			destroyed[0] = true
	lab.trenches.trench_destroyed.connect(on_destroyed)
	for round in 6:
		for x in [10.5, 12.5, 14.5, 16.5, 17.5]:
			lab.trenches.collapse_at(lab.map.on_ground(Vector3(x, 0, 38)), ARTILLERY_KG)
		for frame in 3:
			await tree.physics_frame
		if destroyed[0] and not lab.trenches.trenches.has(plan):
			break
	for frame in 5:
		await tree.physics_frame
	lab.trenches.trench_destroyed.disconnect(on_destroyed)
	var plan_gone := not lab.trenches.trenches.has(plan)
	if not plan_gone:
		lab.trenches.remove_trench(plan)
	check(gone and crater and lifted and no_cut and destroyed[0] and not lab.trenches.trenches.has(trench) and plan_gone,
		"DG-06: la tira del medio desaparece tras %d explosiones %s; cráter de suelo removido (suelo %.2f -> %.2f) %s; el soldado del fondo queda sobre el suelo %s; sin recorte allí %s; trinchera quitada al final %s; la planeada al lado también %s" % [
			hits, gone, ground_before, lab.map.height_at(center), crater, lifted, no_cut, destroyed[0], plan_gone])
