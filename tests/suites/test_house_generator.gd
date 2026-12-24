extends TestSuite

## JUG-074 (D262): casas generadas por semilla (HouseGenerator, LabProcedural).
## - HG-01: la misma semilla da la misma casa; semillas distintas, casas distintas.
## - HG-02: en SEEDS semillas, todas válidas (Building.validate) y desde la puerta de entrada se
##   llega por el grafo a todas las habitaciones de todas las plantas.
## - HG-03: varían de verdad: 1, 2 y 3 plantas, los cuatro giros, pasillo pegado a un lado y
##   centrado, escalera en las dos paredes y en los dos sentidos, puertas cerradas.
## - HG-04: construidas en el laboratorio (LAB_SEEDS), se llega andando (navmesh) desde fuera a un
##   punto de cada habitación, y la vista por plantas tiene tantas plantas como la casa.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const SEEDS: int = 200
const LAB_SEEDS: Array[int] = [1, 7, 23, 42, 101, 2026, 31337, 777]

var _h: LabHarness


func run() -> void:
	_check_determinism()
	_check_many()
	_h = LabHarness.new(tree, SCENE)
	for house_seed in LAB_SEEDS:
		LabProcedural.house_seed = house_seed
		var lab := await _h.open() as LabProcedural
		_check_walkable(lab)
		await _h.close_lab()
	await _h.dispose()
	LabProcedural.house_seed = -1


func _check_determinism() -> void:
	var a := HouseGenerator.generate(12345)
	var b := HouseGenerator.generate(12345)
	var c := HouseGenerator.generate(54321)
	check(a != null and b != null and c != null and a.describe() == b.describe() and a.walls.size() == b.walls.size()
			and a.describe() != c.describe(),
		"HG-01: misma semilla, misma casa (%s); otra semilla, otra (%s)" % [a.describe() if a else "-", c.describe() if c else "-"])


## Casa (sin cuerpos) de `layout`, para mirar su grafo.
static func _graph(layout: HouseGenerator.HouseLayout) -> Building:
	var building := Building.new()
	building.building_id = "BLD-GEN-%d" % layout.house_seed
	for room in layout.rooms:
		building.add_room(room.room_id, room.display_name, AABB(Vector3(room.rect.position.x, room.level * HouseGenerator.FLOOR_HEIGHT,
			room.rect.position.y), Vector3(room.rect.size.x, room.height, room.rect.size.y)), room.level)
	for portal in layout.portals:
		building.add_portal(portal.portal_id, portal.kind, portal.center, portal.normal, HouseGenerator.DOOR_WIDTH,
			HouseGenerator.DOOR_HEIGHT)
	for stair in layout.stairs:
		var bottom := Vector3(stair.center_x(), stair.level * HouseGenerator.FLOOR_HEIGHT, stair.foot_z)
		building.add_stairs(stair.portal_id, bottom, Vector3(stair.center_x(), bottom.y + HouseGenerator.FLOOR_HEIGHT, stair.top_z),
			stair.x1 - stair.x0)
	for window in layout.windows:
		building.add_window(window.window_id, window.center, window.normal, HouseGenerator.WINDOW_WIDTH,
			HouseGenerator.WINDOW_SILL, HouseGenerator.WINDOW_TOP)
	building.rebuild_graph()
	return building


func _check_many() -> void:
	var invalid: Array[String] = []
	var unreachable: Array[String] = []
	var floors := {}
	var yaws := {}
	var hall := {}
	var stair_kinds := {}
	var closed := 0
	for house_seed in SEEDS:
		var layout := HouseGenerator.generate(house_seed)
		if layout == null:
			invalid.append("%d: sin casa" % house_seed)
			continue
		var building := _graph(layout)
		var problems := building.validate()
		if not problems.is_empty():
			invalid.append("%d: %s" % [house_seed, problems])
		for room_id in building.room_ids():
			if not building.connects(Building.OUTSIDE, room_id):
				unreachable.append("%d:%s" % [house_seed, room_id])
		floors[layout.floors] = true
		yaws[roundi(layout.yaw_degrees)] = true
		var against := layout.hall_x0 <= -layout.half_x + 0.01 or layout.hall_x1 >= layout.half_x - 0.01
		hall["lado" if against else "centro"] = true
		for stair in layout.stairs:
			stair_kinds["%d/%s" % [stair.side, "n" if stair.top_z > stair.foot_z else "s"]] = true
		for portal in layout.portals:
			closed += 1 if portal.closed else 0
		building.free()
	check(invalid.is_empty() and unreachable.is_empty(),
		"HG-02: %d semillas: inválidas %s; habitaciones sin camino %s" % [SEEDS, invalid.slice(0, 5), unreachable.slice(0, 8)])
	check(floors.size() == 3 and yaws.size() == 4 and hall.size() == 2 and stair_kinds.size() == 4 and closed > 0,
		"HG-03: plantas %s, giros %s, pasillo %s, escaleras %s, %d puertas cerradas" % [floors.keys(), yaws.keys(), hall.keys(),
			stair_kinds.keys(), closed])


func _check_walkable(lab: LabProcedural) -> void:
	var building := lab.building
	var map := lab.navigation_region.get_navigation_map()
	var start := NavigationServer3D.map_get_closest_point(map, lab.outside_front(4.0))
	var missing: Array[String] = []
	for room_id in building.room_ids():
		var room := building.room(room_id)
		var point := _floor_point(lab, room_id)
		if is_nan(point.x):
			missing.append("%s (sin navmesh)" % room_id)
			continue
		if not FormationPlanner.is_reachable(map, start, point):
			var doors: Array[String] = []
			for portal_id in building.portals_of(room_id):
				var portal := building.portal(portal_id)
				var portal_mid := building.portal_center(portal_id)
				doors.append("%s %s%s %s" % [portal_id, Building.PortalKind.keys()[portal.kind],
					" cerrada" if building.door_state(portal_id) == Building.DoorState.CLOSED else "",
					"llega" if FormationPlanner.is_reachable(map, start, NavigationServer3D.map_get_closest_point(map, portal_mid)) else "no llega"])
			missing.append("%s [%s]" % [room_id, ", ".join(doors)])
	check(missing.is_empty() and lab.floor_panel.button_of(building.top_level()) != null
			and building.top_level() == lab.layout.floors - 1,
		"HG-04: %s: se llega andando a todas las habitaciones (faltan %s); %d plantas en la vista" % [
			lab.layout.describe(), missing, building.top_level() + 1])


## Un punto del navmesh en el suelo de la habitación (no encima de un mueble), el más cercano a su
## centro de una rejilla de muestras; NAN si no hay.
static func _floor_point(lab: LabProcedural, room_id: String) -> Vector3:
	var building := lab.building
	var map := lab.navigation_region.get_navigation_map()
	var bounds := building.room(room_id).bounds
	var floor_y := bounds.position.y
	var best := Vector3(NAN, NAN, NAN)
	var best_distance := INF
	for ix in 5:
		for iz in 5:
			var local := Vector3(bounds.position.x + bounds.size.x * (ix + 0.5) / 5.0, floor_y,
				bounds.position.z + bounds.size.z * (iz + 0.5) / 5.0)
			var point := NavigationServer3D.map_get_closest_point(map, building.to_global(local))
			if building.room_at(point) != room_id or absf(building.to_local(point).y - floor_y) > 0.35:
				continue
			var distance := local.distance_to(bounds.get_center() - Vector3(0, bounds.size.y * 0.5, 0))
			if distance < best_distance:
				best_distance = distance
				best = point
	return best
