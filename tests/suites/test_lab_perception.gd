extends TestSuite

## RTS-002 etapa 2: percepción limitada, memoria de amenazas y fuego autónomo en el
## laboratorio de combate. Criterio M2-7 de la tarjeta y la parte autónoma de M2-4.

const LAB_COMBAT_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_combat.tscn")
const SCAN_WAIT: int = PerceptionService.SCAN_INTERVAL_TICKS * 2 + 2
const MAX_BATTLE_FRAMES: int = 60 * 60
const QUIET_FRAMES: int = 60 * 3
const HIDE_POSITION: Vector3 = Vector3(-4, 0, 6)
const A04_DESTINATION: Vector3 = Vector3(-10, 0, -28)

var _h: LabHarness
var _lab: Lab
var _messages: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_COMBAT_SCENE)
	_lab = await _h.open()
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))

	await _check_initial_sight()
	await _check_field_of_view()
	await _check_scan_schedule()
	await _check_memory_of_hidden()
	await _h.close_lab()

	_lab = await _h.open()
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))
	await _check_autonomous_battle()
	await _h.dispose()


# --- Qué ve cada uno al empezar -------------------------------------------------------

func _check_initial_sight() -> void:
	await _h.wait_physics(SCAN_WAIT)
	check(_visible_ids("A-SOL-01") == ["B-SOL-01", "B-SOL-03"],
		"A-SOL-01 ve a B-SOL-01 y B-SOL-03, no a los dos tapados por la pared (%s)" % [_visible_ids("A-SOL-01")])
	check(_visible_ids("B-SOL-02").is_empty(), "B-SOL-02, tras la pared, no ve a nadie (%s)" % [_visible_ids("B-SOL-02")])
	var seen_by_anyone := false
	for unit in _lab.player_units:
		seen_by_anyone = seen_by_anyone or unit.memory.has("B-SOL-02")
	check(not seen_by_anyone, "nadie del Bando A conoce a B-SOL-02")
	check(_visible_ids("A-SOL-04") == ["B-SOL-01"],
		"A-SOL-04 ve a B-SOL-01; B-SOL-04 está a 79 m, fuera del alcance de la vista (%s)" % [_visible_ids("A-SOL-04")])
	var record := _unit("A-SOL-01").memory.get_record("B-SOL-01")
	check(record != null and record.confidence == 1.0 and record.source == "vision"
		and record.last_position.is_equal_approx(_unit("B-SOL-01").global_position),
		"un enemigo a la vista se recuerda con su posición, confianza 1 y origen visual")


# --- Campo de visión y percepción cercana ---------------------------------------------

func _check_field_of_view() -> void:
	var observer := _unit("A-SOL-01")
	observer.face(Vector3.FORWARD)
	await _h.wait_physics(SCAN_WAIT)
	var record := observer.memory.get_record("B-SOL-01")
	check(_visible_ids("A-SOL-01").is_empty(), "de espaldas, A-SOL-01 no ve a nadie (%s)" % [_visible_ids("A-SOL-01")])
	check(record != null and not record.is_visible and record.confidence < 1.0,
		"pero recuerda a B-SOL-01, ya no visible y con confianza menor (%.2f)" % (record.confidence if record else -1.0))

	var intruder := _unit("B-SOL-04")
	var home := intruder.global_position
	intruder.global_position = Vector3(0, 0, -4)
	await _h.wait_physics(SCAN_WAIT)
	check(_visible_ids("A-SOL-01") == ["B-SOL-04"],
		"un enemigo a 4 m por la espalda se percibe (%s)" % [_visible_ids("A-SOL-01")])
	intruder.global_position = home
	observer.face(Vector3.BACK)
	await _h.wait_physics(SCAN_WAIT)
	check(_visible_ids("A-SOL-01") == ["B-SOL-01", "B-SOL-03"], "al volverse, vuelve a ver a los dos de enfrente")


# --- Escalonado y presupuesto ---------------------------------------------------------

func _check_scan_schedule() -> void:
	var before: Dictionary = _lab.perception.scans_by_observer.duplicate()
	var frames := PerceptionService.SCAN_INTERVAL_TICKS * 10
	await _h.wait_physics(frames)
	var wrong := PackedStringArray()
	for unit in _lab.units:
		var delta: int = _lab.perception.scans_by_observer.get(unit.entity_id, 0) - before.get(unit.entity_id, 0)
		if delta < 9 or delta > 11:
			wrong.append("%s=%d" % [unit.entity_id, delta])
	check(wrong.is_empty(), "cada soldado barre a 5 Hz: 10 ± 1 barridos en 2 s %s" % [wrong])
	check(_lab.perception.peak_rays_per_tick <= PerceptionService.MAX_RAYS_PER_TICK,
		"nunca más de %d rayos de visión por tick (máximo %d)" % [PerceptionService.MAX_RAYS_PER_TICK, _lab.perception.peak_rays_per_tick])


# --- La memoria guarda la última posición vista, no la real ----------------------------

func _check_memory_of_hidden() -> void:
	var observer := _unit("A-SOL-01")
	var target := _unit("B-SOL-01")
	var hide := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ["B-SOL-01"] as Array[String],
		HIDE_POSITION, "", LabCombat.HOSTILE_FACTION_ID))
	check(hide.accepted_actor_ids == ["B-SOL-01"], "B-SOL-01 va a esconderse tras la pared")

	var leaked := 0
	var frozen_position: Variant = null
	var frames := 0
	while target.has_active_order() and frames < 60 * 20:
		await tree.physics_frame
		frames += 1
		var record := observer.memory.get_record("B-SOL-01")
		if record == null or record.is_visible:
			continue
		if frozen_position == null:
			frozen_position = record.last_position
		elif not record.last_position.is_equal_approx(frozen_position):
			leaked += 1
	var record := observer.memory.get_record("B-SOL-01")
	check(record != null and not record.is_visible, "al llegar, B-SOL-01 sigue en la memoria pero ya no visible")
	check(leaked == 0, "mientras no se ve, la posición recordada no se mueve con el enemigo (%d frames con fuga)" % leaked)
	if record != null:
		var gap := GroundMath.flat_distance(record.last_position, target.global_position)
		check(gap > 1.0, "la posición recordada es la última vista, a %.1f m de la real" % gap)
		check(not _lab.perception.can_see(observer, target), "y en efecto la pared lo tapa ahora")

	var forget_frames := int(ThreatMemory.FORGET_SECONDS * SimulationClock.TICKS_PER_SECOND) + SCAN_WAIT
	await _h.wait_physics(forget_frames)
	check(not observer.memory.has("B-SOL-01"), "a los %.0f s sin verlo se olvida" % ThreatMemory.FORGET_SECONDS)


# --- Fuego autónomo de los dos bandos -------------------------------------------------

func _check_autonomous_battle() -> void:
	_messages.clear()
	# Las lambdas capturan las variables locales por valor: los contadores van en un diccionario.
	var stats: Dictionary = {"A": 0, "B": 0, "blind": 0, "a04_moving": 0}
	var bad_decisions: Array[String] = []
	var deaths: Array[String] = []
	# Mide percepción y fuego: nadie sale de su sitio a atender a un caído (eso es test_treatment).
	_lab.care.enabled = false

	for unit in _lab.units:
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
			stats[unit.faction_id] += 1
			var target := unit.fire_control.target if unit.fire_control.target != null else unit.fire_control.move_target
			if target != null and unit.fire_control.line_blocker(target) == LineOfFire.Blocker.WORLD:
				stats["blind"] += 1
			# D116: en marcha solo dispara caminando (fuego en marcha), sin pararse ni cambiar de orden.
			if unit.entity_id == "A-SOL-04" and unit.locomotion.is_moving and not unit.fire_control.is_firing_on_move():
				stats["a04_moving"] += 1)
		unit.went_down.connect(func(id: String, _killer: String) -> void: deaths.append(id))
	_lab.dispatcher.command_resolved.connect(func(result: CommandResult) -> void:
		if result.issuer_id != Command.AUTONOMOUS_ISSUER_ID or result.kind != "ATTACK":
			return
		for actor_id in result.accepted_actor_ids:
			var record := _unit(actor_id).memory.get_record(result.target_entity_id)
			if record == null or not record.is_visible:
				bad_decisions.append("%s→%s" % [actor_id, result.target_entity_id]))

	# Orden del jugador antes de que empiece el fuego: A-SOL-04 cruza su esquina a la vista
	# de B-SOL-01 y no debe pararse a disparar mientras se mueve (D116: puede disparar caminando).
	var move := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ["A-SOL-04"] as Array[String], A04_DESTINATION))
	check(move.accepted_actor_ids == ["A-SOL-04"], "A-SOL-04 recibe una orden de movimiento del jugador")

	# El combate acaba cuando pasan unos segundos sin disparos: o cae un bando o los
	# supervivientes no se ven entre sí.
	var frames := 0
	var last_shot_frame := 0
	var total_shots := 0
	# JUG-053 (D237): impactos que recibe B-SOL-02 mientras sigue en su sitio tras la pared.
	var b02 := _unit("B-SOL-02")
	var b02_post := b02.global_position
	var b02_health := b02.health.current
	var b02_hit_behind := 0
	var b02_left := false
	while frames < MAX_BATTLE_FRAMES and (total_shots == 0 or frames - last_shot_frame < QUIET_FRAMES):
		await tree.physics_frame
		frames += 1
		b02_left = b02_left or GroundMath.flat_distance(b02.global_position, b02_post) > 1.0
		if not b02_left and b02.health.current < b02_health:
			b02_hit_behind += 1
		b02_health = b02.health.current
		if stats["A"] + stats["B"] != total_shots:
			total_shots = stats["A"] + stats["B"]
			last_shot_frame = frames
		elif _anyone_engaging():
			# Una pausa mientras alguien llega, cambia de postura o sigue atacando no es el
			# final del combate (con inercia A-SOL-04 tarda más en llegar y agacharse).
			last_shot_frame = frames
	print("  batalla: %.1f s, disparos A=%d B=%d, bajas %s" % [frames / 60.0, stats["A"], stats["B"], deaths])

	check(frames < MAX_BATTLE_FRAMES, "el fuego cesa antes de %d s (%.1f s)" % [MAX_BATTLE_FRAMES / 60, frames / 60.0])
	var missed := _unused_opportunities()
	check(missed.is_empty(), "al cesar, ningún superviviente tiene a la vista un enemigo al que pueda disparar %s" % [missed])
	check(stats["A"] > 0 and stats["B"] > 0, "los dos bandos disparan por su cuenta (A %d, B %d)" % [stats["A"], stats["B"]])
	check(deaths.size() >= 2, "hay bajas en el combate autónomo (%d)" % deaths.size())
	check(bad_decisions.is_empty(), "cada ATTACK autónomo apunta a un enemigo visible en ese momento %s" % [bad_decisions])
	check(stats["blind"] == 0, "ningún disparo sale con el objetivo tapado (%d)" % stats["blind"])
	check(stats["a04_moving"] == 0, "A-SOL-04 no se para a disparar: en marcha solo dispara caminando (D116)")
	# JUG-053 (D237): antes, «siempre tras la pared, no recibe ni un impacto» al final. Con la
	# bala en la cabeza mortal el combate acaba antes y los supervivientes salen a buscar el último
	# contacto: B-SOL-02 deja la pared y ahí sí le pueden dar. Se mide lo que importa: tras la
	# pared, ningún impacto.
	check(b02_hit_behind == 0,
		"B-SOL-02, mientras sigue tras la pared, no recibe ni un impacto (%d; salió: %s)" % [b02_hit_behind, b02_left])
	var auto_lines := 0
	for text in _messages:
		auto_lines += 1 if text.contains("ATTACK") else 0
	check(auto_lines == 0, "las órdenes autónomas no inundan el registro (%d líneas ATTACK)" % auto_lines)


## Algún superviviente sigue en marcha, cambiando de postura o con un ataque activo.
func _anyone_engaging() -> bool:
	for unit in _lab.units:
		if unit.is_capable() and (unit.locomotion.is_moving or unit.posture.is_transitioning() \
				or unit.fire_control.is_attacking):
			return true
	return false


## Parejas vivas que se ven y podrían dispararse: tras el combate debería no quedar ninguna.
func _unused_opportunities() -> Array[String]:
	var missed: Array[String] = []
	for shooter in _lab.units:
		if not shooter.is_capable():
			continue
		for target in _lab.units:
			if target.faction_id == shooter.faction_id or not target.is_capable():
				continue
			if _lab.perception.can_see(shooter, target) and shooter.fire_control.attack_blocker(target).is_empty():
				missed.append("%s→%s" % [shooter.entity_id, target.entity_id])
	return missed


# --- Utilidades -------------------------------------------------------------------------

func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _visible_ids(entity_id: String) -> Array[String]:
	var ids: Array[String] = []
	for record in _unit(entity_id).memory.visible_records():
		ids.append(record.entity_id)
	ids.sort()
	return ids
