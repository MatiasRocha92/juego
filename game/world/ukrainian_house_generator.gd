class_name UkrainianHouseGenerator
extends HouseGenerator

## JUG-100 (D288): casa rural ucraniana por semilla (doc 19). Solo datos (HouseLayout, como
## HouseGenerator): la construye HouseBuilder. Rasgos tomados de la investigación del doc 19:
## - una planta, planta alargada (largo/fondo de 1,3 a 2), techo de cuatro aguas (a veces dos) con
##   alero, de pizarra ondulada gris o chapa pintada, y chimenea;
## - zócalo: el suelo queda de 0,35 a 0,6 m sobre el terreno, con escalones (ganok) en cada puerta;
## - veranda acristalada en un extremo, con tejado de una agua y paredes ligeras (se atraviesan): se
##   entra a la casa por ella; a veces con una despensa (komora) detrás;
## - el cuerpo de ladrillo o encalado se parte en 2 o 3 crujías: cocina junto a la veranda (a veces
##   con baño detrás), sala y dormitorios; las habitaciones se pasan unas a otras (en hilera), sin
##   pasillo; a veces una puerta trasera al patio;
## - 2 a 4 ventanas a la calle (fachada sur del marco local), menos atrás y en los hastiales,
##   con molduras (lyshtvy) y a veces contraventanas;
## - colores por región: encalada con azul, enlucida azul o amarilla, ladrillo rojo (Járkiv, Sumy)
##   o blanco silicocalcáreo (Donbás), madera pintada (Chernígov).
## Marco local como HouseGenerator: eje largo en x, fachada de la calle hacia −z.
## JUG-101: también de dos plantas (casas de pueblo de los años 70 en adelante): más fondo, un
## recibidor con la escalera (sube junto a la veranda hacia la calle), cocina y sala abajo,
## dormitorios arriba; la veranda sigue siendo de una planta.

const MAIN_LENGTH_RANGE: Vector2 = Vector2(8.0, 12.0)
const DEPTH_RANGE: Vector2 = Vector2(5.5, 7.0)
const VERANDA_RANGE: Vector2 = Vector2(2.6, 3.2)
const VERANDA_WALL_HEIGHT: float = 2.25
const VERANDA_MIN_DEPTH: float = 2.8
const KOMORA_MIN_DEPTH: float = 2.0
const BAND_MIN: float = 2.8
const SPLIT_MIN: float = 2.6
const FLOOR_RAISE_RANGE: Vector2 = Vector2(0.35, 0.6)
const PITCH_RANGE: Vector2 = Vector2(24.0, 34.0)
const ROOF_OVERHANG: float = 0.5
## Horno de mampostería (pich) en la cocina: ancho, alto, fondo.
const STOVE_SIZE: Vector3 = Vector3(1.4, 1.8, 1.4)
## Dos plantas: fondo y largo del cuerpo, y ancho del recibidor con la escalera (de línea a línea
## de pared): escalera de 1,05 m, barandilla y 1,7 m o más de paso a su lado.
const TWO_DEPTH_RANGE: Vector2 = Vector2(9.0, 10.5)
const TWO_LENGTH_RANGE: Vector2 = Vector2(8.5, 11.5)
const HALL_BAND_RANGE: Vector2 = Vector2(3.2, 3.6)
## Holgura de la puerta de la veranda al recibidor hasta la escalera (m).
const STAIR_DOOR_GAP: float = 0.25

const SLATE: Color = Color(0.58, 0.6, 0.57)
const SLATE_DARK: Color = Color(0.44, 0.46, 0.45)
const METAL_GREEN: Color = Color(0.24, 0.42, 0.3)
const METAL_RED: Color = Color(0.5, 0.22, 0.17)
const METAL_BLUE: Color = Color(0.25, 0.36, 0.52)
## Paletas (doc 19): pared, veranda, molduras, zócalo y tejados posibles.
const PALETTES: Array[Dictionary] = [
	{"name": "encalada", "surface": "limewash", "wall": Color(0.93, 0.92, 0.87), "annex": Color(0.9, 0.9, 0.86), "trim": Color(0.25, 0.42, 0.68),
		"plinth": Color(0.3, 0.38, 0.55), "roofs": [SLATE, SLATE_DARK, METAL_GREEN]},
	{"name": "enlucida azul", "surface": "plaster", "wall": Color(0.62, 0.74, 0.84), "annex": Color(0.92, 0.92, 0.9), "trim": Color(0.95, 0.95, 0.93),
		"plinth": Color(0.42, 0.42, 0.42), "roofs": [SLATE, SLATE_DARK]},
	{"name": "enlucida amarilla", "surface": "plaster", "wall": Color(0.88, 0.78, 0.5), "annex": Color(0.95, 0.94, 0.9), "trim": Color(0.3, 0.52, 0.34),
		"plinth": Color(0.4, 0.36, 0.33), "roofs": [SLATE, METAL_GREEN]},
	{"name": "ladrillo rojo", "surface": "brick", "wall": Color(0.6, 0.3, 0.22), "annex": Color(0.9, 0.9, 0.86), "trim": Color(0.93, 0.93, 0.9),
		"plinth": Color(0.35, 0.3, 0.28), "roofs": [SLATE, METAL_GREEN, METAL_RED]},
	{"name": "ladrillo silicocalcáreo", "surface": "brick", "wall": Color(0.85, 0.84, 0.8), "annex": Color(0.55, 0.68, 0.6), "trim": Color(0.3, 0.5, 0.42),
		"plinth": Color(0.45, 0.45, 0.44), "roofs": [SLATE, SLATE_DARK, METAL_RED]},
	{"name": "madera pintada", "surface": "boards", "wall": Color(0.33, 0.45, 0.3), "annex": Color(0.9, 0.88, 0.82), "trim": Color(0.94, 0.93, 0.9),
		"plinth": Color(0.38, 0.33, 0.3), "roofs": [SLATE, METAL_RED, METAL_BLUE]},
]


var _floors: int = 1
var _kind: String = "veranda"

## JUG-172 (D369): tipos de casa de una planta y su nombre (para el creador). "auto": el de la semilla.
const HOUSE_TYPES: Array[String] = ["veranda", "khata", "square", "front_veranda", "l_shape"]
## JUG-173: tipos de dos plantas ("square" con dos plantas da "two_square"; los demás, "two_storey").
const TWO_STOREY_TYPES: Array[String] = ["two_storey", "two_square"]
const AUTO_TYPE: String = "auto"


## La casa de `house_seed` con `floors` plantas (1 o 2; siempre la misma para la misma semilla) y del
## tipo `house_kind` (HOUSE_TYPES o AUTO_TYPE; las de dos plantas son siempre del tipo de siempre).
static func create(house_seed: int, floors: int = 1, house_kind: String = "veranda") -> HouseLayout:
	var generator := UkrainianHouseGenerator.new()
	generator._floors = clampi(floors, 1, 2)
	generator._kind = resolve_type(house_kind, house_seed, generator._floors)
	var layout := generator._generate(house_seed)
	# JUG-306: la veranda es de tablas (o de lo mismo que la casa si lleva su color) y el tejado, según su color.
	layout.annex_surface = layout.wall_surface if layout.annex_color == layout.wall_color else "boards"
	layout.roof_surface = "thatch" if layout.roof_pattern == "thatch" else roof_surface_of(layout.roof_color)
	return layout


## JUG-306: superficie de un tejado de ese color: pizarra ondulada o chapa.
static func roof_surface_of(color: Color) -> String:
	return "metal" if color in [METAL_GREEN, METAL_RED, METAL_BLUE] else "slate"


## Tipo efectivo: con dos plantas, "two_square" (cuadrada) o "two_storey"; el de la semilla con AUTO_TYPE;
## "veranda" si no se conoce.
static func resolve_type(house_kind: String, house_seed: int, floors: int) -> String:
	if floors >= 2:
		if TWO_STOREY_TYPES.has(house_kind):
			return house_kind
		if house_kind == "square":
			return "two_square"
		return house_type(house_seed, floors) if house_kind == AUTO_TYPE else "two_storey"
	if house_kind == AUTO_TYPE:
		return house_type(house_seed, floors)
	return house_kind if HOUSE_TYPES.has(house_kind) else "veranda"


func _try_layout(house_seed: int) -> HouseLayout:
	# JUG-172 (D369): otros tipos de casa de una planta, por la semilla.
	if _kind != "veranda" and _kind != "two_storey":
		return _new_type_layout(house_seed, _kind)
	_layout = HouseLayout.new()
	var layout := _layout
	layout.house_seed = house_seed
	layout.style = "ua"
	layout.floors = _floors
	var two := _floors == 2
	layout.yaw_degrees = 90.0 * _rng.randi_range(0, 3)
	var depth := _range(TWO_DEPTH_RANGE if two else DEPTH_RANGE)
	var main_length := _snap(clampf(_range(TWO_LENGTH_RANGE if two else MAIN_LENGTH_RANGE), depth * (0.9 if two else 1.3),
		depth * (1.3 if two else 2.0)))
	var veranda := _range(VERANDA_RANGE)
	layout.half_x = (main_length + veranda) * 0.5
	layout.half_z = depth * 0.5
	var hx := layout.half_x
	var hz := layout.half_z
	var outer_x := hx + WALL_THICKNESS * 0.5
	var inner_z := hz - WALL_THICKNESS * 0.5
	# Línea de la pared entre la veranda (oeste) y el cuerpo de la casa.
	var xv := -hx + veranda
	layout.hall_x0 = -hx
	layout.hall_x1 = xv
	layout.main_rect = Rect2(xv, -hz, hx - xv, 2 * hz)
	layout.annex_rect = Rect2(-hx, -hz, veranda, 2 * hz)
	layout.annex_wall_height = VERANDA_WALL_HEIGHT
	layout.floor_raise = snappedf(_rng.randf_range(FLOOR_RAISE_RANGE.x, FLOOR_RAISE_RANGE.y), 0.05)
	layout.roof_kind = "hip" if _rng.randf() < 0.7 else "gable"
	layout.roof_pitch_degrees = roundf(_rng.randf_range(PITCH_RANGE.x, PITCH_RANGE.y))
	layout.roof_overhang = ROOF_OVERHANG
	var palette: Dictionary = PALETTES[_rng.randi_range(0, PALETTES.size() - 1)]
	layout.wall_color = palette["wall"]
	layout.wall_surface = palette["surface"]
	layout.annex_color = palette["annex"]
	layout.trim_color = palette["trim"]
	layout.plinth_color = palette["plinth"]
	var roofs: Array = palette["roofs"]
	layout.roof_color = roofs[_rng.randi_range(0, roofs.size() - 1)]
	layout.shutters = _rng.randf() < 0.4
	var height := layout.wall_height(0)
	var low := VERANDA_WALL_HEIGHT
	var walls := {}
	# Despensa (komora) detrás de la veranda, a veces.
	var komora := depth - VERANDA_MIN_DEPTH >= KOMORA_MIN_DEPTH and _rng.randf() < 0.5
	var zk := _snap(-hz + _rng.randf_range(VERANDA_MIN_DEPTH, depth - KOMORA_MIN_DEPTH)) if komora else hz
	walls["VS"] = _wall("VS", 0, true, -hz, -outer_x, xv, low)
	walls["S"] = _wall("S", 0, true, -hz, xv, outer_x, height)
	walls["N"] = _wall("N", 0, true, hz, xv, outer_x, height)
	walls["E"] = _wall("E", 0, false, hx, -inner_z, inner_z, height)
	walls["X0"] = _wall("X0", 0, false, xv, -inner_z, inner_z, height)
	if komora:
		walls["KN"] = _wall("KN", 0, true, hz, -outer_x, xv, low)
		walls["VW"] = _wall("VW", 0, false, -hx, -inner_z, zk, low)
		walls["KW"] = _wall("KW", 0, false, -hx, zk, inner_z, low)
		walls["VK"] = _wall("VK", 0, true, zk, -hx + WALL_THICKNESS * 0.5, xv - WALL_THICKNESS * 0.5, low)
	else:
		walls["VN"] = _wall("VN", 0, true, hz, -outer_x, xv, low)
		walls["VW"] = _wall("VW", 0, false, -hx, -inner_z, inner_z, low)
	layout.masonry_walls = ["S", "N", "E", "X0", "KN", "KW", "VK"] as Array[String]
	var veranda_room := _room("L0_veranda", "veranda", Rect2(-hx, -hz, veranda, zk + hz), low, true)
	var komora_room: RoomSpec = null
	if komora:
		komora_room = _room("L0_komora", "despensa", Rect2(-hx, zk, veranda, hz - zk), low, false)
	if two:
		return _two_storey(walls, veranda_room, komora_room, xv, zk)
	# Crujías del cuerpo de la casa, de la veranda hacia el este.
	var count := 3 if main_length >= 3 * BAND_MIN + 0.5 and _rng.randf() < 0.65 else 2
	var cuts := _band_cuts(xv, hx, count)
	if cuts.is_empty():
		return null
	var bands: Array = []
	for i in count:
		bands.append([] as Array[RoomSpec])
		if i > 0:
			var key := "X%d" % i
			walls[key] = _wall(key, 0, false, cuts[i], -inner_z, inner_z, height)
	var splits := {}
	for i in count:
		var x0: float = cuts[i]
		var x1: float = cuts[i + 1]
		var names: Array = []
		var ids: Array = []
		var split := false
		if i == 0:
			split = depth >= 2 * SPLIT_MIN and _rng.randf() < 0.35
			names = ["cocina", "baño"] if split else ["cocina"]
			ids = ["L0_kitchen", "L0_bath"] if split else ["L0_kitchen"]
		elif i == count - 1:
			split = depth >= 2 * SPLIT_MIN and _rng.randf() < (0.6 if count == 3 else 0.5)
			if count == 3:
				names = ["dormitorio 1", "dormitorio 2"] if split else ["dormitorio"]
				ids = ["L0_bed1", "L0_bed2"] if split else ["L0_bed1"]
			else:
				names = ["sala", "dormitorio"] if split else ["sala"]
				ids = ["L0_sala", "L0_bed1"] if split else ["L0_sala"]
		else:
			names = ["sala"]
			ids = ["L0_sala"]
		var zs := _snap(_rng.randf_range(-hz + SPLIT_MIN, hz - SPLIT_MIN)) if split else hz
		if split:
			var key := "Y%d" % i
			walls[key] = _wall(key, 0, true, zs, x0 + WALL_THICKNESS * 0.5, x1 - WALL_THICKNESS * 0.5, height)
			splits[i] = key
		var band_rooms: Array[RoomSpec] = bands[i]
		band_rooms.append(_room(ids[0], names[0], Rect2(x0, -hz, x1 - x0, zs + hz), height, false))
		if split:
			band_rooms.append(_room(ids[1], names[1], Rect2(x0, zs, x1 - x0, hz - zs), height, false))
	# Puertas interiores: de la veranda a la cocina, y de crujía en crujía hasta llegar a todas.
	var reached := {veranda_room.room_id: true}
	var kitchen: RoomSpec = (bands[0] as Array[RoomSpec])[0]
	if not _connect(walls["X0"], veranda_room, kitchen, false):
		return null
	reached[kitchen.room_id] = true
	if komora_room != null:
		var at := _spot_on(walls["VK"], -hx, xv, DOOR_WIDTH)
		if is_nan(at):
			return null
		_add_door(walls["VK"], at, "L0_veranda_komora", Vector3(at, 0, zk), Vector3(0, 0, 1))
		reached[komora_room.room_id] = true
	if not _reach_all(bands, walls, splits, reached):
		return null
	if not _front_door(walls, xv, zk):
		return null
	# Puerta trasera al patio, a veces: desde la cocina si da al norte, si no desde la veranda.
	if _rng.randf() < 0.5:
		var back_room: RoomSpec = (bands[0] as Array[RoomSpec])[0]
		var back_wall: Wall = walls["N"]
		if back_room.rect.end.y < hz - 0.01:
			back_room = veranda_room if not komora else null
			back_wall = walls.get("VN")
		if back_room != null and back_wall != null:
			var at := _spot_on(back_wall, back_room.rect.position.x, back_room.rect.end.x, DOOR_WIDTH)
			if not is_nan(at):
				_add_door(back_wall, at, "back", Vector3(at, 0, hz), Vector3(0, 0, 1), _rng.randf() < 0.6)
	# Ventanas: a la calle, atrás, en el hastial este y la veranda acristalada.
	for i in count:
		for room: RoomSpec in bands[i]:
			_room_windows(room, walls, i == count - 1)
	_veranda_windows(walls, xv, zk, komora)
	_store_walls(walls)
	# Chimenea sobre la cocina, cerca de la cumbrera.
	layout.chimney = Vector2((cuts[0] + cuts[1]) * 0.5, _snap(_rng.randf_range(-0.5, 0.5)))
	_add_furniture()
	_add_stove(kitchen)
	return layout


## JUG-101: casa de dos plantas, desde la veranda ya hecha: recibidor con la escalera junto a la
## veranda (sube hacia la calle), 1 o 2 crujías al este; abajo cocina (a veces con baño) y sala,
## arriba dormitorios (y a veces un baño). Las habitaciones de cada planta se pasan unas a otras
## desde el recibidor o el rellano.
func _two_storey(walls: Dictionary, veranda_room: RoomSpec, komora_room: RoomSpec, xv: float, zk: float) -> HouseLayout:
	var layout := _layout
	var hx := layout.half_x
	var hz := layout.half_z
	var half_t := WALL_THICKNESS * 0.5
	var outer_x := hx + half_t
	var inner_z := hz - half_t
	var xh := _snap(xv + _rng.randf_range(HALL_BAND_RANGE.x, HALL_BAND_RANGE.y))
	if hx - xh < BAND_MIN:
		return null
	# Escalera contra la pared de la veranda: el pie al norte, sube hacia la calle.
	var stair := StairSpec.new()
	stair.portal_id = "stairs_0"
	stair.level = 0
	stair.side = -1
	stair.x0 = xv + half_t
	stair.x1 = stair.x0 + STAIR_WIDTH
	stair.foot_z = inner_z - STAIR_CLEAR
	stair.top_z = stair.foot_z - STAIR_RUN
	if stair.top_z - STAIR_CLEAR < -inner_z:
		return null
	layout.stairs.append(stair)
	layout.hall_x0 = xv
	layout.hall_x1 = xh
	var count := 2 if hx - xh >= 2 * BAND_MIN + 0.5 and _rng.randf() < 0.75 else 1
	var cuts := _band_cuts(xh, hx, count)
	if cuts.is_empty():
		return null
	cuts.push_front(xv)
	var upper := {}
	var high := layout.wall_height(1)
	upper["S"] = _wall("S", 1, true, -hz, xv - half_t, outer_x, high)
	upper["N"] = _wall("N", 1, true, hz, xv - half_t, outer_x, high)
	upper["E"] = _wall("E", 1, false, hx, -inner_z, inner_z, high)
	upper["W"] = _wall("W", 1, false, xv, -inner_z, inner_z, high)
	layout.masonry_walls.append("W")
	var level_walls: Array[Dictionary] = [walls, upper]
	var kitchen: RoomSpec = null
	var level_bands: Array = []
	for level in 2:
		var lw: Dictionary = level_walls[level]
		var height := layout.wall_height(level)
		var tag := "L%d_" % level
		var hall := _room(tag + "hall", "recibidor" if level == 0 else "rellano", Rect2(xv, -hz, xh - xv, 2 * hz), height, true, level)
		var bands: Array = [[hall] as Array[RoomSpec]]
		var splits := {}
		for i in range(1, count + 1):
			var key := "X%d" % i
			lw[key] = _wall(key, level, false, cuts[i], -inner_z, inner_z, height)
			var x0: float = cuts[i]
			var x1: float = cuts[i + 1]
			var names: Array = []
			var ids: Array = []
			var chance := 0.0
			if level == 0:
				if count == 1:
					names = ["cocina", "sala"]
					chance = 1.0
				elif i == 1:
					names = ["cocina", "baño"]
					chance = 0.35
				else:
					names = ["sala", "dormitorio"]
					chance = 0.4
			else:
				if i == 1:
					names = ["dormitorio 1", "dormitorio 2"]
					chance = 1.0 if count == 1 else 0.6
				else:
					names = ["dormitorio 3", "baño"]
					chance = 0.3
			var split := _rng.randf() < chance
			for room_name: String in names:
				ids.append(tag + {"cocina": "kitchen", "sala": "sala", "baño": "bath", "dormitorio": "bed1", "dormitorio 1": "bed1",
					"dormitorio 2": "bed2", "dormitorio 3": "bed3"}[room_name])
			var zs := _snap(_rng.randf_range(-hz + SPLIT_MIN, hz - SPLIT_MIN)) if split else hz
			if split:
				var split_key := "Y%d" % i
				lw[split_key] = _wall(split_key, level, true, zs, x0 + half_t, x1 - half_t, height)
				splits[i] = split_key
			var band_rooms: Array[RoomSpec] = [_room(ids[0], names[0], Rect2(x0, -hz, x1 - x0, zs + hz), height, false, level)]
			if split:
				band_rooms.append(_room(ids[1], names[1], Rect2(x0, zs, x1 - x0, hz - zs), height, false, level))
			bands.append(band_rooms)
		if level == 0:
			kitchen = (bands[1] as Array[RoomSpec])[0]
		if not _reach_all(bands, lw, splits, {hall.room_id: true}):
			return null
		level_bands.append(bands)
	# De la veranda al recibidor, al sur de la escalera (y dentro de la veranda si hay despensa).
	var hi_face := minf(stair.top_z - STAIR_DOOR_GAP, zk - half_t - HOLE_MARGIN)
	var at := _spot_between(-inner_z + HOLE_MARGIN, hi_face, DOOR_WIDTH, 0.0)
	if is_nan(at):
		return null
	_add_door(walls["X0"], at, "L0_veranda_L0_hall", Vector3(xv, 0, at), Vector3(1, 0, 0))
	if komora_room != null:
		var komora_at := _spot_on(walls["VK"], -hx, xv, DOOR_WIDTH)
		if is_nan(komora_at):
			return null
		_add_door(walls["VK"], komora_at, "L0_veranda_komora", Vector3(komora_at, 0, zk), Vector3(0, 0, 1))
	if not _front_door(walls, xv, zk):
		return null
	# Puerta trasera de la cocina, si da al norte.
	if _rng.randf() < 0.5 and kitchen.rect.end.y >= hz - 0.01:
		var back_at := _spot_on(walls["N"], kitchen.rect.position.x, kitchen.rect.end.x, DOOR_WIDTH)
		if not is_nan(back_at):
			_add_door(walls["N"], back_at, "back", Vector3(back_at, 0, hz), Vector3(0, 0, 1), _rng.randf() < 0.6)
	for level in 2:
		var bands: Array = level_bands[level]
		for i in range(1, bands.size()):
			for room: RoomSpec in bands[i]:
				_room_windows(room, level_walls[level], i == bands.size() - 1)
	if _rng.randf() < 0.6:
		_window_on(walls["S"], xv, xh, "L0_hall_win_s", -hz, Vector3(0, 0, -1))
	if _rng.randf() < 0.7:
		_window_on(upper["W"], -hz, hz, "L1_hall_win_w", xv, Vector3(-1, 0, 0))
	if _rng.randf() < 0.5:
		_window_on(upper["S"], xv, xh, "L1_hall_win_s", -hz, Vector3(0, 0, -1))
	_veranda_windows(walls, xv, zk, komora_room != null)
	_store_walls(walls)
	_store_walls(upper)
	layout.chimney = Vector2((cuts[1] + cuts[2]) * 0.5, _snap(_rng.randf_range(-0.5, 0.5)))
	_add_furniture()
	_add_stove(kitchen)
	return layout


## Une todas las habitaciones de `bands` (crujías de oeste a este; las paredes entre crujías son
## «X<n>» y la que parte una crujía, `splits[n]`) con las ya alcanzadas en `reached`.
func _reach_all(bands: Array, walls: Dictionary, splits: Dictionary, reached: Dictionary) -> bool:
	var count := bands.size()
	var changed := true
	while changed:
		changed = false
		for i in count:
			for room: RoomSpec in bands[i]:
				if reached.has(room.room_id):
					continue
				# Por la crujía de al lado (pared X) o por la otra mitad de la suya (pared Y).
				var options: Array = []
				for j: int in [i - 1, i + 1]:
					if j >= 0 and j < count:
						for other: RoomSpec in bands[j]:
							if reached.has(other.room_id):
								options.append([walls["X%d" % maxi(i, j)], other, false])
				if splits.has(i):
					for other: RoomSpec in bands[i]:
						if other != room and reached.has(other.room_id):
							options.append([walls[splits[i]], other, true])
				for option: Array in options:
					if _connect(option[0], option[1], room, option[2]):
						reached[room.room_id] = true
						changed = true
						break
	for i in count:
		for room: RoomSpec in bands[i]:
			if not reached.has(room.room_id):
				return false
	return true


## Entrada: por la fachada de la veranda (sur) o por su hastial (oeste).
func _front_door(walls: Dictionary, xv: float, zk: float) -> bool:
	var hx := _layout.half_x
	var hz := _layout.half_z
	var front_wall: Wall = walls["VS"]
	var front_at := _spot_on(front_wall, -hx, xv, DOOR_WIDTH)
	var front_center := Vector3(front_at, 0, -hz)
	var front_normal := Vector3(0, 0, -1)
	if _rng.randf() < 0.4 or is_nan(front_at):
		var side_at := _spot_on(walls["VW"], -hz, zk, DOOR_WIDTH)
		if not is_nan(side_at):
			front_wall = walls["VW"]
			front_at = side_at
			front_center = Vector3(-hx, 0, side_at)
			front_normal = Vector3(-1, 0, 0)
	if is_nan(front_at):
		return false
	_add_door(front_wall, front_at, "front", front_center, front_normal, _rng.randf() < 0.35)
	_layout.front_door = front_center
	return true


## Ventanas de una habitación: a la calle (1 o 2), atrás a veces y, en la última crujía, al hastial.
func _room_windows(room: RoomSpec, walls: Dictionary, last_band: bool) -> void:
	var hx := _layout.half_x
	var hz := _layout.half_z
	var x0 := room.rect.position.x
	var x1 := room.rect.end.x
	if room.rect.position.y <= -hz + 0.01:
		var wide := room.rect.size.x >= 4.2 and not room.room_id.ends_with("_kitchen")
		for k in (2 if wide and _rng.randf() < 0.7 else 1):
			_window_on(walls["S"], x0, x1, "%s_win_s%d" % [room.room_id, k], -hz, Vector3(0, 0, -1))
	if room.rect.end.y >= hz - 0.01 and _rng.randf() < (0.35 if room.room_id.ends_with("_bath") else 0.7):
		_window_on(walls["N"], x0, x1, "%s_win_n" % room.room_id, hz, Vector3(0, 0, 1))
	if last_band and _rng.randf() < 0.85:
		_window_on(walls["E"], room.rect.position.y, room.rect.end.y, "%s_win_e" % room.room_id, hx, Vector3(1, 0, 0))


## La veranda acristalada: dos ventanas a la calle, dos al hastial y una atrás si no hay despensa.
func _veranda_windows(walls: Dictionary, xv: float, zk: float, komora: bool) -> void:
	var hx := _layout.half_x
	var hz := _layout.half_z
	for k in 2:
		_window_on(walls["VS"], -hx, xv, "L0_veranda_win_s%d" % k, -hz, Vector3(0, 0, -1))
		_window_on(walls["VW"], -hz, zk, "L0_veranda_win_w%d" % k, -hx, Vector3(-1, 0, 0))
	if not komora:
		_window_on(walls["VN"], -hx, xv, "L0_veranda_win_n", hz, Vector3(0, 0, 1))


func _store_walls(walls: Dictionary) -> void:
	for key: String in walls:
		var wall: Wall = walls[key]
		wall.holes.sort_custom(func(a: Hole, b: Hole) -> bool: return a.at < b.at)
		_layout.walls.append(wall)


func _room(room_id: String, display_name: String, rect: Rect2, height: float, no_furniture: bool, level: int = 0) -> RoomSpec:
	var room := RoomSpec.new()
	room.room_id = room_id
	room.display_name = display_name
	room.level = level
	room.rect = rect
	room.height = height
	room.is_hall = no_furniture
	_layout.rooms.append(room)
	return room


## Cortes de las crujías entre `from` y `to` (`count` piezas de BAND_MIN o más).
func _band_cuts(from: float, to: float, count: int) -> Array[float]:
	var cuts: Array[float] = [from]
	var left := to - from
	for i in range(count - 1):
		var rest := count - 1 - i
		var hi := left - rest * BAND_MIN
		if hi < BAND_MIN:
			return [] as Array[float]
		var piece := _snap(_rng.randf_range(BAND_MIN, minf(hi, left / (rest + 1) * 1.4)))
		cuts.append(cuts.back() + piece)
		left -= piece
	cuts.append(to)
	return cuts


## Puerta entre `a` y `b` por `wall` (a lo largo de x si `along_x`), en el tramo que comparten.
func _connect(wall: Wall, a: RoomSpec, b: RoomSpec, along_x: bool) -> bool:
	var from: float
	var to: float
	if along_x:
		from = maxf(a.rect.position.x, b.rect.position.x)
		to = minf(a.rect.end.x, b.rect.end.x)
	else:
		from = maxf(a.rect.position.y, b.rect.position.y)
		to = minf(a.rect.end.y, b.rect.end.y)
	var at := _spot_on(wall, from, to, DOOR_WIDTH)
	if is_nan(at):
		return false
	var base := wall.level * FLOOR_HEIGHT
	var center := Vector3(at, base, wall.line) if along_x else Vector3(wall.line, base, at)
	var normal := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	_add_door(wall, at, "%s_%s" % [a.room_id, b.room_id], center, normal)
	return true


func _window_on(wall: Wall, from: float, to: float, window_id: String, line: float, normal: Vector3) -> void:
	var at := _spot_on(wall, from, to, WINDOW_WIDTH)
	if is_nan(at):
		return
	var base := wall.level * FLOOR_HEIGHT
	var center := Vector3(at, base, line) if wall.along_x else Vector3(line, base, at)
	_add_window(wall, at, window_id, center, normal)


## El horno (pich) en una esquina de la cocina, lejos de las puertas: es cobertura dentro.
func _add_stove(kitchen: RoomSpec) -> void:
	var inset := WALL_THICKNESS * 0.5 + FURNITURE_WALL_GAP
	var rect := kitchen.rect
	# Con el horno tiene que quedar paso a su lado.
	if rect.size.x - STOVE_SIZE.x - WALL_THICKNESS < FURNITURE_PASSAGE or rect.size.y - STOVE_SIZE.z - WALL_THICKNESS < FURNITURE_PASSAGE:
		return
	var first := _rng.randi_range(0, 3)
	for attempt in 4:
		var corner := (first + attempt) % 4
		var x := rect.position.x + inset + STOVE_SIZE.x * 0.5 if corner % 2 == 0 else rect.end.x - inset - STOVE_SIZE.x * 0.5
		var z := rect.position.y + inset + STOVE_SIZE.z * 0.5 if corner < 2 else rect.end.y - inset - STOVE_SIZE.z * 0.5
		var center := Vector3(x, 0, z)
		if not _furniture_clear(center, false) or _overlaps_furniture(center, STOVE_SIZE):
			continue
		var stove := FurnitureSpec.new()
		stove.furniture_id = "Stove"
		stove.level = 0
		stove.center = center
		stove.size = STOVE_SIZE
		_layout.furniture.append(stove)
		return


# --- JUG-172 (D369): más tipos de casa ---------------------------------------------------------------

## Tipo de casa de la semilla (fijo para cada semilla; no gasta el azar del trazado). De una planta:
## "veranda" (la de siempre: veranda acristalada en un extremo), "khata" (jata vieja encalada con zaguán
## al medio y techo empinado), "square" (casa cuadrada de ladrillo con pasillo central y techo en
## pirámide) o "front_veranda" (veranda a lo largo de todo el frente). De dos: "two_storey".
static func house_type(house_seed: int, floors: int = 1) -> String:
	var roll := absi(hash(house_seed * 7919 + 101)) % 20
	if floors >= 2:
		return "two_storey" if roll < 11 else "two_square"
	# JUG-173: 35 % la de siempre, 15 % jata, 20 % cuadrada, 15 % veranda al frente, 15 % en L.
	if roll < 7:
		return "veranda"
	if roll < 10:
		return "khata"
	if roll < 14:
		return "square"
	if roll < 17:
		return "front_veranda"
	return "l_shape"


const KHATA_LENGTH_RANGE: Vector2 = Vector2(7.5, 9.5)
const KHATA_DEPTH_RANGE: Vector2 = Vector2(4.75, 5.5)
const KHATA_HALL_RANGE: Vector2 = Vector2(2.25, 2.75)
const KHATA_WALL_HEIGHT: float = 2.5
const KHATA_PITCH_RANGE: Vector2 = Vector2(38.0, 44.0)
## Techo de paja vieja (o de pizarra si lo cambiaron).
const THATCH: Color = Color(0.56, 0.47, 0.3)
const THATCH_DARK: Color = Color(0.46, 0.39, 0.26)
const SQUARE_HALF_RANGE: Vector2 = Vector2(4.0, 4.75)
const SQUARE_HALL_RANGE: Vector2 = Vector2(2.25, 2.75)
const SQUARE_PITCH_RANGE: Vector2 = Vector2(22.0, 28.0)
const SQUARE_RAISE_RANGE: Vector2 = Vector2(0.5, 0.7)
const FRONT_LENGTH_RANGE: Vector2 = Vector2(9.0, 12.0)
const FRONT_DEPTH_RANGE: Vector2 = Vector2(5.5, 6.5)
const FRONT_VERANDA_RANGE: Vector2 = Vector2(2.25, 2.75)
## Paletas de la jata (encalada con azul o verde) y de la casa cuadrada (ladrillo y enlucidos).
const KHATA_PALETTES: Array[Dictionary] = [
	{"surface": "limewash", "wall": Color(0.95, 0.94, 0.9), "trim": Color(0.22, 0.4, 0.7), "plinth": Color(0.22, 0.3, 0.5)},
	{"surface": "limewash", "wall": Color(0.93, 0.93, 0.88), "trim": Color(0.25, 0.5, 0.35), "plinth": Color(0.35, 0.3, 0.26)},
	{"surface": "limewash", "wall": Color(0.86, 0.88, 0.92), "trim": Color(0.3, 0.42, 0.62), "plinth": Color(0.4, 0.4, 0.42)},
]
const SQUARE_PALETTES: Array[Dictionary] = [
	{"surface": "brick", "wall": Color(0.6, 0.3, 0.22), "trim": Color(0.94, 0.94, 0.9), "plinth": Color(0.35, 0.3, 0.28)},
	{"surface": "brick", "wall": Color(0.86, 0.85, 0.8), "trim": Color(0.3, 0.45, 0.6), "plinth": Color(0.45, 0.45, 0.44)},
	{"surface": "plaster", "wall": Color(0.85, 0.75, 0.5), "trim": Color(0.95, 0.95, 0.92), "plinth": Color(0.42, 0.38, 0.33)},
	{"surface": "brick", "wall": Color(0.7, 0.42, 0.3), "trim": Color(0.92, 0.88, 0.75), "plinth": Color(0.3, 0.28, 0.27)},
]


func _new_type_layout(house_seed: int, house_kind: String) -> HouseLayout:
	_layout = HouseLayout.new()
	_layout.house_seed = house_seed
	_layout.style = "ua"
	_layout.floors = 1
	_layout.yaw_degrees = 90.0 * _rng.randi_range(0, 3)
	match house_kind:
		"khata":
			return _khata()
		"square":
			return _square()
		"l_shape":
			return _l_shape()
		"two_square":
			return _square_two()
		_:
			return _front_veranda()


## Jata vieja: baja y alargada, encalada, con techo empinado de cuatro aguas (paja o pizarra) y gran alero;
## se entra por el zaguán (síny) del medio, con la cocina a un lado y la sala con el horno al otro.
func _khata() -> HouseLayout:
	var layout := _layout
	var depth := _range(KHATA_DEPTH_RANGE)
	var length := _range(KHATA_LENGTH_RANGE)
	layout.half_x = length * 0.5
	layout.half_z = depth * 0.5
	var hx := layout.half_x
	var hz := layout.half_z
	layout.main_rect = Rect2(-hx, -hz, 2 * hx, 2 * hz)
	layout.top_wall_height = KHATA_WALL_HEIGHT
	layout.floor_raise = snappedf(_rng.randf_range(0.2, 0.35), 0.05)
	layout.roof_kind = "hip"
	layout.roof_pitch_degrees = roundf(_rng.randf_range(KHATA_PITCH_RANGE.x, KHATA_PITCH_RANGE.y))
	layout.roof_overhang = 0.6
	var palette: Dictionary = KHATA_PALETTES[_rng.randi_range(0, KHATA_PALETTES.size() - 1)]
	layout.wall_color = palette["wall"]
	layout.wall_surface = palette["surface"]
	layout.annex_color = palette["wall"]
	layout.trim_color = palette["trim"]
	layout.plinth_color = palette["plinth"]
	var roof_colors: Array[Color] = [THATCH, THATCH_DARK, SLATE]
	layout.roof_color = roof_colors[_rng.randi_range(0, 2)]
	if layout.roof_color != SLATE:
		layout.roof_pattern = "thatch"
	layout.shutters = _rng.randf() < 0.5
	var height := layout.wall_height(0)
	var half_t := WALL_THICKNESS * 0.5
	var outer_x := hx + half_t
	var inner_z := hz - half_t
	var hall := _range(KHATA_HALL_RANGE)
	var west := _snap(_rng.randf_range(BAND_MIN, length - hall - BAND_MIN))
	var x1 := -hx + west
	var x2 := x1 + hall
	if hx - x2 < BAND_MIN - 0.01:
		return null
	layout.hall_x0 = x1
	layout.hall_x1 = x2
	var walls := {
		"S": _wall("S", 0, true, -hz, -outer_x, outer_x, height), "N": _wall("N", 0, true, hz, -outer_x, outer_x, height),
		"W": _wall("W", 0, false, -hx, -inner_z, inner_z, height), "E": _wall("E", 0, false, hx, -inner_z, inner_z, height),
		"X1": _wall("X1", 0, false, x1, -inner_z, inner_z, height), "X2": _wall("X2", 0, false, x2, -inner_z, inner_z, height),
	}
	layout.masonry_walls = ["S", "N", "W", "E"] as Array[String]
	# JUG-173: a veces una despensa (komora) detrás del zaguán.
	var komora := _rng.randf() < 0.5
	var zk := _snap(hz - _rng.randf_range(1.75, 2.25)) if komora else hz
	var kitchen := _room("L0_kitchen", "cocina", Rect2(-hx, -hz, west, 2 * hz), height, false)
	var hall_room := _room("L0_hall", "zaguán", Rect2(x1, -hz, hall, zk + hz), height, true)
	var sala := _room("L0_sala", "sala", Rect2(x2, -hz, hx - x2, 2 * hz), height, false)
	if not _connect(walls["X1"], kitchen, hall_room, false) or not _connect(walls["X2"], hall_room, sala, false):
		return null
	if komora:
		walls["YK"] = _wall("YK", 0, true, zk, x1 + half_t, x2 - half_t, height)
		var komora_room := _room("L0_komora", "despensa", Rect2(x1, zk, hall, hz - zk), height, false)
		if not _connect(walls["YK"], hall_room, komora_room, true):
			return null
	var door_at := _snap((x1 + x2) * 0.5)
	_add_door(walls["S"], door_at, "front", Vector3(door_at, 0, -hz), Vector3(0, 0, -1), _rng.randf() < 0.4)
	layout.front_door = Vector3(door_at, 0, -hz)
	if not komora and _rng.randf() < 0.5:
		_add_door(walls["N"], door_at, "back", Vector3(door_at, 0, hz), Vector3(0, 0, 1), _rng.randf() < 0.6)
	# Ventanas chicas: a la calle, una o dos por habitación; a los hastiales y a veces atrás.
	for room: RoomSpec in [kitchen, sala]:
		for k in (2 if room.rect.size.x >= 4.0 and _rng.randf() < 0.6 else 1):
			_window_on(walls["S"], room.rect.position.x, room.rect.end.x, "%s_win_s%d" % [room.room_id, k], -hz, Vector3(0, 0, -1))
		if _rng.randf() < 0.5:
			_window_on(walls["N"], room.rect.position.x, room.rect.end.x, "%s_win_n" % room.room_id, hz, Vector3(0, 0, 1))
	_window_on(walls["W"], -hz, hz, "L0_kitchen_win_w", -hx, Vector3(-1, 0, 0))
	_window_on(walls["E"], -hz, hz, "L0_sala_win_e", hx, Vector3(1, 0, 0))
	_store_walls(walls)
	layout.chimney = Vector2(_snap((x2 + hx) * 0.5), _snap(_rng.randf_range(-0.4, 0.4)))
	_add_furniture()
	_add_stove(sala)
	return layout


## Casa cuadrada de ladrillo (años 60–80): planta casi cuadrada, zócalo alto, techo de cuatro aguas en
## pirámide; un pasillo de la puerta de la calle al fondo y dos habitaciones a cada lado.
func _square() -> HouseLayout:
	var layout := _layout
	layout.half_x = _range(SQUARE_HALF_RANGE)
	layout.half_z = _snap(clampf(layout.half_x - _rng.randf_range(0.0, 0.5), SQUARE_HALF_RANGE.x - 0.5, layout.half_x))
	var hx := layout.half_x
	var hz := layout.half_z
	layout.main_rect = Rect2(-hx, -hz, 2 * hx, 2 * hz)
	layout.floor_raise = snappedf(_rng.randf_range(SQUARE_RAISE_RANGE.x, SQUARE_RAISE_RANGE.y), 0.05)
	layout.roof_kind = "hip"
	layout.roof_pitch_degrees = roundf(_rng.randf_range(SQUARE_PITCH_RANGE.x, SQUARE_PITCH_RANGE.y))
	layout.roof_overhang = 0.45
	var palette: Dictionary = SQUARE_PALETTES[_rng.randi_range(0, SQUARE_PALETTES.size() - 1)]
	layout.wall_color = palette["wall"]
	layout.wall_surface = palette["surface"]
	layout.annex_color = palette["wall"]
	layout.trim_color = palette["trim"]
	layout.plinth_color = palette["plinth"]
	var roof_colors: Array[Color] = [SLATE, SLATE_DARK, METAL_GREEN, METAL_RED]
	layout.roof_color = roof_colors[_rng.randi_range(0, 3)]
	layout.shutters = _rng.randf() < 0.25
	var height := layout.wall_height(0)
	var half_t := WALL_THICKNESS * 0.5
	var outer_x := hx + half_t
	var inner_z := hz - half_t
	var hall := _range(SQUARE_HALL_RANGE)
	var x1 := _snap(_rng.randf_range(-hall * 0.5 - 0.5, -hall * 0.5 + 0.5))
	var x2 := x1 + hall
	if x1 + hx < BAND_MIN - 0.01 or hx - x2 < BAND_MIN - 0.01:
		return null
	layout.hall_x0 = x1
	layout.hall_x1 = x2
	var zw := _snap(_rng.randf_range(-hz + SPLIT_MIN, hz - SPLIT_MIN))
	var ze := _snap(_rng.randf_range(-hz + SPLIT_MIN, hz - SPLIT_MIN))
	var walls := {
		"S": _wall("S", 0, true, -hz, -outer_x, outer_x, height), "N": _wall("N", 0, true, hz, -outer_x, outer_x, height),
		"W": _wall("W", 0, false, -hx, -inner_z, inner_z, height), "E": _wall("E", 0, false, hx, -inner_z, inner_z, height),
		"X1": _wall("X1", 0, false, x1, -inner_z, inner_z, height), "X2": _wall("X2", 0, false, x2, -inner_z, inner_z, height),
		"Y1": _wall("Y1", 0, true, zw, -hx + half_t, x1 - half_t, height), "Y2": _wall("Y2", 0, true, ze, x2 + half_t, hx - half_t, height),
	}
	layout.masonry_walls = ["S", "N", "W", "E"] as Array[String]
	var hall_room := _room("L0_hall", "pasillo", Rect2(x1, -hz, hall, 2 * hz), height, true)
	var kitchen := _room("L0_kitchen", "cocina", Rect2(-hx, -hz, x1 + hx, zw + hz), height, false)
	var bed1 := _room("L0_bed1", "dormitorio", Rect2(-hx, zw, x1 + hx, hz - zw), height, false)
	var sala := _room("L0_sala", "sala", Rect2(x2, -hz, hx - x2, ze + hz), height, false)
	var bed2 := _room("L0_bed2", "dormitorio 2", Rect2(x2, ze, hx - x2, hz - ze), height, false)
	for pair: Array in [[walls["X1"], kitchen], [walls["X1"], bed1], [walls["X2"], sala], [walls["X2"], bed2]]:
		if not _connect(pair[0], hall_room, pair[1], false):
			return null
	var door_at := _snap((x1 + x2) * 0.5)
	_add_door(walls["S"], door_at, "front", Vector3(door_at, 0, -hz), Vector3(0, 0, -1), _rng.randf() < 0.5)
	layout.front_door = Vector3(door_at, 0, -hz)
	if _rng.randf() < 0.6:
		_add_door(walls["N"], door_at, "back", Vector3(door_at, 0, hz), Vector3(0, 0, 1), _rng.randf() < 0.6)
	# Una ventana por habitación en cada pared de afuera que toca.
	for room: RoomSpec in [kitchen, bed1, sala, bed2]:
		var rect := room.rect
		if rect.position.y <= -hz + 0.01:
			_window_on(walls["S"], rect.position.x, rect.end.x, room.room_id + "_win_s", -hz, Vector3(0, 0, -1))
		if rect.end.y >= hz - 0.01:
			_window_on(walls["N"], rect.position.x, rect.end.x, room.room_id + "_win_n", hz, Vector3(0, 0, 1))
		if rect.position.x <= -hx + 0.01:
			_window_on(walls["W"], rect.position.y, rect.end.y, room.room_id + "_win_w", -hx, Vector3(-1, 0, 0))
		if rect.end.x >= hx - 0.01:
			_window_on(walls["E"], rect.position.y, rect.end.y, room.room_id + "_win_e", hx, Vector3(1, 0, 0))
	_store_walls(walls)
	layout.chimney = Vector2(_snap((-hx + x1) * 0.5), _snap((-hz + zw) * 0.5))
	_add_furniture()
	_add_stove(kitchen)
	return layout


## Casa con veranda acristalada a lo largo de todo el frente (tejado a una agua delante): se entra por la
## veranda, que da a la cocina; el cuerpo, en 2 o 3 crujías que se pasan unas a otras.
func _front_veranda() -> HouseLayout:
	var layout := _layout
	var depth := _range(FRONT_DEPTH_RANGE)
	var length := _range(FRONT_LENGTH_RANGE)
	var veranda := _range(FRONT_VERANDA_RANGE)
	layout.half_x = length * 0.5
	layout.half_z = (depth + veranda) * 0.5
	var hx := layout.half_x
	var hz := layout.half_z
	var zv := -hz + veranda
	layout.main_rect = Rect2(-hx, zv, 2 * hx, hz - zv)
	layout.annex_rect = Rect2(-hx, -hz, 2 * hx, veranda)
	layout.annex_wall_height = VERANDA_WALL_HEIGHT
	layout.hall_x0 = -hx
	layout.hall_x1 = hx
	layout.floor_raise = snappedf(_rng.randf_range(FLOOR_RAISE_RANGE.x, FLOOR_RAISE_RANGE.y), 0.05)
	layout.roof_kind = "hip" if _rng.randf() < 0.5 else "gable"
	layout.roof_pitch_degrees = roundf(_rng.randf_range(PITCH_RANGE.x, PITCH_RANGE.y))
	layout.roof_overhang = ROOF_OVERHANG
	var palette: Dictionary = PALETTES[_rng.randi_range(0, PALETTES.size() - 1)]
	layout.wall_color = palette["wall"]
	layout.wall_surface = palette["surface"]
	layout.annex_color = palette["annex"]
	layout.trim_color = palette["trim"]
	layout.plinth_color = palette["plinth"]
	var roofs: Array = palette["roofs"]
	layout.roof_color = roofs[_rng.randi_range(0, roofs.size() - 1)]
	layout.shutters = _rng.randf() < 0.3
	var height := layout.wall_height(0)
	var low := VERANDA_WALL_HEIGHT
	var half_t := WALL_THICKNESS * 0.5
	var outer_x := hx + half_t
	var inner_z := hz - half_t
	var walls := {
		"VS": _wall("VS", 0, true, -hz, -outer_x, outer_x, low),
		"VW": _wall("VW", 0, false, -hx, -inner_z, zv - half_t, low),
		"VE": _wall("VE", 0, false, hx, -inner_z, zv - half_t, low),
		"S": _wall("S", 0, true, zv, -outer_x, outer_x, height), "N": _wall("N", 0, true, hz, -outer_x, outer_x, height),
		"W": _wall("W", 0, false, -hx, zv + half_t, inner_z, height), "E": _wall("E", 0, false, hx, zv + half_t, inner_z, height),
	}
	layout.masonry_walls = ["S", "N", "W", "E"] as Array[String]
	var veranda_room := _room("L0_veranda", "veranda", Rect2(-hx, -hz, 2 * hx, veranda), low, true)
	var count := 3 if length >= 3 * BAND_MIN + 0.5 and _rng.randf() < 0.6 else 2
	var cuts := _band_cuts(-hx, hx, count)
	if cuts.is_empty():
		return null
	var names: Array[String] = ["cocina", "sala"]
	var ids: Array[String] = ["L0_kitchen", "L0_sala"]
	if count == 3:
		names.append("dormitorio")
		ids.append("L0_bed1")
	if _rng.randf() < 0.5:
		names.reverse()
		ids.reverse()
	var bands: Array = []
	var kitchen: RoomSpec = null
	for i in count:
		if i > 0:
			var key := "X%d" % i
			walls[key] = _wall(key, 0, false, cuts[i], zv + half_t, inner_z, height)
		var room := _room(ids[i], names[i], Rect2(cuts[i], zv, cuts[i + 1] - cuts[i], hz - zv), height, false)
		if room.room_id == "L0_kitchen":
			kitchen = room
		bands.append([room] as Array[RoomSpec])
	# De la veranda a la cocina; de ahí a las demás crujías.
	if not _connect(walls["S"], veranda_room, kitchen, true):
		return null
	if not _reach_all(bands, walls, {}, {veranda_room.room_id: true, kitchen.room_id: true}):
		return null
	var front_wall: Wall = walls["VS"]
	var front_at := _spot_on(front_wall, -hx, hx, DOOR_WIDTH)
	var front_center := Vector3(front_at, 0, -hz)
	var normal := Vector3(0, 0, -1)
	if _rng.randf() < 0.35:
		var side := "VW" if _rng.randf() < 0.5 else "VE"
		var side_at := _spot_on(walls[side], -hz, zv, DOOR_WIDTH)
		if not is_nan(side_at):
			front_wall = walls[side]
			front_at = side_at
			front_center = Vector3(-hx if side == "VW" else hx, 0, side_at)
			normal = Vector3(-1, 0, 0) if side == "VW" else Vector3(1, 0, 0)
	if is_nan(front_at):
		return null
	_add_door(front_wall, front_at, "front", front_center, normal, _rng.randf() < 0.35)
	layout.front_door = front_center
	# Veranda acristalada: ventanas a lo largo del frente y una en cada costado. Habitaciones: a la veranda,
	# atrás y a los hastiales.
	for k in maxi(2, floori(length / 3.0)):
		_window_on(walls["VS"], -hx, hx, "L0_veranda_win_s%d" % k, -hz, Vector3(0, 0, -1))
	_window_on(walls["VW"], -hz, zv, "L0_veranda_win_w", -hx, Vector3(-1, 0, 0))
	_window_on(walls["VE"], -hz, zv, "L0_veranda_win_e", hx, Vector3(1, 0, 0))
	for i in count:
		var room: RoomSpec = (bands[i] as Array[RoomSpec])[0]
		if _rng.randf() < 0.6:
			_window_on(walls["S"], room.rect.position.x, room.rect.end.x, room.room_id + "_win_s", zv, Vector3(0, 0, -1))
		if _rng.randf() < 0.75:
			_window_on(walls["N"], room.rect.position.x, room.rect.end.x, room.room_id + "_win_n", hz, Vector3(0, 0, 1))
	var first: RoomSpec = (bands[0] as Array[RoomSpec])[0]
	var last: RoomSpec = (bands[count - 1] as Array[RoomSpec])[0]
	_window_on(walls["W"], zv, hz, first.room_id + "_win_w", -hx, Vector3(-1, 0, 0))
	_window_on(walls["E"], zv, hz, last.room_id + "_win_e", hx, Vector3(1, 0, 0))
	_store_walls(walls)
	layout.chimney = Vector2(_snap(kitchen.rect.get_center().x), _snap((zv + hz) * 0.5 + _rng.randf_range(-0.4, 0.4)))
	_add_furniture()
	_add_stove(kitchen)
	return layout


# --- JUG-173 (D378): casa en L con terraza y casa cuadrada de dos plantas ------------------------------

const L_LENGTH_RANGE: Vector2 = Vector2(10.5, 12.5)
const L_MAIN_DEPTH_RANGE: Vector2 = Vector2(5.5, 6.5)
const L_WING_WIDTH_RANGE: Vector2 = Vector2(4.0, 4.75)
const L_WING_LENGTH_RANGE: Vector2 = Vector2(3.5, 4.5)
const L_HALL_RANGE: Vector2 = Vector2(2.25, 2.75)
const SQUARE_TWO_HALF_RANGE: Vector2 = Vector2(4.25, 5.0)


## Casa en L: el cuerpo atrás, a lo largo, y un ala hacia la calle en un extremo (con su propio tejado a dos
## aguas, perpendicular); en el rincón queda una terraza abierta sobre el zócalo, con escalones a la calle.
## Se entra de la terraza al recibidor; de ahí a la cocina (que da al ala, la sala) y a los dormitorios.
func _l_shape() -> HouseLayout:
	var layout := _layout
	var length := _range(L_LENGTH_RANGE)
	var main_depth := _range(L_MAIN_DEPTH_RANGE)
	var wing_w := _range(L_WING_WIDTH_RANGE)
	var wing_len := _range(L_WING_LENGTH_RANGE)
	layout.half_x = length * 0.5
	layout.half_z = (main_depth + wing_len) * 0.5
	var hx := layout.half_x
	var hz := layout.half_z
	var zm := -hz + wing_len
	var xw := -hx + wing_w
	layout.main_rect = Rect2(-hx, zm, 2 * hx, hz - zm)
	layout.wing_rect = Rect2(-hx, -hz, wing_w, wing_len)
	layout.terrace_rect = Rect2(xw, -hz, hx - xw, wing_len)
	layout.floor_raise = snappedf(_rng.randf_range(FLOOR_RAISE_RANGE.x, FLOOR_RAISE_RANGE.y), 0.05)
	layout.roof_kind = "hip" if _rng.randf() < 0.4 else "gable"
	layout.roof_pitch_degrees = roundf(_rng.randf_range(PITCH_RANGE.x, PITCH_RANGE.y))
	layout.roof_overhang = ROOF_OVERHANG
	var palette: Dictionary = PALETTES[_rng.randi_range(0, PALETTES.size() - 1)]
	layout.wall_color = palette["wall"]
	layout.wall_surface = palette["surface"]
	layout.annex_color = palette["wall"]
	layout.trim_color = palette["trim"]
	layout.plinth_color = palette["plinth"]
	var roofs: Array = palette["roofs"]
	layout.roof_color = roofs[_rng.randi_range(0, roofs.size() - 1)]
	layout.shutters = _rng.randf() < 0.35
	var height := layout.wall_height(0)
	var half_t := WALL_THICKNESS * 0.5
	var outer_x := hx + half_t
	var inner_z := hz - half_t
	var hall_w := _range(L_HALL_RANGE)
	var x2 := xw + hall_w
	if hx - x2 < BAND_MIN - 0.01:
		return null
	layout.hall_x0 = xw
	layout.hall_x1 = x2
	var walls := {
		"WS": _wall("WS", 0, true, -hz, -outer_x, xw + half_t, height),
		"WE": _wall("WE", 0, false, xw, -inner_z, zm - half_t, height),
		"S": _wall("S", 0, true, zm, xw - half_t, outer_x, height),
		"N": _wall("N", 0, true, hz, -outer_x, outer_x, height),
		"W": _wall("W", 0, false, -hx, -inner_z, inner_z, height),
		"E": _wall("E", 0, false, hx, zm + half_t, inner_z, height),
		"XW": _wall("XW", 0, true, zm, -hx + half_t, xw - half_t, height),
		"X1": _wall("X1", 0, false, xw, zm + half_t, inner_z, height),
		"X2": _wall("X2", 0, false, x2, zm + half_t, inner_z, height),
	}
	layout.masonry_walls = ["WS", "WE", "S", "N", "W", "E"] as Array[String]
	var sala := _room("L0_sala", "sala", Rect2(-hx, -hz, wing_w, wing_len), height, false)
	var kitchen := _room("L0_kitchen", "cocina", Rect2(-hx, zm, wing_w, hz - zm), height, false)
	var hall := _room("L0_hall", "recibidor", Rect2(xw, zm, hall_w, hz - zm), height, true)
	var split := _rng.randf() < 0.55 and hz - zm >= 2 * SPLIT_MIN
	var zs := _snap(_rng.randf_range(zm + SPLIT_MIN, hz - SPLIT_MIN)) if split else hz
	var bed1 := _room("L0_bed1", "dormitorio", Rect2(x2, zm, hx - x2, zs - zm), height, false)
	var bed2: RoomSpec = null
	if split:
		walls["Y2"] = _wall("Y2", 0, true, zs, x2 + half_t, hx - half_t, height)
		bed2 = _room("L0_bed2", "dormitorio 2", Rect2(x2, zs, hx - x2, hz - zs), height, false)
	if not _connect(walls["X1"], hall, kitchen, false) or not _connect(walls["XW"], sala, kitchen, true) \
			or not _connect(walls["X2"], hall, bed1, false):
		return null
	if bed2 != null and not _connect(walls["X2"], hall, bed2, false) and not _connect(walls["Y2"], bed1, bed2, true):
		return null
	# Puerta de la calle: de la terraza al recibidor; los escalones, al borde de la terraza.
	var door_at := _spot_on(walls["S"], xw, x2, DOOR_WIDTH)
	if is_nan(door_at):
		return null
	_add_door(walls["S"], door_at, "front", Vector3(door_at, 0, zm), Vector3(0, 0, -1), _rng.randf() < 0.35)
	layout.front_door = Vector3(door_at, 0, zm)
	layout.terrace_entry = Vector3(clampf(door_at, xw + 1.0, hx - 1.0), 0, -hz)
	if _rng.randf() < 0.5:
		var back_at := _spot_on(walls["N"], -hx, xw, DOOR_WIDTH)
		if not is_nan(back_at):
			_add_door(walls["N"], back_at, "back", Vector3(back_at, 0, hz), Vector3(0, 0, 1), _rng.randf() < 0.6)
	# Ventanas: el ala a la calle (1 o 2), a su costado y a la terraza; la cocina atrás y al hastial; los
	# dormitorios atrás, al hastial y a la terraza.
	for k in (2 if wing_w >= 4.3 and _rng.randf() < 0.6 else 1):
		_window_on(walls["WS"], -hx, xw, "L0_sala_win_s%d" % k, -hz, Vector3(0, 0, -1))
	_window_on(walls["W"], -hz, zm, "L0_sala_win_w", -hx, Vector3(-1, 0, 0))
	if _rng.randf() < 0.6:
		_window_on(walls["WE"], -hz, zm, "L0_sala_win_e", xw, Vector3(1, 0, 0))
	_window_on(walls["N"], -hx, xw, "L0_kitchen_win_n", hz, Vector3(0, 0, 1))
	_window_on(walls["W"], zm, hz, "L0_kitchen_win_w", -hx, Vector3(-1, 0, 0))
	for room: RoomSpec in ([bed1] if bed2 == null else [bed1, bed2]):
		if room.rect.position.y <= zm + 0.01:
			_window_on(walls["S"], room.rect.position.x, room.rect.end.x, room.room_id + "_win_s", zm, Vector3(0, 0, -1))
		if room.rect.end.y >= hz - 0.01:
			_window_on(walls["N"], room.rect.position.x, room.rect.end.x, room.room_id + "_win_n", hz, Vector3(0, 0, 1))
		_window_on(walls["E"], room.rect.position.y, room.rect.end.y, room.room_id + "_win_e", hx, Vector3(1, 0, 0))
	_store_walls(walls)
	layout.chimney = Vector2(_snap(-hx + wing_w * 0.5), _snap((zm + hz) * 0.5 + _rng.randf_range(-0.3, 0.3)))
	_add_furniture()
	_add_stove(kitchen)
	return layout


## Casa cuadrada de ladrillo de dos plantas: pasillo central con la escalera contra su pared oeste (sube
## hacia la calle); a cada lado dos habitaciones por planta. Las del oeste se pasan entre ellas (la pared
## del pasillo, junto a la escalera, solo deja puerta al sur).
func _square_two() -> HouseLayout:
	var layout := _layout
	layout.floors = 2
	layout.half_x = _range(SQUARE_TWO_HALF_RANGE)
	layout.half_z = _snap(clampf(layout.half_x - _rng.randf_range(0.0, 0.5), SQUARE_TWO_HALF_RANGE.x, layout.half_x))
	var hx := layout.half_x
	var hz := layout.half_z
	layout.main_rect = Rect2(-hx, -hz, 2 * hx, 2 * hz)
	layout.floor_raise = snappedf(_rng.randf_range(SQUARE_RAISE_RANGE.x, SQUARE_RAISE_RANGE.y), 0.05)
	layout.roof_kind = "hip"
	layout.roof_pitch_degrees = roundf(_rng.randf_range(SQUARE_PITCH_RANGE.x, SQUARE_PITCH_RANGE.y))
	layout.roof_overhang = 0.45
	var palette: Dictionary = SQUARE_PALETTES[_rng.randi_range(0, SQUARE_PALETTES.size() - 1)]
	layout.wall_color = palette["wall"]
	layout.wall_surface = palette["surface"]
	layout.annex_color = palette["wall"]
	layout.trim_color = palette["trim"]
	layout.plinth_color = palette["plinth"]
	var roof_colors: Array[Color] = [SLATE, SLATE_DARK, METAL_GREEN, METAL_RED]
	layout.roof_color = roof_colors[_rng.randi_range(0, 3)]
	layout.shutters = _rng.randf() < 0.2
	var half_t := WALL_THICKNESS * 0.5
	var outer_x := hx + half_t
	var inner_z := hz - half_t
	var hall := _range(HALL_BAND_RANGE)
	var x1 := _snap(_rng.randf_range(-hall * 0.5 - 0.5, -hall * 0.5 + 0.5))
	var x2 := x1 + hall
	if x1 + hx < BAND_MIN - 0.01 or hx - x2 < BAND_MIN - 0.01:
		return null
	layout.hall_x0 = x1
	layout.hall_x1 = x2
	var stair := StairSpec.new()
	stair.portal_id = "stairs_0"
	stair.level = 0
	stair.side = -1
	stair.x0 = x1 + half_t
	stair.x1 = stair.x0 + STAIR_WIDTH
	stair.foot_z = inner_z - STAIR_CLEAR
	stair.top_z = stair.foot_z - STAIR_RUN
	if stair.top_z - STAIR_CLEAR < -inner_z:
		return null
	layout.stairs.append(stair)
	# Puertas al oeste del pasillo: solo al sur de la escalera (y de su hueco arriba).
	var west_lo := -inner_z + HOLE_MARGIN
	var west_hi := stair.top_z - STAIR_DOOR_GAP
	var zw := _snap(_rng.randf_range(maxf(-hz + SPLIT_MIN, west_hi + 0.3), hz - SPLIT_MIN))
	var ze := _snap(_rng.randf_range(-hz + SPLIT_MIN, hz - SPLIT_MIN))
	if zw > hz - SPLIT_MIN + 0.01:
		return null
	var names := [["cocina", "baño", "sala", "dormitorio"], ["dormitorio 1", "dormitorio 2", "dormitorio 3", "baño"]]
	var ids := [["L0_kitchen", "L0_bath", "L0_sala", "L0_bed1"], ["L1_bed1", "L1_bed2", "L1_bed3", "L1_bath"]]
	var kitchen: RoomSpec = null
	var level_walls: Array[Dictionary] = []
	for level in 2:
		var height := layout.wall_height(level)
		var base := level * FLOOR_HEIGHT
		var walls := {
			"S": _wall("S", level, true, -hz, -outer_x, outer_x, height), "N": _wall("N", level, true, hz, -outer_x, outer_x, height),
			"W": _wall("W", level, false, -hx, -inner_z, inner_z, height), "E": _wall("E", level, false, hx, -inner_z, inner_z, height),
			"X1": _wall("X1", level, false, x1, -inner_z, inner_z, height), "X2": _wall("X2", level, false, x2, -inner_z, inner_z, height),
			"Y1": _wall("Y1", level, true, zw, -hx + half_t, x1 - half_t, height),
			"Y2": _wall("Y2", level, true, ze, x2 + half_t, hx - half_t, height),
		}
		level_walls.append(walls)
		var tag := "L%d_" % level
		var hall_room := _room(tag + "hall", "pasillo" if level == 0 else "rellano", Rect2(x1, -hz, hall, 2 * hz), height, true, level)
		var west_s := _room(ids[level][0], names[level][0], Rect2(-hx, -hz, x1 + hx, zw + hz), height, false, level)
		var west_n := _room(ids[level][1], names[level][1], Rect2(-hx, zw, x1 + hx, hz - zw), height, false, level)
		var east_s := _room(ids[level][2], names[level][2], Rect2(x2, -hz, hx - x2, ze + hz), height, false, level)
		var east_n := _room(ids[level][3], names[level][3], Rect2(x2, ze, hx - x2, hz - ze), height, false, level)
		if level == 0:
			kitchen = west_s
		var at := _spot_between(west_lo, minf(west_hi, zw - half_t - HOLE_MARGIN), DOOR_WIDTH, 0.0)
		if is_nan(at):
			return null
		_add_door(walls["X1"], at, "%s_%s" % [hall_room.room_id, west_s.room_id], Vector3(x1, base, at), Vector3(1, 0, 0))
		if not _connect(walls["Y1"], west_s, west_n, true) or not _connect(walls["X2"], hall_room, east_s, false) \
				or not _connect(walls["X2"], hall_room, east_n, false):
			return null
		for room: RoomSpec in [west_s, west_n, east_s, east_n]:
			var rect := room.rect
			if rect.position.y <= -hz + 0.01:
				_window_on(walls["S"], rect.position.x, rect.end.x, room.room_id + "_win_s", -hz, Vector3(0, 0, -1))
			if rect.end.y >= hz - 0.01:
				_window_on(walls["N"], rect.position.x, rect.end.x, room.room_id + "_win_n", hz, Vector3(0, 0, 1))
			if rect.position.x <= -hx + 0.01:
				_window_on(walls["W"], rect.position.y, rect.end.y, room.room_id + "_win_w", -hx, Vector3(-1, 0, 0))
			if rect.end.x >= hx - 0.01:
				_window_on(walls["E"], rect.position.y, rect.end.y, room.room_id + "_win_e", hx, Vector3(1, 0, 0))
		if level == 1 and _rng.randf() < 0.7:
			_window_on(walls["S"], x1, x2, "L1_hall_win_s", -hz, Vector3(0, 0, -1))
	var door_at := _snap(stair.x1 + (x2 - stair.x1) * 0.5)
	_add_door(level_walls[0]["S"], door_at, "front", Vector3(door_at, 0, -hz), Vector3(0, 0, -1), _rng.randf() < 0.5)
	layout.front_door = Vector3(door_at, 0, -hz)
	for walls: Dictionary in level_walls:
		_store_walls(walls)
	layout.chimney = Vector2(_snap((-hx + x1) * 0.5), _snap((-hz + zw) * 0.5))
	_add_furniture()
	_add_stove(kitchen)
	return layout
