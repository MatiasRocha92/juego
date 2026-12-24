extends TestSuite

## JUG-077 (F6-7): defensores de interiores en casas generadas (LabProcedural), con la orden
## «Defender la casa» (OCCUPY_COVER_LINE con DEFEND_PARAMETER, `LabProcedural.add_defenders`).
## - HD-01 (POST_SEEDS): cuatro rojos entran y la defienden: todos con puesto, como mucho dos por
##   habitación, en al menos dos habitaciones, ninguno en la escalera, y cada puesto vigila (desde él
##   o asomándose) alguna entrada de su habitación.
## - HD-02: sin enemigos, durante HOLD_SECONDS ninguno sale de la habitación de su puesto y al
##   final (vueltos de los asomos de vigilancia por su hueco, D242) siguen en su puesto.
## - HD-05 (POST_SEEDS, JUG-078, D265): lo que vigila cada uno (su `watch_point`): ninguna puerta
##   interior; una escalera solo si nadie defiende las plantas de debajo; con defensores para todas,
##   todas las puertas a la calle vigiladas; y si sobran defensores tras las puertas y hay ventanas a
##   la calle, alguno vigila una ventana. JUG-093: una puerta a la calle cuenta vigilada también si
##   se cubre su llegada desde una ventana ("approach:<id>").
## - HD-06 (POST_SEEDS, JUG-093, D281): nadie en el embudo fatal de una puerta a la calle (de frente
##   al hueco, hacia dentro) y, si la casa tiene ventanas a la calle, al menos la mitad vigila hacia
##   fuera (una ventana o la llegada a una puerta).
## - HD-03 (ATTACK_SEEDS): cuatro azules invulnerables, «Entrada táctica» contra dos defensores: los
##   defensores disparan (JUG-093: o tiran una ráfaga a través de la pared a lo que oyen), acaban abatidos y la orden termina con todas las habitaciones despejadas.
## - HD-04 (MEASURE_SEEDS, medición): azules vulnerables, «Entrada agresiva» contra dos defensores:
##   la orden termina (todos fuera de la orden o abatidos) y ningún azul recibe un tiro de un azul.
##   Se registran tiempo, bajas y habitaciones.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const POST_SEEDS: Array[int] = [1, 23, 2026, 42, 7]
const ATTACK_SEEDS: Array[int] = [1, 2026]
const MEASURE_SEEDS: Array[int] = [23, 42]
const DEFENDERS: int = 4
const ATTACK_DEFENDERS: int = 2
const SETTLE_SECONDS: int = 40
const HOLD_SECONDS: int = 20
const HOLD_TOLERANCE: float = 0.5
## HD-02: al acabar, se espera como mucho esto (s) a que vuelvan de un asomo de vigilancia.
const PEEK_WAIT_SECONDS: int = 6
const ATTACK_MAX_SECONDS: float = 400.0

var _h: LabHarness
var _lab: LabProcedural
var _cleared: Array[String] = []
var _defend_result: CommandResult


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	for house_seed in POST_SEEDS:
		await _open(house_seed)
		await _check_posts()
		await _h.close_lab()
	for house_seed in ATTACK_SEEDS:
		await _open(house_seed)
		await _check_attack(Command.CLEAR_TACTICAL, true, "HD-03")
		await _h.close_lab()
	for house_seed in MEASURE_SEEDS:
		await _open(house_seed)
		await _check_attack(Command.CLEAR_AGGRESSIVE, false, "HD-04")
		await _h.close_lab()
	await _h.dispose()
	LabProcedural.house_seed = -1


func _open(house_seed: int) -> void:
	LabProcedural.house_seed = house_seed
	_lab = await _h.open() as LabProcedural
	_h.overview_camera()
	_cleared.clear()
	_lab.clearing.room_cleared.connect(func(_command_id: String, _building: Building, room_id: String) -> void:
		_cleared.append(room_id))


## Los defensores, hasta que todos están quietos en su puesto (como mucho SETTLE_SECONDS).
func _defend(count: int) -> Array[Soldier]:
	var added: Array[Soldier] = []
	var report := _lab.add_defenders(count)
	added.assign(report["added"])
	_defend_result = report["result"]
	var frames := 0
	while frames < SETTLE_SECONDS * TICKS:
		await tree.physics_frame
		frames += 1
		var still := frames > 2 * TICKS
		for unit in added:
			still = still and not unit.locomotion.is_moving and not unit.locomotion.is_braking() \
				and _lab.cover.held_by(unit.entity_id) != null and not _lab.dispatcher.has_player_order(unit.entity_id)
		if still:
			break
	return added


func _check_posts() -> void:
	# Sin enemigos a la vista: los dos azules del laboratorio, bajo tierra y quietos.
	for unit in _lab.player_units:
		unit.global_position = Vector3(0, -30, 0)
		unit.process_mode = Node.PROCESS_MODE_DISABLED
	var building := _lab.building
	var reds := await _defend(DEFENDERS)
	var space := building.get_world_3d().direct_space_state
	var evaluator := CoverEvaluator.new(space, _lab.navigation_region.get_navigation_map(), Lab.COVER_WEIGHTS)
	var per_room: Dictionary = {}
	var problems: Array[String] = []
	var posts: Array[String] = []
	for unit in reds:
		var held := _lab.cover.held_by(unit.entity_id)
		if held == null:
			var goal: Variant = _defend_result.destination_by_actor.get(unit.entity_id) if _defend_result != null else null
			problems.append("%s sin puesto en %s (%s), en %s, iba a %s" % [unit.entity_id, building.room_at(unit.global_position),
				_defend_result.reason_by_actor.get(unit.entity_id, "aceptado") if _defend_result != null else "sin orden",
				building.to_local(unit.global_position).snappedf(0.01), building.to_local(goal).snappedf(0.01) if goal is Vector3 else "-"])
			continue
		var room_id := building.room_at(held.position)
		per_room[room_id] = int(per_room.get(room_id, 0)) + 1
		posts.append("%s:%s" % [unit.entity_id, room_id])
		if RoomClearing._on_stairs(building, held.position):
			problems.append("%s en la escalera" % unit.entity_id)
		var openings := SquadController._entry_threats(building, room_id) if building.room(room_id) != null else {}
		var watches := false
		for key: String in openings:
			watches = watches or SquadController._watches(evaluator, held, openings[key])
		if not watches:
			problems.append("%s no vigila ninguna entrada de %s" % [unit.entity_id, room_id])
	for room_id: String in per_room:
		if int(per_room[room_id]) > DefensePlanner.MAX_PER_ROOM:
			problems.append("%d en %s" % [per_room[room_id], room_id])
	if per_room.size() < 2:
		problems.append("solo %d habitación(es)" % per_room.size())
	check(reds.size() == DEFENDERS and problems.is_empty(),
		"HD-01: %s: %d defensores en %s; %s" % [_lab.layout.describe(), reds.size(), posts, problems if not problems.is_empty() else "bien"])
	_check_watches(reds)
	var start: Array[Vector3] = []
	for unit in reds:
		start.append(unit.global_position)
	# Cada uno, en la habitación de su puesto todo el rato (los asomos de vigilancia por su hueco
	# no cruzan la puerta); al final, una vez vueltos de los asomos, en su puesto.
	var rooms: Array[String] = []
	for unit in reds:
		var post := _lab.cover.held_by(unit.entity_id)
		rooms.append(building.room_at(post.position) if post != null else "")
	var left: Array[String] = []
	for frame in HOLD_SECONDS * TICKS:
		await tree.physics_frame
		for i in reds.size():
			var room_id := building.room_at(reds[i].global_position)
			if room_id != rooms[i] and not left.has(reds[i].entity_id):
				left.append(reds[i].entity_id)
				print("  [HD] %s sale de %s a %s (orden %s)" % [reds[i].entity_id, rooms[i], room_id, _lab.dispatcher.order_issuer(reds[i].entity_id)])
	# Cada uno se mide la primera vez que no está asomado ni en marcha (los asomos de vigilancia por
	# el hueco se repiten cada pocos segundos).
	var measured: Dictionary = {}
	var waited := 0
	while waited <= PEEK_WAIT_SECONDS * TICKS and measured.size() < reds.size():
		for unit in reds:
			if not measured.has(unit) and (not _lab.peek.is_peeking(unit.entity_id) and not unit.locomotion.is_moving or waited == PEEK_WAIT_SECONDS * TICKS):
				measured[unit] = unit.global_position
		await tree.physics_frame
		waited += 1
	var worst := 0.0
	for i in reds.size():
		var held := _lab.cover.held_by(reds[i].entity_id)
		var at: Vector3 = measured.get(reds[i], reds[i].global_position)
		var moved := GroundMath.reach_distance(held.position if held != null else start[i], at)
		worst = maxf(worst, moved)
		if moved > HOLD_TOLERANCE:
			print("  [HD] %s a %.2f m de su puesto: en %s (%s), moviéndose %s, asomado %s, orden %s, recuerda %d, se apartó %d veces, posturas %d, postura %d" % [
				reds[i].entity_id, moved, building.to_local(at).snappedf(0.01),
				building.room_at(at), reds[i].locomotion.is_moving, _lab.peek.is_peeking(reds[i].entity_id),
				_lab.dispatcher.order_issuer(reds[i].entity_id), reds[i].memory.records().size(), reds[i].locomotion.gave_way,
				reds[i].posture.change_count, reds[i].posture.stance])
	check(not reds.is_empty() and worst <= HOLD_TOLERANCE and left.is_empty(),
		"HD-02: %s: sin enemigos, a los %d s (y de vuelta de los asomos) a %.2f m como mucho de su puesto (máx. %.1f); salen de su habitación %s" % [
			_lab.layout.describe(), HOLD_SECONDS, worst, HOLD_TOLERANCE, left])



## HD-05: la clave de la entrada que vigila cada uno (la de `_entry_threats` de la habitación de su
## puesto cuyo primer punto es su `watch_point`).
func _check_watches(reds: Array[Soldier]) -> void:
	var building := _lab.building
	var problems: Array[String] = []
	var watched: Array[String] = []
	var levels: Dictionary = {}
	for unit in reds:
		var held := _lab.cover.held_by(unit.entity_id)
		if held != null:
			levels[building.room(building.room_at(held.position)).level] = true
	for unit in reds:
		var held := _lab.cover.held_by(unit.entity_id)
		if held == null:
			continue
		var openings := SquadController._entry_threats(building, building.room_at(held.position))
		var key := ""
		for candidate: String in openings:
			if unit.watch_point.is_finite() and ((openings[candidate] as Array)[0] as ThreatRecord).last_position.distance_to(unit.watch_point) < 0.05:
				key = candidate
		watched.append("%s:%s" % [unit.entity_id, key])
		if key.begins_with("portal:") and not building.portal(key.substr(7)).sides.has(Building.OUTSIDE):
			problems.append("%s vigila una puerta interior (%s)" % [unit.entity_id, key])
		if key.begins_with("stairs:"):
			var portal := building.portal(key.substr(7))
			var below := mini(building.room(portal.sides[0]).level, building.room(portal.sides[1]).level)
			if DefensePlanner.defended_below(levels, below + 1):
				problems.append("%s vigila la escalera con defensores abajo" % unit.entity_id)
		if key.is_empty():
			problems.append("%s sin entrada que vigilar" % unit.entity_id)
	var doors: Array[String] = []
	for watch in DefensePlanner.watches_of(building):
		if watch.keys[0].begins_with("portal:") and not doors.has(watch.keys[0]):
			doors.append(watch.keys[0])
	var windows := false
	for watch in DefensePlanner.watches_of(building):
		windows = windows or watch.keys[0].begins_with("window:")
	var keys := " ".join(watched)
	if doors.size() <= reds.size():
		for door in doors:
			if not keys.contains(":" + door) and not keys.contains(":approach:" + door.substr(7)):
				problems.append("%s sin vigilar" % door)
	if windows and reds.size() > doors.size() and not keys.contains(":window:"):
		problems.append("ninguno vigila una ventana")
	check(problems.is_empty(), "HD-05: %s: vigilan %s (puertas a la calle %s); %s" % [_lab.layout.describe(), watched, doors,
		problems if not problems.is_empty() else "bien"])
	# HD-06: ni en el embudo de una puerta a la calle, y la mitad hacia fuera.
	var in_funnel: Array[String] = []
	var outward := 0
	var posted := 0
	for unit in reds:
		var held := _lab.cover.held_by(unit.entity_id)
		if held == null:
			continue
		posted += 1
		var room_id := building.room_at(held.position)
		if not SquadController._defensible(building, room_id, held.position, 0.0, 0.0):
			in_funnel.append(unit.entity_id)
	for entry in watched:
		outward += 1 if entry.contains(":window:") or entry.contains(":approach:") else 0
	check(in_funnel.is_empty() and (not windows or outward * 2 >= posted),
		"HD-06: %s: en el embudo de una puerta a la calle %s; vigilan hacia fuera %d de %d" % [_lab.layout.describe(), in_funnel, outward, posted])


func _blues(invulnerable: bool) -> Array[Soldier]:
	var units: Array[Soldier] = [_lab.player_units[0], _lab.player_units[1]]
	for lateral: float in [-0.9, 0.9]:
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, _lab.outside_front(LabProcedural.SPAWN_DISTANCE + 1.6, lateral),
			_lab.building.global_basis * Vector3.BACK))
	await _h.wait_physics(10)
	for unit in units:
		unit.health.invulnerable = invulnerable
	return units


## La habitación (no pasillo, si hay otra) de la planta más alta más lejana de la puerta de entrada.
func _target_room() -> String:
	var building := _lab.building
	var best := ""
	var best_distance := -1.0
	for room_id in building.room_ids():
		var room := building.room(room_id)
		if room.level != building.top_level():
			continue
		var distance := GroundMath.flat_distance(room.bounds.get_center(), _lab.layout.front_door)
		distance += 0.0 if room_id.ends_with("_hall") else 1000.0
		if distance > best_distance:
			best_distance = distance
			best = room_id
	return best


func _check_attack(mode: String, invulnerable: bool, label: String) -> void:
	var building := _lab.building
	# Los dos azules del laboratorio, apartados mientras los rojos toman sus puestos (están delante
	# de la puerta por la que entran los rojos): el asalto empieza con la casa ya defendida.
	var parked: Array[Vector3] = []
	for unit in _lab.player_units:
		parked.append(unit.global_position)
		unit.global_position = Vector3(0, -30, 0)
		unit.process_mode = Node.PROCESS_MODE_DISABLED
	var reds := await _defend(ATTACK_DEFENDERS)
	for i in _lab.player_units.size():
		_lab.player_units[i].global_position = parked[i]
		_lab.player_units[i].process_mode = Node.PROCESS_MODE_INHERIT
	var red_rooms: Array[String] = []
	for unit in reds:
		red_rooms.append(building.room_at(unit.global_position))
	var blues := await _blues(invulnerable)
	var red_shots := [0]
	# JUG-093 (D281): una ráfaga a través de la pared hacia lo que oye (BlindFire) también es reaccionar:
	# desde la ventana, un defensor puede recibir al enemigo por la otra puerta de su habitación.
	var blind_before := _lab.blind_fire.fired_count
	for unit in reds:
		unit.fire_control.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: red_shots[0] += 1)
	var friendly := [0]
	for unit in blues:
		var hurt := unit
		unit.health.hit_taken.connect(func(event: DamageEvent) -> void:
			var source := _lab.registry.get_entity(event.source_id) as Soldier
			if source != null and source.faction_id == hurt.faction_id:
				friendly[0] += 1
				print("  [HD] %s alcanzado por %s (%s) en %s (%s), impacto %s, moviéndose %s; %s" % [hurt.entity_id, event.source_id,
					event.damage_type, building.to_local(hurt.global_position).snappedf(0.01), building.room_at(hurt.global_position),
					building.to_local(event.impact_position).snappedf(0.01), hurt.locomotion.is_moving, _lab.clearing.describe(hurt.entity_id)]))
	_lab.explosions.exploded.connect(func(report: ExplosionService.ExplosionReport) -> void:
		var teams: Array[String] = []
		for clearing: RoomClearing.Clearing in _lab.clearing._clearings.values():
			if not clearing.thrower_id.is_empty():
				var thrower := _lab.registry.get_entity(clearing.thrower_id) as Soldier
				var origins: Array[Vector3] = []
				for origin in clearing.blast_origins:
					origins.append(building.to_local(origin).snappedf(0.01))
				teams.append("%s: lanza %s desde %s a %s, está en %s, refugio %s, origenes %s, fase %d/%d" % [clearing.key, clearing.thrower_id,
					building.to_local(clearing.throw_spot).snappedf(0.01), building.to_local(clearing.throw_target).snappedf(0.01),
					building.to_local(thrower.global_position).snappedf(0.01) if thrower != null else "-",
					building.to_local(clearing.stack.get(clearing.thrower_id, Vector3.ZERO)).snappedf(0.01), origins,
					clearing.phase, clearing.grenade_stage])
		print("  [HD] explota en %s (%s), alcanza a %s; %s" % [building.to_local(report.origin).snappedf(0.01),
			building.room_at(report.origin), report.fragment_hits, teams]))
	var room := building.room(_target_room())
	var target_local := room.bounds.get_center() - Vector3(0, room.bounds.size.y * 0.5 - 0.2, 0)
	var command := _h.command(Command.Kind.MOVE, _h.ids_of(blues), CommandInput.entry_target(building, building.to_global(target_local)))
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: mode}
	_lab.dispatcher.submit(command)
	var frames := 0
	var done := false
	while frames < roundi(ATTACK_MAX_SECONDS * TICKS):
		await tree.physics_frame
		frames += 1
		if frames % TICKS == 0:
			for unit in reds:
				if not unit.is_capable():
					continue
				var seen: Array[String] = []
				for record in unit.memory.visible_records():
					var target := _lab.registry.get_entity(record.entity_id) as Soldier
					seen.append("%s%s" % [record.entity_id, "" if target == null else " (" + unit.fire_control.attack_blocker(target) + ")"])
				var look := unit.get_look_direction()
				var watch := GroundMath.flat(unit.watch_point - unit.global_position) if unit.watch_point.is_finite() else Vector3.ZERO
				var closest := INF
				for blue in blues:
					closest = minf(closest, GroundMath.reach_distance(blue.global_position, unit.global_position))
				if closest < 8.0 or not seen.is_empty():
					print("  [HD] %d s %s en %s: ve %s, recuerda %d, azul más cerca %.1f m, mira a %.0f° de su entrada, ocupado %s, orden %s, postura %d" % [
						frames / TICKS, unit.entity_id, building.room_at(unit.global_position), seen, unit.memory.strongest(4).size(), closest,
						rad_to_deg(GroundMath.flat(look).angle_to(watch)) if watch.length() > 0.1 else -1.0, unit.fire_control.is_busy(), unit.has_active_order(), unit.posture.stance])
		var busy := false
		for unit in blues:
			busy = busy or (unit.is_capable() and _lab.dispatcher.has_player_order(unit.entity_id))
		if not busy:
			done = true
			break
	var reds_down := 0
	for unit in reds:
		reds_down += 0 if unit.is_capable() else 1
	var blues_down := 0
	for unit in blues:
		blues_down += 0 if unit.is_capable() else 1
	var missing: Array[String] = []
	for room_id in building.room_ids():
		if not _cleared.has(room_id):
			missing.append(room_id)
	var text := "%s: %s, %s contra %d defensores en %s: %.1f s, defensores abatidos %d, azules abatidos %d, %d tiros de los defensores, %d de %d habitaciones (faltan %s), tiros de azul a azul %d" % [
		label, _lab.layout.describe(), "táctica" if mode == Command.CLEAR_TACTICAL else "agresiva", reds.size(), red_rooms,
		float(frames) / TICKS, reds_down, blues_down, red_shots[0], building.room_ids().size() - missing.size(),
		building.room_ids().size(), missing, friendly[0]]
	if invulnerable:
		check(done and reds.size() == ATTACK_DEFENDERS and reds_down == reds.size() and (red_shots[0] > 0 or _lab.blind_fire.fired_count > blind_before)
			and missing.is_empty(), text + " (ráfagas a través de la pared %d)" % (_lab.blind_fire.fired_count - blind_before))
	else:
		check(done and reds.size() == ATTACK_DEFENDERS and friendly[0] == 0, text)
