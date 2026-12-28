extends TestSuite

## JUG-312 (D626): peso, apoyo y quiebre de los escombros (DebrisPhysics), en un suelo de prueba lejos del centro del mundo.
## - DP-1: un trozo se queda si su centro de masa está sostenido; con más de la mitad en el aire, cae; de canto, se acuesta.
## - DP-2: uno de ladrillo que cae de alto se quiebra y conserva su peso; de poca altura, no; uno de madera, tampoco.
## - DP-3: una placa larga en puente entre dos apoyos se quiebra; un tablón de madera aguanta.
## - DP-4: si se quita lo que lo sostiene, un escombro posado vuelve a caer.
## - DP-5: una explosión levanta los posados cerca y parte el más próximo, y los pedazos quedan ahí mismo.
## - DP-7: una placa grande que cae sobre algo de 25 t (un vehículo) no lo mueve ni queda fija contra él.
## - DP-8: un cabio sin cumbrera ni chapa se vuelca; entero, no; un gancho de ladrillos de un solo lado cae y un arco no.
## - DP-6: lo que se posa sobre un piso le suma carga; al irse, se la quita.

const PLACE := Vector3(60.0, 0.0, 40.0)
const TILE := Vector3(1.5, 0.12, 0.9)

var _root: Node3D
var _service: StructureService


func run() -> void:
	seed(312)
	_root = Node3D.new()
	await tree.process_frame
	tree.root.add_child(_root)
	_service = StructureService.new()
	_root.add_child(_service)
	_service.setup(null, _root, func(_point: Vector3) -> float: return 0.0)
	_block(Vector3(0.0, -0.5, 0.0), Vector3(60.0, 1.0, 60.0))
	await _check_balance()
	await _check_impact()
	await _check_bridge()
	await _check_support_lost()
	await _check_blast()
	await _check_vehicle()
	_check_rafters()
	_check_load()
	_root.queue_free()
	await tree.process_frame


func _block(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = StructureService.WORLD_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = PLACE + at
	_root.add_child(body)
	return body


func _look(kind: DebrisLook.Kind) -> DebrisLook:
	var look := DebrisLook.plain(Color(0.6, 0.35, 0.3))
	look.kind = kind
	return look


func _drop(at: Vector3, size: Vector3, kind: DebrisLook.Kind = DebrisLook.Kind.LUMP, turn: Basis = Basis.IDENTITY) -> RigidBody3D:
	_service._blast_chunks = 0
	var look := _look(kind)
	var body := _service._spawn_chunk(Transform3D(turn, PLACE + at), size, look, 200.0)
	body.angular_velocity = Vector3.ZERO
	return body


func _rest() -> void:
	for frame in 900:
		await tree.physics_frame
		if _service.active_debris() == 0:
			return


## Escombros posados, y se olvidan para el caso siguiente.
func _take() -> Array[StaticBody3D]:
	var found: Array[StaticBody3D] = []
	for rubble in _service._rubble:
		if is_instance_valid(rubble):
			found.append(rubble)
	return found


func _clear() -> void:
	for rubble in _take():
		rubble.get_parent().remove_child(rubble)
		rubble.queue_free()
	_service._rubble.clear()


func _box_of(rubble: StaticBody3D) -> AABB:
	return rubble.get_meta(&"rubble_aabb")


func _check_balance() -> void:
	var problems: Array[String] = []
	var table := _block(Vector3(0.0, 0.5, 0.0), Vector3(2.0, 1.0, 2.0))
	# Con 0,4 m fuera del borde se queda; con 1 m de 1,5, cae.
	_drop(Vector3(0.65, 1.1, 0.0), TILE)
	await _rest()
	var stays := _take()
	if stays.size() != 1 or _box_of(stays[0]).position.y < 0.9:
		problems.append("apoyado en su centro: %s" % [stays.map(_box_of)])
	_clear()
	_drop(Vector3(1.25, 1.1, 0.0), TILE)
	await _rest()
	var falls := _take()
	if falls.is_empty() or falls.any(func(rubble: StaticBody3D) -> bool: return _box_of(rubble).position.y > 0.15):
		problems.append("en el aire: %s" % [falls.map(_box_of)])
	_clear()
	table.free()
	_drop(Vector3(0.0, 0.8, 0.0), TILE, DebrisLook.Kind.LUMP, Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.RIGHT, 0.12))
	await _rest()
	var lies := _take()
	if lies.is_empty() or _box_of(lies[0]).size.y > 0.6:
		problems.append("de canto: %s" % [lies.map(_box_of)])
	_clear()
	# Dos trozos que se tocan en el aire no se sostienen uno al otro.
	var shelf := _block(Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.1, 1.0))
	_drop(Vector3(0.0, 1.2, 0.0), Vector3(0.3, 0.12, 0.3))
	await _rest()
	_drop(Vector3(0.05, 1.4, 0.0), Vector3(0.3, 0.12, 0.3))
	await _rest()
	shelf.free()
	_service.disturb(AABB(PLACE + Vector3(-0.5, 0.9, -0.5), Vector3(1.0, 0.4, 1.0)))
	for frame in 5:
		await tree.physics_frame
	await _rest()
	var pair := _take()
	if pair.size() != 2 or pair.any(func(rubble: StaticBody3D) -> bool: return _box_of(rubble).position.y > 0.3):
		problems.append("dos juntos: %s" % [pair.map(_box_of)])
	_clear()
	check(problems.is_empty(), "DP-1: %s" % [problems])


func _check_impact() -> void:
	var problems: Array[String] = []
	for entry: Array in [[DebrisLook.Kind.LUMP, 4.0, true], [DebrisLook.Kind.BRICK, 4.0, true], [DebrisLook.Kind.LUMP, 0.5, false], [DebrisLook.Kind.WOOD, 4.0, false]]:
		_drop(Vector3(0.0, entry[1], 0.0), Vector3(1.6, 0.3, 1.0), entry[0])
		await _rest()
		var parts := _take()
		var mass := 0.0
		for part in parts:
			mass += float(part.get_meta(&"rubble_mass"))
			if _box_of(part).get_center().distance_to(PLACE) > 6.0:
				problems.append("%s: un pedazo quedó en %s" % [entry, _box_of(part).get_center() - PLACE])
		if (parts.size() > 1) != entry[2] or absf(mass - 200.0) > 30.0:
			problems.append("%s: %d pedazos, %.0f kg" % [entry, parts.size(), mass])
		_clear()
	check(problems.is_empty(), "DP-2: %s" % [problems])


func _check_bridge() -> void:
	var problems: Array[String] = []
	var ends: Array[StaticBody3D] = [_block(Vector3(-1.3, 0.4, 0.0), Vector3(0.4, 0.8, 1.4)), _block(Vector3(1.3, 0.4, 0.0), Vector3(0.4, 0.8, 1.4))]
	for wood: bool in [false, true]:
		_drop(Vector3(0.0, 0.88, 0.0), Vector3(2.9, 0.12, 0.8), DebrisLook.Kind.WOOD if wood else DebrisLook.Kind.LUMP)
		await _rest()
		var parts := _take()
		if (parts.size() > 1) == wood:
			problems.append("madera %s: %d pedazos %s" % [wood, parts.size(), parts.map(_box_of)])
		_clear()
	for body in ends:
		body.free()
	check(problems.is_empty(), "DP-3: %s" % [problems])


func _check_support_lost() -> void:
	var table := _block(Vector3(0.0, 0.6, 0.0), Vector3(2.0, 1.2, 2.0))
	_drop(Vector3(0.0, 1.3, 0.0), TILE)
	await _rest()
	var before := _box_of(_take()[0]).position.y
	table.free()
	_service.disturb(AABB(PLACE - Vector3(1.0, 0.0, 1.0), Vector3(2.0, 1.2, 2.0)))
	for frame in 5:
		await tree.physics_frame
	await _rest()
	var parts := _take()
	check(before > 1.0 and not parts.is_empty() and parts.all(func(rubble: StaticBody3D) -> bool: return _box_of(rubble).position.y < 0.15),
		"DP-4: estaba a %.2f, quedó %s" % [before, parts.map(_box_of)])
	_clear()


func _check_blast() -> void:
	_drop(Vector3(0.0, 0.15, 0.0), Vector3(1.6, 0.25, 1.0))
	_drop(Vector3(20.0, 0.15, 0.0), Vector3(1.6, 0.25, 1.0))
	await _rest()
	var whole := _take().size()
	_service.queue_blast(PLACE + Vector3(-1.4, 0.1, 0.0), 6.0)
	var moving := _service.active_debris()
	await _rest()
	var near := 0
	var far := 0
	var lost := 0
	for rubble in _take():
		var gap := _box_of(rubble).get_center() - PLACE
		if gap.length() < 12.0:
			near += 1
		elif gap.distance_to(Vector3(20.0, 0.15, 0.0)) < 0.3:
			far += 1
		else:
			lost += 1
	check(whole == 2 and moving >= 2 and near >= 2 and far == 1 and lost == 0, "DP-5: %d enteros; se mueven %d; cerca %d, lejos %d, perdidos %d" % [whole, moving, near, far, lost])
	_clear()


func _check_vehicle() -> void:
	var tank := RigidBody3D.new()
	tank.mass = 25000.0
	tank.collision_layer = StructureService.VEHICLE_LAYER
	tank.collision_mask = StructureService.WORLD_LAYER | StructureService.VEHICLE_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 1.6, 6.0)
	shape.shape = box
	tank.add_child(shape)
	tank.position = PLACE + Vector3(0.0, 0.8, 0.0)
	_root.add_child(tank)
	for frame in 30:
		await tree.physics_frame
	var before := tank.global_transform
	for at: Vector3 in [Vector3(1.6, 4.0, 0.0), Vector3(-1.5, 3.0, 1.0)]:
		_service._blast_chunks = 0
		var look := _look(DebrisLook.Kind.WOOD)
		var body := _service._spawn_chunk(Transform3D(Basis(Vector3.BACK, 0.7), PLACE + at), Vector3(3.0, 0.15, 2.0), look, 400.0)
		body.collision_layer = StructureService.WORLD_LAYER
		body.collision_mask |= StructureService.VEHICLE_LAYER
	await _rest()
	var moved := tank.global_position.distance_to(before.origin)
	var turned := rad_to_deg(tank.global_basis.y.angle_to(before.basis.y))
	var fixed := 0
	for rubble in _take():
		if rubble.collision_layer == StructureService.WORLD_LAYER and _box_of(rubble).grow(0.03).intersects(tank.global_transform * AABB(box.size * -0.5, box.size)):
			fixed += 1
	check(moved < 0.1 and turned < 2.0 and fixed == 0, "DP-7: el vehículo se corrió %.2f m y se inclinó %.1f°; %d placas fijas contra él" % [moved, turned, fixed])
	_clear()
	tank.queue_free()


func _check_rafters() -> void:
	var problems: Array[String] = []
	for house_seed in [3, 8]:
		var graph := StructureBuilder.from_layout(UkrainianHouseGenerator.create(house_seed, 1, ""))
		var whole := graph.support.run(graph.cells, graph.alive, graph.link_broken, {}).size()
		for i in graph.element_count():
			if graph.names[i].begins_with("Slope") or graph.names[i].begins_with("Ridge") or (graph.names[i].begins_with("Rafter") and not graph.names[i].begins_with("Rafter_S")):
				graph.alive[i] = 0
		var loose := graph.support.run(graph.cells, graph.alive, graph.link_broken, {})
		var alone := 0
		var fell := 0
		for i in graph.element_count():
			# Los del faldón de enfrente ya no están: los largos quedan parados en la pared.
			if graph.names[i].begins_with("Rafter_S") and graph.boxes[i].size.z > 3.0:
				alone += 1
				fell += int(loose.has(i))
		if whole > 0 or alone == 0 or fell < alone - 2:
			problems.append("%d: entera caen %d; sin cumbrera, %d de %d" % [house_seed, whole, fell, alone])
	check(problems.is_empty(), "DP-8: %s" % [problems])


func _check_load() -> void:
	var graph := StructureBuilder.from_layout(HouseGenerator.generate(18))
	graph.step(false)
	var slab := -1
	for i in graph.element_count():
		if graph.kinds[i] == StructureGraph.Kind.SLAB and graph.grounded[i] == 0:
			slab = i
			break
	var before := graph.carried[slab]
	graph.add_load(slab, 50.0)
	graph.step(false)
	var light := graph.carried[slab]
	graph.add_load(slab, 6000.0)
	graph.step(false)
	var heavy := graph.carried[slab]
	graph.add_load(slab, -6050.0)
	graph.step(false)
	check(slab >= 0 and is_equal_approx(before, light) and heavy > before + 1000.0 and is_equal_approx(graph.carried[slab], before),
		"DP-6: carga %.0f, con 50 kg %.0f, con 6 t %.0f, sin nada %.0f" % [before, light, heavy, graph.carried[slab]])
