class_name ProceduralGround
extends RefCounted

## JUG-144 (D338): suelos procedurales. Cada suelo es una textura chica sin costuras (SIZE px por
## TILE_M m: de cerca se ve apenas pixelada) hecha con ruido y formas dibujadas: briznas, terrones,
## piedras, hojas, grietas, juntas. Da color, relieve (normal OpenGL) y rugosidad.
## tools/generate_ground.gd las guarda en ROOT/<categoría>/<id>/ con los nombres que reconoce
## TextureLibrary (`_diff`, `_nor_gl`, `_rough`); TextureLibrary las lista antes que las descargadas.
## Que no se note la repetición lo hace el shader del suelo (terrain_layers.gdshader): cada suelo se
## lee girado y a otra escala por manchas, y una variación grande cambia tono y humedad.

const ROOT: String = "res://assets/terrain_procedural"
const SIZE: int = 256

class Definition:
	extends RefCounted
	var ground_id: String
	var category: String
	var label: String
	## Metros que cubre una repetición.
	var tile_m: float
	## Dibujo regular (juntas, surcos, hileras): el shader no lo mezcla con una lectura girada.
	var regular: bool

	func _init(id: String, cat: String, text: String, tile: float, is_regular: bool = false) -> void:
		ground_id = id
		category = cat
		label = text
		tile_m = tile
		regular = is_regular


static var _definitions: Array[Definition] = []


static func definitions() -> Array[Definition]:
	if _definitions.is_empty():
		_definitions = [
			Definition.new("proc_grass", "grass", "Pasto verde", 4.0),
			Definition.new("proc_dry_grass", "dry_grass", "Pasto seco (estepa)", 4.0),
			Definition.new("proc_ploughed", "ploughed_field", "Tierra negra arada", 4.0, true),
			Definition.new("proc_stubble", "ploughed_field", "Rastrojo de trigo", 4.0, true),
			Definition.new("proc_mud", "mud", "Barro", 4.0),
			Definition.new("proc_dirt_road", "dirt", "Camino de tierra", 4.0),
			Definition.new("proc_gravel", "gravel", "Ripio", 2.0),
			Definition.new("proc_asphalt", "asphalt", "Asfalto gastado", 4.0),
			Definition.new("proc_leaves", "dirt", "Hojarasca de bosque", 3.0),
			Definition.new("proc_concrete", "brick-block", "Hormigón (patio)", 4.0, true),
		]
	return _definitions


static func _fract(v: float) -> float:
	return v - floor(v)


static func get_definition(ground_id: String) -> Definition:
	for d in definitions():
		if d.ground_id == ground_id:
			return d
	return null


## Imágenes del suelo `ground_id`: {"albedo": Image RGB8, "normal": Image RGB8, "rough": Image L8}.
static func generate(ground_id: String) -> Dictionary:
	var g := _Canvas.new(SIZE, hash(ground_id))
	match ground_id:
		"proc_grass":
			_grass(g)
		"proc_dry_grass":
			_dry_grass(g)
		"proc_ploughed":
			_ploughed(g)
		"proc_stubble":
			_stubble(g)
		"proc_mud":
			_mud(g)
		"proc_dirt_road":
			_dirt_road(g)
		"proc_gravel":
			_gravel(g)
		"proc_asphalt":
			_asphalt(g)
		"proc_leaves":
			_leaves(g)
		"proc_concrete":
			_concrete(g)
		_:
			return {}
	return {"albedo": g.albedo_image(), "normal": g.normal_image(), "rough": g.rough_image()}


# --- Recetas ---------------------------------------------------------------------------------------

static func _grass(g: _Canvas) -> void:
	var soil := g.noise(6, 3, FastNoiseLite.TYPE_SIMPLEX)
	var cover := g.noise(3, 3, FastNoiseLite.TYPE_SIMPLEX)
	var tone := g.noise(10, 2, FastNoiseLite.TYPE_SIMPLEX)
	for i in g.count:
		var dirt := Color(0.30, 0.24, 0.16).lerp(Color(0.22, 0.17, 0.11), soil[i])
		var base := Color(0.24, 0.33, 0.12).lerp(Color(0.34, 0.42, 0.17), tone[i])
		g.set_pixel(i, dirt.lerp(base, smoothstep(0.12, 0.3, cover[i] * 0.7 + soil[i] * 0.3)), soil[i] * 0.2, 0.92)
	var greens: Array[Color] = [Color(0.22, 0.34, 0.10), Color(0.30, 0.42, 0.14), Color(0.38, 0.48, 0.18),
		Color(0.27, 0.36, 0.12), Color(0.45, 0.50, 0.22), Color(0.52, 0.50, 0.26)]
	for n in 9000:
		var x := g.rng.randf() * g.size
		var y := g.rng.randf() * g.size
		if g.rng.randf() > smoothstep(0.05, 0.35, g.sample(cover, x, y)) + 0.2:
			continue
		var c: Color = greens[g.rng.randi() % greens.size()]
		c = c.lightened(g.rng.randf_range(-0.1, 0.12))
		g.stroke(x, y, g.rng.randf_range(-1.0, 1.0) + PI * 0.5 * float(g.rng.randi() % 2), g.rng.randf_range(3.0, 9.0), 1.0, c, 0.35, 0.9)


static func _dry_grass(g: _Canvas) -> void:
	var soil := g.noise(5, 3, FastNoiseLite.TYPE_SIMPLEX)
	var tone := g.noise(8, 2, FastNoiseLite.TYPE_SIMPLEX)
	for i in g.count:
		var c := Color(0.58, 0.50, 0.37).lerp(Color(0.48, 0.41, 0.30), soil[i])
		g.set_pixel(i, c.lerp(Color(0.66, 0.58, 0.38), tone[i] * 0.4), soil[i] * 0.15, 0.95)
	var straws: Array[Color] = [Color(0.78, 0.68, 0.43), Color(0.70, 0.60, 0.36), Color(0.62, 0.55, 0.33),
		Color(0.83, 0.75, 0.52), Color(0.55, 0.50, 0.32), Color(0.50, 0.52, 0.30)]
	# Matas: briznas que salen de un centro.
	for tuft in 150:
		var cx := g.rng.randf() * g.size
		var cy := g.rng.randf() * g.size
		var blades := g.rng.randi_range(15, 45)
		for b in blades:
			var a := g.rng.randf() * TAU
			var c: Color = straws[g.rng.randi() % straws.size()]
			g.stroke(cx + cos(a) * 1.5, cy + sin(a) * 1.5, a, g.rng.randf_range(4.0, 12.0), 1.0, c.lightened(g.rng.randf_range(-0.08, 0.1)), 0.45, 0.95)
	for n in 2500:
		var c: Color = straws[g.rng.randi() % straws.size()]
		g.stroke(g.rng.randf() * g.size, g.rng.randf() * g.size, g.rng.randf() * TAU, g.rng.randf_range(3.0, 8.0), 1.0, c, 0.2, 0.95)


static func _ploughed(g: _Canvas) -> void:
	var clods := g.noise(40, 2, FastNoiseLite.TYPE_CELLULAR)
	var fine := g.noise(24, 3, FastNoiseLite.TYPE_SIMPLEX)
	var warp := g.noise(2, 2, FastNoiseLite.TYPE_SIMPLEX)
	var dry := g.noise(4, 2, FastNoiseLite.TYPE_SIMPLEX)
	var furrows := 7.0
	for i in g.count:
		var y := float(floori(float(i) / g.size))
		var phase := (y / g.size + (warp[i] - 0.5) * 0.04) * furrows * TAU
		var ridge := 0.5 + 0.5 * sin(phase)
		var h := ridge * 0.7 + clods[i] * 0.25 + fine[i] * 0.1
		var c := Color(0.11, 0.085, 0.065).lerp(Color(0.24, 0.19, 0.14), clamp(ridge * 0.6 + clods[i] * 0.3 + dry[i] * 0.3 - 0.1, 0.0, 1.0))
		c = c.lerp(Color(0.33, 0.27, 0.20), smoothstep(0.7, 0.95, fine[i]) * 0.5)
		g.set_pixel(i, c, h, 0.97)
	# Terrones sueltos.
	for n in 700:
		var cx := g.rng.randf() * g.size
		var cy := g.rng.randf() * g.size
		var r := g.rng.randf_range(1.5, 4.0)
		g.ellipse(cx, cy, r, r * g.rng.randf_range(0.6, 1.0), g.rng.randf() * TAU,
			Color(0.16, 0.12, 0.09).lightened(g.rng.randf_range(0.0, 0.15)), 0.35, 0.97)


static func _stubble(g: _Canvas) -> void:
	var soil := g.noise(6, 3, FastNoiseLite.TYPE_SIMPLEX)
	var fine := g.noise(30, 2, FastNoiseLite.TYPE_SIMPLEX)
	for i in g.count:
		var c := Color(0.50, 0.41, 0.29).lerp(Color(0.40, 0.32, 0.22), soil[i])
		g.set_pixel(i, c.lerp(Color(0.58, 0.49, 0.35), fine[i] * 0.4), fine[i] * 0.15, 0.95)
	# Paja tirada.
	var straw: Array[Color] = [Color(0.82, 0.72, 0.45), Color(0.74, 0.63, 0.38), Color(0.66, 0.57, 0.36)]
	for n in 3000:
		var c: Color = straw[g.rng.randi() % straw.size()]
		g.stroke(g.rng.randf() * g.size, g.rng.randf() * g.size, g.rng.randf_range(-0.4, 0.4), g.rng.randf_range(3.0, 9.0), 1.0,
			c.lightened(g.rng.randf_range(-0.1, 0.05)), 0.2, 0.9)
	# Hileras de tallos cortados (20 por repetición: unos 20 cm).
	var rows := 20
	for row in rows:
		var y := (row + 0.5) * g.size / float(rows)
		var x := g.rng.randf() * 3.0
		while x < g.size:
			var c: Color = straw[g.rng.randi() % straw.size()].lightened(0.06)
			g.ellipse(x, y + g.rng.randf_range(-1.2, 1.2), 1.1, 1.1, 0.0, c, 0.6, 0.85)
			g.ellipse(x + 0.5, y + 0.8, 1.0, 0.6, 0.0, Color(0.30, 0.24, 0.16), 0.0, 0.95)
			x += g.rng.randf_range(2.0, 5.0)


static func _mud(g: _Canvas) -> void:
	var shape := g.noise(4, 4, FastNoiseLite.TYPE_SIMPLEX)
	var fine := g.noise(20, 3, FastNoiseLite.TYPE_SIMPLEX)
	var tone := g.noise(7, 2, FastNoiseLite.TYPE_SIMPLEX)
	for i in g.count:
		var h := shape[i] * 0.8 + fine[i] * 0.2
		var wet := 1.0 - smoothstep(0.12, 0.3, shape[i])
		var c := Color(0.33, 0.25, 0.16).lerp(Color(0.24, 0.18, 0.12), tone[i])
		c = c.lerp(Color(0.40, 0.32, 0.22), smoothstep(0.65, 0.9, h) * 0.6)
		c = c.lerp(Color(0.17, 0.13, 0.09), wet * 0.7)
		var rough := lerpf(0.75, 0.12, wet)
		g.set_pixel(i, c, lerpf(h, 0.3, wet), rough)
	# Piedritas y marcas.
	for n in 250:
		var r := g.rng.randf_range(0.8, 2.0)
		g.ellipse(g.rng.randf() * g.size, g.rng.randf() * g.size, r, r * 0.8, g.rng.randf() * TAU,
			Color(0.36, 0.32, 0.27).lightened(g.rng.randf_range(-0.1, 0.1)), 0.3, 0.7)


static func _dirt_road(g: _Canvas) -> void:
	var soil := g.noise(5, 3, FastNoiseLite.TYPE_SIMPLEX)
	var fine := g.noise(32, 2, FastNoiseLite.TYPE_SIMPLEX)
	var cover := g.noise(3, 3, FastNoiseLite.TYPE_SIMPLEX)
	# Surcos suaves a lo largo (x): suma de senos en y con fases al azar.
	var phases: Array[float] = []
	for k in 6:
		phases.append(g.rng.randf() * TAU)
	for i in g.count:
		var y := float(floori(float(i) / g.size)) / g.size
		var streak := 0.0
		for k in 6:
			streak += sin(y * TAU * float(3 + k * 2) + phases[k]) / float(k + 1)
		streak = streak * 0.25 + 0.5
		var c := Color(0.54, 0.45, 0.33).lerp(Color(0.45, 0.37, 0.27), soil[i])
		c = c.lerp(Color(0.40, 0.33, 0.24), (1.0 - streak) * 0.35)
		c = c.lerp(Color(0.62, 0.53, 0.40), smoothstep(0.7, 0.95, fine[i]) * 0.4)
		g.set_pixel(i, c, streak * 0.5 + fine[i] * 0.2, 0.9)
	for n in 900:
		var r := g.rng.randf_range(0.7, 2.2)
		var grey := g.rng.randf_range(0.38, 0.62)
		g.ellipse(g.rng.randf() * g.size, g.rng.randf() * g.size, r, r * g.rng.randf_range(0.6, 1.0), g.rng.randf() * TAU,
			Color(grey, grey * 0.95, grey * 0.88), 0.4, 0.75)
	var greens: Array[Color] = [Color(0.32, 0.38, 0.16), Color(0.42, 0.44, 0.22), Color(0.52, 0.50, 0.30)]
	for n in 1500:
		var x := g.rng.randf() * g.size
		var y := g.rng.randf() * g.size
		if g.sample(cover, x, y) < 0.68:
			continue
		g.stroke(x, y, g.rng.randf() * TAU, g.rng.randf_range(3.0, 7.0), 1.0, greens[g.rng.randi() % greens.size()], 0.3, 0.9)


static func _gravel(g: _Canvas) -> void:
	var cells := FastNoiseLite.new()
	cells.seed = g.rng.randi()
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.frequency = 22.0 / g.size
	cells.cellular_jitter = 1.0
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var edge := g.noise_from(cells)
	cells.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var value := g.noise_from(cells)
	var dirt := g.noise(8, 2, FastNoiseLite.TYPE_SIMPLEX)
	for i in g.count:
		var stone := smoothstep(0.02, 0.35, edge[i])
		var v := value[i]
		var grey := lerpf(0.36, 0.70, _fract(v * 7.31))
		var c := Color(grey, grey * lerpf(0.94, 1.0, v), grey * lerpf(0.86, 0.98, _fract(v * 3.7)))
		c = c.lerp(Color(0.20, 0.17, 0.14), (1.0 - stone) * 0.9)
		c = c.lerp(Color(0.42, 0.36, 0.28), dirt[i] * 0.25)
		g.set_pixel(i, c, stone * (0.6 + 0.4 * _fract(v * 5.1)), lerpf(0.95, 0.65, stone))


static func _asphalt(g: _Canvas) -> void:
	var tone := g.noise(4, 3, FastNoiseLite.TYPE_SIMPLEX)
	var grain := g.noise(90, 1, FastNoiseLite.TYPE_VALUE)
	var cells := FastNoiseLite.new()
	cells.seed = g.rng.randi()
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.frequency = 4.0 / g.size
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cells.fractal_type = FastNoiseLite.FRACTAL_NONE
	var cracks := g.noise_from(cells)
	cells.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	cells.frequency = 2.0 / g.size
	var patches := g.noise_from(cells)
	var crack_zone := g.noise(3, 2, FastNoiseLite.TYPE_SIMPLEX)
	for i in g.count:
		var c := Color(0.20, 0.20, 0.20).lerp(Color(0.27, 0.27, 0.26), tone[i])
		if patches[i] > 0.85:
			c = c.darkened(0.1)
		var speck := smoothstep(0.72, 0.9, grain[i])
		c = c.lerp(Color(0.48, 0.46, 0.43), speck * 0.6)
		var crack := (1.0 - smoothstep(0.0, 0.03, cracks[i])) * smoothstep(0.62, 0.78, crack_zone[i])
		c = c.lerp(Color(0.07, 0.07, 0.07), crack)
		g.set_pixel(i, c, 0.5 + grain[i] * 0.15 - crack * 0.5, lerpf(0.85, 0.95, crack))


static func _leaves(g: _Canvas) -> void:
	var soil := g.noise(6, 3, FastNoiseLite.TYPE_SIMPLEX)
	for i in g.count:
		g.set_pixel(i, Color(0.20, 0.15, 0.10).lerp(Color(0.14, 0.10, 0.07), soil[i]), 0.0, 0.9)
	var colors: Array[Color] = [Color(0.55, 0.33, 0.14), Color(0.66, 0.42, 0.16), Color(0.45, 0.27, 0.12),
		Color(0.72, 0.55, 0.22), Color(0.38, 0.24, 0.13), Color(0.50, 0.28, 0.14), Color(0.48, 0.42, 0.20), Color(0.34, 0.27, 0.18)]
	for n in 2600:
		var length := g.rng.randf_range(3.0, 7.0)
		var c: Color = colors[g.rng.randi() % colors.size()].lightened(g.rng.randf_range(-0.12, 0.08))
		var cx := g.rng.randf() * g.size
		var cy := g.rng.randf() * g.size
		var a := g.rng.randf() * TAU
		g.ellipse(cx, cy, length, length * g.rng.randf_range(0.4, 0.6), a, c, 0.25 + n * 0.0002, 0.8)
		# Nervio central.
		g.stroke(cx - cos(a) * length * 0.8, cy - sin(a) * length * 0.8, a, length * 1.6, 1.0, c.darkened(0.3), 0.25 + n * 0.0002, 0.8)
	for n in 60:
		g.stroke(g.rng.randf() * g.size, g.rng.randf() * g.size, g.rng.randf() * TAU, g.rng.randf_range(15.0, 40.0), 1.5,
			Color(0.24, 0.17, 0.11), 0.9, 0.9)


static func _concrete(g: _Canvas) -> void:
	var stain := g.noise(5, 4, FastNoiseLite.TYPE_SIMPLEX)
	var grain := g.noise(70, 1, FastNoiseLite.TYPE_VALUE)
	var moss := g.noise(6, 3, FastNoiseLite.TYPE_SIMPLEX)
	var cells := FastNoiseLite.new()
	cells.seed = g.rng.randi()
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.frequency = 5.0 / g.size
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var cracks := g.noise_from(cells)
	var slabs := 2
	var slab_px := floori(float(g.size) / slabs)
	var slab_tone: Array[float] = []
	for k in slabs * slabs:
		slab_tone.append(g.rng.randf_range(-0.06, 0.06))
	for i in g.count:
		var x := i % g.size
		var y := floori(float(i) / g.size)
		var jx := mini(x % slab_px, slab_px - 1 - x % slab_px)
		var jy := mini(y % slab_px, slab_px - 1 - y % slab_px)
		var joint := 1.0 - smoothstep(0.0, 2.0, float(mini(jx, jy)))
		var k := floori(float(y) / slab_px) * slabs + floori(float(x) / slab_px)
		var c := Color(0.56, 0.55, 0.52).lightened(slab_tone[k])
		c = c.lerp(Color(0.40, 0.39, 0.36), stain[i] * 0.45)
		c = c.lerp(Color(0.64, 0.63, 0.60), smoothstep(0.75, 0.95, grain[i]) * 0.4)
		var crack := (1.0 - smoothstep(0.0, 0.025, cracks[i])) * smoothstep(0.55, 0.75, stain[i])
		var green := smoothstep(0.55, 0.8, moss[i]) * maxf(joint, crack * 0.8)
		c = c.lerp(Color(0.16, 0.15, 0.14), maxf(joint * 0.8, crack))
		c = c.lerp(Color(0.25, 0.32, 0.12), green * 0.8)
		g.set_pixel(i, c, 0.6 - joint * 0.5 - crack * 0.3 + grain[i] * 0.05, lerpf(0.8, 0.95, maxf(joint, green)))


## Lienzo de trabajo: color, altura y rugosidad por píxel, con repetición en los bordes.
class _Canvas:
	extends RefCounted
	var size: int
	var count: int
	var rng := RandomNumberGenerator.new()
	var red := PackedFloat32Array()
	var green := PackedFloat32Array()
	var blue := PackedFloat32Array()
	var height := PackedFloat32Array()
	var rough := PackedFloat32Array()

	func _init(side: int, seed_value: int) -> void:
		size = side
		count = side * side
		rng.seed = seed_value
		red.resize(count)
		green.resize(count)
		blue.resize(count)
		height.resize(count)
		rough.resize(count)

	func set_pixel(i: int, c: Color, h: float, r: float) -> void:
		red[i] = c.r
		green[i] = c.g
		blue[i] = c.b
		height[i] = h
		rough[i] = r

	## Ruido sin costuras de 0 a 1, `cycles` repeticiones por lado.
	func noise(cycles: float, octaves: int, type: FastNoiseLite.NoiseType) -> PackedFloat32Array:
		var n := FastNoiseLite.new()
		n.seed = rng.randi()
		n.noise_type = type
		n.frequency = cycles / size
		n.fractal_octaves = octaves
		n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
		return noise_from(n)

	func noise_from(n: FastNoiseLite) -> PackedFloat32Array:
		var image := n.get_seamless_image(size, size, false, false, 0.1, true)
		image.convert(Image.FORMAT_L8)
		var data := image.get_data()
		var result := PackedFloat32Array()
		result.resize(count)
		for i in count:
			result[i] = data[i] / 255.0
		return result

	func sample(values: PackedFloat32Array, x: float, y: float) -> float:
		return values[posmod(int(y), size) * size + posmod(int(x), size)]

	func _blend(x: int, y: int, c: Color, h: float, r: float, alpha: float) -> void:
		var i := posmod(y, size) * size + posmod(x, size)
		red[i] = lerpf(red[i], c.r, alpha)
		green[i] = lerpf(green[i], c.g, alpha)
		blue[i] = lerpf(blue[i], c.b, alpha)
		height[i] = maxf(height[i], h * alpha + height[i] * (1.0 - alpha))
		rough[i] = lerpf(rough[i], r, alpha)

	## Trazo recto (brizna, nervio, ramita) desde (x, y) en el ángulo `angle`.
	func stroke(x: float, y: float, angle: float, length: float, width: float, c: Color, h: float, r: float) -> void:
		var dx := cos(angle)
		var dy := sin(angle)
		var steps := int(ceil(length))
		for s in steps:
			var t := float(s) / maxf(length, 1.0)
			var px := x + dx * s
			var py := y + dy * s
			# Más clara hacia la punta.
			var tip := c.lightened(t * 0.15)
			_blend(int(floor(px)), int(floor(py)), tip, h * (0.6 + 0.4 * t), r, 1.0)
			if width > 1.0:
				_blend(int(floor(px - dy)), int(floor(py + dx)), tip.darkened(0.1), h * 0.8, r, 0.7)

	## Elipse rellena (piedra, terrón, hoja) con relieve en cúpula.
	func ellipse(cx: float, cy: float, a: float, b: float, angle: float, c: Color, h: float, r: float) -> void:
		var reach := int(ceil(maxf(a, b))) + 1
		var ca := cos(angle)
		var sa := sin(angle)
		for oy in range(-reach, reach + 1):
			for ox in range(-reach, reach + 1):
				var px: float = floor(cx) + ox + 0.5 - cx
				var py: float = floor(cy) + oy + 0.5 - cy
				var u := (px * ca + py * sa) / a
				var v := (-px * sa + py * ca) / b
				var d := u * u + v * v
				if d >= 1.0:
					continue
				var dome := sqrt(1.0 - d)
				# Luz de arriba a la izquierda dentro de la forma: más relieve visible sin normal.
				var shade := c.lightened(clampf(-(u + v) * 0.08, -0.1, 0.1))
				_blend(int(floor(cx)) + ox, int(floor(cy)) + oy, shade, h * (0.5 + 0.5 * dome), r, clampf((1.0 - d) * 4.0, 0.0, 1.0))

	func albedo_image() -> Image:
		var data := PackedByteArray()
		data.resize(count * 3)
		for i in count:
			data[i * 3] = clampi(roundi(red[i] * 255.0), 0, 255)
			data[i * 3 + 1] = clampi(roundi(green[i] * 255.0), 0, 255)
			data[i * 3 + 2] = clampi(roundi(blue[i] * 255.0), 0, 255)
		return Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data)

	## Normal OpenGL (verde hacia arriba de la imagen) desde la altura, con repetición.
	func normal_image(strength: float = 2.5) -> Image:
		var data := PackedByteArray()
		data.resize(count * 3)
		for y in size:
			for x in size:
				var l := height[y * size + posmod(x - 1, size)]
				var r := height[y * size + posmod(x + 1, size)]
				var u := height[posmod(y - 1, size) * size + x]
				var d := height[posmod(y + 1, size) * size + x]
				var n := Vector3((l - r) * strength, (d - u) * strength, 1.0).normalized()
				var i := y * size + x
				data[i * 3] = clampi(roundi((n.x * 0.5 + 0.5) * 255.0), 0, 255)
				data[i * 3 + 1] = clampi(roundi((n.y * 0.5 + 0.5) * 255.0), 0, 255)
				data[i * 3 + 2] = clampi(roundi((n.z * 0.5 + 0.5) * 255.0), 0, 255)
		return Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data)

	func rough_image() -> Image:
		var data := PackedByteArray()
		data.resize(count)
		for i in count:
			data[i] = clampi(roundi(rough[i] * 255.0), 0, 255)
		return Image.create_from_data(size, size, false, Image.FORMAT_L8, data)
