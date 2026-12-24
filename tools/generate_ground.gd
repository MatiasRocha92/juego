extends SceneTree

## JUG-144 (D338): guarda los suelos procedurales (ProceduralGround) como PNG en
## assets/terrain_procedural/<categoría>/<id>/, con su .import (mipmaps, sin compresión con pérdida,
## para que de cerca se vea el píxel). Después hay que reimportar (--import).
## Uso: Godot --headless --path . --script res://tools/generate_ground.gd [-- id ... | sheet=<png>]
## `sheet=<png>`: además, una hoja con los colores de todos (dos repeticiones de cada uno).

const IMPORT_TEMPLATE: String = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="%s"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/normal_map=%d
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/size_limit=0
detect_3d/compress_to=0
"""


func _initialize() -> void:
	var only: Array[String] = []
	var sheet_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("sheet="):
			sheet_path = a.trim_prefix("sheet=")
		else:
			only.append(a)
	var size := ProceduralGround.SIZE
	var sheet := Image.create(size * 2 * 5, size * 2 * 2, false, Image.FORMAT_RGB8)
	var index := 0
	for d in ProceduralGround.definitions():
		if not only.is_empty() and not only.has(d.ground_id):
			continue
		var start := Time.get_ticks_msec()
		var images := ProceduralGround.generate(d.ground_id)
		var folder := ProceduralGround.ROOT.path_join(d.category).path_join(d.ground_id)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		for kind: String in ["albedo", "normal", "rough"]:
			var suffix: String = {"albedo": "_diff", "normal": "_nor_gl", "rough": "_rough"}[kind]
			var path := folder.path_join(d.ground_id + suffix + ".png")
			(images[kind] as Image).save_png(path)
			var import_path := path + ".import"
			if not FileAccess.file_exists(import_path):
				var file := FileAccess.open(import_path, FileAccess.WRITE)
				file.store_string(IMPORT_TEMPLATE % [path, 1 if kind == "normal" else 0])
				file.close()
		print("[SUELO] %s (%s): %d ms" % [d.ground_id, d.label, Time.get_ticks_msec() - start])
		var albedo := images["albedo"] as Image
		for t in 4:
			sheet.blit_rect(albedo, Rect2i(0, 0, size, size),
				Vector2i((index % 5) * size * 2 + (t % 2) * size, floori(index / 5.0) * size * 2 + floori(t / 2.0) * size))
		index += 1
	if not sheet_path.is_empty():
		sheet.save_png(sheet_path)
	quit()
