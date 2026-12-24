extends SceneTree

## Medida de M3-7 / M3-14 / M3-16 con varias semillas de dispersión. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/measure_cover_exchange.gd -- [--runs 12]
## Laboratorio de cobertura con B ya en su línea a 40 m, al descubierto: los dos bandos se
## ven y disparan desde el primer barrido. Esa línea es la simétrica de donde aparece A,
## así que con cobertura en «ambos» es un duelo de cobertura contra cobertura en igualdad
## de terreno; «ambos 3c3» además quita a A-SOL-04 antes de empezar, para igualar el número.
## Repite el combate en cada modo, con y sin supresión, cambiando la semilla de dispersión
## de cada soldado, e imprime victorias y bajas medias. Una sola semilla no dice nada: la
## suerte de los primeros disparos decide.

const DEFAULT_RUNS: int = 12
const MAX_SECONDS: float = 90.0
const SEED_STRIDE: int = 7919
## name: etiqueta; a/b: IA de cobertura y asomo de cada bando; equal: 3 contra 3.
const MODES: Array[Dictionary] = [
	{"name": "ninguno", "a": false, "b": false, "equal": false},
	{"name": "solo A", "a": true, "b": false, "equal": false},
	{"name": "ambos", "a": true, "b": true, "equal": false},
	{"name": "ambos 3c3", "a": true, "b": true, "equal": true},
]
const REMOVED_FOR_EQUAL: String = "A-SOL-04"


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--runs")
	var runs := int(args[index + 1]) if index >= 0 and index + 1 < args.size() else DEFAULT_RUNS
	var harness := LabHarness.new(self, preload("res://tests/fixtures/labs/lab_cover.tscn"))
	for suppression_on in [false, true]:
		for mode in MODES:
			var a_wins := 0
			var b_wins := 0
			var a_deaths := 0
			var b_deaths := 0
			var seconds := 0.0
			var peeks := 0
			for k in runs:
				var result := await _battle(harness, mode, suppression_on, k)
				a_wins += 1 if result["a_wins"] else 0
				b_wins += 1 if result["b_wins"] else 0
				a_deaths += result["a_deaths"]
				b_deaths += result["b_deaths"]
				seconds += result["seconds"]
				peeks += result["peeks"]
			print("[EXCHANGE] supresión %s · cobertura %s: A gana %d/%d, B %d · bajas medias A %.2f, B %.2f · %.1f s · %d asomos" % [
				"sí" if suppression_on else "no", mode["name"], a_wins, runs, b_wins,
				float(a_deaths) / runs, float(b_deaths) / runs, seconds / runs, peeks])
	await harness.dispose()
	quit(0)


func _battle(harness: LabHarness, mode: Dictionary, suppression_on: bool, seed_offset: int) -> Dictionary:
	var lab := await harness.open()
	var a_cover: bool = mode["a"]
	var b_cover: bool = mode["b"]
	lab.autonomous_cover.enabled = a_cover or b_cover
	lab.peek.enabled = a_cover or b_cover
	if not b_cover:
		lab.autonomous_cover.disabled_factions.append(LabCover.HOSTILE_FACTION_ID)
	lab.suppression.enabled = suppression_on
	if mode["equal"]:
		var removed := lab.registry.get_entity(REMOVED_FOR_EQUAL) as Soldier
		lab.damage.apply(lab.damage.new_event("measure", removed.entity_id, removed.get_center(), "measure",
			removed.health.max_health, lab.clock.tick))
	var hostile_ids: Array[String] = []
	for i in lab.hostile_units.size():
		lab.hostile_units[i].global_position = LabCover.HOSTILE_LINE[i]
		hostile_ids.append(lab.hostile_units[i].entity_id)
	# El STOP sustituye el avance del laboratorio y deja el ancla de B en la línea: sus
	# coberturas quedan a menos de 12 m.
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.STOP, LabCover.LAB_ISSUER_ID,
		LabCover.HOSTILE_FACTION_ID, hostile_ids))
	for unit in lab.units:
		unit.setup_combat(lab.clock, lab.damage, hash(unit.entity_id) + seed_offset * SEED_STRIDE)
	# El orden de los barridos también se sortea: con uno fijo, un bando reacciona antes (D065).
	lab.reseed(seed_offset * SEED_STRIDE + 1)
	var a_start := _alive(lab, "A")
	var b_start := _alive(lab, "B")
	var frames := 0
	while frames < MAX_SECONDS * SimulationClock.TICKS_PER_SECOND and _alive(lab, "A") > 0 and _alive(lab, "B") > 0:
		await physics_frame
		frames += 1
	var result := {"seconds": frames / float(SimulationClock.TICKS_PER_SECOND),
		"a_wins": _alive(lab, "B") == 0, "b_wins": _alive(lab, "A") == 0,
		"a_deaths": a_start - _alive(lab, "A"), "b_deaths": b_start - _alive(lab, "B"),
		"peeks": lab.peek.started_count}
	await harness.close_lab()
	return result


func _alive(lab: Lab, faction_id: String) -> int:
	var alive := 0
	for unit in lab.units:
		if unit.faction_id == faction_id and unit.is_capable():
			alive += 1
	return alive
