extends TestSuite

## JUG-308 (D622): entrada de la bodega.
## - CE-1: 40 semillas: salen los dos tipos y los remates; el cuello es angosto, baja hasta el suelo y deja altura de paso.
## - CE-2: ya construida: el techo está donde dice la medida y la tierra tapa toda la bóveda, sin huecos.
## - CE-4: doce bodegas a distintas alturas y giros, cuatro en una ladera (la puerta, a ras del suelo de delante): a todas se llega hasta la bóveda por la navegación.
## - CE-3: en la partida: la tierra lleva el suelo del mapa y se oculta al mirar la bóveda; un soldado abre la puerta del
##   frente, baja a la bóveda, y otro sube al montículo.
## - CE-5 (JUG-309): clic derecho en la puerta, en el techo del cuello y en la loma: bajan a la bóveda; el menú también.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const TEST_ID: String = "prueba_bodega"
const FRONT_SEED: int = 1
const NECK_SEED: int = 0


func run() -> void:
	_check_shapes()
	await _check_built()
	await _check_reach()
	await _check_play()
	await _check_orders()


func _check_shapes() -> void:
	var problems: Array[String] = []
	var fronts := 0
	var tops: Dictionary = {}
	for k in 40:
		var layout := CellarGenerator.create(k)
		var spec := layout.cellar
		var stair := layout.stairs[0]
		fronts += 1 if spec.front else 0
		tops[spec.top_style] = true
		var lowest := INF
		for n in 40:
			var z := lerpf(spec.behind_front(), spec.end_z, n / 39.0)
			var step := -maxf(z - stair.top_z, 0.0) * HouseGenerator.FLOOR_HEIGHT / CellarGenerator.CELLAR_STAIR_RUN
			lowest = minf(lowest, spec.roof_under(z) - step)
		var passage := 9.0
		for furniture in layout.furniture:
			if furniture.furniture_id == "Barrels":
				passage = furniture.center.x - furniture.size.x * 0.5 - stair.x1
		if passage < CellarGenerator.FOOT_PASSAGE - 0.03 or lowest < 2.0 or spec.neck.size.x > 1.8 or spec.roof_top(spec.end_z) > 0.25 or spec.shoulder(0.0) > 2.7:
			problems.append("%d: paso %.2f, ancho %.2f, atrás %.2f" % [k, lowest, spec.neck.size.x, spec.roof_top(spec.end_z)])
	check(problems.is_empty() and fronts >= 6 and fronts <= 24 and tops.size() == 4,
		"CE-1: %d con frente de 40, remates %s; problemas %s" % [fronts, tops.keys(), problems])


func _check_built() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	await tree.process_frame
	var problems: Array[String] = []
	var slowest := 0
	for k in [0, FRONT_SEED, 3, 5]:
		var region := Node3D.new()
		region.position = Vector3(k * 30.0, 40.0, 900.0)
		world.add_child(region)
		var builder := HouseBuilder.new()
		builder.layout = CellarGenerator.create(k)
		builder.region = region
		builder.prefix = "CE%d_" % k
		builder.gameplay = false
		builder.foundation_depth = 0.3
		var start := Time.get_ticks_usec()
		var building := builder.build(region, "CE%d" % k, Transform3D.IDENTITY)
		slowest = maxi(slowest, Time.get_ticks_usec() - start)
		await tree.physics_frame
		await tree.physics_frame
		var spec := builder.layout.cellar
		var space := world.get_world_3d().direct_space_state
		var floor_y := building.global_position.y + HouseGenerator.FLOOR_HEIGHT
		var x := spec.neck.get_center().x
		for z: float in [spec.behind_front() + 0.3, spec.bend_z + 0.8, spec.end_z - 0.2]:
			var from := building.to_global(Vector3(x, HouseGenerator.FLOOR_HEIGHT + spec.roof_under(z) - 0.15, z))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 3.0))
			if hit.is_empty() or absf(float(hit["position"].y) - floor_y - spec.roof_under(z)) > 0.05:
				problems.append("%d: techo en z %.2f" % [k, z])
		var holes := 0
		for ix in 21:
			for iz in 31:
				var local := Vector3(lerpf(-spec.half.x + 0.05, spec.half.x - 0.05, ix / 20.0), 8.0, lerpf(-spec.half.y + 0.05, spec.half.y - 0.05, iz / 30.0))
				var top := building.to_global(local)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 12.0))
				holes += 1 if hit.is_empty() or float(hit["position"].y) < floor_y - 0.01 else 0
		if holes > 0:
			problems.append("%d: %d huecos en la tierra" % [k, holes])
		builder.free_all()
	check(problems.is_empty(), "CE-2: techo y tierra en su sitio %s; la más lenta se arma en %.1f ms" % [problems, slowest / 1000.0])
	world.queue_free()
	await tree.process_frame


func _check_reach() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, -50), 0.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	for ix in map.side():
		for iz in map.side():
			map.set_height(ix, iz, clampf(iz - 64.0 - 14.0, 0.0, 26.0) * 0.22)
	var hanging: Array[String] = []
	var items: Array[MapData.MapObject] = []
	for k in 12:
		var at := Vector3((k % 4 - 1.5) * 24.0, 0, (k / 4 - 1) * 26.0)
		var item := map.add_object("cellar", at, [0.0, 90.0, 180.0, 37.0, 0.0, 90.0, 180.0, -90.0, 0.0, 90.0, 180.0, -90.0][k], {"seed": k})
		# De a 2 cm: todas las posiciones respecto de las celdas de altura de la navegación.
		item.y = MapObjectBuilder.auto_base_height(map, item) + (k - 6) * 0.02
		items.append(item)
		var neck := MapObjectBuilder.layout_of(item).cellar.neck
		var door := Vector3(neck.get_center().x, 0, neck.position.y - 0.3)
		var step := MapObjectBuilder.floor_level(map, item) - map.height_at(at + Basis(Vector3.UP, deg_to_rad(item.yaw_degrees)) * door)
		if step < -0.1 or step > 0.45:
			hanging.append("%d: %.2f m" % [k, step])
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var nav := lab.navigation_region.get_navigation_map()
	var unreachable: Array[String] = []
	for item in items:
		var layout := MapObjectBuilder.layout_of(item)
		var building := MapObjectBuilder.building_of(lab.find_child(item.object_id, true, false))
		for candidate in lab.dispatcher.buildings:
			building = candidate if candidate.building_id == item.object_id else building
		var goal := building.to_global(Vector3(layout.stairs[0].x1 + 0.9, 0.0, 0.0))
		var snapped := NavigationServer3D.map_get_closest_point(nav, goal)
		if absf(snapped.y - goal.y) > 0.6 or not FormationPlanner.is_reachable(nav, lab.player_units[0].global_position, snapped):
			unreachable.append("%d (y %.2f, giro %d)" % [int(item.params["seed"]), item.y, roundi(item.yaw_degrees)])
	check(unreachable.is_empty() and hanging.is_empty(), "CE-4: bóvedas a las que no se llega: %s; puertas lejos del suelo: %s" % [unreachable, hanging])
	await h.dispose()
	MapLab.map_path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MapData.path_for(TEST_ID)))


func _check_play() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, -14), 0.0, 2)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	var item := map.add_object("cellar", Vector3.ZERO, 0.0, {"seed": FRONT_SEED})
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var building: Building = null
	for candidate in lab.dispatcher.buildings:
		if candidate.building_id == item.object_id:
			building = candidate
	var spec := CellarGenerator.create(FRONT_SEED).cellar
	var skins := lab.find_children("Earth", "MeshInstance3D", true, false)
	for frame in 40:
		await tree.process_frame
	var dressed := skins.size() == 2 and skins.all(func(node: Node) -> bool: return (node as MeshInstance3D).material_override == lab.terrain.skin_material())
	building.set_view_level(0)
	var hidden := skins.all(func(node: Node) -> bool: return not (node as MeshInstance3D).visible)
	building.set_view_level(1)
	var closed := building.door_state("front") == Building.DoorState.CLOSED
	var diver := lab.player_units[0]
	var climber := lab.player_units[1]
	var top := building.to_global(Vector3(spec.half.x - 1.0, HouseGenerator.FLOOR_HEIGHT, 1.0))
	top.y += spec.mound_at(spec.half.x - 1.0, 1.0)
	lab.dispatcher.submit(h.command(Command.Kind.MOVE, [climber.entity_id] as Array[String], top))
	var climbed := false
	for frame in 25 * SimulationClock.TICKS_PER_SECOND:
		await tree.physics_frame
		if GroundMath.flat_distance(climber.global_position, top) < 1.2 and not climber.locomotion.is_moving:
			climbed = absf(climber.global_position.y - top.y) < 0.35
			break
	var height := climber.global_position.y
	var goal := building.to_global(Vector3(0.4, 0.0, 0.5))
	lab.dispatcher.submit(h.command(Command.Kind.MOVE, [diver.entity_id] as Array[String], goal))
	var inside := false
	for frame in 60 * SimulationClock.TICKS_PER_SECOND:
		await tree.physics_frame
		if building.room_at(diver.global_position) == "L0_cellar" and absf(diver.global_position.y - building.global_position.y) < 0.5:
			inside = true
			break
	check(dressed and hidden and closed and climbed and inside,
		"CE-3: tierra con el suelo del mapa %s, se oculta %s; puerta cerrada %s, baja a la bóveda %s; sube al montículo %s (a %.2f m, la tierra a %.2f)" % [
			dressed, hidden, closed, inside, climbed, height, top.y])
	await h.dispose()
	MapLab.map_path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MapData.path_for(TEST_ID)))


func _check_orders() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, -14), 0.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	map.add_object("cellar", Vector3.ZERO, 0.0, {"seed": NECK_SEED})
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var building := lab.dispatcher.buildings[0]
	var spec := CellarGenerator.create(NECK_SEED).cellar
	var camera := lab.tactical_camera.camera
	var results: Array[String] = []
	var spots := {
		"puerta": Vector3(spec.neck.get_center().x, 3.9, spec.neck.position.y),
		"techo": Vector3(spec.neck.get_center().x, 3.0 + spec.roof_top(spec.bend_z + 0.5), spec.bend_z + 0.5),
		"loma": Vector3(spec.half.x - 1.2, 3.0 + spec.mound_at(spec.half.x - 1.2, 1.0), 1.0),
	}
	var unit := lab.player_units[0]
	var home := unit.global_position
	for label: String in spots:
		lab.selection.select_squad(lab.squads.squad_of(unit.entity_id), false)
		var at: Vector3 = building.to_global(spots[label])
		lab.tactical_camera.process_mode = Node.PROCESS_MODE_DISABLED
		# La cámara táctica mira por debajo del centro: así el punto queda en medio, fuera de las barras.
		camera.look_at_from_position(at + Vector3(2.0, 9.0, -11.0), at + Vector3.UP * 4.0)
		await tree.process_frame
		await tree.physics_frame
		h.click(h.screen_of(at), false, MOUSE_BUTTON_RIGHT)
		var inside := false
		for frame in 45 * SimulationClock.TICKS_PER_SECOND:
			await tree.physics_frame
			if building.room_at(unit.global_position) == "L0_cellar" and unit.global_position.y < building.global_position.y + 0.5:
				inside = true
				break
		if not inside:
			results.append("%s (%s)" % [label, unit.global_position - building.global_position])
		lab.dispatcher.submit(h.command(Command.Kind.MOVE, [unit.entity_id] as Array[String], home))
		for frame in 45 * SimulationClock.TICKS_PER_SECOND:
			await tree.physics_frame
			if GroundMath.flat_distance(unit.global_position, home) < 3.0:
				break
	var menu := CommandInput.entry_target(building, building.to_global(spots["puerta"]))
	var clicked := SelectionController.building_at_hit(lab.dispatcher.buildings, {"position": building.to_global(spots["loma"]), "normal": Vector3.UP})
	check(results.is_empty() and building.room_at(menu + Vector3.UP * 0.2) == "L0_cellar" and clicked == building,
		"CE-5: clics que no llevan a la bóveda: %s; el menú manda a %s" % [results, building.room_at(menu + Vector3.UP * 0.2)])
	await h.dispose()
	MapLab.map_path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MapData.path_for(TEST_ID)))
