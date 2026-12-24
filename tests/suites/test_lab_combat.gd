extends TestSuite

## RTS-002 etapa 1: núcleo de combate en el laboratorio de combate. Criterios M2-1…M2-6
## de la tarjeta: la pared bloquea balas, cadencia y cargador coherentes, no se sigue a un
## objetivo oculto, el daño no se aplica dos veces, la muerte cierra órdenes y rechazos.

const LAB_COMBAT_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_combat.tscn")
const TOUGH_HEALTH: float = 100000.0
const SHOTS_TO_RECORD: int = 33
const MAX_ATTACK_FRAMES: int = 60 * 30
## Cara sur de la pared central (centro z = 0, grosor 1 m).
const WALL_SOUTH_FACE_Z: float = -0.5

var _h: LabHarness
var _lab: Lab
var _outcomes: Dictionary = {}
var _messages: Array[String] = []
var _deaths: Array[String] = []
var _damage_events: Array[DamageEvent] = []
## entity_id -> [{tick, from, to}] de cada disparo.
var _shots: Dictionary = {}


func run() -> void:
	_h = LabHarness.new(tree, LAB_COMBAT_SCENE)
	_lab = await _h.open()
	# Estas pruebas miden órdenes explícitas: nadie debe disparar por su cuenta.
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	# Miden cadencia: arrodillarse al disparar al descubierto (D117) pararía el fuego 0,4 s.
	_lab.postures.enabled = false
	check(_lab.player_units.size() == 4 and _lab.hostile_units.size() == 4,
		"laboratorio de combate: 4 soldados por bando (%d + %d)" % [_lab.player_units.size(), _lab.hostile_units.size()])
	for unit in _lab.units:
		unit.order_finished.connect(func(id: String, outcome: OrderOutcome.Kind) -> void: _outcomes[id] = outcome)
		unit.shot_fired.connect(_record_shot.bind(unit))
		unit.went_down.connect(func(id: String, killer: String) -> void: _deaths.append("%s<-%s" % [id, killer]))
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))
	_lab.damage.damage_applied.connect(func(event: DamageEvent) -> void: _damage_events.append(event))

	_check_weapon_definition()
	_check_attack_rejections()
	await _check_wall_blocks_bullets()
	await _check_cadence_and_reload()
	await _check_player_attack_input()
	await _check_target_lost()
	_check_damage_idempotence()
	await _check_death()
	await _check_restart()


# --- Definición del arma ---------------------------------------------------------------

func _check_weapon_definition() -> void:
	var definition := _unit("A-SOL-01").weapon.definition
	check(definition.shot_interval_ticks() == 12, "300 disparos/min = 1 cada 12 ticks (obtenido %d)" % definition.shot_interval_ticks())
	check(definition.reload_ticks() == 150, "recarga de 2,5 s = 150 ticks (obtenido %d)" % definition.reload_ticks())
	var shared := true
	for unit in _lab.units:
		shared = shared and unit.weapon.definition == definition
	check(shared, "los 8 soldados comparten la misma definición de arma")
	var weapon := _unit("A-SOL-01").weapon
	check(weapon.rounds_in_magazine == 30 and weapon.reserve_rounds == 90, "arma inicial: 30 en el cargador y 90 de reserva")


# --- M2-1: rechazos de ATACAR, sin un solo disparo -------------------------------------

func _check_attack_rejections() -> void:
	var result := _attack(["A-SOL-02"], "A-SOL-01")
	check(result.reason_by_actor.get("A-SOL-02", "") == "el objetivo es de tu propio bando", "no se puede atacar a una unidad propia")
	result = _attack(["A-SOL-01"], "B-SOL-99")
	check(result.reason_by_actor.get("A-SOL-01", "") == "objetivo desconocido", "objetivo inexistente: rechazado")
	result = _attack(["A-SOL-01", "A-SOL-02", "A-SOL-03"], "B-SOL-02")
	check(_all_rejected_with(result, 3, "sin línea de tiro"), "objetivo detrás de la pared: 3 rechazadas sin línea de tiro")
	result = _attack(["A-SOL-04"], "B-SOL-04")
	check(_all_rejected_with(result, 1, "objetivo fuera de alcance"),
		"objetivo a 79 m con alcance de 60 m: rechazado (%s)" % [result.reason_by_actor.values()])
	check(_total_shots() == 0 and not _any_active(), "ningún rechazo dispara ni deja órdenes en curso")


# --- M2-2: la pared detiene las balas ---------------------------------------------------

func _check_wall_blocks_bullets() -> void:
	var shooter := _unit("A-SOL-01")
	var hidden := _unit("B-SOL-02")
	# También las llamadas directas de balística necesitan encare válido.
	shooter.weapon.hold_aim(_lab.clock.tick + 600)
	await _h.wait_physics(30)
	await tree.physics_frame
	var hits := 0
	var worst_z := -INF
	for i in 20:
		if not shooter.fire_control.fire_shot(hidden.get_aim_point()).is_empty():
			hits += 1
		var shots: Array = _shots.get("A-SOL-01", [])
		if not shots.is_empty():
			worst_z = maxf(worst_z, shots.back()["to"].z)
	check(_shots.get("A-SOL-01", []).size() == 20, "balística: se emitieron los 20 disparos con espacio y encare válidos")
	check(hits == 0 and hidden.health.current == hidden.health.max_health and _damage_events.is_empty(),
		"20 disparos contra un objetivo tras la pared: 0 impactos, 0 eventos de daño")
	check(worst_z <= WALL_SOUTH_FACE_Z + 0.01, "las 20 balas terminan en la cara de la pared (z máx %.2f)" % worst_z)
	# Se devuelve el arma a su estado inicial para medir cadencia y cargador desde cero.
	shooter.weapon.rounds_in_magazine = shooter.weapon.definition.magazine_size
	_shots.erase("A-SOL-01")
	await _h.wait_physics(15)


# --- M2-3: cadencia, cargador y recarga --------------------------------------------------

func _check_cadence_and_reload() -> void:
	var shooter := _unit("A-SOL-01")
	var target := _make_tough(_unit("B-SOL-01"))
	var definition := shooter.weapon.definition
	var result := _attack(["A-SOL-01"], "B-SOL-01")
	check(result.accepted_actor_ids == ["A-SOL-01"], "atacar a un objetivo a la vista: aceptado")
	await _wait_until(func() -> bool: return _shots.get("A-SOL-01", []).size() >= SHOTS_TO_RECORD, MAX_ATTACK_FRAMES)

	var ticks: Array[int] = []
	for shot: Dictionary in _shots.get("A-SOL-01", []):
		ticks.append(shot["tick"])
	check(ticks.size() >= SHOTS_TO_RECORD, "se registran %d disparos (obtenido %d)" % [SHOTS_TO_RECORD, ticks.size()])
	if ticks.size() < SHOTS_TO_RECORD:
		return
	# D193: a más de CONTROLLED_FIRE_DISTANCE, el fuego controlado espera a que baje el retroceso:
	# ni más deprisa que el arma ni más despacio que lo que tarda en recuperar un disparo.
	var controlled := GroundMath.flat_distance(shooter.global_position, target.global_position) \
		> FireControl.CONTROLLED_FIRE_DISTANCE
	var slowest := definition.shot_interval_ticks()
	if controlled:
		slowest = maxi(slowest, ceili(definition.recoil_per_shot / definition.recoil_recovery_per_second
			* SimulationClock.TICKS_PER_SECOND) + 1)
	var in_magazine := true
	for i in range(1, definition.magazine_size):
		var gap := ticks[i] - ticks[i - 1]
		in_magazine = in_magazine and gap >= definition.shot_interval_ticks() and gap <= slowest
	check(in_magazine, "los 30 disparos del cargador van cada %d–%d ticks" % [definition.shot_interval_ticks(), slowest])
	var reload_gap := ticks[definition.magazine_size] - ticks[definition.magazine_size - 1]
	check(reload_gap >= definition.reload_ticks() and reload_gap <= definition.reload_ticks() + 2,
		"tras vaciar el cargador hay una recarga de 150 ticks antes del disparo 31 (hueco %d)" % reload_gap)
	var after_reload := ticks.size() - definition.magazine_size
	check(shooter.weapon.reserve_rounds == 90 and shooter.weapon.rounds_in_magazine == 30 - after_reload,
		"munición coherente: reserva infinita (sigue en 90, D106) y %d en el cargador (obtenido %d y %d)" % [
			30 - after_reload, shooter.weapon.reserve_rounds, shooter.weapon.rounds_in_magazine])

	var from_shooter := _events_from("A-SOL-01")
	check(from_shooter.size() > 0 and from_shooter.size() <= ticks.size(),
		"impactos: %d de %d disparos; nunca más eventos que disparos" % [from_shooter.size(), ticks.size()])
	# JUG-053 (D237): antes, «la salud baja exactamente 34 por impacto». Ahora el daño depende de la
	# zona (tronco entre 26 y 60, el resto el del arma) y el objetivo es de prueba (invulnerable: un
	# tiro en la cabeza lo mataría aunque tuviera mucha salud); se mide el daño de cada impacto.
	var wrong_amount := 0
	for event in from_shooter:
		var torso := event.hit_zone == "body" and event.amount >= definition.torso_damage_min and event.amount <= definition.torso_damage_max
		var other := event.hit_zone != "body" and is_equal_approx(event.amount, definition.damage)
		wrong_amount += 0 if torso or other else 1
	check(wrong_amount == 0 and target.health.current == TOUGH_HEALTH,
		"cada impacto hace el daño de su zona (%d fuera de regla) y el objetivo de prueba no pierde salud" % wrong_amount)
	check(_unique_event_ids(), "cada evento de daño tiene un ID único")

	_outcomes.clear()
	_messages.clear()
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ["A-SOL-01"] as Array[String]))
	check(_outcomes.get("A-SOL-01") == OrderOutcome.Kind.CANCELLED and not shooter.has_active_order(),
		"detener corta el ataque (CANCELLED)")
	check(_messages.has("[CMD] %s ATTACK terminado: 1 canceladas (A-SOL-01)" % result.command_id),
		"el ataque detenido se resume en el registro (%s)" % [_messages])
	var fired := _total_shots()
	await _h.wait_physics(30)
	check(_total_shots() == fired, "tras detener no se dispara más")


# --- Camino del jugador: clic derecho sobre un enemigo -----------------------------------

func _check_player_attack_input() -> void:
	var history := _lab.dispatcher.history
	_lab.selection.select_at(_h.screen_of(_unit("A-SOL-01").get_center()), false)
	check(_lab.selection.selected_ids() == ["A-SOL-01"], "se selecciona A-SOL-01 con un clic")
	_h.click(_h.screen_of(_unit("B-SOL-01").get_center()), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(2)
	var last: CommandResult = history.back()
	check(last.kind == "ATTACK" and last.accepted_actor_ids == ["A-SOL-01"] and _unit("A-SOL-01").fire_control.target == _unit("B-SOL-01"),
		"clic derecho sobre un enemigo a la vista emite ATTACK aceptado (%s)" % last.kind)
	_h.click(_h.screen_of(_unit("B-SOL-02").get_center()), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(2)
	last = history.back()
	check(last.kind == "ATTACK" and last.reason_by_actor.get("A-SOL-01", "") == "sin línea de tiro",
		"clic derecho sobre un enemigo oculto: ATTACK rechazado, sin línea de tiro")
	check(_unit("A-SOL-01").fire_control.target == _unit("B-SOL-01"), "un ATTACK rechazado no cancela el ataque en curso")
	_h.key(KEY_SPACE)
	_lab.selection.clear_selection()
	check(not _unit("A-SOL-01").has_active_order(), "Espacio detiene el ataque")
	await _h.wait_physics(30)


# --- M2-4: el objetivo se oculta; no se le sigue -----------------------------------------

func _check_target_lost() -> void:
	var shooter := _unit("A-SOL-01")
	var target := _make_tough(_unit("B-SOL-01"))
	var result := _attack(["A-SOL-01"], "B-SOL-01")
	check(result.accepted_actor_ids == ["A-SOL-01"], "nuevo ataque contra B-SOL-01: aceptado")
	await _h.wait_physics(30)
	_outcomes.erase("A-SOL-01")
	var hide := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ["B-SOL-01"] as Array[String],
		Vector3(-4, 0, 6), "", LabCombat.HOSTILE_FACTION_ID))
	check(hide.accepted_actor_ids == ["B-SOL-01"], "el Bando B ordena a B-SOL-01 ocultarse tras la pared")

	var shots_before: int = _shots.get("A-SOL-01", []).size()
	var blind_shots := 0
	var frames := 0
	while shooter.has_active_order() and frames < MAX_ATTACK_FRAMES:
		await tree.physics_frame
		frames += 1
		var shots: Array = _shots.get("A-SOL-01", [])
		if shots.size() > shots_before and shots.back()["tick"] == _lab.clock.tick:
			if shooter.fire_control.line_blocker(target) == LineOfFire.Blocker.WORLD:
				blind_shots += 1
	check(_outcomes.get("A-SOL-01") == OrderOutcome.Kind.TARGET_LOST,
		"al ocultarse el objetivo el ataque termina como TARGET_LOST (%s)" % _outcome_name("A-SOL-01"))
	check(shooter.fire_control.line_blocker(target) == LineOfFire.Blocker.WORLD,
		"en ese momento la pared tapa de verdad al objetivo")
	check(blind_shots == 0, "ningún disparo sale con el objetivo tapado (%d)" % blind_shots)
	check(_messages.has("[CMD] %s ATTACK terminado: 1 perdieron la línea de tiro (A-SOL-01)" % result.command_id),
		"el registro explica que se perdió la línea de tiro")
	var fired := _total_shots()
	await _h.wait_physics(120)
	check(_total_shots() == fired and not shooter.has_active_order(),
		"tras perder la línea de tiro no dispara a la posición oculta (2 s sin disparos)")
	await _wait_until(func() -> bool: return not target.has_active_order(), MAX_ATTACK_FRAMES)


# --- M2-5: el mismo impacto no se aplica dos veces ---------------------------------------

func _check_damage_idempotence() -> void:
	var target := _unit("B-SOL-04")
	var event := _lab.damage.new_event("A-SOL-04", target.entity_id, target.get_aim_point(), "bullet", 10.0, _lab.clock.tick)
	check(_lab.damage.apply(event) and is_equal_approx(target.health.current, 90.0), "un evento de 10 de daño deja 90 de salud")
	check(not _lab.damage.apply(event) and is_equal_approx(target.health.current, 90.0),
		"aplicar otra vez el mismo evento no tiene efecto (salud %.0f)" % target.health.current)
	var other := _lab.damage.new_event("A-SOL-04", target.entity_id, target.get_aim_point(), "bullet", 10.0, _lab.clock.tick)
	check(other.event_id != event.event_id, "cada evento nuevo recibe otro ID (%s, %s)" % [event.event_id, other.event_id])
	var ghost := _lab.damage.new_event("A-SOL-04", "B-SOL-99", Vector3.ZERO, "bullet", 10.0, _lab.clock.tick)
	check(not _lab.damage.apply(ghost), "un evento contra una entidad inexistente no se aplica")
	check(_unique_event_ids(), "los IDs de evento siguen siendo únicos")


# --- M2-6: muerte durante una orden propia y ajena ---------------------------------------

func _check_death() -> void:
	var victim := _unit("B-SOL-03")
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ["B-SOL-03"] as Array[String],
		Vector3(28, 0, -20), "", LabCombat.HOSTILE_FACTION_ID))
	await _h.wait_physics(10)
	var attack := _attack(["A-SOL-03"], "B-SOL-03")
	check(attack.accepted_actor_ids == ["A-SOL-03"], "A-SOL-03 ataca a B-SOL-03 mientras corre: aceptado")
	await _wait_until(func() -> bool: return not victim.is_capable(), MAX_ATTACK_FRAMES)
	await tree.physics_frame

	check(not victim.is_capable() and victim.health.current == 0.0, "B-SOL-03 muere con salud 0")
	var effective := 0.0
	for event in _damage_events:
		if event.target_id == victim.entity_id:
			effective += event.effective_amount
	check(is_equal_approx(effective, victim.health.max_health),
		"el daño efectivo sumado es exactamente su salud (%.0f); el sobrante del último impacto no cuenta" % effective)
	check(_outcomes.get("A-SOL-03") == OrderOutcome.Kind.TARGET_DOWN and not _unit("A-SOL-03").has_active_order(),
		"el atacante termina su orden como TARGET_DOWN (%s)" % _outcome_name("A-SOL-03"))
	check(_outcomes.get("B-SOL-03") == OrderOutcome.Kind.ACTOR_DOWN and not victim.has_active_order(),
		"el movimiento de la víctima termina como ACTOR_DOWN (%s)" % _outcome_name("B-SOL-03"))
	check(_messages.has("[CMD] %s ATTACK terminado: 1 abatieron al objetivo" % attack.command_id),
		"el registro resume el ataque como objetivo abatido")
	check(_deaths == ["B-SOL-03<-A-SOL-03"], "una sola muerte registrada, con su autor (%s)" % [_deaths])
	check(victim.collision_layer == 0, "el cuerpo deja de colisionar: no bloquea balas ni clics")

	var events_before := _damage_events.size()
	await _h.wait_physics(60)
	var late := 0
	for i in range(events_before, _damage_events.size()):
		late += 1 if _damage_events[i].target_id == victim.entity_id else 0
	check(late == 0, "nadie sigue dañando al abatido")

	var result := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ["B-SOL-03"] as Array[String],
		Vector3(20, 0, 20), "", LabCombat.HOSTILE_FACTION_ID))
	check(result.reason_by_actor.get("B-SOL-03", "") == "unidad abatida", "una unidad abatida no acepta órdenes")
	result = _attack(["A-SOL-02"], "B-SOL-03")
	check(result.reason_by_actor.get("A-SOL-02", "") == "el objetivo ya está abatido", "no se puede atacar a un abatido")
	var received := _events_to(victim.entity_id)
	check(not received.is_empty() and not _lab.damage.apply(received[0]),
		"reaplicar un impacto ya aplicado al abatido se rechaza")


# --- Reinicio -----------------------------------------------------------------------------

func _check_restart() -> void:
	_make_tough(_unit("B-SOL-01"))
	_attack(["A-SOL-03"], "B-SOL-01")
	await _h.wait_physics(20)
	await _h.close_lab()
	var again := await _h.open()
	again.autonomous_fire.enabled = false
	again.autonomous_cover.enabled = false
	var all_full := true
	for unit in again.units:
		all_full = all_full and unit.is_capable() and unit.health.current == unit.health.max_health \
			and unit.weapon.rounds_in_magazine == 30 and not unit.has_active_order()
	check(again.units.size() == 8 and all_full, "reiniciar en pleno combate: 8 soldados vivos, con munición y sin órdenes")
	await _h.dispose()
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check(tree.root.get_child_count() == 0 and orphans == 0, "sin nodos restantes ni huérfanos (%d)" % orphans)


# --- Utilidades -------------------------------------------------------------------------

func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _attack(actor_ids: Array[String], target_id: String) -> CommandResult:
	return _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, actor_ids, Vector3.ZERO, target_id))


## Sube la salud para medir cadencia y cargadores sin que el objetivo muera antes. JUG-053 (D237):
## además, de prueba (invulnerable): un tiro en la cabeza mata con cualquier salud.
func _make_tough(unit: Soldier) -> Soldier:
	unit.health.max_health = TOUGH_HEALTH
	unit.health.current = TOUGH_HEALTH
	unit.health.invulnerable = true
	return unit


func _record_shot(from: Vector3, to: Vector3, unit: Soldier) -> void:
	var shots: Array = _shots.get_or_add(unit.entity_id, [])
	shots.append({"tick": _lab.clock.tick, "from": from, "to": to})


func _total_shots() -> int:
	var total := 0
	for shots: Array in _shots.values():
		total += shots.size()
	return total


func _events_from(source_id: String) -> Array[DamageEvent]:
	var events: Array[DamageEvent] = []
	for event in _damage_events:
		if event.source_id == source_id:
			events.append(event)
	return events


func _events_to(target_id: String) -> Array[DamageEvent]:
	var events: Array[DamageEvent] = []
	for event in _damage_events:
		if event.target_id == target_id:
			events.append(event)
	return events


func _unique_event_ids() -> bool:
	var seen: Dictionary = {}
	for event in _damage_events:
		if seen.has(event.event_id):
			return false
		seen[event.event_id] = true
	return true


func _wait_until(condition: Callable, max_frames: int) -> int:
	var frames := 0
	while not condition.call() and frames < max_frames:
		await tree.physics_frame
		frames += 1
	return frames


func _any_active() -> bool:
	for unit in _lab.units:
		if unit.has_active_order():
			return true
	return false


func _outcome_name(entity_id: String) -> String:
	return OrderOutcome.name_of(_outcomes[entity_id]) if _outcomes.has(entity_id) else "sin final"


func _all_rejected_with(result: CommandResult, count: int, reason_prefix: String) -> bool:
	if not result.accepted_actor_ids.is_empty() or result.rejected_actor_ids.size() != count:
		return false
	for why: String in result.reason_by_actor.values():
		if not why.begins_with(reason_prefix):
			return false
	return true
