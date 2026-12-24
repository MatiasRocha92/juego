extends SceneTree

## JUG-145/146: capturas de los caminos. Mapa de 128 m con pasto procedural, un camino de asfalto en curva
## y uno de tierra que lo cruza. Captura los caminos enteros y de cerca; después dispara artillería de
## 152 mm sobre el asfalto y mortero de 120 mm en su borde y en el de tierra, y captura los huecos.
## JUG-147: también un asfalto angosto que cruza el principal y otro que llega en T, una horquilla y una
## granada sobre el asfalto (marca sin hueco).
## Uso: Godot --resolution 1600x900 --path . --script res://tools/capture_roads.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_152: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MORTAR_120: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_120.tres")
const M67: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")


func _initialize() -> void:
	_run.call_deferred()


static func road_map() -> MapData:
	var map := MapData.create(128, "prueba_caminos")
	map.display_name = "Prueba de caminos"
	map.ground_layer_index("proc_grass")
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(0)
	# Un poco de relieve para ver que el camino lo sigue.
	for iz in map.side():
		for ix in map.side():
			var v := map.vertex_position(ix, iz)
			map.heights[map.index_of(ix, iz)] = sin(v.x * 0.05) * 1.2 + cos(v.z * 0.07) * 0.8
	map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-55, -30), Vector2(-20, -18), Vector2(0, 5), Vector2(25, 12), Vector2(55, 40)]))
	map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(-10, 50), Vector2(-5, 20), Vector2(8, -10), Vector2(30, -45)]))
	# JUG-147: asfalto angosto que cruza el principal, otro que llega en T y una horquilla.
	map.add_road(MapData.Road.KIND_ASPHALT, 5.0, PackedVector2Array([Vector2(-42, -55), Vector2(-38, -24), Vector2(-30, 10)]))
	map.add_road(MapData.Road.KIND_ASPHALT, 4.5, PackedVector2Array([Vector2(40, -20), Vector2(35, 8), Vector2(34, 18)]))
	map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-55, 30), Vector2(-25, 30), Vector2(-21, 34), Vector2(-25, 38), Vector2(-55, 38)]))
	# JUG-148: recta con adoquines descargados y banquina de barro.
	var pavers := map.add_road(MapData.Road.KIND_ASPHALT, 5.0, PackedVector2Array([Vector2(5, -58), Vector2(58, -56)]))
	pavers.surface = "brick_pavement"
	pavers.shoulder = 1.4
	pavers.shoulder_texture = "brown_mud"
	map.add_spawn("A", Vector3(-45, 0, 45), 180.0, 1)
	return map


func _run() -> void:
	var out := "logs/jug145"
	for a in OS.get_cmdline_user_args():
		out = a
	DirAccess.make_dir_recursive_absolute(out)
	MapLab.pending_map = road_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	for unit in lab.player_units:
		unit.visible = false
	var cam := Camera3D.new()
	lab.add_child(cam)
	cam.make_current()
	var hit := lab.map.on_ground(Vector3(0, 0, 5))
	await _shot(lab, cam, Vector3(-40, 45, 50), Vector3(0, 0, 0), out, "overview")
	# JUG-148: bordes y banquina.
	var straight := lab.map.on_ground(Vector3(-37, 0, -24))
	await _shot(lab, cam, straight + Vector3(-6, 2.2, 7), straight + Vector3(0, 0, -2), out, "edge_low")
	await _shot(lab, cam, straight + Vector3(0.5, 12, 1), straight, out, "edge_top")
	# JUG-149: banquina de cerca (tierra, piedras, pasto) y la cuneta.
	var side_point := lab.map.on_ground(Vector3(-38.2, 0, -48))
	await _shot(lab, cam, side_point + Vector3(1.6, 0.9, 1.4), side_point + Vector3(-0.6, -0.1, -0.6), out, "shoulder_close")
	await _shot(lab, cam, side_point + Vector3(0.6, 1.3, 0.4), side_point + Vector3(-0.2, 0, -0.1), out, "shoulder_down")
	var paved := lab.map.on_ground(Vector3(30, 0, -57))
	await _shot(lab, cam, paved + Vector3(-5, 3, 6), paved, out, "pavers")
	await _shot(lab, cam, hit + Vector3(-7, 3.0, 6), hit, out, "asphalt_close")
	await _shot(lab, cam, hit + Vector3(-1.5, 0.6, 2.5), hit + Vector3(1.5, 0, -1), out, "asphalt_edge")
	var cross := lab.map.on_ground(Vector3(-2, 0, 12))
	await _shot(lab, cam, cross + Vector3(-8, 5, 8), cross, out, "crossing")
	var dirt := lab.map.on_ground(Vector3(-6, 0, 30))
	await _shot(lab, cam, dirt + Vector3(-5, 3, 5), dirt, out, "dirt_close")
	var x_cross := lab.map.on_ground(Vector3(-37.5, 0, -21))
	await _shot(lab, cam, x_cross + Vector3(6, 7, 9), x_cross, out, "asphalt_crossing")
	await _shot(lab, cam, x_cross + Vector3(2.5, 1.0, 3.5), x_cross + Vector3(-1, 0, -1), out, "asphalt_crossing_close")
	var tee := lab.map.on_ground(Vector3(34, 0, 17))
	await _shot(lab, cam, tee + Vector3(-7, 7, -9), tee, out, "tee")
	var bend := lab.map.on_ground(Vector3(-25, 0, 34))
	await _shot(lab, cam, bend + Vector3(-4, 16, 0.5), bend, out, "hairpin_top")
	await _shot(lab, cam, bend + Vector3(-9, 5, 7), bend, out, "hairpin")
	# Granada sobre el asfalto: sin hueco.
	var grenade := lab.map.on_ground(Vector3(-45, 0, -26.5))
	lab.explosions.detonate(M67, grenade + Vector3.UP * RoadBuilder.ASPHALT_THICKNESS)
	# Explosiones.
	lab.explosions.detonate(ARTILLERY_152, hit)
	var edge := lab.map.on_ground(Vector3(-20, 0, -15.5))
	lab.explosions.detonate(MORTAR_120, edge)
	lab.explosions.detonate(MORTAR_120, lab.map.on_ground(Vector3(8, 0, -10)))
	for f in 30:
		await physics_frame
	await _wait(1.0)
	if lab.smoke_volumes != null:
		lab.smoke_volumes.clear()
	print("[CAMINOS] daños %d; celdas rotas: asfalto %d, tierra %d; trozos %d" % [lab.roads.damages.size(),
		lab.roads.removed_cells(lab.map.roads[0].road_id), lab.roads.removed_cells(lab.map.roads[1].road_id), lab.roads.chunk_count()])
	await _shot(lab, cam, hit + Vector3(-9, 6, 9), hit, out, "hole_wide")
	await _shot(lab, cam, hit + Vector3(-5, 2.2, 5), hit, out, "hole_close")
	await _shot(lab, cam, hit + Vector3(0, 14, 0.5), hit, out, "hole_top")
	await _shot(lab, cam, edge + Vector3(-5, 3, 5), edge, out, "hole_edge")
	await _shot(lab, cam, lab.map.on_ground(Vector3(8, 0, -10)) + Vector3(-5, 4, 5), lab.map.on_ground(Vector3(8, 0, -10)), out, "hole_dirt")
	await _shot(lab, cam, grenade + Vector3(-2.5, 2.0, 2.5), grenade, out, "grenade_scar")
	await _shot(lab, cam, hit + Vector3(2.5, 0.8, 3.0), hit + Vector3(0, -0.3, 0), out, "chunks_close")
	quit()


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _shot(lab: MapLab, cam: Camera3D, from: Vector3, to: Vector3, out: String, name: String) -> void:
	cam.look_at_from_position(from, to, Vector3.UP)
	for f in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	lab.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
