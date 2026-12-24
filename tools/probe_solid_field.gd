extends SceneTree

## JUG-187: lo sólido del humo y la onda (SolidField) arma los mismos trozos con el terreno aparte
## (`fast_terrain`, por defecto) que con la consulta completa de antes, y cuánto tarda cada forma.
## Mapa con lomas, trincheras con uniones, una casa, muros y árboles; se arman todos los trozos de la zona.
## Uso: Godot --headless --path . --script res://tools/probe_solid_field.gd [-- --size 128] [--reach 40]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")


func _initialize() -> void:
	_run.call_deferred()


static func probe_map(size: int) -> MapData:
	var map := MapData.create(size, "sonda_solidos")
	for iz in map.side():
		for ix in map.side():
			var p := map.vertex_position(ix, iz)
			map.set_height(ix, iz, 1.8 * sin(p.x * 0.11) * cos(p.z * 0.09) + 0.6 * sin(p.x * 0.53 + p.z * 0.31))
	map.add_spawn("A", Vector3(-20, 0, 24), 180.0, 2)
	var lines: Array = [
		[Vector2(-14, -5), Vector2(-5, -8), Vector2(4, -5)],
		[Vector2(4, -5), Vector2(13, -8)],
		[Vector2(-2, 3), Vector2(0, -1), Vector2(-0.5, -6.3)],
		[Vector2(9, -14), Vector2(9.5, 1)],
	]
	for line: Array in lines:
		var points := PackedVector2Array()
		for point: Vector2 in line:
			points.append(point)
		map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], points)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(20, 0, -6), 15.0, {"seed": 11})
	house.y = MapObjectBuilder.auto_base_height(map, house)
	for spec: Array in [["low_wall", Vector3(-12, 0, 8)], ["concrete_block", Vector3(-6, 0, 10)], ["tree", Vector3(2, 0, 12)],
			["sandbags", Vector3(6, 0, 9)], ["czech_hedgehog", Vector3(-18, 0, -14)]]:
		map.add_object(spec[0], spec[1], 30.0)
	return map


func _run() -> void:
	var size := 128
	var reach := 36.0
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--size":
			size = int(args[i + 1])
		elif args[i] == "--reach":
			reach = float(args[i + 1])
	MapLab.pending_map = probe_map(size)
	change_scene_to_packed(PLAY_SCENE)
	for i in 3000:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	for i in 30:
		await physics_frame
	var result := compare(lab.solids, AABB(Vector3(-reach, -6.0, -reach), Vector3(2.0 * reach, 18.0, 2.0 * reach)))
	print("[SOLID] trozos %d, distintos %d (y %d de %d cuya consulta vieja llegó al tope y perdía formas), con algo %d; antes %.1f ms, ahora %.1f ms; formas de la consulta %d -> %d" % [result["chunks"], result["different"], result["truncated_different"], result["truncated"],
		result["solid"], result["reference_usec"] / 1000.0, result["fast_usec"] / 1000.0, result["reference_hits"], result["fast_hits"]])
	quit()


## Arma los trozos de `box` con la consulta completa y con el terreno aparte; cuenta los distintos.
static func compare(solids: SolidField, box: AABB) -> Dictionary:
	var low := Vector3i((box.position / SolidField.CHUNK_M).floor())
	var high := Vector3i((box.end / SolidField.CHUNK_M).floor())
	var keys: Array[Vector3i] = []
	for z in range(low.z, high.z + 1):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				keys.append(Vector3i(x, y, z))
	var was := solids.fast_terrain
	solids.fast_terrain = false
	solids.invalidate_all()
	var hits0 := solids.query_hits
	var t0 := Time.get_ticks_usec()
	var reference: Array[PackedByteArray] = []
	var truncated := {}
	for key in keys:
		solids.last_build_truncated = false
		reference.append(solids.chunk_bytes(key).duplicate())
		if solids.last_build_truncated:
			truncated[key] = true
	var reference_usec := Time.get_ticks_usec() - t0
	var reference_hits := solids.query_hits - hits0
	solids.fast_terrain = true
	# Una pasada para anotar el terreno (lo encuentra la consulta completa) y la medida, con todo armado de nuevo.
	solids.invalidate_all()
	for key in keys:
		solids.chunk_bytes(key)
	solids.invalidate_all()
	hits0 = solids.query_hits
	t0 = Time.get_ticks_usec()
	var different := 0
	var truncated_different := 0
	var solid := 0
	var fast: Array[PackedByteArray] = []
	for key in keys:
		fast.append(solids.chunk_bytes(key).duplicate())
	var fast_usec := Time.get_ticks_usec() - t0
	var fast_hits := solids.query_hits - hits0
	for k in keys.size():
		if fast[k] != reference[k] and truncated.has(keys[k]):
			truncated_different += 1
		elif fast[k] != reference[k]:
			different += 1
			if different <= 5:
				print("[SOLID] distinto: trozo %s (antes %d celdas, ahora %d)" % [keys[k], reference[k].count(1), fast[k].count(1)])
		if reference[k].count(1) > 0:
			solid += 1
	solids.fast_terrain = was
	solids.invalidate_all()
	return {"chunks": keys.size(), "different": different, "truncated": truncated.size(), "truncated_different": truncated_different, "solid": solid, "reference_usec": reference_usec, "fast_usec": fast_usec, "reference_hits": reference_hits, "fast_hits": fast_hits}
