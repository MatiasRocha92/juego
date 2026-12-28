class_name HouseGenerator
extends RefCounted

## JUG-074 (D262): casas por semilla, para que la IA de interiores no dependa de una casa fija.
## Solo datos (HouseLayout): quien construye los cuerpos es el laboratorio.
##
## En su marco local (metros, origen en el centro de la planta baja, y = 0 en el suelo) la casa es
## un rectángulo de 2·half_x × 2·half_z, con un pasillo que la cruza de sur (−z) a norte (+z) y
## habitaciones a uno o a los dos lados, partidas al azar en cada planta. Varía con la semilla:
## - tamaño, número de plantas (1 a 3), ancho y posición del pasillo (también pegado a un lado);
## - cuántas habitaciones hay a cada lado y dónde se parten, en cada planta por separado;
## - puertas (hueco abierto o puerta cerrada que se tumba), entre habitaciones vecinas, al
##   exterior desde una habitación, y la trasera del pasillo;
## - ventanas;
## - escalera: a qué pared del pasillo se pega, hacia dónde sube y dónde empieza (con tres plantas,
##   el segundo tramo en la otra pared del pasillo);
## - muebles (cobertura interior);
## - giro de toda la casa (0, 90, 180 o 270°), que aplica quien la construye.
## Toda habitación tiene camino al pasillo (o a una vecina que lo tiene); si al partir no se puede,
## se vuelve a partir.

const FLOOR_HEIGHT: float = 3.0
const SLAB_THICKNESS: float = 0.2
## Paredes de las plantas de abajo (llegan al forjado) y de la de arriba (al techo).
const LOWER_WALL_HEIGHT: float = 2.8
const TOP_WALL_HEIGHT: float = 2.6
const WALL_THICKNESS: float = 0.25
const DOOR_WIDTH: float = 1.2
const DOOR_HEIGHT: float = 2.1
const WINDOW_WIDTH: float = 1.2
const WINDOW_SILL: float = 0.9
const WINDOW_TOP: float = 2.0
## Escalera: 18 peldaños de 0,167 × 0,267 m (como la del laboratorio de dos plantas).
const STAIR_STEPS: int = 18
const STAIR_RUN: float = 4.8
const STAIR_WIDTH: float = 1.05
const RAIL_THICKNESS: float = 0.1
## Sitio libre al pie y en lo alto de cada tramo (m).
const STAIR_CLEAR: float = 1.4
## Medidas al azar (m, en pasos de GRID).
const GRID: float = 0.25
const HALF_X_RANGE: Vector2 = Vector2(5.0, 7.5)
const HALF_Z_RANGE: Vector2 = Vector2(4.0, 6.5)
## Con escalera, el paso libre a su lado queda en 1,7 m o más (en el laboratorio de dos plantas era
## de 1,1 m y el navmesh, de 0,57: no se podían adelantar).
const HALL_WIDTHS: Array[float] = [3.0, 3.4, 3.8]
## Con dos tramos (tres plantas) el pasillo lleva escalera en las dos paredes.
const HALL_WIDTH_TWO_FLIGHTS: float = 4.4
## Holgura de una puerta del extremo del pasillo a la escalera o a la pared (m).
const END_DOOR_MARGIN: float = 0.15
const MIN_ROOM_LENGTH: float = 2.6
const MIN_STRIP_WIDTH: float = 2.8
## Holgura de un hueco a la esquina de su tramo de pared (m, además de su medio ancho).
const HOLE_MARGIN: float = 0.45
## Muebles (JUG-074): paso libre delante (m, de cara a cara), holgura a la pared de detrás, a los
## extremos de la pared, a las puertas y (armarios) a las ventanas.
const FURNITURE_PASSAGE: float = 1.4
const FURNITURE_WALL_GAP: float = 0.05
const FURNITURE_END_MARGIN: float = 0.2
const FURNITURE_DOOR_CLEARANCE: float = 1.7
const FURNITURE_WINDOW_CLEARANCE: float = 1.3
const MAX_ATTEMPTS: int = 40
## Separación mínima entre dos huecos de la misma pared (m, de borde a borde; JUG-100).
const HOLE_GAP: float = 0.35
const LEVEL_NAMES: Array[String] = ["planta baja", "primera planta", "segunda planta"]


## Hueco de una pared: centro a lo largo (`at`), ancho, de `bottom` a `top` sobre su suelo.
class Hole:
	var at: float
	var width: float
	var bottom: float
	var top: float


## Pared recta de la planta `level`, a lo largo de x (`along_x`) o de z, en `line`, de `from` a
## `to` (marco local).
class Wall:
	var key: String
	var level: int
	var along_x: bool
	var line: float
	var from: float
	var to: float
	var height: float
	var holes: Array[Hole] = []

	func length() -> float:
		return to - from


class RoomSpec:
	var room_id: String
	var display_name: String
	var level: int
	## En planta: x, z, ancho y fondo (hasta la línea media de las paredes).
	var rect: Rect2
	var height: float
	var is_hall: bool


class PortalSpec:
	var portal_id: String
	var kind: Building.PortalKind
	var center: Vector3
	var normal: Vector3
	## Puerta cerrada (se tumba de una patada).
	var closed: bool
	## JUG-101: brecha abierta en una pared (casa dañada o en ruinas), no una puerta.
	var breach: bool = false


class WindowSpec:
	var window_id: String
	var center: Vector3
	var normal: Vector3
	## JUG-101: las brechas altas son ventanas de otra medida.
	var width: float = WINDOW_WIDTH
	var sill: float = WINDOW_SILL
	var top: float = WINDOW_TOP


## Tramo de escalera de la planta `level` a la de encima. `x0`–`x1` de ancho; el pie del primer
## peldaño en `foot_z` y el borde del último en `top_z` (sube hacia `top_z`).
class StairSpec:
	var portal_id: String
	var level: int
	var x0: float
	var x1: float
	var foot_z: float
	var top_z: float
	## Lado del pasillo (−1 oeste, +1 este): la barandilla va por el otro costado.
	var side: int
	## JUG-169 (D366): si es finito, el hueco del forjado llega solo desde `top_z` hasta este z (más allá,
	## el forjado tapa la escalera: abajo ya hay altura de paso). La bodega: el hueco, solo bajo la caseta.
	var hole_end: float = NAN

	func center_x() -> float:
		return (x0 + x1) * 0.5

	## Hueco que deja en el forjado de encima (x, z, ancho, fondo).
	func hole() -> Rect2:
		var far := foot_z
		if is_finite(hole_end):
			far = clampf(hole_end, minf(foot_z, top_z), maxf(foot_z, top_z))
		return Rect2(x0, minf(far, top_z), x1 - x0, absf(top_z - far))


class FurnitureSpec:
	var furniture_id: String
	var level: int
	var center: Vector3
	var size: Vector3


class HouseLayout:
	var house_seed: int
	var half_x: float
	var half_z: float
	var floors: int
	## Giro de la casa (grados, alrededor de y), para quien la construye.
	var yaw_degrees: float
	var hall_x0: float
	var hall_x1: float
	var walls: Array[Wall] = []
	var rooms: Array[RoomSpec] = []
	var portals: Array[PortalSpec] = []
	var windows: Array[WindowSpec] = []
	var stairs: Array[StairSpec] = []
	var furniture: Array[FurnitureSpec] = []
	## Puerta de entrada del pasillo (marco local, en el suelo).
	var front_door: Vector3
	## JUG-100 (D288): estilo y aspecto, para HouseBuilder. Con los valores por defecto la casa es la
	## de laboratorio de siempre (techo plano, sin zócalo, colores fijos).
	var style: String = "lab"
	## Zócalo: el suelo de la planta baja queda a esta altura sobre el terreno (con escalones fuera).
	var floor_raise: float = 0.0
	## "flat" (losa), "hip" (cuatro aguas) o "gable" (dos aguas).
	var roof_kind: String = "flat"
	var roof_pitch_degrees: float = 30.0
	var roof_overhang: float = 0.5
	## Cuerpo principal bajo el tejado (x, z, ancho, fondo; líneas medias de las paredes).
	var main_rect: Rect2
	## Anexo con tejado de una agua (veranda), o vacío.
	var annex_rect: Rect2
	## JUG-173 (D378): casa en L: el ala (con tejado a dos aguas perpendicular, cumbrera a lo largo de z) y la
	## terraza abierta del rincón (sobre el zócalo, sin paredes); `terrace_entry`, dónde van sus escalones
	## (borde sur de la terraza, en el suelo). Vacíos si no es en L.
	var wing_rect: Rect2
	var terrace_rect: Rect2
	var terrace_entry: Vector3 = Vector3.INF
	var annex_wall_height: float = 0.0
	var wall_color: Color = Color(0.78, 0.74, 0.66)
	## Color de la veranda (madera pintada o encalada).
	var annex_color: Color = Color(0.78, 0.74, 0.66)
	var trim_color: Color = Color.WHITE
	var roof_color: Color = Color(0.48, 0.27, 0.22)
	## JUG-173 (D379): dibujo del tejado (SurfacePatterns, p. ej. "thatch" en la jata de paja), o liso.
	var roof_pattern: String = ""
	## JUG-306: superficie (HouseSurfaces) de la fachada, la veranda y el tejado; vacía, color liso.
	var wall_surface: String = ""
	var annex_surface: String = ""
	var roof_surface: String = ""
	var plinth_color: Color = Color(0.5, 0.5, 0.48)
	var shutters: bool = false
	## Chimenea (marco local, en planta), o INF.
	var chimney: Vector2 = Vector2.INF
	## Paredes de fachada de este estilo (las demás son tabiques o madera: se atraviesan).
	var masonry_walls: Array[String] = ["S", "N", "W", "E"]
	## JUG-101: estado ("", "damaged" o "ruined").
	var damage: String = ""
	## IDs de ventanas y brechas con hollín encima (HouseDamage).
	var soot: Array[String] = []
	## JUG-102 (D292): estado de cada ventana de fachada: "broken" (sin vidrio), "empty" (sin marco);
	## las que no están, intactas (con vidrio).
	var window_states: Dictionary = {}
	## JUG-102: puertas arrancadas que quedan tiradas en el suelo (solo dibujo).
	var fallen_doors: Array[String] = []
	## JUG-102: agujeros del tejado: (faldón 0 o 1, u a lo largo del alero, v hacia la cumbrera,
	## medio tamaño en fracción del faldón).
	var roof_holes: Array[Vector4] = []

	## JUG-102: alto de las paredes de la última planta (la caseta de la bodega), si no es el de siempre.
	var top_wall_height: float = 0.0
	## JUG-308: forma de la entrada de la bodega (null en los demás edificios).
	var cellar: CellarSpec

	func wall_height(level: int) -> float:
		if top_wall_height > 0.0 and level == floors - 1:
			return top_wall_height
		return TOP_WALL_HEIGHT if level == floors - 1 else LOWER_WALL_HEIGHT

	## Alto del borde de arriba de las paredes de la última planta, desde el suelo de la baja.
	func top_height() -> float:
		return (floors - 1) * FLOOR_HEIGHT + wall_height(floors - 1)

	func describe() -> String:
		var per_level: Array[String] = []
		for level in floors:
			var count := 0
			for room in rooms:
				count += 1 if room.level == level and not room.is_hall else 0
			per_level.append(str(count))
		var closed := 0
		for portal in portals:
			closed += 1 if portal.closed else 0
		return "semilla %d: %.1f × %.1f m, %d planta(s), habitaciones por planta %s más el pasillo, %d puertas (%d cerradas), %d ventanas, giro %d°" % [
			house_seed, 2 * half_x, 2 * half_z, floors, "/".join(per_level), portals.size(), closed, windows.size(),
			roundi(yaw_degrees)]


var _rng := RandomNumberGenerator.new()
var _layout: HouseLayout


## La casa de `house_seed` (siempre la misma para la misma semilla).
static func generate(house_seed: int) -> HouseLayout:
	var generator := HouseGenerator.new()
	return generator._generate(house_seed)


func _generate(house_seed: int) -> HouseLayout:
	_rng.seed = house_seed
	for attempt in MAX_ATTEMPTS:
		var layout := _try_layout(house_seed)
		if layout != null:
			return layout
	push_error("HouseGenerator: la semilla %d no da una casa válida en %d intentos" % [house_seed, MAX_ATTEMPTS])
	return null


func _snap(value: float) -> float:
	return snappedf(value, GRID)


func _range(range_value: Vector2) -> float:
	return _snap(_rng.randf_range(range_value.x, range_value.y))


func _try_layout(house_seed: int) -> HouseLayout:
	_layout = HouseLayout.new()
	var layout := _layout
	layout.house_seed = house_seed
	var roll := _rng.randf()
	layout.floors = 1 if roll < 0.2 else (2 if roll < 0.75 else 3)
	layout.half_x = _range(HALF_X_RANGE)
	layout.half_z = _range(HALF_Z_RANGE)
	layout.yaw_degrees = 90.0 * _rng.randi_range(0, 3)
	var hall_width := HALL_WIDTH_TWO_FLIGHTS if layout.floors == 3 else HALL_WIDTHS[_rng.randi_range(0, HALL_WIDTHS.size() - 1)]
	# Pasillo: centrado al azar, o pegado a un lado (habitaciones solo al otro).
	var placement := _rng.randf()
	var span := 2 * layout.half_x
	if placement < 0.2 and span - hall_width >= MIN_STRIP_WIDTH:
		layout.hall_x0 = -layout.half_x
		layout.hall_x1 = _snap(-layout.half_x + hall_width)
	elif placement < 0.4 and span - hall_width >= MIN_STRIP_WIDTH:
		layout.hall_x1 = layout.half_x
		layout.hall_x0 = _snap(layout.half_x - hall_width)
	else:
		var free := span - hall_width - 2 * MIN_STRIP_WIDTH
		if free < 0.0:
			return null
		layout.hall_x0 = _snap(-layout.half_x + MIN_STRIP_WIDTH + _rng.randf_range(0.0, free))
		layout.hall_x1 = layout.hall_x0 + hall_width
	if not _place_stairs():
		return null
	for level in layout.floors:
		if not _build_level(level):
			return null
	_add_furniture()
	return layout


## Tramos de escalera: el primero en una pared del pasillo al azar, sube hacia un extremo al azar;
## el segundo (tres plantas), en la otra pared.
func _place_stairs() -> bool:
	var layout := _layout
	var first_side := -1 if _rng.randf() < 0.5 else 1
	for level in layout.floors - 1:
		var side := first_side if level % 2 == 0 else -first_side
		var stair := StairSpec.new()
		stair.portal_id = "stairs_%d" % level
		stair.level = level
		stair.side = side
		var inner := WALL_THICKNESS * 0.5
		if side > 0:
			stair.x1 = layout.hall_x1 - inner
			stair.x0 = stair.x1 - STAIR_WIDTH
		else:
			stair.x0 = layout.hall_x0 + inner
			stair.x1 = stair.x0 + STAIR_WIDTH
		var lo := -layout.half_z + inner + STAIR_CLEAR
		var hi := layout.half_z - inner - STAIR_CLEAR - STAIR_RUN
		if hi < lo:
			return false
		var start := _snap(_rng.randf_range(lo, hi))
		var up_north := _rng.randf() < 0.5
		stair.foot_z = start if up_north else start + STAIR_RUN
		stair.top_z = start + STAIR_RUN if up_north else start
		layout.stairs.append(stair)
	return true


## Parte de pared en la que no puede haber puertas a esa planta del pasillo: junto a la escalera
## (abajo) y junto a su hueco (arriba), por cada tramo que toca esa planta y ese lado.
func _blocked_ranges(level: int, side: int) -> Array[Vector2]:
	var ranges: Array[Vector2] = []
	for stair in _layout.stairs:
		if stair.side == side and (stair.level == level or stair.level + 1 == level):
			var hole := stair.hole()
			ranges.append(Vector2(hole.position.y - HOLE_MARGIN, hole.end.y + HOLE_MARGIN))
	return ranges


func _build_level(level: int) -> bool:
	var layout := _layout
	var height := layout.wall_height(level)
	var base := level * FLOOR_HEIGHT
	var level_name := LEVEL_NAMES[level] if level < LEVEL_NAMES.size() else "planta %d" % level
	var hall := RoomSpec.new()
	hall.room_id = "L%d_hall" % level
	hall.display_name = "%s (%s)" % ["pasillo" if level == 0 else "rellano", level_name]
	hall.level = level
	hall.rect = Rect2(layout.hall_x0, -layout.half_z, layout.hall_x1 - layout.hall_x0, 2 * layout.half_z)
	hall.height = height
	hall.is_hall = true
	layout.rooms.append(hall)
	var walls := {}
	var outer_x := layout.half_x + WALL_THICKNESS * 0.5
	var inner_z := layout.half_z - WALL_THICKNESS * 0.5
	walls["S"] = _wall("S", level, true, -layout.half_z, -outer_x, outer_x, height)
	walls["N"] = _wall("N", level, true, layout.half_z, -outer_x, outer_x, height)
	walls["W"] = _wall("W", level, false, -layout.half_x, -inner_z, inner_z, height)
	walls["E"] = _wall("E", level, false, layout.half_x, -inner_z, inner_z, height)
	var strips: Array[Dictionary] = []
	if layout.hall_x0 > -layout.half_x + 0.01:
		strips.append({"side": -1, "x0": -layout.half_x, "x1": layout.hall_x0, "hall_wall": "HW", "outer": "W"})
		walls["HW"] = _wall("HW", level, false, layout.hall_x0, -inner_z, inner_z, height)
	if layout.hall_x1 < layout.half_x - 0.01:
		strips.append({"side": 1, "x0": layout.hall_x1, "x1": layout.half_x, "hall_wall": "HE", "outer": "E"})
		walls["HE"] = _wall("HE", level, false, layout.hall_x1, -inner_z, inner_z, height)
	var door_rooms: Array[RoomSpec] = []
	for strip: Dictionary in strips:
		var side: int = strip["side"]
		var cuts := _cuts()
		if cuts.is_empty():
			return false
		var strip_rooms: Array[RoomSpec] = []
		var reached: Array[bool] = []
		var tag := "w" if side < 0 else "e"
		var x0: float = strip["x0"]
		var x1: float = strip["x1"]
		var blocked := _blocked_ranges(level, side)
		for i in cuts.size() - 1:
			var room := RoomSpec.new()
			room.room_id = "L%d_%s%d" % [level, tag, i]
			room.display_name = "habitación %s%d (%s)" % ["oeste " if side < 0 else "este ", i + 1, level_name]
			room.level = level
			room.rect = Rect2(x0, cuts[i], x1 - x0, cuts[i + 1] - cuts[i])
			room.height = height
			layout.rooms.append(room)
			strip_rooms.append(room)
			# Puerta al pasillo, si cabe fuera de la escalera.
			var at := _free_spot(cuts[i], cuts[i + 1], DOOR_WIDTH, blocked)
			var hall_x := layout.hall_x0 if side < 0 else layout.hall_x1
			var has_door := not is_nan(at) and _rng.randf() < 0.9
			if has_door:
				_add_door(walls[strip["hall_wall"]], at, "%s_door" % room.room_id, Vector3(hall_x, base, at),
					Vector3(side, 0, 0))
			reached.append(has_door)
			# Ventanas a la calle (y una puerta a la calle, a veces, abajo).
			var outer_x_line := -layout.half_x if side < 0 else layout.half_x
			var out_at := _free_spot(cuts[i], cuts[i + 1], WINDOW_WIDTH, [] as Array[Vector2])
			if not is_nan(out_at):
				if level == 0 and not has_door and _rng.randf() < 0.3:
					_add_door(walls[strip["outer"]], out_at, "%s_outer" % room.room_id, Vector3(outer_x_line, base, out_at),
						Vector3(side, 0, 0))
					reached[i] = true
				elif _rng.randf() < 0.8:
					_add_window(walls[strip["outer"]], out_at, "%s_win" % room.room_id, Vector3(outer_x_line, base, out_at),
						Vector3(side, 0, 0))
			for end in [0, 1]:
				var last := i == (0 if end == 0 else cuts.size() - 2)
				if last and _rng.randf() < 0.6:
					var wall_key := "S" if end == 0 else "N"
					var end_at := _free_spot(x0, x1, WINDOW_WIDTH, [] as Array[Vector2])
					if not is_nan(end_at):
						var z_line := -layout.half_z if end == 0 else layout.half_z
						_add_window(walls[wall_key], end_at, "%s_win_%s" % [room.room_id, wall_key.to_lower()],
							Vector3(end_at, base, z_line), Vector3(0, 0, -1 if end == 0 else 1))
		# Paredes entre vecinas, con puerta si hace falta llegar por la vecina (o a veces sin más).
		var wall_from := x0 + WALL_THICKNESS * 0.5 if side < 0 else x0 + WALL_THICKNESS * 0.5
		var wall_to := x1 - WALL_THICKNESS * 0.5
		for i in range(1, cuts.size() - 1):
			var cross := _wall("X%s%d" % [tag, i], level, true, cuts[i], wall_from, wall_to, height)
			walls[cross.key] = cross
		# Las que no llegan al pasillo, por una vecina que sí (repetido hasta que no cambie).
		var changed := true
		while changed:
			changed = false
			for i in strip_rooms.size():
				if reached[i]:
					continue
				for j: int in [i - 1, i + 1]:
					if j < 0 or j >= strip_rooms.size() or not reached[j]:
						continue
					var cut := maxi(i, j)
					var at := _free_spot(wall_from, wall_to, DOOR_WIDTH, [] as Array[Vector2])
					if is_nan(at):
						continue
					_add_door(walls["X%s%d" % [tag, cut]], at, "%s_%s" % [strip_rooms[j].room_id, strip_rooms[i].room_id],
						Vector3(at, base, cuts[cut]), Vector3(0, 0, 1))
					reached[i] = true
					changed = true
					break
		if reached.has(false):
			return false
		# A veces, además, una puerta entre dos vecinas que ya llegan.
		if strip_rooms.size() > 1 and _rng.randf() < 0.3:
			var cut := _rng.randi_range(1, strip_rooms.size() - 1)
			var key: String = "X%s%d" % [tag, cut]
			if (walls[key] as Wall).holes.is_empty():
				var at := _free_spot(wall_from, wall_to, DOOR_WIDTH, [] as Array[Vector2])
				if not is_nan(at):
					_add_door(walls[key], at, "%s_%s" % [strip_rooms[cut - 1].room_id, strip_rooms[cut].room_id],
						Vector3(at, base, cuts[cut]), Vector3(0, 0, 1))
		door_rooms.append_array(strip_rooms)
	# Extremos del pasillo: abajo, la puerta de entrada (sur) y a veces la trasera (norte); arriba,
	# ventanas a veces. Fuera de la escalera (pie o llegada) y de su barandilla.
	var hall_free := _hall_free_range(level)
	for end in [0, 1]:
		var wall_key := "S" if end == 0 else "N"
		var z_line := -layout.half_z if end == 0 else layout.half_z
		var normal := Vector3(0, 0, -1 if end == 0 else 1)
		var at := _spot_between(hall_free.x, hall_free.y, DOOR_WIDTH, END_DOOR_MARGIN)
		if is_nan(at):
			if level == 0 and end == 0:
				return false
			continue
		if level == 0 and end == 0:
			_add_door(walls[wall_key], at, "front", Vector3(at, 0, z_line), normal)
			layout.front_door = Vector3(at, 0, z_line)
		elif level == 0 and _rng.randf() < 0.5:
			_add_door(walls[wall_key], at, "back", Vector3(at, 0, z_line), normal, _rng.randf() < 0.7)
		elif level > 0 and _rng.randf() < 0.5:
			_add_window(walls[wall_key], at, "L%d_hall_win_%s" % [level, wall_key.to_lower()], Vector3(at, base, z_line), normal)
	for key: String in walls:
		var wall: Wall = walls[key]
		wall.holes.sort_custom(func(a: Hole, b: Hole) -> bool: return a.at < b.at)
		layout.walls.append(wall)
	return true


## Tramo del ancho del pasillo libre de escaleras en la planta `level` (para las puertas de los
## extremos), de cara a cara: sin la franja de la escalera que sube desde aquí ni la del hueco que
## llega (con su barandilla).
func _hall_free_range(level: int) -> Vector2:
	var x0 := _layout.hall_x0 + WALL_THICKNESS * 0.5
	var x1 := _layout.hall_x1 - WALL_THICKNESS * 0.5
	for stair in _layout.stairs:
		if stair.level == level or stair.level + 1 == level:
			if stair.side > 0:
				x1 = minf(x1, stair.x0 - RAIL_THICKNESS)
			else:
				x0 = maxf(x0, stair.x1 + RAIL_THICKNESS)
	return Vector2(x0, x1)


## Cortes de una franja de habitaciones a lo largo de z (de −half_z a half_z), 1 a 3 habitaciones
## de MIN_ROOM_LENGTH o más.
func _cuts() -> Array[float]:
	var length := 2 * _layout.half_z
	var most := mini(3, floori(length / MIN_ROOM_LENGTH))
	var count := _rng.randi_range(1, maxi(1, most))
	var cuts: Array[float] = [-_layout.half_z]
	var left := length
	for i in range(count - 1):
		var rooms_after := count - 1 - i
		var hi := left - rooms_after * MIN_ROOM_LENGTH
		var piece := _snap(_rng.randf_range(MIN_ROOM_LENGTH, hi))
		cuts.append(cuts.back() + piece)
		left -= piece
	cuts.append(_layout.half_z)
	return cuts


## Centro al azar para un hueco de `width` entre `from` y `to` (líneas medias de las paredes que lo
## cierran), con HOLE_MARGIN a cada esquina y fuera de `blocked`; NAN si no cabe.
func _free_spot(from: float, to: float, width: float, blocked: Array[Vector2]) -> float:
	var lo := from + WALL_THICKNESS * 0.5 + HOLE_MARGIN + width * 0.5
	var hi := to - WALL_THICKNESS * 0.5 - HOLE_MARGIN - width * 0.5
	var options: Array[float] = []
	var at := lo
	while at <= hi + 0.001:
		var free := true
		for range_value in blocked:
			free = free and (at + width * 0.5 <= range_value.x or at - width * 0.5 >= range_value.y)
		if free:
			options.append(at)
		at += GRID
	if options.is_empty():
		return NAN
	return options[_rng.randi_range(0, options.size() - 1)]


## Centro al azar para un hueco de `width` entre las caras `lo_face` y `hi_face`, con `margin` a
## cada una; NAN si no cabe.
func _spot_between(lo_face: float, hi_face: float, width: float, margin: float) -> float:
	var lo := lo_face + margin + width * 0.5
	var hi := hi_face - margin - width * 0.5
	if hi < lo:
		return NAN
	return _snap(_rng.randf_range(lo, hi)) if hi - lo >= GRID else (lo + hi) * 0.5


func _wall(key: String, level: int, along_x: bool, line: float, from: float, to: float, height: float) -> Wall:
	var wall := Wall.new()
	wall.key = key
	wall.level = level
	wall.along_x = along_x
	wall.line = line
	wall.from = from
	wall.to = to
	wall.height = height
	return wall


func _hole(wall: Wall, at: float, width: float, bottom: float, top: float) -> void:
	var hole := Hole.new()
	hole.at = at
	hole.width = width
	hole.bottom = bottom
	hole.top = top
	wall.holes.append(hole)


func _add_door(wall: Wall, at: float, portal_id: String, center: Vector3, normal: Vector3, closed: bool = false) -> void:
	_hole(wall, at, DOOR_WIDTH, 0.0, DOOR_HEIGHT)
	var portal := PortalSpec.new()
	portal.portal_id = portal_id
	# Interiores: hueco abierto o puerta (a veces cerrada); `closed` fuerza la cerrada.
	var door := closed or (portal_id != "front" and _rng.randf() < 0.3)
	portal.kind = Building.PortalKind.DOOR if door else Building.PortalKind.OPENING
	portal.closed = door
	portal.center = center
	portal.normal = normal
	_layout.portals.append(portal)


func _add_window(wall: Wall, at: float, window_id: String, center: Vector3, normal: Vector3) -> void:
	_hole(wall, at, WINDOW_WIDTH, WINDOW_SILL, WINDOW_TOP)
	var window := WindowSpec.new()
	window.window_id = window_id
	window.center = center
	window.normal = normal
	_layout.windows.append(window)


## Muebles: en algunas habitaciones (no en el pasillo) una mesa o un armario, contra una pared
## (no deja huecos estrechos detrás), con FURNITURE_PASSAGE de paso libre delante, a
## FURNITURE_DOOR_CLEARANCE o más de cada puerta de la planta y, el armario, lejos de las ventanas.
## Con el radio del navmesh (0,4 m) un paso de menos de ~0,9 m partía la habitación en dos.
func _add_furniture() -> void:
	var serial := 0
	for room in _layout.rooms:
		if room.is_hall or _rng.randf() < 0.45:
			continue
		var table := _rng.randf() < 0.6
		# Largo a lo largo de la pared, fondo y alto.
		var length := 1.2 if table else 1.0
		var depth := 0.7 if table else 0.6
		var height := 0.75 if table else 1.9
		var x0 := room.rect.position.x + WALL_THICKNESS * 0.5
		var x1 := room.rect.end.x - WALL_THICKNESS * 0.5
		var z0 := room.rect.position.y + WALL_THICKNESS * 0.5
		var z1 := room.rect.end.y - WALL_THICKNESS * 0.5
		var first_side := _rng.randi_range(0, 3)
		for attempt in 4:
			var side := (first_side + attempt) % 4
			var along_x := side < 2
			var span := Vector2(x0, x1) if along_x else Vector2(z0, z1)
			var across := (z1 - z0) if along_x else (x1 - x0)
			if span.y - span.x < length + 2 * FURNITURE_END_MARGIN or across - depth - FURNITURE_WALL_GAP < FURNITURE_PASSAGE:
				continue
			var at := _rng.randf_range(span.x + FURNITURE_END_MARGIN + length * 0.5, span.y - FURNITURE_END_MARGIN - length * 0.5)
			var offset := FURNITURE_WALL_GAP + depth * 0.5
			var center: Vector3
			var size: Vector3
			match side:
				0: center = Vector3(at, 0, z0 + offset)
				1: center = Vector3(at, 0, z1 - offset)
				2: center = Vector3(x0 + offset, 0, at)
				_: center = Vector3(x1 - offset, 0, at)
			size = Vector3(length, height, depth) if along_x else Vector3(depth, height, length)
			center.y = room.level * FLOOR_HEIGHT
			if not _furniture_clear(center, table):
				continue
			var furniture := FurnitureSpec.new()
			serial += 1
			furniture.furniture_id = "F%02d" % serial
			furniture.level = room.level
			furniture.center = center
			furniture.size = size
			_layout.furniture.append(furniture)
			break


## Lejos de las puertas de la planta de `center` y, si no es una mesa, de sus ventanas.
func _furniture_clear(center: Vector3, table: bool) -> bool:
	for portal in _layout.portals:
		if absf(portal.center.y - center.y) < 1.0 \
				and Vector2(portal.center.x - center.x, portal.center.z - center.z).length() < FURNITURE_DOOR_CLEARANCE:
			return false
	if not table:
		for window in _layout.windows:
			if absf(window.center.y - center.y) < 1.0 \
					and Vector2(window.center.x - center.x, window.center.z - center.z).length() < FURNITURE_WINDOW_CLEARANCE:
				return false
	return true


## Sitio libre en `wall` entre `from` y `to` para un hueco de `width`, lejos de los que ya tiene.
func _spot_on(wall: Wall, from: float, to: float, width: float) -> float:
	var blocked: Array[Vector2] = []
	for hole in wall.holes:
		blocked.append(Vector2(hole.at - hole.width * 0.5 - HOLE_GAP, hole.at + hole.width * 0.5 + HOLE_GAP))
	return _free_spot(maxf(from, wall.from), minf(to, wall.to), width, blocked)


## ¿Choca una caja de `size` en `center` con un mueble ya puesto (con FURNITURE_PASSAGE de holgura)?
## Con `level` ≥ 0 solo cuentan los de esa planta.
func _overlaps_furniture(center: Vector3, size: Vector3, level: int = -1) -> bool:
	var mine := Rect2(center.x - size.x * 0.5, center.z - size.z * 0.5, size.x, size.z).grow(FURNITURE_PASSAGE * 0.5)
	for other in _layout.furniture:
		if level >= 0 and other.level != level:
			continue
		var theirs := Rect2(other.center.x - other.size.x * 0.5, other.center.z - other.size.z * 0.5, other.size.x, other.size.z)
		if mine.intersects(theirs.grow(FURNITURE_PASSAGE * 0.5)):
			return true
	return false
