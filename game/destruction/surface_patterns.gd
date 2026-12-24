class_name SurfacePatterns
extends RefCounted

## JUG-173 (D376): dibujo de la superficie de las piezas (muros, sacos, tablas): una textura en grises
## hecha por código (sin archivos), que multiplica el color de la pieza y se proyecta en las tres caras
## (triplanar, en el espacio del objeto), así que un trozo roto conserva las juntas, los bloques, las
## tablas o la trama del saco. Se usa igual en el objeto entero (MapObjectBuilder) y en sus piezas al
## romperse (DestructibleStructure), y en las paredes de tablas del cobertizo.
## Patrones: "brick" (aparejo de ladrillo), "blocks" (bloques o paneles grandes), "stone" (piedra en
## hiladas irregulares), "planks" (tablas verticales), "sack" (trama de saco con costura), "concrete"
## (hormigón con manchas). "" o desconocido: color liso.

const SIZE: int = 128
## Metros que cubre la textura en cada patrón.
const TILE: Dictionary = {"brick": 1.0, "blocks": 2.4, "stone": 1.6, "planks": 1.0, "sack": 0.6, "concrete": 2.0, "thatch": 1.2}

static var _textures: Dictionary = {}
static var _materials: Dictionary = {}


static func has_pattern(pattern: String) -> bool:
	return TILE.has(pattern)


## Material de color `color` con el patrón `pattern` (compartido: uno por color y patrón).
static func material(color: Color, pattern: String) -> StandardMaterial3D:
	var key := "%s|%s" % [color.to_html(), pattern]
	if _materials.has(key):
		return _materials[key]
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.95
	if has_pattern(pattern):
		result.albedo_texture = texture(pattern)
		result.uv1_triplanar = true
		result.uv1_triplanar_sharpness = 4.0
		var scale := 1.0 / float(TILE[pattern])
		result.uv1_scale = Vector3(scale, scale, scale)
		result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_materials[key] = result
	return result


## Textura en grises del patrón (hecha una sola vez).
static func texture(pattern: String) -> ImageTexture:
	if _textures.has(pattern):
		return _textures[pattern]
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var u := float(x) / SIZE
			var v := float(y) / SIZE
			var value := _value(pattern, u, v, x, y)
			image.set_pixel(x, y, Color(value, value, value))
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	_textures[pattern] = result
	return result


## Ruido fijo de un píxel (0..1).
static func _noise(x: int, y: int, salt: int = 0) -> float:
	return float(absi(hash(Vector3i(x, y, salt))) % 1000) / 1000.0


static func _value(pattern: String, u: float, v: float, x: int, y: int) -> float:
	var grain := _noise(x, y) * 0.08
	match pattern:
		"brick":
			# 1 m: 4 ladrillos de 0,25 m a lo largo, 13 hiladas de ~0,077 m (ladrillo + junta), trabadas.
			var rows := 13.0
			var row := floorf(v * rows)
			var shift := 0.5 if int(row) % 2 == 1 else 0.0
			var cu := fposmod(u * 4.0 + shift, 1.0)
			var cv := fposmod(v * rows, 1.0)
			if cv < 0.14 or cu < 0.035:
				return 0.62 + grain
			var brick := int(floorf(u * 4.0 + shift)) + int(row) * 7
			return 0.86 + _noise(brick, 3, 11) * 0.14 - grain
		"blocks":
			# 2,4 m: bloques de 1,2 × 0,6 m trabados.
			var row := floorf(v * 4.0)
			var shift := 0.5 if int(row) % 2 == 1 else 0.0
			var cu := fposmod(u * 2.0 + shift, 1.0)
			var cv := fposmod(v * 4.0, 1.0)
			if cv < 0.03 or cu < 0.012:
				return 0.7 + grain
			return 0.92 + _noise(int(floorf(u * 2.0 + shift)), int(row), 5) * 0.08 - grain - _noise(x / 6, y / 6, 2) * 0.06
		"stone":
			# Hiladas de altura variable y piedras de largo variable.
			var heights := [0.0, 0.16, 0.3, 0.47, 0.6, 0.78, 0.9, 1.0]
			var row := 0
			for k in heights.size() - 1:
				if v >= heights[k] and v < heights[k + 1]:
					row = k
			var top: float = heights[row + 1]
			var bottom: float = heights[row]
			if v - bottom < 0.018 or top - v < 0.018:
				return 0.55 + grain
			var length := 0.18 + _noise(row, 0, 9) * 0.14
			var offset := _noise(row, 1, 9)
			var cu := fposmod(u / length + offset, 1.0)
			if cu < 0.06:
				return 0.55 + grain
			var stone := int(floorf(u / length + offset)) * 13 + row
			return 0.78 + _noise(stone, 2, 4) * 0.22 - grain
		"planks":
			# Tablas verticales de ~0,125 m con rendija y vetas.
			var cu := fposmod(u * 8.0, 1.0)
			if cu < 0.06:
				return 0.45
			var board := int(floorf(u * 8.0))
			var vein := sin((v * 40.0 + _noise(board, 0, 3) * 6.0) + cu * 3.0) * 0.04
			return 0.8 + _noise(board, 1, 3) * 0.15 + vein - grain
		"sack":
			# Trama fina y una costura cada 0,3 m.
			var weave := 0.06 if (x + y) % 4 < 2 else -0.04
			var seam := fposmod(v * 2.0, 1.0)
			if seam < 0.025:
				return 0.62
			return 0.86 + weave - grain
		"concrete":
			return 0.9 - _noise(x / 8, y / 8, 6) * 0.1 - grain
		"thatch":
			# Paja: hebras finas en una dirección, en manojos con hiladas escalonadas.
			var strand := _noise(x, 0, 21) * 0.25 + _noise(x / 3, y / 24, 22) * 0.15
			var course := fposmod(v * 6.0, 1.0)
			var shade := 0.18 if course > 0.85 else 0.0
			return 0.95 - strand - shade - grain
	return 1.0
