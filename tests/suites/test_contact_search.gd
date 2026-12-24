extends TestSuite

## RTS-008: avance cauteloso hacia el último contacto (ADV-01a a ADV-01f, D099). Campo de
## pruebas con un azul y un rojo a más de 60 m (el alcance de vista): los demás caen al
## empezar. El rojo es un blanco quieto (sin IA de cobertura) en alto el fuego.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const BLUE_START: Vector3 = Vector3(10, 0, -45)
const RED_POSITION: Vector3 = Vector3(-10, 0, 45)
## Contacto sin nadie, a 25 m del azul.
const EMPTY_CONTACT: Vector3 = Vector3(10, 0, -20)
const ADVANCE_FRAMES: int = 60 * 90
const QUIET_FRAMES: int = 60 * 15
const STEP_TIMEOUT_FRAMES: int = 60 * 20
const MARGIN_TICKS: int = PerceptionService.SCAN_INTERVAL_TICKS + 2

var _h: LabHarness
var _lab: Lab
var _blue: Soldier
var _red: Soldier


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	await _open()
	await _check_advance()
	await _h.close_lab()

	await _open()
	await _check_quiet_required()
	await _h.close_lab()

	await _open()
	await _check_stop_on_sight()
	await _h.close_lab()

	await _open()
	await _check_stop_on_suppression()
	await _h.close_lab()

	await _open()
	await _check_empty_contact()
	await _h.close_lab()

	await _open()
	await _check_player_order()
	await _h.close_lab()

	await _open()
	await _check_no_contact()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	# F6-5/F6-6 (D277, D278): sin moral. Esta suite mide otra conducta bajo fuego y bajas a propósito
	# extremas (supresión larga, compañeros caídos al lado), que quebrarían y harían retirarse al medido.
	_lab.morale.enabled = false
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.disabled_factions = ["B"]
	_blue = _unit("A-SOL-01")
	_red = _unit("B-SOL-01")
	for unit in _lab.units:
		if unit != _blue and unit != _red:
			_kill(unit)
	_hold_fire(_red)
	_blue.global_position = BLUE_START
	_red.global_position = RED_POSITION
	_blue.face(Vector3.BACK)
	_lab.autonomous_cover.set_anchor(_blue.entity_id, BLUE_START)
	await _h.wait_physics(2)
	# El mapa de navegación del viewport se vuelve a sincronizar al quitar el laboratorio
	# anterior: unos frames, las consultas devuelven el origen.
	var map := _lab.navigation_region.get_navigation_map()
	for frame in 120:
		if GroundMath.flat_distance(NavigationServer3D.map_get_closest_point(map, BLUE_START), BLUE_START) < 0.5:
			break
		await tree.physics_frame
	_forget_all(_blue)


## Para que nadie caiga mientras se miran.
func _hold_fire(unit: Soldier) -> void:
	var ids: Array[String] = [unit.entity_id]
	var hold := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, "test", unit.faction_id, ids)
	hold.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(hold)


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _kill(unit: Soldier) -> void:
	var event := _lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", unit.health.max_health, _lab.clock.tick)
	_lab.damage.apply(event)


## Borra lo que vio al aparecer: el contacto lo pone cada prueba.
func _forget_all(unit: Soldier) -> void:
	for record in unit.memory.records():
		unit.memory.forget(record.key)
	unit.memory.clear_contact()


func _contact_near_red() -> void:
	_blue.memory.hear(RED_POSITION + Vector3(4, 0, -3), 12.0, _lab.clock.tick)


# --- ADV-01a: avanza de puesto en puesto hasta verlo -----------------------------------------

func _check_advance() -> void:
	# En alto el fuego: así sigue viéndolo (si lo abatiera, iría a revisar donde cayó).
	_hold_fire(_blue)
	_contact_near_red()
	var start_tick := _lab.clock.tick
	var first_step_tick := -1
	var ends: Array[float] = []
	var covered_ends := 0
	var card_seen := false
	var saw_tick := -1
	var steps_at_sight := -1
	var steps_while_shootable := 0
	var last_steps := 0
	var was_stepping := false
	for frame in ADVANCE_FRAMES:
		await tree.physics_frame
		var stepping := _lab.contact_search.is_stepping(_blue.entity_id)
		if stepping and first_step_tick < 0:
			first_step_tick = _lab.clock.tick
		if stepping and not card_seen:
			card_seen = Hud.describe(_blue, _lab.cover, null, null, null, null, null, _lab.contact_search).contains("avanzando con cautela")
		# El paso que se corta al verlo no cuenta como terminado.
		if saw_tick < 0 and _blue.memory.has(_red.entity_id):
			saw_tick = _lab.clock.tick
			steps_at_sight = _lab.contact_search.step_count
		var record := _blue.memory.get_record(_red.entity_id)
		var shootable := record != null and record.is_visible and _blue.fire_control.attack_blocker(_red).is_empty()
		if _lab.contact_search.step_count > last_steps and shootable:
			steps_while_shootable += 1
		last_steps = _lab.contact_search.step_count
		if was_stepping and not stepping and saw_tick < 0:
			ends.append(GroundMath.flat_distance(_blue.global_position, _blue.memory.last_contact_position))
			covered_ends += 1 if _lab.cover.held_by(_blue.entity_id) != null else 0
		was_stepping = stepping
		if saw_tick >= 0 and _lab.clock.tick > saw_tick + 60 * 15:
			break
	check(first_step_tick >= 0 and first_step_tick - start_tick >= roundi(ContactSearch.QUIET_SECONDS * 60) - MARGIN_TICKS,
		"ADV-01a: primer paso tras 8 s sin nada (a los %.1f s)" % ((first_step_tick - start_tick) / 60.0))
	check(card_seen, "ADV-01a: la ficha dice «avanzando con cautela»")
	var closer := ends.size() >= 2
	for i in range(1, ends.size()):
		closer = closer and ends[i] < ends[i - 1]
	check(closer, "ADV-01a: cada paso termina más cerca del contacto (%s m)" % str(ends.map(func(d: float) -> String: return "%.1f" % d)))
	check(covered_ends >= 1, "ADV-01a: al menos un paso acaba en un puesto (%d de %d)" % [covered_ends, ends.size()])
	check(saw_tick >= 0, "ADV-01a: acaba viendo al rojo (a los %.1f s)" % ((saw_tick - start_tick) / 60.0))
	# Termina el paso en curso (va a un puesto). Puede acercarse si lo ve fuera de alcance o sin
	# línea, pero no empieza un paso mientras puede dispararle.
	check(steps_at_sight >= 0 and steps_while_shootable == 0,
		"ADV-01a: ningún paso nuevo mientras puede dispararle (%d pasos tras verlo)" % (_lab.contact_search.step_count - steps_at_sight))


# --- ADV-01b: suprimido o viendo a alguien, no avanza ----------------------------------------

func _check_quiet_required() -> void:
	_contact_near_red()
	var steps := _lab.contact_search.step_count
	for frame in QUIET_FRAMES:
		if _blue.suppression.value < 0.6:
			_lab.suppression.add_pressure(_blue, 0.6 - _blue.suppression.value)
		await tree.physics_frame
	check(_blue.suppression.is_suppressed() and _lab.contact_search.step_count == steps,
		"ADV-01b: suprimido %d s, ningún paso" % (QUIET_FRAMES / 60))
	# Viendo al rojo (cerca, delante), tampoco.
	_hold_fire(_blue)
	_red.global_position = _blue.global_position + Vector3(0, 0, 20)
	for frame in QUIET_FRAMES:
		await tree.physics_frame
	check(_blue.memory.has(_red.entity_id) and _lab.contact_search.step_count == steps,
		"ADV-01b: viéndolo %d s, ningún paso" % (QUIET_FRAMES / 60))


# --- ADV-01c: durante un paso a un puesto, verlo no lo corta; quedar suprimido, sí ---------

## Espera a que empiece un paso hacia un puesto.
func _wait_step() -> void:
	_contact_near_red()
	for frame in ADVANCE_FRAMES:
		await tree.physics_frame
		if _lab.contact_search.is_stepping(_blue.entity_id) and _blue.locomotion.is_moving and frame > 30:
			break
	check(_lab.contact_search.is_stepping(_blue.entity_id) and _lab.cover.held_by(_blue.entity_id) != null,
		"ADV-01c: da un paso hacia un puesto")


func _check_stop_on_sight() -> void:
	await _wait_step()
	_hold_fire(_blue)
	var ahead := GroundMath.flat(_blue.locomotion.target - _blue.global_position)
	_red.global_position = NavigationServer3D.map_get_closest_point(_lab.navigation_region.get_navigation_map(),
		_blue.global_position + ahead.normalized() * 20.0)
	await _h.wait_physics(MARGIN_TICKS * 2)
	check(_blue.memory.has(_red.entity_id), "ADV-01c: ve al rojo")
	check(_lab.contact_search.stopped_count == 0 and (_lab.contact_search.is_stepping(_blue.entity_id)
			or _lab.cover.is_in_cover(_blue)), "ADV-01c: viéndolo, sigue hacia el puesto (ya va a cubierto)")


func _check_stop_on_suppression() -> void:
	await _wait_step()
	var stopped := -1
	for frame in 60 * 2:
		if _blue.suppression.value < 0.6:
			_lab.suppression.add_pressure(_blue, 0.6 - _blue.suppression.value)
		await tree.physics_frame
		if stopped < 0 and not _lab.contact_search.is_stepping(_blue.entity_id):
			stopped = frame
	check(stopped >= 0 and stopped <= MARGIN_TICKS + 2 and _lab.contact_search.stopped_count == 1,
		"ADV-01c: suprimido, deja el paso en el siguiente barrido (%d ticks)" % stopped)


# --- ADV-01d: contacto sin nadie -------------------------------------------------------------

func _check_empty_contact() -> void:
	_blue.memory.hear(EMPTY_CONTACT, 6.0, _lab.clock.tick)
	var cleared := false
	for frame in ADVANCE_FRAMES:
		await tree.physics_frame
		if not _blue.memory.has_contact(_lab.clock.tick) and not _lab.contact_search.is_stepping(_blue.entity_id):
			cleared = true
			break
	check(cleared and _lab.contact_search.step_count >= 1, "ADV-01d: tras %d paso(s), el contacto queda revisado" % _lab.contact_search.step_count)
	check(GroundMath.flat_distance(_blue.global_position, EMPTY_CONTACT) <= ContactSearch.ARRIVE_RADIUS + 1.0,
		"ADV-01d: a %.1f m del contacto" % GroundMath.flat_distance(_blue.global_position, EMPTY_CONTACT))
	var steps := _lab.contact_search.step_count
	await _h.wait_physics(QUIET_FRAMES)
	check(_lab.contact_search.step_count == steps, "ADV-01d: ningún paso más")


# --- ADV-01e: una orden del jugador manda ----------------------------------------------------

func _check_player_order() -> void:
	_contact_near_red()
	# Suelo libre del campo (el de test_lab_field).
	var destination := Vector3(0, 0, -15)
	var ids: Array[String] = [_blue.entity_id]
	var order := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, destination))
	check(not order.accepted_actor_ids.is_empty(), "ADV-01e: orden de mover aceptada %s" % str(order.reason_by_actor))
	var steps := _lab.contact_search.step_count
	var arrived := false
	for frame in STEP_TIMEOUT_FRAMES * 2:
		await tree.physics_frame
		if frame > 2 and not _blue.has_active_order():
			arrived = true
			break
		if _lab.contact_search.step_count != steps:
			break
	check(arrived and _lab.contact_search.step_count == steps and GroundMath.flat_distance(_blue.global_position, destination) < 1.5,
		"ADV-01e: cumple la orden del jugador sin pasos propios")
	for frame in ADVANCE_FRAMES:
		await tree.physics_frame
		if _lab.contact_search.step_count > steps:
			break
	check(_lab.contact_search.step_count > steps, "ADV-01e: terminada la orden, vuelve a avanzar")


# --- ADV-01f: sin contacto -------------------------------------------------------------------

func _check_no_contact() -> void:
	await _h.wait_physics(QUIET_FRAMES)
	check(not _blue.memory.has_contact(_lab.clock.tick) and _lab.contact_search.step_count == 0,
		"ADV-01f: sin contacto, ningún paso en %d s" % (QUIET_FRAMES / 60))
