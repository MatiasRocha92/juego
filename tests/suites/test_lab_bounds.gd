extends TestSuite

## RTS-004 etapa 2: el inmovilizado a cubierto baja la cabeza (D073, M3-28) y el avance por
## saltos (M3-29 a M3-31; M3-32 es la prueba de 10 minutos). El avance se prueba en el
## laboratorio de coberturas escalonadas con B en alto el fuego: no dispara, pero A lo ve y
## lo recuerda en cuanto entra en los 60 m, y el elemento que cubre lo suprime.

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const LAB_BOUNDS_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_bounds.tscn")
const ARRIVE_TIMEOUT_FRAMES: int = 60 * 20
const ADVANCE_TIMEOUT_FRAMES: int = 60 * 150
const LAB_MOVEMENT_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_movement.tscn")
## Laboratorio de movimiento, sin coberturas: al otro lado del muro.
const MOVEMENT_ACROSS_WALL: Vector3 = Vector3(0, 0, 20)
## Tras quedar inmovilizado a cubierto, margen para el barrido que corta su ataque.
const DUCK_SLACK_TICKS: int = 30
const OFF_MAP: Vector3 = Vector3(100, 0, 0)
## Ritmo de saltos esperado: cada elemento, una fila por salto (1, 2, 3).
const EXPECTED_ROWS: Array[int] = [1, 1, 2, 2, 3, 3]

var _h: LabHarness
var _lab: Lab
var _messages: Array[String] = []
## Pasos del avance: [{tick, kind, actor_id, element, candidate_id, point}].
var _steps: Array[Dictionary] = []
var _auto_orders_to_members: int = 0
var _both_moving_ticks: int = 0
var _covering_moving_ticks: int = 0
var _friendly_hits: int = 0
var _max_mover_speed: float = 0.0
var _advance_id: String = ""


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	await _open_cover()
	await _check_ducking()
	await _h.close_lab()
	await _h.dispose()

	_h = LabHarness.new(tree, LAB_BOUNDS_SCENE)
	await _open_bounds()
	await _check_advance()
	await _h.close_lab()

	await _open_bounds()
	await _check_rejections()
	await _h.close_lab()

	await _open_bounds()
	await _check_members_leaving()
	await _h.close_lab()
	await _h.dispose()

	_h = LabHarness.new(tree, LAB_MOVEMENT_SCENE)
	await _check_no_cover_rejection()
	await _h.close_lab()
	await _h.dispose()


# --- M3-28: inmovilizado a cubierto no dispara por su cuenta (D073) -----------------------

## B-SOL-01 dispara a discreción desde su puesto; los demás de B y todos los de A, en alto
## el fuego (A-SOL-01 y A-SOL-02 suprimen por orden, que con alto el fuego se cumple).
func _open_cover() -> void:
	_lab = await _h.open()
	_lab.autonomous_cover.enabled = false
	_set_stance(_h.ids_of(_lab.player_units), Lab.FACTION_ID, Soldier.FireStance.HOLD_FIRE)
	_set_stance(["B-SOL-02", "B-SOL-03"] as Array[String], LabCover.HOSTILE_FACTION_ID, Soldier.FireStance.HOLD_FIRE)
	await _wait_until(func() -> bool: return _lab.hostile_units.all(
		func(unit: Soldier) -> bool: return _lab.cover.is_in_cover(unit)), ARRIVE_TIMEOUT_FRAMES)


func _check_ducking() -> void:
	var shooter := _unit("B-SOL-01")
	await _wait_until(func() -> bool: return shooter.fire_control.is_attacking, 60 * 5)
	check(shooter.fire_control.is_attacking, "B-SOL-01, a cubierto y sin supresión, dispara por su cuenta (D057 sigue)")
	# Solo cuentan los disparos de su propio ataque, no los del que se le ordena después.
	var shots := {"while_ducked": 0}
	var ducked_since := {"tick": -1}
	shooter.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		if ducked_since["tick"] >= 0 and _lab.clock.tick - ducked_since["tick"] > DUCK_SLACK_TICKS \
				and _lab.dispatcher.order_issuer(shooter.entity_id) == Command.AUTONOMOUS_ISSUER_ID:
			shots["while_ducked"] += 1)
	var command := _h.command(Command.Kind.SUPPRESS, ["A-SOL-01", "A-SOL-02"] as Array[String], shooter.global_position)
	command.parameters = {Command.SECONDS_PARAMETER: 8.0}
	_lab.dispatcher.submit(command)
	var ducked_ticks := 0
	var ordered: CommandResult = null
	var kept_ordered_attack := false
	for frame in 60 * 8:
		await tree.physics_frame
		if not shooter.is_capable():
			break
		if _lab.autonomous_fire.is_ducking(shooter):
			ducked_ticks += 1
			if ducked_since["tick"] < 0:
				ducked_since["tick"] = _lab.clock.tick
		else:
			ducked_since["tick"] = -1
		# En cuanto se agacha (y el barrido corta su ataque) se le ordena atacar: lo cumple aunque siga inmovilizado.
		if ordered == null and ducked_ticks == DUCK_SLACK_TICKS:
			ordered = _lab.dispatcher.submit(_lab.dispatcher.create_command(Command.Kind.ATTACK, LabCover.LAB_ISSUER_ID,
				LabCover.HOSTILE_FACTION_ID, ["B-SOL-01"] as Array[String], _unit("A-SOL-03").global_position, "A-SOL-03"))
		if ordered != null and ducked_ticks == DUCK_SLACK_TICKS + 30:
			kept_ordered_attack = shooter.fire_control.is_attacking
	check(ducked_ticks > 60, "la supresión lo inmoviliza en su puesto (%d ticks agachado)" % ducked_ticks)
	check(_lab.autonomous_fire.ducked_count >= 1, "deja el ataque que se había dado a sí mismo")
	check(shots["while_ducked"] == 0, "inmovilizado a cubierto no dispara por su cuenta (%d disparos)" % shots["while_ducked"])
	check(ordered != null and not ordered.accepted_actor_ids.is_empty() and kept_ordered_attack,
		"inmovilizado a cubierto, cumple el ataque que se le ordena (D117: se levanta si agachado no tiene línea; %s)" % [ordered.reason_by_actor if ordered != null else "sin orden"])
	var in_open := _unit("A-SOL-03")
	_lab.suppression.add_pressure(in_open, 1.0)
	check(in_open.suppression.is_pinned() and not _lab.cover.is_in_cover(in_open) and not _lab.autonomous_fire.is_ducking(in_open),
		"inmovilizado al descubierto no se agacha: sigue pudiendo disparar (D057)")


# --- Laboratorio de saltos ------------------------------------------------------------------

## B en alto el fuego y sin IA de cobertura; A con IA de cobertura (para comprobar que no
## interrumpe el avance) y sin fuego autónomo.
func _open_bounds() -> void:
	_lab = await _h.open()
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.disabled_factions.append(LabBounds.HOSTILE_FACTION_ID)
	_set_stance(_h.ids_of(_lab.hostile_units), LabBounds.HOSTILE_FACTION_ID, Soldier.FireStance.HOLD_FIRE)
	_messages.clear()
	_steps.clear()
	_auto_orders_to_members = 0
	_both_moving_ticks = 0
	_covering_moving_ticks = 0
	_friendly_hits = 0
	_max_mover_speed = 0.0
	_advance_id = ""
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))
	_lab.dispatcher.command_resolved.connect(_on_command_resolved)
	_lab.damage.damage_applied.connect(func(event: DamageEvent) -> void:
		var source := _unit(event.source_id)
		var target := _unit(event.target_id)
		if source != null and target != null and source.faction_id == target.faction_id:
			_friendly_hits += 1)
	await _wait_until(func() -> bool: return _lab.units.all(
		func(unit: Soldier) -> bool: return _lab.cover.is_in_cover(unit)), ARRIVE_TIMEOUT_FRAMES)


func _on_command_resolved(result: CommandResult) -> void:
	if _advance_id.is_empty():
		return
	for actor_id in result.accepted_actor_ids:
		var element := _element_of(actor_id)
		if element < 0:
			continue
		if result.issuer_id == Command.AUTONOMOUS_ISSUER_ID:
			_auto_orders_to_members += 1
		if result.issuer_id != Command.SQUAD_ISSUER_ID:
			continue
		var unit := _unit(actor_id)
		_steps.append({"tick": _lab.clock.tick, "kind": result.kind, "actor_id": actor_id, "element": element,
			"candidate_id": result.target_entity_id, "point": unit.fire_control.suppress_point,
			"remembered": _remembers_at(unit, unit.fire_control.suppress_point)})


# --- M3-29 y M3-30: dos elementos alternan, y el que cubre suprime lo que recuerda ---------

func _check_advance() -> void:
	var ids := _h.ids_of(_lab.player_units)
	var result := _submit_advance(ids, LabBounds.OBJECTIVE)
	check(result.accepted_actor_ids.size() == 4, "los 4 aceptan el avance por saltos %s" % [result.reason_by_actor])
	var elements := _lab.bounds.elements_of(_advance_id)
	var sorted_elements: Array = []
	for element: Array in elements:
		var copy := element.duplicate()
		copy.sort()
		sorted_elements.append(copy)
	check(sorted_elements == [["A-SOL-03", "A-SOL-04"], ["A-SOL-01", "A-SOL-02"]],
		"dos elementos por su lado: el de la izquierda del avance (este) sale primero %s" % [elements])
	check(_lab.dispatcher.has_player_order("A-SOL-01"), "un miembro que espera cuenta como con orden del jugador")
	await _h.wait_physics(10)
	var card := Hud.describe(_unit("A-SOL-03"), _lab.cover, _lab.autonomous_cover, _lab.peek, _lab.bounds)
	check(card.contains("avance por saltos (salto 1): salta"), "la ficha dice el papel en el avance («%s»)" % card.get_slice("\n", 1))
	check(_unit("A-SOL-03").locomotion.is_sprinting() and card.contains("corriendo hacia la cobertura"),
		"quien salta va corriendo a su puesto (D077, «%s»)" % card.get_slice("\n", 0))
	var covering_card := Hud.describe(_unit("A-SOL-01"), _lab.cover, _lab.autonomous_cover, _lab.peek, _lab.bounds)
	check(covering_card.contains(": cubre"), "y la del otro elemento, que cubre")
	await _watch_advance()

	var rows: Array[int] = []
	var row_by_element: Array = [[], []]
	var bounds_ok := true
	for step in _steps:
		if step["kind"] != "TAKE_COVER":
			continue
		var row := LabBounds.row_of(_lab.cover.get_candidate(step["candidate_id"]).position)
		var element_rows: Array = row_by_element[step["element"]]
		if element_rows.is_empty() or element_rows.back() != row:
			element_rows.append(row)
			rows.append(row)
		bounds_ok = bounds_ok and row > 0
	check(rows == EXPECTED_ROWS, "alternan fila a fila: el este salta, el oeste lo alcanza (%s)" % [rows])
	check(row_by_element[0] == [1, 2, 3] and row_by_element[1] == [1, 2, 3],
		"cada elemento ocupa las filas 1, 2 y 3 %s" % [row_by_element])
	check(_max_mover_speed > Locomotion.MOVE_SPEED + 1.0 and _max_mover_speed <= Locomotion.SPRINT_SPEED + 0.05,
		"los saltos van a velocidad de carrera (máxima %.2f m/s; al paso %.1f)" % [_max_mover_speed, Locomotion.MOVE_SPEED])
	check(_both_moving_ticks == 0, "nunca se mueven los dos elementos a la vez (%d ticks)" % _both_moving_ticks)
	check(_covering_moving_ticks == 0, "el que cubre no se mueve (%d ticks)" % _covering_moving_ticks)
	check(_auto_orders_to_members == 0, "la IA de cobertura no da órdenes a los miembros (%d)" % _auto_orders_to_members)
	check(_messages.any(func(text: String) -> bool: return text.contains("%s ADVANCE_BY_BOUNDS terminado: 4 llegaron" % _advance_id)),
		"el registro resume «4 llegaron» al acabar")
	var posts: Dictionary = {}
	var at_row3 := true
	for actor_id in ids:
		var held := _lab.cover.held_by(actor_id)
		at_row3 = at_row3 and held != null and _lab.cover.is_in_cover(_unit(actor_id)) and LabBounds.row_of(held.position) == 3
		if held != null:
			posts[held.candidate_id] = actor_id
	check(at_row3 and posts.size() == 4, "los cuatro acaban a cubierto en la fila 3, cada uno en su puesto")
	check(not _lab.bounds.is_advancing("A-SOL-01") and not _lab.dispatcher.has_player_order("A-SOL-01"),
		"al acabar, nadie sigue en el avance")

	var suppress_steps := _steps.filter(func(step: Dictionary) -> bool: return step["kind"] == "SUPPRESS")
	check(not suppress_steps.is_empty(), "el elemento que cubre suprime cuando ya hay contacto (%d órdenes)" % suppress_steps.size())
	check(suppress_steps.all(func(step: Dictionary) -> bool: return step["remembered"]),
		"cada supresión va a la última posición que el tirador recuerda de una amenaza")
	var lead_ok := true
	var lead_ticks := int(BoundingAdvance.LEAD_SECONDS * SimulationClock.TICKS_PER_SECOND)
	for i in _steps.size():
		if _steps[i]["kind"] != "SUPPRESS":
			continue
		var move := _next_step(i, "TAKE_COVER")
		lead_ok = lead_ok and move >= 0 and _steps[move]["tick"] - _steps[i]["tick"] >= lead_ticks \
			and _steps[move]["element"] != _steps[i]["element"]
	check(lead_ok, "el que salta sale %.1f s después de que empiece la supresión del otro" % BoundingAdvance.LEAD_SECONDS)
	check(_friendly_hits == 0, "ningún disparo de supresión hiere a un compañero (%d)" % _friendly_hits)
	check(not _unit("A-SOL-01").fire_control.is_suppressing and not _unit("A-SOL-03").fire_control.is_suppressing,
		"al acabar, nadie sigue suprimiendo")


## Espera a que acabe el avance contando, en cada tick, si se mueven los dos elementos.
func _watch_advance() -> void:
	for frame in ADVANCE_TIMEOUT_FRAMES:
		if not _lab.bounds.is_advancing("A-SOL-01") and not _lab.bounds.is_advancing("A-SOL-02") \
				and not _lab.bounds.is_advancing("A-SOL-03") and not _lab.bounds.is_advancing("A-SOL-04"):
			return
		await tree.physics_frame
		var elements := _lab.bounds.elements_of(_advance_id)
		if elements.is_empty():
			return
		var moving := 0
		for element: Array in elements:
			if element.any(func(entity_id: String) -> bool: return _unit(entity_id).locomotion.is_moving):
				moving += 1
		_both_moving_ticks += 1 if moving == 2 else 0
		for unit in _lab.player_units:
			if unit.locomotion.is_moving:
				_max_mover_speed = maxf(_max_mover_speed, GroundMath.flat(unit.velocity).length())
		for entity_id in _lab.bounds.covering_ids():
			_covering_moving_ticks += 1 if _unit(entity_id).locomotion.is_moving else 0


# --- M3-31: rechazos -----------------------------------------------------------------------

func _check_rejections() -> void:
	var one := _submit_advance(["A-SOL-01"] as Array[String], LabBounds.OBJECTIVE)
	check(one.accepted_actor_ids.is_empty() and one.reason_by_actor.get("A-SOL-01", "") == BoundingAdvance.TOO_FEW,
		"un soldado solo no avanza por saltos («%s»)" % one.reason_by_actor.get("A-SOL-01", ""))
	var ids := _h.ids_of(_lab.player_units)
	var off := _submit_advance(ids, OFF_MAP)
	check(off.accepted_actor_ids.is_empty() and str(off.reason_by_actor.get("A-SOL-02", "")).begins_with("destino no transitable"),
		"destino fuera del mapa: rechazo")
	await _h.wait_physics(30)
	check(_lab.units.all(func(unit: Soldier) -> bool: return not unit.locomotion.is_moving),
		"tras los rechazos nadie se mueve")


## En el laboratorio de movimiento no hay coberturas. D126: el avance se acepta y, sin enemigo
## conocido, va directo al destino (antes, D074, se rechazaba).
func _check_no_cover_rejection() -> void:
	_lab = await _h.open()
	var ids: Array[String] = ["A-SOL-01", "A-SOL-02", "A-SOL-03", "A-SOL-04"]
	var result := _submit_advance(ids, MOVEMENT_ACROSS_WALL)
	check(result.accepted_actor_ids.size() == 4,
		"sin coberturas hacia el destino, el avance se acepta (%s)" % [result.reason_by_actor])
	await _h.wait_physics(30)
	check(_lab.bounds.direct_count == 1 and _lab.bounds.is_advancing("A-SOL-01")
		and _lab.bounds.describe("A-SOL-01").contains("directo"),
		"y va directo al destino («%s»)" % _lab.bounds.describe("A-SOL-01"))


# --- M3-31: un miembro sale del avance (orden propia o abatido) y los demás siguen ---------

func _check_members_leaving() -> void:
	var ids := _h.ids_of(_lab.player_units)
	_submit_advance(ids, LabBounds.OBJECTIVE)
	await _wait_until(func() -> bool: return _unit("A-SOL-03").locomotion.is_moving, 60 * 3)
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ["A-SOL-03"] as Array[String]))
	check(not _lab.bounds.is_advancing("A-SOL-03") and _lab.bounds.is_advancing("A-SOL-04"),
		"STOP a un miembro lo saca del avance; los demás siguen")
	check(not _lab.dispatcher.has_player_order("A-SOL-03"), "y la IA vuelve a poder darle órdenes")
	var victim := _unit("A-SOL-04")
	_lab.damage.apply(_lab.damage.new_event("test", victim.entity_id, victim.get_center(), "test",
		victim.health.max_health, _lab.clock.tick))
	check(not _lab.bounds.is_advancing("A-SOL-04") and _lab.bounds.is_advancing("A-SOL-01"),
		"un miembro abatido sale del avance; el otro elemento sigue")
	await _watch_advance()
	check(_messages.any(func(text: String) -> bool: return text.contains("%s ADVANCE_BY_BOUNDS terminado: 2 llegaron, 1 abatidas (A-SOL-04), 1 canceladas (A-SOL-03)" % _advance_id)),
		"el elemento que queda sigue solo hasta el destino («2 llegaron, 1 abatidas, 1 canceladas»)")
	var west_rows := true
	for actor_id: String in ["A-SOL-01", "A-SOL-02"]:
		var held := _lab.cover.held_by(actor_id)
		west_rows = west_rows and held != null and LabBounds.row_of(held.position) == 3
	check(west_rows, "A-SOL-01 y A-SOL-02 llegan a la fila 3")


# --- Ayudas ----------------------------------------------------------------------------------

func _submit_advance(ids: Array[String], destination: Vector3) -> CommandResult:
	var command := _h.command(Command.Kind.ADVANCE_BY_BOUNDS, ids, destination)
	var result := _lab.dispatcher.submit(command)
	if not result.accepted_actor_ids.is_empty():
		_advance_id = command.command_id
	return result


func _set_stance(ids: Array[String], faction_id: String, stance: Soldier.FireStance) -> void:
	var command := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, "test", faction_id, ids)
	command.parameters = {Command.STANCE_PARAMETER: stance}
	_lab.dispatcher.submit(command)


func _element_of(entity_id: String) -> int:
	var elements := _lab.bounds.elements_of(_advance_id)
	for index in elements.size():
		if (elements[index] as Array).has(entity_id):
			return index
	return -1


## `point` es el punto apuntado de la supresión (a la altura de la cabeza sobre la zona, D079).
static func _remembers_at(unit: Soldier, point: Vector3) -> bool:
	for record in unit.memory.records():
		if FireControl.zone_aim_point(record.last_position).distance_to(point) < 0.01:
			return true
	return false


## Índice del primer paso `kind` después del paso `index`, o −1.
func _next_step(index: int, kind: String) -> int:
	for next in range(index + 1, _steps.size()):
		if _steps[next]["kind"] == kind:
			return next
	return -1


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _wait_until(condition: Callable, max_frames: int) -> void:
	for frame in max_frames:
		if condition.call():
			return
		await tree.physics_frame
