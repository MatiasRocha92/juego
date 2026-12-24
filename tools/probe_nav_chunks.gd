extends SceneTree

## JUG-184: prueba del horneado de navegación por teselas en un mapa grande (solo terreno con lomas).
## Uso: Godot --headless --path . --script res://tools/probe_nav_chunks.gd -- <tamaño> [tesela_m] [--sync]
## Imprime lo que tarda leer la geometría, hornear todas las teselas (en paralelo salvo --sync) y si una
## ruta de punta a punta del mapa cruza las uniones entre teselas.

func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var size := int(args[0]) if not args.is_empty() else 512
	var tile := float(args[1]) if args.size() > 1 and args[1].is_valid_float() else 64.0
	var sync := args.has("--sync")
	var data := MapData.create(size, "probe")
	var noise := FastNoiseLite.new()
	noise.seed = 184
	noise.frequency = 0.006
	noise.fractal_octaves = 3
	var side := data.side()
	var half := data.half_size()
	for iz in side:
		for ix in side:
			data.heights[iz * side + ix] = noise.get_noise_2d(ix - half, iz - half) * 8.0
	var world := Node3D.new()
	root.add_child(world)
	var terrain := MapTerrain.new()
	world.add_child(terrain)
	terrain.build(data)
	await physics_frame
	var template := NavigationMesh.new()
	template.agent_radius = Lab.AGENT_RADIUS
	template.cell_size = 0.25
	template.agent_height = Lab.AGENT_HEIGHT
	template.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	template.geometry_collision_mask = Lab.WORLD_LAYER_MASK
	template.edge_max_length = Lab.NAVIGATION_EDGE_MAX_LENGTH
	template.detail_sample_max_error = 0.5
	if OS.get_environment("NAV_CELL") != "":
		template.cell_size = float(OS.get_environment("NAV_CELL"))
		template.agent_radius = 0.4
	if OS.get_environment("NAV_PART") != "":
		template.sample_partition_type = int(OS.get_environment("NAV_PART")) as NavigationMesh.SamplePartitionType
	print("[NAVPROBE] cell=%.2f partition=%d" % [template.cell_size, template.sample_partition_type])
	if args.has("--navtiles"):
		await _navtiles(data, terrain, world, template)
		return
	var source := NavigationMeshSourceGeometryData3D.new()
	var t0 := Time.get_ticks_usec()
	NavigationServer3D.parse_source_geometry_data(template, source, world)
	print("[NAVPROBE] size=%d tile=%.0f parse_ms=%.1f vertices=%d mem_mb=%.1f" % [size, tile, (Time.get_ticks_usec() - t0) / 1000.0,
		source.get_vertices().size() / 3, OS.get_static_memory_usage() / 1048576.0])
	var count := ceili(size / tile)
	var border := float(OS.get_environment("NAV_BORDER")) if OS.get_environment("NAV_BORDER") != "" else 2.0
	var meshes: Array[NavigationMesh] = []
	var pending := [0]
	t0 = Time.get_ticks_usec()
	for cz in count:
		for cx in count:
			var mesh := template.duplicate() as NavigationMesh
			var lo := Vector3(-half + cx * tile, -100.0, -half + cz * tile)
			var hi := Vector3(minf(-half + (cx + 1) * tile, half), 100.0, minf(-half + (cz + 1) * tile, half))
			mesh.border_size = border
			mesh.filter_baking_aabb = AABB(lo, hi - lo).grow(border)
			meshes.append(mesh)
			if sync:
				NavigationServer3D.bake_from_source_geometry_data(mesh, source)
			else:
				pending[0] += 1
				NavigationServer3D.bake_from_source_geometry_data_async(mesh, source, func() -> void: pending[0] -= 1)
	while pending[0] > 0:
		await process_frame
	var polygons := 0
	for mesh in meshes:
		polygons += mesh.get_polygon_count()
	print("[NAVPROBE] tiles=%d bake_ms=%.1f polygons=%d mem_mb=%.1f peak_mb=%.1f" % [meshes.size(), (Time.get_ticks_usec() - t0) / 1000.0,
		polygons, OS.get_static_memory_usage() / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0])
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, template.cell_size)
	if OS.get_environment("NAV_MARGIN") != "":
		NavigationServer3D.map_set_edge_connection_margin(map, float(OS.get_environment("NAV_MARGIN")))
	print("[NAVPROBE] margin=%.2f merge_scale=%.2f" % [NavigationServer3D.map_get_edge_connection_margin(map), NavigationServer3D.map_get_merge_rasterizer_cell_scale(map)])
	NavigationServer3D.map_set_active(map, true)
	var regions: Array[RID] = []
	for mesh in meshes:
		var region := NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(region, map)
		NavigationServer3D.region_set_navigation_mesh(region, mesh)
		regions.append(region)
	t0 = Time.get_ticks_usec()
	for k in 600:
		await physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_regions(map).size() == regions.size() 				and NavigationServer3D.map_get_closest_point(map, Vector3(half - 3.0, 0, half - 3.0)).x > half - 10.0:
			break
	print("[NAVPROBE] map_sync_ms=%.1f" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var from := Vector3(-half + 5.0, 0, -half + 7.0)
	var to := Vector3(half - 5.0, 0, half - 9.0)
	from = NavigationServer3D.map_get_closest_point(map, from)
	to = NavigationServer3D.map_get_closest_point(map, to)
	t0 = Time.get_ticks_usec()
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	var length := 0.0
	for k in range(1, path.size()):
		length += path[k - 1].distance_to(path[k])
	var reached := not path.is_empty() and path[path.size() - 1].distance_to(to) < 0.5
	print("[NAVPROBE] path_ms=%.1f points=%d length=%.1f straight=%.1f reached=%s" % [(Time.get_ticks_usec() - t0) / 1000.0, path.size(),
		length, from.distance_to(to), reached])
	if not path.is_empty():
		print("[NAVPROBE] from=%s to=%s last=%s" % [from, to, path[path.size() - 1]])
	# Conexión entre teselas vecinas: una ruta corta que cruza cada unión vertical del centro.
	var broken := 0
	for k in range(1, count):
		var x := -half + k * tile
		for zk in count:
			var z := -half + (zk + 0.5) * tile
			var a := NavigationServer3D.map_get_closest_point(map, Vector3(x - 3.0, 0, z))
			var b := NavigationServer3D.map_get_closest_point(map, Vector3(x + 3.0, 0, z))
			var p2 := NavigationServer3D.map_get_path(map, a, b, true)
			if p2.is_empty() or p2[p2.size() - 1].distance_to(b) > 0.5:
				broken += 1
	print("[NAVPROBE] seams_checked=%d broken=%d" % [(count - 1) * count, broken])
	for region in regions:
		NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)
	quit()


## Con NavTiles (lo que usa MapLab en los mapas grandes).
func _navtiles(data: MapData, terrain: MapTerrain, world: Node3D, template: NavigationMesh) -> void:
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, template.cell_size)
	NavigationServer3D.map_set_active(map, true)
	var tiles := NavTiles.new()
	tiles.setup(data, terrain, world, template, map)
	tiles.mark_all_dirty()
	var t0 := Time.get_ticks_usec()
	tiles.start(true)
	print("[NAVPROBE] navtiles start_main_ms=%.1f" % (tiles.last_start_usec / 1000.0))
	while not tiles.poll():
		await process_frame
	print("[NAVPROBE] navtiles tiles=%d bake_ms=%.1f polygons=%d peak_mb=%.1f" % [tiles.region_rids().size(), (Time.get_ticks_usec() - t0) / 1000.0,
		tiles.polygon_count(), OS.get_static_memory_peak_usage() / 1048576.0])
	var half := data.half_size()
	for k in 600:
		await physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, Vector3(half - 3.0, 0, half - 3.0)).x > half - 10.0:
			break
	var broken := 0
	var count := tiles.tile_count()
	for k in range(1, count):
		var x := -half + k * NavTiles.TILE_M
		for zk in count:
			var z := -half + (zk + 0.5) * NavTiles.TILE_M
			var a := NavigationServer3D.map_get_closest_point(map, Vector3(x - 3.0, 0, z))
			var b := NavigationServer3D.map_get_closest_point(map, Vector3(x + 3.0, 0, z))
			var p2 := NavigationServer3D.map_get_path(map, a, b, true)
			if p2.is_empty() or p2[p2.size() - 1].distance_to(b) > 0.5:
				broken += 1
	var from := NavigationServer3D.map_get_closest_point(map, Vector3(-100, 0, -20))
	var to := NavigationServer3D.map_get_closest_point(map, Vector3(100, 0, 30))
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	print("[NAVPROBE] navtiles seams_checked=%d broken=%d path200_reached=%s" % [(count - 1) * count, broken,
		not path.is_empty() and path[path.size() - 1].distance_to(to) < 0.5])
	# Un cráter: solo las teselas que toca.
	tiles.mark_dirty(AABB(Vector3(10, -5, 10), Vector3(8, 10, 8)))
	t0 = Time.get_ticks_usec()
	tiles.start()
	var main_ms := tiles.last_start_usec / 1000.0
	while not tiles.poll():
		await process_frame
	print("[NAVPROBE] navtiles rebake_main_ms=%.1f rebake_total_ms=%.1f tiles_baked=%d" % [main_ms, (Time.get_ticks_usec() - t0) / 1000.0, tiles.tiles_baked])
	tiles.free_regions()
	NavigationServer3D.free_rid(map)
	quit()
