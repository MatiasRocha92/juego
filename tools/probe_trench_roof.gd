extends SceneTree

## JUG-178: busca «techos invisibles» sobre las trincheras (el usuario: los cascotes quedan flotando sobre la
## trinchera y a veces se ve un techo en las uniones o tras muchas bombas). Mismo mapa que
## profile_trench_blast.gd. Por cada celda del hueco (rejilla de alturas de cada trinchera, más de 0,4 m bajo el
## suelo) lanza un rayo hacia abajo y cuenta los que chocan con algo por encima del fondo, según contra qué
## chocan. También cuenta los trozos de terreno con más recortes de los que dibuja el shader.
## Uso: Godot --path . --script res://tools/probe_trench_roof.gd [-- --bombs N]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SHELL: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")


func _initialize() -> void:
	_run.call_deferred()


func _map() -> MapData:
	var map := MapData.create(128, "techo_trincheras")
	map.add_spawn("A", Vector3(-20, 0, 20), 180.0, 1)
	var lines: Array = [
		[Vector2(-14, -5), Vector2(-5, -8), Vector2(4, -5)],
		[Vector2(4, -5), Vector2(13, -8)],
		[Vector2(-2, 3), Vector2(0, -1), Vector2(-0.5, -6.3)],
		[Vector2(9, -14), Vector2(9.5, 1)],
		[Vector2(-30, 20), Vector2(-10, 25), Vector2(10, 18), Vector2(30, 24)],
		[Vector2(-30, -30), Vector2(-26, -26), Vector2(-30, -22), Vector2(-26, -18), Vector2(-30, -14), Vector2(-26, -10)],
	]
	for line: Array in lines:
		var points := PackedVector2Array()
		for point: Vector2 in line:
			points.append(point)
		map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], points)
	return map


func _run() -> void:
	var bombs := 0
	var args := OS.get_cmdline_user_args()
	var at := args.find("--bombs")
	if at >= 0 and at + 1 < args.size():
		bombs = int(args[at + 1])
	MapLab.pending_map = _map()
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	for i in 60:
		await physics_frame
	lab.trenches.finish_jobs()
	await physics_frame
	await physics_frame
	report(lab, "inicio")
	if bombs > 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = 177
		var targets: Array[Vector3] = [Vector3(-5, 0, -8), Vector3(9.2, 0, -6), Vector3(0, 0, -1), Vector3(-28, 0, -22),
			Vector3(-10, 0, 25), Vector3(4, 0, -5)]
		for n in bombs:
			var target := targets[n % targets.size()] + Vector3(rng.randf_range(-2.0, 2.0), 0, rng.randf_range(-2.0, 2.0))
			lab.explosions.detonate(SHELL, lab.map.on_ground(target))
			for i in 20:
				await physics_frame
		for i in 120:
			await physics_frame
		lab.trenches.finish_jobs()
		await physics_frame
		await physics_frame
		report(lab, "tras %d bombas" % bombs)
		if args.has("--rebuild-all"):
			for trench in lab.trenches.trenches:
				lab.trenches.mark_dirty(trench)
			for i in 10:
				await physics_frame
			lab.trenches.finish_jobs()
			await physics_frame
			await physics_frame
			report(lab, "tras rehacer todas")
	quit()


## Imprime los rayos que chocan por encima del fondo del hueco y los trozos con recortes de más.
func report(lab: MapLab, label: String) -> void:
	var space := lab.get_world_3d().direct_space_state
	var counts := {}
	var samples := {}
	var tested := 0
	for body: StaticBody3D in lab.trenches._bodies.values():
		var grid: Dictionary = body.get_meta(SolidField.HEIGHTS_META, {})
		if grid.is_empty():
			continue
		var heights: PackedFloat32Array = grid["heights"]
		var nx: int = grid["nx"]
		for k in heights.size():
			var h := heights[k]
			if is_nan(h):
				continue
			var x := (int(grid["ix"]) + k % nx + 0.5) * SolidField.CELL
			var z := (int(grid["iz"]) + k / nx + 0.5) * SolidField.CELL
			var ground := lab.map.on_ground(Vector3(x, 0, z)).y
			if h > ground - 0.4:
				continue
			tested += 1
			var query := PhysicsRayQueryParameters3D.create(Vector3(x, ground + 3.0, z), Vector3(x, h - 0.3, z), 1)
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				_add(counts, samples, "nada (cae por debajo)", Vector3(x, h, z))
				continue
			var y: float = (hit["position"] as Vector3).y
			if y > h + 0.15:
				var collider := hit["collider"] as Node
				var kind := "otro: %s" % collider.name
				if collider == lab.terrain:
					kind = "terreno (alturas)"
				elif collider.get_parent() == lab.terrain:
					kind = "terreno (parches)"
				elif collider.name.begins_with("Trench_"):
					kind = "otra trinchera" if collider != body else "la misma trinchera"
				var inside := MapTerrain.in_cutout(lab.terrain.cutouts, Vector3(x, 0, z), 0.0)
				_add(counts, samples, kind + (" dentro de un recorte" if inside else " fuera de los recortes"), Vector3(x, y, z))
	print("[ROOF] %s: %d celdas del hueco probadas" % [label, tested])
	for kind: String in counts:
		print("[ROOF]   %s: %d (ej. %s)" % [kind, counts[kind], samples[kind]])
		if OS.get_cmdline_user_args().has("--detail"):
			var at: Vector3 = samples[kind]
			for trench in lab.trenches.trenches:
				var line := TrenchShape._line(trench)
				if not line.bounds.has_point(Vector2(at.x, at.z)):
					continue
				var q := TrenchShape._query(line, Vector2(at.x, at.z))
				var k := clampi(floori(float(q[1]) / Trench.SECTION), 0, trench.section_count() - 1)
				print("[ROOF]     %s: d %.2f s %.2f tira %d abierta %s gone %d depth %.2f en su recorte %s" % [trench.trench_id, q[0], q[1], k,
					trench.is_section_open(k), trench.gone[k], TrenchService.depth_at(trench, float(q[1])),
					MapTerrain.in_cutout(line.cuts, at)])
	var over := 0
	var worst := 0
	var terrain := lab.terrain
	for key: Vector2i in terrain._chunks:
		var corner := terrain.data.vertex_position(key.x * MapTerrain.CHUNK_CELLS, key.y * MapTerrain.CHUNK_CELLS)
		var bounds := Rect2(corner.x, corner.z, MapTerrain.CHUNK_CELLS * MapData.CELL_M, MapTerrain.CHUNK_CELLS * MapData.CELL_M)
		var n := 0
		for cut in terrain.cutouts:
			if bounds.grow((cut["half"] as Vector2).length()).has_point(cut["center"]):
				n += 1
		worst = maxi(worst, n)
		if n > MapTerrain.MAX_CUTS_PER_CHUNK:
			over += 1
	print("[ROOF]   recortes: %d en total; máximo por trozo %d (el shader dibuja %d); trozos de más: %d" % [
		terrain.cutouts.size(), worst, MapTerrain.MAX_CUTS_PER_CHUNK, over])


func _add(counts: Dictionary, samples: Dictionary, kind: String, at: Vector3) -> void:
	counts[kind] = int(counts.get(kind, 0)) + 1
	if not samples.has(kind):
		samples[kind] = at
