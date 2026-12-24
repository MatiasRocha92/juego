extends TestSuite

## JUG-074 (D262): el despeje de toda la casa (D259) en casas generadas (LabProcedural), no solo en
## la casa fija de dos plantas. Cuatro azules fuera, una sola «Entrada táctica» hacia la
## habitación de la planta más alta más lejana de la entrada.
## - PRC-01 (por semilla de TACTICAL_SEEDS): despejan todas las habitaciones de todas las plantas,
##   sin agotar filas y sin quedarse atascados, y (JUG-078, D265) después la defienden solos: a los
##   DEFEND_SECONDS como mucho, todos dentro con puesto de defensa (antes: todos juntos en la planta
##   del destino; ahora la orden final del menú de la casa es defenderla).
##   Filas agotadas: como mucho una más que tramos de escalera (medido en JUG-074: la de la puerta
##   de entrada se agota a menudo con cuatro, y a veces la de una escalera).
## - PRC-02 (AGGRESSIVE_SEEDS): igual con la entrada agresiva; ninguna granada alcanza a un azul.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
## Variadas: 2 plantas girada 90°, 3 plantas girada 180°, 3 plantas sin girar con pasillo ancho,
## 1 planta, 2 plantas con 6 habitaciones abajo.
const TACTICAL_SEEDS: Array[int] = [1, 23, 2026, 42, 31337]
const AGGRESSIVE_SEEDS: Array[int] = [7, 2026]
const MAX_SECONDS: float = 400.0
## Tiempo por habitación permitido (s), con un mínimo; la casa fija tarda ~6 s por habitación.
const SECONDS_PER_ROOM: float = 14.0
const MIN_ALLOWED_SECONDS: float = 60.0
const STALL_SPEED: float = 0.15
## Atascados (andando sin avanzar): 1,5 s por habitación, con un mínimo (la casa fija de dos
## plantas admite 20 s en 9 habitaciones, SC-03).
const STALLED_SECONDS_PER_ROOM: float = 1.5
const MIN_STALLED_SECONDS: float = 12.0
## JUG-078: tras despejar, lo que pueden tardar en estar todos en su puesto de defensa (s).
const DEFEND_SECONDS: int = 40

var _h: LabHarness
var _lab: LabProcedural
var _cleared: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	for house_seed in TACTICAL_SEEDS:
		await _open(house_seed)
		await _check(Command.CLEAR_TACTICAL, "PRC-01")
		await _h.close_lab()
	for house_seed in AGGRESSIVE_SEEDS:
		await _open(house_seed)
		await _check(Command.CLEAR_AGGRESSIVE, "PRC-02")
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


func _blues() -> Array[Soldier]:
	var units: Array[Soldier] = [_lab.player_units[0], _lab.player_units[1]]
	for lateral: float in [-0.9, 0.9]:
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, _lab.outside_front(LabProcedural.SPAWN_DISTANCE + 1.6, lateral),
			_lab.building.global_basis * Vector3.BACK))
	await _h.wait_physics(10)
	for unit in units:
		unit.health.invulnerable = true
	return units


## La habitación (no pasillo, si hay otra) de la planta más alta más lejana de la puerta de entrada.
func _target_room() -> String:
	var building := _lab.building
	var top := building.top_level()
	var best := ""
	var best_distance := -1.0
	for room_id in building.room_ids():
		var room := building.room(room_id)
		if room.level != top:
			continue
		var distance := GroundMath.flat_distance(room.bounds.get_center(), _lab.layout.front_door)
		distance += 0.0 if room_id.ends_with("_hall") else 1000.0
		if distance > best_distance:
			best_distance = distance
			best = room_id
	return best


func _check(mode: String, label: String) -> void:
	var units := await _blues()
	var hits := [0]
	var grenades := 0
	if mode == Command.CLEAR_AGGRESSIVE:
		for unit in units:
			unit.health.invulnerable = false
			grenades += unit.grenades
			var hurt := unit
			unit.health.hit_taken.connect(func(event: DamageEvent) -> void:
				hits[0] += 1
				print("  [PC] %s alcanzado por %s (%s, %.1f) en %s (%s), impacto %s, moviéndose %s hacia %s; %s" % [hurt.entity_id,
					event.source_id, event.damage_type, event.amount, _lab.building.to_local(hurt.global_position).snappedf(0.01),
					_lab.building.room_at(hurt.global_position), _lab.building.to_local(event.impact_position).snappedf(0.01),
					hurt.locomotion.is_moving, _lab.building.to_local(hurt.locomotion.target).snappedf(0.01),
					_lab.clearing.describe(hurt.entity_id)]))
	for unit in units:
		var watched := unit
		unit.locomotion.move_finished.connect(func(outcome: OrderOutcome.Kind) -> void:
			if outcome == OrderOutcome.Kind.BLOCKED:
				print("  [PC] %s bloqueado en %s: postura %d->%d '%s', espera turno %s, hacia %s" % [watched.entity_id,
					_lab.building.to_local(watched.global_position), watched.posture.stance, watched.posture.target_stance,
					watched.posture.blocked_reason, watched.locomotion.wait_turn, _lab.building.to_local(watched.locomotion.target)])
				for other in units:
					if other != watched:
						print("       %s en %s, moviéndose %s, %s" % [other.entity_id, _lab.building.to_local(other.global_position).snappedf(0.01),
							other.locomotion.is_moving, _lab.clearing.describe(other.entity_id)]))
	if mode == Command.CLEAR_AGGRESSIVE:
		_lab.explosions.exploded.connect(func(report: ExplosionService.ExplosionReport) -> void:
			var aimed: Array[Vector3] = []
			for clearing: RoomClearing.Clearing in _lab.clearing._clearings.values():
				if clearing.grenade_stage == RoomClearing.GrenadeStage.WAIT:
					aimed.append(_lab.building.to_local(clearing.throw_target).snappedf(0.01))
			print("  [PC] explota en %s (%s), apuntada a %s, alcanza a %s" % [_lab.building.to_local(report.origin).snappedf(0.01),
				_lab.building.room_at(report.origin), aimed, report.fragment_hits]))
	var building := _lab.building
	var target_room := _target_room()
	var room := building.room(target_room)
	var target_local := room.bounds.get_center() - Vector3(0, room.bounds.size.y * 0.5 - 0.2, 0)
	var target := CommandInput.entry_target(building, building.to_global(target_local))
	var command := _h.command(Command.Kind.MOVE, _h.ids_of(units), target)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: mode}
	var timeouts := _lab.clearing.stack_timeouts
	var result := _lab.dispatcher.submit(command)
	var frames := 0
	var stalled := 0
	var stall_by: Dictionary = {}
	var turn_waits := 0
	var done := false
	var previous := {}
	var streaks := {}
	while frames < roundi(MAX_SECONDS * TICKS):
		await tree.physics_frame
		frames += 1
		var busy := false
		for unit in units:
			busy = busy or _lab.dispatcher.has_player_order(unit.entity_id)
			var last: Vector3 = previous.get(unit.entity_id, unit.global_position)
			var speed := unit.global_position.distance_to(last) * TICKS
			previous[unit.entity_id] = unit.global_position
			# JUG-079: esperar turno para salir (D142) tampoco es atascarse; antes solo se descontaba
			# `held`, y en la fase final (ir a los puestos de defensa) casi todo era esperar turno.
			if unit.locomotion.wait_turn and _lab.clearing.is_clearing(unit.entity_id):
				turn_waits += 1
			if unit.locomotion.is_moving and not unit.locomotion.is_holding() and speed < STALL_SPEED \
					and _lab.clearing.is_clearing(unit.entity_id):
				stalled += 1
				# Desglose para el registro: qué hacía (vacío: yendo a defender) y si estaba en la escalera.
				var doing := _lab.clearing.describe(unit.entity_id)
				doing = doing.substr(doing.find(": ") + 2) if doing.find(": ") >= 0 else "yendo a defender"
				var where := "escalera" if RoomClearing._on_stairs(building, unit.global_position) else "planta"
				stall_by["%s, %s" % [where, doing]] = int(stall_by.get("%s, %s" % [where, doing], 0)) + 1
			# Para el registro: dónde y hacia dónde se queda parado sin llegar (cada 5 s seguidos).
			var parked := speed < STALL_SPEED and _lab.clearing.is_clearing(unit.entity_id) and unit.is_capable() \
				and GroundMath.reach_distance(unit.global_position, unit.locomotion.target) > 0.6 and not unit.locomotion.held
			streaks[unit.entity_id] = int(streaks.get(unit.entity_id, 0)) + 1 if parked else 0
			if parked and int(streaks[unit.entity_id]) >= 3 * TICKS and int(streaks[unit.entity_id]) <= 9 * TICKS and int(streaks[unit.entity_id]) % TICKS == 0:
				print("  [PC] %s parado %d s en %s (%s), hacia %s (moviéndose %s); %s" % [unit.entity_id, int(streaks[unit.entity_id]) / TICKS,
					_lab.building.to_local(unit.global_position), _lab.building.room_at(unit.global_position),
					_lab.building.to_local(unit.locomotion.target), unit.locomotion.is_moving, _lab.clearing.describe(unit.entity_id)])
				print("       orden %s, vel %.2f, ritmo %.2f/%.2f/%.2f, aturdido %.2f, postura %d->%d '%s', espera %s/%s/%s, en pie %s" % [
					_lab.dispatcher.has_player_order(unit.entity_id), unit.velocity.length(), unit.locomotion.pace_limit,
					unit.locomotion.interval_pace, unit.locomotion._speed, unit.locomotion.concussion_factor, unit.posture.stance,
					unit.posture.target_stance, unit.posture.blocked_reason, unit.door_hold, unit.blast_hold, unit.concussion.holds(),
					unit.is_capable()])
				var agent := unit.locomotion.agent
				print("       ruta terminada %s, puntos %d, siguiente %s, agente vel %s, cerca: %s" % [agent.is_navigation_finished(),
					agent.get_current_navigation_path().size(), _lab.building.to_local(agent.get_next_path_position()), agent.velocity, _overlaps(unit)])
				var waypoints: Array[Vector3] = []
				for point in unit.locomotion._waypoints:
					waypoints.append(_lab.building.to_local(point))
				print("       destino del agente %s, puntos de paso %s, llegada %.2f" % [_lab.building.to_local(agent.target_position), waypoints,
					unit.locomotion._arrive_distance])
		if not busy:
			done = true
			break
	var seconds := float(frames) / TICKS
	var rooms := building.room_ids().size()
	var breakdown: Array[String] = []
	for key: String in stall_by:
		if int(stall_by[key]) >= TICKS / 2:
			breakdown.append("%s %.1f s" % [key, float(stall_by[key]) / TICKS])
	print("  [PC] atascados por actividad: %s; esperando turno para salir %.1f s" % [breakdown, float(turn_waits) / TICKS])
	var allowed := maxf(MIN_ALLOWED_SECONDS, rooms * SECONDS_PER_ROOM)
	var stall_allowed := maxf(MIN_STALLED_SECONDS, rooms * STALLED_SECONDS_PER_ROOM)
	# JUG-078 (D265): después, a defender la casa: cada uno quieto en su puesto, dentro.
	var inside := 0
	var waited := 0
	while waited < DEFEND_SECONDS * TICKS:
		inside = 0
		for unit in units:
			var held := _lab.cover.held_by(unit.entity_id)
			inside += 1 if held != null and building.room_at(held.position) != Building.OUTSIDE and not unit.locomotion.is_moving \
				and GroundMath.reach_distance(unit.global_position, held.position) <= 0.6 else 0
		if inside == units.size():
			break
		await tree.physics_frame
		waited += 1
	var posts: Array[String] = []
	for unit in units:
		var held := _lab.cover.held_by(unit.entity_id)
		if held != null and GroundMath.reach_distance(unit.global_position, held.position) > 0.6 or unit.locomotion.is_moving:
			print("  [PC] %s sin llegar a su puesto: en %s, puesto %s, moviéndose %s hacia %s, asomado %s, orden %s, vigila %s" % [
				unit.entity_id, building.to_local(unit.global_position).snappedf(0.01),
				building.to_local(held.position).snappedf(0.01) if held != null else "-", unit.locomotion.is_moving,
				building.to_local(unit.locomotion.target).snappedf(0.01), _lab.peek.is_peeking(unit.entity_id),
				_lab.dispatcher.order_issuer(unit.entity_id), building.to_local(unit.watch_point).snappedf(0.01) if unit.watch_point.is_finite() else "-"])
		posts.append("%s:%s" % [unit.entity_id, building.room_at(held.position) if held != null else "sin puesto"])
	var missing: Array[String] = []
	for room_id in building.room_ids():
		if not _cleared.has(room_id):
			missing.append(room_id)
	var thrown := grenades
	for unit in units:
		thrown -= unit.grenades
	var ok: bool = result.accepted_actor_ids.size() == units.size() and done and missing.is_empty() and inside == units.size() \
		and seconds <= allowed and float(stalled) / TICKS <= stall_allowed and hits[0] == 0
	# Filas agotadas: solo en la táctica (la agresiva, como SC-06, no lo mide: espera granadas).
	if mode == Command.CLEAR_AGGRESSIVE:
		ok = ok and thrown > 0
	else:
		ok = ok and _lab.clearing.stack_timeouts - timeouts <= 1 + _lab.layout.stairs.size()
	check(ok, "%s: %s, %s hacia %s: %d de %d habitaciones en %.1f s (máx. %.0f; faltan %s), %d de %d defendiendo la casa a los %.1f s %s, atascados %.1f s (máx. %.1f), filas agotadas %d%s" % [
		label, _lab.layout.describe(), "agresiva" if mode == Command.CLEAR_AGGRESSIVE else "táctica", target_room,
		rooms - missing.size(), rooms, seconds, allowed, missing, inside, units.size(), float(waited) / TICKS, posts, float(stalled) / TICKS,
		stall_allowed, _lab.clearing.stack_timeouts - timeouts,
		", %d granadas, %d impactos en azules" % [thrown, hits[0]] if mode == Command.CLEAR_AGGRESSIVE else ""])


## Para el registro: lo que toca el cuerpo de `unit` (cápsula algo mayor).
func _overlaps(unit: Soldier) -> Array[String]:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.7
	query.shape = capsule
	query.transform = Transform3D(Basis(), unit.global_position + Vector3(0, 0.95, 0))
	query.exclude = [unit.get_rid()]
	var names: Array[String] = []
	for hit in unit.get_world_3d().direct_space_state.intersect_shape(query, 8):
		names.append(str((hit["collider"] as Node).name))
	return names
