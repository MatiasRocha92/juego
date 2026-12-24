extends SceneTree

## JUG-265 (D525): guarda el microrrelieve de los suelos blandos como textura que se repite (terrain_layers.gdshader
## `relief_map`): terrones de ~0,45 m, grumos y grano de ~0,1 m en un cuadro de TILE_M metros, sin costuras. Antes el
## shader los calculaba en cada píxel (1–2 ms de placa en la vista táctica); leída con mipmaps cuesta casi nada y lejos
## se promedia sola en vez de parpadear.
## Canales: R alto (de HEIGHT_MIN a HEIGHT_MAX m), G y B pendiente en x y en z (de -SLOPE_MAX a +SLOPE_MAX).
## Uso: Godot --headless --path . --script res://tools/generate_relief.gd   (después --import)

const PATH: String = "res://assets/terrain_relief/relief_detail.png"
const SIZE: int = 512
## Metros que cubre la textura (MapTerrain.RELIEF_TILE_M debe coincidir).
const TILE_M: float = 4.0
const CLOD_CELLS: int = 9
const LUMP_CELLS: int = 18
const GRAIN_CELLS: int = 36
const CLOD_M: float = 0.05
const LUMP_M: float = 0.03
const GRAIN_M: float = 0.014
const HEIGHT_MIN: float = -0.03
const HEIGHT_MAX: float = 0.07
const SLOPE_MAX: float = 1.0

const IMPORT_TEXT: String = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="%s"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/normal_map=2
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/size_limit=0
detect_3d/compress_to=0
"""


func _initialize() -> void:
	var start := Time.get_ticks_msec()
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var low := 1e9
	var high := -1e9
	var steep := 0.0
	for y in SIZE:
		for x in SIZE:
			var u := (x + 0.5) / SIZE
			var v := (y + 0.5) / SIZE
			var clod := _clods(Vector2(u, v) * CLOD_CELLS, CLOD_CELLS)
			var lump := _noise(Vector2(u, v) * LUMP_CELLS, LUMP_CELLS, 7)
			var grain := _noise(Vector2(u, v) * GRAIN_CELLS, GRAIN_CELLS, 8)
			# Pendientes por metro: cada campo está en celdas y hay N celdas en TILE_M.
			var h := clod.x * CLOD_M + (lump.x - 0.5) * LUMP_M + (grain.x - 0.5) * GRAIN_M
			var slope := Vector2(clod.y, clod.z) * (CLOD_CELLS / TILE_M) * CLOD_M \
				+ Vector2(lump.y, lump.z) * (LUMP_CELLS / TILE_M) * LUMP_M \
				+ Vector2(grain.y, grain.z) * (GRAIN_CELLS / TILE_M) * GRAIN_M
			low = minf(low, h)
			high = maxf(high, h)
			steep = maxf(steep, maxf(absf(slope.x), absf(slope.y)))
			image.set_pixel(x, y, Color(
				clampf(inverse_lerp(HEIGHT_MIN, HEIGHT_MAX, h), 0.0, 1.0),
				clampf(slope.x / SLOPE_MAX * 0.5 + 0.5, 0.0, 1.0),
				clampf(slope.y / SLOPE_MAX * 0.5 + 0.5, 0.0, 1.0)))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()))
	image.save_png(PATH)
	var import_path := PATH + ".import"
	if not FileAccess.file_exists(import_path):
		var file := FileAccess.open(import_path, FileAccess.WRITE)
		file.store_string(IMPORT_TEXT % PATH)
		file.close()
	print("[RELIEVE] %s: alto %.3f..%.3f m, pendiente máx %.2f, %d ms" % [PATH, low, high, steep, Time.get_ticks_msec() - start])
	quit()


## Azar de 0 a 1 de la celda (x, y) repetida cada `period` celdas.
static func _hash(x: int, y: int, period: int, salt: int) -> float:
	var n: int = (posmod(x, period) * 73856093) ^ (posmod(y, period) * 19349663) ^ (salt * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFFFF) / 16777216.0


## Ruido de valores con su pendiente (valor, d/dx, d/dy) en celdas; se repite cada `period` celdas.
static func _noise(p: Vector2, period: int, salt: int) -> Vector3:
	var ix := floori(p.x)
	var iy := floori(p.y)
	var f := p - Vector2(ix, iy)
	var u := f * f * (Vector2(3, 3) - 2.0 * f)
	var du := 6.0 * f * (Vector2.ONE - f)
	var a := _hash(ix, iy, period, salt)
	var b := _hash(ix + 1, iy, period, salt)
	var c := _hash(ix, iy + 1, period, salt)
	var d := _hash(ix + 1, iy + 1, period, salt)
	var k := a - b - c + d
	return Vector3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y,
		du.x * (b - a + k * u.y), du.y * (c - a + k * u.x))


## Terrones: un bulto redondeado por celda (centro, radio y alto al azar); el más alto manda. (alto, d/dx, d/dy).
static func _clods(p: Vector2, period: int) -> Vector3:
	var ix := floori(p.x)
	var iy := floori(p.y)
	var f := p - Vector2(ix, iy)
	var best := Vector3.ZERO
	for y in range(-1, 2):
		for x in range(-1, 2):
			var cx := ix + x
			var cy := iy + y
			var center := Vector2(x, y) + Vector2(_hash(cx, cy, period, 2), _hash(cx, cy, period, 3)) * 0.6 + Vector2(0.2, 0.2)
			var r := 0.3 + 0.25 * _hash(cx, cy, period, 1)
			var amp := 0.4 + 0.6 * _hash(cx, cy, period, 4)
			var to := f - center
			var h := (1.0 - to.length_squared() / (r * r)) * amp
			if h > best.x:
				best = Vector3(h, -2.0 * amp / (r * r) * to.x, -2.0 * amp / (r * r) * to.y)
	return best
