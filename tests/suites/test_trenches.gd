extends TestSuite

## JUG-117/118 (D309, D310): trincheras trazadas por el jugador (doc 12).
## - TR-01: datos: longitud, tiras, rampas en los extremos, cavar hasta el máximo, la tierra caída no pasa
##   del 90 % de lo cavado, y guardar/cargar devuelve lo mismo.
## - TR-02: en el laboratorio de cráteres, una trinchera en L cavada: hay cuerpo, el terreno se recorta, un
##   rayo hacia abajo en el medio de cada tramo y en el codo da en el fondo a DEPTH bajo el suelo, y en
##   ningún punto de dentro se cae al pozo del recorte (el fondo y las paredes cubren todo lo recortado).
## - TR-03: un soldado mandado al fondo entra por la rampa y queda con los pies en el fondo.
## - TR-04: protege: la línea desde 30 m (a 1,2 m del suelo) hasta 1 m sobre el fondo choca antes de
##   llegar; desde encima llega; los ojos de un soldado de pie en el fondo ven por encima del parapeto.
## - TR-05: explosiones: un mortero de 82 mm dentro deja poca tierra (≤ 0,3 m); un proyectil de 155 mm a
##   2 m del lado hace ceder las paredes (la del lado del impacto, más de la mitad de lo cavado; la otra,
##   menos) y no toca las tiras lejanas; el parapeto de la pared que cedió baja.
## - TR-06: el trazado no cruza casas ni sale del mapa (TrenchPlanner.valid_segment).
## - TR-07: talud y parapeto: entre el borde del fondo y el de arriba, el rayo da en la pared a media
##   altura; junto al borde, en el parapeto (unos BERM_HEIGHT sobre el suelo); bajo el parapeto no hay pasto.
## - TR-08: coberturas: la trinchera da superficies de cobertura de las que se dispara por encima, y
##   CoverService ofrece sitios en su fondo.
## - TR-09: dos trincheras que se cruzan se abren la una a la otra (por el fondo de cada una se ve de un
##   lado al otro del cruce, sin pozo); al borrar una (como con Supr), la otra recupera su pared y el
##   terreno su recorte.
## - TR-10: textura de barro: el material de la trinchera y la tierra de los cráteres usan la textura de la
##   categoría «mud» de la biblioteca (si hay alguna).
## - TR-12 (JUG-178, D398–D400): sin techo invisible. Con tiras derrumbadas en medio, ninguna celda del hueco
##   (rejilla de alturas de cada trinchera, más de 0,4 m bajo el suelo) tiene encima algo que la tape: el rayo
##   hacia abajo llega a su fondo; la tira derrumbada no tiene hueco; ningún trozo del terreno tiene más
##   recortes de los que dibuja su shader.
## - TR-11: «Guardar el campo en el mapa» guarda la trinchera con su tierra caída y al volver a probar el
##   mapa está igual; «Borrar el campo» la quita también de la partida en curso.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const NAV_TIMEOUT_FRAMES: int = 6000
const TEST_ID: String = "prueba_trinchera"


func run() -> void:
	_check_data()
	MapLab.pending_map = MapLab.crater_lab_map()
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var trench := await _check_geometry(lab)
	if trench != null:
		await _check_soldier(lab, trench)
		_check_protection(lab, trench)
		_check_batter_and_berm(lab, trench)
		_check_cover(lab, trench)
		_check_mud(lab, trench)
		await _check_crossing(lab, trench)
		await _check_fragments(lab, trench)
		await _check_collapse(lab, trench)
		await _check_no_roof(lab, trench)
	_check_planner(lab)
	_check_planner_obstacles(lab)
	await h.dispose()
	_check_obstacles()
	_check_removed_soil()
	await _check_saved_field()
	DirAccess.remove_absolute(MapData.path_for(TEST_ID))


func _check_data() -> void:
	var trench := Trench.create("T", PackedVector3Array([Vector3(0, 5, 0), Vector3(10, 7, 0), Vector3(10, 0, 6)]))
	var ramp := trench.max_depth(0)
	var middle := trench.max_depth(trench.section_count() / 2)
	trench.dig(10, 9.0)
	var dug := trench.dug[10]
	trench.collapse(10, 5.0, 0.2)
	var capped := is_equal_approx(trench.fill_left[10], dug * Trench.MAX_FILL_SHARE) and is_equal_approx(trench.fill_right[10], 0.2)
	var back := Trench.from_dict(trench.to_dict())
	var same := back.length == trench.length and back.dug == trench.dug and back.fill_left == trench.fill_left
	check(is_equal_approx(trench.length, 16.0) and trench.section_count() == 32 and ramp < 0.3 and is_equal_approx(middle, Trench.DEPTH)
			and is_equal_approx(dug, Trench.DEPTH) and capped and same,
		"TR-01: 16 m en %d tiras; rampa %.2f m, medio %.2f m; cavar 9 m deja %.2f; tierra izq. %.2f (tope %.2f) der. %.2f; guardar y cargar igual %s" % [
			trench.section_count(), ramp, middle, dug, trench.fill_left[10], dug * Trench.MAX_FILL_SHARE, trench.fill_right[10], same])


## Hasta que acaba el horneado que se lance a partir de ahora (el contador sube al lanzarlo, no al acabar).
func _wait_bake(lab: MapLab) -> bool:
	var baked: Array[bool] = [false]
	var rebakes := lab.nav_rebakes
	var on_baked := func() -> void:
		if lab.nav_rebakes > rebakes:
			baked[0] = true
	lab.navigation_region.bake_finished.connect(on_baked)
	for frame in NAV_TIMEOUT_FRAMES:
		await tree.physics_frame
		if baked[0]:
			break
	lab.navigation_region.bake_finished.disconnect(on_baked)
	for frame in 5:
		await tree.physics_frame
	return baked[0]


func _check_geometry(lab: MapLab) -> Trench:
	var cuts_before := lab.terrain.cutouts.size()
	var line := PackedVector3Array([lab.map.on_ground(Vector3(4, 0, 16)), lab.map.on_ground(Vector3(14, 0, 16)), lab.map.on_ground(Vector3(14, 0, 8))])
	var trench := lab.trenches.add_trench(line)
	trench.dig_all()
	lab.trenches.mark_dirty(trench)
	await _wait_bake(lab)
	var space := lab.get_world_3d().direct_space_state
	var depths := PackedStringArray()
	var good := true
	for point: Vector3 in [Vector3(9, 0, 16), Vector3(14, 0, 16), Vector3(14, 0, 11.5)]:
		var depth := lab.map.height_at(point) - _floor_y(space, point)
		depths.append("%.2f" % depth)
		good = good and absf(depth - Trench.DEPTH) < 0.1
	var holes := _holes(lab, space, lab.terrain.cutouts.slice(cuts_before), Rect2(2, 6, 19, 12))
	var body := lab.trenches.body_of(trench)
	check(body != null and lab.terrain.cutouts.size() >= cuts_before + 2 and good and holes.x > 100 and holes.y == 0,
		"TR-02: cuerpo %s; recortes %d -> %d; fondo bajo el suelo en medio de cada tramo y en el codo %s m; %d puntos dentro, %d sin fondo" % [
			body != null, cuts_before, lab.terrain.cutouts.size(), depths, holes.x, holes.y])
	return trench


## Puntos dentro de `cuts` (rejilla de 0,25 m en `area`) y cuántos caen al pozo del recorte.
func _holes(lab: MapLab, space: PhysicsDirectSpaceState3D, cuts: Array[Dictionary], area: Rect2) -> Vector2i:
	var holes := 0
	var probes := 0
	for x in range(0, ceili(area.size.x * 4.0)):
		for z in range(0, ceili(area.size.y * 4.0)):
			var p := Vector3(area.position.x + x * 0.25, 0.0, area.position.y + z * 0.25)
			if not MapTerrain.in_cutout(cuts, p):
				continue
			probes += 1
			if lab.map.height_at(p) - _floor_y(space, p) > Trench.DEPTH + 0.2:
				holes += 1
	return Vector2i(probes, holes)


func _floor_y(space: PhysicsDirectSpaceState3D, point: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, 20.0, point.z), Vector3(point.x, -60.0, point.z), 1)
	var hit := space.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -60.0


func _check_soldier(lab: MapLab, trench: Trench) -> void:
	var soldier := lab.player_units[0]
	var target := Vector3(9, 0, 16)
	target.y = lab.map.height_at(target) - Trench.DEPTH
	var order := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, soldier.faction_id, [soldier.entity_id] as Array[String], target)
	var accepted := not lab.dispatcher.submit(order).accepted_actor_ids.is_empty()
	for frame in 60 * 25:
		await tree.physics_frame
		if frame > 30 and not soldier.locomotion.is_moving:
			break
	var space := lab.get_world_3d().direct_space_state
	var feet := soldier.global_position
	var floor_y := _floor_y(space, feet)
	var below := lab.map.height_at(feet) - feet.y
	var on_floor := absf(feet.y - floor_y) < 0.15
	check(accepted and GroundMath.flat_distance(feet, target) < 1.0 and on_floor and below > Trench.DEPTH - 0.2,
		"TR-03: orden aceptada %s; llega a %.2f m del punto; pies %.2f m bajo el suelo, a %.2f m del fondo" % [
			accepted, GroundMath.flat_distance(feet, target), below, feet.y - floor_y])


func _check_protection(lab: MapLab, trench: Trench) -> void:
	var space := lab.get_world_3d().direct_space_state
	var floor_y := lab.map.height_at(Vector3(9, 0, 16)) - Trench.DEPTH
	var inside := Vector3(9, floor_y + 1.0, 16)
	var outside := Vector3(9, 0, 46)
	outside.y = lab.map.height_at(outside) + 1.2
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(outside, inside, 1))
	var above := space.intersect_ray(PhysicsRayQueryParameters3D.create(inside + Vector3.UP * 10.0, inside, 1))
	var eyes := Vector3(9, floor_y + Posture.EYE_HEIGHTS[Posture.Stance.STANDING], 16)
	var view := space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, outside, 1))
	check(not hit.is_empty() and (hit["position"] as Vector3).distance_to(inside) > 0.3 and above.is_empty() and view.is_empty(),
		"TR-04: la línea desde 30 m hasta 1 m sobre el fondo choca %s (en %s); desde encima llega %s; de pie en el fondo ve por encima del parapeto %s" % [
			not hit.is_empty(), hit.get("position", "-"), above.is_empty(), view.is_empty()])


func _check_batter_and_berm(lab: MapLab, trench: Trench) -> void:
	var space := lab.get_world_3d().direct_space_state
	# Primer tramo: a lo largo de x en z = 16; su izquierda es -z (UP × +x).
	var ground := lab.map.height_at(Vector3(9, 0, 16))
	var on_slope := _floor_y(space, Vector3(9, 0, 16 - 0.83))
	var slope_ok := on_slope > ground - Trench.DEPTH + 0.1 and on_slope < ground - 0.1
	var crest := Vector3(9, 0, 16 - Trench.top_half() - Trench.BERM_CREST)
	var berm := _floor_y(space, crest) - lab.map.height_at(crest)
	var berm_ok := absf(berm - Trench.BERM_HEIGHT) < 0.05
	var bare := 0
	var grass := lab.terrain.grass
	var clumps := grass.clump_positions() if grass != null else PackedVector3Array()
	for p in clumps:
		if absf(p.x - 9.0) < 4.0 and absf(p.z - (16.0 - Trench.top_half() - 0.5)) < 0.3:
			bare += 1
	check(slope_ok and berm_ok and bare == 0 and not lab.terrain.grass_clear.is_empty(),
		"TR-07: entre el borde del fondo y el de arriba la pared está a %.2f m bajo el suelo (fondo a %.2f); el parapeto sube %.2f m (%.2f); matas de pasto bajo el parapeto %d (de %d en el mapa)" % [
			ground - on_slope, Trench.DEPTH, berm, Trench.BERM_HEIGHT, bare, clumps.size()])


func _check_cover(lab: MapLab, trench: Trench) -> void:
	var volumes := lab.trenches.cover_volumes_of(trench)
	var faces := 0
	var fire_over := true
	for face in lab.cover.surfaces():
		if str(face["owner_id"]).begins_with(trench.trench_id + "#"):
			faces += 1
			fire_over = fire_over and bool(face["can_fire_over"])
	var floor_y := lab.map.height_at(Vector3(9, 0, 16)) - Trench.DEPTH
	var spots := lab.cover.candidates_near(Vector3(9, floor_y, 16), 2.0)
	var in_trench := 0
	for spot in spots:
		if spot.owner_id.begins_with(trench.trench_id + "#") and spot.position.y < floor_y + 0.4 and absf(spot.position.z - 16.0) < 0.4:
			in_trench += 1
	check(volumes.size() >= 4 and faces >= 4 and fire_over and in_trench > 0,
		"TR-08: %d cajas de cobertura, %d superficies (se dispara por encima %s); %d sitios ofrecidos en el fondo junto a (9, 16)" % [
			volumes.size(), faces, fire_over, in_trench])


func _check_mud(lab: MapLab, trench: Trench) -> void:
	var has_library := not TextureLibrary.ids("mud").is_empty()
	var material := lab.trenches.earth_material()
	var terrain_material := lab.terrain.terrain_material() as ShaderMaterial
	var crater_mud: bool = terrain_material != null and bool(terrain_material.get_shader_parameter("has_mud"))
	# JUG-177 (D396): tierra en las paredes y barro con charcos en el fondo (trench_earth.gdshader).
	var trench_mud: bool = material.get_shader_parameter("earth_albedo") != null and material.get_shader_parameter("mud_albedo") != null
	check(not has_library or (trench_mud and crater_mud),
		"TR-10: barro en la biblioteca %s; trinchera con textura %s; tierra de los cráteres con barro %s" % [has_library, trench_mud, crater_mud])


func _check_crossing(lab: MapLab, trench: Trench) -> void:
	var space := lab.get_world_3d().direct_space_state
	var cuts_before := lab.terrain.cutouts.size()
	var floor_y := lab.map.height_at(Vector3(9, 0, 16)) - Trench.DEPTH
	var y := floor_y + 0.6
	var cross := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(9, 0, 9)), lab.map.on_ground(Vector3(9, 0, 23))]))
	cross.dig_all()
	lab.trenches.mark_dirty(cross)
	await _wait_bake(lab)
	space = lab.get_world_3d().direct_space_state
	var along_b := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(9, y, 13.5), Vector3(9, y, 18.5), 1))
	var along_a := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(6.5, y, 16), Vector3(11.5, y, 16), 1))
	var holes := _holes(lab, space, lab.terrain.cutouts.slice(cuts_before - 2), Rect2(2, 6, 19, 18))
	var open := along_a.is_empty() and along_b.is_empty() and holes.y == 0
	lab.trenches.remove_trench(trench_for(lab, cross))
	for frame in 3:
		await tree.physics_frame
	space = lab.get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(9, y, 16), Vector3(9, y, 18.5), 1))
	var gone := not lab.trenches.trenches.has(cross) and lab.terrain.cutouts.size() == cuts_before and lab.trenches.trench_at(Vector3(9, 0, 21)) == null
	check(open and not wall.is_empty() and gone,
		"TR-09: cruce abierto %s (a lo largo de una %s, de la otra %s; %d puntos, %d sin fondo); borrada la segunda, la primera vuelve a tener pared %s y el terreno su recorte %s" % [
			open, along_b.is_empty(), along_a.is_empty(), holes.x, holes.y, not wall.is_empty(), gone])


## JUG-180 (D406): los cascotes chicos de los edificios (FragmentField) caen al fondo de la trinchera; antes se
## posaban en el aire, a la altura del terreno sobre el hueco (su suelo de respaldo no sabía de trincheras).
func _check_fragments(lab: MapLab, trench: Trench) -> void:
	var fragments := lab.structures.fragments
	var first := fragments.fragment_count()
	var at := trench.point_at(trench.length * 0.3)
	var ground := lab.map.height_at(at)
	for n in 24:
		var offset := Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
		fragments.spawn(Vector3(at.x, ground + 1.5, at.z) + offset, Vector3(randf_range(-0.3, 0.3), -1.0, randf_range(-0.3, 0.3)), 0.06, Color.GRAY)
	for frame in 180:
		await tree.physics_frame
	var floor_y := lab.trenches.surface_height(at)
	var floating := 0
	var deepest := INF
	for k in range(first, fragments.fragment_count()):
		var y := fragments.position_of(k).y
		deepest = minf(deepest, y)
		if y > ground - 0.4:
			floating += 1
	check(fragments.fragment_count() > first and floating == 0,
		"TR-15: cascotes chicos sobre el hueco: %d de %d quedaron arriba (suelo %.2f, fondo %.2f, el más bajo %.2f)"
			% [floating, fragments.fragment_count() - first, ground, floor_y, deepest])


func _check_no_roof(lab: MapLab, trench: Trench) -> void:
	var middle := trench.section_count() / 2
	for k in range(middle - 1, middle + 2):
		trench.gone[k] = 1
	trench.revision += 1
	lab.trenches.mark_dirty(trench)
	for frame in 3:
		await tree.physics_frame
	lab.trenches.finish_jobs()
	for frame in 3:
		await tree.physics_frame
	var space := lab.get_world_3d().direct_space_state
	var gone_depth := TrenchService.depth_at(trench, trench.section_distance(middle))
	var tested := 0
	var roofed := 0
	var example := Vector3.ZERO
	for body: StaticBody3D in lab.trenches._bodies.values():
		var grid: Dictionary = body.get_meta(SolidField.HEIGHTS_META, {})
		if grid.is_empty():
			continue
		var heights: PackedFloat32Array = grid["heights"]
		var nx: int = grid["nx"]
		for n in heights.size():
			var h := heights[n]
			if is_nan(h):
				continue
			var x := (int(grid["ix"]) + n % nx + 0.5) * SolidField.CELL
			var z := (int(grid["iz"]) + n / nx + 0.5) * SolidField.CELL
			var ground := lab.map.height_at(Vector3(x, 0, z))
			if h > ground - 0.4:
				continue
			tested += 1
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, ground + 3.0, z), Vector3(x, h - 0.3, z), 1))
			if not hit.is_empty() and (hit["position"] as Vector3).y > h + 0.15:
				roofed += 1
				example = Vector3(x, h, z)
	var worst := 0
	for key: Vector2i in lab.terrain._chunks:
		var corner := lab.terrain.data.vertex_position(key.x * MapTerrain.CHUNK_CELLS, key.y * MapTerrain.CHUNK_CELLS)
		var bounds := Rect2(corner.x, corner.z, MapTerrain.CHUNK_CELLS * MapData.CELL_M, MapTerrain.CHUNK_CELLS * MapData.CELL_M)
		var count := 0
		for cut in lab.terrain.cutouts:
			if bounds.grow((cut["half"] as Vector2).length()).has_point(cut["center"]):
				count += 1
		worst = maxi(worst, count)
	check(gone_depth == 0.0 and tested > 50 and roofed == 0 and worst <= MapTerrain.MAX_CUTS_PER_CHUNK,
		"TR-12: tira derrumbada con hueco %.2f m; %d celdas del hueco, %d tapadas (ej. %s); recortes por trozo %d (el shader dibuja %d)" % [
			gone_depth, tested, roofed, example, worst, MapTerrain.MAX_CUTS_PER_CHUNK])


## Lo que haría Supr con el cursor sobre la trinchera: la busca por un punto de su fondo.
func trench_for(lab: MapLab, trench: Trench) -> Trench:
	var found := lab.trenches.trench_at(Vector3(9, 0, 21))
	return found if found != null else trench


func _check_collapse(lab: MapLab, trench: Trench) -> void:
	var middle := trench.section_count() / 4
	var s := trench.section_distance(middle)
	var inside := lab.map.on_ground(trench.point_at(s)) - Vector3.UP * 1.0
	lab.explosions.detonate(MORTAR_82, inside)
	var mortar_fill := maxf(trench.fill_left[middle], trench.fill_right[middle])
	# 155 mm a 2 m del lado izquierdo del segundo tramo.
	var k := trench.section_count() * 3 / 4
	var s2 := trench.section_distance(k)
	var left := Vector3.UP.cross(trench.direction_at(s2))
	var far_before := trench.fill_left[0] + trench.fill_right[0]
	var space := lab.get_world_3d().direct_space_state
	var crest := trench.point_at(s2) + left * (Trench.top_half() + Trench.BERM_CREST)
	var berm_before := _floor_y(space, crest) - lab.map.height_at(crest)
	lab.explosions.detonate(ARTILLERY_155, lab.map.on_ground(trench.point_at(s2) + left * 2.0))
	for frame in 3:
		await tree.physics_frame
	space = lab.get_world_3d().direct_space_state
	var near := trench.fill_left[k]
	var far := trench.fill_right[k]
	var untouched := is_equal_approx(trench.fill_left[0] + trench.fill_right[0], far_before)
	# El cráter cambia el suelo junto a la cresta: se compara con el suelo de ahora.
	var berm_after := _floor_y(space, crest) - lab.map.height_at(crest)
	check(mortar_fill > 0.05 and mortar_fill <= 0.3 and near >= trench.dug[k] * 0.5 and near > far and untouched
			and lab.trenches.rebuilds > 1 and berm_after < berm_before - 0.05,
		"TR-05: mortero de 82 mm dentro: %.2f m de tierra; 155 mm a 2 m: pared del lado %.2f m, la otra %.2f m (de %.2f cavados); tira lejana sin tocar %s; parapeto de ese lado %.2f -> %.2f m; geometría rehecha %d veces" % [
			mortar_fill, near, far, trench.dug[k], untouched, berm_before, berm_after, lab.trenches.rebuilds])


func _check_planner(lab: MapLab) -> void:
	var planner := lab.trench_planner
	var open := planner.valid_segment(lab.map.on_ground(Vector3(0, 0, 30)), lab.map.on_ground(Vector3(10, 0, 30)))
	# La casa del laboratorio de cráteres está en (-22, 0, 0).
	var house := planner.valid_segment(lab.map.on_ground(Vector3(-32, 0, 0)), lab.map.on_ground(Vector3(-12, 0, 0)))
	var off_map := planner.valid_segment(lab.map.on_ground(Vector3(50, 0, 50)), Vector3(90, 0, 50))
	check(open and not house and not off_map,
		"TR-06: tramo en campo abierto %s; cruzando una casa %s; saliendo del mapa %s" % [open, house, off_map])


## JUG-179 (D403): una trinchera no pasa bajo casas, caminos, árboles, muros ni vallas: esas tiras no se cavan; las
## demás sí. Un sacos bajo (parapeto de 0,2 m) no la corta.
func _check_obstacles() -> void:
	var map := MapData.create(128, "tr13_obstaculos")
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(-30, 0, 0), 0.0, {"seed": 11})
	house.y = MapObjectBuilder.auto_base_height(map, house)
	map.add_object("tree", Vector3(-10, 0, 0), 0.0, {})
	map.add_object("low_wall", Vector3(5, 0, 0), 90.0, {})
	map.add_object("fence_boards", Vector3(15, 0, 0), 90.0, {})
	map.add_object("sandbags_low", Vector3(25, 0, 0), 90.0, {})
	map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(35, -20), Vector2(35, 20)]))
	var obstacles := TrenchObstacles.build(map)
	var trench := Trench.create("TR13", PackedVector3Array([Vector3(-50, 0, 0), Vector3(50, 0, 0)]))
	trench.dig_all()
	var removed := obstacles.clear_blocked(trench)
	var hits := {}
	for x: float in [-30.0, -10.0, 5.0, 15.0, 35.0, 25.0, -20.0, 45.0]:
		hits[x] = TrenchService.depth_at(trench, x + 50.0) > 0.1
	var blocked_ok: bool = not hits[-30.0] and not hits[-10.0] and not hits[5.0] and not hits[15.0] and not hits[35.0]
	var open_ok: bool = hits[25.0] and hits[-20.0] and hits[45.0]
	check(blocked_ok and open_ok and removed > 0,
		"TR-13: tiras sin cavar %d; abierta bajo casa %s, árbol %s, muro %s, valla %s, camino %s; abierta junto a sacos bajos %s, en campo %s y %s"
			% [removed, hits[-30.0], hits[-10.0], hits[5.0], hits[15.0], hits[35.0], hits[25.0], hits[-20.0], hits[45.0]])


## JUG-179: en la partida, el trazado no deja cruzar un camino, un árbol ni un muro.
func _check_planner_obstacles(lab: MapLab) -> void:
	var planner := lab.trench_planner
	var saved := planner.obstacles
	var map := MapData.create(96, "tr13_trazado")
	map.add_object("tree", Vector3(0, 0, 30), 0.0, {})
	map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(20, 10), Vector2(20, 40)]))
	planner.obstacles = TrenchObstacles.build(map)
	var tree_cross := planner.valid_segment(lab.map.on_ground(Vector3(-5, 0, 30)), lab.map.on_ground(Vector3(5, 0, 30)))
	var road_cross := planner.valid_segment(lab.map.on_ground(Vector3(15, 0, 25)), lab.map.on_ground(Vector3(25, 0, 25)))
	var clear := planner.valid_segment(lab.map.on_ground(Vector3(-5, 0, 40)), lab.map.on_ground(Vector3(5, 0, 40)))
	planner.obstacles = saved
	check(not tree_cross and not road_cross and clear,
		"TR-13: trazado cruzando un árbol %s; un camino %s; libre %s" % [tree_cross, road_cross, clear])


## JUG-179 (D404): lo que una explosión levantó en el fondo es tierra removida (color del cráter; sin barro ni
## charcos); el fondo sin tierra caída sigue con barro, y las paredes, secas.
func _check_removed_soil() -> void:
	var map := MapData.create(96, "tr14_tierra")
	var trench := Trench.create("TR14", PackedVector3Array([Vector3(-15, 0, 0), Vector3(15, 0, 0)]))
	trench.dig_all()
	var middle := trench.section_count() / 2
	for k in range(middle - 1, middle + 2):
		trench.fill_left[k] = 0.5
		trench.fill_right[k] = 0.5
	var shape := TrenchShape.build(map, trench, [trench] as Array[Trench], [] as Array[Dictionary])
	var faces: PackedVector3Array = shape["faces"]
	var colors: PackedColorArray = shape["colors"]
	var extras: PackedVector4Array = shape["extras"]
	var soils := PackedFloat32Array()
	for value in extras:
		soils.append(value.x)
	var filled_soil := 0.0
	var filled_wet := 0.0
	var filled_n := 0
	var clean_soil := 0.0
	var clean_wet := 0.0
	var clean_n := 0
	var wall_wet := 0.0
	var mid_x := trench.point_at(trench.section_distance(middle)).x
	for i in faces.size() if soils.size() == faces.size() else 0:
		var v := faces[i]
		# Pared: cara empinada que no toca el fondo (el último vértice de la pared es el del fondo, que lleva su barro).
		if i % 3 == 0 and absf(v.x) < 11.0:
			var steep := (faces[i + 1] - v).cross(faces[i + 2] - v).normalized()
			if absf(steep.y) < 0.5:
				var lowest := minf(v.y, minf(faces[i + 1].y, faces[i + 2].y))
				for j in 3:
					if faces[i + j].y > lowest + 0.15:
						wall_wet = maxf(wall_wet, colors[i + j].a)
		if absf(v.z) > trench.width * 0.5 - 0.15:
			continue
		if v.y > -0.05:
			continue
		if absf(v.x - mid_x) < 1.0:
			filled_soil += soils[i]
			filled_wet += colors[i].a
			filled_n += 1
		elif absf(v.x - mid_x) > 6.0 and absf(v.x) < 11.0:
			clean_soil += soils[i]
			clean_wet += colors[i].a
			clean_n += 1
	var ok := filled_n > 0 and clean_n > 0 and filled_soil / filled_n > 0.75 and filled_wet / filled_n < 0.18 		and clean_soil / clean_n < 0.05 and clean_wet / clean_n > 0.5 and wall_wet < 0.1
	check(ok, "TR-14: fondo levantado: tierra removida %.2f, agua %.2f (%d vért.); fondo limpio: %.2f, agua %.2f (%d); agua en paredes %.2f"
		% [filled_soil / maxi(filled_n, 1), filled_wet / maxi(filled_n, 1), filled_n, clean_soil / maxi(clean_n, 1),
			clean_wet / maxi(clean_n, 1), clean_n, wall_wet])


func _check_saved_field() -> void:
	var map := MapData.create(96, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, 30), 180.0)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var trench := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(-6, 0, 0)), lab.map.on_ground(Vector3(6, 0, 0))]))
	trench.dig_all()
	trench.collapse(10, 0.4, 0.1)
	lab.trenches.mark_dirty(trench)
	for frame in 3:
		await tree.physics_frame
	var message := lab.save_field_to_map()
	await h.dispose()
	h = LabHarness.new(tree, PLAY_SCENE)
	lab = await h.open() as MapLab
	for frame in 3:
		await tree.physics_frame
	var loaded: Trench = lab.trenches.trenches[0] if lab.trenches.trenches.size() == 1 else null
	var same := loaded != null and is_equal_approx(loaded.length, 12.0) and is_equal_approx(loaded.fill_left[10], 0.4) \
		and is_equal_approx(loaded.fill_right[10], 0.1) and lab.trenches.body_of(loaded) != null
	var space := lab.get_world_3d().direct_space_state
	var depth := lab.map.height_at(Vector3.ZERO) - _floor_y(space, Vector3.ZERO)
	var cleared := lab.clear_saved_field()
	for frame in 3:
		await tree.physics_frame
	var removed := lab.trenches.trenches.is_empty() and lab.terrain.cutouts.is_empty()
	await h.dispose()
	MapLab.map_path = ""
	check(same and absf(depth - Trench.DEPTH) < 0.1 and removed,
		"TR-11: %s; al volver a probar el mapa la trinchera está %s (fondo a %.2f m); %s: quitada de la partida %s" % [
			message, same, depth, cleared, removed])
