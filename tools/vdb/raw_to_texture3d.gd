extends SceneTree

## JUG-238: pasa el bloque crudo de tools/vdb/vdb_to_raw.py a un recurso de Godot (ImageTexture3D, RG8: R densidad, G
## llamas, con raíz cuadrada): los cuadros apilados en profundidad (cuadro k ocupa las capas k·alto … k·alto + alto − 1).
##   Godot --headless --path . --script res://tools/vdb/raw_to_texture3d.gd -- <entrada.raw> <salida.res>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open(args[0], FileAccess.READ)
	if file == null or file.get_buffer(4).get_string_from_ascii() != "VDB3":
		push_error("no es un bloque VDB3: %s" % args[0])
		quit(1)
		return
	var width := file.get_32()
	var height := file.get_32()
	var frames := file.get_32()
	var layer_bytes := width * width * 2
	# JUG-240: comprimida en la placa (BC5/RGTC, 1 byte por vóxel en vez de 2) salvo "--crudo".
	var compress := not args.has("--crudo")
	var images: Array[Image] = []
	for k in frames * height:
		var image := Image.create_from_data(width, width, false, Image.FORMAT_RG8, file.get_buffer(layer_bytes))
		if compress:
			image.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL)
		images.append(image)
	var format := images[0].get_format()
	var odd := 0
	for image in images:
		if image.get_format() != format or image.has_mipmaps():
			odd += 1
	if odd > 0:
		print("[VDB] capas con otro formato o con mipmaps: %d" % odd)
	print("[VDB] formato de capa: %d (RG8 = %d, RGTC_RG = %d)" % [format, Image.FORMAT_RG8, Image.FORMAT_RGTC_RG])
	var texture := ImageTexture3D.new()
	var error := texture.create(format, width, width, frames * height, false, images)
	if error != OK:
		push_error("ImageTexture3D.create: %s" % error_string(error))
		quit(1)
		return
	texture.set_meta("frames", frames)
	texture.set_meta("frame_layers", height)
	# Fracción del lado de la caja que ocupa el ancho de la bola en su punto más grande (cubo de 224 vóxeles: 0,55).
	texture.set_meta("fire_span", 0.55 if width != 64 else 0.48)
	# JUG-242: «--span X» para otras simulaciones.
	var span_at := args.find("--span")
	if span_at >= 0 and span_at + 1 < args.size():
		texture.set_meta("fire_span", float(args[span_at + 1]))
	error = ResourceSaver.save(texture, args[1], ResourceSaver.FLAG_COMPRESS)
	var back := load(args[1]) as ImageTexture3D
	print("[VDB] %d cuadros de %d×%d×%d → %s (%s); recargado: %s %d×%d×%d" % [frames, width, width, height, args[1],
		error_string(error), str(back != null), back.get_width() if back else 0, back.get_height() if back else 0,
		back.get_depth() if back else 0])
	quit()
