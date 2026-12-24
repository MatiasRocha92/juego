extends TestSuite

## JUG-063 (D247): hacia dónde miran en una entrada y quién no cabe en la fila. En LabHouse:
## - SF-01: con seis y «Apoyo: granadas», el del apoyo espera junto a la ventana del sur, en la
##   pared por la que va la fila de la puerta delantera. La fila acaba antes de su sitio (ningún
##   sitio de la fila a menos de FLANK_BLOCKED de uno del apoyo) y quien no cabe va a un costado:
##   fuera del embudo del hueco y con línea a la puerta. Todos llegan a su sitio (sin agotar
##   STACK_TIMEOUT; antes uno daba vueltas entre el de la ventana y el último de la fila).
##   JUG-073 (D258): en las puertas de dentro, solo los que entran.
## - SF-02: quietos en la fila o junto a una ventana, nadie mira a la pared (de frente a ella, a
##   menos de WALL_NEAR): los de la fila miran a la puerta y los del apoyo, a su ventana.
## - SF-03: entrada agresiva con cuatro: con la granada dentro nadie se da la vuelta (antes, de
##   JUG-044, todos se ponían de espaldas al hueco): cada uno mira a donde miraba al soltarla
##   (cambio ≤ TURN_DEGREES) y la explosión no alcanza a nadie.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const EAST_ROOM: Vector3 = Vector3(2.5, 0, 0.0)
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5),
	Vector3(1, 0, -11), Vector3(-3, 0, -12)]
const CLEAR_SECONDS: float = 70.0
## Mira a la pared: de frente a ella (a menos de esto de su normal) y a menos de WALL_NEAR (m).
const WALL_DEGREES: float = 45.0
const WALL_NEAR: float = 1.3
## Tiempo quieto antes de contar hacia dónde mira (lo que tarda en girarse, s).
const SETTLE_SECONDS: float = 0.8
const TURN_DEGREES: float = 45.0

var _h: LabHarness
var _lab: LabHouse


func run() -> void:
	await _check_flank_and_facing()
	await _check_no_turn()


func _open() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	_lab = await _h.open() as LabHouse
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false


func _blues(count: int) -> Array[Soldier]:
	var units: Array[Soldier] = []
	for i in count:
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, SPAWNS[i], Vector3.BACK))
	for unit in _lab.player_units:
		if not units.has(unit):
			unit.global_position += Vector3(-15, 0, 0)
	await _h.wait_physics(10)
	for unit in units:
		unit.health.invulnerable = true
	return units


func _enter(units: Array[Soldier], mode: String, support: String) -> void:
	for unit in units:
		_lab.squads.set_entry_support(_lab.squads.squad_of(unit.entity_id).squad_id, support)
	var command := _h.command(Command.Kind.MOVE, _h.ids_of(units), EAST_ROOM)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: mode}
	_lab.dispatcher.submit(command)
	# JUG-085 (D272): la agresiva solo lanza granada a una habitación de la que sospecha: oyen ruido
	# en ella mientras dura la prueba (antes la lanzaba siempre).
	if mode == Command.CLEAR_AGGRESSIVE:
		_keep_noise(units, _lab)


## JUG-085: ruido en las habitaciones oeste y este (las dos granadas de la prueba: por la
## puerta de la calle y por la interior), oído por todos cada segundo mientras siga el laboratorio.
func _keep_noise(units: Array[Soldier], lab: Lab) -> void:
	for second in roundi(CLEAR_SECONDS):
		if not is_instance_valid(lab) or lab != _lab:
			return
		var hall: Vector3 = lab.building.to_global(lab.building.room("west").bounds.get_center())
		hall.y = lab.building.global_position.y
		for unit in units:
			if is_instance_valid(unit):
				unit.memory.hear(EAST_ROOM, 1.0, lab.clock.tick)
				unit.memory.hear(hall, 1.0, lab.clock.tick)
		for frame in SimulationClock.TICKS_PER_SECOND:
			await tree.physics_frame


func _clearing() -> RoomClearing.Clearing:
	var all: Array = _lab.clearing._clearings.values()
	return all[0] if not all.is_empty() else null


func _busy(units: Array[Soldier]) -> bool:
	for unit in units:
		if _lab.dispatcher.has_player_order(unit.entity_id):
			return true
	return false


## Si `unit` mira de frente a la pared de normal `into` (hacia la pared) que pasa por `point`.
static func _facing_wall(unit: Soldier, point: Vector3, into: Vector3) -> bool:
	var distance := absf((unit.global_position - point).dot(into))
	return distance < WALL_NEAR and rad_to_deg(unit.get_facing().angle_to(GroundMath.flat(into).normalized())) < WALL_DEGREES


func _check_flank_and_facing() -> void:
	await _open()
	var units := await _blues(6)
	var still_since := {}
	var wall_frames := {}
	var line_checked := {"done": false, "blocked": 0, "flank": 0, "bad_flank": 0, "line": 0}
	var reached := {"ok": true, "detail": ""}
	var previous_phase := -1
	_enter(units, Command.CLEAR_TACTICAL, Squad.SUPPORT_FRAG)
	for frame in roundi(CLEAR_SECONDS * TICKS):
		await tree.physics_frame
		var clearing := _clearing()
		if clearing == null or clearing.step_index >= clearing.steps.size():
			if frame > 2 * TICKS and not _busy(units):
				break
			continue
		var step := clearing.current()
		var inward := RoomClearing._inward(step)
		var door := step.building.portal_center(step.portal_id)
		if not line_checked["done"] and clearing.step_index == 0 and not clearing.stack_slots.is_empty():
			line_checked["done"] = true
			_review_line(clearing, step, line_checked)
		# Al salir de la fila, todos los de la entrada estaban en su sitio. JUG-073 (D258): dentro
		# del edificio la fila es solo de los que entran (`stack_need`).
		if previous_phase == RoomClearing.Phase.STACK and clearing.phase != RoomClearing.Phase.STACK:
			var alive := _lab.clearing._alive(clearing).size()
			var wanted := mini(clearing.stack_need, alive) if clearing.interior else alive
			if clearing.stack_order.size() < wanted:
				reached["ok"] = false
				reached["detail"] += "%s: %d de %d en su sitio; " % [step.room_id, clearing.stack_order.size(), alive]
		previous_phase = clearing.phase
		for unit in units:
			var still := not unit.locomotion.is_moving and not unit.locomotion.is_braking() and not unit.fire_control.is_busy()
			if not still:
				still_since.erase(unit.entity_id)
				continue
			var since: int = still_since.get_or_add(unit.entity_id, _lab.clock.tick)
			if _lab.clock.tick - since < roundi(SETTLE_SECONDS * TICKS):
				continue
			var wall := false
			if clearing.phase == RoomClearing.Phase.STACK and clearing.stack_order.has(unit.entity_id):
				wall = _facing_wall(unit, door, inward)
			elif _lab.clearing.is_supporting(unit.entity_id) and not clearing.support_window.is_empty():
				var window := step.building.window(clearing.support_window)
				var into := step.building.global_basis * -window.outward_from(step.room_id)
				wall = _facing_wall(unit, step.building.to_global(window.center), into)
			if wall:
				wall_frames[unit.entity_id] = int(wall_frames.get(unit.entity_id, 0)) + 1
		if frame > 2 * TICKS and not _busy(units):
			break
	check(line_checked["done"] and line_checked["blocked"] == 0 and line_checked["flank"] > 0 and line_checked["bad_flank"] == 0
			and reached["ok"] and _lab.clearing.stack_timeouts == 0,
		"SF-01: la fila de la puerta delantera acaba antes del apoyo (%d sitios; %d junto al apoyo); %d al costado (%d mal puestos); todos en su sitio (%s) y %d filas agotadas"
			% [line_checked["line"], line_checked["blocked"], line_checked["flank"], line_checked["bad_flank"], reached["detail"],
				_lab.clearing.stack_timeouts])
	check(wall_frames.is_empty(), "SF-02: quietos en la fila o junto a la ventana, nadie mira a la pared (cuadros por soldado: %s)" % [wall_frames])
	await _h.dispose()


func _review_line(clearing: RoomClearing.Clearing, step: RoomClearing.Step, result: Dictionary) -> void:
	var blocked: Array[Vector3] = []
	for spot: Vector3 in clearing.support_spots.values():
		blocked.append(spot)
	var line := clearing.stack_flank_from
	result["line"] = line
	for i in line:
		if RoomClearing._near_any(clearing.stack_slots[i], blocked, RoomClearing.FLANK_BLOCKED):
			result["blocked"] += 1
	var space := step.building.get_world_3d().direct_space_state
	var door := step.building.portal_center(step.portal_id)
	var look := door - RoomClearing._inward(step) * RoomClearing.STACK_LOOK_OUT + Vector3.UP * RoomClearing.FLANK_EYE
	for i in range(line, clearing.stack_slots.size()):
		result["flank"] += 1
		var spot: Vector3 = clearing.stack_slots[i]
		var angle := rad_to_deg(GroundMath.flat(spot - door).angle_to(-RoomClearing._inward(step)))
		var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * RoomClearing.FLANK_EYE, look, GrenadeService.WORLD_LAYER_MASK)
		if angle < RoomClearing.FLANK_MIN_DEGREES or not space.intersect_ray(ray).is_empty() \
				or RoomClearing._near_any(spot, blocked, RoomClearing.FLANK_BLOCKED):
			result["bad_flank"] += 1


func _check_no_turn() -> void:
	await _open()
	var units := await _blues(4)
	var at_release := {}
	var worst := {"degrees": 0.0, "who": "-", "samples": 0}
	var hurt := {"count": 0}
	_lab.damage.damage_applied.connect(func(event: DamageEvent) -> void:
		if event.target_id.begins_with("A-") and event.damage_type != "bullet":
			hurt["count"] += 1)
	var releases := {"count": 0}
	_lab.grenades.thrown.connect(func(_id: String, thrower_id: String, _t: Vector3) -> void:
		releases["count"] += 1
		at_release.clear()
		for unit in units:
			if unit.entity_id != thrower_id:
				at_release[unit.entity_id] = unit.get_facing())
	_enter(units, Command.CLEAR_AGGRESSIVE, Squad.SUPPORT_SUPPRESS)
	for frame in roundi(CLEAR_SECONDS * TICKS):
		await tree.physics_frame
		var clearing := _clearing()
		if clearing != null and clearing.phase == RoomClearing.Phase.GRENADE and clearing.grenade_stage == RoomClearing.GrenadeStage.WAIT \
				and _lab.grenades.is_live(clearing.grenade_id):
			for unit in units:
				if not at_release.has(unit.entity_id) or unit.locomotion.is_moving:
					continue
				var degrees := rad_to_deg((at_release[unit.entity_id] as Vector3).angle_to(unit.get_facing()))
				worst["samples"] += 1
				if degrees > worst["degrees"]:
					worst["degrees"] = degrees
					worst["who"] = unit.entity_id
		if frame > 2 * TICKS and not _busy(units):
			break
	check(releases["count"] == 2 and worst["samples"] > 0 and worst["degrees"] <= TURN_DEGREES and hurt["count"] == 0,
		"SF-03: con la granada dentro nadie se da la vuelta (%d granadas, %d muestras; el que más se giró, %s, %.0f° ≤ %.0f); heridos por la explosión: %d"
			% [releases["count"], worst["samples"], worst["who"], worst["degrees"], TURN_DEGREES, hurt["count"]])
	await _h.dispose()
