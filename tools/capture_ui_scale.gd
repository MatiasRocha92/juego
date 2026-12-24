extends SceneTree

## JUG-181 (D415): capturas de pantallas con el escalado de la interfaz a un tamaño exacto, aunque el
## monitor sea más chico. Imita `display/window/stretch` (canvas_items + expand, base del proyecto)
## y la corrección de UiScale (JUG-183) con un SubViewport del tamaño pedido y `size_2d_override` (el mismo mecanismo que usa la ventana).
## Uso: Godot --path . --script res://tools/capture_ui_scale.gd -- <carpeta> <ancho>x<alto> <menu|editor|lab>
## Guarda <pantalla>_<ancho>.png. Los menús emergentes y la ayuda al pasar el mouse no se capturan acá.

const BOOT_SCENE: String = "res://game/boot/boot.tscn"
const EDITOR_SCENE: String = "res://content/maps/editor/map_editor.tscn"
const LAB_SCENE: String = "res://content/maps/labs/lab_field.tscn"

var _view: SubViewport


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("Uso: -- <carpeta> <ancho>x<alto> <menu|editor|lab>")
		quit(1)
		return
	var out_dir := args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var parts := args[1].split("x")
	var target := Vector2i(int(parts[0]), int(parts[1]))
	var screen := args[2]
	var base := Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	# JUG-183: escala final del autoload UiScaler (crece más despacio que la pantalla).
	var scale := UiScale.final_scale(Vector2(target), base)
	var logical := Vector2i((Vector2(target) / scale).round())
	_view = SubViewport.new()
	_view.size = target
	if str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items":
		_view.size_2d_override = logical
		_view.size_2d_override_stretch = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	print("[CAPTURE] %s a %s: área lógica %s (escala %.3f)" % [screen, target, logical, scale])
	match screen:
		"menu":
			var boot := (load(BOOT_SCENE) as PackedScene).instantiate() as Control
			_view.add_child(boot)
			await _frames(6)
			await _save(out_dir, "menu_cerrado_%d.png" % target.x)
			(boot.get_node("%LabsFold") as FoldableContainer).folded = false
			await _frames(6)
			await _save(out_dir, "menu_abierto_%d.png" % target.x)
		"editor":
			var editor := (load(EDITOR_SCENE) as PackedScene).instantiate() as MapEditor
			_view.add_child(editor)
			await physics_frame
			editor.new_map(128, "captura_ui")
			editor.house_seed = 7
			editor.place_object(Vector3(-2, 0, -14), MapObjectCatalog.HOUSE_ID, 0.0)
			editor.place_object(Vector3(-6, 0, 12), "sandbags", 0.0)
			editor.place_object(Vector3(9, 0, 13), "crate", 20.0)
			editor.place_object(Vector3(-22, 0, 0), "tree", 0.0)
			editor.select_object_at(Vector3(-6, 0, 12))
			editor.select_tool(MapEditor.Tool.PLACE_OBJECT)
			editor.place_spawn("A", Vector3(0, 0, 20))
			editor.place_spawn("B", Vector3(10, 0, -26))
			editor.camera.center_on(Vector3.ZERO)
			editor.camera.distance = 70.0
			await _frames(8)
			await _save(out_dir, "editor_%d.png" % target.x)
			# JUG-183: cada página principal de la barra izquierda.
			for page_id in ["terrain", "paint", "buildings", "objects", "roads"]:
				editor.hud.open_page(page_id)
				await _frames(6)
				_report_panel_width(editor, page_id)
				await _save(out_dir, "editor_%s_%d.png" % [page_id, target.x])
		"lab":
			var lab := (load(LAB_SCENE) as PackedScene).instantiate() as Lab
			_view.add_child(lab)
			if not lab.is_ready_for_commands:
				await lab.ready_for_commands
			for i in 90:
				await physics_frame
			await _save(out_dir, "lab_field_%d.png" % target.x)
		_:
			push_error("Pantalla desconocida: %s" % screen)
	quit()


## JUG-183: el panel derecho del creador no debe pedir más ancho que el suyo (si pide más, se sale de
## la pantalla por la derecha). Lista los controles visibles más anchos que el panel.
func _report_panel_width(editor: MapEditor, page_id: String) -> void:
	var panel := editor.hud.find_child("RightPanel", true, false) as Control
	if panel == null:
		return
	var limit := MapEditorHud.RIGHT_W
	var wide: Array[String] = []
	for node in panel.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and control.get_combined_minimum_size().x > limit - 24.0 				and control.get_parent() is VBoxContainer:
			wide.append("%s %s (%.0f px)" % [control.get_class(), control.name, control.get_combined_minimum_size().x])
	print("[CAPTURE] página %s: panel derecho pide %.0f px de %.0f%s" % [page_id, panel.get_combined_minimum_size().x, limit,
		"" if wide.is_empty() else "; demasiado anchos: " + ", ".join(wide)])


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _save(out_dir: String, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := out_dir.path_join(file_name)
	var error := _view.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
