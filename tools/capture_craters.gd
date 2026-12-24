extends SceneTree

## JUG-105: capturas de los cráteres en la partida de un mapa (para revisar el aspecto). Un cráter de
## cada proyectil en campo abierto con pasto, y uno junto a una casa. Uso (con ventana):
## Godot --resolution 1600x900 --path . --script res://tools/capture_craters.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SHELLS: Array[ExplosiveDefinition] = [
	preload("res://content/definitions/weapons/explosive_m67.tres"),
	preload("res://content/definitions/weapons/explosive_mortar_82.tres"),
	preload("res://content/definitions/weapons/explosive_mortar_120.tres"),
	preload("res://content/definitions/weapons/explosive_artillery_152.tres"),
]

var _out_dir: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var map := MapData.create(128, "captura_crater")
	map.add_spawn("A", Vector3(-55, 0, -55), 0.0, 1)
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(140)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(-14, 0, 6), 0.0, {"seed": 3})
	house.y = MapObjectBuilder.auto_base_height(map, house)
	map.save()
	MapLab.map_path = MapData.path_for("captura_crater")
	change_scene_to_packed(PLAY_SCENE)
	for i in 600:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	var camera := Camera3D.new()
	camera.fov = 50.0
	lab.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(4, 7, 14), Vector3(-6, 0, 6))
	await _save("crater_house_before.png")
	for k in SHELLS.size():
		lab.explosions.detonate(SHELLS[k], lab.map.on_ground(Vector3(-3.0 + k * 7.0, 0, -4)))
	lab.explosions.detonate(SHELLS[2], lab.map.on_ground(Vector3(-14 + MapObjectBuilder.footprint_half(house).x + 2.0, 0, 6)))
	# Grupo de cráteres pegados (deben fundirse en una sola zona quemada).
	for offset: Vector3 in [Vector3(0, 0, 0), Vector3(2.8, 0, 0.6), Vector3(1.2, 0, 2.6), Vector3(4.6, 0, 2.2), Vector3(-1.8, 0, 2.0)]:
		lab.explosions.detonate(SHELLS[1], lab.map.on_ground(Vector3(10, 0, 18) + offset))
	for i in 240:
		await physics_frame
	# JUG-142: sin el humo de las explosiones (tapaba los cráteres).
	if lab.smoke_volumes != null:
		lab.smoke_volumes.clear()
	for i in 10:
		await physics_frame
	camera.look_at_from_position(Vector3(7, 9, -18), Vector3(7, -0.5, -4))
	await _save("craters_row.png")
	camera.look_at_from_position(Vector3(17, 3.0, -9), Vector3(18, -0.8, -4))
	await _save("crater_close.png")
	# JUG-142: el 152 mm desde arriba y de costado bajo (contorno y relieve).
	camera.look_at_from_position(Vector3(18.01, 11, -4), Vector3(18, 0, -4))
	await _save("crater_top.png")
	camera.look_at_from_position(Vector3(26, 1.6, 0), Vector3(18, -0.3, -4))
	await _save("crater_low.png")
	camera.look_at_from_position(Vector3(4, 7, 14), Vector3(-6, 0, 6))
	await _save("crater_house.png")
	camera.look_at_from_position(Vector3(11, 8, 8), Vector3(11, 0, 19))
	await _save("cluster_a.png")
	camera.look_at_from_position(Vector3(22, 5, 22), Vector3(11, 0, 19))
	await _save("cluster_b.png")
	DirAccess.remove_absolute(MapData.path_for("captura_crater"))
	quit()


func _save(file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
