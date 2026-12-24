extends TestSuite

## RTS-003 etapa 3: orden de escuadrón «ocupar la línea de cobertura» en el laboratorio de
## cobertura (criterios M3-18 a M3-21; M3-22 es la prueba de 10 minutos). La línea de A está
## tras las paredes de z = −16 y A aparece al norte de ella, en z = −10.

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
## A ≤ 12 m: los tres puestos de la pared baja oeste y los dos de la pared alta.
const WEST_LINE: Vector3 = Vector3(-8, 0, -16.9)
const WEST_LINE_POSTS: int = 5
## A ≤ 12 m solo quedan los tres de la pared baja oeste.
const FAR_WEST: Vector3 = Vector3(-17, 0, -16.9)
## A más de 25 m de cualquier cobertura.
const OPEN_GROUND: Vector3 = Vector3(-25, 0, 10)
const ARRIVE_TIMEOUT_FRAMES: int = 60 * 20
const DECISION_TIMEOUT_FRAMES: int = 60 * 25
const STILL_FRAMES: int = 60
const STOP_AFTER_FRAMES: int = 30

var _h: LabHarness
var _lab: Lab
var _messages: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	await _open(false)
	await _check_occupy_line()
	await _h.close_lab()

	await _open(false)
	await _check_rejections()
	await _h.close_lab()

	await _open(false)
	await _check_second_squad()
	await _h.close_lab()

	await _open(false)
	await _check_member_stop()
	await _h.close_lab()

	await _open(true)
	await _check_after_occupying()
	await _h.close_lab()
	await _h.dispose()


## Sin fuego, y B sin IA de cobertura: va a sus puestos por orden del laboratorio y se queda.
## `cover_ai` enciende la de A.
func _open(cover_ai: bool) -> void:
	_lab = await _h.open()
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = cover_ai
	_lab.autonomous_cover.disabled_factions.append(LabCover.HOSTILE_FACTION_ID)
	_messages.clear()
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))


# --- M3-18: cada miembro, un puesto distinto de la línea ----------------------------------

func _check_occupy_line() -> void:
	var ids := _h.ids_of(_lab.player_units)
	# El plan solo calcula: pedirlo antes de la orden no cambia nada y debe coincidir con ella.
	var plan := _lab.squad.plan_cover_line(_lab.player_units, WEST_LINE)
	check(plan.candidate_ids.size() == WEST_LINE_POSTS,
		"la línea junto al punto tiene %d puestos libres (%s)" % [WEST_LINE_POSTS, plan.candidate_ids])
	var result := _submit_line(ids, WEST_LINE)
	check(result.accepted_actor_ids.size() == 4, "los 4 aceptan la orden de ocupar la línea %s" % [result.reason_by_actor])
	var posts := _posts_of(ids)
	check(posts.size() == 4 and _distinct(posts), "cada uno reserva un puesto distinto antes de salir %s" % [posts])
	var same_as_plan := true
	var in_line := true
	for actor_id: String in posts:
		same_as_plan = same_as_plan and plan.post_of(actor_id) == posts[actor_id]
		in_line = in_line and plan.candidate_ids.has(posts[actor_id])
		var destination: Vector3 = result.destination_by_actor[actor_id]
		in_line = in_line and GroundMath.flat_distance(destination, _lab.cover.get_candidate(posts[actor_id]).position) \
			< CommandDispatcher.MAX_TARGET_OFFSET
	check(in_line, "los puestos son de esa línea y el destino de cada uno es su puesto")
	check(same_as_plan, "el reparto es el del plan calculado justo antes (determinista)")
	var crossings := _plan_crossings(plan)
	await _wait_until(func() -> bool: return _all_in_cover(ids), ARRIVE_TIMEOUT_FRAMES)
	check(_all_in_cover(ids) and _posts_of(ids) == posts,
		"los 4 llegan a su puesto y quedan a cubierto (rutas que pasan por el puesto de otro: %d)" % crossings)
	check(not _messages.any(func(text: String) -> bool: return text.contains("movimiento bloqueado")),
		"nadie se bloquea por el camino")
	check(_messages.any(func(text: String) -> bool:
			return text.begins_with("[CMD] %s OCCUPY_COVER_LINE: 4 aceptada(s)" % result.command_id)) \
		and _messages.any(func(text: String) -> bool:
			return text.begins_with("[CMD] %s OCCUPY_COVER_LINE terminado: 4 llegaron" % result.command_id)),
		"el registro muestra la orden y su final")


# --- M3-19: más soldados que puestos, o lejos de las coberturas ----------------------------

func _check_rejections() -> void:
	var ids := _h.ids_of(_lab.player_units)
	var start := _positions(ids)
	var result := _submit_line(ids, FAR_WEST)
	var rejected := result.rejected_actor_ids
	check(result.accepted_actor_ids.size() == 3 and rejected.size() == 1
		and result.reason_by_actor.get(rejected[0] if not rejected.is_empty() else "", "") == SquadController.NO_FREE_POST,
		"con 3 puestos, 3 aceptan y el cuarto se rechaza con «%s» %s" % [SquadController.NO_FREE_POST, result.reason_by_actor])
	var left_out: String = rejected[0] if not rejected.is_empty() else ""
	var posts := _posts_of(result.accepted_actor_ids)

	# Repetir la orden: los que ya tienen un puesto de la línea lo conservan aunque al
	# rechazado le quede más cerca alguno de ellos.
	var again := _submit_line(ids, FAR_WEST)
	check(again.rejected_actor_ids == rejected and _posts_of(again.accepted_actor_ids).size() == 3,
		"repetida, los que ya tienen puesto en la línea lo conservan y se rechaza el mismo %s" % [again.reason_by_actor])

	var far := _submit_line(ids, OPEN_GROUND)
	check(far.accepted_actor_ids.is_empty() and far.rejected_actor_ids.size() == 4
		and far.reason_by_actor.values().all(func(why: String) -> bool: return why == SquadController.NO_COVER_NEAR),
		"lejos de las coberturas, los 4 se rechazan con «%s» %s" % [SquadController.NO_COVER_NEAR, far.reason_by_actor])
	await _h.wait_physics(STILL_FRAMES)
	var unit := _lab.registry.get_entity(left_out) as Soldier
	check(unit != null and GroundMath.flat_distance(unit.global_position, start[left_out]) < 0.1 and not unit.locomotion.is_moving,
		"el rechazado no se mueve")
	var kept := true
	for actor_id: String in posts:
		var member := _lab.registry.get_entity(actor_id) as Soldier
		kept = kept and _lab.cover.held_by(actor_id) != null and member.locomotion.is_moving
	check(kept, "una orden rechazada no quita su puesto ni su camino a los demás")


# --- M3-20: un segundo escuadrón solo toma puestos libres ---------------------------------

func _check_second_squad() -> void:
	var first: Array[String] = ["A-SOL-01", "A-SOL-02"]
	var second: Array[String] = ["A-SOL-03", "A-SOL-04"]
	var first_result := _submit_line(first, WEST_LINE)
	var first_posts := _posts_of(first)
	var first_targets := _targets(first)
	await _h.wait_physics(STOP_AFTER_FRAMES)
	var second_result := _submit_line(second, WEST_LINE)
	var second_posts := _posts_of(second)
	check(first_result.accepted_actor_ids.size() == 2 and second_result.accepted_actor_ids.size() == 2,
		"los dos escuadrones de 2 caben en la línea de %d puestos" % WEST_LINE_POSTS)
	var all_posts := first_posts.duplicate()
	all_posts.merge(second_posts)
	check(all_posts.size() == 4 and _distinct(all_posts), "el segundo solo toma puestos libres %s" % [all_posts])
	check(_posts_of(first) == first_posts and _targets(first) == first_targets,
		"ningún miembro del primero pierde su reserva ni cambia de destino")
	var ids: Array[String] = []
	ids.append_array(first)
	ids.append_array(second)
	await _wait_until(func() -> bool: return _all_in_cover(ids), ARRIVE_TIMEOUT_FRAMES)
	check(_all_in_cover(ids), "los 4 llegan a sus puestos")


# --- M3-21 (orden a un miembro): un STOP solo le afecta a él ------------------------------

func _check_member_stop() -> void:
	var ids := _h.ids_of(_lab.player_units)
	_submit_line(ids, WEST_LINE)
	var posts := _posts_of(ids)
	await _h.wait_physics(STOP_AFTER_FRAMES)
	var stopped := ids[0]
	var others := ids.slice(1)
	var targets := _targets(others)
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, [stopped] as Array[String]))
	var unit := _lab.registry.get_entity(stopped) as Soldier
	check(not unit.locomotion.is_moving, "el miembro detenido se para")
	check(_targets(others) == targets, "los demás siguen hacia su puesto")
	await _wait_until(func() -> bool: return _all_in_cover(others), ARRIVE_TIMEOUT_FRAMES)
	var others_posts: Dictionary = {}
	for actor_id in others:
		others_posts[actor_id] = posts[actor_id]
	check(_all_in_cover(others) and _posts_of(others) == others_posts, "y llegan a cubierto en el puesto que tenían")
	check(_lab.cover.held_by(stopped) == null, "el detenido, lejos de su puesto, lo suelta")


# --- M3-21: tras ocupar la línea, cada uno decide por su cuenta ---------------------------

## B llega a sus puestos del norte y A lo ve por encima de las paredes bajas. Quien tras la
## pared alta no ve a nadie no tiene amenazas y no decide (como sin la orden de línea).
func _check_after_occupying() -> void:
	var ids := _h.ids_of(_lab.player_units)
	var result := _submit_line(ids, WEST_LINE)
	var anchored := true
	for actor_id in result.accepted_actor_ids:
		anchored = anchored and _lab.autonomous_cover.anchor_of(actor_id) == result.destination_by_actor[actor_id]
	check(result.accepted_actor_ids.size() == 4 and anchored, "el ancla de cada miembro pasa a ser su puesto")
	# Quién ha terminado ya la orden de línea, y órdenes autónomas a quien aún no.
	var finished: Dictionary = {}
	var interrupted: Array[String] = []
	for unit in _lab.player_units:
		unit.order_finished.connect(func(actor_id: String, _outcome: OrderOutcome.Kind) -> void: finished[actor_id] = true)
	_lab.dispatcher.command_resolved.connect(func(auto: CommandResult) -> void:
		if auto.issuer_id != Command.AUTONOMOUS_ISSUER_ID:
			return
		for actor_id in auto.accepted_actor_ids:
			if actor_id in ids and not finished.has(actor_id):
				interrupted.append(actor_id))
	await _wait_until(func() -> bool: return finished.size() == ids.size(), ARRIVE_TIMEOUT_FRAMES)
	check(finished.size() == ids.size() and interrupted.is_empty(),
		"la IA de cobertura no interrumpe la orden en ruta %s" % [interrupted])
	for actor_id in ids:
		_lab.autonomous_cover.last_decision.erase(actor_id)
	await _wait_until(func() -> bool: return _watchers(ids).all(
		func(actor_id: String) -> bool: return _lab.autonomous_cover.last_decision.has(actor_id)) and _watchers(ids).size() >= 2,
		DECISION_TIMEOUT_FRAMES)
	var watchers := _watchers(ids)
	var near_anchor := true
	var report: Array[String] = []
	for actor_id in watchers:
		var decision: CoverEvaluation = _lab.autonomous_cover.last_decision.get(actor_id)
		if decision == null:
			near_anchor = false
			report.append("%s: sin decisión" % actor_id)
			continue
		report.append("%s: %s" % [actor_id, decision.describe()])
		near_anchor = near_anchor and GroundMath.flat_distance(decision.position, _lab.autonomous_cover.anchor_of(actor_id)) \
			<= Lab.COVER_WEIGHTS.search_radius
	check(watchers.size() >= 2 and near_anchor,
		"los que ven a B siguen decidiendo solos, alrededor de su puesto %s" % [report])


## Miembros vivos con alguna amenaza en la memoria.
func _watchers(ids: Array[String]) -> Array[String]:
	var watching: Array[String] = []
	for actor_id in ids:
		var unit := _lab.registry.get_entity(actor_id) as Soldier
		if unit != null and unit.is_capable() and not unit.memory.records().is_empty():
			watching.append(actor_id)
	return watching


# --- Utilidades -------------------------------------------------------------------------

func _submit_line(ids: Array[String], center: Vector3) -> CommandResult:
	return _lab.dispatcher.submit(_h.command(Command.Kind.OCCUPY_COVER_LINE, ids, center))


## entity_id -> candidate_id reservado, de los que tienen uno.
func _posts_of(ids: Array[String]) -> Dictionary:
	var posts: Dictionary = {}
	for actor_id in ids:
		var held := _lab.cover.held_by(actor_id)
		if held != null:
			posts[actor_id] = held.candidate_id
	return posts


func _targets(ids: Array[String]) -> Dictionary:
	var targets: Dictionary = {}
	for actor_id in ids:
		var unit := _lab.registry.get_entity(actor_id) as Soldier
		targets[actor_id] = unit.locomotion.target if unit.locomotion.is_moving else null
	return targets


func _positions(ids: Array[String]) -> Dictionary:
	var positions: Dictionary = {}
	for actor_id in ids:
		positions[actor_id] = (_lab.registry.get_entity(actor_id) as Soldier).global_position
	return positions


func _distinct(posts: Dictionary) -> bool:
	var seen: Dictionary = {}
	for candidate_id: String in posts.values():
		if seen.has(candidate_id):
			return false
		seen[candidate_id] = true
	return true


func _all_in_cover(ids: Array[String]) -> bool:
	for actor_id in ids:
		var unit := _lab.registry.get_entity(actor_id) as Soldier
		if unit == null or not _lab.cover.is_in_cover(unit):
			return false
	return true


## Cuántas rutas del plan pasan por el puesto asignado a otro miembro.
func _plan_crossings(plan: CoverLinePlan) -> int:
	var crossings := 0
	for actor_id: String in plan.assignments:
		var own: CoverEvaluation = plan.assignments[actor_id]
		var others: Array[Vector3] = []
		for other_id: String in plan.assignments:
			if other_id != actor_id:
				others.append((plan.assignments[other_id] as CoverEvaluation).position)
		crossings += CoverEvaluator.route_crossings(own.route, others)
	return crossings


func _wait_until(condition: Callable, max_frames: int) -> void:
	for frame in max_frames:
		if condition.call():
			return
		await tree.physics_frame
