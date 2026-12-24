extends TestSuite

## JUG-060 (D244): tomar posiciones dentro de una habitación sin puestos fijos: la IA elige entre
## toda la cobertura de la habitación según de dónde viene el enemigo (el usuario: «elimina los
## puestos, que usen toda la cobertura segun de donde estaban viendo los enemigos [...] quiero que
## se pueda poner donde sea que sea mejor»). En la habitación este de LabHouse (ventanas al sur y al
## este, mesa y armario; la puerta trasera está cerrada).
## - RD-01: según de dónde: con un rojo recordado al sur, el plan da otros sitios que con él al
##   este, y en cada caso todos quedan a cubierto de él (protección ≥ 2/3) y la mayoría puede
##   dispararle, desde el sitio o asomándose.
## - RD-02: sin amenazas conocidas, tres toman posiciones: entre todos vigilan las dos ventanas,
##   cada uno queda a cubierto de las amenazas probables (fuera de cada ventana), dentro de la
##   habitación y sin dos encima uno de otro.
## - RD-03: con un rojo fuera al sur y la cobertura autónoma encendida, le disparan por las
##   ventanas, se asoman inclinados y disparan así por el hueco, y nadie sale de la habitación.
## Sustituye a WIN-03 y WIN-05..07 (JUG-059), que pedían puestos concretos (jambas y alféizares).

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const EAST_ROOM: Vector3 = Vector3(2.5, 0, 0.0)
const RED_SOUTH: Vector3 = Vector3(2.5, 0, -14)
const RED_EAST: Vector3 = Vector3(16, 0, 0)
const FIRE_SECONDS: float = 40.0
const WINDOW_IDS: Array[String] = ["south_window", "east_window"]
## Protección mínima frente a la amenaza: dos de las tres alturas del cuerpo tapadas.
const MIN_PROTECTION: float = 0.66

var _h: LabHarness
var _lab: LabHouse
var _units: Array[Soldier] = []
var _evaluator: CoverEvaluator


func run() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	_lab = await _h.open() as LabHouse
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	_lab.clearing.enabled = false
	_lab.autonomous_fire.enabled = false
	_evaluator = CoverEvaluator.new(_lab.get_world_3d().direct_space_state, _lab.navigation_region.get_navigation_map(),
		Lab.COVER_WEIGHTS)
	for offset in [Vector3(-1.5, 0, -0.8), Vector3(0, 0, 0.6), Vector3(1.2, 0, 1.4)]:
		var unit := _lab.spawn_soldier(Lab.FACTION_ID, EAST_ROOM + offset, Vector3.BACK)
		unit.health.invulnerable = true
		_units.append(unit)
	await _h.wait_physics(10)
	_check_threat_side()
	await _check_no_threats()
	await _check_fire()
	await _h.dispose()


func _threat(position: Vector3) -> Array[ThreatRecord]:
	var record := ThreatRecord.new()
	record.key = "test_red"
	record.last_position = position
	return [record] as Array[ThreatRecord]


## Plan con un rojo recordado en `red`: [sitios, a cubierto, pueden dispararle].
func _plan_against(red: Vector3) -> Array:
	for unit in _units:
		unit.memory.observe("test_red", red, _lab.clock.tick)
	var plan := _lab.dispatcher.cover_line_plan(_units, EAST_ROOM)
	for unit in _units:
		unit.memory.forget("test_red")
	var spots: Array[String] = []
	var covered := 0
	var can_fire := 0
	for unit in _units:
		var post: CoverEvaluation = plan.assignments.get(unit.entity_id)
		if post == null:
			continue
		spots.append(post.candidate_id)
		var candidate := _lab.cover.get_candidate(post.candidate_id)
		covered += 1 if _evaluator.protection_at(candidate.position, _threat(red)) >= MIN_PROTECTION else 0
		can_fire += 1 if SquadController._watches(_evaluator, candidate, _threat(red)) else 0
	spots.sort()
	return [spots, covered, can_fire]


func _check_threat_side() -> void:
	var south := _plan_against(RED_SOUTH)
	var east := _plan_against(RED_EAST)
	var ok := true
	for side: Array in [south, east]:
		ok = ok and (side[0] as Array).size() == 3 and side[1] == 3 and side[2] >= 2
	check(ok and south[0] != east[0],
		"RD-01: con el rojo al sur, otros sitios que con él al este (%s / %s); a cubierto de él %d y %d de 3, pueden dispararle %d y %d" % [
			south[0], east[0], south[1], east[1], south[2], east[2]])


func _settle() -> void:
	for frame in 15 * TICKS:
		await tree.physics_frame
		var still := true
		for unit in _units:
			still = still and not unit.locomotion.is_moving and not unit.locomotion.is_braking()
		if still:
			return


func _check_no_threats() -> void:
	var ids: Array[String] = []
	for unit in _units:
		ids.append(unit.entity_id)
	_lab.dispatcher.submit(_h.command(Command.Kind.OCCUPY_COVER_LINE, ids, EAST_ROOM))
	await _settle()
	var openings := SquadController._probable_threats(_lab.building, "east")
	var probable: Array[ThreatRecord] = []
	for key: String in openings:
		probable.append_array(openings[key])
	var watched: Dictionary = {}
	var posts: Array[Vector3] = []
	var protections: Array[String] = []
	var ok := true
	for unit in _units:
		var held := _lab.cover.held_by(unit.entity_id)
		if held == null:
			ok = false
			continue
		ok = ok and _lab.building.room_at(held.position) == "east"
		var protection := _evaluator.protection_at(held.position, probable)
		protections.append("%.2f" % protection)
		ok = ok and protection >= MIN_PROTECTION
		for key: String in openings:
			if SquadController._watches(_evaluator, held, openings[key]):
				watched[key] = true
		for other in posts:
			ok = ok and GroundMath.flat_distance(other, held.position) >= CoverService.BODY_CLEARANCE
		posts.append(held.position)
	check(ok and watched.size() == WINDOW_IDS.size() and openings.size() == WINDOW_IDS.size(),
		"RD-02: sin amenazas, tres en la habitación, a cubierto de lo probable (%s), separados, vigilando %s (%s)" % [
			protections, watched.keys(), posts])


## Si el disparo de `from` a `to` cruza la pared por el hueco de alguna ventana.
func _through_window(from: Vector3, to: Vector3) -> bool:
	for window_id in WINDOW_IDS:
		var window := _lab.building.window(window_id)
		var a := _lab.building.to_local(from) - window.center
		var b := _lab.building.to_local(to) - window.center
		var da := a.dot(window.normal)
		var db := b.dot(window.normal)
		if signf(da) == signf(db):
			continue
		var cross := a.lerp(b, da / (da - db))
		if absf(cross.dot(window.along())) <= window.width * 0.5 and cross.y > window.sill_height and cross.y < window.top_height:
			return true
	return false


func _check_fire() -> void:
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, RED_SOUTH, Vector3.FORWARD)
	red.health.invulnerable = true
	_lab.autonomous_cover.disabled_factions = [LabField.HOSTILE_FACTION_ID]
	_lab.autonomous_cover.enabled = true
	await _h.wait_physics(5)
	var counts := {"hits": 0, "through": 0, "leaned_through": 0, "kneel": 0, "stand": 0, "outside_frames": 0}
	_lab.damage.damage_applied.connect(func(event: DamageEvent) -> void:
		if event.target_id == red.entity_id:
			counts["hits"] += 1)
	for unit in _units:
		unit.shot_fired.connect(func(from: Vector3, to: Vector3) -> void:
			if _through_window(from, to):
				counts["through"] += 1
				if unit.lean.is_active():
					counts["leaned_through"] += 1)
	_lab.autonomous_fire.enabled = true
	var was_leaned: Dictionary = {}
	for frame in roundi(FIRE_SECONDS * TICKS):
		await tree.physics_frame
		for unit in _units:
			counts["outside_frames"] += 0 if _lab.building.room_at(unit.global_position) == "east" else 1
			var leaned := unit.lean.is_leaned() and not unit.lean.is_head_only()
			if leaned and not was_leaned.get(unit.entity_id, false):
				counts["kneel" if unit.posture.stance == Posture.Stance.CROUCHED else "stand"] += 1
			was_leaned[unit.entity_id] = leaned
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	check(counts["through"] > 0 and counts["hits"] > 0 and counts["leaned_through"] > 0,
		"RD-03: le disparan por las ventanas (%d disparos por el hueco, %d inclinados) y le aciertan (%d); se asoman inclinados de rodillas %d veces y de pie %d" % [
			counts["through"], counts["leaned_through"], counts["hits"], counts["kneel"], counts["stand"]])
	check(counts["outside_frames"] == 0, "RD-03: nadie sale de la habitación (%d cuadros fuera)" % counts["outside_frames"])
