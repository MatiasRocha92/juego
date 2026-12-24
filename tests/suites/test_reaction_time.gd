extends TestSuite

## F6-4 (D276): tiempo de reacción humano. Laboratorio de cobertura: B-SOL-03 avanza (con alto el
## fuego, los otros dos de B caídos) y A, con fuego a discreción y sin IA de cobertura, lo ve llegar.
## - RT-01: sorprendido (no veía a nadie), A-SOL-01 tarda en atacarle su tiempo de reacción
##   (ReactionTime, ~0,7 s; como mucho un barrido de percepción más) y no antes.
## - RT-02: su primer disparo sale con prisa: tras el ATTACK le queda un disparo con prisa, que gasta
##   al disparar.
## - RT-03: alertado (disparos oídos), el tiempo de reacción es menor que sorprendido.
## - RT-04: sin tiempo de reacción (`reaction_enabled` apagado), ataca en el primer barrido en que
##   lo ve (como antes de F6-4).

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const THREAT_ID: String = "B-SOL-03"
const WATCH_FRAMES: int = 60 * 25
## Barrido de percepción más lento (tranquilo) en ticks, con margen.
const SCAN_SLACK_TICKS: int = 20

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	var a := await _case(true, false)
	check(a["seen"] >= 0 and a["attack"] >= 0 and a["wait"] >= a["expected"] - 0.02 \
		and a["wait"] <= a["expected"] + float(SCAN_SLACK_TICKS) / SimulationClock.TICKS_PER_SECOND,
		"RT-01: sorprendido, ataca %.2f s después de verlo (reacción %.2f s)" % [a["wait"], a["expected"]])
	check(a["hurried_after_attack"] == 1 and a["hurried_after_shot"] == 0,
		"RT-02: primer disparo con prisa (tras el ataque %d, tras disparar %d)" % [a["hurried_after_attack"], a["hurried_after_shot"]])
	var b := await _case(true, true)
	check(b["expected"] > 0.0 and b["expected"] < a["expected"] * 0.6,
		"RT-03: alertado reacciona en %.2f s (sorprendido %.2f s)" % [b["expected"], a["expected"]])
	var c := await _case(false, false)
	check(c["seen"] >= 0 and c["attack"] >= 0 and c["wait"] <= float(SCAN_SLACK_TICKS) / SimulationClock.TICKS_PER_SECOND,
		"RT-04: sin tiempo de reacción ataca a los %.2f s de verlo" % c["wait"])
	await _h.dispose()


func _case(reaction: bool, alerted: bool) -> Dictionary:
	var lab := await _h.open()
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	lab.autonomous_fire.reaction_enabled = reaction
	for entity_id in ["B-SOL-01", "B-SOL-02"]:
		var other := lab.registry.get_entity(entity_id) as Soldier
		lab.damage.apply(lab.damage.new_event("test", entity_id, other.get_center(), "test_fatal", other.health.max_health, lab.clock.tick))
	for unit in lab.hostile_units:
		unit.fire_stance = Soldier.FireStance.HOLD_FIRE
		unit.health.invulnerable = true
	var observer := lab.player_units[0]
	for unit in lab.player_units.slice(1):
		unit.fire_stance = Soldier.FireStance.HOLD_FIRE
	var result := {"seen": -1, "attack": -1, "wait": -1.0, "expected": 0.0, "hurried_after_attack": -1, "hurried_after_shot": -1}
	lab.dispatcher.command_resolved.connect(func(done: CommandResult) -> void:
		if result["attack"] < 0 and done.kind == "ATTACK" and done.accepted_actor_ids.has(observer.entity_id):
			result["attack"] = lab.clock.tick)
	observer.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		if result["hurried_after_shot"] < 0:
			result["hurried_after_shot"] = observer.fire_control.hurried_shots)
	for frame in WATCH_FRAMES:
		if alerted:
			observer.alert_until_tick = lab.clock.tick + 60
		await tree.physics_frame
		# Se marca tras aceptarse el ATTACK: se mira en el cuadro siguiente, antes del primer disparo.
		if result["attack"] >= 0 and result["hurried_after_attack"] < 0 and result["hurried_after_shot"] < 0:
			result["hurried_after_attack"] = observer.fire_control.hurried_shots
		if result["seen"] < 0:
			var record := observer.memory.get_record(THREAT_ID)
			if record != null and record.is_visible:
				result["seen"] = lab.clock.tick
		if result["attack"] >= 0 and result["hurried_after_shot"] >= 0:
			break
	result["expected"] = lab.autonomous_fire.last_reaction.get(observer.entity_id + "|" + THREAT_ID, 0.0)
	if result["seen"] >= 0 and result["attack"] >= 0:
		result["wait"] = float(result["attack"] - result["seen"]) / SimulationClock.TICKS_PER_SECOND
	await _h.close_lab()
	return result
