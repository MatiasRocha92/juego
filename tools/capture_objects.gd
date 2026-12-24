extends SceneTree

## JUG-169..171: fotos de objetos del catálogo puestos en fila en la partida (para revisar modelos,
## variantes, bodegas y casas). «--mortar»: con mortero de 120 mm en vez de artillería. Los ids van en los argumentos; «id:semilla» pone esa semilla en los
## parámetros (casas y bodegas); «id:semilla:variante» elige la variante del modelo. «--spacing=m»: separación. Opcional: «--blast» tira artillería junto a cada objeto y saca otra foto.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_objects.gd -- <carpeta> <nombre> id[:semilla] ...

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MORTAR_120: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_120.tres")
const SPACING: float = 14.0
var _spacing: float = SPACING
const PER_ROW: int = 5

var _out_dir: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0]
	var label := args[1]
	var blast := args.has("--blast") or args.has("--mortar")
	var ids: Array[String] = []
	for k in range(2, args.size()):
		if args[k].begins_with("--spacing="):
			_spacing = float(args[k].trim_prefix("--spacing="))
		elif not args[k].begins_with("--"):
			ids.append(args[k])
	var map := MapData.new()
	map.map_id = "captura_objetos"
	map.size_m = 128
	map.heights = PackedFloat32Array()
	map.heights.resize(map.side() * map.side())
	var rows := ceili(ids.size() / float(PER_ROW))
	var points: Array[Vector3] = []
	for k in ids.size():
		var parts := ids[k].split(":")
		var columns := mini(ids.size(), PER_ROW)
		var at := Vector3((k % PER_ROW - (columns - 1) * 0.5) * _spacing, 0, (k / PER_ROW - (rows - 1) * 0.5) * _spacing)
		var params := {}
		if parts.size() > 1:
			params["seed"] = int(parts[1])
		if parts.size() > 2:
			# Casas: el tipo (JUG-172); los demás objetos: la variante del modelo (JUG-171).
			if parts[2].is_valid_int():
				params["variant"] = int(parts[2])
			elif parts[2] == "two_square":
				params["type"] = "square"
				params["floors"] = 2
			else:
				params["type"] = parts[2]
		var definition := MapObjectCatalog.get_definition(parts[0])
		if definition != null and definition.kind == "house":
			params.merge({"style": "ua", "floors": 1, "damage": "", "wall_texture": "", "floor_texture": "", "wall_textures": {}})
		var item := map.add_object(parts[0], at, 0.0, params)
		item.y = MapObjectBuilder.auto_base_height(map, item)
		points.append(at)
	map.spawns = []
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	if args.has("--probe"):
		for house in lab.dispatcher.buildings:
			var roof := house.roof_body()
			var shown := 0
			var total := 0
			if roof != null:
				for m in roof.find_children("*", "MeshInstance3D", true, false):
					total += 1
					shown += int((m as MeshInstance3D).is_visible_in_tree())
			print("[PROBE] %s roof=%s in_tree=%s meshes %d/%d pos=%s" % [house.name, roof != null, roof.is_inside_tree() if roof != null else false,
				shown, total, roof.global_position if roof != null and roof.is_inside_tree() else Vector3.ZERO])
	var camera := Camera3D.new()
	camera.fov = 50.0
	lab.add_child(camera)
	camera.make_current()
	var width := minf(ids.size(), PER_ROW) * _spacing
	var depth := rows * _spacing
	var reach := maxf(width, depth * 1.6) * 0.75 + 2.0
	camera.look_at_from_position(Vector3(0, reach * 0.55, -reach), Vector3(0, 1.0, 0))
	await _save("%s.png" % label)
	camera.look_at_from_position(Vector3(reach * 0.6, reach * 0.35, reach * 0.7), Vector3(0, 1.0, 0))
	await _save("%s_back.png" % label)
	if blast:
		for at in points:
			lab.explosions.detonate(MORTAR_120 if args.has("--mortar") else ARTILLERY, lab.map.on_ground(at + Vector3(2.5, 0, -3.5)) + Vector3.UP * 0.3)
		for i in 600:
			await physics_frame
			if lab.structures.is_settled() and i > 90:
				break
		camera.look_at_from_position(Vector3(0, reach * 0.55, -reach), Vector3(0, 1.0, 0))
		await _save("%s_blast.png" % label)
		print("[OBJ] tras la artillería: rotos %d, despedidos %d, escombros %d" % [lab.field_props.broken_count,
			lab.field_props.launched_count, lab.structures.rubble_count()])
	quit()


func _save(file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
