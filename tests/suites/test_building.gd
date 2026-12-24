extends TestSuite

## JUG-036 (F4-1): casa de una planta y dos habitaciones (LabHouse) con su grafo de habitaciones
## y portales (Building).
## - BLD-01: el grafo: dos habitaciones y tres puertas, válido. La ruta entre habitaciones es la
##   de menos portales y, al cerrar uno, la otra (sube la revisión).
## - BLD-02: el navmesh coincide con el grafo: por la ruta de fuera a la habitación este se
##   cambia de habitación solo por sus portales, y no hay navmesh sobre el techo.
## - BLD-03: un soldado entra por la puerta delantera y la interior hasta la habitación este.
## - BLD-04: sale por la puerta trasera.
## - BLD-05: el techo se oculta con un soldado del jugador dentro, sin quitar su colisión.
## JUG-037 (F4-2): la entrada delantera es un hueco; la interior y la trasera, puertas cerradas.
## - BLD-06: cerrada, la puerta para la vista; el navmesh pasa por el marco.
## - BLD-07: quien la cruza se para delante, la tumba de una patada (KICK_SECONDS) y sigue; se
##   oye. Su compañero espera sin darse por atascado y entra detrás. Tumbada, se ve a través.
## - BLD-08: con STOP a media patada se suelta la reserva y la puerta sigue cerrada.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const OUTSIDE_SOUTH: Vector3 = Vector3(0, 0, -9)
const EAST_ROOM: Vector3 = Vector3(2.5, 0, -0.5)
const OUTSIDE_NORTH: Vector3 = Vector3(2.5, 0, 8)
## Paso del muestreo de la ruta (m).
const SAMPLE_STEP: float = 0.1
const ARRIVE_TOLERANCE: float = 1.0
## Un rojo al norte de la casa, fuera de la vista: oye la patada.
const LISTENER_POSITION: Vector3 = Vector3(2.5, 0, 22)

var _h: LabHarness
var _lab: LabHouse


func run() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	_lab = await _h.open() as LabHouse
	_lab.autonomous_fire.enabled = false
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	# JUG-040: aquí se prueba otra mecánica; entrar despejando, en test_clearing.
	_lab.clearing.enabled = false
	_check_graph()
	_check_navigation()
	_check_doors_closed()
	await _check_kick_cancel()
	await _check_walk_in_and_out()
	await _h.dispose()


func _check_graph() -> void:
	var building := _lab.building
	check(building.validate().is_empty() and building.room_ids() == (["west", "east"] as Array[String])
		and building.portal_ids().size() == 3, "BLD-01: casa válida con 2 habitaciones y 3 portales (%s)" % [building.validate()])
	var front := building.portal("front").sides
	var inner := building.portal("inner").sides
	var back := building.portal("back").sides
	check(front.has(Building.OUTSIDE) and front.has("west") and inner.has("west") and inner.has("east")
		and back.has("east") and back.has(Building.OUTSIDE),
		"BLD-01: delantera fuera–oeste, interior oeste–este, trasera este–fuera (%s, %s, %s)" % [front, inner, back])
	check(building.room_at(_lab.building.to_global(Vector3(-2.5, 1, 0))) == "west"
		and building.room_at(EAST_ROOM) == "east" and building.room_at(OUTSIDE_SOUTH) == Building.OUTSIDE,
		"BLD-01: cada punto en su habitación")
	var revision := building.revision
	var direct := building.room_route(Building.OUTSIDE, "east")
	building.set_portal_passable("back", false)
	var around := building.room_route(Building.OUTSIDE, "east")
	var closed_revision := building.revision
	building.set_portal_passable("back", true)
	building.set_portal_passable("inner", false)
	var cut := building.room_route("west", "east")
	building.set_portal_passable("inner", true)
	check(direct == (["back"] as Array[String]) and around == (["front", "inner"] as Array[String]) and closed_revision == revision + 1,
		"BLD-01: de fuera al este por la trasera (%s); cerrada, por delante y la interior (%s), revisión %d → %d" % [
			direct, around, revision, closed_revision])
	check(cut == (["front", "back"] as Array[String]) and building.connects("west", "east"),
		"BLD-01: sin la interior, del oeste al este dando la vuelta por fuera (%s)" % [cut])


func _check_navigation() -> void:
	var building := _lab.building
	var map := _lab.navigation_region.get_navigation_map()
	var path := NavigationServer3D.map_get_path(map, OUTSIDE_SOUTH, EAST_ROOM, true)
	var crossings := _crossings(path)
	var rooms: Array[String] = [Building.OUTSIDE]
	var off_portal := 0
	for crossing: Dictionary in crossings:
		rooms.append(crossing["to"])
		if crossing["portal"].is_empty():
			off_portal += 1
	check(path.size() > 1 and GroundMath.flat_distance(path[path.size() - 1], EAST_ROOM) < 0.3,
		"BLD-02: hay ruta del navmesh de fuera a la habitación este")
	check(rooms == ([Building.OUTSIDE, "west", "east"] as Array[String]) and off_portal == 0,
		"BLD-02: la ruta entra al oeste y pasa al este, siempre por un portal (%s, %d cambios fuera de portal)" % [rooms, off_portal])
	var roof_top := building.to_global(Vector3(0, LabHouse.WALL_HEIGHT + LabHouse.ROOF_THICKNESS + 0.1, 0))
	var closest := NavigationServer3D.map_get_closest_point(map, roof_top)
	check(closest.y < 0.5, "BLD-02: sin navmesh sobre el techo (el más cercano a %.2f m de altura)" % closest.y)


func _check_doors_closed() -> void:
	var building := _lab.building
	check(building.door_state("front") == Building.DoorState.NONE and building.door_state("inner") == Building.DoorState.CLOSED
		and building.door_state("back") == Building.DoorState.CLOSED,
		"BLD-06: la entrada delantera sin puerta; la interior y la trasera, cerradas")
	check(_door_blocks_sight("inner"), "BLD-06: la puerta interior cerrada para la vista")


## Un rayo a la altura de los ojos que cruza la puerta por el centro: true si choca con la hoja.
func _door_blocks_sight(portal_id: String) -> bool:
	var building := _lab.building
	var portal := building.portal(portal_id)
	var center := building.portal_center(portal_id) + Vector3.UP * 1.6
	var across := building.global_basis * portal.normal
	var ray := PhysicsRayQueryParameters3D.create(center - across, center + across)
	var hit := _lab.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and GroundMath.flat_distance(hit["position"], center) < 0.1


func _check_kick_cancel() -> void:
	var walker: Soldier = _lab.player_units[0]
	var start := walker.global_position
	_move(walker, EAST_ROOM)
	var reserved := false
	for frame in 15 * TICKS:
		await tree.physics_frame
		if _lab.door_breaching.kicker_of(_lab.building, "inner") == walker.entity_id:
			reserved = true
			break
	await _h.wait_physics(10)
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, [walker.entity_id] as Array[String]))
	await _h.wait_physics(2 * TICKS)
	check(reserved and _lab.door_breaching.kicker_of(_lab.building, "inner").is_empty() and not walker.door_hold
		and _lab.building.door_state("inner") == Building.DoorState.CLOSED,
		"BLD-08: con STOP a media patada suelta la puerta y sigue cerrada (reservada: %s)" % reserved)
	_move(walker, start)
	await _walk(walker)


func _check_walk_in_and_out() -> void:
	var walker: Soldier = _lab.player_units[0]
	var mate: Soldier = _lab.player_units[1]
	var listener := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, LISTENER_POSITION, Vector3.FORWARD)
	await _h.wait_physics(10)
	var heard_before := _lab.hearing.heard_count
	var heard_tick := listener.memory.last_contact_tick
	var breaches: Array[String] = []
	_lab.door_breaching.door_breached.connect(func(_building: Building, portal_id: String, kicker_id: String) -> void:
		breaches.append("%s/%s" % [portal_id, kicker_id]))
	var mate_finished: Array[int] = [-1]
	mate.locomotion.move_finished.connect(func(kind: OrderOutcome.Kind) -> void: mate_finished[0] = kind, CONNECT_ONE_SHOT)
	_move(walker, EAST_ROOM)
	_move(mate, EAST_ROOM + Vector3(0.8, 0, 1.2))
	var counts := {"kick": 0, "mate_wait": 0}
	var observe := func() -> void:
		counts["kick"] += 1 if _lab.door_breaching.is_kicking(walker) or _lab.door_breaching.is_kicking(mate) else 0
		counts["mate_wait"] += 1 if mate.door_hold and not _lab.door_breaching.is_kicking(mate) else 0
	var entering := await _walk(walker, observe)
	for frame in 10 * TICKS:
		if mate_finished[0] >= 0:
			break
		await tree.physics_frame
	var kick_seconds := float(counts["kick"]) / TICKS
	check(_lab.building.door_state("inner") == Building.DoorState.BROKEN and breaches.size() == 1
		and breaches[0].begins_with("inner/"),
		"BLD-07: la puerta interior cae de una patada (%s)" % [breaches])
	check(absf(kick_seconds - DoorBreaching.KICK_SECONDS) <= 0.1,
		"BLD-07: la patada dura %.2f s (%.1f)" % [kick_seconds, DoorBreaching.KICK_SECONDS])
	check(_lab.hearing.heard_count > heard_before and listener.memory.last_contact_tick > heard_tick,
		"BLD-07: el rojo de fuera oye la patada (%d zonas)" % (_lab.hearing.heard_count - heard_before))
	check(not _door_blocks_sight("inner"), "BLD-07: tumbada, se ve a través del marco")
	check(mate_finished[0] == OrderOutcome.Kind.ARRIVED and _lab.building.room_at(mate.global_position) == "east",
		"BLD-07: el compañero espera (%d cuadros) sin atascarse y entra detrás (%s, en %s)" % [counts["mate_wait"],
			OrderOutcome.Kind.find_key(mate_finished[0]) if mate_finished[0] >= 0 else "sin terminar",
			_lab.building.display_name_of(_lab.building.room_at(mate.global_position))])
	check(GroundMath.flat_distance(walker.global_position, EAST_ROOM) <= ARRIVE_TOLERANCE
		and _lab.building.room_at(walker.global_position) == "east",
		"BLD-03: llega a la habitación este (a %.2f m)" % GroundMath.flat_distance(walker.global_position, EAST_ROOM))
	check(entering["rooms"] == ([Building.OUTSIDE, "west", "east"] as Array[String]) and entering["portals"] == (["front", "inner"] as Array[String]),
		"BLD-03: entra por la delantera y pasa por la interior (%s por %s)" % [entering["rooms"], entering["portals"]])
	await _h.wait_physics(5)
	check(_lab.building.is_roof_hidden(), "BLD-05: con un soldado del jugador dentro, el techo no se ve")
	var space := _lab.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(EAST_ROOM + Vector3.UP * 6.0, EAST_ROOM)
	var hit := space.intersect_ray(down)
	check(not hit.is_empty() and hit["position"].y > LabHouse.WALL_HEIGHT,
		"BLD-05: el techo oculto sigue teniendo colisión (rayo detenido a %.2f m)" % (hit["position"].y if not hit.is_empty() else -1.0))
	_move(walker, OUTSIDE_NORTH)
	_move(mate, OUTSIDE_NORTH + Vector3(1.5, 0, 0))
	var leaving := await _walk(walker)
	check(leaving["rooms"] == (["east", Building.OUTSIDE] as Array[String]) and leaving["portals"] == (["back"] as Array[String])
		and _lab.building.door_state("back") == Building.DoorState.BROKEN,
		"BLD-04: sale por la puerta trasera, tumbándola (%s por %s)" % [leaving["rooms"], leaving["portals"]])
	await _walk(mate)
	await _h.wait_physics(5)
	check(not _lab.building.is_roof_hidden(), "BLD-05: sin nadie dentro, el techo vuelve")


func _move(unit: Soldier, to: Vector3) -> void:
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ([unit.entity_id] as Array[String]), to))


## Anda hasta terminar la orden (como mucho 20 s); devuelve las habitaciones por las que pasa y
## el portal más cercano en cada cambio.
func _walk(unit: Soldier, observe: Callable = Callable()) -> Dictionary:
	var building := _lab.building
	var rooms: Array[String] = [building.room_at(unit.global_position)]
	var portals: Array[String] = []
	var last := unit.global_position
	await _h.wait_physics(2)
	for frame in 20 * TICKS:
		await tree.physics_frame
		var room_id := building.room_at(unit.global_position)
		if room_id != rooms[rooms.size() - 1]:
			rooms.append(room_id)
			portals.append(_portal_between(last, unit.global_position))
		last = unit.global_position
		if observe.is_valid():
			observe.call()
		if not unit.locomotion.is_moving and not unit.locomotion.is_braking():
			break
	return {"rooms": rooms, "portals": portals}


## Los cambios de habitación a lo largo de una ruta del navmesh: {to, portal}.
func _crossings(path: PackedVector3Array) -> Array[Dictionary]:
	var building := _lab.building
	var result: Array[Dictionary] = []
	if path.is_empty():
		return result
	var current := building.room_at(path[0])
	var previous := path[0]
	for i in range(1, path.size()):
		var segment := path[i] - path[i - 1]
		var steps := maxi(ceili(segment.length() / SAMPLE_STEP), 1)
		for step in range(1, steps + 1):
			var point := path[i - 1] + segment * (float(step) / steps)
			var room_id := building.room_at(point)
			if room_id != current:
				result.append({"to": room_id, "portal": _portal_between(previous, point)})
				current = room_id
			previous = point
	return result


## El portal por el que se cruza entre dos puntos cercanos: el que queda a menos de medio ancho
## de su centro (a lo largo de la pared) y a menos de un paso de la pared. Vacío si ninguno.
func _portal_between(from: Vector3, to: Vector3) -> String:
	var building := _lab.building
	var middle := (from + to) * 0.5
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		var offset := building.to_local(middle) - portal.center
		var across := absf(offset.dot(portal.normal))
		var along := absf(offset.dot(Vector3.UP.cross(portal.normal)))
		if across <= 0.5 and along <= portal.width * 0.5:
			return portal_id
	return ""
