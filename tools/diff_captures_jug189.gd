extends SceneTree

## JUG-189: compara las capturas «antes» y «después» de logs/jug189 en la zona 3D (sin paneles del creador):
## píxeles que cambian más de 24/255 en algún canal y diferencia máxima. Guarda el mapa de diferencias.

func _initialize() -> void:
	var dir := "res://logs/jug189/"
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with("_antes.png"):
			continue
		var other := file.replace("_antes", "_despues")
		if not FileAccess.file_exists(dir + other):
			continue
		var a := Image.load_from_file(dir + file)
		var b := Image.load_from_file(dir + other)
		var editor := file.begins_with("creador")
		var rect := Rect2i(95, 52, 1125, 768) if editor else Rect2i(0, 0, a.get_width(), a.get_height())
		var diff := Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_RGB8)
		var changed := 0
		var worst := 0.0
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var ca := a.get_pixel(x, y)
				var cb := b.get_pixel(x, y)
				var d := maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b))
				worst = maxf(worst, d)
				if d > 24.0 / 255.0:
					changed += 1
				diff.set_pixel(x - rect.position.x, y - rect.position.y, Color(d * 4.0, d * 4.0, d * 4.0))
		diff.save_png(dir + file.replace("_antes.png", "_dif.png"))
		print("[DIFF] %s: %d píxeles cambian > 24/255 (%.3f %%), máx %d" % [file.replace("_antes.png", ""), changed,
			100.0 * changed / (rect.size.x * rect.size.y), roundi(worst * 255.0)])
	quit()
