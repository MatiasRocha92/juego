extends SceneTree

## JUG-222: junta pares de capturas lado a lado (izquierda `sin`, derecha `con`), a media resolución.
##   Godot --headless --path . --script res://tools/side_by_side.gd -- <carpeta sin> <carpeta con> <carpeta salida> [filtro]
## Toma cada PNG de <carpeta con> que tenga el mismo nombre en <carpeta sin> (y contenga `filtro`, si se da).


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("uso: <carpeta sin> <carpeta con> <carpeta salida> [filtro]")
		quit(1)
		return
	var filter := args[3] if args.size() > 3 else ""
	DirAccess.make_dir_recursive_absolute(args[2])
	var count := 0
	for file in DirAccess.get_files_at(args[1]):
		if not file.ends_with(".png") or (filter != "" and not file.contains(filter)):
			continue
		var before := Image.load_from_file(args[0].path_join(file))
		var after := Image.load_from_file(args[1].path_join(file))
		if before == null or after == null:
			continue
		var w := before.get_width() / 2
		var h := before.get_height() / 2
		before.resize(w, h)
		after.resize(w, h)
		var both := Image.create(w * 2 + 8, h, false, before.get_format())
		both.fill(Color.BLACK)
		both.blit_rect(before, Rect2i(0, 0, w, h), Vector2i.ZERO)
		both.blit_rect(after, Rect2i(0, 0, w, h), Vector2i(w + 8, 0))
		both.save_png(args[2].path_join(file))
		count += 1
	print("[PARES] %d" % count)
	quit()
