extends SceneTree

## P-5 (JUG-058): sonda de la vigilancia de un hueco. Dos azules toman posiciones junto a la
## entrada delantera de LabHouse (como OP-01) y se mide, durante 40 s, cuántos se asoman a la vez
## por ese hueco y el mayor tiempo sin nadie asomado. Imprime también el hueco de cada punto de
## asomo de sus puestos.

const TICKS: int = SimulationClock.TICKS_PER_SECOND


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var lab := (load("res://content/maps/labs/lab_house.tscn") as PackedScene).instantiate() as LabHouse
	root.add_child(lab)
	await physics_frame
	lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	lab.clearing.enabled = false
	lab.autonomous_fire.enabled = false
	var pair: Array[Soldier] = [lab.player_units[0], lab.player_units[1]]
	var ids: Array[String] = [pair[0].entity_id, pair[1].entity_id]
	var move := lab.dispatcher.create_command(Command.Kind.MOVE, "player", Lab.FACTION_ID, ids, Vector3(-2.5, 0, 0.5))
	lab.dispatcher.submit(move)
	for i in 8 * TICKS:
		await physics_frame
	var occupy := lab.dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, "player", Lab.FACTION_ID, ids, Vector3(-2.5, 0, 1.5))
	lab.dispatcher.submit(occupy)
	for i in 8 * TICKS:
		await physics_frame
	for unit in pair:
		var held := lab.cover.held_by(unit.entity_id)
		if held == null:
			print(unit.entity_id, " sin puesto en ", unit.global_position)
			continue
		for point in held.peek_positions:
			print(unit.entity_id, " puesto ", held.position, " punto ", point, " hueco '", lab.peek.opening_of(point), "'")
	var both := 0
	var gap := 0
	var worst := 0
	var started := lab.peek.started_count
	var gaps: Array[String] = []
	for i in 40 * TICKS:
		await physics_frame
		var leaned := 0
		for unit in pair:
			leaned += 1 if unit.lean.is_leaned() else 0
		both += 1 if leaned == 2 else 0
		if leaned > 0 and gap > 0:
			gaps.append("%.1f" % (float(gap) / TICKS))
		gap = 0 if leaned > 0 else gap + 1
		worst = maxi(worst, gap)
	print("a la vez: %d cuadros; mayor hueco sin ojos: %.1f s; asomos: %d; esperas de turno: %d; por vigilancia: %d" % [
		both, float(worst) / TICKS, lab.peek.started_count - started, lab.peek.opening_turn_waits, lab.peek.watch_count])
	print("huecos sin ojos (s): ", gaps)
	quit()
