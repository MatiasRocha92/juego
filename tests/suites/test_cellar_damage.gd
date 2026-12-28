extends TestSuite

## JUG-309 (D623): la bodega en la partida, destructible (las órdenes, en test_cellar_entrance).
## - CD-1: el grafo de 40 semillas (los dos tipos) se sostiene solo y tiene las piezas de la entrada.
## - CD-2: un 152 en la entrada rompe su material y no toca la bóveda.
## - CD-3: el cráter sobre el techo tiene una sola profundidad: igual tras uno, tres y cinco impactos.
## - CD-4: con 7 impactos directos de 152 el techo aguanta y los de abajo siguen vivos; con el octavo se derrumba sobre
##   ellos y la navegación llega al fondo del pozo.
## - CD-5: derrumbado, las paredes de la bóveda se rompen.
## - CD-7: el que estaba parado sobre la loma cae con ella y queda en el fondo.
## - CD-8 (JUG-311): con el cuello abierto, un 152 rompe peldaños de la escalera y se sigue bajando; una granada no; se guarda.
## - CD-6: guardar y volver a poner el campo deja el mismo cráter, daño y derrumbe.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HAND_GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_frag_grenade.tres")
const HEAVY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const TEST_ID: String = "prueba_bodega_rota"
const NECK_SEED: int = 0
const FRONT_SEED: int = 1

var _h: LabHarness
var _lab: MapLab


func run() -> void:
	_check_graphs()
	await _open([NECK_SEED, FRONT_SEED])
	await _check_entrance()
	await _check_crater()
	await _check_roof()
	await _check_save()
	await _check_rider()
	await _close()
	await _check_stair()


func _open(seeds: Array) -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, -22), 0.0, 3)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	for k in seeds.size():
		map.add_object("cellar", Vector3(k * 24.0, 0, 0), 0.0, {"seed": seeds[k]})
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	_h = LabHarness.new(tree, PLAY_SCENE)
	_lab = await _h.open() as MapLab


func _close() -> void:
	await _h.dispose()
	MapLab.map_path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MapData.path_for(TEST_ID)))


func _vault(index: int) -> CellarVault:
	var found: Array[CellarVault] = []
	for structure in _lab.structures.structures:
		if structure.vault != null:
			found.append(structure.vault)
	return found[index] if index < found.size() else null


## Un 152 que cae en (x, z) del marco de la bodega; espera a que todo se asiente.
func _shell(vault: CellarVault, x: float, z: float, frames: int = 25) -> Vector3:
	var above := vault.building.to_global(Vector3(x, 12.0, z))
	var hit := _lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 20.0, 1))
	var point: Vector3 = hit.get("position", above)
	_lab.explosions.detonate(HEAVY, point)
	for frame in frames:
		await tree.physics_frame
	return point


func _check_graphs() -> void:
	var problems: Array[String] = []
	for k in 40:
		var layout := CellarGenerator.create(k)
		var graph := StructureBuilder.from_layout(layout)
		var before := graph.alive_count()
		var whole := graph.cells.count(1)
		for pass_index in 6:
			graph.check_support()
			graph.step()
		var front := graph.names.has("Shoulder0_0") == layout.cellar.front
		var roofs := 0
		for i in graph.element_count():
			roofs += 1 if graph.kinds[i] == StructureGraph.Kind.ROOF else 0
		# JUG-310: ni una celda: el apoyo celda a celda no le quita nada a la bodega entera.
		if graph.alive_count() != before or graph.cells.count(1) != whole or not front or roofs < 3:
			problems.append("%d: %d de %d, techos %d" % [k, graph.alive_count(), before, roofs])
	check(problems.is_empty(), "CD-1: grafos que no se sostienen o sin entrada: %s" % [problems])


func _check_entrance() -> void:
	var problems: Array[String] = []
	for index in 2:
		var vault := _vault(index)
		var graph := vault.structure.graph
		var spec := vault.earth.spec
		var entry := 0
		for i in graph.element_count():
			entry += 1 if graph.levels[i] == 1 and graph.kinds[i] != StructureGraph.Kind.SLAB else 0
		await _shell(vault, spec.neck.get_center().x, spec.neck.position.y + 0.6, 60)
		var broken := 0
		var below := 0
		for i in graph.element_count():
			if graph.shielded.has(i):
				below += 1 if graph.integrity[i] < 1.0 or graph.alive[i] == 0 else 0
			elif graph.alive[i] == 0 or graph.integrity[i] < 0.95:
				broken += 1
		if broken < 4 or below > 0 or vault.is_collapsed or vault.building.door_state("front") == Building.DoorState.CLOSED:
			problems.append("%d: %d de %d rotas, bóveda %d" % [index, broken, entry, below])
	check(problems.is_empty(), "CD-2: un 152 en la entrada: %s" % [problems])


func _depth(vault: CellarVault, at: Vector2) -> float:
	vault.earth.finish()
	var spec := vault.earth.spec
	return spec.surface_at(at.x, at.y, -0.05) - vault.earth.height_at(at.x, at.y)


func _check_crater() -> void:
	var vault := _vault(1)
	var spec := vault.earth.spec
	var at := Vector2(spec.half.x - 1.1, 0.8)
	var depths: Array[float] = []
	var hits := 0
	for goal: int in [1, 3, 5]:
		while hits < goal:
			await _shell(vault, at.x, at.y)
			hits += 1
		var hit := _lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(vault.building.to_global(Vector3(at.x, 9.0, at.y)),
			vault.building.to_global(Vector3(at.x, 0.5, at.y)), 1))
		var real := vault.building.to_local(hit.get("position", Vector3.ZERO)).y - 3.0
		depths.append(snappedf(_depth(vault, at), 0.01))
		if absf(real - vault.earth.height_at(at.x, at.y)) > 0.12:
			depths.append(-9.0)
	var least: float = depths.min()
	var most: float = depths.max()
	check(least > 0.25 and most < 0.55 and most - least < 0.1 and not vault.is_collapsed and vault.earth.craters.size() <= 2,
		"CD-3: hondura tras 1, 3 y 5 impactos: %s m (cráteres con el de la entrada: %d); el cambio tardó %.1f + %.1f ms (otro hilo, %.1f)" % [depths, vault.earth.craters.size(), vault.earth.last_start_usec / 1000.0, vault.earth.last_apply_usec / 1000.0,
			vault.earth.last_compute_usec / 1000.0])


func _check_roof() -> void:
	var vault := _vault(1)
	var building := vault.building
	var graph := vault.structure.graph
	var spec := vault.earth.spec
	var at := Vector2(spec.half.x - 1.1, 0.8)
	var victim := _lab.player_units[1]
	victim.global_position = building.to_global(Vector3(0.4, 0.05, 1.5))
	for frame in 10:
		await tree.physics_frame
	# Dos más de los cinco del cráter; el de la entrada también le hizo algo.
	vault.damage = CellarVault.HEAVY_SHELL.charge_kg * 5.0
	for k in 2:
		await _shell(vault, at.x, at.y)
	var stood := not vault.is_collapsed and not victim.health.is_dead() and graph.shielded.size() > 10
	await _shell(vault, at.x, at.y, 240)
	var slab_left := 0
	for i in vault._loose:
		slab_left += graph.alive[i]
	var pit := vault.earth.height_at(at.x, at.y)
	var gone := not _lab.dispatcher.buildings.has(building)
	for frame in 120:
		await tree.physics_frame
	var nav := _lab.navigation_region.get_navigation_map()
	var goal := building.to_global(Vector3(at.x, 3.0 + pit, at.y))
	var snapped := NavigationServer3D.map_get_closest_point(nav, goal)
	var reachable := _reaches_pit(vault, nav, at) >= 3
	# La navegación se rehace cuando el último escombro queda quieto.
	var waited := 0
	while not reachable and waited < 600:
		await tree.physics_frame
		waited += 1
		snapped = NavigationServer3D.map_get_closest_point(nav, goal)
		reachable = _reaches_pit(vault, nav, at) >= 3
	check(stood and vault.is_collapsed and slab_left == 0 and victim.health.is_dead() and pit < -1.2 and gone and reachable,
		"CD-4: con 7 aguanta %s; con 8 cae %s (losas que quedan %d), aplasta %s, pozo a %.2f m, fuera de la lista %s, se llega %s (a %.2f m, esperó %d)" % [
			stood, vault.is_collapsed, slab_left, victim.health.is_dead(), pit, gone, reachable, snapped.distance_to(goal), waited])
	var before := 0.0
	var after := 0.0
	for i in graph.element_count():
		before += graph.integrity[i] * graph.alive[i] if graph.levels[i] == 0 else 0.0
	await _shell(vault, spec.half.x - 0.5, -0.5, 120)
	for i in graph.element_count():
		after += graph.integrity[i] * graph.alive[i] if graph.levels[i] == 0 else 0.0
	var backed := vault.building.get_parent().find_child("*EarthSides", true, false) != null
	check(after < before - 0.5 and backed, "CD-5: paredes de la bóveda en pie %.1f -> %.1f; tierra detrás %s" % [before, after, backed])


## A cuántos sitios del fondo del pozo se llega desde afuera (JUG-311: uno solo podía caer encima de una losa suelta, sin camino).
func _reaches_pit(vault: CellarVault, nav: RID, at: Vector2) -> int:
	var found := 0
	for dx: float in [-0.9, 0.0, 0.7]:
		for dz: float in [-1.6, -0.8, 0.0, 0.8]:
			var goal := vault.building.to_global(Vector3(at.x + dx, 3.0 + vault.earth.height_at(at.x + dx, at.y + dz), at.y + dz))
			var near := NavigationServer3D.map_get_closest_point(nav, goal)
			if near.distance_to(goal) < 0.9 and FormationPlanner.is_reachable(nav, _lab.player_units[0].global_position, near):
				found += 1
	return found


func _check_save() -> void:
	var first := _vault(0)
	var spec := first.earth.spec
	await _shell(first, spec.half.x - 1.1, 0.8, 60)
	var field := _lab.structures.capture_field()
	var text := JSON.stringify(field)
	var damage := first.damage
	var deep := _depth(first, Vector2(spec.half.x - 1.1, 0.8))
	var pit := _vault(1).earth.height_at(1.0, 0.0)
	await _close()
	await _open([NECK_SEED, FRONT_SEED])
	var restored := _lab.structures.restore_field(JSON.parse_string(text))
	for frame in 20:
		await tree.physics_frame
	var again := _vault(0)
	var fallen := _vault(1)
	check(restored == 2 and absf(again.damage - damage) < 0.01 and absf(_depth(again, Vector2(spec.half.x - 1.1, 0.8)) - deep) < 0.02
		and fallen.is_collapsed and absf(fallen.earth.height_at(1.0, 0.0) - pit) < 0.02 and not _lab.dispatcher.buildings.has(fallen.building),
		"CD-6: %d puestas; daño %.1f = %.1f, hondura %.2f = %.2f, derrumbada %s" % [restored, again.damage, damage,
			_depth(again, Vector2(spec.half.x - 1.1, 0.8)), deep, fallen.is_collapsed])


func _check_rider() -> void:
	var vault := _vault(0)
	var spec := vault.earth.spec
	var rider := _lab.player_units[2]
	var at := Vector2(spec.half.x - 0.9, 0.0)
	rider.global_position = vault.building.to_global(Vector3(at.x, 3.05 + vault.earth.height_at(at.x, at.y), at.y))
	for frame in 20:
		await tree.physics_frame
	var before := rider.global_position.y
	vault.collapse()
	for frame in 180:
		await tree.physics_frame
	var local := vault.building.to_local(rider.global_position)
	var ground := vault.earth.height_at(local.x, local.z) + 3.0
	check(vault.is_collapsed and local.y < ground + 1.0 and local.y > ground - 0.3,
		"CD-7: estaba a %.2f, quedó a %.2f con el fondo a %.2f" % [vault.building.to_local(Vector3(0, before, 0)).y, local.y, ground])


func _check_stair() -> void:
	await _open([NECK_SEED, FRONT_SEED])
	var problems: Array[String] = []
	var broken: Array[int] = []
	for index in 2:
		var vault := _vault(index)
		var spec := vault.earth.spec
		var middle := spec.neck.get_center().x
		var step := vault.building.to_global(vault.stair._step_box(12).get_center() + Vector3.UP * 0.25)
		_lab.explosions.detonate(HAND_GRENADE, step)
		if vault.stair.broken_count() > 0:
			problems.append("%d: la granada rompió %d" % [index, vault.stair.broken_count()])
		_lab.explosions.detonate(HEAVY, vault.building.to_global(Vector3(spec.neck.end.x + 1.5, 3.4, 0.0)))
		if vault.stair.broken_count() > 0:
			problems.append("%d: se rompió desde afuera" % index)
		for z: float in [0.5, 1.6, 1.2]:
			await _shell(vault, middle, spec.neck.position.y + z, 60)
		broken.append(vault.stair.broken_count())
		if broken[index] < 2 or broken[index] == CellarStair.STEPS:
			problems.append("%d: peldaños rotos %d" % [index, broken[index]])
		# Lo que cayó encima no cuenta: la rampa de abajo no tiene saltos.
		var space := _lab.get_world_3d().direct_space_state
		var last := 0.0
		for k in CellarStair.STEPS:
			var top := vault.stair._step_box(k).get_center() + Vector3.UP * 0.7
			var ray := PhysicsRayQueryParameters3D.create(vault.building.to_global(top), vault.building.to_global(top + Vector3.DOWN * 1.6), 1)
			var hit := space.intersect_ray(ray)
			while not hit.is_empty() and hit["collider"] != vault.stair._body:
				ray.exclude = ray.exclude + [hit["rid"]]
				hit = space.intersect_ray(ray)
			var high: float = vault.building.to_local(hit["position"]).y if not hit.is_empty() else -9.0
			if absf(high - last) > 0.4:
				problems.append("%d: escalón de %.2f m en el peldaño %d" % [index, high - last, k])
			last = high
	var text := JSON.stringify(_lab.structures.capture_field())
	await _close()
	await _open([NECK_SEED, FRONT_SEED])
	_lab.structures.restore_field(JSON.parse_string(text))
	for index in 2:
		if _vault(index).stair.broken_count() != broken[index]:
			problems.append("%d: guardados %d, puestos %d" % [index, broken[index], _vault(index).stair.broken_count()])
	check(problems.is_empty(), "CD-8: peldaños rotos %s: %s" % [broken, problems])
	await _close()
