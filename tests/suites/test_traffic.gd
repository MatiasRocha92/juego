extends TestSuite

## RTS-038: turnos de salida y que no se choquen al entrar y salir de cobertura.
## - TRF-01 (D142): seis en fila en una pared pasan a otra (ocupar línea): antes de salir se
##   ponen de acuerdo (nadie avanza antes de AGREE_SECONDS) y salen escalonados; nadie pasa a
##   menos de CONTACT de otro y todos llegan sin bloqueo.
## - TRF-02 (D142): dos órdenes a la vez y la ruta de uno pasa por donde está el otro: sale antes
##   el otro, el primero espera su turno sin caminar en el sitio y no se tocan.
## - TRF-03 (D142): uno solo no espera; una orden autónoma tampoco.
## - TRF-04 (D142, D144): avance táctico desde el campo (reagruparse en la primera cobertura y
##   saltos con la fila de la pared): nadie empuja a otro (PUSH) ni se atasca más de un segundo.
## - TRF-05 (D145): seis en fila en una pared, MOVE rodeando el muro: los huecos de delante son
##   para los que tienen menos ruta (los de la esquina) y la salida no roza a los que siguen
##   sentados; nadie se toca.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const FATAL_DAMAGE: float = 10000.0
## Dos soldados a menos de esto (con uno en marcha) se están chocando.
const CONTACT: float = 0.75
## Empujón: más cerca que dos puestos vecinos de una pared (0,8 m). En el avance, dos que se
## sientan en puestos vecinos pasan un momento a unos 0,74 m sin empujarse.
const PUSH: float = 0.7
## Atasco: en marcha, sin esperar, a menos de esta velocidad.
const JAM_SPEED: float = 0.3
## Puestos al sur del muro alto del sur (cada 0,8 m) y destino de la línea en el muro oeste.
const WALL_Z: float = -26.1
const WEST_LINE: Vector3 = Vector3(-10.5, 0, -27.5)
const ADVANCE_TO: Vector3 = Vector3(0, 0, -45)
const WALL_MOVE_TO: Vector3 = Vector3(0, 0, -5)

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	for check_step: Callable in [_check_wall_to_wall, _check_route_through, _check_no_wait, _check_field_advance,
			_check_wall_move]:
		_lab = await _h.open()
		await _clear_field()
		await check_step.call()
		await _h.close_lab()
	await _h.dispose()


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


func _post_at(point: Vector3) -> CoverCandidate:
	var best: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(point, 1.5, point):
		if best == null or candidate.position.distance_to(point) < best.position.distance_to(point):
			best = candidate
	return best


## Los seis en fila en la cara sur del muro alto, a cubierto.
func _to_wall(blues: Array[Soldier]) -> void:
	for i in blues.size():
		var post := _post_at(Vector3(-2.0 + i * 0.8, 0, WALL_Z))
		blues[i].global_position = post.position
		_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, [blues[i].entity_id] as Array[String], post.position,
			post.candidate_id))
	await _h.wait_physics(90)


## Choques (pares-cuadro a menos de CONTACT con uno en marcha) y el atasco más largo (s) hasta
## que nadie se mueve, como mucho `frames` cuadros.
func _watch(blues: Array[Soldier], frames: int, contact: float = CONTACT) -> Dictionary:
	var contacts := 0
	var slow: Dictionary = {}
	var longest_jam := 0
	var idle := 0
	for frame in frames:
		await tree.physics_frame
		var anyone := false
		for unit in blues:
			var locomotion := unit.locomotion
			anyone = anyone or locomotion.is_moving or _lab.bounds.is_advancing(unit.entity_id)
			if locomotion.is_moving and not locomotion.is_holding() and GroundMath.flat(unit.velocity).length() < JAM_SPEED:
				slow[unit] = slow.get(unit, 0) + 1
				longest_jam = maxi(longest_jam, slow[unit])
			else:
				slow[unit] = 0
		for i in blues.size():
			for j in range(i + 1, blues.size()):
				if (blues[i].locomotion.is_moving or blues[j].locomotion.is_moving) \
						and GroundMath.flat_distance(blues[i].global_position, blues[j].global_position) < contact:
					contacts += 1
		idle = 0 if anyone else idle + 1
		if idle > TICKS:
			break
	return {"contacts": contacts, "jam": longest_jam / float(TICKS)}


func _check_wall_to_wall() -> void:
	var blues := _blues()
	await _to_wall(blues)
	var blocked: Array = []
	for unit in blues:
		unit.locomotion.move_finished.connect(func(outcome: OrderOutcome.Kind) -> void:
			if outcome == OrderOutcome.Kind.BLOCKED:
				blocked.append(unit.entity_id))
	var start := {}
	var tracker := func() -> void:
		for unit in blues:
			if not start.has(unit) and unit.locomotion.is_moving and not unit.locomotion.is_holding() \
					and GroundMath.flat(unit.velocity).length() > 0.5:
				start[unit] = _lab.clock.tick
	tree.physics_frame.connect(tracker)
	var issued := _lab.clock.tick
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.OCCUPY_COVER_LINE, _h.ids_of(blues), WEST_LINE))
	var watched: Dictionary = await _watch(blues, 30 * TICKS)
	tree.physics_frame.disconnect(tracker)
	check(result.accepted_actor_ids.size() == blues.size(), "TRF-01: los seis aceptan la línea del muro oeste")
	var first := INF
	var ticks: Array = start.values()
	ticks.sort()
	for tick: int in ticks:
		first = minf(first, tick - issued)
	check(start.size() == blues.size() and first >= roundi(TrafficCoordinator.AGREE_SECONDS * TICKS) - 1,
		"TRF-01: se ponen de acuerdo antes de salir (el primero sale a los %.2f s)" % (first / TICKS))
	var stagger := roundi(TrafficCoordinator.STAGGER_SECONDS * TICKS)
	var spread: bool = ticks.size() >= 2 and ticks[ticks.size() - 1] - ticks[0] >= stagger * (blues.size() - 2)
	var relative: Array = []
	for tick: int in ticks:
		relative.append(tick - issued)
	check(spread, "TRF-01: salen escalonados, no a la vez (salidas en los cuadros %s)" % [relative])
	check(watched["contacts"] == 0, "TRF-01: nadie se choca con otro (%d pares-cuadro a < %.2f m)" % [watched["contacts"], CONTACT])
	check(blocked.is_empty() and watched["jam"] < 1.0,
		"TRF-01: llegan sin bloqueos ni atascos (bloqueados %s, atasco más largo %.1f s)" % [blocked, watched["jam"]])
	var seated := 0
	for unit in blues:
		if not unit.locomotion.is_moving \
				and GroundMath.flat_distance(unit.global_position, result.destination_by_actor[unit.entity_id]) < 0.6:
			seated += 1
	check(seated == blues.size(), "TRF-01: todos acaban en su puesto del muro oeste (%d de %d)" % [seated, blues.size()])


func _check_route_through() -> void:
	var blues := _blues()
	var front := blues[0]
	var back := blues[1]
	for i in range(2, blues.size()):
		blues[i].global_position = Vector3(-14.0 + i * 2.0, 0, -8)
	front.global_position = Vector3(2, 0, -15)
	back.global_position = Vector3(2, 0, -17)
	await _h.wait_physics(10)
	var waits := _lab.traffic.wait_count
	# El de detrás va hacia delante, pasando por donde está el otro; el otro sale de lado.
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, [back.entity_id] as Array[String], Vector3(2, 0, -5)))
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, [front.entity_id] as Array[String], Vector3(7, 0, -15)))
	var back_waited := false
	var walked_in_place := false
	var front_moved_first := false
	for frame in 2 * TICKS:
		await tree.physics_frame
		if back.locomotion.wait_turn:
			back_waited = true
			var animation := back.visual().active_animation() if back.visual() != null else ""
			walked_in_place = walked_in_place or animation.begins_with("walk") or StringName(animation) in SoldierVisual.RUN_CLIPS
			front_moved_first = front_moved_first or GroundMath.flat(front.velocity).length() > 0.5
	var watched: Dictionary = await _watch([front, back] as Array[Soldier], 10 * TICKS)
	check(back_waited and front_moved_first and _lab.traffic.wait_count > waits,
		"TRF-02: la ruta pasa por donde está el otro: sale antes el otro y este espera su turno")
	check(not walked_in_place, "TRF-02: mientras espera no camina en el sitio")
	check(watched["contacts"] == 0, "TRF-02: no se tocan (%d pares-cuadro)" % watched["contacts"])
	check(not back.locomotion.is_moving and GroundMath.flat_distance(back.global_position, Vector3(2, 0, -5)) < 0.6,
		"TRF-02: el que esperó llega a su destino")


func _check_no_wait() -> void:
	var blues := _blues()
	var alone := blues[0]
	alone.global_position = Vector3(2, 0, -15)
	await _h.wait_physics(10)
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, [alone.entity_id] as Array[String], Vector3(2, 0, -8)))
	await _h.wait_physics(2)
	check(not alone.locomotion.wait_turn and not _lab.traffic.is_waiting(alone.entity_id),
		"TRF-03: uno solo no espera turno")
	var diver := blues[1]
	var post := _post_at(Vector3(-2.0, 0, WALL_Z))
	var others := blues.slice(2)
	var group: Array[Soldier] = []
	group.assign(others)
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, _h.ids_of(group), Vector3(10, 0, -10)))
	var command := _lab.dispatcher.create_command(Command.Kind.TAKE_COVER, Command.AUTONOMOUS_ISSUER_ID, Lab.FACTION_ID,
		[diver.entity_id] as Array[String], post.position, post.candidate_id)
	_lab.dispatcher.submit(command)
	await _h.wait_physics(2)
	check(diver.locomotion.is_moving and not diver.locomotion.wait_turn,
		"TRF-03: la orden autónoma (ponerse a cubierto) no espera turno")


func _check_field_advance() -> void:
	var blues := _blues()
	var blocked: Array = []
	for unit in blues:
		unit.locomotion.move_finished.connect(func(outcome: OrderOutcome.Kind) -> void:
			if outcome == OrderOutcome.Kind.BLOCKED:
				blocked.append(unit.entity_id))
	_lab.dispatcher.submit(_h.command(Command.Kind.ADVANCE_BY_BOUNDS, _h.ids_of(blues), ADVANCE_TO))
	var watched: Dictionary = await _watch(blues, 60 * TICKS, PUSH)
	check(watched["contacts"] == 0, "TRF-04: en el avance desde el campo nadie empuja a otro (%d pares-cuadro a < %.2f m)" % [
		watched["contacts"], PUSH])
	check(blocked.is_empty() and watched["jam"] < 1.0,
		"TRF-04: sin bloqueos ni atascos de más de 1 s (bloqueados %s, atasco más largo %.1f s)" % [blocked, watched["jam"]])
	var advancing := 0
	for unit in blues:
		advancing += 1 if _lab.bounds.is_advancing(unit.entity_id) else 0
	check(advancing == 0, "TRF-04: el avance termina (%d aún en el avance)" % advancing)


func _check_wall_move() -> void:
	var blues := _blues()
	await _to_wall(blues)
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, _h.ids_of(blues), WALL_MOVE_TO))
	var watched: Dictionary = await _watch(blues, 30 * TICKS)
	check(result.accepted_actor_ids.size() == blues.size(), "TRF-05: los seis aceptan la marcha")
	check(watched["contacts"] == 0, "TRF-05: nadie se toca al salir de la pared y rodearla (%d pares-cuadro)" % watched["contacts"])
	check(watched["jam"] < 1.0, "TRF-05: sin atascos de más de 1 s (%.1f s)" % watched["jam"])
