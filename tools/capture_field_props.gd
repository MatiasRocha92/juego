extends SceneTree

## JUG-167 (D364): capturas de una parcela rompiéndose en la partida. Arma la parcela con el creador
## (valla de tablas, portón cerrado, casa, anexos, frutales), la lleva al laboratorio de juego y le tira:
## una granada junto a la valla del costado, un mortero de 82 mm a 2 m del portón cerrado, artillería
## junto al cobertizo y un mortero entre los frutales.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_field_props.gd -- <carpeta>

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")

var _out_dir: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	editor.new_map(128, "captura_parcela")
	editor.plot_gate_mode = MapEditor.GateMode.CLOSED
	editor.place_yaw = 0.0
	var placed := editor.place_plot(Vector3(0, 0, 0))
	editor.place_spawn("A", Vector3(-40, 0, -45))
	editor.place_spawn("B", Vector3(40, 0, 45))
	var map := editor.map
	print("[FIELD] parcela: %d piezas" % placed.size())
	editor.queue_free()
	await physics_frame
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	var field := lab.field_props
	print("[FIELD] objetos sueltos en la partida: %d" % field.props.size())
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	camera.make_current()
	var focus := Vector3(0, 0, -6)
	camera.look_at_from_position(focus + Vector3(-14, 16, -30), focus)
	await _save("field_before.png")
	# Blancos: las piezas reales de la parcela.
	var fence := _first(field, "wood_fence", false)
	var gate := _first(field, "wood_fence", true)
	var annex := _first(field, "annex", false)
	var fruit := _first(field, "tree", false)
	print("[FIELD] blancos: valla %s, portón %s, anexo %s, frutal %s" % [fence, gate, annex, fruit])
	# Granada a medio metro de un tramo de valla.
	lab.explosions.detonate(GRENADE, lab.map.on_ground(fence + Vector3(0, 0, 0.6)) + Vector3.UP * 0.3)
	# Mortero de 82 mm a 2 m del portón cerrado (del lado de afuera).
	lab.explosions.detonate(MORTAR_82, lab.map.on_ground(gate + Vector3(0, 0, -2.0)) + Vector3.UP * 0.2)
	await _wait(10)
	await _save("field_blasts.png")
	await _wait(50)
	await _save("field_splinters.png")
	print("[FIELD] pedazos de valla: %d (en el aire %d)" % [field.splinters.count(), field.splinters.flying_count()])
	await _wait(400)
	print("[FIELD] pedazos tras 7,5 s: %d" % field.splinters.count())
	await _save("field_after_small.png")
	print("[FIELD] tras granada y mortero: rotos %d, despedidos %d, en pie %d; hojas de portón arrancadas %d de %d" % [field.broken_count,
		field.launched_count, field.standing_count(), _gates(field, true), _gates(field, false)])
	# Artillería a 1,5 m de un anexo y mortero junto a un frutal.
	lab.explosions.detonate(ARTILLERY, lab.map.on_ground(annex + Vector3(1.5, 0, 1.5)) + Vector3.UP * 0.3)
	lab.explosions.detonate(MORTAR_82, lab.map.on_ground(fruit + Vector3(0.6, 0, 0.6)) + Vector3.UP * 0.2)
	await _wait(12)
	await _save("field_artillery.png")
	for i in 1200:
		await physics_frame
		if lab.structures.is_settled() and i > 60:
			break
	await _save("field_after.png")
	camera.look_at_from_position(focus + Vector3(22, 12, 4), focus + Vector3(0, 0, 4))
	await _save("field_after_side.png")
	print("[FIELD] al final: rotos %d, despedidos %d, en pie %d de %d; escombros %d; horneados %d" % [field.broken_count,
		field.launched_count, field.standing_count(), field.props.size(), lab.structures.rubble_count(), lab.nav_rebakes])
	DirAccess.remove_absolute(MapData.path_for("captura_parcela"))
	quit()


func _first(field: FieldProps, kind: String, gate: bool) -> Vector3:
	for prop in field.props:
		var body: StaticBody3D = prop["body"]
		if prop["kind"] == kind and (prop["gate"] != null) == gate and body != null and is_instance_valid(body):
			return body.global_position
	return Vector3.ZERO


func _gates(field: FieldProps, only_gone: bool) -> int:
	var count := 0
	for prop in field.props:
		var gate: GateLeaf = prop["gate"]
		if gate != null and (not only_gone or gate.body == null):
			count += 1
	return count


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _save(file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
