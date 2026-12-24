extends SceneTree

## Junta varias imágenes PNG en una hoja (revisión de capturas y vistas previas). Uso:
##   Godot --headless --path . --script res://tools/contact_sheet.gd -- <salida.png> <columnas> <escala> <img1> <img2> ...


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var columns := int(args[1])
	var scale := float(args[2])
	var images: Array[Image] = []
	for i in range(3, args.size()):
		var image := Image.load_from_file(args[i])
		if image == null:
			continue
		image.convert(Image.FORMAT_RGB8)
		image.resize(int(image.get_width() * scale), int(image.get_height() * scale))
		images.append(image)
	if images.is_empty():
		quit(1)
		return
	var w := images[0].get_width()
	var h := images[0].get_height()
	var rows := ceili(images.size() / float(columns))
	var sheet := Image.create(w * columns, h * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color.WHITE)
	for i in images.size():
		sheet.blit_rect(images[i], Rect2i(0, 0, w, h), Vector2i((i % columns) * w, (i / columns) * h))
	sheet.save_png(out)
	print("[SHEET] %s (%d)" % [out, images.size()])
	quit()
