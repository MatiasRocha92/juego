extends TestSuite

## JUG-319 (D633): trincheras a mano y con excavadora, por trozos y con cosas que caen adentro.
## - TS-01: el tipo se guarda en el mapa (y un mapa viejo es a mano) y en el campo; la excavadora redondea los quiebres.
## - TS-02: la superficie no tiene huecos en las curvas con tramos muy cortos (regresión: quedaban parches oscuros).
## - TS-03: un cambio en un lugar rehace solo los trozos de ahí; los demás conservan cuerpo, malla y coberturas.
## - TS-04: la excavadora tarda la mitad y avanza de una punta a la otra.
## - TS-05: una bomba cerca suelta terrones que caen al fondo, se quedan y van en el campo guardado; si el fondo sube, no quedan
##   hundidos en el aire ni flotando.
## - TS-06: un soldado derribado, su fusil y un cajón quedan en el fondo, no en el aire ni a ras del suelo.
## - TS-07: el terreno se recorta por la máscara (sin gastar los rectángulos del sombreador) y no tapa el hueco.
## - TS-08: en un mapa de 192 m una bomba rehace solo los caminos de su zona, sin volver a leer las trincheras que no cambiaron
##   (regresión: horneaba el mapa entero, con pausas de 45 a 100 ms), y el fondo sigue siendo transitable.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const HAND: int = TrenchStyle.Kind.HAND
const MACHINE: int = TrenchStyle.Kind.MACHINE

var _h: LabHarness


func run() -> void:
	_check_data()
	_check_surface()
	var map := MapData.create(96, "trincheras_tipos")
	map.add_spawn("A", Vector3(0, 0, 36), 0.0, 4)
	for n in 2:
		var road := map.add_road(MapData.Road.KIND_TRENCH, TrenchStyle.default_width(n) + 2.0 * Trench.BATTER,
			PackedVector2Array([Vector2(-20, 0 + n * 14.0), Vector2(20, 0 + n * 14.0)]))
		road.trench_style = n
	MapLab.pending_map = map
	_h = LabHarness.new(tree, PLAY_SCENE)
	var lab := await _h.open() as MapLab
	await _h.wait_physics(20)
	_check_mask(lab)
	await _check_chunks(lab)
	await _check_machine_dig(lab)
	await _check_falling(lab)
	await _check_litter(lab)
	await _h.dispose()
	await _check_navigation()


func _check_navigation() -> void:
	var map := MapData.create(192, "trincheras_caminos")
	map.add_spawn("A", Vector3(0, 0, 80), 0.0, 1)
	for n in 2:
		map.add_road(MapData.Road.KIND_TRENCH, TrenchStyle.default_width(HAND) + 2.0 * Trench.BATTER,
			PackedVector2Array([Vector2(-20, n * 60.0 - 70.0), Vector2(20, n * 60.0 - 70.0)]))
	MapLab.pending_map = map
	_h = LabHarness.new(tree, PLAY_SCENE)
	var lab := await _h.open() as MapLab
	for i in 1200:
		await tree.physics_frame
		if lab.nav_tiles != null and lab.nav_tiles.is_complete() and not lab.is_navigation_baking() and not lab.nav_tiles.has_dirty():
			break
	var tiles := lab.nav_tiles
	if tiles == null:
		check(false, "TS-08: el mapa de 192 m no usa caminos por zonas")
		await _h.dispose()
		return
	tiles._parse_objects()
	var before := tiles._earth_cache.duplicate()
	var baked := tiles.tiles_baked
	var at := Vector3(0.0, 0.0, -70.0)
	lab.trenches.collapse_at(at, 2.0)
	for i in 900:
		await tree.physics_frame
		if tiles.tiles_baked > baked and not lab.is_navigation_baking() and not tiles.has_dirty():
			break
	baked = tiles.tiles_baked - baked
	var list := tiles._parse_objects()
	var kept := 0
	for key: int in tiles._earth_cache:
		kept += 1 if before.has(key) and is_same(before[key], tiles._earth_cache[key]) else 0
	var fresh := tiles._earth_cache.size() - kept
	# Lo guardado es lo que hay: las mismas caras que las formas de las trincheras.
	var faces := 0
	var wanted := 0
	for entry in list:
		if entry.has("shape"):
			faces += (entry["source"] as NavigationMeshSourceGeometryData3D).get_indices().size()
			wanted += (entry["shape"] as ConcavePolygonShape3D).get_faces().size()
	await _h.wait_physics(10)
	var floor_at := Vector3(0.0, 0.0, -10.0)
	floor_at.y = lab.trenches.ground_height(lab.map, floor_at)
	var near := NavigationServer3D.map_get_closest_point(lab.navigation_region.get_navigation_map(), floor_at)
	check(baked >= 1 and baked < tiles.tile_count() * tiles.tile_count() and kept > 0 and fresh >= 1 and fresh < kept and faces == wanted and faces > 0
			and floor_at.y < -0.9 and near.distance_to(floor_at) < 0.4,
		"TS-08: caminos de %d de %d zonas rehechos; %d trozos leídos de nuevo y %d sin tocar; %d vértices guardados de %d; el fondo (%.2f m) queda a %.2f m del camino" % [
			baked, tiles.tile_count() * tiles.tile_count(), fresh, kept, faces, wanted, floor_at.y, near.distance_to(floor_at)])
	await _h.dispose()


func _check_data() -> void:
	var road := MapData.Road.new()
	road.kind = MapData.Road.KIND_TRENCH
	road.points = PackedVector2Array([Vector2.ZERO, Vector2(8, 0)])
	road.trench_style = MACHINE
	var saved := road.to_dict()
	var back := MapData.Road.from_dict(saved)
	saved.erase("trench_style")
	var old := MapData.Road.from_dict(saved)
	var line := PackedVector3Array([Vector3(-10, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 10)])
	var curved := TrenchStyle.route(line, MACHINE)
	var sharpest := 0.0
	for i in range(1, curved.size() - 1):
		sharpest = maxf(sharpest, rad_to_deg((curved[i] - curved[i - 1]).angle_to(curved[i + 1] - curved[i])))
	var trench := Trench.create("TS", curved)
	trench.style = MACHINE
	var again := Trench.from_dict(trench.to_dict())
	check(back.trench_style == MACHINE and old.trench_style == HAND and TrenchStyle.route(line, HAND) == line and sharpest < 15.0
			and curved[0] == line[0] and curved[-1] == line[-1] and again.style == MACHINE,
		"TS-01: tipo en el mapa %d (mapa viejo %d) y en el campo %d; un quiebre de 90° a mano queda igual y con excavadora gira de a %.0f° como mucho, con las mismas puntas" % [
			back.trench_style, old.trench_style, again.style, sharpest])


## Curva con tramos de 5 cm a 60 cm: todo el fondo y las paredes con tierra, y la suma de los trozos igual a la pieza entera.
func _check_surface() -> void:
	var map := MapData.create(96, "ts02")
	var points := PackedVector3Array()
	for i in 60:
		var t := i / 59.0
		var x := lerpf(-14.0, 14.0, t + 0.004 * sin(i * 2.1))
		points.append(Vector3(x, 0.0, 3.2 * sin(x * 0.42)))
	var results := PackedStringArray()
	var good := true
	for style in 2:
		var trench := Trench.create("TS2", points)
		trench.style = style
		trench.width = TrenchStyle.default_width(style)
		trench.dig_all()
		var all: Array[Trench] = [trench]
		var none: Array[Dictionary] = []
		var context := TrenchShape.prepare(map, trench, all, none)
		var whole: PackedVector3Array = TrenchShape.build_prepared(context)["faces"]
		var pieces := PackedVector3Array()
		for index in TrenchChunk.count_of(trench):
			pieces.append_array(TrenchShape.build_prepared(context, index)["faces"])
		var line: TrenchShape.Line = context["lines"][0]
		var holes := 0
		var total := 0
		var cells := {}
		for i in range(0, pieces.size(), 3):
			for x in range(floori(minf(pieces[i].x, minf(pieces[i + 1].x, pieces[i + 2].x))), floori(maxf(pieces[i].x, maxf(pieces[i + 1].x, pieces[i + 2].x))) + 1):
				if not cells.has(x):
					cells[x] = PackedInt32Array()
				var list: PackedInt32Array = cells[x]
				list.append(i)
				cells[x] = list
		var s := 3.0
		while s < trench.length - 3.0:
			for u: float in [-1.13, -0.51, -0.13, 0.17, 0.47, 1.03]:
				var p := line.point_on(s) + line.left_at(s) * u
				total += 1
				if not _covered(pieces, cells, p) and not _covered(pieces, cells, p + Vector2(0.004, 0.003)):
					holes += 1
			s += 0.13
		good = good and holes == 0 and whole.size() == pieces.size() and total > 800
		results.append("%s: %d puntos, %d sin tierra, %d caras enteras y %d por trozos" % [TrenchStyle.NAMES[style], total, holes, whole.size() / 3, pieces.size() / 3])
	check(good, "TS-02: curva de tramos cortos; %s" % "; ".join(results))


func _covered(faces: PackedVector3Array, cells: Dictionary, p: Vector2) -> bool:
	for i: int in cells.get(floori(p.x), PackedInt32Array()):
		if Geometry2D.point_is_inside_triangle(p, Vector2(faces[i].x, faces[i].z), Vector2(faces[i + 1].x, faces[i + 1].z), Vector2(faces[i + 2].x, faces[i + 2].z)):
			return true
	return false


func _ray_y(lab: MapLab, at: Vector3) -> float:
	var hit := lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at + Vector3.DOWN * 4.0, 1))
	return (hit["position"] as Vector3).y if not hit.is_empty() else NAN


func _check_mask(lab: MapLab) -> void:
	var masked := 0
	var rects := 0
	for chunk: MeshInstance3D in lab.terrain.find_children("*", "MeshInstance3D", true, false):
		var material := chunk.material_override as ShaderMaterial
		if material == null or material.get_shader_parameter("has_cut_mask") == null:
			continue
		if bool(material.get_shader_parameter("has_cut_mask")):
			masked += 1
		var used: Variant = material.get_shader_parameter("cut_count")
		rects += int(used) if used != null else 0
	var depths: Array[float] = []
	for z: float in [0.0, 14.0]:
		depths.append(-_ray_y(lab, Vector3(3.0, 0, z)))
	check(masked > 0 and rects == 0 and absf(depths[0] - Trench.DEPTH) < 0.12 and absf(depths[1] - Trench.DEPTH) < 0.12,
		"TS-07: %d trozos del terreno con máscara y %d rectángulos en el sombreador; fondo a %.2f m (a mano) y %.2f m (excavadora)" % [
			masked, rects, depths[0], depths[1]])


func _check_chunks(lab: MapLab) -> void:
	var trench: Trench = lab.author_trenches[0]
	var service := lab.trenches
	var meshes := {}
	var covers := {}
	for key: String in service._parts:
		meshes[key] = (service._parts[key]["mesh"] as MeshInstance3D).mesh
		covers[key] = (service._parts[key]["volumes"] as Array).duplicate()
	var before := service.rebuilds
	var middle := trench.section_count() / 2 + 3
	trench.collapse(middle, 0.4, 0.0)
	service.mark_sections(trench, middle, middle)
	for frame in 240:
		await tree.physics_frame
		if service.rebuilds > before and service._queue.is_empty() and service._batch.is_empty():
			break
	var changed := 0
	var lost_covers := 0
	for key: String in meshes:
		if (service._parts[key]["mesh"] as MeshInstance3D).mesh != meshes[key]:
			changed += 1
		elif (service._parts[key]["volumes"] as Array) != covers[key]:
			lost_covers += 1
	check(changed >= 1 and changed <= 3 and service.rebuilds - before == changed and lost_covers == 0 and meshes.size() >= 12,
		"TS-03: tierra en una tira: cambian %d de %d trozos; coberturas perdidas en los demás: %d" % [changed, meshes.size(), lost_covers])


## Un soldado en el borde, derribado hacia el hueco; un cajón con física soltado encima.
func _check_falling(lab: MapLab) -> void:
	var results := PackedStringArray()
	var good := true
	for n in 2:
		var z := n * 14.0
		var soldier: Soldier = lab.player_units[n]
		var trench: Trench = lab.author_trenches[n]
		soldier.global_position = Vector3(-6.0, 0.25, z + trench.half_top() + 0.35)
		await _h.wait_physics(10)
		soldier.knock_down(Vector3(0, 0, -1.3), 6.0, true)
		var box := RigidBody3D.new()
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = Vector3(0.4, 0.3, 0.4)
		shape.shape = form
		box.add_child(shape)
		box.collision_mask = 1
		lab.add_child(box)
		box.global_position = Vector3(4.0, 1.5, z + 0.1)
		await _h.wait_physics(200)
		var visual := soldier.visual()
		var gun := visual.weapon_prop() if visual != null else null
		var gun_y := gun.global_position.y if gun != null else NAN
		var hips := visual.ragdoll().hips.global_position.y if visual != null and visual.ragdoll() != null else soldier.global_position.y
		var ok := soldier.global_position.y < -0.8 and hips < -0.55 and box.global_position.y < -0.8 and box.global_position.y > -1.4 \
			and (gun == null or (gun_y > -1.5 and gun_y < 0.4))
		good = good and ok
		results.append("%s: soldado a %.2f m (z %.2f), cadera %.2f, fusil %.2f, cajón %.2f" % [TrenchStyle.NAMES[n], soldier.global_position.y, soldier.global_position.z - z, hips, gun_y, box.global_position.y])
		box.queue_free()
	check(good, "TS-06: caen adentro; %s" % "; ".join(results))


func _check_litter(lab: MapLab) -> void:
	var litter := lab.trench_litter
	var before := litter.count()
	lab.explosions.detonate(MORTAR_82, Vector3(12.0, 0.0, 2.6))
	lab.explosions.detonate(MORTAR_82, Vector3(12.0, 0.0, 16.6))
	await _h.wait_physics(60)
	for frame in 600:
		await tree.physics_frame
		if litter.flying_count() == 0 and lab.trenches._queue.is_empty() and lab.trenches._batch.is_empty():
			break
	await _h.wait_physics(20)
	var inside := 0
	var floating := 0
	var worst := 0.0
	for k in range(before, litter.count()):
		var at := litter.position_of(k)
		var gap := at.y - lab.trenches.ground_height(lab.map, at)
		if litter.size_of(k) > 0.0 and gap > 0.35:
			floating += 1
		worst = maxf(worst, gap)
		if at.y < -0.4:
			inside += 1
	var data := litter.capture()
	var copy := TrenchLitter.new()
	copy.ground = litter.ground
	lab.add_child(copy)
	copy.restore(data)
	var alive := 0
	for k in litter.count():
		alive += 1 if litter.size_of(k) > 0.0 else 0
	check(litter.count() - before >= 8 and inside >= 5 and floating == 0 and litter.flying_count() == 0 and copy.count() == alive,
		"TS-05: dos morteros junto al borde: %d terrones sueltos, %d en el fondo, %d en el aire (el que más, %.2f m); guardados %d de %d" % [
			litter.count() - before, inside, floating, worst, copy.count(), alive])
	copy.queue_free()


func _check_machine_dig(lab: MapLab) -> void:
	var halves := TrenchDigging.job_seconds(20.0, MACHINE) / TrenchDigging.job_seconds(20.0, HAND)
	var line := PackedVector3Array([lab.map.on_ground(Vector3(-8, 0, 26)), lab.map.on_ground(Vector3(8, 0, 26))])
	var trench := lab.trenches.add_trench(line, MACHINE)
	lab.trenches.mark_dirty(trench)
	var soldier: Soldier = lab.player_units[2]
	soldier.global_position = lab.map.on_ground(Vector3(-7.5, 0, 28.2)) + Vector3.UP * 0.1
	await _h.wait_physics(5)
	lab.digging.assign(trench, [soldier] as Array[Soldier])
	var start := -1
	var frames := 0
	var order_ok := false
	for frame in 1200:
		await tree.physics_frame
		frames += 1
		if start < 0 and lab.digging.is_digging(soldier.entity_id):
			start = frames
		if not order_ok and trench.done_fraction() > 0.4 and trench.done_fraction() < 0.6:
			order_ok = trench.is_section_done(2) and trench.dug[trench.section_count() - 6] < 0.01
		if trench.remaining_sections() == 0:
			break
	var seconds := (frames - start) / 60.0
	var expected := TrenchDigging.job_seconds(trench.length, MACHINE)
	check(is_equal_approx(halves, 0.5) and trench.remaining_sections() == 0 and absf(seconds - expected) < 0.35 and order_ok,
		"TS-04: con excavadora %.0f %% del tiempo; %.1f m en %.1f s (esperado %.1f); a mitad de obra una punta lista y la otra sin empezar: %s" % [
			halves * 100.0, trench.length, seconds, expected, order_ok])
