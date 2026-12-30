extends TestSuite

## JUG-333: montículos de escombro.
## - RP-1: lo vertido al pie de una pared queda más alto contra ella que lejos y no pasa al otro lado.
## - RP-2: si la pared desaparece, se achata y pasa al otro lado; el volumen no cambia.
## - RP-3: delante de una puerta no pasa de la altura de paso.
## - RP-4: si se rompe el piso de arriba, su montículo cae a la planta de abajo.
## - RP-5: se guarda con el campo y vuelve igual.
## - RP-7: con un soldado encima, la caja espera sin pedir rutas de nuevo.
## - RP-8: al salir de la casa, el montículo tapa el borde del piso.
## - RP-9: un impacto directo abre el piso, menos bajo las paredes en pie; se ve la tierra, se puede cruzar y se guarda.
## - RP-10: el borde de cemento de la terraza (casa en L) se rompe con un impacto encima o al lado, y la tierra llega al terreno;
##   con la pared en pie, uno de afuera no rompe adentro.
## - RP-6: una explosión deja montículo y menos trozos sueltos que antes; las cajas de colisión no encierran a un soldado.

var world: Node3D
var service: StructureService
var house: DestructibleStructure


func run() -> void:
	world = Node3D.new()
	tree.root.add_child(world)
	await tree.process_frame
	service = StructureService.new()
	world.add_child(service)
	service.setup(null, world)
	_ground()
	house = _house(Vector3(1700, 0, 1700), "RP_")
	for k in 3:
		await tree.physics_frame
	await _check_wall()
	await _check_door()
	await _check_upper()
	_check_save()
	await _check_blast()
	await _check_soldier()
	await _check_ledge()
	await _check_floor()
	await _check_border()
	world.queue_free()
	await tree.process_frame


func _ground() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	body.add_child(shape)
	world.add_child(body)
	body.global_position = Vector3(1700, -0.55, 1700)


func _house(at: Vector3, prefix: String) -> DestructibleStructure:
	var builder := HouseBuilder.new()
	builder.layout = UkrainianHouseGenerator.create(4, 2, "square")
	var region := Node3D.new()
	world.add_child(region)
	region.position = at
	builder.region = region
	builder.prefix = prefix
	builder.gameplay = false
	builder.build(world, prefix, region.global_transform)
	return service.add_built_house(builder)


func _wait() -> void:
	for k in 900:
		await tree.physics_frame
		# Sin ventana los pasos van mucho más rápido que el hilo del cálculo.
		for pile in service.piles.all():
			if pile._task >= 0:
				OS.delay_msec(4)
		if k > 30 and service.piles.is_idle() and service.is_settled():
			return


func _look() -> DebrisLook:
	return DebrisLook.new(DebrisLook.Kind.BRICK, Color(0.6, 0.3, 0.2), Color(0.6, 0.3, 0.2))


func _pile(level: int) -> RubblePile:
	return service.piles.piles[house][level]


func _height(pile: RubblePile, at: Vector3) -> float:
	return pile.heights[pile.cell_at(at)]


## Paño entero de fachada de la planta baja, con la cara hacia −z o +z, lejos de puertas.
func _panel() -> int:
	var graph := house.graph
	for i in graph.element_count():
		var box := graph.world_box(i)
		if graph.kinds[i] != StructureGraph.Kind.WALL or box.position.y > 0.1 or box.size.z > 0.4 or box.size.x < 1.2:
			continue
		if absf(box.get_center().z) < service._bounds(house).size.z * 0.35:
			continue
		var clear := true
		for id in house.building.portal_ids():
			clear = clear and house.building.portal(id).center.distance_to(box.get_center()) > 2.2
		if clear:
			return i
	return -1


func _check_wall() -> void:
	var i := _panel()
	check(i >= 0, "RP-1: hay un paño de fachada para probar")
	if i < 0:
		return
	var box := house.graph.world_box(i)
	var out := signf(box.get_center().z)
	var face := Vector3(box.get_center().x, 0.0, box.get_center().z + out * box.size.z * 0.5)
	service.piles.pour(house, face + Vector3(0, 0.5, out * 0.3), 2.0, _look(), 1800.0)
	await _wait()
	var pile := _pile(0)
	var close := _height(pile, face + Vector3(0, 0, out * 0.15))
	var middle := _height(pile, face + Vector3(0, 0, out * 0.75))
	var far := _height(pile, face + Vector3(0, 0, out * 2.2))
	var inside := _height(pile, face - Vector3(0, 0, out * (box.size.z + 0.2)))
	check(close > 0.4 and close > middle + 0.15 and middle > far and inside == 0.0,
		"RP-1: alto %.2f contra la pared, %.2f a 75 cm, %.2f a 2,2 m; %.2f al otro lado" % [close, middle, far, inside])
	var before := pile.volume()
	check(absf(before - pile.volume_in) < 0.02 and pile.solids.size() > 0, "RP-1: queda todo lo vertido (%.2f de %.2f m³), %d cajas" % [before, pile.volume_in, pile.solids.size()])
	var gone := PackedInt32Array()
	for k in house.graph.element_count():
		var other := house.graph.world_box(k)
		if absf(other.get_center().z - box.get_center().z) < 0.4 and other.position.y < 1.5 and house.graph.kinds[k] != StructureGraph.Kind.SLAB:
			gone.append(k)
	var saved := house.graph.alive.duplicate()
	for k in gone:
		house.graph.alive[k] = 0
		house._wake(k)
		house._drop_body(k)
		service.piles.disturb(house, house.global_transform * house.graph.world_box(k))
	await _wait()
	check(_height(pile, face + Vector3(0, 0, out * 0.15)) < close - 0.05 and _height(pile, face - Vector3(0, 0, out * (box.size.z * 0.5))) > 0.02,
		"RP-2: sin pared baja de %.2f a %.2f y pasa al otro lado" % [close, _height(pile, face + Vector3(0, 0, out * 0.15))])
	check(absf(pile.volume() - before) < 0.02, "RP-2: mismo volumen (%.2f, %.2f)" % [before, pile.volume()])
	house.graph.alive = saved


func _check_door() -> void:
	var building := house.building
	for id in building.portal_ids():
		var portal := building.portal(id)
		if portal.kind == Building.PortalKind.STAIRS or portal.center.y > 1.6 or not portal.sides.has(Building.OUTSIDE):
			continue
		service.piles.pour(house, Vector3(portal.center.x, 0.3, portal.center.z) + portal.normal * 0.35, 1.6, _look(), 1800.0)
		await _wait()
		var pile := _pile(0)
		var most := 0.0
		for k in 5:
			most = maxf(most, _height(pile, Vector3(portal.center.x, 0, portal.center.z) + portal.normal * (k * 0.2 - 0.4)))
		check(most > 0.03 and most < RubblePile.DOOR_HEIGHT + 0.06, "RP-3: %.2f m en la puerta %s" % [most, id])
		return
	check(false, "RP-3: la casa tiene puerta a la calle")


func _check_upper() -> void:
	var graph := house.graph
	var slab := -1
	for i in graph.element_count():
		if graph.kinds[i] == StructureGraph.Kind.SLAB and graph.world_box(i).size.x > 1.2 and graph.world_box(i).size.z > 1.2 \
				and graph.world_box(i).get_center().length() < 5.0:
			slab = i
			break
	var center := graph.world_box(slab).get_center()
	var below := _pile(0).volume() if service.piles.piles[house].has(0) else 0.0
	service.piles.pour(house, Vector3(center.x, HouseGenerator.FLOOR_HEIGHT + 0.4, center.z), 0.25, _look(), 1800.0)
	await _wait()
	var upper := _pile(1)
	var held := upper.volume()
	var load := 0.0
	for i: int in upper._loads:
		load += float(upper._loads[i])
	check(held > 0.15 and load > 50.0, "RP-4: %.2f m³ arriba, %.0f kg sobre las losas" % [held, load])
	for i in graph.element_count():
		if graph.kinds[i] == StructureGraph.Kind.SLAB:
			graph.alive[i] = 0
			house._wake(i)
			house._drop_body(i)
			service.piles.disturb(house, house.global_transform * graph.world_box(i))
	await _wait()
	var total := upper.volume() + _pile(0).volume()
	check(upper.volume() < 0.02 and absf(total - held - below) < 0.05,
		"RP-4: sin piso queda %.2f arriba y %.2f abajo (antes %.2f)" % [upper.volume(), _pile(0).volume(), below])


func _check_save() -> void:
	var data: Dictionary = JSON.parse_string(JSON.stringify(service.capture_field()))
	var entry: Dictionary = data["houses"][str(house.name)]
	var other := RubblePile.new()
	house.add_child(other)
	other.setup(service, house, 0)
	other.restore((entry["piles"] as Array)[0])
	check(absf(other.volume_in - _pile(0).volume()) < 0.05 and not other.mix.is_empty(), "RP-5: guardado %.2f m³, vuelve %.2f" % [_pile(0).volume(), other.volume_in])
	other.restore({"level": 0, "grid": [3, 3], "cells": "AAAA", "mix": "x"})
	other.restore({"level": 0, "grid": [other.nx, other.nz], "cells": "AAAA", "mix": [[99, 1, 2], 7]})
	check(other.mix.size() == 1, "RP-5: datos rotos, ignorados")
	other.queue_free()


func _raised(at: Vector3, prefix: String, up: float = 0.45, type: String = "square") -> DestructibleStructure:
	var builder := HouseBuilder.new()
	builder.layout = UkrainianHouseGenerator.create(4, 1, type)
	_terrace = builder.layout.terrace_entry
	var region := Node3D.new()
	world.add_child(region)
	region.position = at + Vector3(0, up, 0)
	builder.region = region
	builder.prefix = prefix
	builder.gameplay = false
	builder.foundation_depth = up + 0.35
	builder.build(world, prefix, region.global_transform)
	return service.add_built_house(builder)


var _terrace := Vector3.INF


func _opened(ground: HouseFloor) -> void:
	for k in 240:
		await tree.physics_frame
		if k > 16 and not service._open_floors.has(ground.structure):
			return


func _check_border() -> void:
	for outside: float in [-0.5, 0.6]:
		var target := _raised(Vector3(1820 + outside * 40.0, 0, 1820), "RPB%d_" % int(outside * 10.0 + 10.0), 0.45, "l_shape")
		var ground := service.floor_of(target)
		var frame := target.global_transform
		var at := Vector3(_terrace.x + 1.8, 0.0, -ground.half.y - outside)
		service.strike_floor(frame * (at + Vector3(0, 0.1 if outside < 0.0 else -0.4, 0)), 2.6, 1.0)
		await _opened(ground)
		var gone := 0
		var worst := 0.0
		var measured := 0
		for x in ground.nx:
			if ground.broken[x] == 0:
				continue
			gone += 1
			var px := (x + 0.5) * ground.step.x - ground.half.x
			var from := frame * Vector3(px, 0.6, -ground.half.y + 0.03)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, 1))
			# Los escalones de la terraza se rompen aparte (HouseProps), con la onda.
			if not hit.is_empty() and str((hit["collider"] as Node).name).contains("Steps"):
				continue
			measured += 1
			worst = maxf(worst, absf((hit["position"] as Vector3).y) if not hit.is_empty() else INF)
		check(gone >= 4 and measured >= 2 and worst < 0.08, "RP-10: impacto a %.1f m del borde: %d celdas del borde rotas, la tierra a %.2f m del terreno" % [outside, gone, worst])
	var closed := _raised(Vector3(1900, 0, 1820), "RPW_")
	var floor_ := service.floor_of(closed)
	service.strike_floor(closed.global_transform * Vector3(floor_.half.x + 0.5, -0.4, 0), 2.6, 1.0)
	await _opened(floor_)
	check(floor_.craters.size() == 1 and floor_.broken.count(1) == 0, "RP-10: con la pared en pie, un impacto afuera no rompe el piso (%d celdas)" % floor_.broken.count(1))


func _check_ledge() -> void:
	house = _raised(Vector3(1820, 0, 1700), "RPL_")
	for k in 3:
		await tree.physics_frame
	var box := house.graph.world_box(_panel())
	var out := signf(box.get_center().z)
	for k in house.graph.element_count():
		var other := house.graph.world_box(k)
		if absf(other.get_center().z - box.get_center().z) < 0.4 and other.position.y < 1.5:
			house.graph.alive[k] = 0
			house._wake(k)
			house._drop_body(k)
	var edge := Vector3(box.get_center().x, 0.0, box.get_center().z + out * box.size.z * 0.5)
	service.piles.pour(house, edge - Vector3(0, -0.4, out * 0.5), 1.2, _look(), 1800.0)
	await _wait()
	var pile := _pile(0)
	var lowest := INF
	var outside := 0
	for k in 7:
		var cell := pile.cell_at(edge + Vector3((k - 3) * 0.25, 0, out * 0.13))
		# Solo donde el escombro sale: en los costados, sin nada adentro, no hay borde que tapar.
		var inner := pile.cell_at(edge + Vector3((k - 3) * 0.25, 0, -out * 0.12))
		if pile.floors[cell] < -0.2 and pile.heights[inner] > 0.04:
			outside += 1
			lowest = minf(lowest, pile.floors[cell] + pile._drawn[cell])
	var previous := INF
	var smooth := true
	for k in 5:
		var cell := pile.cell_at(edge + Vector3(0, 0, out * (0.13 + k * 0.25)))
		var surface := pile.floors[cell] + pile._drawn[cell]
		smooth = smooth and (k == 0 or previous - surface < 0.3)
		previous = surface
	check(outside > 3 and lowest > 0.05 and smooth, "RP-8: afuera, junto al borde, el montículo llega a %.2f m sobre el piso (%d celdas) y baja parejo" % [lowest, outside])


func _check_floor() -> void:
	var target := _raised(Vector3(1820, 0, 1760), "RPF_", 1.6)
	var ground := service.floor_of(target)
	var frame := target.global_transform
	var room := frame.affine_inverse() * target.building.room_floor(target.building.room_ids()[0])
	check(ground != null and not service.strike_floor(frame * (room + Vector3(0, 2.0, 0)), 2.6, 1.0) and not service.strike_floor(frame * room, 0.4, 0.1),
		"RP-9: un estallido alto o un proyectil chico no abren el piso")
	# Con la explosión que rompe la casa a la vez: el piso espera a que termine (más pasos que FLOOR_WAIT).
	for k in 12:
		service.queue_blast(frame * (room + Vector3(0, 0.2, 0)), 6.0)
	service.strike_floor(frame * (room + Vector3(0, 0.2, 0)), 2.6, 1.0)
	var waited := 0
	while ground.broken.count(1) == 0 and waited < 240:
		waited += 1
		await tree.physics_frame
	check(waited > StructureService.FLOOR_WAIT + 1 and waited < 240, "RP-9: mientras la casa se rompe el piso espera, y después se abre (%d pasos)" % waited)
	for k in 1:
		await tree.physics_frame
	# Otro en el mismo lugar mientras se abre: no lo deja a medias.
	service.strike_floor(frame * (room + Vector3(0, 0.2, 0)), 2.6, 1.0)
	for k in 240:
		await tree.physics_frame
		if k > 16 and not service._open_floors.has(target):
			break
	var open := 0
	var under_wall := 0
	var solid := ground._standing()
	for k in ground.broken.size():
		open += ground.broken[k]
		under_wall += ground.broken[k] * solid[k]
	var space := world.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(frame * (room + Vector3(0, 0.5, 0)), frame * (room + Vector3(0, -2.0, 0)), 1))
	var deep := (frame.affine_inverse() * (hit.get("position", frame * room) as Vector3)).y
	check(open > 25 and under_wall == 0 and deep < -0.4 and absf(deep - ground.height_at(room.x, room.z)) < 0.12,
		"RP-9: %d celdas abiertas (%d bajo paredes), tierra a %.2f m" % [open, under_wall, deep])
	# Se puede cruzar.
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.cell_size = 0.1
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.3
	mesh.agent_height = 1.7
	mesh.agent_max_climb = 0.3
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, ground._body.get_parent())
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, 0.1)
	NavigationServer3D.map_set_cell_height(map, 0.1)
	NavigationServer3D.map_set_active(map, true)
	NavigationServer3D.map_set_use_async_iterations(map, false)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	NavigationServer3D.map_force_update(map)
	for k in 60:
		if NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, -3)).z < -2.0:
			break
		await tree.physics_frame
	var bottom := room + Vector3(0, deep, 0)
	# El horneado queda en el marco de la región de la casa.
	var to_region := (ground._body.get_parent() as Node3D).global_transform.affine_inverse()
	var door := to_region * target.building.portal_center(target.building.portal_ids()[0])
	var goal := to_region * (frame * bottom)
	var path := NavigationServer3D.map_get_path(map, door, goal, true)
	var missed := Vector2(path[-1].x - goal.x, path[-1].z - goal.z).length() if not path.is_empty() else INF
	check(missed < 0.3, "RP-9: hay camino desde la puerta hasta el fondo del cráter (a %.2f m)" % missed)
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)
	var data: Variant = JSON.parse_string(JSON.stringify(service.capture_field()))["houses"][str(target.name)]["floor"]
	var again := HouseFloor.new()
	again._body = ground._body
	again.half = ground.half
	check(again.restore(data) and again.craters.size() == 2 and not HouseFloor.new().restore("x"),
		"RP-9: el cráter del piso se guarda y vuelve")


## Con un soldado encima, esa caja espera sin rehacer nada; cuando se va, aparece.
func _check_soldier() -> void:
	var target := _house(Vector3(1760, 0, 1700), "RPS_")
	var box := service._bounds(target)
	var at := Vector3(box.position.x - 0.45, 0.4, 0.0)
	var soldier := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	(shape.shape as CapsuleShape3D).radius = 0.3
	(shape.shape as CapsuleShape3D).height = 1.7
	soldier.add_child(shape)
	soldier.collision_layer = StructureService.SOLDIER_LAYER
	world.add_child(soldier)
	soldier.global_position = target.global_transform * (at + Vector3(0, 0.5, 0))
	service.piles.pour(target, at, 2.5, _look(), 1800.0)
	await _wait()
	var pile: RubblePile = service.piles.piles[target][0]
	for k in 10:
		await tree.physics_frame
	var bakes := [0]
	service.navigation_dirty.connect(func() -> void: bakes[0] += 1)
	var held := pile._held.size()
	for k in 90:
		await tree.physics_frame
	var idle: int = bakes[0]
	soldier.global_position.y += 60.0
	for k in 60:
		await tree.physics_frame
	check(held > 0 and idle == 0 and pile._held.is_empty() and bakes[0] == 1,
		"RP-7: %d cajas esperan al soldado sin pedir rutas (%d); al irse aparecen (%d aviso)" % [held, idle, bakes[0]])


func _check_blast() -> void:
	var loose := {}
	var fragments := {}
	var soldier := CharacterBody3D.new()
	for on: bool in [false, true]:
		RubblePiles.enabled = on
		seed(5)
		var target := _house(Vector3(1700, 0, 1760 if on else 1820), "RP%d_" % int(on))
		var box := service._bounds(target)
		var front := target.global_transform * Vector3(-1.5, 1.2, box.end.z - 0.1)
		var before := service.fragments.fragment_count()
		var most := 0
		service.queue_blast(front, 7.0)
		for k in 60:
			await tree.physics_frame
			most = maxi(most, service.active_debris())
		if on:
			var shape := CollisionShape3D.new()
			shape.shape = CapsuleShape3D.new()
			(shape.shape as CapsuleShape3D).radius = 0.3
			(shape.shape as CapsuleShape3D).height = 1.7
			soldier.add_child(shape)
			soldier.collision_layer = StructureService.SOLDIER_LAYER
			world.add_child(soldier)
			soldier.global_position = Vector3(front.x, 0.9, front.z + 0.4)
		await _wait()
		loose[on] = most
		fragments[on] = service.fragments.fragment_count() - before
		if on:
			var pile: RubblePile = service.piles.piles[target][0]
			var caught := 0
			for body in pile.solids:
				caught += int((body.get_meta(&"rubble_aabb") as AABB).grow(-0.05).has_point(soldier.global_position - Vector3(0, 0.7, 0)))
			check(pile.volume() > 0.5 and caught == 0, "RP-6: montículo de %.2f m³, %d cajas, %d encierran al soldado" % [pile.volume(), pile.solids.size(), caught])
		else:
			check(not service.piles.piles.has(target), "RP-6: apagado no deja montículo")
	RubblePiles.enabled = true
	check(loose[true] < loose[false] and fragments[true] <= fragments[false] * 0.6, "RP-6: sueltos %d (antes %d), cascotes %d (antes %d)" % [loose[true], loose[false], fragments[true], fragments[false]])
