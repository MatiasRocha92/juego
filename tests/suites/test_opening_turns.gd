extends TestSuite

## P-5 (JUG-058, D242): turnos por abertura. Dos azules en los puestos de los dos lados de la
## entrada delantera de LabHouse (los de JUG-039, OP-01).
## - OT-01: `opening_of`: el punto de asomo de cada puesto da al hueco de la entrada; uno en el
##   campo, a ninguno.
## - OT-02: tranquilos (sin supresión ni amenazas), nunca se asoman los dos a la vez por el hueco, y
##   el hueco no pasa más de WATCH_GAP_SECONDS sin nadie asomado.
## - OT-03: con un rojo fuera disparándoles, tampoco los dos a la vez; cada uno se queda
##   de su lado del hueco (nunca lo cruza) y nunca de cuerpo entero en él.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const WEST_ROOM: Vector3 = Vector3(-2.5, 0, 1.5)
const RED_POSITION: Vector3 = Vector3(-2.5, 0, -15)
const CALM_SECONDS: float = 40.0
const FIRE_SECONDS: float = 30.0

var _h: LabHarness
var _lab: LabHouse
var _pair: Array[Soldier] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	_lab = await _h.open() as LabHouse
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	_lab.clearing.enabled = false
	_lab.autonomous_fire.enabled = false
	_pair = [_lab.player_units[0], _lab.player_units[1]]
	for unit in _pair:
		unit.health.invulnerable = true
	await _take_posts()
	_check_openings()
	await _check_calm()
	await _check_under_fire()
	await _h.dispose()


func _ids() -> Array[String]:
	return [_pair[0].entity_id, _pair[1].entity_id] as Array[String]


func _settle() -> void:
	for frame in 15 * TICKS:
		await tree.physics_frame
		var still := true
		for unit in _pair:
			still = still and not unit.locomotion.is_moving and not unit.locomotion.is_braking()
		if still:
			return


func _take_posts() -> void:
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, _ids(), WEST_ROOM + Vector3(0, 0, -1.0)))
	await _settle()
	_lab.dispatcher.submit(_h.command(Command.Kind.OCCUPY_COVER_LINE, _ids(), WEST_ROOM))
	await _settle()


func _along(position: Vector3) -> float:
	var portal := _lab.building.portal("front")
	return (_lab.building.to_local(position) - portal.center).dot(portal.along())


func _in_gap(position: Vector3) -> bool:
	var portal := _lab.building.portal("front")
	var local := _lab.building.to_local(position) - portal.center
	return absf(local.dot(portal.along())) < portal.width * 0.5 and absf(local.dot(portal.normal)) < 0.6


func _check_openings() -> void:
	var openings: Array[String] = []
	for unit in _pair:
		var held := _lab.cover.held_by(unit.entity_id)
		if held == null:
			continue
		for point in held.peek_positions:
			openings.append(_lab.peek.opening_of(point))
	var field := _lab.peek.opening_of(RED_POSITION)
	check(openings.size() >= 2 and openings.all(func(o: String) -> bool: return o.ends_with(":front")) and field.is_empty(),
		"OT-01: los puntos de asomo de los dos puestos dan al hueco de la entrada (%s); un punto en el campo, a ninguno ('%s')" % [
			openings, field])


## Mide durante `seconds`: cuadros con los dos asomados, el mayor tiempo sin nadie asomado desde el
## primer asomo, cuadros en el hueco y si alguno pasó al otro lado.
func _watch(seconds: float) -> Dictionary:
	var sides: Array[float] = [signf(_along(_pair[0].global_position)), signf(_along(_pair[1].global_position))]
	var result := {"both": 0, "worst_gap": 0, "in_gap": 0, "crossed": 0, "peeks": 0}
	var gap := -1
	var was_leaned: Dictionary = {}
	for frame in roundi(seconds * TICKS):
		await tree.physics_frame
		var leaned := 0
		for i in _pair.size():
			var unit := _pair[i]
			var now := unit.lean.is_leaned()
			leaned += 1 if now else 0
			if now and not was_leaned.get(unit.entity_id, false):
				result["peeks"] += 1
			was_leaned[unit.entity_id] = now
			result["in_gap"] += 1 if _in_gap(unit.global_position) else 0
			result["crossed"] += 1 if signf(_along(unit.global_position)) != sides[i] else 0
		result["both"] += 1 if leaned == 2 else 0
		if leaned > 0:
			gap = 0
		elif gap >= 0:
			gap += 1
			result["worst_gap"] = maxi(result["worst_gap"], gap)
	return result


func _check_calm() -> void:
	var waits := _lab.peek.opening_turn_waits
	var watched := _lab.peek.watch_count
	var seen := await _watch(CALM_SECONDS)
	check(seen["both"] == 0 and seen["peeks"] >= 4 and _lab.peek.opening_turn_waits > waits,
		"OT-02: tranquilos, uno asomado a la vez por el hueco (%d cuadros los dos; %d asomos; %d esperas de turno)" % [
			seen["both"], seen["peeks"], _lab.peek.opening_turn_waits - waits])
	var worst := float(seen["worst_gap"]) / TICKS
	check(worst <= PeekController.WATCH_GAP_SECONDS and _lab.peek.watch_count > watched,
		"OT-02: el hueco no pasa más de %.0f s sin nadie asomado (lo más: %.1f s; %d asomos por vigilancia)" % [
			PeekController.WATCH_GAP_SECONDS, worst, _lab.peek.watch_count - watched])


func _check_under_fire() -> void:
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, RED_POSITION, Vector3.FORWARD)
	red.health.invulnerable = true
	_lab.autonomous_fire.enabled = true
	_lab.autonomous_cover.enabled = true
	var shots := {"count": 0}
	red.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots["count"] += 1)
	var seen := await _watch(FIRE_SECONDS)
	check(seen["both"] == 0 and shots["count"] > 0,
		"OT-03: con un rojo disparándoles (%d disparos), uno asomado a la vez (%d cuadros los dos; %d asomos)" % [
			shots["count"], seen["both"], seen["peeks"]])
	check(seen["crossed"] == 0 and seen["in_gap"] == 0,
		"OT-03: bajo fuego cada uno se queda de su lado: nunca cruza el hueco (%d cuadros) ni se queda en él (%d)" % [
			seen["crossed"], seen["in_gap"]])
