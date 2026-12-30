class_name GroundMarks
extends Node

## JUG-266 (D526): memoria del suelo blando. Máscara fina (PX_PER_M) repartida en cuadros de TILE_M metros que se crean
## solo donde algo marcó, para que valga igual en un mapa de 2 km. Cada cuadro es una capa de un Texture2DArray; un
## índice (una celda por cuadro) dice qué capa tiene cada cuadro del mapa (0: ninguna). Lo lee terrain_layers.gdshader.
## Canales (RGBA8):
## - R: huella apisonada (oruga o rueda). Cada pasada la oscurece un poco más.
## - G: hacia dónde va lo que pisó o empujó (0 a 1 = 0 a 360° en xz): los tacos se dibujan de través y el pasto
##   aplastado se tumba hacia ese lado (hacia adelante tras una oruga, hacia afuera tras una explosión).
## - B: pasto aplastado (lo escriben las pisadas y las explosiones; lo lee grass.gdshader: punto 2, JUG-267).
## - A: tierra removida a los costados (borde de la huella).
## Solo dibujo: alturas, colisión, cobertura y rutas no cambian (los surcos que hunden el suelo son otro paso).
## Quién escribe: VehicleTrackMarker (las ruedas que apoyan de cada vehículo). Se guarda con el campo (capture/restore).

signal tiles_changed

const TILE_M: float = 32.0
const PX_PER_M: float = 8.0
const TILE_PX: int = 256
const START_LAYERS: int = 16
const MAX_LAYERS: int = 512
## Cuánto apisona una pasada en el suelo más blando, y cuánto suma cada pisada encima (cada cuadro del recorrido
## vuelve a pisar: una oruga de 4 m que avanza de a 0,2 m pisa 20 veces cada punto).
const BASE_STRENGTH: float = 0.55
## Un escalón de la máscara (1/255) por pisada: menos se perdería al guardar en 8 bits.
const REPEAT_ADD: float = 1.0 / 255.0
## Ancho de la tierra removida a cada lado de la huella (m).
const BERM_M: float = 0.18
## Lo que se marca cada suelo (categoría de TextureLibrary). Asfalto y hormigón casi nada.
const SOFTNESS_BY_CATEGORY: Dictionary = {
	"grass": 0.85, "dry_grass": 0.8, "dirt": 1.0, "mud": 1.0, "ploughed_field": 1.0, "gravel": 0.45,
	"asphalt": 0.06, "concrete": 0.06, "brick-block": 0.06, "wall": 0.06,
}
const SOFTNESS_BY_TEXTURE: Dictionary = {"proc_dirt_road": 0.7}
const FLATTEN_M_PER_ROOT: float = 4.0
## JUG-270: pisada de soldado: radio, pasto gastado y apisonado por paso, y tope del apisonado (sin tacos).
const WEAR_RADIUS_M: float = 0.35
const WEAR_B: float = 0.08
const WEAR_R: float = 0.02
const WEAR_R_MAX: float = 0.24
## Más alto que esto sobre el suelo, la explosión no tumba el pasto (salvo las que estallan en el aire a propósito).
const GROUND_TOLERANCE_M: float = 1.5

var map: MapData
var terrain: MapTerrain
## Pisadas que puso (para las pruebas y la evidencia).
var stamp_count: int = 0
## Microsegundos que llevaron las pisadas (para medir el costo).
var stamp_usec: int = 0
var _layer_of: Dictionary = {}
var _images: Array[Image] = []
var _keys: Array[Vector2i] = []
var _dirty: Dictionary = {}
var _tiles: Texture2DArray
var _index_image: Image
var _index: ImageTexture
var _tiles_per_side: int = 0
var _corner := Vector2.ZERO
var _softness_by_layer := PackedFloat32Array()


func setup(map_terrain: MapTerrain, map_data: MapData) -> void:
	terrain = map_terrain
	map = map_data
	clear()


## JUG-267: las explosiones de suelo y en el aire tumban el pasto (radio de `flatten_radius`); las de adentro de una
## casa o en alto, no.
func watch(explosions: ExplosionService) -> void:
	explosions.exploded.connect(func(report: ExplosionService.ExplosionReport) -> void:
		if map == null or report.definition == null:
			return
		var at := report.ground_point if report.airburst else report.origin
		if not report.airburst and at.y - map.height_at(at) > GROUND_TOLERANCE_M:
			return
		if terrain != null and MapTerrain.in_cutout(terrain.cutouts, at, 0.1):
			return
		_flattening.append([at, flatten_radius(report.definition), 0]))


## JUG-267: hasta dónde tumba el pasto una explosión: 4·∛carga m (granada ~2,3 m, mortero de 120 ~5 m, 155 mm ~7,5 m).
static func flatten_radius(definition: ExplosiveDefinition) -> float:
	return clampf(FLATTEN_M_PER_ROOT * pow(maxf(definition.charge_kg, 0.0), 1.0 / 3.0), 1.0, 12.0)


## Borra todas las marcas (mapa nuevo o campo borrado).
func clear() -> void:
	_layer_of.clear()
	_images.clear()
	_keys.clear()
	_dirty.clear()
	_flattening.clear()
	_tiles = null
	stamp_count = 0
	if map == null:
		return
	_tiles_per_side = ceili(map.size_m * MapData.CELL_M / TILE_M)
	var corner := map.vertex_position(0, 0)
	_corner = Vector2(corner.x, corner.z)
	_index_image = Image.create(_tiles_per_side, _tiles_per_side, false, Image.FORMAT_RF)
	_index = ImageTexture.create_from_image(_index_image)
	_softness_by_layer.resize(MapData.MAX_GROUND_LAYERS)
	for k in MapData.MAX_GROUND_LAYERS:
		var entry := TextureLibrary.get_entry(map.ground_layers[k]) if k < map.ground_layers.size() else null
		_softness_by_layer[k] = softness_of(entry)
	if terrain != null:
		terrain.set_marks(null, null, Vector4.ZERO)


static func softness_of(entry: TextureLibrary.Entry) -> float:
	if entry == null:
		return 1.0
	if SOFTNESS_BY_TEXTURE.has(entry.texture_id):
		return float(SOFTNESS_BY_TEXTURE[entry.texture_id])
	return float(SOFTNESS_BY_CATEGORY.get(entry.category, 1.0))


## Qué tan blando es el suelo en `point` (0 a 1) según las capas pintadas en el vértice más cercano.
func softness_at(point: Vector3) -> float:
	if map == null or map.ground_weights.is_empty() or map.ground_layers.is_empty():
		return 1.0
	var grid := map.grid_of(point)
	var ix := clampi(roundi(grid.x), 0, map.side() - 1)
	var iz := clampi(roundi(grid.y), 0, map.side() - 1)
	var w := map.index_of(ix, iz) * 4
	var total := 0.0
	var soft := 0.0
	for k in MapData.MAX_GROUND_LAYERS:
		var weight := float(map.ground_weights[w + k])
		total += weight
		soft += weight * _softness_by_layer[k]
	return soft / total if total > 0.0 else 1.0


## Pisada de un rectángulo de `length` × `width` m centrado en `center` y orientado según `forward` (xz). `strength`
## de 0 a 1 (ya con lo blando del suelo). `berm_m`: ancho de la tierra corrida a cada lado (más en barro, JUG-272).
func stamp(center: Vector3, forward: Vector2, length: float, width: float, strength: float, berm_m: float = BERM_M) -> void:
	if map == null or strength <= 0.0 or forward.length_squared() < 1e-6:
		return
	var started := Time.get_ticks_usec()
	var dir := forward.normalized()
	var side := Vector2(-dir.y, dir.x)
	var half_l := length * 0.5
	var half_w := width * 0.5
	var reach := half_w + berm_m
	var extent := Vector2(absf(dir.x) * half_l + absf(side.x) * reach, absf(dir.y) * half_l + absf(side.y) * reach)
	var c := Vector2(center.x, center.z)
	var g := fposmod(atan2(dir.y, dir.x), TAU) / TAU
	var from := ((c - extent - _corner) * PX_PER_M).floor()
	var to := ((c + extent - _corner) * PX_PER_M).ceil()
	var touched := false
	for py in range(int(from.y), int(to.y) + 1):
		for px in range(int(from.x), int(to.x) + 1):
			var world := _corner + (Vector2(px, py) + Vector2(0.5, 0.5)) / PX_PER_M
			var rel := world - c
			var u := absf(rel.dot(dir))
			if u > half_l:
				continue
			var v := absf(rel.dot(side))
			# Borde con algo de ruido (la tierra no se corta recto).
			var jag := (_hash(px, py) - 0.5) * 0.06
			var inside := 1.0 - smoothstep(half_w - 0.05 + jag, half_w + 0.02 + jag, v)
			var berm := 0.0
			if v > half_w - 0.02 and v < reach + jag:
				berm = 1.0 - absf((v - half_w - berm_m * 0.4) / (berm_m * 0.7))
			# Los extremos del rectángulo, suaves (la pisada siguiente se superpone).
			inside *= 1.0 - smoothstep(half_l - 0.15, half_l, u)
			if inside <= 0.01 and berm <= 0.01:
				continue
			touched = _write(px, py, inside * strength, g, clampf(berm, 0.0, 1.0) * strength) or touched
	if touched:
		stamp_count += 1
	stamp_usec += Time.get_ticks_usec() - started


## JUG-267: la onda de una explosión tumba el pasto hacia afuera hasta `radius` m (del todo en la mitad de adentro,
## con borde irregular). No apisona ni toca la dirección de una huella ya hecha. Devuelve los píxeles que cambió.
func flatten(center: Vector3, radius: float) -> int:
	if map == null or radius <= 0.0:
		return 0
	var job: Array = [center, radius, 0]
	return _flatten_rows(job, 1 << 30)


## JUG-288 (D550): los pasos de una explosión grande son miles de píxeles (24 ms de un 155): se hacen por renglones, unos
## FLATTEN_PIXELS por cuadro (el fogonazo y la tierra tapan el suelo mientras tanto). [centro, radio, renglón que sigue].
const FLATTEN_PIXELS: int = 1800
## JUG-330: con C++ (BlastTools.flatten_span) alcanza para la mancha entera en un cuadro o dos.
const NATIVE_FLATTEN_PIXELS: int = 14000
var _tools: RefCounted = NativeCode.make(&"BlastTools")
var _flattening: Array = []


## Termina lo que quede por tumbar (antes de leer o guardar la máscara).
func flush() -> void:
	while not _flattening.is_empty():
		_flatten_rows(_flattening.pop_front(), 1 << 30)


## Renglones de `job` hasta gastar `pixels`. Devuelve los píxeles que cambió.
func _flatten_rows(job: Array, pixels: int) -> int:
	var started := Time.get_ticks_usec()
	var c := Vector2(job[0].x, job[0].z)
	var radius: float = job[1]
	var from := ((c - Vector2.ONE * radius * 1.2 - _corner) * PX_PER_M).floor()
	var to := ((c + Vector2.ONE * radius * 1.2 - _corner) * PX_PER_M).ceil()
	var changed := 0
	var py := int(from.y) + int(job[2])
	const HALF: float = 0.5 / 255.0
	while py <= int(to.y) and pixels > 0:
		var ry := _corner.y + (py + 0.5) / PX_PER_M - c.y
		var half := sqrt(maxf(radius * radius * 1.44 - ry * ry, 0.0))
		var px := maxi(int(from.x), floori((c.x - half - _corner.x) * PX_PER_M))
		var last := mini(int(to.x), ceili((c.x + half - _corner.x) * PX_PER_M))
		pixels -= maxi(last - px, 1)
		if _tools != null:
			changed += _flatten_native(py, px, last, c, radius)
			py += 1
			continue
		var block := -1000000000
		var edge := 0.0
		var tile := -1000000000
		var image: Image = null
		var layer := -1
		var iy := posmod(py, TILE_PX)
		while px <= last:
			if px >> 3 != block:
				block = px >> 3
				edge = radius * (0.8 + 0.4 * _hash(block, py >> 3))
			var rx := _corner.x + (px + 0.5) / PX_PER_M - c.x
			var d := sqrt(rx * rx + ry * ry)
			if d < edge:
				if floori(float(px) / TILE_PX) != tile:
					tile = floori(float(px) / TILE_PX)
					var key := Vector2i(tile, floori(float(py) / TILE_PX))
					layer = _layer_of.get(key, -1) if _in_map(key) else -1
					if layer < 0 and _in_map(key):
						layer = _add_tile(key, null)
					image = _images[layer] if layer >= 0 else null
				if image != null:
					var ix := px - tile * TILE_PX
					var amount := 1.0 - smoothstep(edge * 0.5, edge, d)
					var old := image.get_pixel(ix, iy)
					if old.b < amount:
						# Donde hay huella, su dirección manda (los tacos).
						if old.r <= 0.05:
							old.g = minf(fposmod(atan2(ry, rx), TAU) / TAU + HALF, 1.0)
						else:
							old.g = minf(old.g + HALF, 1.0)
						old.b = minf(amount + HALF, 1.0)
						image.set_pixel(ix, iy, old)
						_dirty[layer] = true
						changed += 1
			px += 1
		py += 1
	job[2] = py - int(from.y)
	if py > int(to.y):
		job[2] = -1
	stamp_usec += Time.get_ticks_usec() - started
	return changed


## JUG-330: el renglón `py` de `px` a `last`, por cuadrados de textura.
func _flatten_native(py: int, px: int, last: int, center: Vector2, radius: float) -> int:
	var changed := 0
	var row := floori(float(py) / TILE_PX)
	while px <= last:
		var key := Vector2i(floori(float(px) / TILE_PX), row)
		var stop := mini(last, (key.x + 1) * TILE_PX - 1)
		if _in_map(key):
			var layer: int = _layer_of.get(key, -1)
			var done: int = _tools.call(&"flatten_span", _images[layer] if layer >= 0 else null, py, px, stop, key.x, TILE_PX, _corner, center, radius, PX_PER_M)
			if done < 0:
				layer = _add_tile(key, null)
				done = 0 if layer < 0 else _tools.call(&"flatten_span", _images[layer], py, px, stop, key.x, TILE_PX, _corner, center, radius, PX_PER_M)
			if done > 0:
				_dirty[layer] = true
				changed += done
		px = stop + 1
	return changed


## JUG-270 (D530): un paso de soldado en `point` hacia `forward` (xz): gasta un poco el pasto (B) y apisona apenas (R,
## hasta WEAR_R_MAX: debajo de lo que dibuja tacos). Muchas pasadas por el mismo lugar hacen un sendero. `strength`: lo
## blando del suelo. Devuelve los píxeles que cambió.
func wear(point: Vector3, forward: Vector2, strength: float) -> int:
	if map == null or strength <= 0.0:
		return 0
	var started := Time.get_ticks_usec()
	var c := Vector2(point.x, point.z)
	var g := fposmod(atan2(forward.y, forward.x), TAU) / TAU if forward.length_squared() > 1e-6 else -1.0
	var from := ((c - Vector2.ONE * WEAR_RADIUS_M - _corner) * PX_PER_M).floor()
	var to := ((c + Vector2.ONE * WEAR_RADIUS_M - _corner) * PX_PER_M).ceil()
	var changed := 0
	for py in range(int(from.y), int(to.y) + 1):
		for px in range(int(from.x), int(to.x) + 1):
			var d := (_corner + (Vector2(px, py) + Vector2(0.5, 0.5)) / PX_PER_M - c).length()
			if d >= WEAR_RADIUS_M:
				continue
			var k := 1.0 - d / WEAR_RADIUS_M
			var key := Vector2i(floori(float(px) / TILE_PX), floori(float(py) / TILE_PX))
			if not _in_map(key):
				continue
			var layer: int = _layer_of.get(key, -1)
			if layer < 0:
				layer = _add_tile(key, null)
				if layer < 0:
					continue
			var image := _images[layer]
			var x := px - key.x * TILE_PX
			var y := py - key.y * TILE_PX
			var old := image.get_pixel(x, y)
			var r := old.r
			if r < WEAR_R_MAX:
				r = minf(WEAR_R_MAX, r + WEAR_R * k * strength)
			var b := minf(1.0, old.b + WEAR_B * k)
			# La dirección: la de una huella de oruga manda; si no, la del paso (el pasto se tumba hacia donde caminan).
			var gg := old.g if old.r > WEAR_R_MAX + 0.02 or g < 0.0 else g
			const HALF: float = 0.5 / 255.0
			image.set_pixel(x, y, Color(minf(r + HALF, 1.0), minf(gg + HALF, 1.0), minf(b + HALF, 1.0), old.a))
			_dirty[layer] = true
			changed += 1
	stamp_usec += Time.get_ticks_usec() - started
	return changed


## Marcas guardadas: {"x,y": PNG en base64} por cuadro.
func capture() -> Dictionary:
	flush()
	var out := {}
	for layer in _images.size():
		var key := _keys[layer]
		out["%d,%d" % [key.x, key.y]] = Marshalls.raw_to_base64(_images[layer].save_png_to_buffer())
	return out


func restore(data: Dictionary) -> void:
	clear()
	for text: String in data:
		var parts := text.split(",")
		if parts.size() != 2:
			continue
		var image := Image.new()
		if image.load_png_from_buffer(Marshalls.base64_to_raw(str(data[text]))) != OK:
			continue
		if image.get_width() != TILE_PX or image.get_height() != TILE_PX:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var key := Vector2i(int(parts[0]), int(parts[1]))
		if not _in_map(key):
			continue
		_add_tile(key, image)


func tile_count() -> int:
	return _images.size()


## Valor de la máscara en `point` (para las pruebas): R huella, G dirección, B pasto, A borde.
func value_at(point: Vector3) -> Color:
	flush()
	var p := (Vector2(point.x, point.z) - _corner) * PX_PER_M
	var px := floori(p.x)
	var py := floori(p.y)
	var key := Vector2i(floori(float(px) / TILE_PX), floori(float(py) / TILE_PX))
	if not _layer_of.has(key):
		return Color(0, 0, 0, 0)
	return _images[_layer_of[key]].get_pixel(px - key.x * TILE_PX, py - key.y * TILE_PX)


func _process(_delta: float) -> void:
	if not _flattening.is_empty():
		_flatten_rows(_flattening[0], FLATTEN_PIXELS if _tools == null else NATIVE_FLATTEN_PIXELS)
		if _flattening[0][2] < 0:
			_flattening.pop_front()
	if _dirty.is_empty() or _tiles == null:
		return
	for layer: int in _dirty:
		RenderingServer.texture_2d_update(_tiles.get_rid(), _images[layer], layer)
	_dirty.clear()


func _write(px: int, py: int, amount: float, g: float, berm: float) -> bool:
	var key := Vector2i(floori(float(px) / TILE_PX), floori(float(py) / TILE_PX))
	if not _in_map(key):
		return false
	var layer: int = _layer_of.get(key, -1)
	if layer < 0:
		layer = _add_tile(key, null)
		if layer < 0:
			return false
	var image := _images[layer]
	var x := px - key.x * TILE_PX
	var y := py - key.y * TILE_PX
	var old := image.get_pixel(x, y)
	var r := old.r
	var gg := old.g
	var b := old.b
	if amount > 0.01:
		# Pasto aplastado: del todo donde pisó (aunque el suelo sea duro, la brizna se dobla igual).
		b = maxf(b, minf(1.0, amount * 3.0))
		r = maxf(r, amount * BASE_STRENGTH)
		if amount > 0.3:
			r = minf(1.0, r + REPEAT_ADD)
		if amount > 0.3:
			gg = g
	# La tierra removida no tapa una huella anterior.
	var a := maxf(old.a, berm * (1.0 - r))
	# Image trunca al pasar a 8 bits: medio escalón para que redondee.
	const HALF: float = 0.5 / 255.0
	image.set_pixel(x, y, Color(minf(r + HALF, 1.0), minf(gg + HALF, 1.0), minf(b + HALF, 1.0), minf(a + HALF, 1.0)))
	_dirty[layer] = true
	return true


func _in_map(key: Vector2i) -> bool:
	return key.x >= 0 and key.y >= 0 and key.x < _tiles_per_side and key.y < _tiles_per_side


## Cuadro nuevo (vacío o `image`). Devuelve su capa (-1 si ya no hay lugar).
func _add_tile(key: Vector2i, image: Image) -> int:
	if _images.size() >= MAX_LAYERS:
		return -1
	if image == null:
		image = Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
	var layer := _images.size()
	_images.append(image)
	_keys.append(key)
	_layer_of[key] = layer
	_index_image.set_pixel(key.x, key.y, Color(layer + 1, 0, 0))
	_index.update(_index_image)
	if _tiles == null or layer >= _tiles.get_layers():
		_rebuild_array()
	else:
		_dirty[layer] = true
	return layer


## Arma de nuevo el arreglo de capas con lugar para el doble (o START_LAYERS) y se lo pasa al terreno.
func _rebuild_array() -> void:
	var count := START_LAYERS
	while count < _images.size():
		count *= 2
	count = mini(count, MAX_LAYERS)
	var images: Array[Image] = []
	images.append_array(_images)
	var blank := Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
	while images.size() < count:
		images.append(blank)
	_tiles = Texture2DArray.new()
	_tiles.create_from_images(images)
	_dirty.clear()
	if terrain != null:
		terrain.set_marks(_tiles, _index, Vector4(_corner.x, _corner.y, TILE_M, float(_tiles_per_side)))
	tiles_changed.emit()


static func _hash(x: int, y: int) -> float:
	var n: int = (x * 73856093) ^ (y * 19349663)
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0xFFFF) / 65536.0
