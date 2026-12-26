extends TestSuite

## JUG-273 (D534): barro en el vehículo, charcos en los cráteres y explosiones que salpican barro.
## - MU-01: el charco sale en un cráter hondo en el barro, no en uno chico ni en pasto; su nivel queda bajo el borde, no se
##   derrama, se guarda y desaparece si el pozo se tapa.
## - MU-02: las manchas y pedazos quedan apoyados, siguen al suelo, se borran en un cráter, la oruga aplasta los pedazos y
##   se guardan; al llenarse no crecen.
## - MU-03: en la partida, un 155 en el barro deja charco, manchas, pedazos y salpica el Bradley; en pasto, nada de eso.
## - MU-04: el Bradley se ensucia andando por el barro, no en el pasto; en suelo limpio suelta parte del rodaje y no del
##   casco; la capa convive con la del casco quemado y `clean` la quita.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SHELL_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")


func suite_name() -> String:
	return "Barro: vehículo sucio, charcos y salpicaduras (JUG-273)"


func run() -> void:
	_check_puddles()
	_check_splats()
	await _check_battle()


static func _mud_map(size: int) -> MapData:
	var map := MapData.create(size, "prueba_barro")
	map.ground_layer_index("proc_grass")
	var mud := map.ground_layer_index("brown_mud")
	# Barro en x < 0; pasto en x > 0.
	for iz in map.side():
		for ix in map.side():
			if map.vertex_position(ix, iz).x < 0.0:
				var w := map.index_of(ix, iz) * 4
				for k in 4:
					map.ground_weights[w + k] = 255 if k == mud else 0
	return map


func _check_puddles() -> void:
	var map := _mud_map(64)
	var before := map.heights.duplicate()
	var patches := RutPatches.new()
	patches.setup(null, map)
	var puddles := CraterPuddles.new()
	puddles.mud_at = patches.mud_at
	puddles.ground = func() -> PackedFloat32Array: return before
	puddles.setup(null, map)
	var deep := Vector3(-16, 0, 0)
	var grass := Vector3(16, 0, 0)
	var small := Vector3(-16, 0, 20)
	TerrainCrater.apply(map, before, deep, 3.0, 1.2)
	TerrainCrater.apply(map, before, grass, 3.0, 1.2)
	TerrainCrater.apply(map, before, small, 0.6, 0.05)
	var made := puddles.add(deep, 3.0)
	var dry := puddles.add(grass, 3.0) or puddles.add(small, 0.6)
	var at_start := puddles.depth_at(deep)
	for i in 40:
		puddles._process(1.0)
	var p := puddles._puddles[0]
	var inside := true
	for v: Vector2i in p.vertices:
		inside = inside and Vector2(v).distance_to(map.grid_of(deep)) < 3.0 * CraterPuddles.REACH + 1.0
	var full := puddles.depth_at(deep)
	var copy := CraterPuddles.new()
	copy.mud_at = patches.mud_at
	copy.ground = puddles.ground
	copy.setup(null, map)
	copy.restore(puddles.capture())
	var same := copy.count() == 1 and absf(copy.depth_at(deep) - full) < 0.01
	check(made and not dry and puddles.count() == 1 and at_start == 0.0 and full > 0.25 and p.level < -0.2 and inside and same,
		"MU-01: charco sólo en el cráter hondo del barro: %.2f m de agua, nivel %.2f, %d vértices, sin derramarse %s, guardado igual %s" % [
			full, p.level, p.vertices.size(), inside, same])
	# Otro cráter encimado: un solo charco. Pozo tapado: sin agua.
	TerrainCrater.apply(map, before, deep + Vector3(1.5, 0, 0), 3.0, 1.2)
	puddles._on_heights_changed(Rect2i(0, 0, 65, 65))
	puddles.add(deep + Vector3(1.5, 0, 0), 3.0)
	var merged := puddles.count()
	map.heights = before.duplicate()
	puddles._on_heights_changed(Rect2i(0, 0, 65, 65))
	check(merged == 1 and puddles.count() == 0, "MU-01: dos cráteres encimados, %d charco; tapado el pozo, %d" % [merged, puddles.count()])
	copy.free()
	puddles.free()
	patches.free()


func _check_splats() -> void:
	var map := _mud_map(64)
	var splats := MudSplats.new()
	splats.setup(null, map)
	var color := splats.color_at(Vector3(-10, 0, 0))
	var stuck := splats.land(Vector3(-10, 0.1, 0), Vector3(2, -8, 0), 0.3, color, true)
	var air := splats.land(Vector3(-10, 6, 0), Vector3(2, -8, 0), 0.3, color, true)
	splats.land(Vector3(-5, 0.1, 0), Vector3(0, -8, 0), 0.2, color)
	map.heights[map.index_of(22, 32)] = -0.5
	splats.reseat(Rect2i(22, 32, 1, 1))
	var lowered := splats.near(Vector3(-10, -0.5, 0), 0.05).size() == 1
	var copy := MudSplats.new()
	copy.setup(null, map)
	copy.restore(splats.capture())
	var same := copy.splat_count() == 2 and copy.lump_count() == 1 and copy.near(Vector3(-10, -0.5, 0), 0.05).size() == 1
	splats.crush(Vector3(-10, 0, 0), Vector2(0, 1), 2.0, 0.5)
	var crushed := splats.lump_count() == 0 and splats.splat_count() == 2
	splats.erase_circle(Vector3(-10, 0, 0), 2.0)
	var erased := splats.splat_count() == 1
	for k in MudSplats.MAX_SPLATS + 50:
		splats.land(Vector3(-20 + (k % 30) * 0.5, 0.1, 5), Vector3.DOWN, 0.1, color)
	check(stuck and not air and lowered and same and crushed and erased and splats.splat_count() == MudSplats.MAX_SPLATS,
		"MU-02: se pega %s, en el aire no %s, baja con el suelo %s, guardado %s, la oruga aplasta %s, el cráter borra %s, tope %d" % [
			stuck, not air, lowered, same, crushed, erased, splats.splat_count()])
	copy.free()
	splats.free()


func _check_battle() -> void:
	var map := _mud_map(128)
	map.add_spawn("A", Vector3(40, 0, 40), 0.0, 1)
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var v: TrackedVehicle = lab.vehicle_force.vehicles[0]
	var mud := lab.vehicle_force.track_marker.mud
	# En el pasto no se ensucia.
	v.place_on_ground(lab.map.on_ground(Vector3(20, 0, -20)), 0.0)
	await h.wait_physics(20)
	await _drive(v, 120)
	var on_grass := mud.amounts(v)
	v.place_on_ground(lab.map.on_ground(Vector3(-20, 0, 30)), 0.0)
	await h.wait_physics(20)
	await _drive(v, 240)
	var in_mud := mud.amounts(v)
	var fx := lab.vehicle_force.damage_effects
	var covered := 0
	var gear := 0
	for node in v.find_children("*", "GeometryInstance3D", true, false):
		var g := node as GeometryInstance3D
		if g.material_overlay == fx.burnt_material():
			covered += 1
			gear += 1 if (g.get_instance_shader_parameter("mud_up") as Vector4).w < -0.5 else 0
	mud.travelled(v, 5000.0, 0.0, 5.0, v.global_position)
	var after := mud.amounts(v)
	fx.set_burnt(v, 0.7)
	fx.set_burnt(v, 0.0)
	var kept := 0
	for node in v.find_children("*", "GeometryInstance3D", true, false):
		kept += 1 if (node as GeometryInstance3D).material_overlay == fx.burnt_material() else 0
	mud.clean(v)
	var left := 0
	for node in v.find_children("*", "GeometryInstance3D", true, false):
		left += 1 if (node as GeometryInstance3D).material_overlay != null else 0
	check(on_grass == Vector3.ZERO and in_mud.x > 0.3 and in_mud.y > 0.03 and in_mud.x > in_mud.y and covered > 5 and gear >= 14
			and after.x > 0.0 and after.x < in_mud.x * 0.5 and is_equal_approx(after.y, in_mud.y) and kept == covered and left == 0,
		"MU-04: en pasto %s, en barro %s (%d piezas, %d del rodaje), tras 5 km de suelo limpio %s; con el quemado puesto y sacado quedan %d; limpio %d" % [
			on_grass, in_mud, covered, gear, after, kept, left])
	# Explosión en pasto y en barro.
	var grass_at := lab.map.on_ground(Vector3(40, 0, -30))
	lab.explosions.detonate(SHELL_155, grass_at)
	await h.wait_physics(300)
	var dry := lab.mud_splats.splat_count() + lab.mud_splats.lump_count() + lab.puddles.count()
	var at := lab.map.on_ground(v.global_position + Vector3(-11, 0, 0))
	lab.explosions.detonate(SHELL_155, at)
	await h.wait_physics(300)
	var splashed := mud.amounts(v)
	check(dry == 0 and lab.puddles.count() == 1 and lab.mud_splats.splat_count() > 60 and lab.mud_splats.lump_count() > 15 and splashed.y > 0.02,
		"MU-03: 155 en pasto, %d de barro; en barro, %d charco, %d manchas, %d pedazos, casco salpicado %.2f" % [
			dry, lab.puddles.count(), lab.mud_splats.splat_count(), lab.mud_splats.lump_count(), splashed.y])
	h.lab.queue_free()
	await tree.process_frame
	await h.dispose()
	MapLab.pending_map = null


func _drive(v: TrackedVehicle, frames: int) -> void:
	for i in frames:
		v.set_drive(0.35, 0.0)
		await tree.physics_frame
	v.set_drive(0.0, 0.0)
