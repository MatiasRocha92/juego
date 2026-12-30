extends TestSuite

## JUG-105 (D295, F8-7, doc 12): cráteres físicos de las explosiones en el terreno de los mapas.
## - CR-01: el perfil del cráter (datos): baja `depth` en el centro, levanta el borde, no toca lejos;
##   diez impactos en el mismo sitio no bajan más de MAX_TOTAL_DEPTH (TER-05).
## - CR-02: en la partida, un mortero de 120 mm en campo abierto baja el terreno, la colisión (un
##   rayo) llega al fondo, sale la mancha, la misma explosión dos veces no cava dos veces (TER-05) y
##   la navegación se vuelve a hornear y el cráter sigue siendo transitable (TER-04). El navmesh de
##   Godot no guarda la altura de una depresión suave (polígonos planos simplificados): el soldado
##   pisa la colisión real; por eso no se pide que el navmesh baje.
## - CR-03: un soldado va al centro de un cráter del tamaño de uno de artillería (hecho directamente,
##   sin explosión, para no matarlo con la metralla) y se queda en su fondo, sin flotar (TER-06).
## - CR-04: no cava dentro de una casa ni si estalla en alto; una granada deja un hoyo pequeño;
##   volver al editor deja el mapa como antes de la partida.
## - CR-05: las manchas de dos cráteres vecinos se funden en la máscara del suelo (sin hueco entre
##   ellos) y el material del terreno la lee (antes eran Decals sueltos que se encimaban al mover la
##   cámara).
## - CR-07 (JUG-143): guardar el campo no corre el límite de profundidad: tras cavar al límite, guardar
##   dos veces y seguir disparando, el fondo no pasa de MAX_TOTAL_DEPTH bajo el suelo original.
## - CR-08 (JUG-325): el pasto alto de un cráter se rehace en otro hilo (no en la llamada) y termina igual que rehecho
##   en el momento, también con varios cráteres seguidos en el mismo trozo.
## - CR-09 (JUG-325): MapTerrain.ray_hit da lo mismo que avanzar de a medio metro desde la cámara, en terreno con
##   relieve, y también desde más de 2000 m.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const TEST_ID: String = "prueba_crater"
const MORTAR_120: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_120.tres")
const ARTILLERY_152: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const ARTILLERY_155_AIR: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155_airburst.tres")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")
## El horneado va en un hilo y tarda tiempo real (unos 0,7 s en 128 m): se espera en milisegundos.
const NAV_TIMEOUT_MS: int = 20000


func run() -> void:
	_check_profile()
	_check_irregular()
	_check_saved_limit()
	await _check_crater_in_play()
	await _check_grass_thread()
	_check_ray()
	DirAccess.remove_absolute(MapData.path_for(TEST_ID))


func _check_profile() -> void:
	var map := MapData.create(64)
	var base := map.heights.duplicate()
	var center := Vector3(0.0, 0.0, 0.0)
	TerrainCrater.apply(map, base, center, 2.0, 1.0)
	var bottom := map.height_at(center)
	var rim := map.height_at(Vector3(2.0, 0, 0))
	var far := map.height_at(Vector3(6.0, 0, 0))
	var once := bottom < -0.9 and rim > 0.1 and is_zero_approx(far)
	for k in 10:
		TerrainCrater.apply(map, base, center, 2.0, 1.0)
	var deepest := map.height_at(center)
	var bounded := deepest >= -TerrainCrater.MAX_TOTAL_DEPTH - 0.001 and deepest < bottom
	check(once and bounded, "CR-01: cráter de 2 m y 1 m: centro %.2f m, borde %.2f m, a 6 m %.2f m; tras 10 más el centro a %.2f m (límite %.1f)" % [
		bottom, rim, far, deepest, TerrainCrater.MAX_TOTAL_DEPTH])


## CR-06 (JUG-142): el cráter no es perfecto: el labio cambia con el ángulo y el contorno no es un
## círculo; el mismo punto de impacto da siempre la misma forma.
func _check_irregular() -> void:
	var shape := TerrainCrater.shape_for(Vector3(7.3, 0, -2.1))
	var rims := PackedFloat32Array()
	var edges := PackedFloat32Array()
	for k in 24:
		var dir := Vector2.from_angle(TAU * k / 24.0)
		var best := -INF
		var edge := 0.0
		for step in 60:
			var d := 1.5 + step * 0.05
			var hgt := TerrainCrater.profile_at(dir * d, 3.0, 1.0, shape)
			if hgt > best:
				best = hgt
			if edge == 0.0 and hgt > -0.02:
				edge = d
		rims.append(best)
		edges.append(edge)
	var rim_ratio: float = Array(rims).max() / maxf(Array(rims).min(), 0.001)
	var edge_span: float = Array(edges).max() - Array(edges).min()
	var again := TerrainCrater.shape_for(Vector3(7.3, 0, -2.1))
	var same := is_equal_approx(TerrainCrater.profile_at(Vector2(2.2, 1.1), 3.0, 1.0, shape),
		TerrainCrater.profile_at(Vector2(2.2, 1.1), 3.0, 1.0, again))
	check(rim_ratio > 1.8 and edge_span > 0.6 and same,
		"CR-06: cráter irregular: labio más alto / más bajo %.1f; el borde del cuenco varía %.2f m alrededor; mismo impacto, misma forma %s" % [
		rim_ratio, edge_span, same])


## CR-07 (JUG-143): el límite se mide desde el suelo de antes de cualquier cráter, aunque el campo se
## haya guardado (antes, cada guardado lo corría 2,5 m más abajo: pozo sin fondo).
func _check_saved_limit() -> void:
	var map := MapData.create(64)
	var service := CraterService.new()
	service.map = map
	service.base_heights = map.heights.duplicate()
	service.base_grass = map.grass_density.duplicate()
	service.ground_heights = map.heights.duplicate()
	var center := Vector3(3.0, 0.0, 3.0)
	var deepest := 0.0
	for save in 3:
		for k in 6:
			TerrainCrater.apply(map, service.ground_heights, center, 2.0, 1.0)
		deepest = minf(deepest, map.height_at(center))
		# Guardar el campo (como MapLab.save_field_to_map) y volver a abrirlo (como CraterService.setup).
		map.battle = {"undo": service.terrain_undo(map.battle.get("undo", {}))}
		service.accept_as_base()
		service.ground_heights = CraterService.undone_heights(map.heights, map.battle["undo"])
	var restored := CraterService.undone_heights(map.heights, map.battle["undo"])
	var flat := is_zero_approx(restored[map.index_of(35, 35)])
	service.free()
	check(deepest >= -TerrainCrater.MAX_TOTAL_DEPTH - 0.001 and flat,
		"CR-07: tras tres guardados del campo, el fondo queda a %.2f m (límite %.1f); el suelo original se recupera %s" % [
		deepest, TerrainCrater.MAX_TOTAL_DEPTH, flat])


func _check_crater_in_play() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(-50, 0, -45), 0.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(-30, 0, 20), 0.0, {"seed": 4})
	house.y = MapObjectBuilder.auto_base_height(map, house)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var space := lab.get_world_3d().direct_space_state
	# CR-02: mortero de 120 mm en campo abierto.
	var target := Vector3(15, 0, 0)
	var report := lab.explosions.detonate(MORTAR_120, lab.map.on_ground(target))
	await tree.physics_frame
	var bottom := lab.map.height_at(target)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(target + Vector3.UP * 10.0, target + Vector3.DOWN * 10.0))
	var hit_y := float((hit.get("position", Vector3.INF) as Vector3).y) if not hit.is_empty() else INF
	var collision_ok := absf(hit_y - bottom) < 0.1
	var again := lab.craters.make_crater(report.explosion_id, target, MORTAR_120.crater_radius, MORTAR_120.crater_depth)
	var nav := lab.navigation_region.get_navigation_map()
	var nav_y := INF
	var deadline := Time.get_ticks_msec() + NAV_TIMEOUT_MS
	while Time.get_ticks_msec() < deadline:
		await tree.physics_frame
		if lab.nav_rebakes == 0 or lab.navigation_region.is_baking():
			continue
		var snapped := NavigationServer3D.map_get_closest_point(nav, Vector3(target.x, bottom + 0.3, target.z))
		nav_y = GroundMath.flat_distance(snapped, target)
		break
	var nav_ok := nav_y < 0.3
	check(bottom < -0.5 and collision_ok and lab.craters.scorch_count() == 1 and not again and nav_ok,
		"CR-02: mortero de 120 mm: fondo del cráter %.2f m; la colisión llega a %.2f m %s; mancha %d; repetir la explosión no cava %s; navegación rehorneada (%d) y el centro transitable (a %.2f m) %s" % [
			bottom, hit_y, collision_ok, lab.craters.scorch_count(), not again, lab.nav_rebakes, nav_y, nav_ok])
	# CR-03: el soldado baja al fondo de un cráter del tamaño de uno de artillería (sin explosión).
	var crater_at := Vector3(-50, 0, -36)
	var rebakes := lab.nav_rebakes
	lab.craters.make_crater("CR-03", lab.map.on_ground(crater_at), ARTILLERY_152.crater_radius, ARTILLERY_152.crater_depth)
	var deep := lab.map.height_at(crater_at)
	deadline = Time.get_ticks_msec() + NAV_TIMEOUT_MS
	while Time.get_ticks_msec() < deadline:
		await tree.physics_frame
		if lab.nav_rebakes > rebakes and not lab.navigation_region.is_baking():
			break
	var walker: Soldier = null
	for soldier in lab.player_units:
		if is_instance_valid(soldier) and not soldier.health.is_dead():
			walker = soldier
			break
	var reached := false
	var walker_y := INF
	if walker != null:
		lab.dispatcher.submit(h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], crater_at))
		for frame in 40 * SimulationClock.TICKS_PER_SECOND:
			await tree.physics_frame
			if GroundMath.flat_distance(walker.global_position, crater_at) < 1.0 and not walker.locomotion.is_moving:
				reached = true
				break
		walker_y = walker.global_position.y
	var grounded := absf(walker_y - lab.map.height_at(walker.global_position if walker != null else crater_at)) < 0.35
	check(walker != null and reached and grounded,
		"CR-03: cráter de artillería de %.2f m: el soldado llega al centro %s y queda a %.2f m del fondo (sin flotar %s)" % [
			deep, reached, walker_y - deep if walker != null else INF, grounded])
	# CR-05: dos cráteres vecinos se funden en la máscara del suelo (una sola zona, sin hueco entre
	# medio), en vez de dos manchas que se enciman. La máscara la lee el material del terreno.
	var left := Vector3(30, 0, -20)
	var right := left + Vector3(MORTAR_120.crater_radius * 2.4, 0, 0)
	lab.craters.make_crater("CR-05a", lab.map.on_ground(left), MORTAR_120.crater_radius, MORTAR_120.crater_depth)
	lab.craters.make_crater("CR-05b", lab.map.on_ground(right), MORTAR_120.crater_radius, MORTAR_120.crater_depth)
	var middle := lab.craters.scorch_at((left + right) * 0.5)
	var far := lab.craters.scorch_at(left + Vector3(0, 0, 15))
	var material := lab.terrain.terrain_material() as ShaderMaterial
	var wired := material != null and bool(material.get_shader_parameter("has_scorch"))
	check(middle > 0.5 and far == 0.0 and wired,
		"CR-05: entre dos cráteres vecinos la mancha sigue (%.2f) sin hueco, lejos no hay (%.2f), y el suelo lee la máscara %s" % [
			middle, far, wired])
	# CR-04: dentro de una casa y en alto no cava; una granada deja un hoyo pequeño; volver lo deja igual.
	var count := lab.craters.crater_count
	lab.explosions.detonate(MORTAR_120, Vector3(house.x, house.y + 0.05, house.z))
	lab.explosions.detonate(MORTAR_120, lab.map.on_ground(Vector3(30, 0, 0)) + Vector3.UP * 3.0)
	lab.craters.flush()
	var untouched := lab.craters.crater_count == count
	var grenade_at := Vector3(25, 0, 25)
	lab.explosions.detonate(GRENADE, lab.map.on_ground(grenade_at))
	lab.craters.flush()
	var scrape := -lab.map.height_at(grenade_at)
	var small := lab.craters.crater_count == count + 1 and scrape > 0.03 and scrape < 0.3
	# JUG-262: estallido en el aire: sin cráter ni cambio de alturas; marca de metralla en el suelo y pasto rasgado.
	var air_at := Vector3(-10, 0, 40)
	var heights_before := lab.map.heights.duplicate()
	var craters_before := lab.craters.crater_count
	var air_report := lab.explosions.detonate(ARTILLERY_155_AIR, lab.map.on_ground(air_at))
	var pocked := 0
	for p in air_report.ground_hits:
		if lab.craters.scorch_at(p) > 0.3:
			pocked += 1
	lab.craters.flush()
	var no_crater := lab.craters.crater_count == craters_before and lab.map.heights == heights_before
	var saved: Dictionary = lab.craters.capture_field()
	check(no_crater and lab.craters.airburst_marks == 1 and pocked > air_report.ground_hits.size() / 2
			# JUG-265: lo guardado se compara con los golpes (antes con `pocked`, que también cuenta golpes en una pared
			# junto a una picadura: fallaba según el azar de la metralla).
			and (saved.get("pocks", []) as Array).size() % 3 == 0
			and (saved.get("pocks", []) as Array).size() / 3 > air_report.ground_hits.size() / 2,
		"JUG-262: el 155 en el aire no hace cráter ni cambia el suelo %s; deja %d picaduras de metralla de %d golpes (se guardan con el campo)" % [
			no_crater, pocked, air_report.ground_hits.size()])
	lab.craters.restore_map()
	var restored := lab.map.heights == lab.craters.base_heights
	check(untouched and small and restored,
		"CR-04: dentro de la casa o en alto no cava %s; la granada deja un hoyo de %.2f m %s; volver al editor deja el mapa como estaba %s" % [
			untouched, scrape, small, restored])
	await h.dispose()
	MapLab.map_path = ""


func _check_grass_thread() -> void:
	var map := MapData.create(64)
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(200)
	var terrain := MapTerrain.new()
	tree.root.add_child(terrain)
	terrain.build(map)
	var service := CraterService.new()
	tree.root.add_child(service)
	var explosions := ExplosionService.new()
	tree.root.add_child(explosions)
	service.setup(explosions, terrain, map)
	var grass := terrain.grass
	var before := grass.clump_count()
	for k in 3:
		service.make_crater("CR08-%d" % k, Vector3(-8.0 + k * 3.0, 0, -8.0), 3.0, 1.2)
		service.flush()
	var waited := grass.clump_count() == before and grass.pending_tall() > 0
	var limit := Time.get_ticks_msec() + 20000
	while grass.pending_tall() > 0 and Time.get_ticks_msec() < limit:
		await tree.process_frame
	var threaded := grass.clump_positions()
	grass.refresh(Rect2i(0, 0, map.side(), map.side()))
	var direct := grass.clump_positions()
	var same := threaded.size() == direct.size() and threaded.size() < before
	var sorted_a := Array(threaded)
	var sorted_b := Array(direct)
	sorted_a.sort()
	sorted_b.sort()
	same = same and sorted_a == sorted_b
	service.queue_free()
	explosions.queue_free()
	terrain.queue_free()
	await tree.process_frame
	check(waited and same, "CR-08: el pasto del cráter no se rehace en la llamada %s; de %d matas a %d, igual que en el momento %s" % [
		waited, before, threaded.size(), same])


func _check_ray() -> void:
	var map := MapData.create(128)
	for iz in map.side():
		for ix in map.side():
			var v := map.vertex_position(ix, iz)
			map.set_height(ix, iz, sin(v.x * 0.11) * 6.0 + cos(v.z * 0.07) * 5.0 + (14.0 if absf(v.x - 20.0) < 4.0 else 0.0))
	var terrain := MapTerrain.new()
	tree.root.add_child(terrain)
	terrain.build(map)
	var rng := RandomNumberGenerator.new()
	rng.seed = 325
	var wrong := 0
	var hits := 0
	for k in 300:
		var from := Vector3(rng.randf_range(-90, 90), rng.randf_range(1, 160), rng.randf_range(-90, 90))
		var to := Vector3(rng.randf_range(-64, 64), rng.randf_range(-10, 25), rng.randf_range(-64, 64))
		# Mitad de los rayos, casi horizontales.
		if k % 2 == 0:
			from.y = rng.randf_range(8, 24)
		var fast := terrain.ray_hit(from, (to - from).normalized())
		var slow := _slow_ray(map, from, (to - from).normalized())
		if slow.is_finite():
			hits += 1
		if fast.is_finite() != slow.is_finite() or (fast.is_finite() and fast.distance_to(slow) > 0.001):
			wrong += 1
	var top := map.on_ground(Vector3(10, 0, 5))
	var eye := top + Vector3(900, 2600, 700)
	var far := terrain.ray_hit(eye, (top - eye).normalized())
	map.set_height(64, 64, 40.0)
	terrain.refresh(Rect2i(64, 64, 1, 1))
	var raised := terrain.ray_hit(Vector3(0, 100, 0), Vector3.DOWN)
	terrain.queue_free()
	check(wrong == 0 and hits > 150 and far.distance_to(top) < 0.05 and absf(raised.y - 40.0) < 0.01,
		"CR-09: rayo contra el terreno: %d de 300 distintos del método lento (%d tocan); desde %.0f m, a %.3f m del punto; tras subir el terreno, %.1f m" % [
		wrong, hits, eye.distance_to(top), far.distance_to(top), raised.y])


## El rayo de antes de JUG-325.
static func _slow_ray(map: MapData, origin: Vector3, direction: Vector3) -> Vector3:
	var previous := origin
	for n in 1000:
		var point := origin + direction * n * 0.5
		if map.contains(point) and point.y <= map.height_at(point):
			var low := previous
			var high := point
			for i in 12:
				var middle := (low + high) * 0.5
				if middle.y <= map.height_at(middle):
					high = middle
				else:
					low = middle
			return map.on_ground(high)
		previous = point
	return Vector3.INF
