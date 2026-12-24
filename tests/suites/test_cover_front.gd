extends TestSuite

## RTS-020 (D123): el avance por saltos se cubre del frente del avance, la línea de cobertura
## sin amenazas conocidas también (de la marcha), la vista previa con Ctrl muestra los mismos
## puestos que la orden, y la orden de atención del jugador manda al que llega antes y acepta
## el clic sobre todo el cuerpo (también estabilizado).

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const LAB_MEDICAL_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const FATAL_DAMAGE: float = 10000.0
## Del lado de A (z ≈ −19) hacia el norte de tierra de nadie, pasando por sus coberturas.
const ADVANCE_TARGET: Vector3 = Vector3(0, 0, 8)
const ADVANCE_TIMEOUT_FRAMES: int = 60 * 90
## Los sacos terreros del oeste de A (centro (−9, −12)), por delante de A.
const SANDBAGS_POINT: Vector3 = Vector3(-9, 0, -12)

var _h: LabHarness
var _lab: Lab
## TAKE_COVER del avance: [[candidate_id, ...] por salto].
var _bound_posts: Array = []
## Puestos del salto final (D127), del lado del clic.
var _final_posts: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	_lab = await _h.open()
	await _clear_field()
	await _check_cover_line()
	await _h.close_lab()
	_lab = await _h.open()
	await _clear_field()
	await _check_bounds()
	await _h.close_lab()
	_lab = await _h.open()
	await _clear_field()
	await _check_ballistics()
	await _h.close_lab()
	_lab = await _h.open()
	await _clear_field()
	await _check_click_on_cover()
	await _h.close_lab()
	_lab = await _h.open()
	await _clear_field()
	await _check_continuous_line()
	await _h.close_lab()
	_lab = await _h.open()
	await _clear_field()
	await _check_reaction()
	await _h.close_lab()
	_lab = await _h.open()
	await _clear_field()
	await _check_direct_leg()
	await _h.close_lab()
	for check_step: Callable in [_check_covering_fire, _check_hold_under_fire, _check_low_profile]:
		_lab = await _h.open()
		await _clear_field()
		await check_step.call()
		await _h.close_lab()
	await _h.dispose()

	_h = LabHarness.new(tree, LAB_MEDICAL_SCENE)
	_lab = await _h.open()
	await _check_aid_order()
	await _h.close_lab()
	await _h.dispose()


## Sin rojos y sin nada recordado: el frente es solo el de la orden.
func _clear_field() -> void:
	for unit in _lab.units:
		if unit.faction_id == LabField.HOSTILE_FACTION_ID:
			_lab.damage.apply(_lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal",
				FATAL_DAMAGE, _lab.clock.tick))
	await _h.wait_physics(2)
	for unit in _blues():
		for record in unit.memory.records():
			unit.memory.forget(record.key)
		unit.memory.clear_contact()


func _blues() -> Array[Soldier]:
	var blues: Array[Soldier] = []
	for unit in _lab.units:
		if unit.faction_id == Lab.FACTION_ID and unit.is_capable():
			blues.append(unit)
	return blues


func _faces(candidate_ids: Array, front: Vector3) -> String:
	var wrong := PackedStringArray()
	for candidate_id: String in candidate_ids:
		var candidate := _lab.cover.get_candidate(candidate_id)
		if candidate == null or not SquadController.faces_front(candidate, front):
			wrong.append("%s %s" % [candidate_id, candidate.normal if candidate != null else Vector3.INF])
	return ", ".join(wrong)


# --- CF-01 y CF-03: el jugador elige el lado de la cobertura (D126) y la vista previa -------------

func _check_cover_line() -> void:
	var blues := _blues()
	_lab.cover_preview.show_plan(CoverPreview.Mode.COVER_LINE, blues, SANDBAGS_POINT)
	var preview: Dictionary = _lab.cover_preview.shown.duplicate()
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.OCCUPY_COVER_LINE, _h.ids_of(blues), SANDBAGS_POINT))
	var same := preview.size() == result.destination_by_actor.size() and not preview.is_empty()
	for actor_id: String in preview:
		same = same and result.destination_by_actor.has(actor_id) \
			and GroundMath.flat_distance(preview[actor_id], result.destination_by_actor[actor_id]) < 0.05
	check(same, "CF-03: la vista previa muestra los mismos sitios que la orden (%d / %d)" % [
		preview.size(), result.destination_by_actor.size()])
	check(CoverPreview.mode_for(true, false, false, false) == CoverPreview.Mode.COVER_LINE
			and CoverPreview.mode_for(false, false, false, true) == CoverPreview.Mode.BOUNDS
			and CoverPreview.mode_for(false, false, true, true) == CoverPreview.Mode.BOUNDS
			and CoverPreview.mode_for(false, false, false, false) == CoverPreview.Mode.NONE
			and CoverPreview.mode_for(true, true, true, true) == CoverPreview.Mode.NONE,
		"CF-03: Ctrl = línea; en modo táctico, avance (también junto a cobertura); si no, línea junto a cobertura; Alt, nada")
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, _h.ids_of(blues)))
	# Los dos lados de la pared larga del este, también el que da al enemigo conocido (al norte).
	for unit in blues:
		unit.memory.observe("B-FAKE", Vector3(14, 0, 10), _lab.clock.tick)
	var sides := PackedStringArray()
	var all_ok := true
	for side: float in [1.0, -1.0]:
		var point := Vector3(14, 0, -25.0 + side * 1.4)
		var plan := _lab.squad.plan_cover_line(blues, point)
		var on_side := 0
		for actor_id: String in plan.assignments:
			var candidate := _lab.cover.get_candidate(plan.post_of(actor_id))
			on_side += 1 if candidate.owner_id == "SouthMainWallEast" and candidate.normal.z * side > 0.9 else 0
		sides.append("%s: %d de %d" % ["norte (enemigo)" if side > 0.0 else "sur", on_side, plan.assignments.size()])
		all_ok = all_ok and plan.assignments.size() == blues.size() and on_side == blues.size()
	check(all_ok, "CF-01: el jugador elige el lado: todos en la cara donde hizo clic, aunque dé al enemigo (%s)" % ", ".join(sides))
	for unit in blues:
		unit.memory.forget("B-FAKE")


# --- CF-02 y CF-03: avance por saltos con frente -----------------------------------------------------

func _check_bounds() -> void:
	var blues := _blues()
	var front := BoundingAdvance.front_of(blues, ADVANCE_TARGET)
	var first := _lab.bounds.plan_first_bound(blues, ADVANCE_TARGET)
	check(_lab.bounds.needs_rally(blues, front), "CF-06: al empezar, en campo abierto, hay que reagruparse")
	var preview_posts: Array[String] = []
	for actor_id: String in first.assignments:
		preview_posts.append(first.post_of(actor_id))
	preview_posts.sort()
	# D127: ningún sitio del reagrupamiento queda más atrás que MAX_RALLY_RETREAT.
	var centroid := Vector3.ZERO
	for unit in blues:
		centroid += unit.global_position / blues.size()
	var remaining := GroundMath.flat_distance(centroid, ADVANCE_TARGET)
	var worst := 0.0
	for actor_id: String in first.assignments:
		var candidate := _lab.cover.get_candidate(first.post_of(actor_id))
		worst = maxf(worst, GroundMath.flat_distance(candidate.position, ADVANCE_TARGET) - remaining)
	check(worst <= SquadController.MAX_RALLY_RETREAT + 0.01,
		"CF-06: el reagrupamiento no retrocede más de %.0f m (%.1f m)" % [SquadController.MAX_RALLY_RETREAT, worst])
	_bound_posts.clear()
	_final_posts.clear()
	var wrong_posts := PackedStringArray()
	var on_resolved := func(result: CommandResult) -> void:
		if result.issuer_id != Command.SQUAD_ISSUER_ID or result.kind != "TAKE_COVER" or result.accepted_actor_ids.is_empty():
			return
		# Las órdenes del reagrupamiento (D124) y de cada salto se dan antes de contarlos.
		var bound := _lab.bounds.rally_count + _lab.bounds.bound_count + 1
		while _bound_posts.size() < bound:
			_bound_posts.append([])
		# D127: el salto final junto a una cobertura va al lado del clic, no al del frente.
		if _lab.bounds.is_final_bound(result.accepted_actor_ids[0]) and _lab.command_input.squad_controller.is_near_cover(ADVANCE_TARGET):
			_final_posts.append(result.target_entity_id)
		else:
			(_bound_posts[bound - 1] as Array).append(result.target_entity_id)
			# Se juzga al asignarlo: los sitios generados que se dejan se borran después (D095).
			var wrong := _faces([result.target_entity_id], front)
			if not wrong.is_empty():
				wrong_posts.append(wrong)
	_lab.dispatcher.command_resolved.connect(on_resolved)
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ADVANCE_BY_BOUNDS, _h.ids_of(blues), ADVANCE_TARGET))
	check(result.accepted_actor_ids.size() == blues.size(), "CF-02: el avance se acepta (%s)" % [result.reason_by_actor])
	var frames := 0
	while frames < ADVANCE_TIMEOUT_FRAMES and not _lab.bounds.advance_of(blues[0].entity_id).is_empty():
		await _h.wait_physics(30)
		frames += 30
	_lab.dispatcher.command_resolved.disconnect(on_resolved)
	var all_posts: Array = []
	for bound: Array in _bound_posts:
		all_posts.append_array(bound)
	check(_bound_posts.size() >= 3 and not all_posts.is_empty() and wrong_posts.is_empty(),
		"CF-02: %d saltos, todos a puestos que cubren hacia el destino (mal: %s)" % [_bound_posts.size(), ", ".join(wrong_posts)])
	var first_bound: Array[String] = []
	if not _bound_posts.is_empty():
		first_bound.assign(_bound_posts[0])
	first_bound.sort()
	check(not preview_posts.is_empty() and preview_posts == first_bound,
		"CF-03: la vista previa con Ctrl + Alt es el primer salto (%s / %s)" % [preview_posts, first_bound])
	check(_lab.bounds.rally_count == 1 and first_bound.size() == blues.size(),
		"CF-06: desde campo abierto, primero corren todos juntos a una cobertura (%d reagrupamiento, %d puestos)" % [
			_lab.bounds.rally_count, first_bound.size()])
	# D126: sin cobertura del frente junto al destino, el último tramo va directo: llegar al
	# punto también vale.
	var in_cover := 0
	for unit in blues:
		var held := _lab.cover.held_by(unit.entity_id)
		if held != null and _lab.cover.is_in_cover(unit) and (SquadController.faces_front(held, front) or _final_posts.has(held.candidate_id)):
			in_cover += 1
		elif _lab.bounds.direct_count > 0 and GroundMath.flat_distance(unit.global_position, ADVANCE_TARGET) <= BoundingAdvance.DIRECT_ARRIVE_DISTANCE:
			in_cover += 1
	var where := PackedStringArray()
	for unit in blues:
		var held := _lab.cover.held_by(unit.entity_id)
		where.append("%s %s %s %s" % [unit.entity_id, held.candidate_id if held != null else "-", _lab.cover.is_in_cover(unit), unit.global_position])
	check(in_cover >= blues.size() - 1, "CF-02: al terminar, %d de %d a cubierto del frente, en la línea del destino o en él (%s)" % [in_cover, blues.size(), ", ".join(where)])


# --- CF-04 y CF-05: la orden de atención del jugador -------------------------------------------------

func _check_aid_order() -> void:
	for squad in _lab.squads.squads_of(Lab.FACTION_ID):
		_lab.squads.set_rescue_policy(squad.squad_id, Squad.RescuePolicy.MANUAL)
	var victim := _lab.registry.get_entity("A-SOL-06") as Soldier
	var far := _lab.registry.get_entity("A-SOL-01") as Soldier
	var near := _lab.registry.get_entity("A-SOL-05") as Soldier
	_lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	await _h.wait_physics(2)
	var ids: Array[String] = [far.entity_id, near.entity_id]
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.TREAT, ids, victim.global_position, victim.entity_id))
	check(result.accepted_actor_ids == ([near.entity_id] as Array[String])
			and result.reason_by_actor.get(far.entity_id, "") == CasualtyCare.SINGLE_RESCUER % near.entity_id,
		"CF-04: con dos seleccionados va el más cercano, no el de ID más bajo (%s; %s)" % [
			result.accepted_actor_ids, result.reason_by_actor])

	# De cerca, un clic sobre la cabeza o los pies del cuerpo cuenta como clic sobre él.
	var camera := _lab.tactical_camera.camera
	_lab.tactical_camera.center_on(victim.global_position)
	_lab.tactical_camera.distance = TacticalCamera.MIN_DISTANCE
	await _h.wait_physics(2)
	var input := _lab.command_input
	var off_body := camera.unproject_position(victim.global_position + camera.global_basis.x * 0.9)
	check(input._pick_casualty(off_body) == victim, "CF-05: con zoom, el clic a 0,9 m del centro del cuerpo lo elige")
	var away := camera.unproject_position(victim.global_position + camera.global_basis.x * 2.5)
	check(input._pick_casualty(away) == null, "CF-05: a 2,5 m, no")
	var waited := 0
	while victim.health.state != HealthComponent.State.STABILIZED and victim.health.state != HealthComponent.State.WOUNDED_MOBILE \
			and waited < 60 * 20:
		await _h.wait_physics(10)
		waited += 10
	check(victim.health.state in [HealthComponent.State.STABILIZED, HealthComponent.State.WOUNDED_MOBILE],
		"CF-04: el enviado lo atiende (%s)" % victim.health.describe())
	_lab.tactical_camera.distance = TacticalCamera.DEFAULT_DISTANCE


# --- CF-07: balística detrás de la pared (D124): la distancia a la pared no cambia la protección ---

## Disparos de `shooter` a `target` con su dispersión real, sin daño: [impactos, en la cabeza].
func _volley(shooter: Soldier, target: Soldier, shots: int) -> Array[int]:
	var space := shooter.get_world_3d().direct_space_state
	var aim := shooter.fire_control.aim_point_for(target)
	var origin := shooter.get_muzzle_point()
	var spread := shooter.fire_control.weapon.definition.spread_degrees * shooter.posture.spread_factor()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var hits: Array[int] = [0, 0]
	for i in shots:
		var direction := LineOfFire.spread_direction((aim - origin).normalized(), spread, rng)
		var hit := LineOfFire.cast(space, origin, origin + direction * 200.0, [shooter.get_rid()] as Array[RID])
		if not hit.is_empty() and hit["collider"] == target:
			hits[0] += 1
			hits[1] += 1 if FireControl.hit_zone_of(target, hit["position"]) == "head" else 0
	return hits


func _place(unit: Soldier, position: Vector3, stance: Posture.Stance) -> void:
	unit.global_position = position
	unit.posture.target_stance = stance
	unit.posture._apply(stance)


func _check_ballistics() -> void:
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	var blue := _blues()[0]
	# Los rojos están muertos (`_clear_field`): uno nuevo, a 30 m al norte de la pared.
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, Vector3(-14, 0, 5), Vector3.FORWARD)
	var results := PackedStringArray()
	var mid_ok := true
	for gap in [0.2, 1.2, 2.5]:
		# Pared media de 1,3 m (cara sur en z = −25,3): agachado, de 20 cm a 2,5 m de ella.
		_place(blue, Vector3(-14, 0, -25.3 - Soldier.BODY_RADIUS - gap), Posture.Stance.CROUCHED)
		_place(red, Vector3(-14, 0, 5), Posture.Stance.STANDING)
		await _h.wait_physics(2)
		var hits := _volley(red, blue, 400)
		mid_ok = mid_ok and hits[0] <= 2
		results.append("media, a %.1f m: %d" % [gap, hits[0]])
	check(mid_ok, "CF-07: agachado tras la pared de 1,3 m no le dan, pegado o a 2,5 m (de 400: %s)" % ", ".join(results))
	_place(blue, Vector3(-9, 0, -12.4 - Soldier.BODY_RADIUS - 1.2), Posture.Stance.PRONE)
	_place(red, Vector3(-9, 0, 18), Posture.Stance.STANDING)
	await _h.wait_physics(2)
	var prone := _volley(red, blue, 400)
	_place(blue, blue.global_position, Posture.Stance.CROUCHED)
	await _h.wait_physics(2)
	var crouched := _volley(red, blue, 400)
	check(prone[0] == 0 and crouched[0] > 0 and crouched[1] * 10 >= crouched[0] * 8,
		"CF-07: tras sacos de 1,0 m, tendido no le dan (%d) y agachado asoma la cabeza (%d impactos, %d en la cabeza)" % [
			prone[0], crouched[0], crouched[1]])


# --- CF-08: clic derecho junto a una cobertura, sin teclas (D124) ------------------------------------

func _check_click_on_cover() -> void:
	var blues := _blues()
	_lab.selection.select_squad(_lab.squads.squads_of(Lab.FACTION_ID)[0], false)
	# JUG-038 (D221): sin teclas, junto a una cobertura (o dentro de una casa) es agruparse.
	check(CoverPreview.mode_for(false, false, true, false) == CoverPreview.Mode.GATHER
			and CoverPreview.mode_for(false, false, false, false, true) == CoverPreview.Mode.GATHER
			and CoverPreview.mode_for(false, false, false, false) == CoverPreview.Mode.NONE
			and CoverPreview.mode_for(false, true, true, false) == CoverPreview.Mode.NONE,
		"CF-08: sin teclas, la vista previa (de agruparse) sale solo junto a una cobertura o dentro de una casa")
	check(_lab.squad.is_near_cover(SANDBAGS_POINT + Vector3(0, 0, -1.5)) and not _lab.squad.is_near_cover(Vector3(0, 0, -15)),
		"CF-08: junto a los sacos es «sobre una cobertura»; en campo abierto, no")
	_lab.tactical_camera.center_on(SANDBAGS_POINT)
	await _h.wait_physics(2)
	var before := _lab.dispatcher.history.size()
	_h.click(_h.screen_of(SANDBAGS_POINT + Vector3(0, 0, -1.5)), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(3)
	var kinds := PackedStringArray()
	var near_bags := true
	for result in _lab.dispatcher.history.slice(before):
		kinds.append(result.kind)
		for actor_id: String in result.destination_by_actor:
			near_bags = near_bags and _lab.cover.is_near_surface(result.destination_by_actor[actor_id], SquadController.COVER_SNAP_RADIUS)
	check(kinds.has("MOVE") and not kinds.has("OCCUPY_COVER_LINE") and near_bags,
		"CF-08: clic derecho junto a los sacos = agruparse junto a ellos sin tomar puesto (%s, junto a los sacos: %s)" % [", ".join(kinds), near_bags])
	before = _lab.dispatcher.history.size()
	_h.click(_h.screen_of(Vector3(-3, 0, -15)), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(3)
	kinds.clear()
	for result in _lab.dispatcher.history.slice(before):
		kinds.append(result.kind)
	check(kinds.has("MOVE") and not kinds.has("OCCUPY_COVER_LINE"),
		"CF-08: en campo abierto, mover (%s)" % ", ".join(kinds))
	# D126: con el avance táctico del escuadrón, el mismo clic es un avance por saltos.
	var squad := _lab.squads.squads_of(Lab.FACTION_ID)[0]
	_lab.squad_panel.toggle_advance(squad.squad_id)
	before = _lab.dispatcher.history.size()
	_h.click(_h.screen_of(Vector3(-3, 0, -15)), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(3)
	kinds.clear()
	for result in _lab.dispatcher.history.slice(before):
		kinds.append(result.kind)
	check(squad.tactical_advance and kinds.has("ADVANCE_BY_BOUNDS") and not kinds.has("MOVE"),
		"CF-08: con «Avance: táctico», el clic en el suelo avanza por saltos (%s)" % ", ".join(kinds))
	_lab.squad_panel.toggle_advance(squad.squad_id)
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, _h.ids_of(blues)))


# --- CF-09: cobertura continua (D125): la línea se agrupa donde se hace clic ------------------------

func _check_continuous_line() -> void:
	var blues := _blues()
	var centers: Array[float] = []
	var spreads := PackedStringArray()
	var near := true
	for x in [11.5, 16.5]:
		var point := Vector3(x, 0, -23.6)
		# Al norte de la pared, de frente a ella: la marcha va hacia el sur.
		for i in blues.size():
			_place(blues[i], Vector3(x - 1.5 + i * 0.6, 0, -19.0), Posture.Stance.STANDING)
		await _h.wait_physics(2)
		var plan := _lab.squad.plan_cover_line(blues, point)
		var mean := 0.0
		var wall_only := true
		for evaluation: CoverEvaluation in plan.assignments.values():
			var candidate := _lab.cover.get_candidate(evaluation.candidate_id)
			mean += candidate.position.x / plan.assignments.size()
			wall_only = wall_only and candidate.owner_id == "SouthMainWallEast"
		centers.append(mean)
		spreads.append("x %.1f → media %.2f (%d, %s)" % [x, mean, plan.assignments.size(), "pared" if wall_only else "otras"])
		near = near and plan.assignments.size() == blues.size() and wall_only and absf(mean - x) <= 1.5
	check(near and absf(centers[1] - centers[0]) >= 3.0,
		"CF-09: en la misma pared, la línea se agrupa en torno al clic, no en puestos fijos (%s)" % "; ".join(spreads))


# --- CF-10: en el avance táctico, el enemigo por un flanco los pone a cubierto de él (D126) -------

## Avance hacia el este, por detrás de la línea principal; el enemigo aparece al norte.
const FLANK_ADVANCE_TARGET: Vector3 = Vector3(34, 0, -20)
const FLANK_THREAT: Vector3 = Vector3(8, 0, 20)

func _check_reaction() -> void:
	var blues := _blues()
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ADVANCE_BY_BOUNDS, _h.ids_of(blues), FLANK_ADVANCE_TARGET))
	check(result.accepted_actor_ids.size() == blues.size(), "CF-10: el avance se acepta (%s)" % [result.reason_by_actor])
	await _h.wait_physics(60 * 3)
	# Disparos oídos al norte: el avance va al este, el enemigo queda de flanco.
	for unit in blues:
		unit.memory.hear(FLANK_THREAT, 2.0, _lab.clock.tick)
	var reacted := false
	for frame in 60:
		await tree.physics_frame
		if _lab.bounds.react_count > 0:
			reacted = true
			break
	check(reacted, "CF-10: con el enemigo de flanco, el avance se pone a cubierto (%d reacciones)" % _lab.bounds.react_count)
	var described := _lab.bounds.describe(blues[0].entity_id)
	# Hasta que acaba la reacción (después siguen los saltos, con ese frente).
	for frame in 60 * 30:
		await tree.physics_frame
		if not _lab.bounds.describe(blues[0].entity_id).contains("a cubierto del enemigo"):
			break
	var toward := SquadController.threat_front(blues)
	var covered := 0
	var where := PackedStringArray()
	for unit in blues:
		var held := _lab.cover.held_by(unit.entity_id)
		var ok := held != null and _lab.cover.is_in_cover(unit) and SquadController.faces_front(held, toward)
		covered += 1 if ok else 0
		where.append("%s %s %s %s" % [unit.entity_id, held.candidate_id if held != null else "-", held.normal if held != null else Vector3.ZERO, _lab.cover.is_in_cover(unit)])
	check(toward.dot(Vector3.BACK) > 0.7 and covered >= blues.size() - 1,
		"CF-10: %d de %d a cubierto del flanco (%s); ficha: «%s»" % [covered, blues.size(), ", ".join(where), described])
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, _h.ids_of(blues)))


# --- CF-11: sin coberturas hacia el destino, el último tramo va directo (D126) -------------------

func _check_direct_leg() -> void:
	var blues := _blues()
	# Un punto de tierra de nadie sin coberturas en el radio de la línea.
	var target := Vector3.INF
	var map := _lab.navigation_region.get_navigation_map()
	for z in range(-50, 51, 2):
		for x in range(-44, 45, 2):
			var point := Vector3(x, 0, z)
			if target.is_finite() or GroundMath.flat_distance(NavigationServer3D.map_get_closest_point(map, point), point) > 0.3:
				continue
			if _lab.cover.candidates_near(point, Lab.COVER_WEIGHTS.search_radius).is_empty():
				target = point
	check(target.is_finite(), "CF-11: hay un punto de tierra de nadie sin coberturas cerca (%s)" % target)
	if not target.is_finite():
		return
	var outcomes: Dictionary = {}
	var on_finished := func(_command_id: String, entity_id: String, outcome: OrderOutcome.Kind) -> void:
		outcomes[entity_id] = outcome
	_lab.bounds.member_finished.connect(on_finished)
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ADVANCE_BY_BOUNDS, _h.ids_of(blues), target))
	var frames := 0
	while frames < ADVANCE_TIMEOUT_FRAMES and not _lab.bounds.advance_of(blues[0].entity_id).is_empty():
		await _h.wait_physics(30)
		frames += 30
	_lab.bounds.member_finished.disconnect(on_finished)
	var arrived := 0
	# D140: la doble columna deja las filas de detrás INTERVAL más atrás cada una.
	var reach := BoundingAdvance.DIRECT_ARRIVE_DISTANCE \
		+ FormationPlanner.INTERVAL * (ceili(blues.size() / float(FormationPlanner.COLUMNS)) - 1)
	for unit in blues:
		arrived += 1 if outcomes.get(unit.entity_id, -1) == OrderOutcome.Kind.ARRIVED \
			and GroundMath.flat_distance(unit.global_position, target) <= reach else 0
	check(not result.accepted_actor_ids.is_empty() and _lab.bounds.direct_count == 1 and arrived >= blues.size() - 1,
		"CF-11: a %s, saltos y luego directo (%d tramo directo); llegan %d de %d" % [target, _lab.bounds.direct_count,
			arrived, blues.size()])


# --- CF-12: el enemigo ya se conoce al dar la orden: los cubiertos de él lo suprimen (D127) -------

## Al norte de la pared larga del este (SouthMainWallEast, z ≈ −25).
const KNOWN_THREAT: Vector3 = Vector3(14, 0, 10)

func _check_covering_fire() -> void:
	var blues := _blues()
	var covering: Array[Soldier] = blues.slice(0, 3)
	var exposed: Array[Soldier] = blues.slice(3)
	# La IA de cobertura propia cambiaría de sitio a alguno al oír los disparos: aquí solo el avance.
	_lab.autonomous_cover.enabled = false
	# Tres tras la cara sur de la pared (cubren del norte); los otros tres, al descubierto.
	# Este caso mide la reacción desde cobertura, no el traslado desde el despliegue:
	# el arma ahora limita el paso en las esquinas y cerca de paredes.
	for i in covering.size():
		_place(covering[i], Vector3(12 + i * 1.6, 0, -30), Posture.Stance.STANDING)
	var occupy := _lab.dispatcher.submit(_h.command(Command.Kind.OCCUPY_COVER_LINE, _h.ids_of(covering), Vector3(14, 0, -26.4)))
	var waited := 0
	for frame in 60 * 15:
		waited = frame
		await tree.physics_frame
		if covering.all(func(unit: Soldier) -> bool:
				return not unit.locomotion.is_moving and _lab.cover.held_by(unit.entity_id) != null \
					and _lab.cover.is_in_cover(unit)):
			break
	for i in exposed.size():
		_place(exposed[i], Vector3(18 + i * 1.5, 0, -32), Posture.Stance.STANDING)
	for unit in blues:
		unit.memory.hear(KNOWN_THREAT, 2.0, _lab.clock.tick)
	await _h.wait_physics(2)
	var threat := SquadController.threat_front(blues)
	var held_before: Dictionary = {}
	var faced := 0
	for unit in covering:
		var held := _lab.cover.held_by(unit.entity_id)
		held_before[unit.entity_id] = held.candidate_id if held != null else ""
		faced += 1 if held != null and _lab.cover.is_in_cover(unit) and SquadController.faces_front(held, threat) else 0
	var where := PackedStringArray()
	for unit in covering:
		var held := _lab.cover.held_by(unit.entity_id)
		where.append("%s %s %s %s %s" % [unit.entity_id, held.candidate_id if held != null else "-", _lab.cover.is_in_cover(unit),
			unit.global_position, unit.locomotion.is_moving])
	check(faced == covering.size(), "CF-12: tres a cubierto del enemigo tras la pared (%d; %d aceptados, %d frames; %s)" % [
		faced, occupy.accepted_actor_ids.size(), waited, ", ".join(where)])
	# Avance hacia el este: el enemigo queda de flanco.
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ADVANCE_BY_BOUNDS, _h.ids_of(blues), FLANK_ADVANCE_TARGET))
	await _h.wait_physics(10)
	var stayed := 0
	var suppressing := 0
	for unit in covering:
		var held := _lab.cover.held_by(unit.entity_id)
		stayed += 1 if held != null and held.candidate_id == held_before[unit.entity_id] else 0
		suppressing += 1 if unit.fire_control.is_suppressing else 0
	var sheltering := 0
	for unit in exposed:
		var held := _lab.cover.held_by(unit.entity_id)
		sheltering += 1 if held != null and SquadController.faces_front(held, threat) else 0
	check(not result.accepted_actor_ids.is_empty() and _lab.bounds.react_count == 1 and stayed == covering.size()
			and suppressing >= 1 and sheltering == exposed.size(),
		"CF-12: al empezar reaccionan (%d): los cubiertos se quedan (%d de 3) y suprimen (%d); los demás van a cubrirse del enemigo (%d de 3)" % [
			_lab.bounds.react_count, stayed, suppressing, sheltering])
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, _h.ids_of(blues)))


# --- CF-13: bajo fuego o tras una baja no salen a saltar (D127) -----------------------------------

func _check_hold_under_fire() -> void:
	var blues := _blues()
	_lab.dispatcher.submit(_h.command(Command.Kind.ADVANCE_BY_BOUNDS, _h.ids_of(blues), ADVANCE_TARGET))
	# Suprimidos desde el principio (el reagrupamiento no espera): hasta 4 s después de él.
	var held_text := ""
	var rallied_at := -1
	for frame in 60 * 34:
		for unit in blues:
			unit.suppression.value = 0.6
			unit.suppression.level = SuppressionState.Level.SUPPRESSED
		await tree.physics_frame
		if rallied_at < 0 and _lab.bounds.rally_count == 1 and not _lab.bounds.describe(blues[0].entity_id).contains("primera cobertura"):
			rallied_at = frame
		if rallied_at >= 0 and frame - rallied_at >= 60 * 4:
			break
		if held_text.is_empty() and _lab.bounds.describe(blues[0].entity_id).contains("amaine"):
			held_text = _lab.bounds.describe(blues[0].entity_id)
	check(_lab.bounds.bound_count == 0 and not held_text.is_empty(),
		"CF-13: suprimidos, no saltan (%d saltos en 4 s); ficha: «%s»" % [_lab.bounds.bound_count, held_text])
	for unit in blues:
		unit.suppression.value = 0.0
		unit.suppression.level = SuppressionState.Level.NONE
	for frame in 60 * 3:
		await tree.physics_frame
		if _lab.bounds.bound_count > 0:
			break
	check(_lab.bounds.bound_count == 1, "CF-13: cuando amaina, saltan (%d)" % _lab.bounds.bound_count)
	# Una baja en cuanto acaba el salto: el siguiente espera CASUALTY_PAUSE_SECONDS.
	await _h.wait_physics(30)
	for frame in 60 * 20:
		await tree.physics_frame
		if blues.all(func(unit: Soldier) -> bool: return not unit.locomotion.is_moving):
			break
	var bounds_before := _lab.bounds.bound_count
	var victim := blues[blues.size() - 1]
	_lab.damage.apply(_lab.damage.new_event("test", victim.entity_id, victim.get_center(), "test_fatal",
		FATAL_DAMAGE, _lab.clock.tick))
	var after_casualty := -1.0
	for frame in 60 * 20:
		await tree.physics_frame
		if _lab.bounds.bound_count > bounds_before:
			after_casualty = frame / 60.0
			break
	check(after_casualty >= BoundingAdvance.CASUALTY_PAUSE_SECONDS - 1.0,
		"CF-13: tras una baja, el siguiente salto espera (%.1f s; pausa %.0f s)" % [after_casualty, BoundingAdvance.CASUALTY_PAUSE_SECONDS])
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, _h.ids_of(_blues())))


# --- CF-14: sin cobertura que lo tape, se tiende (D127) -------------------------------------------

func _check_low_profile() -> void:
	var unit := _blues()[0]
	_place(unit, Vector3(-12, 0, -50), Posture.Stance.STANDING)
	await _h.wait_physics(30)
	var before := unit.posture.target_stance
	_lab.postures.set_low_profile(unit.entity_id)
	await _h.wait_physics(60)
	var lying := unit.posture.target_stance
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, [unit.entity_id] as Array[String], Vector3(-8, 0, -50)))
	await _h.wait_physics(60 * 3)
	check(before == Posture.Stance.STANDING and lying == Posture.Stance.PRONE and unit.posture.target_stance != Posture.Stance.PRONE,
		"CF-14: al descubierto sin cobertura, tendido hasta que se mueve (%s → %s → %s)" % [
			Posture.Stance.keys()[before], Posture.Stance.keys()[lying], Posture.Stance.keys()[unit.posture.target_stance]])
