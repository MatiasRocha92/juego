extends TestSuite

## F6-8 (D279, M4-F): mando rojo. Casa generada (semilla 1); el mando recibe 4 rojos dentro y 2
## detrás de la casa (`LabProcedural.start_red_command`). Las amenazas se le ponen en la memoria a un
## defensor (como si las viera), para medir solo las decisiones del mando. Los dos azules del
## laboratorio se llevan antes a FAR_AWAY m, fuera de la vista (60 m): si no, los rojos los ven
## delante de la casa y la reserva refuerza en el acto.
## - MC-01: reparte: los de dentro defienden la casa (con puesto que vigilar) y los de fuera quedan
##   de reserva, sin orden.
## - MC-02: fotografía propia: un azul que nadie ha visto (lejos de su vista) no está en el parte; uno
##   que ha visto un defensor llega al parte a los REPORT_DELAY_SECONDS, no antes.
## - MC-03: mucha presión (cuatro enemigos conocidos junto a la casa y un defensor caído): la reserva
##   refuerza la defensa.
## - MC-04: un solo enemigo conocido junto a la casa y toda la fuerza entera: la reserva contraataca
##   hacia él, flanqueando.
## - MC-05: con la fuerza por debajo del 35 %, los que quedan se repliegan al punto de repliegue.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const HOUSE_SEED: int = 1
const SETTLE_SECONDS: float = 10.0
const DECIDE_SECONDS: float = 5.0
const FAR_AWAY: float = 100.0

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	await _check_assign_and_intel()
	await _check_reinforce()
	await _check_counter()
	await _check_retreat()
	await _h.dispose()
	LabProcedural.house_seed = -1


func _open() -> LabProcedural:
	LabProcedural.house_seed = HOUSE_SEED
	var lab := await _h.open() as LabProcedural
	for i in lab.player_units.size():
		lab.player_units[i].global_position = lab.outside_front(FAR_AWAY, 2.0 * i)
	await _h.wait_physics(5)
	return lab


func _check_assign_and_intel() -> void:
	var lab := await _open()
	var messages: Array[String] = []
	lab.dispatcher.message.connect(func(text: String) -> void: messages.append(text))
	var reds := lab.start_red_command()
	var commander := lab.enemy_command
	await _h.wait_physics(roundi(SETTLE_SECONDS * SimulationClock.TICKS_PER_SECOND))
	var defending := 0
	for entity_id in commander.defenders:
		var unit := lab.registry.get_entity(entity_id) as Soldier
		defending += 1 if unit.watch_point.is_finite() else 0
	var reserve_idle := 0
	for entity_id in commander.reserve:
		var unit := lab.registry.get_entity(entity_id) as Soldier
		reserve_idle += 1 if not unit.watch_point.is_finite() and not lab.dispatcher.has_player_order(entity_id) else 0
	var told := messages.any(func(text: String) -> bool: return text.begins_with("[MANDO B] defiende"))
	check(reds.size() == 6 and commander.defenders.size() == 4 and defending == 4 and commander.reserve.size() == 2 and reserve_idle == 2 and told,
		"MC-01: %d rojos: %d defienden con puesto (%d), %d de reserva sin orden (%d); aviso %s" % [reds.size(), commander.defenders.size(),
			defending, commander.reserve.size(), reserve_idle, told])
	# MC-02: un azul junto a la casa, que nadie ha visto.
	var blue := lab.player_units[0]
	var unseen_known := commander.intel.has(blue.entity_id)
	var watcher := lab.registry.get_entity(commander.defenders[0]) as Soldier
	watcher.memory.observe(blue.entity_id, blue.global_position, lab.clock.tick)
	await _h.wait_physics(roundi(1.0 * SimulationClock.TICKS_PER_SECOND))
	var early := commander.intel.has(blue.entity_id)
	await _h.wait_physics(roundi(2.5 * SimulationClock.TICKS_PER_SECOND))
	var later := commander.intel.has(blue.entity_id)
	check(not unseen_known and not early and later,
		"MC-02: sin verlo no lo sabe (%s); visto, el parte llega después de %.0f s (a 1 s: %s; a 3,5 s: %s)" % [unseen_known,
			EnemyCommander.REPORT_DELAY_SECONDS, early, later])
	await _h.close_lab()


func _check_reinforce() -> void:
	var lab := await _open()
	lab.start_red_command()
	var commander := lab.enemy_command
	await _h.wait_physics(roundi(SETTLE_SECONDS * SimulationClock.TICKS_PER_SECOND))
	var watcher := lab.registry.get_entity(commander.defenders[0]) as Soldier
	for i in 4:
		watcher.memory.observe("X-SOL-%d" % i, lab.outside_front(8.0, -3.0 + 2.0 * i), lab.clock.tick)
	_kill(lab, lab.registry.get_entity(commander.defenders[1]) as Soldier)
	await _h.wait_physics(roundi(DECIDE_SECONDS * SimulationClock.TICKS_PER_SECOND))
	var reserve_ordered := 0
	for entity_id in commander.reserve:
		reserve_ordered += 1 if lab.dispatcher.has_player_order(entity_id) or (lab.registry.get_entity(entity_id) as Soldier).watch_point.is_finite() else 0
	check(commander.reserve_committed == "reforzar" and reserve_ordered == 2,
		"MC-03: presión alta: la reserva %s (%d de 2 con orden); %s" % [commander.reserve_committed, reserve_ordered,
			commander.decision.describe() if commander.decision != null else "sin decisión"])
	await _h.close_lab()


func _check_counter() -> void:
	var lab := await _open()
	lab.start_red_command()
	var commander := lab.enemy_command
	await _h.wait_physics(roundi(SETTLE_SECONDS * SimulationClock.TICKS_PER_SECOND))
	var watcher := lab.registry.get_entity(commander.defenders[0]) as Soldier
	var enemy_spot := lab.outside_front(10.0)
	var reserve_units: Array[Soldier] = []
	var before := 0.0
	for entity_id in commander.reserve:
		var unit := lab.registry.get_entity(entity_id) as Soldier
		reserve_units.append(unit)
		before += GroundMath.flat_distance(unit.global_position, enemy_spot)
	watcher.memory.observe("X-SOL-0", enemy_spot, lab.clock.tick)
	await _h.wait_physics(roundi(DECIDE_SECONDS * SimulationClock.TICKS_PER_SECOND))
	var flanked := 0
	for unit in reserve_units:
		flanked += 1 if lab.dispatcher.flank_plans.has(unit.entity_id) else 0
	await _h.wait_physics(roundi(4.0 * SimulationClock.TICKS_PER_SECOND))
	var after := 0.0
	for unit in reserve_units:
		after += GroundMath.flat_distance(unit.global_position, enemy_spot)
	check(commander.reserve_committed == "contraatacar" and flanked == 2 and after < before - 4.0,
		"MC-04: un enemigo conocido: la reserva %s (planes de flanqueo %d de 2), se acerca de %.0f a %.0f m (suma); %s" % [
			commander.reserve_committed, flanked, before, after, commander.decision.describe() if commander.decision != null else "-"])
	await _h.close_lab()


func _check_retreat() -> void:
	var lab := await _open()
	var reds := lab.start_red_command()
	var commander := lab.enemy_command
	await _h.wait_physics(roundi(SETTLE_SECONDS * SimulationClock.TICKS_PER_SECOND))
	for i in 4:
		_kill(lab, reds[i])
	await _h.wait_physics(roundi(DECIDE_SECONDS * SimulationClock.TICKS_PER_SECOND))
	var heading := 0
	for unit in reds.slice(4):
		# Ya allí (el punto puede quedar cerca: el borde del mapa lo acerca) o yendo.
		var there: bool = GroundMath.flat_distance(unit.global_position, commander.fallback) < 3.0
		var going: bool = unit.locomotion.is_moving and GroundMath.flat_distance(unit.locomotion.target, commander.fallback) < 3.0
		heading += 1 if there or going else 0
	check(commander.retreated and heading == 2,
		"MC-05: con 2 de 6, se repliegan (%s; %d de 2 en el punto de repliegue o yendo); %s" % [commander.retreated, heading,
			commander.decision.describe() if commander.decision != null else "-"])
	await _h.close_lab()


func _kill(lab: Lab, unit: Soldier) -> void:
	lab.damage.apply(lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", unit.health.max_health, lab.clock.tick))
