extends TestSuite

## JUG-121 (D314, paso 3): gas de las explosiones con presión, flotación, viento y choques.
## - GS-01: el gas de un 155 mm en una habitación cerrada con una puerta la llena, sale solo por la puerta
##   (ninguna partícula por paredes, suelo o techo) y ninguna queda dentro de lo sólido.
## - GS-02: en campo abierto la nube se abre (la presión separa las partículas), sube mientras está
##   caliente y el viento la lleva.
## - GS-03: misma semilla, mismo gas (hecho de simulación).
## - GS-04: en el laboratorio de explosiones, un 155 mm dentro de la casa saca gas por los huecos sin que
##   quede ninguna partícula dentro de paredes o techos; el gas se acaba solo. Mide el coste por paso.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const HALF: float = 3.0
const HEIGHT: float = 3.0
const THICK: float = 0.2
const DOOR_HALF: float = 0.6
const DOOR_TOP: float = 2.1
const DT: float = GasService.STEP_TICKS / 60.0


func run() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	_build_room(world)
	for i in 3:
		await tree.physics_frame
	var solids := SolidField.new()
	solids.setup(world, 1)
	_check_room(solids)
	_check_open()
	_check_determinism(solids)
	world.queue_free()
	await tree.process_frame
	await _check_in_lab()


func _build_room(world: Node3D) -> void:
	var body := StaticBody3D.new()
	world.add_child(body)
	var t := THICK
	_box(body, Vector3(0, -t * 0.5, 0), Vector3(2 * HALF + 2 * t, t, 2 * HALF + 2 * t))
	_box(body, Vector3(0, HEIGHT + t * 0.5, 0), Vector3(2 * HALF + 2 * t, t, 2 * HALF + 2 * t))
	_box(body, Vector3(-HALF - t * 0.5, HEIGHT * 0.5, 0), Vector3(t, HEIGHT, 2 * HALF))
	_box(body, Vector3(0, HEIGHT * 0.5, -HALF - t * 0.5), Vector3(2 * HALF + 2 * t, HEIGHT, t))
	_box(body, Vector3(0, HEIGHT * 0.5, HALF + t * 0.5), Vector3(2 * HALF + 2 * t, HEIGHT, t))
	var side := HALF - DOOR_HALF
	_box(body, Vector3(HALF + t * 0.5, HEIGHT * 0.5, -DOOR_HALF - side * 0.5), Vector3(t, HEIGHT, side))
	_box(body, Vector3(HALF + t * 0.5, HEIGHT * 0.5, DOOR_HALF + side * 0.5), Vector3(t, HEIGHT, side))
	_box(body, Vector3(HALF + t * 0.5, (DOOR_TOP + HEIGHT) * 0.5, 0), Vector3(t, HEIGHT - DOOR_TOP, 2 * DOOR_HALF))
	# Suelo de fuera, por delante de la puerta.
	_box(body, Vector3(12, -t * 0.5, 0), Vector3(18, t, 30))


func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	body.add_child(collider)


func _check_room(solids: SolidField) -> void:
	var gas := GasService.new()
	gas.setup(null, solids, 11)
	gas.wind = Vector3.ZERO
	gas.add_blast(Vector3(-1, 0.4, 0), ARTILLERY_155.charge_kg)
	var room := AABB(Vector3(-HALF - THICK, -THICK, -HALF - THICK), Vector3(2 * (HALF + THICK), HEIGHT + 2 * THICK, 2 * (HALF + THICK)))
	var total := gas.count()
	var leaks := 0
	var buried := 0
	var filled := 0.0
	var t0 := Time.get_ticks_usec()
	var steps := roundi(8.0 / DT)
	# Una partícula que pasa de dentro a fuera de la habitación tiene que cruzar por la puerta.
	var door := AABB(Vector3(HALF - 0.6, -0.5, -DOOR_HALF - 0.6), Vector3(1.6, DOOR_TOP + 1.0, 2 * DOOR_HALF + 1.2))
	var was_inside := {}
	for i in gas.count():
		was_inside[gas.ids[i]] = room.has_point(gas.positions[i])
	for s in steps:
		gas.step(DT)
		for i in gas.count():
			var p := gas.positions[i]
			if solids.is_solid(p):
				buried += 1
			var inside := room.has_point(p)
			if was_inside.get(gas.ids[i], false) and not inside and not (door.has_point(p) or door.has_point(gas.previous[i])):
				leaks += 1
			was_inside[gas.ids[i]] = inside
		if s == roundi(1.0 / DT):
			filled = _spread(gas.positions, room)
	var outside := 0
	for p in gas.positions:
		if not room.has_point(p):
			outside += 1
	var usec := Time.get_ticks_usec() - t0
	check(leaks == 0 and buried == 0 and outside > total / 5 and filled > 0.5,
		"GS-01: 155 mm en una habitación de 6 × 6 × 3 m con una puerta: a 1 s el gas ocupa %.0f %% de las celdas de 1 m de la habitación; a 8 s %d de %d partículas fuera, por la puerta; %d atravesando paredes/techo/suelo; %d dentro de lo sólido (%.2f ms por paso)" % [
		filled * 100.0, outside, total, leaks, buried, usec / 1000.0 / steps])
	gas.free()


## Parte de las celdas de 1 m de `room` con alguna partícula.
func _spread(points: PackedVector3Array, room: AABB) -> float:
	var cells := {}
	for p in points:
		if room.has_point(p):
			cells[Vector3i(floori(p.x), floori(p.y), floori(p.z))] = true
	var total := ceili(room.size.x) * ceili(room.size.y) * ceili(room.size.z)
	return float(cells.size()) / total


func _check_open() -> void:
	var gas := GasService.new()
	gas.setup(null, null, 5)
	gas.wind = Vector3(2, 0, 0)
	gas.add_blast(Vector3.ZERO, ARTILLERY_155.charge_kg)
	for s in roundi(1.0 / DT):
		gas.step(DT)
	var early := _stats(gas.positions)
	for s in roundi(5.0 / DT):
		gas.step(DT)
	var late := _stats(gas.positions)
	# Sin presión, la misma explosión (las mismas velocidades iniciales).
	var check_pressure := _min_distance(gas.positions)
	check(early["spread"] > 2.5 and late["center"].y > early["center"].y and late["center"].x > early["center"].x + 4.0 and check_pressure > 0.3,
		"GS-02: campo abierto: a 1 s radio medio %.1f m, centro %s; a 6 s centro %s (sube y lo lleva el viento de 2 m/s); separación mínima entre partículas %.2f m" % [
		early["spread"], early["center"], late["center"], check_pressure])
	gas.free()


func _stats(points: PackedVector3Array) -> Dictionary:
	var center := Vector3.ZERO
	for p in points:
		center += p
	center /= maxf(points.size(), 1)
	var spread := 0.0
	for p in points:
		spread += Vector2(p.x - center.x, p.z - center.z).length()
	return {"center": center, "spread": spread / maxf(points.size(), 1)}


func _min_distance(points: PackedVector3Array) -> float:
	var best := INF
	for i in points.size():
		for j in range(i + 1, points.size()):
			best = minf(best, points[i].distance_to(points[j]))
	return best


func _check_determinism(solids: SolidField) -> void:
	var runs: Array[PackedVector3Array] = []
	for r in 2:
		var gas := GasService.new()
		gas.setup(null, solids, 21)
		gas.add_blast(Vector3(0, 0.4, 0), ARTILLERY_155.charge_kg)
		for s in 30:
			gas.step(DT)
		runs.append(gas.positions.duplicate())
		gas.free()
	check(runs[0] == runs[1] and not runs[0].is_empty(), "GS-03: misma semilla, mismas %d posiciones tras 30 pasos" % runs[0].size())


func _check_in_lab() -> void:
	MapLab.pending_map = MapLab.explosion_lab_map()
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var house: Building = lab.dispatcher.buildings[0]
	var best := ""
	var best_volume := 0.0
	for room_id in house.room_ids():
		var bounds := house.room(room_id).bounds
		if house.room(room_id).level == 0 and bounds.get_volume() > best_volume:
			best_volume = bounds.get_volume()
			best = room_id
	var inside := house.global_transform * house.room(best).bounds.get_center()
	inside.y = lab.map.height_at(inside) + 0.2
	# Lejos de los soldados, que no importan aquí; la casa tiene suelo propio por encima del terreno.
	var hit := lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(inside + Vector3.UP * 1.5, inside + Vector3.DOWN * 3.0, 1))
	var ground: Vector3 = hit["position"] if not hit.is_empty() else inside
	lab.explosions.detonate(ARTILLERY_155, ground)
	var spawned := lab.gas.count()
	var buried_max := 0
	var outside_max := 0
	var last_step := lab.gas.steps
	# Lo sólido puede cambiar justo después de un paso (la casa se derrumba en el mismo cuadro): el gas lo
	# arregla en el paso siguiente. Cuenta las que siguen dentro de lo sólido dos pasos seguidos.
	var buried_before := {}
	for i in 60 * 6:
		await tree.physics_frame
		if lab.gas.steps == last_step:
			continue
		last_step = lab.gas.steps
		var buried_now := {}
		var stuck := 0
		var outside := 0
		for k in lab.gas.count():
			var p := lab.gas.positions[k]
			if lab.solids.is_solid(p):
				buried_now[lab.gas.ids[k]] = true
				if buried_before.has(lab.gas.ids[k]):
					stuck += 1
			if house.room_at(p) == Building.OUTSIDE:
				outside += 1
		buried_before = buried_now
		buried_max = maxi(buried_max, stuck)
		outside_max = maxi(outside_max, outside)
	var step_ms := lab.gas.step_usec / 1000.0 / maxf(lab.gas.steps, 1)
	var worst_ms := lab.gas.last_step_usec / 1000.0
	for i in 60 * 40:
		await tree.physics_frame
		if lab.gas.count() == 0:
			break
	check(spawned > 50 and outside_max > spawned / 5 and buried_max == 0 and lab.gas.count() == 0,
		"GS-04: 155 mm en la habitación «%s» de la casa: %d partículas; hasta %d fuera de la casa (por los huecos); máx. %d dentro de lo sólido dos pasos seguidos; se acaba solo %s" % [
		best, spawned, outside_max, buried_max, lab.gas.count() == 0])
	print("  [medida] gas: %.2f ms por paso de media (cada %d ticks), último %.2f ms; pasos %d" % [step_ms, GasService.STEP_TICKS, worst_ms, lab.gas.steps])
	await h.dispose()
