extends SceneTree

## Medida de la etapa 3 de RTS-004: ¿avanzar por saltos cuesta menos bajas que avanzar
## todos a la vez? Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/measure_bounds.gd -- [--runs 12]
## Laboratorio de saltos: los cuatro de A salen de su línea hacia la fila 3 (`OBJECTIVE`),
## con fuego a discreción; B, en su línea, dispara a discreción y con su IA de cobertura.
## Modos:
## - «todos al paso»: OCCUPY_COVER_LINE en el objetivo (los cuatro van juntos, andando);
## - «saltos al paso»: ADVANCE_BY_BOUNDS sin carrera;
## - «saltos corriendo»: ADVANCE_BY_BOUNDS tal cual (D077).
## Cada intento acaba cuando nadie de A se mueve ni está en un avance, cuando cae un bando
## o a los MAX_SECONDS. Se repite con varias semillas de dispersión y de fase de barrido.

const DEFAULT_RUNS: int = 12
const SEED_STRIDE: int = 7919
const MAX_SECONDS: float = 120.0
const SETTLE_TICKS: int = 60
const MODES: Array[String] = ["todos al paso", "saltos al paso", "saltos corriendo"]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--runs")
	var runs := int(args[index + 1]) if index >= 0 and index + 1 < args.size() else DEFAULT_RUNS
	var harness := LabHarness.new(self, preload("res://tests/fixtures/labs/lab_bounds.tscn"))
	for mode in MODES:
		var totals := {"arrived": 0, "a_deaths": 0, "b_deaths": 0, "seconds": 0.0, "hits_moving": 0,
			"hits_still": 0, "b_shots": 0, "b_pinned_ticks": 0, "a_shots": 0}
		for k in runs:
			var result := await _attempt(harness, mode, k)
			for key: String in totals:
				totals[key] += result[key]
		print("[BOUNDS] %s: llegan %.2f de 4 · bajas A %.2f, B %.2f · %.1f s · impactos a A %.1f andando/corriendo y %.1f quietos · disparos A %.0f, B %.0f · B inmovilizado %.1f s (suma) · %d intentos" % [
			mode, float(totals["arrived"]) / runs, float(totals["a_deaths"]) / runs, float(totals["b_deaths"]) / runs,
			totals["seconds"] / runs, float(totals["hits_moving"]) / runs, float(totals["hits_still"]) / runs,
			float(totals["a_shots"]) / runs, float(totals["b_shots"]) / runs,
			totals["b_pinned_ticks"] / float(runs * SimulationClock.TICKS_PER_SECOND), runs])
	await harness.dispose()
	quit(0)


func _attempt(harness: LabHarness, mode: String, seed_offset: int) -> Dictionary:
	var lab := await harness.open()
	for unit in lab.units:
		unit.setup_combat(lab.clock, lab.damage, hash(unit.entity_id) + seed_offset * SEED_STRIDE)
	lab.reseed(seed_offset * SEED_STRIDE + 1)
	for i in 60 * 30:
		if lab.units.all(func(unit: Soldier) -> bool: return lab.cover.is_in_cover(unit)):
			break
		await physics_frame
	var counters := {"hits_moving": 0, "hits_still": 0, "b_shots": 0, "a_shots": 0}
	lab.damage.damage_applied.connect(func(event: DamageEvent) -> void:
		var target := lab.registry.get_entity(event.target_id) as Soldier
		if target == null or target.faction_id != Lab.FACTION_ID:
			return
		counters["hits_moving" if target.locomotion.is_moving else "hits_still"] += 1)
	for unit in lab.units:
		var key := "a_shots" if unit.faction_id == Lab.FACTION_ID else "b_shots"
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: counters[key] += 1)
	var ids: Array[String] = []
	for unit in lab.player_units:
		ids.append(unit.entity_id)
	lab.bounds.sprint = mode == "saltos corriendo"
	var kind := Command.Kind.OCCUPY_COVER_LINE if mode == "todos al paso" else Command.Kind.ADVANCE_BY_BOUNDS
	var accepted := lab.dispatcher.submit(lab.dispatcher.create_command(kind, "measure", Lab.FACTION_ID, ids,
		LabBounds.OBJECTIVE))
	if accepted.accepted_actor_ids.size() != ids.size():
		print("[BOUNDS] %s: orden rechazada %s" % [mode, accepted.reason_by_actor])
	var start_tick := lab.clock.tick
	var pinned_ticks := 0
	var still := 0
	while lab.clock.tick - start_tick < MAX_SECONDS * SimulationClock.TICKS_PER_SECOND:
		await physics_frame
		for unit in lab.hostile_units:
			pinned_ticks += 1 if unit.is_capable() and unit.suppression.is_pinned() else 0
		if _alive(lab.player_units) == 0 or _alive(lab.hostile_units) == 0:
			break
		var busy := false
		for unit in lab.player_units:
			busy = busy or unit.is_capable() and (unit.locomotion.is_moving or lab.bounds.is_advancing(unit.entity_id))
		still = 0 if busy else still + 1
		if still >= SETTLE_TICKS:
			break
	var arrived := 0
	for unit in lab.player_units:
		var held := lab.cover.held_by(unit.entity_id)
		if unit.is_capable() and held != null and lab.cover.is_in_cover(unit) and LabBounds.row_of(held.position) == 3:
			arrived += 1
	var result := {"arrived": arrived, "a_deaths": lab.player_units.size() - _alive(lab.player_units),
		"b_deaths": lab.hostile_units.size() - _alive(lab.hostile_units),
		"seconds": (lab.clock.tick - start_tick) / float(SimulationClock.TICKS_PER_SECOND),
		"hits_moving": counters["hits_moving"], "hits_still": counters["hits_still"],
		"b_shots": counters["b_shots"], "a_shots": counters["a_shots"], "b_pinned_ticks": pinned_ticks}
	await harness.close_lab()
	return result


func _alive(units: Array[Soldier]) -> int:
	var alive := 0
	for unit in units:
		alive += 1 if unit.is_capable() else 0
	return alive
