extends SceneTree

## JUG-179: ¿quedan escombros flotando sobre las trincheras? (el usuario: «los escombros siguen flotando sobre la
## trinchera»). Una casa con una trinchera al lado y otra que le pasa por debajo (trazada en el creador). Se
## derriba la casa con obuses y, cuando los escombros se asientan, se mira cada escombro que quedó sobre el hueco
## de una trinchera: si su parte de abajo queda alto sobre el fondo, en qué se apoya (rayo hacia abajo).
## Uso: Godot --path . --script res://tools/probe_rubble_trench.gd [-- --beside-only] [--old-ground]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SHELL: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")


func _initialize() -> void:
	_run.call_deferred()


func _map(beside_only: bool) -> MapData:
	var map := MapData.create(96, "escombros_trinchera")
	map.add_spawn("A", Vector3(-30, 0, 30), 180.0, 1)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(0, 0, 0), 0.0, {"seed": 11})
	house.y = MapObjectBuilder.auto_base_height(map, house)
	var lines: Array = [[Vector2(-14, 7.5), Vector2(14, 7.5)]]
	if not beside_only:
		lines.append([Vector2(-3, -14), Vector2(-3, 14)])
	for line: Array in lines:
		var points := PackedVector2Array()
		for point: Vector2 in line:
			points.append(point)
		map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], points)
	return map


func _run() -> void:
	var beside_only := OS.get_cmdline_user_args().has("--beside-only")
	MapLab.pending_map = _map(beside_only)
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	if OS.get_cmdline_user_args().has("--old-ground"):
		# Como antes de JUG-180: el suelo sin trincheras (para comparar).
		lab.structures.fragments.ground_height = func(point: Vector3) -> float: return lab.map.height_at(point)
	for i in 60:
		await physics_frame
	lab.trenches.finish_jobs()
	print("[RUB] cortes del terreno %d; trincheras %d" % [lab.terrain.cutouts.size(), lab.trenches.trenches.size()])
	for target: Vector3 in [Vector3(0, 0, 0), Vector3(2, 0, 2), Vector3(-2, 0, -1), Vector3(1, 0, 3.5), Vector3(-1, 0, 4)]:
		lab.explosions.detonate(SHELL, lab.map.on_ground(target) + Vector3.UP * 1.0)
		for i in 30:
			await physics_frame
	for i in 900:
		await physics_frame
	lab.trenches.finish_jobs()
	await physics_frame
	report(lab)
	quit()


func report(lab: MapLab) -> void:
	var space := lab.get_world_3d().direct_space_state
	var grids: Array[Dictionary] = []
	for body: StaticBody3D in lab.trenches._bodies.values():
		var grid: Dictionary = body.get_meta(SolidField.HEIGHTS_META, {})
		if not grid.is_empty():
			grids.append(grid)
	var root: Node = lab.structures.debris_root
	var total := 0
	var over := 0
	var floating := 0
	var by_support := {}
	for child in root.get_children():
		var rubble := child as StaticBody3D
		if rubble == null or not rubble.has_meta(&"rubble_aabb"):
			continue
		total += 1
		var box: AABB = rubble.get_meta(&"rubble_aabb")
		var center := box.get_center()
		var floor_h := NAN
		for grid in grids:
			var ix := floori(center.x / SolidField.CELL) - int(grid["ix"])
			var iz := floori(center.z / SolidField.CELL) - int(grid["iz"])
			if ix < 0 or iz < 0 or ix >= int(grid["nx"]) or iz >= int(grid["nz"]):
				continue
			var h: float = (grid["heights"] as PackedFloat32Array)[iz * int(grid["nx"]) + ix]
			if not is_nan(h):
				floor_h = h if is_nan(floor_h) else minf(floor_h, h)
		var ground := lab.map.height_at(center)
		if is_nan(floor_h) or floor_h > ground - 0.5:
			continue
		over += 1
		var bottom := box.position.y
		if bottom < floor_h + 0.35:
			continue
		floating += 1
		var query := PhysicsRayQueryParameters3D.create(Vector3(center.x, bottom + 0.05, center.z), Vector3(center.x, floor_h - 0.5, center.z), 1 | 32)
		query.exclude = [rubble.get_rid()]
		var hit := space.intersect_ray(query)
		var what := "nada"
		if not hit.is_empty():
			var node := hit["collider"] as Node
			what = "%s (%s) a %.2f" % [node.name, node.get_parent().name if node.get_parent() != null else "-", (hit["position"] as Vector3).y - floor_h]
			what = what.split(" a ")[0]
		by_support[what] = int(by_support.get(what, 0)) + 1
		if int(by_support[what]) == 1:
			print("[RUB]   ej. escombro en %s, abajo a %.2f m del fondo (%.2f bajo el suelo), apoyado en %s" % [center, bottom - floor_h, ground - floor_h,
				"nada" if hit.is_empty() else "%s a %.2f m del fondo" % [(hit["collider"] as Node).name, (hit["position"] as Vector3).y - floor_h]])
	print("[RUB] escombros %d; sobre un hueco %d; flotando (más de 0,35 m sobre el fondo) %d" % [total, over, floating])
	# JUG-180: los cascotes chicos (FragmentField).
	var fragments := lab.structures.fragments
	var frag_over := 0
	var frag_floating := 0
	for k in fragments.fragment_count():
		var at := fragments.position_of(k)
		var floor_y := lab.trenches.surface_height(at)
		if is_nan(floor_y) or floor_y > lab.map.height_at(at) - 0.5:
			continue
		frag_over += 1
		if at.y > floor_y + 0.3:
			frag_floating += 1
			if frag_floating <= 3:
				print("[RUB]   ej. cascote chico en %s, a %.2f m del fondo" % [at, at.y - floor_y])
	print("[RUB] cascotes chicos %d; sobre un hueco %d; flotando (más de 0,3 m sobre el fondo) %d" % [fragments.fragment_count(), frag_over, frag_floating])
	for what: String in by_support:
		print("[RUB]   apoyados en %s: %d" % [what, by_support[what]])
