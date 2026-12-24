extends TestSuite

## RTS-001 etapa 3: órdenes de movimiento y detener, rechazos explicados y robustez.
## Criterios M1-1…M1-5 de la tarjeta. Cada frame de un movimiento se comprueba que
## ningún centro de soldado entre en la huella de un obstáculo.

const MAX_MOVE_FRAMES: int = 60 * 45
const ARRIVAL_TOLERANCE: float = 0.5
## Dos cápsulas de 0,35 m de radio se tocan a 0,7 m; se admite un pequeño solape transitorio.
const MIN_SEPARATION: float = 0.65
const STOP_DRIFT_TOLERANCE: float = 0.02
## Un centro a menos de este margen de una cara ya penetra el obstáculo más de 0,15 m.
const PENETRATION_MARGIN: float = 0.2

const TARGET_ACROSS_WALL: Vector3 = Vector3(0, 0, 20)
const TARGET_BACK: Vector3 = Vector3(0, 0, -20)
const TARGET_IN_WALL: Vector3 = Vector3(-5, 0, 0)
const TARGET_OFF_MAP: Vector3 = Vector3(100, 0, 100)
const TARGET_IN_PEN: Vector3 = Vector3(-22, 0, 18)

var _h: LabHarness
var _lab: LabMovement
var _obstacles: Array[Rect2] = []
var _outcomes: Dictionary = {}
var _messages: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree)
	_lab = await _h.open()
	_h.overview_camera()
	_obstacles = _obstacle_footprints()
	check(_obstacles.size() == 7, "se leen 7 huellas de obstáculo del laboratorio (obtenido %d)" % _obstacles.size())
	for unit in _lab.units:
		unit.order_finished.connect(func(id: String, outcome: OrderOutcome.Kind) -> void: _outcomes[id] = outcome)
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))

	await _check_rejections()
	await _check_cross_wall()
	await _check_variants()
	await _check_stop()
	await _check_player_input()
	await _check_restart_while_moving()


# --- Rechazos: ninguno debe mover unidades ----------------------------------------------

func _check_rejections() -> void:
	var all_ids := _h.ids_of(_lab.units)
	var before := _positions()

	var result := _submit(Command.Kind.MOVE, all_ids, TARGET_IN_WALL)
	check(_all_rejected_with(result, 8, "destino no transitable"), "destino dentro de la pared: 8 rechazadas con motivo")
	result = _submit(Command.Kind.MOVE, all_ids, TARGET_OFF_MAP)
	check(_all_rejected_with(result, 8, "destino no transitable"), "destino fuera del mapa: 8 rechazadas con motivo")
	result = _submit(Command.Kind.MOVE, all_ids, TARGET_IN_PEN)
	check(_all_rejected_with(result, 8, "no hay ruta"), "destino transitable pero aislado (corral): 8 rechazadas por falta de ruta")

	result = _submit(Command.Kind.STOP, ["A-SOL-01", "X-SOL-99"] as Array[String])
	check(result.accepted_actor_ids == ["A-SOL-01"] and result.reason_by_actor.get("X-SOL-99") == "unidad desconocida",
		"ID desconocido se rechaza y no bloquea al resto")

	var enemy: Soldier = LabMovement.SOLDIER_SCENE.instantiate()
	enemy.faction_id = "B"
	enemy.entity_id = _lab.registry.register(enemy, "B-SOL")
	enemy.position = Vector3(25, 0, 25)
	_lab.units_root.add_child(enemy)
	result = _submit(Command.Kind.STOP, [enemy.entity_id] as Array[String])
	check(result.reason_by_actor.get(enemy.entity_id, "") == "la unidad pertenece a otro bando",
		"no se puede ordenar a una unidad de otro bando")
	enemy.queue_free()

	result = _submit(Command.Kind.STOP, [] as Array[String])
	check(result.reason == "sin unidades seleccionadas", "orden sin selección se rechaza con motivo")

	var command := _h.command(Command.Kind.MOVE, ["A-SOL-01"] as Array[String], Vector3(-6, 0, -18))
	var first := _lab.dispatcher.submit(command)
	_lab.units[0].stop()
	var repeated := _lab.dispatcher.submit(command)
	check(first.accepted_actor_ids.size() == 1 and repeated.accepted_actor_ids.is_empty() \
		and repeated.reason.begins_with("comando duplicado"), "reenviar el mismo comando no se aplica dos veces")

	await _h.wait_physics(5)
	check(_max_drift(before, _positions()) < 0.05 and not _any_active(),
		"las órdenes rechazadas no mueven a nadie")


# --- M1-1 y M1-2: los 8 rodean la pared por el paso ------------------------------------

func _check_cross_wall() -> void:
	var result := _submit(Command.Kind.MOVE, _h.ids_of(_lab.units), TARGET_ACROSS_WALL)
	check(result.accepted_actor_ids.size() == 8, "orden al otro lado de la pared aceptada para las 8")
	_messages.clear()
	var report := await _run_until_idle()
	var summary := "[CMD] %s MOVE terminado: 8 llegaron" % result.command_id
	check(_messages.count(summary) == 1 and _messages.size() == 1,
		"el registro resume el movimiento en una sola línea (%s)" % [_messages])
	check(report["penetrations"] == 0, "nadie entra en la pared ni en las cajas (%d frames con penetración)" % report["penetrations"])
	check(not _any_active(), "todas terminan antes de %d s (%.1f s)" % [MAX_MOVE_FRAMES / 60, report["frames"] / 60.0])
	_check_arrivals(result, "cruce de pared")
	var all_north := true
	for unit in _lab.units:
		all_north = all_north and unit.global_position.z > 0.5
	check(all_north, "las 8 están al otro lado de la pared")
	var separation := _min_separation()
	check(separation >= MIN_SEPARATION, "sin superposición al terminar (distancia mínima %.2f m)" % separation)


# --- Variantes de posición y tamaño de grupo -------------------------------------------

func _check_variants() -> void:
	var trio := _h.ids_of(_lab.units.slice(0, 3))
	var result := _submit(Command.Kind.MOVE, trio, Vector3(-24, 0, 26))
	check(result.accepted_actor_ids.size() == 3, "grupo de 3 hacia la esquina noroeste: aceptado")
	var report := await _run_until_idle()
	check(report["penetrations"] == 0 and not _any_active(), "grupo de 3: llega sin penetraciones")
	_check_arrivals(result, "grupo de 3")

	result = _submit(Command.Kind.MOVE, ["A-SOL-08"] as Array[String], Vector3(26, 0, -26))
	check(result.accepted_actor_ids.size() == 1, "una unidad hacia la esquina sureste: aceptado")
	report = await _run_until_idle()
	check(report["penetrations"] == 0 and not _any_active(), "una unidad: cruza de vuelta sin penetraciones")
	_check_arrivals(result, "una unidad")

	# Destino pegado a la caja: la formación no puede poner huecos dentro de ella.
	result = _submit(Command.Kind.MOVE, _h.ids_of(_lab.units.slice(3, 7)), Vector3(14, 0, -7.5))
	var inside_crate := false
	for slot: Vector3 in result.destination_by_actor.values():
		inside_crate = inside_crate or _penetrates(slot)
	check(result.accepted_actor_ids.size() == 4 and not inside_crate,
		"destino junto a una caja: 4 huecos válidos, ninguno dentro de la caja")
	report = await _run_until_idle()
	check(report["penetrations"] == 0 and not _any_active(), "grupo junto a la caja: llega sin penetraciones")
	_check_arrivals(result, "junto a la caja")


# --- M1-4: detener --------------------------------------------------------------------

func _check_stop() -> void:
	var all_ids := _h.ids_of(_lab.units)
	var move := _submit(Command.Kind.MOVE, all_ids, TARGET_BACK)
	await _h.wait_physics(45)
	check(_any_active(), "las unidades se están moviendo antes de detener")
	_outcomes.clear()
	_messages.clear()
	var result := _submit(Command.Kind.STOP, all_ids)
	check(result.accepted_actor_ids.size() == 8, "detener aceptado para las 8")
	check(_messages.has("[CMD] %s MOVE terminado: 8 canceladas" % move.command_id),
		"el movimiento detenido se resume como cancelado (%s)" % [_messages])
	var all_cancelled := _outcomes.size() > 0
	for outcome: OrderOutcome.Kind in _outcomes.values():
		all_cancelled = all_cancelled and outcome == OrderOutcome.Kind.CANCELLED
	check(all_cancelled, "las órdenes en curso terminan como canceladas (%d)" % _outcomes.size())

	# STOP cancela la orden ya; la velocidad residual dispone de 0,6 s para disiparse.
	await _h.wait_physics(40)
	var frozen := _positions()
	await _h.wait_physics(30)
	var drift := _max_drift(frozen, _positions())
	check(drift < STOP_DRIFT_TOLERANCE and not _any_active(), "tras detener nadie se mueve (deriva %.3f m)" % drift)

	_outcomes.clear()
	result = _submit(Command.Kind.STOP, all_ids)
	check(result.accepted_actor_ids.size() == 8 and _outcomes.is_empty(), "detener unidades quietas es inocuo")


# --- Camino del jugador: clic derecho y Espacio -----------------------------------------

func _check_player_input() -> void:
	var history := _lab.dispatcher.history
	_h.click(_h.screen_of(Vector3(20, 0, -20)), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(2)
	check(history.back().reason == "sin unidades seleccionadas", "clic derecho sin selección: rechazo explicado")

	check(_marker_count() == 1, "el rechazo sin selección deja una marca roja")

	_lab.selection.select_in_rect(Rect2(Vector2.ZERO, Vector2(LabHarness.VIEWPORT_SIZE)), false)
	var markers_before := _marker_count()
	_h.click(_h.screen_of(Vector3(10, 0, -16)), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(2)
	var last: CommandResult = history.back()
	check(last.kind == "MOVE" and last.accepted_actor_ids.size() == 8, "clic derecho con 8 seleccionadas emite MOVE aceptado")
	check(_marker_count() - markers_before == 8, "aparece una marca verde por destino (%d)" % (_marker_count() - markers_before))

	await _h.wait_physics(20)
	_h.key(KEY_SPACE)
	last = history.back()
	check(last.kind == "STOP" and last.accepted_actor_ids.size() == 8, "Espacio acepta detener a la selección")
	await _h.wait_physics(40)
	check(not _any_active(), "Espacio detiene a la selección tras frenar")

	markers_before = _marker_count()
	_h.click(_h.screen_of(Vector3(-5, 2.5, 0)), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(2)
	last = history.back()
	check(last.kind == "MOVE" and last.accepted_actor_ids.is_empty() and last.rejected_actor_ids.size() == 8,
		"clic derecho sobre la pared: rechazado (%s)" % [last.reason_by_actor.values().slice(0, 1)])
	check(_marker_count() == markers_before + 1, "el rechazo deja una marca roja en el punto")

	await _h.wait_physics(int(OrderMarker.LIFETIME * 60) + 10)
	check(_marker_count() == 0, "las marcas desaparecen solas")


# --- M1-5: reiniciar con unidades en marcha -------------------------------------------

func _check_restart_while_moving() -> void:
	_submit(Command.Kind.MOVE, _h.ids_of(_lab.units), TARGET_ACROSS_WALL)
	await _h.wait_physics(30)
	await _h.close_lab()
	var again := await _h.open()
	var soldiers := tree.root.find_children("*-SOL-*", "CharacterBody3D", true, false)
	var any_active := false
	for unit in again.units:
		any_active = any_active or unit.has_active_order()
	check(soldiers.size() == 8 and not any_active and again.dispatcher.history.is_empty(),
		"reiniciar en pleno movimiento: 8 soldados quietos y registro nuevo")
	await _h.dispose()
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check(tree.root.get_child_count() == 0 and orphans == 0, "sin nodos restantes ni huérfanos (%d)" % orphans)


# --- Utilidades -----------------------------------------------------------------------

func _submit(kind: Command.Kind, ids: Array[String], target: Vector3 = Vector3.ZERO) -> CommandResult:
	return _lab.dispatcher.submit(_h.command(kind, ids, target))


func _run_until_idle() -> Dictionary:
	var frames := 0
	var penetrations := 0
	while _any_active() and frames < MAX_MOVE_FRAMES:
		await tree.physics_frame
		frames += 1
		for unit in _lab.units:
			if _penetrates(unit.global_position):
				penetrations += 1
				break
	return {"frames": frames, "penetrations": penetrations}


func _check_arrivals(result: CommandResult, label: String) -> void:
	var failures := PackedStringArray()
	for actor_id in result.accepted_actor_ids:
		var unit := _lab.registry.get_entity(actor_id) as Soldier
		var destination: Vector3 = result.destination_by_actor[actor_id]
		var distance := GroundMath.flat_distance(unit.global_position, destination)
		if _outcomes.get(actor_id) != OrderOutcome.Kind.ARRIVED or distance > ARRIVAL_TOLERANCE:
			failures.append("%s (%s, %.2f m)" % [actor_id, OrderOutcome.Kind.keys()[_outcomes.get(actor_id, 0)], distance])
	check(failures.is_empty(), "%s: todas llegan a su destino asignado %s" % [label, failures])


func _all_rejected_with(result: CommandResult, count: int, reason_prefix: String) -> bool:
	if not result.accepted_actor_ids.is_empty() or result.rejected_actor_ids.size() != count:
		return false
	for why: String in result.reason_by_actor.values():
		if not why.begins_with(reason_prefix):
			return false
	return true


func _obstacle_footprints() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for body in _lab.navigation_region.find_children("*", "StaticBody3D", true, false):
		if body.name == "Ground":
			continue
		var shape: BoxShape3D = (body.get_node("CollisionShape3D") as CollisionShape3D).shape
		var center := (body as Node3D).global_position
		rects.append(Rect2(center.x - shape.size.x / 2.0, center.z - shape.size.z / 2.0, shape.size.x, shape.size.z))
	return rects


func _penetrates(point: Vector3) -> bool:
	for rect in _obstacles:
		if rect.grow(PENETRATION_MARGIN).has_point(Vector2(point.x, point.z)):
			return true
	return false


func _any_active() -> bool:
	for unit in _lab.units:
		if unit.has_active_order():
			return true
	return false


func _positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for unit in _lab.units:
		positions.append(unit.global_position)
	return positions


func _max_drift(a: Array[Vector3], b: Array[Vector3]) -> float:
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, a[i].distance_to(b[i]))
	return worst


func _min_separation() -> float:
	var best := INF
	for i in _lab.units.size():
		for j in range(i + 1, _lab.units.size()):
			best = minf(best, GroundMath.flat_distance(_lab.units[i].global_position, _lab.units[j].global_position))
	return best


func _marker_count() -> int:
	var count := 0
	for child in _lab.markers_root.get_children():
		if not child.is_queued_for_deletion():
			count += 1
	return count
