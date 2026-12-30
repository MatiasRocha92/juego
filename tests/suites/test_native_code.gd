extends TestSuite

## JUG-330 (D644): lo que se pasó a C++ (native/) da lo mismo que el cálculo en GDScript que queda de respaldo.
## - NC-01: los trozos sólidos (SolidField) son iguales celda por celda con cajas, mallas, convexos, cápsulas y terreno.
## - NC-02: el suelo que ven las hojas y la tierra suelta es el del mapa y el del fondo de una trinchera.
## - NC-03: terrones, impactos, astillas y tierra de trinchera vuelan, caen y terminan; las hojas quedan en el suelo.

func run() -> void:
	for type: StringName in [&"GroundSampler", &"LeafSim", &"LitterSim", &"ClodSim", &"ImpactSim", &"SplinterSim", &"ChunkRaster", &"BlastTools"]:
		check(ClassDB.class_exists(type), "NC-01: %s está en la extensión (si no: tools/dev/build_native.sh)" % type)
	if not ClassDB.class_exists(&"BlastTools"):
		return
	await _check_chunks()
	_check_ground()
	_check_belt()
	await _check_debris()
	NativeCode.enabled = true


func _add_shape(world: Node3D, shape: Shape3D, xform: Transform3D) -> void:
	var body := StaticBody3D.new()
	var owner := CollisionShape3D.new()
	owner.shape = shape
	body.add_child(owner)
	world.add_child(body)
	body.global_transform = xform


func _world() -> Node3D:
	var world := Node3D.new()
	tree.root.add_child(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var ground := HeightMapShape3D.new()
	ground.map_width = 33
	ground.map_depth = 33
	var heights := PackedFloat32Array()
	for i in 33 * 33:
		heights.append(rng.randf_range(-0.6, 0.6))
	ground.map_data = heights
	_add_shape(world, ground, Transform3D.IDENTITY)
	for i in 14:
		var at := Vector3(rng.randf_range(-12, 12), rng.randf_range(0, 5), rng.randf_range(-12, 12))
		var xform := Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)), at)
		if i % 4 == 0:
			var box := BoxShape3D.new()
			box.size = Vector3(rng.randf_range(0.2, 3), rng.randf_range(0.2, 3), rng.randf_range(0.2, 3))
			_add_shape(world, box, xform)
		elif i % 4 == 1:
			var mesh := ConcavePolygonShape3D.new()
			var faces := PackedVector3Array()
			for k in 24:
				faces.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 1.2)
			mesh.set_faces(faces)
			_add_shape(world, mesh, xform)
		elif i % 4 == 2:
			var convex := ConvexPolygonShape3D.new()
			var points := PackedVector3Array()
			for k in 9:
				points.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()))
			convex.points = points
			_add_shape(world, convex, xform)
		else:
			var capsule := CapsuleShape3D.new()
			capsule.radius = rng.randf_range(0.2, 0.8)
			capsule.height = rng.randf_range(2.0, 4.0)
			_add_shape(world, capsule, xform)
	return world


func _check_chunks() -> void:
	var world := _world()
	await tree.physics_frame
	await tree.physics_frame
	var made: Array = []
	var usec: Array[int] = []
	for native: bool in [false, true]:
		NativeCode.enabled = native
		var solids := SolidField.new()
		solids.setup(world)
		var chunks := {}
		var start := Time.get_ticks_usec()
		for x in range(-3, 3):
			for y in range(-1, 2):
				for z in range(-3, 3):
					chunks[Vector3i(x, y, z)] = solids.chunk_bytes(Vector3i(x, y, z)).duplicate()
		usec.append(Time.get_ticks_usec() - start)
		made.append(chunks)
	NativeCode.enabled = true
	var solid := 0
	var different := 0
	for key: Vector3i in made[0]:
		var a: PackedByteArray = made[0][key]
		var b: PackedByteArray = made[1][key]
		for i in a.size():
			solid += a[i]
			different += 1 if a[i] != b[i] else 0
	# Redondeos de 32 bits justo en el borde de una celda: alguna suelta.
	check(solid > 20000 and different <= ceili(solid * 0.0002), "NC-01: %d celdas sólidas, distintas con C++: %d (%.1f ms → %.1f ms)"
		% [solid, different, usec[0] / 1000.0, usec[1] / 1000.0])
	world.queue_free()
	await tree.physics_frame


func _check_ground() -> void:
	var map := MapData.create(128, "prueba_cpp")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in map.heights.size():
		map.heights[i] = rng.randf_range(-3.0, 3.0)
	var ground := NativeCode.make(&"GroundSampler")
	var deep := PackedFloat32Array()
	deep.resize(20 * 8)
	deep.fill(-9.0)
	deep[0] = NAN
	ground.call(&"set_grids", [{"ix": -10, "iz": 4, "nx": 20, "nz": 8, "heights": deep}])
	ground.call(&"begin", map.heights, map.size_m, null)
	var worst := 0.0
	for i in 2000:
		var p := Vector3(rng.randf_range(-70, 70), 0.0, rng.randf_range(-70, 70))
		worst = maxf(worst, absf(float(ground.call(&"terrain", p)) - map.height_at(p)))
	check(worst < 0.001, "NC-02: el terreno en 2000 puntos difiere a lo sumo %.5f m" % worst)
	var bottom: float = ground.call(&"ground", Vector3(0.1, 0.0, 2.1))
	var hole := Vector3(-2.45, 0.0, 1.05)
	check(is_equal_approx(bottom, -9.0) and absf(float(ground.call(&"ground", hole)) - map.height_at(hole)) < 0.001,
		"NC-02: el fondo de la trinchera (%.1f m) y, donde no está cavada, el terreno" % bottom)
	ground.call(&"end")


func _check_belt() -> void:
	var centers := PackedVector2Array([Vector2(-2.4, 0.75), Vector2(-1.6, 0.35), Vector2(-0.8, 0.42), Vector2(0, 0.3), Vector2(0.8, 0.36),
		Vector2(1.6, 0.35), Vector2(2.4, 0.7), Vector2(1.0, 0.95), Vector2(-1.0, 0.95)])
	var radii := PackedFloat32Array([0.32, 0.3, 0.3, 0.3, 0.3, 0.3, 0.3, 0.1, 0.1])
	var hanging := PackedByteArray([0, 0, 0, 0, 0, 0, 1, 1, 1])
	var nominal := TrackPath.build(centers, radii, hanging, 0.0, 0.035)
	var worst := 0.0
	var sizes := 0.0
	var sim := NativeCode.make(&"BeltSim")
	for phase: float in [0.0, 1.37, -4.2]:
		# Una rueda levantada: la cinta queda más tensa.
		centers[3].y += 0.05
		var path := TrackPath.build(centers, radii, hanging, nominal.length, 0.035)
		var at := PackedVector2Array()
		var way := PackedVector2Array()
		at.resize(80)
		way.resize(80)
		path.place(phase, 80, at, way)
		sim.call(&"update", centers, radii, hanging, nominal.length, 0.035, phase, 80, 1.2)
		var made: PackedVector3Array = sim.call(&"get_positions")
		var measures: PackedFloat32Array = sim.call(&"get_measures")
		sizes = maxf(sizes, absf(measures[0] - path.length) + absf(measures[2] - path.max_sag) + absf(measures[3] - path.stretch))
		for i in 80:
			worst = maxf(worst, made[i].distance_to(Vector3(1.2, at[i].y, at[i].x)))
	check(worst < 0.002 and sizes < 0.002, "NC-04: los eslabones de la oruga quedan en el mismo lugar (%.5f m; medidas %.5f)" % [worst, sizes])


func _check_debris() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(200, 1, 200)
	_add_shape(world, floor_box, Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)))
	await tree.physics_frame
	await tree.physics_frame
	var solids := SolidField.new()
	solids.setup(world)
	var map := MapData.create(128, "prueba_cpp")
	var sampler := NativeCode.make(&"GroundSampler")
	var landed := {}
	for native: bool in [false, true]:
		NativeCode.enabled = native
		seed(12)
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		var hits: Array[Vector3] = []
		var puffs: Array[Vector3] = []
		var clods := EjectaClods.new()
		var impacts := EjectaImpacts.new()
		var splinters := SplinterField.new()
		var litter := TrenchLitter.new()
		var leaves := LeafFall.new()
		clods.solids = solids
		clods.impact_sink = func(at: Vector3, _size: float) -> void: puffs.append(at)
		impacts.solids = solids
		impacts.impact_sink = func(at: Vector3, _size: float, _v: Vector3) -> void: hits.append(at)
		splinters.solids = solids
		var under := func() -> RefCounted:
			if not NativeCode.enabled:
				return null
			sampler.call(&"begin", map.heights, map.size_m, null)
			return sampler
		litter.ground = func(p: Vector3) -> float: return map.height_at(p)
		litter.native_ground = under
		leaves.ground = litter.ground
		leaves.native_ground = under
		for node: Node in [clods, impacts, splinters, litter, leaves]:
			world.add_child(node)
			node.set_process(false)
			node.set_physics_process(false)
		for i in 40:
			var v := Vector3(rng.randfn(), rng.randf_range(1, 3), rng.randfn()) * 4.0
			clods.add(Vector3(0, 0.5, 0), v, 0.2, Color.WHITE, rng)
			impacts.add(Vector3(0, 0.5, 0), v, 0.3, 0.0)
			splinters.add(Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)), Vector3(0.4, 0.05, 0.05), v, Color.WHITE)
			leaves.drop(Vector3(i, 5, 0), Vector3(3, 1, 0), 0.0, 0.15, 0, Color.WHITE, 0.5)
		var most_clods := clods.count()
		for f in 720:
			clods._process(1.0 / 60.0)
			impacts._process(1.0 / 60.0)
			splinters._process(1.0 / 60.0)
		var spread := Vector3.ZERO
		for at in hits:
			spread += at / hits.size()
		landed[native] = [hits.size(), puffs.size(), spread, leaves.rest_point(20)]
		check(most_clods == 40 and clods.count() == 0 and impacts.count() == 0 and splinters.count() == 0,
			"NC-03: terrones, impactos y astillas terminan (C++: %s): %d, %d, %d" % [native, clods.count(), impacts.count(), splinters.count()])
	NativeCode.enabled = true
	var a: Array = landed[false]
	var b: Array = landed[true]
	check(a[0] == 40 and b[0] == 40 and (a[2] as Vector3).distance_to(b[2]) < 0.05 and absi(int(a[1]) - int(b[1])) <= 2,
		"NC-03: caen los mismos y en el mismo lugar: %s y %s" % [a, b])
	check((a[3] as Vector3).distance_to(b[3]) < 0.05, "NC-03: la hoja queda en el mismo punto: %s y %s" % [a[3], b[3]])
	world.queue_free()
	await tree.physics_frame
