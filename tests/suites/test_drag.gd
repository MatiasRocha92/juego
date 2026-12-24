extends TestSuite

## RTS-012 (M4-D): agarre por el chaleco, arrastre y liberación segura (MED-10, MED-11,
## DRG-01 a DRG-04, D103). RTS-013 (D104): regla de exposición (DRG-05), fuego de cobertura
## (COV-01, COV-02) y el tratado se levanta. Laboratorio de rescate (el campo con un patio de
## puertas y un carril de arrastre) sin fuego ni respuesta propia: las órdenes TREAT las da
## la prueba y la amenaza conocida es una zona que la prueba mantiene en la memoria del
## rescatista.

## Cobertura continua (D125): radio en que se generan los sitios de cobertura para elegir uno.
const NEAR_RADIUS: float = 30.0
const LAB_CASUALTY_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_casualty.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
## Amenaza conocida del carril de arrastre: ve al herido, no la cara sur de la pared.
const THREAT: Vector3 = LabCasualty.DRAG_LANE_THREAT
const VICTIM_IN_LANE: Vector3 = LabCasualty.DRAG_LANE_VICTIM
const RESCUER_START: Vector3 = Vector3(-3, 0, -57)
## Amenaza al noreste del patio: ve el lado norte del muro de puertas.
const DOOR_THREAT: Vector3 = Vector3(38, 0, -40)
## Herido al norte del muro, junto a la puerta estrecha.
const VICTIM_AT_DOOR: Vector3 = Vector3(27, 0, -50)
## Un compañero al noroeste del carril, con línea a la amenaza.
const SUPPORTER_START: Vector3 = Vector3(-4, 0, -50)
## Dentro del corral de muretes.
const VICTIM_IN_PEN: Vector3 = Vector3(21, 0, -48)
const MAX_PAIR_GAP: float = DragRelation.DRAG_DISTANCE + DragRelation.MAX_SLACK
const OVERLAP_RADIUS: float = 0.25

var _h: LabHarness
var _lab: Lab
var _messages: Array[String] = []
## Lo que vigila el monitor de cada frame (`_watch`).
var _rescuer: Soldier
var _victim: Soldier
var _violations: Array[String] = []
var _last_positions: Dictionary = {}
var _max_speed: float = 0.0
var _forward_frames: int = 0
var _backward_frames: int = 0
var _drag_frames: int = 0
## ART-002 (D107): «actividad→animación» vistas en toda la suite y la mayor distancia en
## horizontal entre la cadera visible de un tendido y su nodo. JUG-048 (D232): con ragdoll, por
## separado tendido en el sitio y arrastrado.
var _care_animations: Dictionary = {}
var _max_hips_gap: float = 0.0
## Dónde se midió `_max_hips_gap` (laboratorio, soldado, tick, velocidad de la cadera).
var _max_hips_where: String = ""
## Ticks seguidos con la cadera del tendido quieta, por soldado.
var _quiet_ticks: Dictionary = {}
var _lab_index: int = 0
var _max_dragged_hips_gap: float = 0.0
## JUG-049: el herido de MED-10b, con la pared de prueba creada encima de su cuerpo (no cuenta).
var _walled_victim_id: String = ""
## SIG-04 (D110): entity_id → ticks seguidos con gesto de ayuda sin poder llamar; y el máximo.
var _inhibited_streak: Dictionary = {}
var _max_inhibited_streak: int = 0
var _gesture_ticks: int = 0
## JUG-051 (D235): en DRG-01, por paso de arrastre, el nodo del herido, el pecho de su ragdoll y la
## velocidad del rescatista (para DRG-07 y ART2-08).
## ART2-04: cuántos ticks seguidos tiene que estar quieta la cadera para medirla (0,1 s).
const QUIET_TICKS: int = 6
var _track_drag: bool = false
var _drag_nodes: PackedVector3Array = PackedVector3Array()
var _drag_chests: PackedVector3Array = PackedVector3Array()
var _drag_rescuer_speeds: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	# ART2-04 mide la cadera cuadro a cuadro (D194).
	full_rate_animation = true


func run() -> void:
	_h = LabHarness.new(tree, LAB_CASUALTY_SCENE)
	await _open()
	_check_pair_route()
	_check_pen()
	await _check_exposure_choice()
	await _h.close_lab()

	await _open()
	await _check_full_drag()
	await _h.close_lab()

	await _open()
	await _check_obstacle()
	await _h.close_lab()

	await _open()
	await _check_rescuer_down()
	await _h.close_lab()

	await _open()
	await _check_stop()
	await _h.close_lab()

	await _open()
	await _check_order_keeps_post()
	await _h.close_lab()

	await _open()
	await _check_destination_removed()
	await _h.close_lab()

	await _open()
	await _check_worsens()
	await _h.close_lab()

	await _open()
	await _check_time_runs_out()
	await _h.close_lab()

	await _open()
	await _check_cover_fire()
	await _h.close_lab()

	await _open()
	await _check_no_cover()
	await _h.close_lab()

	await _open()
	await _check_shelter()
	await _h.close_lab()

	await _open()
	await _check_treat_spot()
	await _h.close_lab()

	_check_anchor_rule()
	await _open()
	await _check_grip_choice(180.0, DragRelation.LEGS_ANCHOR_ID)
	await _h.close_lab()

	await _open()
	await _check_grip_choice(0.0, DragRelation.GRIP_ANCHOR_ID)
	await _h.close_lab()
	var seen := _care_animations.keys()
	for expected in ["GRIP→grip", "DRAG→drag", "DRAGGED→dragged", "CPR→cpr", "TREAT→treat"]:
		check(_care_animations.has(expected), "ART2-03: con la actividad se ve su animación: %s (vistas %s)" % [expected, seen])
	# JUG-048 (D232): el ragdoll cae donde cae y un resorte lleva la cadera a menos de
	# SoldierVisual.HIPS_TETHER del nodo; arrastrado, el cuerpo cuelga del pecho y la cadera va
	# detrás del nodo (que es el centro del cuerpo para DragRelation). JUG-049: en el sitio, solo
	# con el cuerpo ya quieto (al desplomarse o recién soltado, la cadera aún llega), y sin el
	# herido de MED-10b, al que la prueba le crea la pared encima del cuerpo.
	check(_max_hips_gap < 0.5 and _max_dragged_hips_gap < 1.0,
		"ART2-04: la cadera del tendido cerca de su nodo: quieto en el sitio máx. %.2f m (%s), arrastrado máx. %.2f m" % [
			_max_hips_gap, _max_hips_where, _max_dragged_hips_gap])
	check(_max_inhibited_streak <= 1 and _gesture_ticks > 0,
		"SIG-04: arrastrado, tratado o crítico, el gesto se corta al tick siguiente como mucho (máx. %d ticks; %d ticks con gesto)" % [
			_max_inhibited_streak, _gesture_ticks])
	await _h.dispose()


func _open() -> void:
	# Los IDs se repiten en cada laboratorio: la excepción de MED-10b es solo para el suyo.
	_walled_victim_id = ""
	_quiet_ticks.clear()
	_lab_index += 1
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	_messages.clear()
	_violations.clear()
	_last_positions.clear()
	_max_speed = 0.0
	_forward_frames = 0
	_backward_frames = 0
	_drag_frames = 0
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))
	for unit in _lab.hostile_units:
		_hit(unit, 100.0, "body", "test_fatal")


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _hit(unit: Soldier, amount: float, zone: String = "body", damage_type: String = "bullet") -> void:
	var event := _lab.damage.new_event("test", unit.entity_id, unit.get_center(), damage_type, amount, _lab.clock.tick)
	event.hit_zone = zone
	_lab.damage.apply(event)


func _threats(position: Vector3 = THREAT) -> Array[ThreatRecord]:
	var threat := ThreatRecord.new()
	threat.last_position = position
	var threats: Array[ThreatRecord] = [threat]
	return threats


func _space() -> PhysicsDirectSpaceState3D:
	return _lab.get_world_3d().direct_space_state


func _plan(candidates: Array[CoverCandidate], victim: Vector3, seconds: float, threat: Vector3 = THREAT) -> RescuePlanner.Plan:
	return RescuePlanner.plan(_space(), _lab.navigation_region.get_navigation_map(), _lab.pair_map, candidates,
		_lab.cover, victim, _threats(threat), seconds, "test")


func _nearest_candidate(position: Vector3) -> CoverCandidate:
	var best: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(position, NEAR_RADIUS, position):
		if best == null or candidate.position.distance_to(position) < best.position.distance_to(position):
			best = candidate
	return best


## x donde la ruta cruza la línea del muro de puertas, o NAN si no la cruza.
func _door_crossing(path: PackedVector3Array) -> float:
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		if (a.z - LabCasualty.DOOR_WALL_Z) * (b.z - LabCasualty.DOOR_WALL_Z) <= 0.0 and absf(a.z - b.z) > 0.001:
			return lerpf(a.x, b.x, (LabCasualty.DOOR_WALL_Z - a.z) / (b.z - a.z))
	return NAN


## Coloca al rescatista y al herido, lo abate y da la orden TREAT.
func _setup_rescue(victim_position: Vector3 = VICTIM_IN_LANE) -> CommandResult:
	_rescuer = _unit("A-SOL-01")
	_victim = _unit("A-SOL-02")
	_rescuer.global_position = RESCUER_START
	_victim.global_position = victim_position
	await _h.wait_physics(2)
	_refresh_threat()
	_hit(_victim, 100.0)
	var ids: Array[String] = [_rescuer.entity_id]
	return _lab.dispatcher.submit(_h.command(Command.Kind.TREAT, ids, _victim.global_position, _victim.entity_id))


## La amenaza conocida se mantiene en la memoria del rescatista (una zona señalada).
func _refresh_threat() -> void:
	_rescuer.memory.add_zone("test", THREAT, 0.5, 1.0, _lab.clock.tick)


## Un frame de física con el monitor: nadie caído se mueve si no lo arrastran; el arrastrado
## no se separa ni se solapa con el mundo; el rescatista va a ≤ 1 m/s y de espaldas.
func _step() -> void:
	_refresh_threat()
	await tree.physics_frame
	var dragged: Dictionary = {}
	for drag in _lab.care.drags():
		dragged[drag.casualty_id] = drag
	for unit in _lab.units:
		if unit.is_capable():
			_last_positions.erase(unit.entity_id)
			continue
		var previous: Variant = _last_positions.get(unit.entity_id)
		if previous != null and not dragged.has(unit.entity_id) and (previous as Vector3).distance_to(unit.global_position) > 0.001:
			_violations.append("%s se mueve sin arrastre en %d" % [unit.entity_id, _lab.clock.tick])
		if dragged.has(unit.entity_id):
			var drag: DragRelation = dragged[unit.entity_id]
			var rescuer := _unit(drag.rescuer_id)
			if GroundMath.flat_distance(rescuer.global_position, unit.global_position) > MAX_PAIR_GAP + 0.05:
				_violations.append("%s a %.2f m del rescatista" % [unit.entity_id, GroundMath.flat_distance(rescuer.global_position, unit.global_position)])
			if _overlaps_world(unit.global_position):
				_violations.append("%s solapa el mundo en %s" % [unit.entity_id, unit.global_position])
			if unit.health.state != HealthComponent.State.DOWNED and unit.health.state != HealthComponent.State.STABILIZED:
				_violations.append("%s arrastrado sin estar abatido ni estabilizado" % unit.entity_id)
			_drag_frames += 1
			var body := (unit.get_node("SoldierVisual") as SoldierVisual).ragdoll()
			if _track_drag and unit == _victim and body != null:
				_drag_nodes.append(unit.global_position)
				_drag_chests.append(body.chest.global_position)
				_drag_rescuer_speeds.append(GroundMath.flat(rescuer.velocity).length())
			var velocity := GroundMath.flat(rescuer.velocity)
			_max_speed = maxf(_max_speed, velocity.length())
			if velocity.length() > 0.3:
				if velocity.normalized().dot(rescuer.get_facing()) < 0.0:
					_backward_frames += 1
				else:
					_forward_frames += 1
		_last_positions[unit.entity_id] = unit.global_position
	_watch_visuals()


## ART-002: qué animación acompaña a cada actividad de atención y si el tendido sigue al nodo.
func _watch_visuals() -> void:
	for unit in _lab.units:
		var visual := unit.get_node_or_null("SoldierVisual") as SoldierVisual
		if visual == null:
			continue
		var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if unit.care_activity != Soldier.CareActivity.NONE and player != null:
			_care_animations["%s→%s" % [Soldier.CareActivity.keys()[unit.care_activity], player.assigned_animation]] = true
		if visual.is_lying() and not unit.is_dead():
			var gap := GroundMath.flat_distance(visual.hips_point(), unit.global_position)
			# Quieto de verdad: QUIET_TICKS seguidos por debajo de 0,1 m/s y sin arrastrarlo. Con un
			# solo cuadro contaba el recién soltado tras el arrastre en el cuadro en que su cadera, aún
			# lanzada, pasaba por 0,1 m/s (0,56 m; ya asentado, 0,27 m).
			var slow := visual.ragdoll() == null or visual.ragdoll().hips.linear_velocity.length() < 0.1
			var quiet: int = int(_quiet_ticks.get(unit.entity_id, 0)) + 1 if slow and unit.care_activity != Soldier.CareActivity.DRAGGED else 0
			_quiet_ticks[unit.entity_id] = quiet
			if unit.care_activity == Soldier.CareActivity.DRAGGED:
				_max_dragged_hips_gap = maxf(_max_dragged_hips_gap, gap)
			elif unit.entity_id != _walled_victim_id and quiet >= QUIET_TICKS and gap > _max_hips_gap:
				_max_hips_gap = gap
				_max_hips_where = "laboratorio %d, %s, tick %d" % [_lab_index, unit.entity_id, _lab.clock.tick]
		else:
			_quiet_ticks.erase(unit.entity_id)
		var streak: int = _inhibited_streak.get(unit.entity_id, 0) + 1 if unit.help_gesture and not HelpCalls.can_call(unit) else 0
		_inhibited_streak[unit.entity_id] = streak
		_max_inhibited_streak = maxi(_max_inhibited_streak, streak)
		_gesture_ticks += 1 if unit.help_gesture else 0


func _steps(frames: int) -> void:
	for i in frames:
		await _step()


func _until(condition: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if condition.call():
			return true
		await _step()
	return condition.call()


func _overlaps_world(position: Vector3) -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = OVERLAP_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, position + Vector3.UP * DragRelation.SWEEP_HEIGHT)
	query.collision_mask = 1
	return not _space().intersect_shape(query, 1).is_empty()


func _phase_is(phase: CasualtyCare.Phase) -> bool:
	var job: CasualtyCare.Job = _lab.care._jobs.get(_rescuer.entity_id)
	return job != null and job.phase == phase


func _dragging() -> bool:
	return _lab.care.drag_of(_rescuer.entity_id) != null


func _job() -> CasualtyCare.Job:
	return _lab.care._jobs.get(_rescuer.entity_id)


## D104: el tratado se levanta como herido.
func _got_up() -> bool:
	return _victim.health.state == HealthComponent.State.WOUNDED_MOBILE


func _any_message(prefix: String) -> bool:
	return _messages.any(func(text: String) -> bool: return text.begins_with(prefix))


# --- DRG-08 (JUG-052, D236): chaleco o piernas según hacia dónde va -----------------------------

## La regla sola: hacia la cabeza o de costado, el chaleco; hacia los pies, las piernas.
func _check_anchor_rule() -> void:
	var probe := Soldier.new()
	probe.lying_head = Vector3.FORWARD
	var picks := {}
	for name in ["cabeza", "costado", "pies", "atrás en diagonal"]:
		var direction: Vector3 = {"cabeza": Vector3.FORWARD, "costado": Vector3.RIGHT, "pies": Vector3.BACK,
			"atrás en diagonal": (Vector3.BACK + Vector3.LEFT).normalized()}[name]
		picks[name] = DragRelation.choose_anchor(probe, direction)
	probe.free()
	check(picks["cabeza"] == DragRelation.GRIP_ANCHOR_ID and picks["costado"] == DragRelation.GRIP_ANCHOR_ID
			and picks["pies"] == DragRelation.LEGS_ANCHOR_ID and picks["atrás en diagonal"] == DragRelation.LEGS_ANCHOR_ID,
		"DRG-08: hacia la cabeza o de costado, por el chaleco; hacia los pies, por las piernas (%s)" % picks)


## Pedido del usuario: arrastrado del chaleco hacia donde tenía las piernas, el cuerpo pasaba por
## encima de ellas. Se le orienta antes de caer para que la cabeza quede a `head_degrees` de la
## salida del carril (+X; 180: los pies hacia el destino) y se mide:
## - el agarre elegido (registro y ficha);
## - lógica: mientras lo arrastra, la cabeza (`lying_head` y la orientación) hacia el rescatista por
##   el chaleco, o al revés por las piernas;
## - presentación: el extremo que agarra (pecho o pies) queda más cerca de las manos que el otro
##   en casi todos los pasos, y el eje del cuerpo no da media vuelta (el cuerpo no se dobla
##   por encima de sí mismo);
## - lo suelta en el destino.
func _check_grip_choice(head_degrees: float, expected: String) -> void:
	var label := "DRG-08 (cabeza a %.0f°)" % head_degrees
	_rescuer = _unit("A-SOL-01")
	_victim = _unit("A-SOL-02")
	var wanted := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(head_degrees))
	var best := 0.0
	var best_dot := -2.0
	for step in 72:
		_victim.rotation.y = deg_to_rad(step * 5.0)
		var dot := _victim.collapse_direction().dot(wanted)
		if dot > best_dot:
			best_dot = dot
			best = _victim.rotation.y
	_victim.rotation.y = best
	var result := await _setup_rescue()
	check(result.accepted_actor_ids == [_rescuer.entity_id], "%s: TREAT aceptado (%s)" % [label, result.reason_by_actor])
	var gripped := await _until(func() -> bool: return _phase_is(CasualtyCare.Phase.GRIP), 6 * TICKS)
	var text := DragRelation.anchor_text(expected)
	check(gripped and _lab.care.describe(_rescuer.entity_id) == "agarrando a A-SOL-02 %s" % text,
		"%s: agarra %s («%s»)" % [label, text, _lab.care.describe(_rescuer.entity_id)])
	var started := await _until(_dragging, 3 * TICKS)
	check(started and _any_message("[MED] A-SOL-01 agarra a A-SOL-02 %s" % text), "%s: lo registra %s" % [label, text])
	var frames := 0
	var wrong_end := 0
	var head_wrong := 0
	var start_axis := Vector3.ZERO
	var worst_turn := 0.0
	var visual := _victim.get_node("SoldierVisual") as SoldierVisual
	var hands_of := _rescuer.get_node("SoldierVisual") as SoldierVisual
	while _dragging() and frames < 40 * TICKS:
		await _step()
		frames += 1
		var drag := _lab.care.drag_of(_rescuer.entity_id)
		var body := visual.ragdoll()
		if drag == null or body == null:
			continue
		var toward := GroundMath.flat(_rescuer.global_position - _victim.global_position).normalized()
		var head_sign := -1.0 if expected == DragRelation.LEGS_ANCHOR_ID else 1.0
		if _victim.lying_head.dot(toward) * head_sign < 0.9 or _victim.get_facing().dot(toward) * head_sign < 0.9:
			head_wrong += 1
		var hands := hands_of.hands_point()
		var feet := visual.handle_point() if drag.by_legs() else Vector3.INF
		if not drag.by_legs():
			feet = Vector3.ZERO
			for bone in body.simulator.get_children():
				if bone is PhysicalBone3D and String((bone as PhysicalBone3D).bone_name).begins_with("Foot"):
					feet += (bone as PhysicalBone3D).global_position * 0.5
		var held := feet if drag.by_legs() else body.chest.global_position
		var other := body.chest.global_position if drag.by_legs() else feet
		if GroundMath.flat_distance(other, hands) < GroundMath.flat_distance(held, hands):
			wrong_end += 1
		var axis := GroundMath.flat(body.chest.global_position - body.hips.global_position).normalized()
		if start_axis == Vector3.ZERO:
			start_axis = axis
		worst_turn = maxf(worst_turn, rad_to_deg(axis.angle_to(start_axis)))
	check(frames > TICKS and head_wrong == 0,
		"%s: mientras lo arrastra, la cabeza %s (%d de %d pasos al revés)" % [label,
			"hacia el rescatista" if expected == DragRelation.GRIP_ANCHOR_ID else "lejos del rescatista, los pies hacia él",
			head_wrong, frames])
	check(wrong_end <= frames * 0.02 and worst_turn < 90.0,
		"%s: el cuerpo no se dobla por encima de sí mismo (lo que no agarra más cerca de las manos en %d de %d pasos; el eje gira %.0f° como mucho)" % [
			label, wrong_end, frames, worst_turn])
	check(_any_message("[MED] A-SOL-01 suelta a A-SOL-02 (en el destino"),
		"%s: lo suelta en el destino (%s)" % [label, _messages.filter(func(t: String) -> bool: return t.contains("suelta"))])


# --- MED-10a: la pareja no cabe por la puerta estrecha -----------------------------------------

func _check_pair_route() -> void:
	var map := _lab.navigation_region.get_navigation_map()
	var slot := _nearest_candidate(Vector3(27.5, 0, -52.9))
	var soldier_path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, VICTIM_AT_DOOR), slot.position, true)
	var pair_path := NavigationServer3D.map_get_path(_lab.pair_map,
		NavigationServer3D.map_get_closest_point(_lab.pair_map, VICTIM_AT_DOOR), slot.position, true)
	var soldier_x := _door_crossing(soldier_path)
	var pair_x := _door_crossing(pair_path)
	check(absf(soldier_x - LabCasualty.NARROW_DOOR_X) < 0.6,
		"MED-10a: la ruta de soldado a %s cruza por la puerta estrecha (x = %.2f)" % [slot.candidate_id, soldier_x])
	check(absf(pair_x - LabCasualty.WIDE_DOOR_X) < 1.3 or pair_x < 18.0,
		"MED-10a: la de pareja, por la ancha o rodeando el muro (x = %.2f; %.1f m frente a %.1f m)" % [pair_x,
			RescuePlanner.path_length(pair_path), RescuePlanner.path_length(soldier_path)])
	# Solo los puestos de la cara sur del muro: el plan tiene que cruzarlo.
	var south: Array[CoverCandidate] = []
	for candidate in _lab.cover.candidates_near(VICTIM_AT_DOOR, RescuePlanner.RADIUS, VICTIM_AT_DOOR):
		if absf(candidate.position.z - (LabCasualty.DOOR_WALL_Z - 0.9)) < 0.2 and candidate.position.x > 18.0:
			south.append(candidate)
	# DRG-05 (D109): aunque rodear el muro quede a la vista de la amenaza, al descubierto se lo
	# lleva a cobertura (antes, D104, se trataba allí).
	var plan := _plan(south, VICTIM_AT_DOOR, 29.0, DOOR_THREAT)
	check(not plan.in_place and plan.protection >= RescuePlanner.PROTECTED,
		"DRG-05: ruta muy vista, igualmente a cobertura: %s" % plan.describe())
	var lane := _plan(_lab.cover.candidates_near(VICTIM_IN_LANE, RescuePlanner.RADIUS, VICTIM_IN_LANE), VICTIM_IN_LANE, 29.0)
	check(not lane.in_place and lane.exposure < 0.5,
		"DRG-05: por el carril oculto, ruta poco vista: %s" % lane.describe())


func _check_pen() -> void:
	var map := _lab.navigation_region.get_navigation_map()
	var inside := NavigationServer3D.map_get_closest_point(map, VICTIM_IN_PEN)
	var way_in := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, Vector3(25, 0, -48)), inside, true)
	check(not way_in.is_empty() and GroundMath.flat_distance(way_in[way_in.size() - 1], inside) < 0.3,
		"MED-10a: un soldado entra al corral por la entrada de 1,5 m")
	var plan := _plan(_lab.cover.candidates_near(VICTIM_IN_PEN, RescuePlanner.RADIUS, VICTIM_IN_PEN), VICTIM_IN_PEN, 29.0)
	var blocked := plan.rejections.values().count(RescuePlanner.PAIR_BLOCKED)
	check(plan.in_place and blocked > 0,
		"MED-10a: desde el corral, en el sitio («%s»); %d destinos «%s»" % [plan.reason, blocked, RescuePlanner.PAIR_BLOCKED])


# --- DRG-04: la exposición de la ruta cuenta -----------------------------------------------------

## Dos puestos que tapan igual, a 6 m (oeste) y a 5 m (este) del herido. Un muro sin navmesh
## (solo física) oculta la ruta del oeste; la del este queda a la vista de la amenaza al norte.
func _check_exposure_choice() -> void:
	var victim := Vector3(8, 0, -54)
	var threat := victim + Vector3(0, 0, 12)
	var boxes: Array[StaticBody3D] = [
		_add_wall(Vector3(2, 0, -53), Vector3(3.4, 1.3, 0.3)),
		_add_wall(Vector3(12, 0, -53), Vector3(4.0, 1.3, 0.3)),
		_add_wall(Vector3(4.6, 0, -53), Vector3(4.0, 1.3, 0.3)),
	]
	await _h.wait_physics(2)
	var west := CoverCandidate.new()
	west.candidate_id = "OESTE"
	west.position = Vector3(2, 0, -54)
	var east := CoverCandidate.new()
	east.candidate_id = "ESTE"
	east.position = Vector3(13, 0, -54)
	var candidates: Array[CoverCandidate] = [west, east]
	var record := ThreatRecord.new()
	record.last_position = threat
	var threats: Array[ThreatRecord] = [record]
	var plan := RescuePlanner.plan(_space(), _lab.navigation_region.get_navigation_map(), _lab.pair_map, candidates,
		null, victim, threats, 29.0, "test")
	check(plan.candidate_id == "OESTE" and plan.path_length > 5.5 and plan.rejections.get("ESTE", "") == RescuePlanner.NOT_BEST,
		"DRG-04: elige la ruta oculta aunque sea más larga: %s (este: «%s»)" % [plan.describe(), plan.rejections.get("ESTE", "")])
	for box in boxes:
		box.queue_free()
	await _h.wait_physics(2)


func _add_wall(base: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = base + Vector3.UP * size.y * 0.5
	_lab.add_child(body)
	return body


# --- DRG-01: arrastre completo ---------------------------------------------------------------------

func _check_full_drag() -> void:
	var result := await _setup_rescue()
	check(result.accepted_actor_ids == [_rescuer.entity_id], "DRG-01: TREAT aceptado (%s)" % [result.reason_by_actor])
	var plan := _lab.care.plan_of(_rescuer.entity_id)
	check(plan != null and not plan.in_place, "DRG-01: hay destino: %s" % (plan.describe() if plan != null else "sin plan"))
	var gripped := await _until(func() -> bool: return _phase_is(CasualtyCare.Phase.GRIP), 6 * TICKS)
	check(gripped and _lab.care.describe(_rescuer.entity_id).begins_with("agarrando a A-SOL-02"),
		"DRG-01: llega al punto de agarre y agarra («%s»)" % _lab.care.describe(_rescuer.entity_id))
	var grip_tick := _lab.clock.tick
	# JUG-051: con el LOD de animación como en el juego (las manos del que arrastra avanzan un
	# cuadro sí y otro no, o uno de cada cuatro fuera de la vista), para DRG-07 y ART2-08.
	SoldierVisual.animation_lod_enabled = true
	_track_drag = true
	var started := await _until(_dragging, 3 * TICKS)
	var grip_ticks := _lab.clock.tick - grip_tick
	# D115: primero el fusil a la espalda y después el agarre.
	var grip_expected := roundi((CasualtyCare.GRIP_SECONDS + Soldier.SLING_SECONDS) * TICKS)
	check(started and absi(grip_ticks - grip_expected) <= 1,
		"DRG-01: colgarse el fusil y agarrar duran %d ticks (%d esperados) y empieza el arrastre" % [grip_ticks, grip_expected])
	var visual := _rescuer.get_node("SoldierVisual") as SoldierVisual
	check(visual.is_sling_shown(), "D115: al empezar el arrastre ya se ve el fusil a la espalda")
	var destination := _job().destination_id if _job() != null else ""
	check(_lab.cover.holder_of(destination) == _rescuer.entity_id and _any_message("[MED] A-SOL-01 agarra a A-SOL-02 por el chaleco"),
		"DRG-01: reserva %s y lo registra" % destination)
	var start := _victim.global_position
	# ART4-05 (D111): el rescatista lleva colgado el fusil del herido.
	var rifle := (_victim.get_node("SoldierVisual") as SoldierVisual).weapon_prop()
	var carried := await _until(func() -> bool: return rifle.is_carried(), TICKS)
	await _steps(30)
	var chest := _rescuer.global_position + Vector3.UP * 1.25
	check(carried and rifle.is_carried() and rifle.global_position.distance_to(chest) < 0.7,
		"ART4-05: arrastrando, el rescatista lleva el fusil del herido (a %.2f m de su pecho)" % rifle.global_position.distance_to(chest))
	# D105: mientras arrastra, la vista dibuja lo que le queda de ruta hasta el punto de reposo.
	await tree.process_frame
	var route := DragView.remaining_route(plan, _victim.global_position)
	check(_lab.drag_view.get_node("DragRoutes") != null and (_lab.drag_view.get_node("DragRoutes") as MeshInstance3D).mesh.get_surface_count() == 1
			and route[route.size() - 1].is_equal_approx(plan.rest_point) and route.size() >= 2,
		"DRG-01: la ruta de arrastre se dibuja en el suelo hasta el punto de reposo (%d puntos)" % route.size())
	var released := await _until(func() -> bool: return not _dragging(), 40 * TICKS)
	_track_drag = false
	SoldierVisual.animation_lod_enabled = false
	check(released and _any_message("[MED] A-SOL-01 suelta a A-SOL-02 (en el destino"),
		"DRG-01: lo suelta en el destino (%s)" % [_messages.filter(func(t: String) -> bool: return t.contains("suelta"))])
	_check_drag_smooth()
	var set_down := await _until(func() -> bool: return rifle.is_resting(), 3 * TICKS)
	check(set_down and rifle.global_position.distance_to(_victim.global_position) <= 1.5
			and rifle.global_position.y >= _victim.global_position.y,
		"ART4-05: al soltarlo, el fusil queda en el suelo a %.2f m del herido" % rifle.global_position.distance_to(_victim.global_position))
	var protection := RescuePlanner.lying_protection(_space(), _victim.global_position, _threats())
	check(protection >= RescuePlanner.PROTECTED and GroundMath.flat_distance(start, _victim.global_position) > 3.0,
		"DRG-01: el herido se ha movido %.1f m y queda tapado (%d %%; en %s, previsto %s)" % [GroundMath.flat_distance(start, _victim.global_position), roundi(protection * 100.0), _victim.global_position, plan.rest_point])
	check(_max_speed <= RescuePlanner.DRAG_SPEED + 0.05 and _backward_frames > 0 and _forward_frames == 0,
		"DRG-01: arrastra a ≤ 1 m/s (%.2f) y de espaldas (%d de espaldas, %d de frente)" % [_max_speed, _backward_frames, _forward_frames])
	check(_rescuer.agent.get_navigation_map() == _lab.navigation_region.get_navigation_map() and not _rescuer.locomotion.face_backward,
		"DRG-01: al soltarlo, el agente vuelve a su mapa y deja de ir de espaldas")
	var recovered := await _until(_got_up, 8 * TICKS)
	check(recovered and _any_message("[MED] A-SOL-02 tratado por A-SOL-01: se levanta herido"),
		"DRG-01: lo trata allí y se levanta herido («%s»)" % _victim.health.describe())
	check(_violations.is_empty() and _drag_frames > 0, "DRG-01: sin violaciones en %d frames de arrastre %s" % [_drag_frames, _violations])


## JUG-051 (D235), pedido del usuario: «al arrastrarlo no se vaya teletransportando… lo hace como
## si fuese a pocos frames por segundo». Con el rescatista andando (> 0,5 m/s):
## - DRG-07: el nodo del herido avanza en cada paso. Antes seguía el rastro guardado cada 5 cm:
##   quieto en 161 de 213 pasos y saltos de hasta 7 cm. Sin contar el principio, mientras el
##   rescatista recoge la holgura.
## - ART2-08: el pecho del ragdoll no pega tirones. Antes, al empezar, salía disparado hacia las
##   manos (4,4 m/s) y después iba a saltos al ritmo del LOD de animación (1,0 y 1,5 m/s
##   alternados). Se mide la velocidad máxima y cuánto cambia de un paso al siguiente respecto a
##   la media (la «aspereza»).
func _check_drag_smooth() -> void:
	var node_steps: Array[float] = []
	var chest_speeds: Array[float] = []
	for i in range(1, _drag_nodes.size()):
		if _drag_rescuer_speeds[i] < 0.5:
			continue
		node_steps.append(GroundMath.flat_distance(_drag_nodes[i], _drag_nodes[i - 1]))
		chest_speeds.append(GroundMath.flat_distance(_drag_chests[i], _drag_chests[i - 1]) * TICKS)
	var mean_step := 0.0
	for step in node_steps:
		mean_step += step
	mean_step /= maxf(node_steps.size(), 1.0)
	# Al empezar, el rescatista recoge la holgura (DRAG_DISTANCE) antes de que el herido se mueva:
	# cuenta desde el primer paso en que avanza.
	var first := 0
	while first < node_steps.size() and node_steps[first] < 0.25 * mean_step:
		first += 1
	var stalls := 0
	for i in range(first, node_steps.size()):
		stalls += 1 if node_steps[i] < 0.25 * mean_step else 0
	var largest: float = node_steps.max() if not node_steps.is_empty() else 0.0
	check(node_steps.size() - first > 60 and stalls <= (node_steps.size() - first) / 20 and largest <= 2.5 * mean_step,
		"DRG-07: el herido arrastrado avanza a cada paso (%d pasos tras %d recogiendo la holgura: %d quieto, el mayor %.3f m con media %.3f m)" % [
			node_steps.size() - first, first, stalls, largest, mean_step])
	var mean_speed := 0.0
	var roughness := 0.0
	for i in chest_speeds.size():
		mean_speed += chest_speeds[i]
		roughness += absf(chest_speeds[i] - chest_speeds[i - 1]) if i > 0 else 0.0
	mean_speed /= maxf(chest_speeds.size(), 1.0)
	roughness /= maxf(chest_speeds.size() - 1, 1.0) * maxf(mean_speed, 0.01)
	var fastest: float = chest_speeds.max() if not chest_speeds.is_empty() else 0.0
	check(chest_speeds.size() > 60 and fastest <= 2.0 and roughness <= 0.12,
		"ART2-08: el cuerpo arrastrado sigue sin tirones (pecho a %.2f m/s de media, %.2f como mucho; aspereza %.2f)" % [
			mean_speed, fastest, roughness])


## Espera a que el arrastre lleve `metres` m.
func _drag_for(metres: float) -> bool:
	var started := await _until(_dragging, 8 * TICKS)
	if not started:
		return false
	return await _until(func() -> bool:
		var drag := _lab.care.drag_of(_rescuer.entity_id)
		return drag == null or drag.moved_distance >= metres, 20 * TICKS)


# --- MED-10b: obstáculo durante el arrastre ------------------------------------------------------------

func _check_obstacle() -> void:
	await _setup_rescue()
	var dragging := await _drag_for(2.0)
	check(dragging and _dragging(), "MED-10b: arrastrando")
	var ahead := GroundMath.flat(_rescuer.global_position - _victim.global_position).normalized()
	var obstacle := _add_wall(_victim.global_position + ahead * 0.45, Vector3(1.2, 0.6, 0.2))
	_walled_victim_id = _victim.entity_id
	obstacle.look_at_from_position(obstacle.position, obstacle.position + ahead, Vector3.UP)
	var held := _victim.global_position
	var stopped := await _until(func() -> bool: return not _dragging(), 4 * TICKS)
	check(stopped and _any_message("[MED] A-SOL-01 suelta a A-SOL-02 (%s" % DragRelation.BLOCKED),
		"MED-10b: se detiene: «%s»" % DragRelation.BLOCKED)
	check(GroundMath.flat_distance(held, _victim.global_position) < 0.2 and not _overlaps_world(_victim.global_position),
		"MED-10b: el herido no atraviesa el obstáculo (%.2f m desde que apareció)" % GroundMath.flat_distance(held, _victim.global_position))
	var recovered := await _until(_got_up, 10 * TICKS)
	check(recovered, "MED-10b: lo trata donde quedó y se levanta («%s»)" % _victim.health.describe())
	check(_violations.is_empty(), "MED-10b: sin violaciones %s" % [_violations])


# --- MED-10c: rescatista abatido arrastrando -----------------------------------------------------------

func _check_rescuer_down() -> void:
	await _setup_rescue()
	var dragging := await _drag_for(2.0)
	check(dragging and _job() != null, "MED-10c: arrastrando")
	var destination := _job().destination_id if _job() != null else ""
	var deadline := _victim.health.bleed_deadline_tick
	_hit(_rescuer, 100.0, "body", "test_fatal")
	var held := _victim.global_position
	await _steps(30)
	check(_lab.care.drags().is_empty() and _lab.care.rescuer_of(_victim.entity_id).is_empty()
			and _lab.cover.holder_of(destination) != _rescuer.entity_id,
		"MED-10c: relación, reserva del herido y puesto liberados")
	check(_victim.global_position.distance_to(held) < 0.001 and _victim.health.state == HealthComponent.State.DOWNED
			and _victim.health.bleed_deadline_tick == deadline,
		"MED-10c: el herido queda donde estaba, abatido y con su plazo")
	check(_any_message("[MED] A-SOL-01 suelta a A-SOL-02 (rescatista abatido)"), "MED-10c: registro")
	var rifle := (_victim.get_node("SoldierVisual") as SoldierVisual).weapon_prop()
	check(rifle.is_loose() and rifle.global_position.distance_to(_victim.global_position) <= 1.5,
		"ART4-05: rescatista abatido: el fusil del herido queda junto a él (%.2f m)" % rifle.global_position.distance_to(_victim.global_position))
	check(_violations.is_empty(), "MED-10c: sin violaciones %s" % [_violations])


# --- MED-10d: STOP arrastrando ---------------------------------------------------------------------------

func _check_stop() -> void:
	await _setup_rescue()
	await _drag_for(2.0)
	var deadline := _victim.health.bleed_deadline_tick
	var ids: Array[String] = [_rescuer.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ids))
	var held := _victim.global_position
	await _steps(10)
	check(not _rescuer.locomotion.is_moving and not _lab.care.is_caring(_rescuer.entity_id) and _lab.care.drags().is_empty(),
		"MED-10d: STOP: se para y suelta")
	check(_victim.global_position.distance_to(held) < 0.001 and _victim.health.bleed_deadline_tick == deadline
			and not _rescuer.locomotion.face_backward and _rescuer.agent.get_navigation_map() == _lab.navigation_region.get_navigation_map(),
		"MED-10d: el herido queda, con su plazo; el rescatista vuelve a la normalidad")
	check(_violations.is_empty(), "MED-10d: sin violaciones %s" % [_violations])


# --- DRG-06: otra orden al mismo puesto no pierde la reserva ---------------------------------------------

## D110 (fallo de D103 visto en las pruebas de 10 minutos): arrastrando, una orden a su propio
## puesto de destino lo reservaba de nuevo y, al soltar el arrastre, se liberaba.
func _check_order_keeps_post() -> void:
	await _setup_rescue()
	var dragging := await _drag_for(1.0)
	var job := _job()
	check(dragging and job != null and not job.destination_id.is_empty(), "DRG-06: arrastrando hacia un puesto")
	if job == null:
		return
	var post := job.destination_id
	var ids: Array[String] = [_rescuer.entity_id]
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ids, Vector3.ZERO, post))
	var held := _lab.cover.held_by(_rescuer.entity_id)
	check(result.accepted_actor_ids == ids and not _lab.care.is_caring(_rescuer.entity_id) and held != null and held.candidate_id == post,
		"DRG-06: TAKE_COVER a %s: suelta al herido y conserva el puesto (%s)" % [post, held.candidate_id if held != null else "ninguno"])
	await _steps(30)
	held = _lab.cover.held_by(_rescuer.entity_id)
	check(held != null and held.candidate_id == post, "DRG-06: sigue siendo suyo mientras va")


# --- MED-11: el destino desaparece -------------------------------------------------------------------------

func _check_destination_removed() -> void:
	await _setup_rescue()
	var dragging := await _drag_for(1.0)
	var job := _job()
	check(dragging and job != null, "MED-11: arrastrando")
	if job == null:
		return
	var removed := job.destination_id
	var deadline := _victim.health.bleed_deadline_tick
	_lab.cover.remove(removed)
	await _step()
	check(_any_message("[MED] el destino %s de A-SOL-01 ya no existe" % removed),
		"MED-11: replanifica al quitar %s («%s»)" % [removed, job.plan.describe() if job.plan != null else ""])
	check(job.destination_id != removed and _victim.health.bleed_deadline_tick == deadline,
		"MED-11: otro destino (%s) o en el sitio, con el plazo original" % job.destination_id)
	var recovered := await _until(_got_up, 30 * TICKS)
	check(recovered, "MED-11: lo trata y se levanta («%s»)" % _victim.health.describe())
	check(_violations.is_empty(), "MED-11: sin violaciones %s" % [_violations])


# --- DRG-02: empeora a crítico arrastrándolo ------------------------------------------------------------------

func _check_worsens() -> void:
	await _setup_rescue()
	await _drag_for(1.0)
	_hit(_victim, 10.0)
	await _step()
	check(_victim.health.state == HealthComponent.State.CRITICAL and _lab.care.drags().is_empty()
			and _any_message("[MED] A-SOL-02 empeora a crítico: A-SOL-01 pasa a la RCP"),
		"DRG-02: crítico: lo suelta y pasa a la RCP")
	var recovered := await _until(_got_up, roundi((HealthComponent.CPR_SECONDS + HealthComponent.TREATMENT_SECONDS + 12.0) * TICKS))
	check(recovered and _any_message("[MED] A-SOL-02 estabilizado por A-SOL-01 (RCP); sigue con el tratamiento"),
		"DRG-02: la RCP en el sitio lo estabiliza y sigue con el tratamiento hasta levantarlo («%s»)" % _victim.health.describe())
	check(_violations.is_empty(), "DRG-02: sin violaciones %s" % [_violations])


# --- DRG-03: el plazo deja de alcanzar ------------------------------------------------------------------------------

func _check_time_runs_out() -> void:
	await _setup_rescue()
	await _drag_for(1.0)
	# Solo la prueba toca el plazo: quedan 6 s, menos que el resto del arrastre más el tratamiento.
	_victim.health.bleed_deadline_tick = _lab.clock.tick + 6 * TICKS
	await _step()
	check(_lab.care.drags().is_empty() and _any_message("[MED] A-SOL-01 suelta a A-SOL-02 (el arrastre ya no cabe"),
		"DRG-03: se detiene: «el arrastre ya no cabe en el sangrado»")
	var recovered := await _until(_got_up, 6 * TICKS)
	check(recovered, "DRG-03: lo trata donde está, a tiempo, y se levanta («%s»)" % _victim.health.describe())


# --- COV-01: un compañero libre cubre el rescate ----------------------------------------------------------

func _check_cover_fire() -> void:
	var supporter := _unit("A-SOL-03")
	supporter.global_position = SUPPORTER_START
	await _h.wait_physics(2)
	supporter.memory.add_zone("test", THREAT, 0.5, 1.0, _lab.clock.tick)
	var blocker := supporter.fire_control.suppress_blocker(THREAT)
	check(blocker.is_empty(), "COV-01: el compañero llega con su línea a la amenaza («%s»)" % blocker)
	await _setup_rescue()
	await _steps(3)
	check(_any_message("[MED] A-SOL-03 cubre a A-SOL-01: suprime la zona de su amenaza")
			and _lab.care.is_covering(supporter.entity_id) and _lab.care.rescuer_covered_by(supporter.entity_id) == _rescuer.entity_id,
		"COV-01: A-SOL-03 cubre a A-SOL-01 (%s)" % [_messages.filter(func(t: String) -> bool: return t.contains("cubre"))])
	var order := _lab.dispatcher.order_id(supporter.entity_id)
	check(not order.is_empty() and supporter.fire_control.is_busy() and _lab.dispatcher.has_player_order(supporter.entity_id),
		"COV-01: con su orden de supresión (%s), que la IA no interrumpe" % order)
	var held := supporter.global_position
	var recovered := await _until(_got_up, 30 * TICKS)
	check(recovered, "COV-01: el rescate termina y el herido se levanta («%s»)" % _victim.health.describe())
	await _steps(2)
	check(not _lab.care.is_covering(supporter.entity_id) and _lab.dispatcher.order_id(supporter.entity_id) != order
			and not _lab.dispatcher.has_player_order(supporter.entity_id),
		"COV-01: al terminar el rescate deja de cubrir")
	check(GroundMath.flat_distance(held, supporter.global_position) < 0.5,
		"COV-01: no se ha movido mientras cubría (%.2f m)" % GroundMath.flat_distance(held, supporter.global_position))
	check(_lab.care.cover_fire_count == 1 and _violations.is_empty(), "COV-01: una cobertura, sin violaciones %s" % [_violations])


# --- COV-02: sin compañero libre que recuerde la amenaza, nadie cubre ---------------------------------------

func _check_no_cover() -> void:
	var supporter := _unit("A-SOL-03")
	supporter.global_position = SUPPORTER_START
	await _h.wait_physics(2)
	supporter.memory.add_zone("test", THREAT, 0.5, 1.0, _lab.clock.tick)
	# COV-03 (D105): A-SOL-04 conoce la amenaza y la ve, pero le quedan 20 balas.
	var short := _unit("A-SOL-04")
	short.global_position = SUPPORTER_START + Vector3(2, 0, 0)
	await _h.wait_physics(2)
	short.memory.add_zone("test", THREAT, 0.5, 1.0, _lab.clock.tick)
	short.weapon.rounds_in_magazine = 20
	short.weapon.reserve_rounds = 0
	# Con una orden del jugador no está libre; los demás no conocen la amenaza.
	var ids: Array[String] = [supporter.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, SUPPORTER_START + Vector3(0, 0, 3)))
	await _setup_rescue()
	await _steps(3)
	check(not _any_message("[MED] A-SOL-04 cubre") and short.fire_control.suppress_blocker(THREAT).is_empty(),
		"COV-03: llega con su línea a la amenaza, pero con menos de %d balas no cubre" % CasualtyCare.COVER_FIRE_MIN_ROUNDS)
	check(not _any_message("[MED] A-SOL-03 cubre") and _lab.care.cover_fire_count == 0,
		"COV-02: nadie cubre (%s)" % [_messages.filter(func(t: String) -> bool: return t.contains("cubre"))])
	var recovered := await _until(_got_up, 30 * TICKS)
	check(recovered, "COV-02: el rescate sigue igual y se levanta («%s»)" % _victim.health.describe())


# --- SHL-01, SHL-02 (D105): estabilizado sin botiquín, a cubierto ------------------------------------------

func _check_shelter() -> void:
	for unit in _lab.units:
		unit.supplies.charges = 0
	_rescuer = _unit("A-SOL-01")
	_victim = _unit("A-SOL-02")
	_rescuer.global_position = RESCUER_START
	_victim.global_position = VICTIM_IN_LANE
	await _h.wait_physics(2)
	_refresh_threat()
	# JUG-053 (D237): la bala en la cabeza mata; para dejarlo crítico, 30 de daño de más en el cuerpo
	# (`critical_overkill`, la otra regla del crítico). Lo que se mide después no cambia.
	_hit(_victim, 130.0, "body")
	var ids: Array[String] = [_rescuer.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.CPR, ids, _victim.global_position, _victim.entity_id))
	var stabilized := await _until(_stabilized_and_free, roundi((HealthComponent.CPR_SECONDS + 4.0) * TICKS))
	check(stabilized and _any_message("[MED] A-SOL-02 estabilizado por A-SOL-01 (RCP)"), "SHL-01: RCP sin botiquines: estabilizado en el suelo")
	var lying_at := _victim.global_position
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.TREAT, ids, _victim.global_position, _victim.entity_id))
	check(result.accepted_actor_ids == ids, "SHL-01: sin botiquín, la orden TREAT al estabilizado expuesto se acepta para ponerlo a cubierto (%s)" % [result.reason_by_actor])
	await _step()
	check(_lab.care.describe(_rescuer.entity_id) == "yendo a poner a cubierto a A-SOL-02", "SHL-01: ficha «%s»" % _lab.care.describe(_rescuer.entity_id))
	var done := await _until(func() -> bool: return not _lab.care.is_caring(_rescuer.entity_id), 30 * TICKS)
	var protection := RescuePlanner.lying_protection(_space(), _victim.global_position, _threats())
	check(done and _any_message("[MED] A-SOL-01 deja a A-SOL-02 a cubierto (protegido") and _messages.any(func(t: String) -> bool: return t.contains("sin botiquín: A-SOL-02 pide evacuación")),
		"SHL-01: lo arrastra y lo deja a cubierto; pide evacuación (%s)" % [_messages.filter(func(t: String) -> bool: return t.contains("cubierto"))])
	check(GroundMath.flat_distance(lying_at, _victim.global_position) > 2.0 and protection >= RescuePlanner.PROTECTED
			and _victim.health.state == HealthComponent.State.STABILIZED and _lab.care.sheltered_count == 1,
		"SHL-01: movido %.1f m, protegido %d %%, sigue estabilizado (no se cura sin botiquín)" % [GroundMath.flat_distance(lying_at, _victim.global_position), roundi(protection * 100.0)])
	var again := _lab.dispatcher.submit(_h.command(Command.Kind.TREAT, ids, _victim.global_position, _victim.entity_id))
	var reason: String = again.reason_by_actor.get(_rescuer.entity_id, "")
	check(again.accepted_actor_ids.is_empty() and reason.begins_with(CasualtyCare.NO_SUPPLIES),
		"SHL-02: una vez a cubierto, sin botiquín se rechaza («%s»)" % reason)
	check(_violations.is_empty(), "SHL-01: sin violaciones %s" % [_violations])


func _stabilized_and_free() -> bool:
	return _victim.health.state == HealthComponent.State.STABILIZED and not _lab.care.is_caring(_rescuer.entity_id)


# --- SPT-01 (D105): se arrodilla en el lado protegido --------------------------------------------------------

## Herido pegado a la cara sur de la pared del carril, junto a su extremo este (protegido
## tumbado). El rescatista llega desde el norte rodeando ese extremo, que ve la amenaza (al
## noreste): sin elegir lado se arrodillaría allí, a la vista. Debe tratarlo desde el oeste.
func _check_treat_spot() -> void:
	_rescuer = _unit("A-SOL-01")
	_victim = _unit("A-SOL-02")
	var behind_wall := Vector3(12.6, 0, LabCasualty.DRAG_LANE_Z - 0.9)
	_rescuer.global_position = Vector3(12, 0, LabCasualty.DRAG_LANE_Z + 3.0)
	_victim.global_position = behind_wall
	await _h.wait_physics(2)
	_refresh_threat()
	_hit(_victim, 100.0)
	var ids: Array[String] = [_rescuer.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.TREAT, ids, _victim.global_position, _victim.entity_id))
	var treating := await _until(func() -> bool: return _victim.health.is_treatment_active(), 15 * TICKS)
	var kneel := _rescuer.global_position + Vector3.UP * CasualtyCare.KNEEL_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(THREAT + Vector3.UP * Soldier.EYE_HEIGHT, kneel, 1)
	var hidden := not _space().intersect_ray(query).is_empty()
	check(treating and hidden,
		"SPT-01: lo trata desde el lado tapado por la pared (en %s; tapado de rodillas: %s)" % [_rescuer.global_position, hidden])
	var recovered := await _until(_got_up, 8 * TICKS)
	check(recovered, "SPT-01: y se levanta («%s»)" % _victim.health.describe())
