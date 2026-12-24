extends SceneTree

## JUG-181 (S-0): capturas del menú del modo DEV.
## Uso: Godot --resolution 1920x1080 --path . --script res://tools/capture_dev_menu.gd -- <carpeta>
## Guarda menu_<ancho>_cerrado.png, menu_<ancho>_abierto.png, menu_<ancho>_abierto_fin.png (desplazado
## hasta abajo) y menu_<ancho>_ayuda.png (mouse sobre el botón deshabilitado del laboratorio de sonido).
## Imprime si la ayuda del botón deshabilitado apareció y si algún texto queda cortado.

const BOOT_SCENE: String = "res://game/boot/boot.tscn"

var _out_dir: String
var _width: int


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var boot := (load(BOOT_SCENE) as PackedScene).instantiate() as Control
	root.add_child(boot)
	await _frames(6)
	_width = DisplayServer.window_get_size().x
	print("[CAPTURE] ventana %s, área lógica %s, foco en %s" % [DisplayServer.window_get_size(),
		root.get_visible_rect().size, root.gui_get_focus_owner().name if root.gui_get_focus_owner() != null else "nada"])
	_report_clipping(boot, "cerrado")
	await _save("menu_%d_cerrado.png" % _width)
	# Ayuda sobre el botón deshabilitado (el mouse se mueve en coordenadas lógicas de la vista).
	var sound := boot.get_node("%OpenSoundLabButton") as Button
	var at := sound.get_global_rect().get_center()
	for i in 3:
		var motion := InputEventMouseMotion.new()
		motion.position = at + Vector2(i, 0)
		motion.global_position = motion.position
		root.push_input(motion, true)
		await process_frame
	var tooltip_seen := false
	for i in 90:
		await process_frame
		if _tooltip_visible():
			tooltip_seen = true
			break
	await _frames(4)
	print("[CAPTURE] ayuda del botón deshabilitado: ventana emergente detectada = %s (deshabilitado: %s); comprobar en la captura _ayuda" % [tooltip_seen, sound.disabled])
	await _save("menu_%d_ayuda.png" % _width)
	var away := InputEventMouseMotion.new()
	away.position = Vector2(4, root.get_visible_rect().size.y * 0.5)
	root.push_input(away, true)
	# Abre la solapa con un clic en su título, como el usuario (así corre también el desplazamiento).
	var fold := boot.get_node("%LabsFold") as FoldableContainer
	var title_at := fold.get_global_rect().position + Vector2(60, 12)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = title_at
		click.global_position = title_at
		root.push_input(click, true)
		await process_frame
	if fold.folded:
		print("[CAPTURE] el clic no abrió la solapa; se abre por código")
		fold.folded = false
	await _frames(6)
	_report_clipping(boot, "abierto")
	var scroll := boot.get_node("%Scroll") as ScrollContainer
	print("[CAPTURE] al abrir la solapa la vista bajó %d px" % scroll.scroll_vertical)
	await _save("menu_%d_abierto.png" % _width)
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await _frames(4)
	print("[CAPTURE] desplazamiento máximo %d px (0 = entra sin desplazar)" % int(scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page))
	await _save("menu_%d_abierto_fin.png" % _width)
	quit()


func _tooltip_visible() -> bool:
	for child in root.get_children(true):
		if child is Window and (child as Window).visible:
			return true
	return false


## Etiquetas y botones cuyo texto no entra en su ancho (cortado) o que salen de la pantalla.
func _report_clipping(boot: Control, label: String) -> void:
	var view := root.get_visible_rect()
	var problems: Array[String] = []
	for node in boot.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var font := control.get_theme_font("font")
		var font_size := control.get_theme_font_size("font_size")
		var text := ""
		var room := 0.0
		if control is Button:
			var button := control as Button
			var style := button.get_theme_stylebox("normal")
			text = button.text
			room = button.size.x - style.get_margin(SIDE_LEFT) - style.get_margin(SIDE_RIGHT)
		elif control is Label and (control as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			var plain := control as Label
			text = plain.text
			room = plain.size.x
		if not text.is_empty() and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room + 0.5:
			problems.append("%s cortado («%s»)" % [control.name, text])
		var rect := control.get_global_rect()
		if rect.position.x < -0.5 or rect.end.x > view.end.x + 0.5:
			problems.append("%s sale de la pantalla a lo ancho %s" % [control.name, rect])
	print("[CAPTURE] %s: %s" % [label, "sin textos cortados" if problems.is_empty() else "; ".join(problems)])


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
