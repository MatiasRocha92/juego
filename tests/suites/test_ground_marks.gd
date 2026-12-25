extends TestSuite

## JUG-266 (D526): memoria del suelo (GroundMarks) y huellas de las orugas (VehicleTrackMarker).
## - GM-01: una pisada marca el rectángulo (huella, dirección, pasto aplastado) y no fuera; deja tierra removida a los
##   costados; en asfalto casi no marca; otra pasada oscurece más; cruza cuadros; se guarda y se recupera igual.
## - GM-02: en la partida, el Bradley que avanza deja dos bandas (las orugas) y nada entre ellas, y el terreno las lee.
## - GM-03 (JUG-267): la onda tumba el pasto hacia afuera hasta flatten_radius, sin apisonar ni pisar la dirección de una
##   huella; en la partida, un mortero lo tumba, y los soldados doblan el pasto (puntos que lee el shader) que se
##   levanta solo (la estela pierde fuerza).
## - GM-04 (JUG-268): surcos: una pasada hunde ~60 % del máximo del suelo (barro más que pasto; asfalto nada), las
##   siguientes menos y nunca más del máximo; lo hundido se guarda; en la partida el Bradley baja el suelo y la
##   colisión bajo sus orugas, y el campo guardado lo trae.
## - GM-05 (JUG-269): ángulo de reposo: un pozo de paredes verticales y dos cráteres encimados quedan a lo sumo en
##   TALUS_M por metro, sin perder tierra y sin tocar lo bloqueado; en la partida el Bradley que cruza una trinchera
##   le derrumba el borde (tierra contra la pared).
## - GM-06 (JUG-270): senderos: un paso gasta poco; veinte pasos por el mismo lugar tumban el pasto y apisonan, sin
##   pasar del tope (no se dibujan tacos) y sin pisar la dirección de una huella de oruga; en asfalto no apisona.
## - GM-07 (JUG-271): pisadas: solo en suelo blando; una encima de otra la reemplaza; la oruga y el cráter las borran; si
##   el suelo baja, bajan; se guardan y se recuperan; en la partida, un soldado que cruza barro deja pisadas alternadas
##   (izquierda y derecha) hacia donde camina, y en el pasto ninguna.
## - GM-08 (JUG-272): relieve de la oruga en el barro: solo celdas de barro cerca del rectángulo pisado; la tierra corrida
##   es más ancha en el barro; las alturas que lee la placa siguen al terreno; se guarda; una trinchera saca las suyas; en
##   la partida el Bradley que cruza barro las crea bajo sus orugas y hunde más que en el pasto.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MORTAR_120: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_120.tres")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")


func run() -> void:
	_check_data()
	_check_ruts()
	_check_slump()
	_check_paths()
	_check_prints()
	_check_patches()
	await _check_bradley()
	await _check_mud_crossing()
	await _check_walker()


func _check_data() -> void:
	var map := MapData.create(96, "prueba_huellas")
	var grass := map.ground_layer_index("proc_grass")
	var asphalt := map.ground_layer_index("proc_asphalt")
	# Asfalto en la mitad x > 20.
	for iz in map.side():
		for ix in map.side():
			if map.vertex_position(ix, iz).x > 20.0:
				map.set_ground_word(map.index_of(ix, iz), MapData.FULL_WEIGHT << (8 * asphalt))
	var marks := GroundMarks.new()
	marks.setup(null, map)
	var at := Vector3(0.3, 0, 0.3)
	marks.stamp(at, Vector2(0, 1), 4.0, 0.53, marks.softness_at(at))
	var inside := marks.value_at(at)
	var beside := marks.value_at(at + Vector3(1.2, 0, 0))
	var edge := Color(0, 0, 0, 0)
	for k in 12:
		var c := marks.value_at(at + Vector3(0.53 * 0.5 + 0.02 * k, 0, 0))
		if c.a > edge.a:
			edge = c
	var ahead := marks.value_at(at + Vector3(0, 0, 2.5))
	# Dirección: +z es 90°, en la mitad de la franja de la oruga (0 a 0,5): 0,25.
	var direction_ok := absf(inside.g - 0.25) < 0.02
	marks.stamp(at, Vector2(0, 1), 4.0, 0.53, marks.softness_at(at))
	var twice := marks.value_at(at)
	var road_at := Vector3(30, 0, 0)
	marks.stamp(road_at, Vector2(1, 0), 4.0, 0.53, marks.softness_at(road_at))
	var road := marks.value_at(road_at)
	# Sobre el borde de dos cuadros (x = 32 - 48 = -16 es borde en un mapa de 96 m que empieza en -48).
	var before := marks.tile_count()
	var border := Vector3(-16.0, 0, 5.0)
	marks.stamp(border, Vector2(1, 0), 4.0, 0.53, 1.0)
	var crossed := marks.tile_count() == before + 1 and marks.value_at(border + Vector3(-1, 0, 0)).r > 0.3 \
		and marks.value_at(border + Vector3(1, 0, 0)).r > 0.3
	var copy := GroundMarks.new()
	copy.setup(null, map)
	copy.restore(marks.capture())
	var same := copy.tile_count() == marks.tile_count() and copy.value_at(at).is_equal_approx(twice) \
		and copy.value_at(border).is_equal_approx(marks.value_at(border))
	check(grass >= 0 and inside.r > 0.35 and inside.b > 0.9 and beside.r == 0.0 and beside.a == 0.0 and edge.a > 0.1
			and ahead.r == 0.0 and direction_ok and twice.r > inside.r and road.r < 0.06 and crossed and same,
		"GM-01: huella %.2f (pasto aplastado %.2f, dirección %.2f), al lado %.2f, tierra removida en el borde %.2f, delante %.2f; otra pasada %.2f; en asfalto %.2f; cruza cuadros %s; guardada y recuperada %s" % [
			inside.r, inside.b, inside.g, beside.r, edge.a, ahead.r, twice.r, road.r, crossed, same])
	# GM-03: la onda.
	var blast := Vector3(-30, 0, -30)
	var radius := GroundMarks.flatten_radius(MORTAR_120)
	marks.flatten(blast, radius)
	var near := marks.value_at(blast + Vector3(1.5, 0, 0))
	var east_dir := absf(near.g) < 0.02 or absf(near.g - 1.0) < 0.02
	var north := marks.value_at(blast + Vector3(0, 0, 1.5))
	var far := marks.value_at(blast + Vector3(radius * 1.3, 0, 0))
	marks.flatten(at, radius)
	var track_kept := absf(marks.value_at(at).g - 0.25) < 0.02 and marks.value_at(at).r == twice.r
	check(near.b > 0.9 and near.r == 0.0 and east_dir and absf(north.g - 0.25) < 0.02 and far.b == 0.0 and track_kept
			and radius > GroundMarks.flatten_radius(GRENADE),
		"GM-03: la onda del mortero (radio %.1f m; granada %.1f) tumba el pasto %.2f sin apisonar (%.2f), hacia afuera (al este %.2f, al norte %.2f), no más allá (%.2f); sobre una huella conserva su dirección %s" % [
			radius, GroundMarks.flatten_radius(GRENADE), near.b, near.r, near.g, north.g, far.b, track_kept])
	marks.free()
	copy.free()


func _check_ruts() -> void:
	var map := MapData.create(64, "prueba_surcos")
	var grass := map.ground_layer_index("proc_grass")
	var mud := map.ground_layer_index("proc_mud")
	var asphalt := map.ground_layer_index("proc_asphalt")
	for iz in map.side():
		for ix in map.side():
			var x := map.vertex_position(ix, iz).x
			var layer := asphalt if x > 15.0 else (mud if x < -15.0 else grass)
			map.set_ground_word(map.index_of(ix, iz), MapData.FULL_WEIGHT << (8 * layer))
	var ruts := TerrainRuts.new()
	ruts.setup(null, map)
	var spots: Array[Vector3] = [Vector3(-25, 0, 0), Vector3(0, 0, 0), Vector3(25, 0, 0)]
	var first: Array[float] = []
	var after: Array[float] = []
	var mud_max := TerrainRuts.DEPTH_BY_CATEGORY["mud"] as float
	# Una pasada: 22 pisadas de 0,2 m de una oruga de 4,3 m (como VehicleTrackMarker).
	for pass_index in 4:
		for spot in spots:
			for k in 22:
				ruts.sink(spot + Vector3(0, 0, -2.0 + k * 0.2), Vector2(0, 1), 4.3, 0.53, 0.2 / 4.3)
		if pass_index == 0:
			for spot in spots:
				first.append(-map.height_at(spot))
	for spot in spots:
		after.append(-map.height_at(spot))
	var copy := TerrainRuts.new()
	copy.setup(null, map)
	copy.restore(ruts.capture())
	var kept := is_equal_approx(copy.sunk_at(spots[0]), ruts.sunk_at(spots[0]))
	check(first[0] > mud_max * 0.45 and first[0] < mud_max * 0.8 and first[1] > 0.0 and first[1] < first[0] and first[2] == 0.0
			and after[0] > first[0] and after[0] <= mud_max + 1e-4 and after[2] == 0.0 and kept,
		"GM-04: una pasada hunde barro %.3f m, pasto %.3f, asfalto %.3f; cuatro pasadas barro %.3f (máximo %.2f), pasto %.3f; guardado %s" % [
			first[0], first[1], first[2], after[0], mud_max, after[1], kept])
	ruts.free()
	copy.free()


func _check_paths() -> void:
	var map := MapData.create(64, "prueba_senderos")
	map.ground_layer_index("proc_grass")
	var marks := GroundMarks.new()
	marks.setup(null, map)
	var at := Vector3(5.1, 0, 5.1)
	marks.wear(at, Vector2(1, 0), 1.0)
	var once := marks.value_at(at)
	for k in 19:
		marks.wear(at, Vector2(1, 0), 1.0)
	var many := marks.value_at(at)
	for k in 40:
		marks.wear(at, Vector2(1, 0), 1.0)
	var lots := marks.value_at(at)
	var track_at := Vector3(-10.1, 0, -10.1)
	marks.stamp(track_at, Vector2(0, 1), 4.0, 0.53, 1.0)
	var track_before := marks.value_at(track_at)
	for k in 10:
		marks.wear(track_at, Vector2(1, 0), 1.0)
	var track_after := marks.value_at(track_at)
	var hard := Vector3(20.1, 0, 20.1)
	marks.wear(hard, Vector2(1, 0), 0.0)
	marks.wear(hard + Vector3(1, 0, 0), Vector2(1, 0), 0.06)
	var on_asphalt := marks.value_at(hard + Vector3(1, 0, 0))
	check(once.b < 0.15 and once.r < 0.05 and many.b > 0.8 and many.r > 0.1 and lots.r <= GroundMarks.WEAR_R_MAX + 0.01
			and absf(track_after.g - track_before.g) < 0.01 and track_after.r >= track_before.r and on_asphalt.r < 0.03,
		"GM-06: un paso: pasto %.2f, apisonado %.2f; veinte: %.2f, %.2f; sesenta: apisonado %.2f (tope %.2f); sobre una huella la dirección queda (%.2f → %.2f); en asfalto apisona %.2f" % [
			once.b, once.r, many.b, many.r, lots.r, GroundMarks.WEAR_R_MAX, track_before.g, track_after.g, on_asphalt.r])
	marks.free()


func _check_prints() -> void:
	var map := MapData.create(64, "prueba_pisadas")
	map.ground_layer_index("proc_grass")
	var mud := map.ground_layer_index("brown_mud")
	_paint_mud(map, mud, -20.0, 20.0)
	var prints := Footprints.new()
	prints.setup(null, map)
	tree.root.add_child(prints)
	var soft := prints.soft_at(Vector3(0, 0, 0))
	var on_grass := prints.soft_at(Vector3(28, 0, 0))
	var refused := not prints.add(Vector3(28, 0, 0), Vector2(1, 0), 1.0, on_grass)
	for k in 10:
		prints.add(Vector3(k * 0.7, 0, 0.1 if k % 2 == 0 else -0.1), Vector2(1, 0), 1.0 if k % 2 == 0 else -1.0, soft)
	prints.add(Vector3(0.05, 0, 0.1), Vector2(0, 1), 1.0, soft)
	var overlapped := prints.count()
	var saved := prints.capture()
	var empty := Footprints.new()
	empty.setup(null, map)
	refused = refused and empty.capture().is_empty()
	empty.free()
	var copy := Footprints.new()
	copy.setup(null, map)
	copy.restore(saved)
	var a := prints.near(Vector3(2.8, 0, 0.1), 0.05)
	var b := copy.near(Vector3(2.8, 0, 0.1), 0.05)
	var same := copy.count() == overlapped and a.size() == 1 and b.size() == 1 and absf(angle_difference(a[0]["yaw"], b[0]["yaw"])) < 0.001 \
		and is_equal_approx(a[0]["foot"], b[0]["foot"]) and absf(float(a[0]["strength"]) - float(b[0]["strength"])) < 0.001
	# El suelo baja 10 cm: la pisada baja con él.
	var y_before := _print_height(prints)
	for i in map.heights.size():
		map.heights[i] -= 0.1
	prints.reseat(Rect2i(0, 0, map.side(), map.side()))
	var dropped := y_before - _print_height(prints)
	prints.erase_rect(Vector3(0.7, 0, 0), Vector2(1, 0), 2.0, 0.53)
	var after_track := prints.count()
	prints.erase_circle(Vector3(4.2, 0, 0), 1.0)
	var after_crater := prints.count()
	# El tope: la más vieja deja lugar.
	for k in Footprints.MAX_PRINTS + 50:
		prints.add(Vector3(-19.0 + 0.4 * (k % 95), 0, -20.0 + 0.5 * (k / 95)), Vector2(1, 0), 1.0, 1.0)
	check(soft > 0.95 and on_grass == 0.0 and refused and overlapped == 10 and same and absf(dropped - 0.1) < 0.001
			and after_track == 7 and after_crater == 4 and prints.count() <= Footprints.MAX_PRINTS,
		"GM-07: barro %.2f, pasto %.2f (no marca %s); encimadas quedan %d de 11; guardadas y recuperadas %s; el suelo baja y bajan %.2f m; tras la oruga %d, tras el cráter %d; lleno %d (tope %d)" % [
			soft, on_grass, refused, overlapped, same, dropped, after_track, after_crater, prints.count(), Footprints.MAX_PRINTS])
	copy.free()
	prints.free()


func _check_patches() -> void:
	var map := MapData.create(64, "prueba_relieve")
	map.ground_layer_index("proc_grass")
	_paint_mud(map, map.ground_layer_index("brown_mud"), -20.0, 0.0)
	var patches := RutPatches.new()
	patches.setup(null, map)
	var added := patches.cover(Vector3(-10.5, 0, 0.5), Vector2(0, 1), 4.0, 0.53, 0.42)
	var again := patches.cover(Vector3(-10.5, 0, 0.5), Vector2(0, 1), 4.0, 0.53, 0.42)
	var on_grass := patches.cover(Vector3(15, 0, 0), Vector2(0, 1), 4.0, 0.53, 0.42)
	var here := patches.has_cell_at(Vector3(-10.5, 0, 0.5)) and patches.has_cell_at(Vector3(-11.1, 0, 1.5)) and not patches.has_cell_at(Vector3(-5, 0, 0))
	# La altura que lee la placa (un vértice de más a cada lado).
	map.heights[map.index_of(21, 32)] = -0.2
	patches._on_heights_changed(Rect2i(21, 32, 1, 1))
	var key := Vector2i(0, 1)
	var layer: int = patches._layer_of.get(key, -1)
	var read := patches._height_images[layer].get_pixel(21 + 1, 0 + 1).r if layer >= 0 else INF
	var copy := RutPatches.new()
	copy.setup(null, map)
	copy.restore(patches.capture())
	var same := copy.cell_count() == patches.cell_count() and copy.has_cell_at(Vector3(-10.5, 0, 0.5))
	# Más celdas que el lugar inicial.
	for x in range(-18, -2, 2):
		copy.cover(Vector3(x, 0, 0), Vector2(0, 1), 60.0, 0.53, 0.42)
	var grown := copy.cell_count()
	copy.clear()
	copy.capture()
	var marks := GroundMarks.new()
	marks.setup(null, map)
	marks.stamp(Vector3(-10, 0, 0), Vector2(0, 1), 4.0, 0.53, 1.0, 0.42)
	marks.stamp(Vector3(10, 0, 0), Vector2(0, 1), 4.0, 0.53, 1.0)
	var wide := marks.value_at(Vector3(-10 + 0.265 + 0.25, 0, 0)).a
	var narrow := marks.value_at(Vector3(10 + 0.265 + 0.25, 0, 0)).a
	check(added >= 12 and added <= 30 and again == 0 and on_grass == 0 and here and absf(read + 0.2) < 0.001 and same
			and grown > RutPatches.START_CELLS and copy.cell_count() == 0 and wide > 0.4 and narrow == 0.0,
		"GM-08: %d celdas de barro con relieve (otra vez %d, en pasto %d); la placa lee la altura %.2f; guardadas %s; crecen a %d; tierra corrida a 25 cm: barro %.2f, lo demás %.2f" % [
			added, again, on_grass, read, same, grown, wide, narrow])
	marks.free()
	copy.free()
	patches.free()


func _check_mud_crossing() -> void:
	var map := MapData.create(96, "prueba_barro_bradley")
	map.ground_layer_index("proc_grass")
	_paint_mud(map, map.ground_layer_index("brown_mud"), -40.0, 40.0)
	map.add_spawn("A", Vector3(0, 0, 0), 0.0, 1)
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var v: TrackedVehicle = lab.vehicle_force.vehicles[0] if lab.vehicle_force != null and not lab.vehicle_force.vehicles.is_empty() else null
	if v == null:
		check(false, "GM-08: la partida tiene un Bradley")
	else:
		await h.wait_physics(60)
		var start := v.global_position
		for i in 180:
			v.set_drive(0.35, 0.0)
			await tree.physics_frame
		v.set_drive(0.0, 0.0)
		await h.wait_physics(20)
		lab.terrain_ruts.flush()
		var moved := start.distance_to(v.global_position)
		var forward := (v.global_position - start).normalized()
		var right := forward.cross(Vector3.UP)
		var gauge := absf(v.rig.track_x(1) - v.rig.track_x(-1))
		var at := v.global_position - forward * (moved * 0.5) - right * gauge * 0.5
		var sunk := 0.0
		for k in range(-8, 9):
			sunk = maxf(sunk, lab.terrain_ruts.sunk_at(at + forward * k * 0.4))
		var covered := lab.rut_patches.has_cell_at(at)
		var berm := 0.0
		for k in 12:
			berm = maxf(berm, lab.ground_marks.value_at(at - right * (0.265 + 0.04 * k)).a)
		var trench := lab.trenches.add_trench(PackedVector3Array([at - right * 6.0, at + right * 6.0]))
		var before := lab.rut_patches.cell_count()
		lab.footprints.add(at, Vector2(1, 0), 1.0, 1.0)
		lab.footprints.add(at + right * gauge * 0.5 - forward * 3.0, Vector2(1, 0), 1.0, 1.0)
		trench.dig_all()
		lab.trenches.mark_dirty(trench)
		for i in 240:
			if not lab.terrain.cutouts.is_empty():
				break
			await tree.physics_frame
		await h.wait_physics(5)
		var prints_left := lab.footprints.near(at, 0.1).size() == 0 and lab.footprints.near(at + right * gauge * 0.5 - forward * 3.0, 0.1).size() == 1
		check(prints_left and moved > 2.0 and covered and sunk > 0.1 and berm > 0.4 and before > 20 and not lab.rut_patches.has_cell_at(at)
				and lab.rut_patches.cell_count() < before and lab.rut_patches.cell_count() > 0,
			"GM-08: el Bradley anduvo %.1f m por el barro: hunde %.3f m, tierra corrida %.2f, celda con relieve bajo la oruga %s; una trinchera saca las suyas (%d → %d) y la pisada que tapa %s" % [
				moved, sunk, berm, covered, before, lab.rut_patches.cell_count(), prints_left])
	h.lab.queue_free()
	await tree.process_frame
	await h.dispose()
	MapLab.pending_map = null


static func _paint_mud(map: MapData, layer: int, from_x: float, to_x: float) -> void:
	for iz in map.side():
		for ix in map.side():
			var x := map.vertex_position(ix, iz).x
			if x >= from_x and x <= to_x:
				map.set_ground_word(map.index_of(ix, iz), MapData.FULL_WEIGHT << (8 * layer))


static func _print_height(prints: Footprints) -> float:
	return float(prints.near(Vector3(2.8, 0, 0.1), 0.05)[0]["height"])


func _check_walker() -> void:
	var map := MapData.create(96, "prueba_pisadas_partida")
	map.ground_layer_index("proc_grass")
	_paint_mud(map, map.ground_layer_index("brown_mud"), -12.0, 12.0)
	map.add_spawn("A", Vector3(-10, 0, 0), 0.0, 1)
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var walker: Soldier = null
	for soldier in lab.registry.soldiers():
		if soldier.faction_id == "A" and not soldier.is_aboard():
			walker = soldier
			break
	if walker == null:
		check(false, "GM-07: la partida tiene un soldado a pie")
	else:
		# Primero sin ver los pies (la cámara lejos): va por pasos.
		var camera := Camera3D.new()
		lab.add_child(camera)
		camera.make_current()
		camera.look_at_from_position(Vector3(0, 200, 90), Vector3(0, 200, 100))
		walker.global_position = lab.map.on_ground(Vector3(-10, 0, 8))
		await h.wait_physics(5)
		lab.footprints.clear()
		lab.dispatcher.submit(h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], Vector3(24, 0, 8)))
		await h.wait_physics(150)
		var far := _line_of(lab.footprints, walker)
		var far_feet := lab.footprints.placed_by_feet
		# Después mirándolo de cerca: donde se apoya el pie.
		lab.footprints.clear()
		for i in 150:
			camera.look_at_from_position(walker.global_position + Vector3(0, 3, 6), walker.global_position + Vector3.UP)
			await tree.physics_frame
		var close := _line_of(lab.footprints, walker)
		var close_feet := lab.footprints.placed_by_feet
		for i in 1500:
			if walker.global_position.x > 21.0:
				break
			await tree.physics_frame
		var on_grass := 0
		for x in range(15, 40):
			on_grass += lab.footprints.near(Vector3(x, 0, 8), 1.0).size()
		check(int(far["count"]) >= 3 and int(far["left"]) > 0 and int(far["right"]) > 0 and far_feet == 0 and float(far["worst"]) < 0.6
				and int(close["count"]) >= 3 and int(close["left"]) > 0 and int(close["right"]) > 0 and close_feet >= int(close["count"]) * 0.7
				and on_grass == 0 and not lab.footprints.capture().is_empty() and walker.global_position.x > 20.0,
			"GM-07: en la partida, de lejos %s; de cerca %s (%d por el pie de la animación); en el pasto %d; el soldado llegó a x %.1f; %.1f µs por cuadro" % [
				far, close, close_feet, on_grass, walker.global_position.x, float(lab.footprints.usec) / maxi(Engine.get_process_frames(), 1)])
	h.lab.queue_free()
	await tree.process_frame
	await h.dispose()
	MapLab.pending_map = null


## Pisadas cerca del soldado: cuántas, de cada pie, y el peor desvío de su rumbo respecto a +x (rad).
func _line_of(prints: Footprints, soldier: Soldier) -> Dictionary:
	var out := {"count": 0, "left": 0, "right": 0, "worst": 0.0}
	for one in prints.near(soldier.global_position, 14.0):
		out["count"] += 1
		out["left" if float(one["foot"]) < 0.0 else "right"] += 1
		out["worst"] = snappedf(maxf(out["worst"], absf(angle_difference(float(one["yaw"]), -PI * 0.5))), 0.01)
	return out


func _check_slump() -> void:
	var map := MapData.create(32, "prueba_reposo")
	var side := map.side()
	# Pozo cuadrado de 2 m de hondo y paredes verticales.
	for iz in range(14, 19):
		for ix in range(14, 19):
			map.heights[map.index_of(ix, iz)] = -2.0
	var blocked_index := map.index_of(13, 16)
	var total_before := 0.0
	for h in map.heights:
		total_before += h
	var before := TerrainSlump.steepest(map, Rect2i(0, 0, side, side))
	var is_blocked := func(index: int) -> bool: return index == blocked_index
	var changed := TerrainSlump.relax(map, Rect2i(14, 14, 5, 5), is_blocked)
	var after := TerrainSlump.steepest(map, Rect2i(0, 0, side, side), is_blocked)
	var total_after := 0.0
	for h in map.heights:
		total_after += h
	var kept := map.heights[blocked_index] == 0.0
	# Dos cráteres de 155 mm encimados.
	var map2 := MapData.create(48, "prueba_reposo_crateres")
	var base := map2.heights.duplicate()
	TerrainCrater.apply(map2, base, Vector3(0, 0, 0), 3.0, 1.6)
	TerrainCrater.apply(map2, base, Vector3(2.0, 0, 0.5), 3.0, 1.6)
	var crater_before := TerrainSlump.steepest(map2, Rect2i(0, 0, map2.side(), map2.side()))
	TerrainSlump.relax(map2, Rect2i(14, 14, 20, 20))
	var crater_after := TerrainSlump.steepest(map2, Rect2i(0, 0, map2.side(), map2.side()))
	check(before >= 2.0 and changed.size != Vector2i.ZERO and after <= TerrainSlump.TALUS_M + 0.05
			and absf(total_after - total_before) < 0.01 and kept and crater_after <= maxf(TerrainSlump.TALUS_M + 0.05, crater_before),
		"GM-05: pozo de paredes verticales: pendiente %.2f → %.2f m por metro (reposo %.2f); tierra %.3f → %.3f; lo bloqueado no se toca %s; cráteres encimados %.2f → %.2f" % [
			before, after, TerrainSlump.TALUS_M, total_before, total_after, kept, crater_before, crater_after])


func _check_bradley() -> void:
	var map := MapData.create(128, "prueba_huellas_bradley")
	map.ground_layer_index("proc_grass")
	map.add_spawn("A", Vector3(-20, 0, 0), 0.0, 2)
	map.add_spawn("B", Vector3(50, 0, 55), 0.0, 1)
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var v: TrackedVehicle = lab.vehicle_force.vehicles[0] if lab.vehicle_force != null and not lab.vehicle_force.vehicles.is_empty() else null
	if v == null:
		check(false, "GM-02: la partida tiene un Bradley")
		h.lab.queue_free()
		await tree.process_frame
		await h.dispose()
		MapLab.pending_map = null
		return
	await h.wait_physics(60)
	var start := v.global_position
	for i in 180:
		v.set_drive(0.35, 0.0)
		await tree.physics_frame
	v.set_drive(0.0, 0.0)
	await h.wait_physics(5)
	var moved := start.distance_to(v.global_position)
	var forward := -v.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var gauge := absf(v.rig.track_x(1) - v.rig.track_x(-1))
	# Detrás del vehículo, a mitad del recorrido.
	var behind := v.global_position - forward * (moved * 0.5 + 2.0)
	var left_track := lab.ground_marks.value_at(behind - right * gauge * 0.5).r
	var right_track := lab.ground_marks.value_at(behind + right * gauge * 0.5).r
	var between := lab.ground_marks.value_at(behind).r
	var material := lab.terrain.terrain_material() as ShaderMaterial
	var drawn: bool = material != null and material.get_shader_parameter("has_marks")
	var saved := not lab.ground_marks.capture().is_empty()
	# GM-04 en la partida: surco bajo las orugas (alturas y colisión) que entra en lo que se guarda.
	lab.terrain_ruts.flush()
	await h.wait_physics(2)
	var rut_point := behind - right * gauge * 0.5
	var sunk := lab.terrain_ruts.sunk_at(rut_point)
	var space := v.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(rut_point + Vector3.UP * 3.0, rut_point - Vector3.UP * 3.0, 1)
	var hit := space.intersect_ray(ray)
	var collision_down: bool = not hit.is_empty() and (hit["position"] as Vector3).y < -sunk * 0.3
	var undo: Dictionary = lab.craters.terrain_undo({})
	var in_undo := Marshalls.base64_to_raw(str(undo.get("index", ""))).size() > 0
	check(sunk > 0.02 and collision_down and in_undo,
		"GM-04: en la partida el surco bajo la oruga hunde %.3f m; la colisión baja (%.3f) %s; entra en el campo guardado %s" % [
			sunk, (hit["position"] as Vector3).y if not hit.is_empty() else INF, collision_down, in_undo])
	# GM-05 en la partida: una trinchera cavada atravesada delante del Bradley; la cruza y le derrumba el borde.
	var ahead := v.global_position + forward * 7.0
	var trench := lab.trenches.add_trench(PackedVector3Array([ahead - right * 6.0, ahead + right * 6.0]))
	trench.dig_all()
	lab.trenches.rebuild(trench)
	lab.trenches.finish_jobs()
	await h.wait_physics(5)
	var crumbles_before := lab.trenches.edge_crumbles
	for i in 240:
		v.set_drive(0.4, 0.0)
		await tree.physics_frame
	v.set_drive(0.0, 0.0)
	var fill := 0.0
	for n in trench.section_count():
		fill = maxf(fill, maxf(trench.fill_left[n], trench.fill_right[n]))
	check(lab.trenches.edge_crumbles > crumbles_before and fill > 0.05,
		"GM-05: el Bradley cruza la trinchera y le derrumba el borde: %d derrumbes, hasta %.2f m de tierra contra la pared" % [
			lab.trenches.edge_crumbles - crumbles_before, fill])
	# GM-03 en la partida: un mortero en el pasto lo tumba; los soldados lo doblan.
	var shot := lab.map.on_ground(Vector3(30, 0, -30))
	lab.explosions.detonate(MORTAR_120, shot)
	var blasted := lab.ground_marks.value_at(shot + Vector3(2, 0, 0)).b
	await h.wait_physics(2)
	var grass_material := lab.terrain.grass._material
	var points: int = grass_material.get_shader_parameter("trail_count") if grass_material != null else 0
	var grass_marks: bool = grass_material != null and grass_material.get_shader_parameter("has_marks")
	# Los que van en el Bradley no pisan el pasto (JUG-270).
	var on_foot := 0
	for soldier in lab.registry.soldiers():
		if not soldier.is_aboard():
			on_foot += 1
	check(blasted > 0.9 and points >= on_foot and on_foot > 0 and grass_marks,
		"GM-03: en la partida el mortero tumba el pasto (%.2f); %d puntos de pasto doblado por %d soldados a pie (%d en total); el pasto lee la máscara %s" % [
			blasted, points, on_foot, lab.registry.soldiers().size(), grass_marks])
	check(moved > 3.0 and left_track > 0.3 and right_track > 0.3 and between == 0.0 and drawn and saved,
		"GM-02: el Bradley anduvo %.1f m: huella izquierda %.2f, derecha %.2f, entre las orugas %.2f (trocha %.2f m); el terreno la dibuja %s; se guarda %s" % [
			moved, left_track, right_track, between, gauge, drawn, saved])
	h.lab.queue_free()
	await tree.process_frame
	await h.dispose()
	MapLab.pending_map = null
