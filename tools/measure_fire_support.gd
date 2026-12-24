extends SceneTree

## Medida de M3-26 (RTS-004, etapa 1): ¿el fuego de supresión protege a un compañero que
## cruza al descubierto? Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/measure_fire_support.gd -- [--runs 12]
## Laboratorio de cobertura: B en sus puestos tras las paredes bajas del norte, con fuego a
## discreción (sin IA de cobertura, para que no cambie de puesto). A-SOL-04 cruza 40 m de
## oeste a este por z = 8, a unos 29 m de B, mientras los otros tres de A, en su sitio:
## - «sin apoyo»: alto el fuego (no disparan; B tira al corredor, que es el más cercano);
## B no dispara hasta que sale el corredor (si no, lo abatiría parado durante la espera);
## - «con apoyo»: cada uno suprime el puesto de un soldado de B (posición que A conoce),
##   desde 2 s antes de que salga el corredor hasta que llega.
## Se repite con varias semillas de dispersión y de fase de barrido, como measure_cover_exchange.

const DEFAULT_RUNS: int = 12
const SEED_STRIDE: int = 7919
const RUNNER_ID: String = "A-SOL-04"
const SUPPORT_IDS: Array[String] = ["A-SOL-01", "A-SOL-02", "A-SOL-03"]
const RUN_FROM: Vector3 = Vector3(-20, 0, 8)
const RUN_TO: Vector3 = Vector3(20, 0, 8)
const LEAD_SECONDS: float = 2.0
const SUPPORT_SECONDS: float = 16.0
const MAX_RUN_SECONDS: float = 20.0
const ARRIVE_TIMEOUT_FRAMES: int = 60 * 20


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--runs")
	var runs := int(args[index + 1]) if index >= 0 and index + 1 < args.size() else DEFAULT_RUNS
	var harness := LabHarness.new(self, preload("res://tests/fixtures/labs/lab_cover.tscn"))
	for support in [false, true]:
		var hits := 0
		var downed := 0
		var b_shots := 0
		var b_suppression := 0.0
		var pinned_runs := 0
		var covered := 0.0
		for k in runs:
			var result := await _crossing(harness, support, k)
			hits += result["hits"]
			downed += 1 if result["downed"] else 0
			b_shots += result["b_shots"]
			b_suppression += result["b_suppression"]
			pinned_runs += 1 if result["b_pinned"] else 0
			covered += result["covered"]
		print("[SUPPORT] %s: impactos al corredor %.2f de media · abatido %d/%d · disparos de B %.1f · acierto de B %.0f %% · supresión media de B %.2f · B inmovilizado en %d/%d · recorrido medio %.1f de %.0f m" % [
			"con apoyo" if support else "sin apoyo", float(hits) / runs, downed, runs, float(b_shots) / runs,
			100.0 * hits / maxi(b_shots, 1), b_suppression / runs, pinned_runs, runs, covered / runs,
			RUN_FROM.distance_to(RUN_TO)])
	await harness.dispose()
	quit(0)


func _crossing(harness: LabHarness, support: bool, seed_offset: int) -> Dictionary:
	var lab := await harness.open()
	lab.autonomous_cover.enabled = false
	lab.autonomous_fire.enabled = false
	for unit in lab.units:
		unit.setup_combat(lab.clock, lab.damage, hash(unit.entity_id) + seed_offset * SEED_STRIDE)
	lab.reseed(seed_offset * SEED_STRIDE + 1)
	var runner := lab.registry.get_entity(RUNNER_ID) as Soldier
	runner.global_position = RUN_FROM
	_submit(lab, Command.Kind.STOP, [RUNNER_ID] as Array[String])
	for i in 60 * 30:
		if lab.hostile_units.all(func(unit: Soldier) -> bool: return lab.cover.is_in_cover(unit)):
			break
		await physics_frame
	var hold := lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, "measure", Lab.FACTION_ID, _player_ids(lab))
	hold.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	lab.dispatcher.submit(hold)
	if support:
		for i in SUPPORT_IDS.size():
			var command := lab.dispatcher.create_command(Command.Kind.SUPPRESS, "measure", Lab.FACTION_ID,
				[SUPPORT_IDS[i]] as Array[String], lab.hostile_units[i].global_position)
			command.parameters = {Command.SECONDS_PARAMETER: SUPPORT_SECONDS}
			var accepted := lab.dispatcher.submit(command)
			if accepted.accepted_actor_ids.is_empty():
				print("[SUPPORT] %s no suprime: %s" % [SUPPORT_IDS[i], accepted.reason_by_actor])
	var hits := {"count": 0}
	lab.damage.damage_applied.connect(func(event: DamageEvent) -> void:
		if event.target_id == RUNNER_ID:
			hits["count"] += 1)
	var shots := {"count": 0}
	for unit in lab.hostile_units:
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots["count"] += 1)
	for i in int(LEAD_SECONDS * SimulationClock.TICKS_PER_SECOND):
		await physics_frame
	_submit(lab, Command.Kind.MOVE, [RUNNER_ID] as Array[String], RUN_TO)
	# B empieza a disparar cuando sale el corredor; el apoyo ya lleva LEAD_SECONDS suprimiendo.
	lab.autonomous_fire.enabled = true
	var suppression_sum := 0.0
	var samples := 0
	var pinned := false
	var frames := 0
	while frames < MAX_RUN_SECONDS * SimulationClock.TICKS_PER_SECOND and runner.is_capable() and runner.locomotion.is_moving:
		await physics_frame
		frames += 1
		for unit in lab.hostile_units:
			suppression_sum += unit.suppression.value
			samples += 1
			pinned = pinned or unit.suppression.is_pinned()
	var result := {"hits": hits["count"], "downed": not runner.is_capable(), "b_shots": shots["count"],
		"b_suppression": suppression_sum / maxi(samples, 1), "b_pinned": pinned,
		"covered": GroundMath.flat_distance(runner.global_position, RUN_FROM)}
	await harness.close_lab()
	return result


func _player_ids(lab: Lab) -> Array[String]:
	var ids: Array[String] = []
	for unit in lab.player_units:
		ids.append(unit.entity_id)
	return ids


func _submit(lab: Lab, kind: Command.Kind, ids: Array[String], target: Vector3 = Vector3.ZERO) -> void:
	lab.dispatcher.submit(lab.dispatcher.create_command(kind, "measure", Lab.FACTION_ID, ids, target))
