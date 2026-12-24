extends TestSuite

## RTS-004 etapa 1: fuego de supresión sobre una zona (criterios M3-23 a M3-25; M3-26 se
## mide con tools/measure_fire_support.gd y M3-27 es la prueba de 10 minutos). Laboratorio
## de cobertura sin fuego autónomo ni IA de cobertura: solo dispara quien recibe la orden.
## B ocupa sus puestos tras las paredes bajas del norte (orden del laboratorio).

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const ARRIVE_TIMEOUT_FRAMES: int = 60 * 20
## Fuera de alcance para A (a más de 60 m).
const FAR_ZONE: Vector3 = Vector3(0, 0, 60)
## 9 m detrás de la pared alta del norte: desde el centro de A la línea muere en la pared.
const HIDDEN_ZONE: Vector3 = Vector3(0, 0, 45)
## Cada bala pasa cerca del punto apuntado: muere en la pared baja de delante o la rebasa
## (a 47 m, la dispersión de 1,5° son 1,2 m, más la de la supresión propia).
const MAX_SHOT_PASS_DISTANCE: float = FireControl.ZONE_RADIUS
const ORDER_SLACK_FRAMES: int = 30
const SHORT_SECONDS: float = 3.0

var _h: LabHarness
var _lab: Lab
var _messages: Array[String] = []
## entity_id -> [[from, to], ...] de los disparos de cada soldado.
var _shots: Dictionary = {}
## entity_id -> último final de orden.
var _outcomes: Dictionary = {}


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	await _open()
	await _check_suppress_zone()
	await _h.close_lab()

	await _open()
	await _check_rejections()
	await _h.close_lab()

	await _open()
	await _check_ally_in_line()
	await _check_cancel_and_supersede()
	await _check_hold_fire_obeys()
	_check_spread_rules()
	await _h.close_lab()

	await _open()
	await _check_cover_ai_does_not_interrupt()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_messages.clear()
	_shots.clear()
	_outcomes.clear()
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))
	for unit in _lab.units:
		var entity_id := unit.entity_id
		unit.shot_fired.connect(func(from: Vector3, to: Vector3) -> void:
			var list: Array = _shots.get_or_add(entity_id, [])
			list.append([from, to]))
		unit.order_finished.connect(func(actor_id: String, outcome: OrderOutcome.Kind) -> void:
			_outcomes[actor_id] = outcome)
	await _wait_until(func() -> bool: return _lab.hostile_units.all(
		func(unit: Soldier) -> bool: return _lab.cover.is_in_cover(unit)), ARRIVE_TIMEOUT_FRAMES)


# --- M3-23: suprimir la zona de un enemigo tras su pared baja ----------------------------

func _check_suppress_zone() -> void:
	var target := _lab.hostile_units[0]
	var zone := target.global_position
	var shooters: Array[String] = ["A-SOL-01", "A-SOL-02"]
	var start_magazine := _unit("A-SOL-01").weapon.rounds_in_magazine
	var start_reserve := _unit("A-SOL-01").weapon.reserve_rounds
	var result := _suppress(shooters, zone)
	check(result.accepted_actor_ids == shooters, "los 2 aceptan suprimir la zona de %s %s" % [target.entity_id, result.reason_by_actor])
	var card := Hud.activity(_unit("A-SOL-01"), _lab.cover)
	check(card.begins_with("suprimiendo zona (8 s)"), "la ficha dice «suprimiendo zona» con el tiempo que queda («%s»)" % card)
	var max_suppression := 0.0
	var reached_level := SuppressionState.Level.NONE
	var frames := 0
	while frames < int(CommandDispatcher.DEFAULT_SUPPRESS_SECONDS * SimulationClock.TICKS_PER_SECOND) + ORDER_SLACK_FRAMES \
			and _unit("A-SOL-01").fire_control.is_suppressing:
		await tree.physics_frame
		frames += 1
		max_suppression = maxf(max_suppression, target.suppression.value)
		reached_level = maxi(reached_level, target.suppression.level) as SuppressionState.Level
	var seconds := frames / float(SimulationClock.TICKS_PER_SECOND)
	check(absf(seconds - CommandDispatcher.DEFAULT_SUPPRESS_SECONDS) < 0.1,
		"la orden termina sola a los %.0f s (%.2f s)" % [CommandDispatcher.DEFAULT_SUPPRESS_SECONDS, seconds])
	await tree.physics_frame
	check(_outcomes.get("A-SOL-01") == OrderOutcome.Kind.FINISHED and _outcomes.get("A-SOL-02") == OrderOutcome.Kind.FINISHED
		and _messages.any(func(text: String) -> bool:
			return text.begins_with("[CMD] %s SUPPRESS terminado: 2 terminaron" % result.command_id)),
		"los dos terminan con FINISHED y el registro dice «2 terminaron»")
	var fired: Array = _shots.get("A-SOL-01", [])
	var aim := FireControl.zone_aim_point(zone)
	var near_zone := fired.all(func(shot: Array) -> bool:
		return Geometry3D.get_closest_point_to_segment(aim, shot[0], shot[1]).distance_to(aim) <= MAX_SHOT_PASS_DISTANCE)
	check(fired.size() >= 20 and near_zone, "A-SOL-01 dispara ráfagas que pasan por la zona (%d disparos)" % fired.size())
	# Reserva infinita (D106): cada disparo gasta del cargador; las recargas lo llenan sin restar reserva.
	var weapon := _unit("A-SOL-01").weapon
	var refilled := fired.size() - (start_magazine - weapon.rounds_in_magazine)
	check(weapon.reserve_rounds == start_reserve and refilled >= 0 and refilled % weapon.definition.magazine_size == 0,
		"cada disparo gasta del cargador y la reserva no baja (%d disparos, %d recargados)" % [fired.size(), refilled])
	check(reached_level >= SuppressionState.Level.SUPPRESSED,
		"%s, sin que nadie lo vea, queda suprimido (máximo %.2f)" % [target.entity_id, max_suppression])
	check(_shots.get(target.entity_id, []).is_empty() and not _shots.has("A-SOL-03"), "solo disparan los que recibieron la orden")


# --- Etapa 3 de RTS-004: blanco en movimiento (D078) y altura de la supresión (D079) -----

func _check_spread_rules() -> void:
	var fire := _unit("A-SOL-01").fire_control
	var target := _lab.hostile_units[0]
	var base := fire.spread_degrees()
	var still := fire.spread_degrees(target)
	target.velocity = Vector3(Locomotion.SPRINT_SPEED, 0, 0)
	var sprinting := fire.spread_degrees(target)
	target.velocity = Vector3(0, 0, Locomotion.MOVE_SPEED)
	var walking := fire.spread_degrees(target)
	target.velocity = Vector3.ZERO
	var walking_factor := 1.0 + FireControl.MOVING_TARGET_SPREAD_FACTOR * Locomotion.MOVE_SPEED / Locomotion.SPRINT_SPEED
	check(is_equal_approx(still, base) and is_equal_approx(sprinting, base * (1.0 + FireControl.MOVING_TARGET_SPREAD_FACTOR))
		and is_equal_approx(walking, base * walking_factor),
		"dispersión a un blanco quieto %.2f°, al paso %.2f°, corriendo %.2f° (D078)" % [still, walking, sprinting])
	var zone := Vector3(1, 0, 2)
	check(FireControl.zone_aim_point(zone) == zone + Vector3.UP * Soldier.HEAD_HEIGHT,
		"la supresión apunta a la altura de la cabeza sobre la zona (D079)")


# --- M3-24: rechazos ----------------------------------------------------------------------

func _check_rejections() -> void:
	var far := _suppress(["A-SOL-01"] as Array[String], FAR_ZONE)
	check(far.accepted_actor_ids.is_empty() and str(far.reason_by_actor.get("A-SOL-01", "")).begins_with("zona fuera de alcance"),
		"una zona a más de 60 m se rechaza por alcance %s" % [far.reason_by_actor])
	var hidden := _suppress(["A-SOL-02", "A-SOL-03"] as Array[String], HIDDEN_ZONE)
	check(hidden.accepted_actor_ids.is_empty()
		and hidden.reason_by_actor.values().all(func(why: String) -> bool: return why == "sin línea de tiro hacia la zona"),
		"una zona tras la pared alta, lejos de ella, se rechaza sin línea de tiro %s" % [hidden.reason_by_actor])
	var empty := _unit("A-SOL-04")
	empty.weapon.rounds_in_magazine = 0
	empty.weapon.reserve_rounds = 0
	var no_ammo := _suppress(["A-SOL-04"] as Array[String], _lab.hostile_units[0].global_position)
	check(no_ammo.reason_by_actor.get("A-SOL-04", "") == "sin munición", "sin munición se rechaza %s" % [no_ammo.reason_by_actor])
	var bad := _lab.dispatcher.create_command(Command.Kind.SUPPRESS, CommandInput.ISSUER_ID, Lab.FACTION_ID,
		["A-SOL-01"] as Array[String], _lab.hostile_units[0].global_position)
	bad.parameters = {Command.SECONDS_PARAMETER: -1.0}
	var bad_result := _lab.dispatcher.submit(bad)
	check(bad_result.reason_by_actor.get("A-SOL-01", "") == "duración de la supresión no válida", "una duración negativa se rechaza")
	await _h.wait_physics(30)
	check(_shots.is_empty(), "ningún rechazado dispara")


# --- M3-25: aliado en la línea, cancelación, alto el fuego ---------------------------------

## A-SOL-02 se pone 3 m por delante de A-SOL-01, en su línea hacia la zona: espera sin
## disparar y empieza en cuanto se aparta.
func _check_ally_in_line() -> void:
	var shooter := _unit("A-SOL-01")
	var ally := _unit("A-SOL-02")
	var zone := _lab.hostile_units[0].global_position
	var toward := GroundMath.flat(zone - shooter.global_position).normalized()
	ally.global_position = shooter.global_position + toward * 3.0
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ["A-SOL-02"] as Array[String]))
	await _h.wait_physics(2)
	var result := _suppress(["A-SOL-01"] as Array[String], zone, 6.0)
	check(result.accepted_actor_ids.size() == 1, "un aliado en medio no impide aceptar la orden")
	await _h.wait_physics(60)
	check(_shots.get("A-SOL-01", []).is_empty() and shooter.fire_control.is_suppressing,
		"con un aliado en la línea espera sin dispararle")
	ally.global_position += Vector3(4, 0, 0)
	await _h.wait_physics(60)
	check(not _shots.get("A-SOL-01", []).is_empty(), "cuando el aliado se aparta, dispara")


func _check_cancel_and_supersede() -> void:
	var shooter := _unit("A-SOL-01")
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ["A-SOL-01"] as Array[String]))
	await tree.physics_frame
	check(not shooter.fire_control.is_suppressing and _outcomes.get("A-SOL-01") == OrderOutcome.Kind.CANCELLED,
		"STOP corta la supresión (CANCELLED)")
	var zone := _lab.hostile_units[1].global_position
	_suppress(["A-SOL-03"] as Array[String], zone)
	await _h.wait_physics(20)
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ["A-SOL-03"] as Array[String], Vector3(10, 0, -5)))
	var count: int = _shots.get("A-SOL-03", []).size()
	await _h.wait_physics(30)
	check(not _unit("A-SOL-03").fire_control.is_suppressing and _unit("A-SOL-03").locomotion.is_moving
		and _shots.get("A-SOL-03", []).size() == count, "otra orden la sustituye y deja de disparar")


func _check_hold_fire_obeys() -> void:
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, ["A-SOL-04"] as Array[String])
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)
	var result := _suppress(["A-SOL-04"] as Array[String], _lab.hostile_units[2].global_position, SHORT_SECONDS)
	# D119: antes del primer disparo se lleva el fusil al hombro (RAISE_SECONDS).
	await _h.wait_physics(60 + int(FireControl.RAISE_SECONDS * 60) + 30)
	check(result.accepted_actor_ids.size() == 1 and not _shots.get("A-SOL-04", []).is_empty(),
		"con alto el fuego, la orden de supresión se cumple")


# --- La orden es del jugador: la IA de cobertura no la interrumpe -------------------------

## A está al descubierto viendo a B: sin la orden, la IA de cobertura lo mandaría a cubrirse.
func _check_cover_ai_does_not_interrupt() -> void:
	_lab.autonomous_cover.enabled = true
	_lab.autonomous_cover.disabled_factions.append(LabCover.HOSTILE_FACTION_ID)
	var ids := _h.ids_of(_lab.player_units)
	var auto_orders: Array[String] = []
	_lab.dispatcher.command_resolved.connect(func(result: CommandResult) -> void:
		if result.issuer_id == Command.AUTONOMOUS_ISSUER_ID:
			for actor_id in result.accepted_actor_ids:
				if _unit(actor_id).fire_control.is_suppressing:
					auto_orders.append(actor_id))
	_suppress(ids, _lab.hostile_units[1].global_position, SHORT_SECONDS)
	await _h.wait_physics(int(SHORT_SECONDS * SimulationClock.TICKS_PER_SECOND) + ORDER_SLACK_FRAMES)
	var all_finished := ids.all(func(actor_id: String) -> bool: return _outcomes.get(actor_id) == OrderOutcome.Kind.FINISHED)
	check(all_finished and auto_orders.is_empty(), "nadie recibe una orden de la IA mientras suprime %s %s" % [auto_orders, _outcomes])
	await _wait_until(_any_auto_cover, 60 * 5)
	check(_any_auto_cover(), "al terminar, la IA de cobertura vuelve a decidir y se cubren")


func _any_auto_cover() -> bool:
	for result in _lab.dispatcher.history:
		if result.issuer_id == Command.AUTONOMOUS_ISSUER_ID and result.kind == "TAKE_COVER" \
				and not result.accepted_actor_ids.is_empty():
			return true
	return false


# --- Utilidades -------------------------------------------------------------------------

func _suppress(ids: Array[String], zone: Vector3, seconds: float = CommandDispatcher.DEFAULT_SUPPRESS_SECONDS) -> CommandResult:
	var command := _h.command(Command.Kind.SUPPRESS, ids, zone)
	command.parameters = {Command.SECONDS_PARAMETER: seconds}
	return _lab.dispatcher.submit(command)


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _wait_until(condition: Callable, max_frames: int) -> void:
	for frame in max_frames:
		if condition.call():
			return
		await tree.physics_frame
