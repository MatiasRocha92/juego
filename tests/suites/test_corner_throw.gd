extends TestSuite

## JUG-062 (D246): las granadas se lanzan por el canto de la abertura, sin asomarse: quien la
## lanza está pegado a la pared junto al marco y solo saca el brazo un momento (CornerThrow).
## En LabHouse:
## - CT-01: entrada agresiva hasta la habitación este (puerta delantera y puerta interior). En cada
##   suelta, desde los puntos de dentro de la habitación a la que va la granada:
##   - ninguno del sector frontal del hueco (a ±FRONT_DEGREES de su normal, donde se pone quien
##     defiende la entrada) ve el pecho de quien lanza;
##   - en total lo ven menos de la mitad que en el sitio de antes (0,8 m delante del hueco).
##   Cuenta el pecho, no el hombro: el usuario, de los asomos (D223), «no importa que el hombro».
##   Con margen de hombros (±0,2 m) se le ve el borde desde la diagonal opuesta: el navmesh deja el
##   cuerpo a 0,4 m de la cara de la pared (un soldado real se pegaría del todo). El detalle lo
##   anota igual. Ver la tarjeta JUG-062.
## - CT-02: la mano asoma solo un momento (≤ MAX_ARM_SECONDS) y está en el canto del hueco: a no más
##   de HAND_REACH del marco, dentro de su altura.
## - CT-03: lo mismo por la ventana, con «Apoyo: granadas» (EntrySupport); el sitio de antes estaba
##   1,3 m delante del centro de la ventana.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const EAST_ROOM: Vector3 = Vector3(2.5, 0, 0.0)
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5),
	Vector3(1, 0, -11), Vector3(-3, 0, -12)]
const CLEAR_SECONDS: float = 70.0
## Brazo fuera: REACH (0,25 s) + RETURN (0,25 s) y un margen de cuadros.
const MAX_ARM_SECONDS: float = 0.6
## La mano, a no más de esto del canto del marco (a lo largo y fuera de la pared).
const HAND_REACH: float = 0.35
## Puntos de vista dentro: separados de las paredes esto (m), en una rejilla de GRID × GRID.
const VIEW_INSET: float = 0.4
const GRID: int = 4
## Sector frontal del hueco, visto desde dentro.
const FRONT_DEGREES: float = 45.0
## El sitio de antes de JUG-062: RoomClearing.THROW_STANDOFF / THROW_OFF_AXIS en una puerta y
## EntrySupport.THROW_DISTANCE (ante el centro) en una ventana.
const OLD_STANDOFF: float = 0.8
const OLD_OFF_AXIS: float = 0.15
const OLD_WINDOW_DISTANCE: float = 1.3

var _h: LabHarness
var _lab: LabHouse


func run() -> void:
	await _check_door()
	await _check_window()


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


## Ojos de quien está dentro de `room_id`: una rejilla que cubre la habitación.
func _inside_views(room_id: String) -> Array[Vector3]:
	var bounds := _lab.building.room(room_id).bounds
	var low := bounds.position + Vector3(VIEW_INSET, 0, VIEW_INSET)
	var high := bounds.end - Vector3(VIEW_INSET, 0, VIEW_INSET)
	var points: Array[Vector3] = []
	for ix in GRID:
		for iz in GRID:
			var local := Vector3(lerpf(low.x, high.x, ix / float(GRID - 1)), bounds.position.y + GatherPlanner.EYE_HEIGHT,
				lerpf(low.z, high.z, iz / float(GRID - 1)))
			points.append(_lab.building.to_global(local))
	return points


## Las aberturas (puertas y ventanas) de `room_id`, con su canto, ancho y alturas, en global;
## `outward`: hacia fuera de la habitación.
func _openings(room_id: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var building := _lab.building
	for portal_id in building.portals_of(room_id):
		var portal := building.portal(portal_id)
		found.append({"id": portal_id, "center": building.to_global(portal.center), "along": building.global_basis * portal.along(),
			"width": portal.width, "sill": 0.0, "top": portal.height, "window": false,
			"outward": building.global_basis * (portal.normal if portal.sides[0] == room_id else -portal.normal)})
	for window_id in building.windows_of(room_id):
		var window := building.window(window_id)
		found.append({"id": window_id, "center": building.to_global(window.center), "along": building.global_basis * window.along(),
			"width": window.width, "sill": window.sill_height, "top": window.top_height, "window": true,
			"outward": building.global_basis * window.outward_from(room_id)})
	return found


## La abertura de `room_id` más cercana a `hand`, y si la mano está en su canto.
func _hand_at_jamb(room_id: String, hand: Vector3) -> Dictionary:
	var best := {}
	var best_distance := INF
	for opening in _openings(room_id):
		var offset: Vector3 = hand - (opening["center"] as Vector3)
		var along := absf(offset.dot(opening["along"]))
		var out := absf(GroundMath.flat(offset).dot(opening["outward"]))
		var distance := Vector2(absf(along - float(opening["width"]) * 0.5), out).length()
		if distance < best_distance:
			best_distance = distance
			best = opening
	var height := hand.y - (best["center"] as Vector3).y
	best["at_jamb"] = best_distance <= HAND_REACH and height > float(best["sill"]) and height < float(best["top"])
	best["distance"] = best_distance
	return best


## Lo que pasa en cada suelta y cuánto está fuera cada brazo.
class Watch:
	extends RefCounted
	var releases: Array[Dictionary] = []
	var arm_since: Dictionary = {}
	var arm_longest: float = 0.0


func _watch(units: Array[Soldier], watch: Watch, only_support: bool) -> void:
	_lab.grenades.thrown.connect(func(_id: String, thrower_id: String, target: Vector3) -> void:
		if only_support and not _lab.clearing.is_supporting(thrower_id):
			return
		for unit in units:
			if unit.entity_id == thrower_id:
				watch.releases.append({"id": thrower_id, "feet": unit.global_position, "hand": unit.throw_hand,
					"room": _lab.building.room_at(target)}))


func _track_arms(units: Array[Soldier], watch: Watch) -> void:
	for unit in units:
		if unit.throw_hand.is_finite():
			if not watch.arm_since.has(unit.entity_id):
				watch.arm_since[unit.entity_id] = _lab.clock.tick
			watch.arm_longest = maxf(watch.arm_longest, (_lab.clock.tick - int(watch.arm_since[unit.entity_id])) / float(TICKS))
		else:
			watch.arm_since.erase(unit.entity_id)


## Si desde `view` se ve el pecho de quien está en `spot` (con `margin`, también a sus lados).
func _seen_from(space: PhysicsDirectSpaceState3D, view: Vector3, spot: Vector3, margin: float = 0.0) -> bool:
	return GatherPlanner.exposure(space, [view] as Array[Vector3], spot, margin) > 0


## Para cada suelta: cuántos de dentro lo ven (y cuántos de ellos en el sector frontal del hueco),
## si la mano está en el canto y cuántos verían el sitio de antes.
func _review(watch: Watch) -> Dictionary:
	var space := _lab.building.get_world_3d().direct_space_state
	var totals := {"seen": 0, "front": 0, "old": 0, "hands": 0}
	var details: Array[String] = []
	for release in watch.releases:
		var room: String = release["room"]
		var feet: Vector3 = release["feet"]
		var hand: Vector3 = release["hand"]
		if not hand.is_finite():
			details.append("%s→%s: sin mano al soltar" % [release["id"], room])
			continue
		var opening := _hand_at_jamb(room, hand)
		var center: Vector3 = opening["center"]
		var outward: Vector3 = opening["outward"]
		var along: Vector3 = opening["along"]
		var side := signf((feet - center).dot(along))
		var old_spot: Vector3 = center + outward * OLD_WINDOW_DISTANCE if opening["window"] \
			else center + outward * OLD_STANDOFF + along * side * OLD_OFF_AXIS
		old_spot.y = feet.y
		var seen := 0
		var front := 0
		var old := 0
		var shoulders := 0
		var from: Array[String] = []
		for view in _inside_views(room):
			var frontal := rad_to_deg(GroundMath.flat(view - center).angle_to(-outward)) <= FRONT_DEGREES
			if _seen_from(space, view, feet):
				seen += 1
				front += 1 if frontal else 0
				from.append("%s%s" % [_lab.building.to_local(view), " (frente)" if frontal else ""])
			old += 1 if _seen_from(space, view, old_spot) else 0
			shoulders += 1 if _seen_from(space, view, feet, GatherPlanner.SHOULDER_HALF_WIDTH) else 0
		totals["seen"] += seen
		totals["front"] += front
		totals["old"] += old
		totals["hands"] += 1 if opening["at_jamb"] else 0
		details.append("%s→%s por %s: le ven el pecho %d/%d, %d de frente (el sitio de antes: %d; con hombros: %d); mano a %.2f m del canto; pies %s; desde %s"
			% [release["id"], room, opening["id"], seen, GRID * GRID, front, old, shoulders, opening["distance"],
				_lab.building.to_local(feet), from])
	totals["details"] = details
	return totals


func _hidden(review: Dictionary) -> bool:
	return review["front"] == 0 and review["old"] > 0 and review["seen"] * 2 < review["old"]


func _check_door() -> void:
	await _open()
	var units := await _blues(4)
	var watch := Watch.new()
	_watch(units, watch, false)
	_enter(units, Command.CLEAR_AGGRESSIVE, Squad.SUPPORT_SUPPRESS)
	for frame in roundi(CLEAR_SECONDS * TICKS):
		await tree.physics_frame
		_track_arms(units, watch)
		var busy := false
		for unit in units:
			busy = busy or _lab.dispatcher.has_player_order(unit.entity_id)
		if frame > 2 * TICKS and not busy:
			break
	var review := _review(watch)
	var rooms: Array[String] = []
	for release in watch.releases:
		rooms.append(release["room"])
	check(watch.releases.size() == 2 and rooms == (["west", "east"] as Array[String]) and _hidden(review),
		"CT-01: entrada agresiva: %d granadas (%s); de frente no se ve a quien lanza (%d) y en total lo ven %d (el sitio de antes: %d) %s"
			% [watch.releases.size(), rooms, review["front"], review["seen"], review["old"], review["details"]])
	check(watch.releases.size() > 0 and review["hands"] == watch.releases.size() and watch.arm_longest > 0.0
			and watch.arm_longest <= MAX_ARM_SECONDS,
		"CT-02: la mano asoma por el canto (%d de %d) y el brazo está fuera %.2f s (≤ %.1f)"
			% [review["hands"], watch.releases.size(), watch.arm_longest, MAX_ARM_SECONDS])
	await _h.dispose()


func _check_window() -> void:
	await _open()
	var units := await _blues(6)
	var watch := Watch.new()
	_watch(units, watch, true)
	_enter(units, Command.CLEAR_TACTICAL, Squad.SUPPORT_FRAG)
	for frame in roundi(CLEAR_SECONDS * TICKS):
		await tree.physics_frame
		_track_arms(units, watch)
		# Basta con la primera suelta del apoyo y su brazo ya recogido.
		if watch.releases.size() > 0 and watch.arm_since.is_empty():
			break
	var review := _review(watch)
	check(watch.releases.size() == 1 and _hidden(review) and review["hands"] == 1
			and watch.arm_longest > 0.0 and watch.arm_longest <= MAX_ARM_SECONDS,
		"CT-03: por la ventana, de frente no se ve al apoyo (%d), en total lo ven %d (el sitio de antes: %d), mano en el canto (%d) y brazo fuera %.2f s %s"
			% [review["front"], review["seen"], review["old"], review["hands"], watch.arm_longest, review["details"]])
	await _h.dispose()
