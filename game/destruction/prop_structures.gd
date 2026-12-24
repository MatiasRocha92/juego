class_name PropStructures
extends RefCounted

## JUG-171 (D368): modelos de los objetos del mapa que no son edificios ni árboles, con variantes. Solo
## datos: cada modelo es una lista de piezas en el marco del objeto (origen en el centro de su base, x a lo
## largo, z de fondo, y hacia arriba), cada una con su caja, color y, si es estructural, su material:
## - con grafo (`structural`): muro bajo, muro de hormigón, bloque de hormigón, valla de ladrillo y sacos
##   terreros. En la partida se rompen como las casas (StructureService.add_prop: grafo con celdas,
##   agujeros, derrumbe y escombros); mientras están enteros los representa su cuerpo de siempre (una
##   caja de colisión, con cobertura y salto: DestructibleStructure.setup_hosted).
## - sueltos (sin grafo): caja de madera y pozo. Sus piezas son mallas de caja: FieldProps los hace
##   pedazos (SplinterField) cuando una explosión los alcanza.
## Las piezas `decor` son solo dibujo (juntas, remates finos): se van con el cuerpo al primer daño.
## La variante sale de `params.variant` o, si no está, del id del objeto (fija para cada objeto).

const BRICK: StructureMaterial = preload("res://content/definitions/structure/brick.tres")
const CONCRETE: StructureMaterial = preload("res://content/definitions/structure/concrete_wall.tres")
const SANDBAG: StructureMaterial = preload("res://content/definitions/structure/sandbag.tres")

const BRICK_RED: Color = Color(0.58, 0.32, 0.25)
const BRICK_WHITE: Color = Color(0.84, 0.82, 0.76)
const STONE: Color = Color(0.62, 0.58, 0.5)
const CONCRETE_GRAY: Color = Color(0.6, 0.6, 0.58)
const CONCRETE_DARK: Color = Color(0.5, 0.5, 0.49)
const SAND: Array[Color] = [Color(0.68, 0.6, 0.44), Color(0.62, 0.55, 0.4), Color(0.72, 0.65, 0.5)]
const OLIVE: Array[Color] = [Color(0.38, 0.4, 0.27), Color(0.34, 0.36, 0.24), Color(0.42, 0.43, 0.3)]
const WOOD: Color = Color(0.52, 0.4, 0.26)
const WOOD_DARK: Color = Color(0.36, 0.27, 0.18)
const AMMO_GREEN: Color = Color(0.3, 0.36, 0.24)
const ROOF_TIN: Color = Color(0.45, 0.47, 0.48)
## Largo de un saco y alto de una hilada (m).
const BAG_LENGTH: float = 0.6
const BAG_HEIGHT: float = 0.2
const PANEL_MAX: float = 1.6

## Variantes de cada modelo (cantidad).
const VARIANTS: Dictionary = {
	"low_wall": 3, "concrete_wall": 3, "concrete_block": 3, "fence_brick": 3, "sandbags": 3, "sandbags_short": 3,
	"crate": 3, "well": 3, "dragon_tooth": 3, "sandbags_low": 3, "sandbags_low_short": 3,
}
## Nombres de las variantes (para el creador).
const VARIANT_NAMES: Dictionary = {
	"low_wall": ["ladrillo con remate", "ladrillo con pilares", "piedra"],
	"concrete_wall": ["paneles con postes", "muro con zócalo", "bloques apilados"],
	"concrete_block": ["bloque", "dos bloques", "bloque con base"],
	"fence_brick": ["ladrillo rojo", "ladrillo blanco", "con celosía"],
	"sandbags": ["recta", "escalonada", "sacos verdes"],
	"sandbags_short": ["recta", "escalonada", "sacos verdes"],
	"crate": ["caja de tablas", "cajas de munición", "palé con sacos"],
	"well": ["anillo de hormigón con techo", "pozo de tablas", "pozo de ladrillo con tapa"],
	"dragon_tooth": ["pirámide escalonada", "pirámide alta", "con zócalo"],
	"sandbags_low": ["recta", "escalonada", "sacos verdes"],
	"sandbags_low_short": ["recta", "escalonada", "sacos verdes"],
}


## ¿El modelo de `definition_id` va con grafo (se rompe como las casas)?
static func is_structural(definition_id: String) -> bool:
	return definition_id in ["low_wall", "concrete_wall", "concrete_block", "fence_brick", "sandbags", "sandbags_short", "dragon_tooth",
		"sandbags_low", "sandbags_low_short"]


static func has_model(definition_id: String) -> bool:
	return VARIANTS.has(definition_id)


## Variante del objeto `item` (0 si el modelo no tiene).
static func variant_of(item: MapData.MapObject) -> int:
	var count := int(VARIANTS.get(item.definition_id, 1))
	if item.params.has("variant"):
		return clampi(int(item.params["variant"]), 0, count - 1)
	return absi(hash(item.object_id)) % count


## Piezas del modelo de `definition_id` con tamaño `size` y variante `variant`. Cada pieza:
## {name, box (AABB local), color, structural (bool), material (StructureMaterial, solo estructurales),
## yaw y tilt (grados, opcionales: giro sobre su centro en y y luego en x; solo las no estructurales)}.
static func parts(definition_id: String, size: Vector3, variant: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match definition_id:
		"low_wall":
			_low_wall(out, size, variant)
		"concrete_wall":
			_concrete_wall(out, size, variant)
		"concrete_block":
			_concrete_block(out, size, variant)
		"fence_brick":
			_fence_brick(out, size, variant)
		"sandbags", "sandbags_short", "sandbags_low", "sandbags_low_short":
			_sandbags(out, size, variant)
		"crate":
			_crate(out, size, variant)
		"well":
			_well(out, size, variant)
		"dragon_tooth":
			_dragon_tooth(out, size, variant)
	return out


## Grafo estructural de las piezas estructurales (unido y calibrado) y el color de cada elemento.
static func graph_of(model: Array[Dictionary]) -> Dictionary:
	var graph := StructureGraph.new()
	var colors := PackedColorArray()
	var patterns := PackedStringArray()
	for part in model:
		if not bool(part["structural"]):
			continue
		var box: AABB = part["box"]
		graph.add_element(str(part["name"]), StructureGraph.Kind.WALL, 0, box, part["material"])
		colors.append(part["color"])
		patterns.append(str(part.get("pattern", "")))
	graph.connect_touching()
	graph.calibrate()
	return {"graph": graph, "colors": colors, "patterns": patterns}


# --- Modelos -----------------------------------------------------------------------------------------

## JUG-174 (D382): diente de dragón: pirámide de hormigón en hiladas que se estrechan (las piezas del grafo),
## alta y fina, o sobre un zócalo.
static func _dragon_tooth(out: Array[Dictionary], size: Vector3, variant: int) -> void:
	var tiers: Array = [[1.0, 0.36], [0.72, 0.34], [0.44, 0.3]]
	var base := 0.0
	match variant:
		1:
			tiers = [[0.9, 0.26], [0.7, 0.26], [0.5, 0.26], [0.3, 0.22]]
		2:
			_solid(out, "Plinth", _box(-size.x * 0.5, 0, -size.z * 0.5, size.x * 0.5, 0.18, size.z * 0.5), CONCRETE, CONCRETE_DARK)
			base = 0.18
			tiers = [[0.8, 0.32], [0.56, 0.3], [0.32, 0.2]]
	var total := 0.0
	for tier: Array in tiers:
		total += float(tier[1])
	var scale_y := (size.y - base) / total
	var y := base
	for k in tiers.size():
		var w := float(tiers[k][0]) * minf(size.x, size.z) * 0.5
		var h := float(tiers[k][1]) * scale_y
		_solid(out, "Tier%d" % k, _box(-w, y, -w, w, y + h, w), CONCRETE, CONCRETE_GRAY if k % 2 == 0 else CONCRETE_GRAY.darkened(0.06))
		y += h

static func _box(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> AABB:
	return AABB(Vector3(x0, y0, z0), Vector3(x1 - x0, y1 - y0, z1 - z0))


## JUG-173 (D376): el patrón de la superficie (SurfacePatterns) sale del material si no se da.
static func _solid(out: Array[Dictionary], part_name: String, box: AABB, material: StructureMaterial, color: Color,
		pattern: String = "") -> void:
	if pattern.is_empty():
		if material == SANDBAG:
			pattern = "sack"
		elif material == CONCRETE:
			pattern = "concrete"
		else:
			pattern = "brick"
	out.append({"name": part_name, "box": box, "color": color, "structural": true, "material": material, "pattern": pattern})


static func _decor(out: Array[Dictionary], part_name: String, box: AABB, color: Color, yaw: float = 0.0) -> void:
	out.append({"name": part_name, "box": box, "color": color, "structural": false, "yaw": yaw})


## Paños a lo largo de x entre `x0` y `x1` (como mucho PANEL_MAX cada uno).
static func _panels(out: Array[Dictionary], prefix: String, x0: float, x1: float, y0: float, y1: float, depth: float,
		material: StructureMaterial, color: Color, jitter: Array = [], pattern: String = "") -> void:
	var count := maxi(1, ceili((x1 - x0) / PANEL_MAX - 0.001))
	var step := (x1 - x0) / count
	for k in count:
		var top := y1 - (float(jitter[k % jitter.size()]) if not jitter.is_empty() else 0.0)
		var tint: Color = color.darkened(0.04 * (k % 2)) if jitter.is_empty() else color.darkened(randf_from(k) * 0.12)
		_solid(out, "%s%d" % [prefix, k], _box(x0 + k * step, y0, -depth * 0.5, x0 + (k + 1) * step, top, depth * 0.5), material, tint, pattern)


static func randf_from(k: int) -> float:
	return float(absi(hash(k * 7919 + 13)) % 1000) / 1000.0


static func _low_wall(out: Array[Dictionary], size: Vector3, variant: int) -> void:
	var hx := size.x * 0.5
	var h := size.y
	var d := size.z
	match variant:
		0:
			_panels(out, "Panel", -hx, hx, 0.0, h - 0.12, d * 0.8, BRICK, BRICK_RED)
			_solid(out, "Coping", _box(-hx, h - 0.12, -d * 0.5, hx, h, d * 0.5), CONCRETE, CONCRETE_GRAY)
		1:
			var piers := maxi(2, roundi(size.x / 2.0) + 1)
			var pier := minf(0.5, size.x / (piers * 2.0))
			for k in piers:
				var x := -hx + pier * 0.5 + (size.x - pier) * k / float(piers - 1)
				_solid(out, "Pier%d" % k, _box(x - pier * 0.5, 0.0, -d * 0.5, x + pier * 0.5, h, d * 0.5), BRICK, BRICK_RED.darkened(0.08))
				_decor(out, "PierCap", _box(x - pier * 0.56, h, -d * 0.56, x + pier * 0.56, h + 0.06, d * 0.56), CONCRETE_GRAY)
				if k > 0:
					var prev := -hx + pier * 0.5 + (size.x - pier) * (k - 1) / float(piers - 1)
					_panels(out, "Panel%d_" % k, prev + pier * 0.5, x - pier * 0.5, 0.0, h - 0.15, d * 0.6, BRICK, BRICK_RED)
		_:
			_panels(out, "Stone", -hx, hx, 0.0, h, d, BRICK, STONE, [0.0, 0.12, 0.05, 0.18], "stone")


static func _concrete_wall(out: Array[Dictionary], size: Vector3, variant: int) -> void:
	var hx := size.x * 0.5
	var h := size.y
	var d := size.z
	match variant:
		0:
			# Paneles prefabricados entre postes (cerca de paneles): postes del fondo entero, paneles finos.
			var bays := maxi(1, roundi(size.x / 3.0))
			var post := 0.3
			for k in bays + 1:
				var x := -hx + post * 0.5 + (size.x - post) * k / float(bays)
				_solid(out, "Post%d" % k, _box(x - post * 0.5, 0.0, -d * 0.5, x + post * 0.5, h, d * 0.5), CONCRETE, CONCRETE_DARK)
				if k > 0:
					var prev := -hx + post * 0.5 + (size.x - post) * (k - 1) / float(bays)
					_panels(out, "Bay%d_" % k, prev + post * 0.5, x - post * 0.5, 0.0, h - 0.1, d * 0.45, CONCRETE, CONCRETE_GRAY)
					# Relieve del panel: rombos en relieve dibujados como bandas.
					for row in 3:
						var y := 0.5 + row * (h - 0.8) / 2.0
						for side: float in [-1.0, 1.0]:
							_decor(out, "Relief", _box(prev + post, y - 0.05, side * d * 0.225 - 0.015, x - post, y + 0.05, side * d * 0.225 + 0.015),
								CONCRETE_GRAY.lightened(0.06))
		1:
			_solid(out, "Base", _box(-hx, 0.0, -d * 0.5, hx, 0.4, d * 0.5), CONCRETE, CONCRETE_DARK)
			_panels(out, "Wall", -hx, hx, 0.4, h - 0.1, d * 0.7, CONCRETE, CONCRETE_GRAY)
			_solid(out, "Cap", _box(-hx, h - 0.1, -d * 0.5, hx, h, d * 0.5), CONCRETE, CONCRETE_DARK)
		_:
			# Bloques de cimentación (FBS) apilados en hiladas trabadas.
			var rows := maxi(1, roundi(h / 0.6))
			var row_h := h / rows
			for row in rows:
				var offset := 0.6 if row % 2 == 1 else 0.0
				var x := -hx
				var k := 0
				while x < hx - 0.05:
					var length := 1.2 if (k == 0 and offset > 0.0) else 2.4
					var x1 := minf(x + length, hx)
					_solid(out, "Block%d_%d" % [row, k], _box(x, row * row_h, -d * 0.5, x1, (row + 1) * row_h, d * 0.5), CONCRETE,
						CONCRETE_GRAY.darkened(0.06 * ((row + k) % 2)))
					x = x1
					k += 1


static func _concrete_block(out: Array[Dictionary], size: Vector3, variant: int) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var h := size.y
	match variant:
		0:
			_solid(out, "Block", _box(-hx, 0.0, -hz, hx, h, hz), CONCRETE, CONCRETE_GRAY)
		1:
			_solid(out, "Lower", _box(-hx, 0.0, -hz, hx, h * 0.5, hz), CONCRETE, CONCRETE_GRAY)
			_solid(out, "Upper", _box(-hx * 0.92, h * 0.5, -hz * 0.92, hx * 0.92, h, hz * 0.92), CONCRETE, CONCRETE_DARK)
		_:
			_solid(out, "Base", _box(-hx, 0.0, -hz, hx, 0.3, hz), CONCRETE, CONCRETE_DARK)
			_solid(out, "Block", _box(-hx * 0.8, 0.3, -hz * 0.8, hx * 0.8, h, hz * 0.8), CONCRETE, CONCRETE_GRAY)


static func _fence_brick(out: Array[Dictionary], size: Vector3, variant: int) -> void:
	var hx := size.x * 0.5
	var h := size.y
	var d := size.z
	var pier := 0.38
	var color := BRICK_WHITE if variant == 1 else BRICK_RED
	for side: int in [-1, 1]:
		var x := side * (hx - pier * 0.5)
		_solid(out, "Pier%d" % (side + 1), _box(x - pier * 0.5, 0.0, -d * 0.5, x + pier * 0.5, h, d * 0.5), BRICK, color.darkened(0.1))
		_decor(out, "PierCap", _box(x - pier * 0.58, h, -d * 0.7, x + pier * 0.58, h + 0.07, d * 0.7), CONCRETE_GRAY)
	var x0 := -hx + pier
	var x1 := hx - pier
	if variant == 2:
		var solid_top := h * 0.6
		_panels(out, "Panel", x0, x1, 0.0, solid_top, d * 0.8, BRICK, color)
		# Celosía: pilarcitos con huecos entre ellos y una hilada encima.
		var count := maxi(2, floori((x1 - x0) / 0.3))
		var step := (x1 - x0) / count
		for k in count:
			var cx := x0 + (k + 0.5) * step
			_solid(out, "Lattice%d" % k, _box(cx - 0.06, solid_top, -d * 0.4, cx + 0.06, h - 0.12, d * 0.4), BRICK, color)
		_solid(out, "Top", _box(x0, h - 0.12, -d * 0.4, x1, h - 0.05, d * 0.4), BRICK, color.darkened(0.06))
	else:
		_panels(out, "Panel", x0, x1, 0.0, h - 0.1, d * 0.8, BRICK, color)
		_decor(out, "Coping", _box(x0, h - 0.1, -d * 0.5, x1, h - 0.04, d * 0.5), CONCRETE_GRAY)


static func _sandbags(out: Array[Dictionary], size: Vector3, variant: int) -> void:
	var hx := size.x * 0.5
	var rows := maxi(1, roundi(size.y / BAG_HEIGHT))
	var row_h := size.y / rows
	var palette: Array[Color] = OLIVE if variant == 2 else SAND
	for row in rows:
		var depth := size.z if variant != 1 else maxf(size.z * 0.45, size.z - row * size.z * 0.1)
		var x := -hx
		var k := 0
		var offset := BAG_LENGTH * 0.5 if row % 2 == 1 else 0.0
		while x < hx - 0.05:
			var length := offset if (k == 0 and offset > 0.0) else BAG_LENGTH
			var x1 := minf(x + length, hx)
			var color: Color = palette[(row * 3 + k) % palette.size()]
			_solid(out, "Bag%d_%d" % [row, k], _box(x, row * row_h, -depth * 0.5, x1, (row + 1) * row_h, depth * 0.5), SANDBAG, color)
			# Atadura del saco y costura (solo dibujo).
			if x1 - x > BAG_LENGTH * 0.7:
				_decor(out, "Tie", _box(x1 - 0.06, row * row_h + 0.02, -depth * 0.5 - 0.005, x1 - 0.03, (row + 1) * row_h - 0.02, depth * 0.5 + 0.005),
					color.darkened(0.3))
			x = x1
			k += 1


static func _crate(out: Array[Dictionary], size: Vector3, variant: int) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var h := size.y
	match variant:
		0:
			# Caja de tablas: tres tablas por cara, esquineros y tapa.
			var boards := 3
			var board_h := (h - 0.06) / boards
			for k in boards:
				var y0 := k * board_h + 0.005
				var y1 := (k + 1) * board_h - 0.005
				var tint := WOOD.darkened(0.05 * (k % 2))
				_decor(out, "BoardS%d" % k, _box(-hx, y0, -hz, hx, y1, -hz + 0.03), tint)
				_decor(out, "BoardN%d" % k, _box(-hx, y0, hz - 0.03, hx, y1, hz), tint)
				_decor(out, "BoardW%d" % k, _box(-hx, y0, -hz + 0.03, -hx + 0.03, y1, hz - 0.03), tint)
				_decor(out, "BoardE%d" % k, _box(hx - 0.03, y0, -hz + 0.03, hx, y1, hz - 0.03), tint)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					_decor(out, "Corner", _box(sx * hx - 0.05, 0.0, sz * hz - 0.05, sx * hx + 0.05, h - 0.06, sz * hz + 0.05), WOOD_DARK)
			_decor(out, "Lid", _box(-hx, h - 0.06, -hz, hx, h, hz), WOOD.darkened(0.1))
		1:
			# Cajas de munición verdes apiladas (dos abajo, una arriba girada).
			var box_h := h * 0.5
			_decor(out, "Ammo0", _box(-hx, 0.0, -hz, 0.0 - 0.02, box_h, hz), AMMO_GREEN)
			_decor(out, "Ammo1", _box(0.02, 0.0, -hz, hx, box_h, hz), AMMO_GREEN.darkened(0.08))
			_decor(out, "Ammo2", _box(-hx * 0.6, box_h, -hz * 0.9, hx * 0.6, h, hz * 0.9), AMMO_GREEN.lightened(0.05), 12.0)
			for x: float in [-hx * 0.5, hx * 0.5]:
				_decor(out, "Handle", _box(x - 0.1, box_h * 0.6, -hz - 0.02, x + 0.1, box_h * 0.7, -hz), WOOD_DARK)
		_:
			# Palé con sacos de grano.
			_decor(out, "Pallet", _box(-hx, 0.0, -hz, hx, 0.14, hz), WOOD)
			var sack := Color(0.78, 0.74, 0.62)
			for k in 2:
				var x0 := -hx + 0.04 + k * (size.x - 0.08) * 0.5
				_decor(out, "Sack%d" % k, _box(x0, 0.14, -hz + 0.05, x0 + (size.x - 0.12) * 0.5, 0.14 + (h - 0.14) * 0.5, hz - 0.05), sack.darkened(0.05 * k))
			_decor(out, "SackTop", _box(-hx * 0.7, 0.14 + (h - 0.14) * 0.5, -hz * 0.8, hx * 0.7, h, hz * 0.8), sack.darkened(0.08), -8.0)


static func _well(out: Array[Dictionary], size: Vector3, variant: int) -> void:
	var hx := size.x * 0.5
	var h := size.y
	match variant:
		0:
			# Anillo de hormigón (octógono de 8 tramos) con techito sobre dos postes y el torno.
			for k in 8:
				var angle := k * 45.0
				var radius := hx - 0.06
				var side := 2.0 * radius * tan(deg_to_rad(22.5))
				var center := Vector3(sin(deg_to_rad(angle)) * radius, h * 0.5, cos(deg_to_rad(angle)) * radius)
				_decor(out, "Ring%d" % k, AABB(center - Vector3(side * 0.5 + 0.01, h * 0.5, 0.06), Vector3(side + 0.02, h, 0.12)), CONCRETE_GRAY, angle)
			_posts_and_roof(out, hx, h, WOOD_DARK, ROOF_TIN)
		1:
			# Casilla de tablas con tapa y techito a dos aguas.
			for side: float in [-1.0, 1.0]:
				_decor(out, "WallX", _box(-hx, 0.0, side * hx - 0.04, hx, h, side * hx + 0.04), WOOD)
				_decor(out, "WallZ", _box(side * hx - 0.04, 0.0, -hx + 0.04, side * hx + 0.04, h, hx - 0.04), WOOD.darkened(0.06))
			_decor(out, "Lid", _box(-hx + 0.04, h - 0.04, -hx + 0.04, 0.0, h, hx - 0.04), WOOD_DARK)
			_posts_and_roof(out, hx, h, WOOD_DARK, WOOD.darkened(0.2))
		_:
			# Brocal de ladrillo con tapa de chapa.
			for side: float in [-1.0, 1.0]:
				_decor(out, "WallX", _box(-hx, 0.0, side * hx - 0.12, hx, h, side * hx + 0.12), BRICK_RED)
				_decor(out, "WallZ", _box(side * hx - 0.12, 0.0, -hx + 0.12, side * hx + 0.12, h, hx - 0.12), BRICK_RED.darkened(0.06))
			_decor(out, "Lid", _box(-hx - 0.03, h, -hx - 0.03, hx + 0.03, h + 0.04, hx + 0.03), ROOF_TIN)


static func _posts_and_roof(out: Array[Dictionary], hx: float, h: float, post_color: Color, roof_color: Color) -> void:
	var top := h + 1.25
	for side: float in [-1.0, 1.0]:
		_decor(out, "Post", _box(side * (hx + 0.05) - 0.05, 0.0, -0.05, side * (hx + 0.05) + 0.05, top, 0.05), post_color)
	_decor(out, "Winch", _box(-hx, h + 0.55, -0.07, hx, h + 0.69, 0.07), post_color.lightened(0.1))
	# Dos faldones de 25°, apoyados en la cumbrera.
	for side: float in [-1.0, 1.0]:
		var half := 0.36
		var center := Vector3(0.0, top + 0.2 - half * sin(deg_to_rad(25.0)), side * half * cos(deg_to_rad(25.0)))
		out.append({"name": "Roof", "box": AABB(center - Vector3(hx + 0.2, 0.02, half), Vector3(2.0 * hx + 0.4, 0.04, 2.0 * half)),
			"color": roof_color, "structural": false, "yaw": 0.0, "tilt": side * 25.0})
