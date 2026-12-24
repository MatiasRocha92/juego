extends TestSuite

## RTS-036: marcha en grupo, fila en la pared y rescate siempre a cubierto.
## - SEC-01 (D137, D140): cuatro en doble columna caminando: los dos de delante barren poco al
##   frente y los de detrás el flanco de su columna (izquierda a la izquierda, derecha a la
##   derecha), sin guardia alta por llevar a uno delante. SEC-02: en fila, el primero al frente
##   y los demás se alternan.
## - FORM-01 (D140): los destinos de una marcha de grupo son una doble columna, a COLUMN_GAP de
##   lado e INTERVAL de fondo, cada uno en el orden que lleva. FORM-02: saliendo amontonados,
##   las columnas se abren y nadie va pegado a otro; solo se afloja el paso al salir (D211).
## - REG-01 (D137, D140): quien se quedó atrás corre hasta alcanzar al grupo y vuelve al paso.
## - STK-01 (D139): en un avance por saltos, una pareja en fila en la misma cara de una pared sale
##   uno tras otro: el de detrás toca el hombro (animación del toque) del que está en el borde por
##   el que pasan, que sale al apretón; el de detrás sale cuando el primero se ha alejado.
##   STK-02: separados en la misma cara no hay fila. STK-03 (D141): todo el escuadrón en fila en
##   una pared sale en orden desde el borde: binomios de la fila, cada uno sube al borde, toque
##   y salida uno tras otro.
## - RSC-01 (D138): sin amenazas conocidas, un herido al descubierto se arrastra a cubierto antes
##   de tratarlo y allí queda bien cubierto.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const FATAL_DAMAGE: float = 10000.0
const LANE_TO: Vector3 = Vector3(14, 0, 8)
## Margen de la mirada sobre su sector (rad).
const SECTOR_TOLERANCE: float = 0.05
## Puestos al sur del muro alto del sur (cara SouthMainTallWall:0, cada 0,8 m) y del muro oeste.
const TALL_WALL_SPOTS: Array[Vector3] = [Vector3(2.0, 0, -25.9), Vector3(1.2, 0, -25.9)]
const WEST_WALL_SPOTS: Array[Vector3] = [Vector3(-10.2, 0, -25.9), Vector3(-11.0, 0, -25.9)]
const APART_SPOTS: Array[Vector3] = [Vector3(2.0, 0, -25.9), Vector3(-2.0, 0, -25.9)]
const ADVANCE_TO: Vector3 = Vector3(0, 0, 0)
const OPEN_VICTIM: Vector3 = Vector3(3, 0, -15)

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	for check_step: Callable in [_check_line_sectors, _check_column_sectors, _check_formation_slots,
			_check_formation_opens, _check_regroup]:
		_lab = await _h.open()
		_quiet_lab()
		await check_step.call()
		await _h.close_lab()
	await _h.dispose()

	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	for check_step: Callable in [_check_stack, _check_no_stack_apart, _check_wall_start, _check_rescue_to_cover]:
		_lab = await _h.open()
		await _clear_field()
		await check_step.call()
		await _h.close_lab()
	await _h.dispose()


# --- Preparación -------------------------------------------------------------------------------

func _quiet_lab() -> void:
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	_lab.care.enabled = false
	var hostile: Array[String] = _h.ids_of(_lab.hostile_units)
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, hostile, Vector3.ZERO, "", LabField.HOSTILE_FACTION_ID)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)


func _clear_field() -> void:
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	for unit in _lab.units:
		if unit.faction_id == LabField.HOSTILE_FACTION_ID:
			_lab.damage.apply(_lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal",
				FATAL_DAMAGE, _lab.clock.tick))
	await _h.wait_physics(2)


func _blues() -> Array[Soldier]:
	var blues: Array[Soldier] = []
	for unit in _lab.units:
		if unit.faction_id == Lab.FACTION_ID and unit.is_capable():
			blues.append(unit)
	return blues


func _spawn_group(positions: Array[Vector3]) -> Array[Soldier]:
	var group: Array[Soldier] = []
	for position in positions:
		group.append(_lab.spawn_soldier(Lab.FACTION_ID, position, Vector3.BACK))
	await _h.wait_physics(2)
	return group


func _forget_all(units: Array[Soldier]) -> void:
	for unit in units:
		for record in unit.memory.records():
			unit.memory.forget(record.key)


## El puesto de cobertura más cercano a `point`.
func _post_at(point: Vector3) -> CoverCandidate:
	var best: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(point, 1.5, point):
		if best == null or candidate.position.distance_to(point) < best.position.distance_to(point):
			best = candidate
	return best


# --- SEC-01 y SEC-02: sectores de la marcha en grupo --------------------------------------------

func _check_line_sectors() -> void:
	# Mirando al norte (+z), la izquierda es +x. Doble columna: 4 m de lado y de fondo.
	var group := await _spawn_group([Vector3(16, 0, -22), Vector3(12, 0, -22), Vector3(16, 0, -26),
		Vector3(12, 0, -26)] as Array[Vector3])
	var labels := {group[0]: "delante a la izquierda", group[1]: "delante a la derecha",
		group[2]: "detrás a la izquierda", group[3]: "detrás a la derecha"}
	var wanted := {group[0]: MarchDiscipline.Sector.FRONT, group[1]: MarchDiscipline.Sector.FRONT,
		group[2]: MarchDiscipline.Sector.LEFT, group[3]: MarchDiscipline.Sector.RIGHT}
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, _h.ids_of(group), LANE_TO))
	var low := {}
	var high := {}
	var sectors_ok := true
	var guarded := 0
	for frame in TICKS * 6:
		await tree.physics_frame
		if frame < TICKS * 2:
			continue
		for unit: Soldier in group:
			if not unit.scan.is_sweeping():
				continue
			sectors_ok = sectors_ok and _lab.march.sector_of(unit.entity_id) == wanted[unit]
			low[unit] = minf(low.get(unit, INF), unit.scan.yaw)
			high[unit] = maxf(high.get(unit, -INF), unit.scan.yaw)
			if unit == group[2] or unit == group[3]:
				guarded += 1 if unit.scan.masked else 0
	check(sectors_ok, "SEC-01: en doble columna, los de delante al frente y los de detrás a su flanco")
	for unit: Soldier in [group[0], group[1]]:
		check(low.has(unit) and low[unit] >= -MarchDiscipline.FRONT_HALF - SECTOR_TOLERANCE
				and high[unit] <= MarchDiscipline.FRONT_HALF + SECTOR_TOLERANCE and high[unit] - low[unit] > 0.2,
			"SEC-01: el de %s barre poco al frente (%.0f° a %.0f°)" % [labels[unit], rad_to_deg(low.get(unit, 0.0)),
				rad_to_deg(high.get(unit, 0.0))])
	for unit: Soldier in [group[2], group[3]]:
		var side := 1.0 if unit == group[2] else -1.0
		var near := minf(low.get(unit, 0.0) * side, high.get(unit, 0.0) * side)
		var far := maxf(low.get(unit, 0.0) * side, high.get(unit, 0.0) * side)
		check(low.has(unit) and near >= MarchDiscipline.SIDE_CENTER - MarchDiscipline.SIDE_HALF - SECTOR_TOLERANCE
				and far <= MarchDiscipline.SIDE_CENTER + MarchDiscipline.SIDE_HALF + SECTOR_TOLERANCE,
			"SEC-01: el de %s barre su flanco, de %.0f° a %.0f° hacia allí" % [labels[unit], rad_to_deg(near), rad_to_deg(far)])
	check(guarded == 0, "SEC-01: los de detrás apuntan a su flanco, sin guardia alta por el de delante (%d cuadros)" % guarded)


func _check_column_sectors() -> void:
	var group := await _spawn_group([Vector3(14, 0, -22), Vector3(14, 0, -24.5), Vector3(14, 0, -27)] as Array[Vector3])
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, _h.ids_of(group), LANE_TO))
	await _h.wait_physics(MarchDiscipline.CHECK_TICKS * 2 + 1)
	var got := group.map(func(unit: Soldier) -> int: return _lab.march.sector_of(unit.entity_id))
	check(got == [MarchDiscipline.Sector.FRONT, MarchDiscipline.Sector.LEFT, MarchDiscipline.Sector.RIGHT],
		"SEC-02: en fila, el primero al frente y los demás a izquierda y derecha (%s)" % [got])


# --- FORM-01 y FORM-02: doble columna -----------------------------------------------------------

func _check_formation_slots() -> void:
	# Mirando al norte: los dos de delante (z -22) a la fila delantera, cada uno en su columna.
	var group := await _spawn_group([Vector3(15, 0, -22), Vector3(13, 0, -22), Vector3(15.5, 0, -25),
		Vector3(12.5, 0, -25), Vector3(14, 0, -28)] as Array[Vector3])
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, _h.ids_of(group), LANE_TO))
	var slots: Array[Vector3] = []
	for unit in group:
		slots.append(result.destination_by_actor.get(unit.entity_id, Vector3.INF))
	var spaced := slots.all(func(slot: Vector3) -> bool: return slot.is_finite())
	for i in slots.size():
		for j in range(i + 1, slots.size()):
			spaced = spaced and GroundMath.flat_distance(slots[i], slots[j]) >= FormationPlanner.INTERVAL - 0.1
	check(spaced and slots.size() == 5, "FORM-01: cinco destinos a ≥ %.0f m unos de otros" % FormationPlanner.INTERVAL)
	# Al norte: fila = z más alto; columna izquierda = x más alto.
	var ordered: bool = slots[0].z > slots[2].z and slots[1].z > slots[3].z and slots[2].z > slots[4].z \
		and slots[0].x > slots[1].x and slots[2].x > slots[3].x \
		and absf(slots[0].x - slots[1].x - FormationPlanner.COLUMN_GAP) < 0.3 \
		and absf(slots[0].z - slots[2].z - FormationPlanner.INTERVAL) < 0.3
	check(ordered, "FORM-01: doble columna en el orden que llevan (%s)" % [slots.map(func(v: Vector3) -> String:
		return "(%.1f, %.1f)" % [v.x, v.z])])


func _check_formation_opens() -> void:
	# Seis amontonados (1,2 m) al sur; caminan 30 m al norte.
	var spots: Array[Vector3] = []
	for i in 6:
		spots.append(Vector3(13 + (i % 3) * 1.2, 0, -26 + floori(i / 3.0) * 1.2))
	var group := await _spawn_group(spots)
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, _h.ids_of(group), LANE_TO))
	var closest := INF
	var widest := 0.0
	var slowed := false
	var slowed_late := false
	# Margen de una comprobación de MarchDiscipline tras la salida (y la espera de turno, D142).
	var late := int((MarchDiscipline.DEPARTURE_SECONDS + 1.0) * TICKS) + MarchDiscipline.CHECK_TICKS
	for frame in TICKS * 8:
		await tree.physics_frame
		var easing := group.any(func(u: Soldier) -> bool: return u.locomotion.interval_pace < 1.0)
		slowed = slowed or easing
		slowed_late = slowed_late or easing and frame > late
		if frame < TICKS * 4:
			continue
		var left := -INF
		var right := INF
		for unit in group:
			left = maxf(left, unit.global_position.x)
			right = minf(right, unit.global_position.x)
			for other in group:
				if other != unit:
					closest = minf(closest, GroundMath.flat_distance(unit.global_position, other.global_position))
		widest = maxf(widest, left - right)
	check(slowed, "FORM-02: al salir amontonados, los de detrás aflojan el paso para abrir el intervalo")
	check(not slowed_late, "FORM-02: pasada la salida, nadie afloja el paso por llevar a otro delante (D211)")
	check(closest >= 2.5, "FORM-02: tras 4 s nadie va a menos de 2,5 m de otro (mínimo %.1f m)" % closest)
	check(widest >= FormationPlanner.COLUMN_GAP - 1.0, "FORM-02: las columnas se abren (%.1f m de lado)" % widest)


# --- REG-01: reagruparse ------------------------------------------------------------------------

func _check_regroup() -> void:
	var group := await _spawn_group([Vector3(15, 0, -20), Vector3(13, 0, -20), Vector3(14, 0, -29)] as Array[Vector3])
	var straggler: Soldier = group[2]
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, _h.ids_of(group), LANE_TO))
	var ran := false
	var walked_after := false
	var gap_after := INF
	var others_ran := false
	for frame in TICKS * 10:
		await tree.physics_frame
		if not straggler.locomotion.is_moving:
			break
		others_ran = others_ran or group[0].locomotion.is_sprinting() or group[1].locomotion.is_sprinting()
		if straggler.locomotion.is_sprinting():
			ran = true
		elif ran and not walked_after:
			walked_after = true
			gap_after = straggler.locomotion.remaining_path_length() \
				- minf(group[0].locomotion.remaining_path_length(), group[1].locomotion.remaining_path_length())
	check(ran and _lab.march.catch_up_count >= 1, "REG-01: el que se quedó 9 m atrás corre para alcanzarlos")
	check(walked_after and gap_after < MarchDiscipline.CATCH_UP_BEHIND,
		"REG-01: al alcanzarlos vuelve al paso (%.1f m de ruta más que el primero)" % gap_after)
	check(not others_ran, "REG-01: los demás siguen al paso")


# --- STK-01 y STK-02: fila en la pared ----------------------------------------------------------

## Cuatro azules (sin el líder) en dos parejas: `pair` en la cara del muro alto y la otra en el
## muro oeste, a su derecha mirando al norte; el resto, lejos.
func _place_pairs(pair: Array[Vector3]) -> Array[Soldier]:
	var blues := _blues()
	var leader := _lab.squads.leader_of(_lab.squads.squad_of(blues[0].entity_id))
	var four: Array[Soldier] = []
	for unit in blues:
		if unit != leader and four.size() < 4:
			four.append(unit)
	var spots: Array[Vector3] = pair + WEST_WALL_SPOTS
	for i in four.size():
		var post := _post_at(spots[i])
		four[i].global_position = post.position
		_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, [four[i].entity_id] as Array[String], post.position,
			post.candidate_id))
	for unit in blues:
		if not four.has(unit):
			unit.global_position = Vector3(20 + blues.find(unit), 0, -40)
	await _h.wait_physics(TICKS + 30)
	return four


func _check_stack() -> void:
	var four := await _place_pairs(TALL_WALL_SPOTS)
	var pair: Array[Soldier] = [four[0], four[1]]
	_lab.dispatcher.submit(_h.command(Command.Kind.ADVANCE_BY_BOUNDS, _h.ids_of(four), ADVANCE_TO))
	var tap_tick := -1
	var tapper: Soldier = null
	var tap_animation := ""
	var start_tick := {}
	var leader_distance_at_follow := 0.0
	for frame in TICKS * 15:
		await tree.physics_frame
		for unit in pair:
			if tap_tick < 0 and unit.is_tapping():
				tap_tick = _lab.clock.tick
				tapper = unit
			if tapper == unit and unit.is_tapping():
				tap_animation = unit.visual().active_animation()
			if not start_tick.has(unit) and unit.locomotion.is_moving:
				start_tick[unit] = _lab.clock.tick
				var other: Soldier = pair[1] if unit == pair[0] else pair[0]
				if start_tick.has(other):
					leader_distance_at_follow = GroundMath.flat_distance(other.global_position, unit.global_position)
		if start_tick.size() == 2:
			break
	check(_lab.bounds.stack_count >= 1 and tapper != null, "STK-01: la pareja en la misma cara sale en fila (%d filas)" % _lab.bounds.stack_count)
	if tapper == null:
		return
	var leader: Soldier = pair[1] if tapper == pair[0] else pair[0]
	check(tapper.tap_target_id == leader.entity_id and tap_animation.ends_with("tap_shoulder"),
		"STK-01: %s toca el hombro de %s («%s»)" % [tapper.entity_id, leader.entity_id, tap_animation])
	check(start_tick.has(leader) and start_tick[leader] - tap_tick >= roundi(BoundingAdvance.TAP_GO_SECONDS * TICKS) - 1
			and (not start_tick.has(tapper) or start_tick[tapper] > start_tick[leader]),
		"STK-01: el tocado sale primero, al apretón (%.2f s tras el toque)" % [(start_tick.get(leader, tap_tick) - tap_tick) / float(TICKS)])
	check(start_tick.has(tapper) and (leader_distance_at_follow >= BoundingAdvance.STACK_CLEAR_DISTANCE - 0.1
			or start_tick[tapper] - start_tick[leader] >= roundi(BoundingAdvance.STACK_MAX_WAIT_SECONDS * TICKS) - 1),
		"STK-01: el de detrás sale cuando el primero se ha alejado (%.1f m)" % leader_distance_at_follow)
	# El que sale primero es el del borde por el que pasan: hacia su puesto nuevo.
	var exit_sign := signf(leader.global_position.x - tapper.global_position.x)
	var first_x: float = TALL_WALL_SPOTS[0].x if leader == four[0] else TALL_WALL_SPOTS[1].x
	var other_x: float = TALL_WALL_SPOTS[1].x if leader == four[0] else TALL_WALL_SPOTS[0].x
	check(signf(first_x - other_x) != 0.0 and exit_sign == signf(leader.locomotion.target.x - first_x),
		"STK-01: sale primero el del borde hacia donde van (%s, de x = %.1f hacia x = %.1f)" % [leader.entity_id, first_x,
			leader.locomotion.target.x])
	var finished := false
	for frame in TICKS * 60:
		if not four.any(func(u: Soldier) -> bool: return _lab.bounds.is_advancing(u.entity_id)):
			finished = true
			break
		await tree.physics_frame
	check(finished and _lab.bounds.tap_count >= 2, "STK-01: el avance termina (%d toques)" % _lab.bounds.tap_count)


func _check_no_stack_apart() -> void:
	var four := await _place_pairs(APART_SPOTS)
	var placed: Array[Soldier] = [four[0], four[1]]
	var posts := {}
	for unit in placed:
		var evaluation := CoverEvaluation.new()
		evaluation.position = unit.global_position + Vector3(0, 0, 12)
		posts[unit.entity_id] = evaluation
	check(_lab.bounds.stack_order(placed, posts, ADVANCE_TO).is_empty(),
		"STK-02: a 4 m en la misma cara no están en fila")
	var tight: Array[Soldier] = [four[2], four[3]]
	for unit in tight:
		var evaluation := CoverEvaluation.new()
		evaluation.position = unit.global_position + Vector3(-6, 0, 12)
		posts[unit.entity_id] = evaluation
	var order := _lab.bounds.stack_order(tight, posts, ADVANCE_TO)
	check(order.size() == 2 and order[0].global_position.x < order[1].global_position.x,
		"STK-02: juntos en el muro oeste y yendo hacia el oeste, primero el del extremo oeste (%s)" % [_h.ids_of(order)])


func _check_wall_start() -> void:
	# Los seis, en fila en la cara sur del muro alto (cada 0,8 m), y avance al norte.
	var blues := _blues()
	for i in blues.size():
		var post := _post_at(Vector3(-2.0 + i * 0.8, 0, -26.1))
		blues[i].global_position = post.position
		_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, [blues[i].entity_id] as Array[String], post.position,
			post.candidate_id))
	await _h.wait_physics(TICKS + 30)
	var wall_x := {}
	for unit in blues:
		wall_x[unit] = unit.global_position.x
	var command := _h.command(Command.Kind.ADVANCE_BY_BOUNDS, _h.ids_of(blues), ADVANCE_TO)
	_lab.dispatcher.submit(command)
	await _h.wait_physics(2)
	var elements := _lab.bounds.elements_of(command.command_id)
	check(_lab.bounds.wall_start_count == 1 and elements.size() == 3,
		"STK-03: el escuadrón empieza en fila en la pared: 3 binomios de la fila %s" % [elements])
	var first_go := {}
	var tapped := {}
	for frame in TICKS * 40:
		await tree.physics_frame
		for unit in blues:
			if not first_go.has(unit) and unit.locomotion.is_moving \
					and _lab.dispatcher.order_kind(unit.entity_id) == "TAKE_COVER":
				first_go[unit] = _lab.clock.tick
			if unit.is_tapping():
				tapped[unit.tap_target_id] = true
		if first_go.size() == blues.size():
			break
	# Orden de salida = orden de la fila desde el borde (el del primer binomio está en un extremo).
	var leaving: Array = first_go.keys()
	leaving.sort_custom(func(a: Soldier, b: Soldier) -> bool: return first_go[a] < first_go[b])
	var xs: Array = leaving.map(func(unit: Soldier) -> float: return wall_x[unit])
	var monotonic := xs.size() == blues.size()
	for i in range(1, xs.size()):
		monotonic = monotonic and signf(xs[i] - xs[i - 1]) == signf(xs[xs.size() - 1] - xs[0])
	check(monotonic, "STK-03: salen uno tras otro desde el borde (x en la pared por orden de salida: %s)" % [xs.map(
		func(x: float) -> String: return "%.1f" % x)])
	check(_lab.bounds.tap_count >= 2 and tapped.size() >= 2,
		"STK-03: en cada binomio el de detrás toca al que sale (%d toques)" % _lab.bounds.tap_count)


# --- RSC-01: siempre a cubierto -----------------------------------------------------------------

func _check_rescue_to_cover() -> void:
	var blues := _blues()
	var victim: Soldier = blues[1]
	var rescuer: Soldier = blues[2]
	victim.global_position = OPEN_VICTIM
	rescuer.global_position = OPEN_VICTIM + Vector3(1, 0, 0)
	await _h.wait_physics(2)
	_lab.damage.apply(_lab.damage.new_event("test", victim.entity_id, victim.get_center(), "bullet", 100.0, _lab.clock.tick))
	_forget_all(blues)
	var plan := _lab.care.plan_for(rescuer, victim)
	check(not plan.in_place and plan.assumed and plan.protection >= RescuePlanner.WELL_COVERED,
		"RSC-01: sin amenazas conocidas, al descubierto: a cubierto (%s)" % plan.describe())
	var messages: Array[String] = []
	_lab.dispatcher.message.connect(func(text: String) -> void: messages.append(text))
	_lab.dispatcher.submit(_h.command(Command.Kind.TREAT, [rescuer.entity_id] as Array[String], victim.global_position,
		victim.entity_id))
	var treated_at := Vector3.INF
	for frame in TICKS * 30:
		await tree.physics_frame
		if victim.health.is_treatment_active() and not treated_at.is_finite():
			treated_at = victim.global_position
		if victim.health.state == HealthComponent.State.WOUNDED_MOBILE:
			break
	check(messages.any(func(text: String) -> bool: return text.begins_with("[MED] %s agarra a %s por el chaleco" % [
			rescuer.entity_id, victim.entity_id])),
		"RSC-01: primero lo arrastra")
	check(treated_at.is_finite() and GroundMath.flat_distance(treated_at, OPEN_VICTIM) > 2.0
			and victim.health.state == HealthComponent.State.WOUNDED_MOBILE,
		"RSC-01: lo trata a cubierto, a %.1f m de donde cayó, y se levanta" % GroundMath.flat_distance(treated_at, OPEN_VICTIM))
	var none: Array[ThreatRecord] = []
	var after := RescuePlanner.plan(victim.get_world_3d().direct_space_state, _lab.navigation_region.get_navigation_map(), RID(),
		_lab.cover.candidates_near(treated_at, 5.0, treated_at), null, treated_at, none, INF, rescuer.entity_id)
	check(after.in_place and after.reason.begins_with("ya está bien cubierto tras"),
		"RSC-01: donde lo trató está bien cubierto («%s»)" % after.describe())
