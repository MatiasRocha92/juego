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

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MORTAR_120: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_120.tres")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")


func run() -> void:
	_check_data()
	_check_ruts()
	_check_slump()
	_check_paths()
	await _check_bradley()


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
