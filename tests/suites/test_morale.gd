extends TestSuite

## F6-5 (D277): moral. Laboratorio de cobertura sin IA autónoma; los de B, lejos e invulnerables.
## - MO-01: caen dos compañeros a menos de 10 m de A-SOL-01: su moral baja de golpe (0,3 cada uno) y
##   queda afectado; con un tercero se quiebra (señal `broke` y aviso en el registro).
## - MO-02: con miedo reacciona más despacio y apunta peor que firme (mismo blanco).
## - MO-03: tranquilo y con compañeros cerca, la moral se recupera con el tiempo; al pasar de
##   RALLY_ABOVE se rehace (`rallied`).
## - MO-04: solo (sin compañeros a menos de 30 m) y sabiendo de un enemigo, la moral baja poco a poco,
##   pero el aislamiento solo no lo quiebra: no baja de ISOLATION_FLOOR.

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const RECOVER_SECONDS: float = 30.0
const ALONE_SECONDS: float = 8.0

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	var lab := await _h.open()
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	# Solo mide la moral: sin retirada (BreakResponse), los compañeros que se quiebran no se van.
	lab.break_response.enabled = false
	for unit in lab.hostile_units:
		unit.health.invulnerable = true
		unit.fire_stance = Soldier.FireStance.HOLD_FIRE
	var me := lab.player_units[0]
	var steady_reaction := ReactionTime.seconds(me, "X", true)
	var steady_spread := me.fire_control.spread_degrees()
	var broke := {"count": 0}
	var rallied := {"count": 0}
	var messages: Array[String] = []
	lab.dispatcher.message.connect(func(text: String) -> void: messages.append(text))
	lab.morale.broke.connect(func(unit: Soldier) -> void: broke["count"] += 1 if unit == me else 0)
	lab.morale.rallied.connect(func(unit: Soldier) -> void: rallied["count"] += 1 if unit == me else 0)
	# Tres compañeros más, pegados a A-SOL-01, para que caigan cerca y aún le quede compañía.
	var extra: Array[Soldier] = []
	for i in 3:
		extra.append(lab.spawn_soldier(Lab.FACTION_ID, me.global_position + Vector3(1.5 + i, 0, 1.5), Vector3.BACK))
	await _h.wait_physics(5)
	var victims: Array[Soldier] = [lab.player_units[1], lab.player_units[2], lab.player_units[3]]
	for victim in victims:
		victim.global_position = me.global_position + Vector3(-2, 0, 0)
	await _h.wait_physics(2)
	var after: Array[float] = []
	for i in 2:
		_kill(lab, victims[i])
		await _h.wait_physics(2)
		after.append(me.morale)
	var shaken := lab.morale.state_of(me) == MoraleService.State.SHAKEN
	_kill(lab, victims[2])
	await _h.wait_physics(2)
	var logged := messages.any(func(text: String) -> bool: return text.contains("se quiebra") and text.contains(me.entity_id))
	check(absf(after[0] - 0.7) < 0.02 and absf(after[1] - 0.4) < 0.02 and shaken and broke["count"] == 1 and logged
		and lab.morale.state_of(me) == MoraleService.State.BROKEN,
		"MO-01: tras dos bajas cercanas %.2f y %.2f (afectado %s); con la tercera, quebrado (%.2f, señal %d, aviso %s)" % [after[0], after[1],
			shaken, me.morale, broke["count"], logged])
	var fear_reaction := ReactionTime.seconds(me, "X", true)
	var fear_spread := me.fire_control.spread_degrees()
	check(fear_reaction > steady_reaction * 1.4 and fear_spread > steady_spread * 1.4,
		"MO-02: con miedo reacciona en %.2f s (firme %.2f) y dispersa %.2f° (firme %.2f°)" % [fear_reaction, steady_reaction, fear_spread, steady_spread])
	var low := me.morale
	await _h.wait_physics(roundi(RECOVER_SECONDS * SimulationClock.TICKS_PER_SECOND))
	check(me.morale > low + 0.2 and rallied["count"] == 1 and lab.morale.state_of(me) != MoraleService.State.BROKEN,
		"MO-03: tranquilo y acompañado, de %.2f a %.2f en %.0f s (se rehace %d)" % [low, me.morale, RECOVER_SECONDS, rallied["count"]])
	# MO-04: se queda solo (los compañeros que quedan, lejos).
	for unit in extra:
		unit.global_position = me.global_position + Vector3(0, 0, -40)
	await _h.wait_physics(5)
	var alone_start := me.morale
	for second in roundi(ALONE_SECONDS):
		me.memory.observe("X-SOL-99", me.global_position + Vector3(0, 0, 40), lab.clock.tick)
		await _h.wait_physics(SimulationClock.TICKS_PER_SECOND)
	var after_alone := me.morale
	for second in 20:
		me.memory.observe("X-SOL-99", me.global_position + Vector3(0, 0, 40), lab.clock.tick)
		await _h.wait_physics(SimulationClock.TICKS_PER_SECOND)
	check(after_alone < alone_start - 0.05 and me.morale >= MoraleService.ISOLATION_FLOOR - 0.001,
		"MO-04: solo ante un enemigo, la moral baja de %.2f a %.2f en %.0f s y se queda en %.2f (suelo %.2f)" % [alone_start, after_alone,
			ALONE_SECONDS, me.morale, MoraleService.ISOLATION_FLOOR])
	await _h.dispose()


func _kill(lab: Lab, unit: Soldier) -> void:
	lab.damage.apply(lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", unit.health.max_health, lab.clock.tick))
