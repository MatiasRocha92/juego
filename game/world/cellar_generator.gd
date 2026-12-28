class_name CellarGenerator
extends HouseGenerator

## JUG-101 (D290), JUG-102 (D291): bodega enterrada (погріб, льох) por semilla (doc 19 §4). Es el sótano típico del campo
## ucraniano: una bóveda encalada bajo tierra a la que se baja por una escalera. En la guerra hace de refugio. Es un
## edificio con dos plantas:
## - planta 0: la bóveda (estantes, barriles), una planta por debajo del terreno;
## - planta 1: el cuello (la puerta y el arranque de la escalera), a ras del suelo; el resto de esa planta es la tierra
##   sobre la bóveda, por la que se puede andar.
## La IA la despeja bajando por la escalera, como en una casa de dos plantas. La base del edificio (`MapObject.y`) es el
## suelo de la bóveda.
## JUG-308 (D622): la entrada ya no es una caseta con tejado a dos aguas. Es un cuello del ancho de la escalera, con el
## techo que baja con ella hasta el suelo, o un frente con hombros que sostiene la tierra (CellarSpec dice las medidas y
## CellarEntrance las construye). La escalera (JUG-169, D366) tiene unos 40°, dentro de los 45° de la navegación.
## Marco local como HouseGenerator: el cuello y su puerta en el lado sur (−z), contra la pared oeste.

const HALF_X_RANGE_CELLAR: Vector2 = Vector2(1.9, 2.15)
const HALF_Z_RANGE_CELLAR: Vector2 = Vector2(3.0, 3.4)
## Sitio libre en lo alto de la escalera (rellano de la caseta) y mínimo al pie (m).
const TOP_CLEAR: float = 1.0
const FOOT_CLEAR: float = 1.2
## Largo de la escalera de la bodega (sube FLOOR_HEIGHT): unos 40°.
const CELLAR_STAIR_RUN: float = 3.6
## Altura libre que necesita quien baja (m): hasta donde la tierra de encima deja menos, va el cuello.
## JUG-308: con 2 m, el redondeo del navmesh (celdas de 0,25 m de alto) cortaba la escalera según la altura del terreno.
const HEADROOM: float = 2.3
## Ancho de la escalera, de pared a pared del cuello (m).
const NECK_STAIR_WIDTH: float = 1.25
## Alto libre bajo la parte llana del techo del cuello (m).
const NECK_CEILING: float = 2.2
## Lo que sigue llano el techo pasado el rellano (m).
const NECK_FLAT: float = 0.1
const FRONT_CHANCE: float = 0.35
const SHELF_DEPTH: float = 0.4
const SHELF_HEIGHT: float = 1.6
const BARRELS_SIZE: Vector3 = Vector3(0.8, 0.9, 0.6)
## Paso libre entre el pie de la escalera y los barriles (m): con menos, el navmesh parte la bóveda en dos.
const FOOT_PASSAGE: float = 0.9
## Aspecto del cuello: [superficie, color].
const WALLS: Array = [
	["brick", Color(0.56, 0.31, 0.23)], ["brick", Color(0.78, 0.76, 0.7)], ["limewash", Color(0.84, 0.83, 0.78)],
	["render", Color(0.6, 0.58, 0.53)],
]
## Techo del cuello: [superficie, color].
const ROOFS: Array = [
	["render", Color(0.52, 0.51, 0.48)], ["metal", Color(0.45, 0.47, 0.48)], ["slate", Color(0.55, 0.56, 0.55)],
	["planks", Color(0.36, 0.31, 0.25)],
]
const DOORS: Array[Color] = [Color(0.3, 0.42, 0.33), Color(0.32, 0.45, 0.55), Color(0.5, 0.26, 0.19), Color(0.5, 0.44, 0.36)]


static func create(cellar_seed: int) -> HouseLayout:
	var generator := CellarGenerator.new()
	return generator._generate(cellar_seed)


func _try_layout(cellar_seed: int) -> HouseLayout:
	_layout = HouseLayout.new()
	var layout := _layout
	layout.house_seed = cellar_seed
	layout.style = "cellar"
	layout.floors = 2
	layout.top_wall_height = NECK_CEILING
	layout.roof_kind = "neck"
	layout.chimney = Vector2.INF
	layout.half_x = _range(HALF_X_RANGE_CELLAR)
	layout.half_z = _range(HALF_Z_RANGE_CELLAR)
	var wall: Array = WALLS[_rng.randi_range(0, WALLS.size() - 1)]
	layout.wall_surface = wall[0]
	layout.wall_color = wall[1]
	layout.plinth_color = layout.wall_color.darkened(0.2)
	var cover: Array = ROOFS[_rng.randi_range(0, ROOFS.size() - 1)]
	layout.roof_surface = cover[0]
	layout.roof_color = cover[1]
	layout.trim_color = DOORS[_rng.randi_range(0, DOORS.size() - 1)]
	layout.masonry_walls = ["S", "N", "W", "E"] as Array[String]
	var hx := layout.half_x
	var hz := layout.half_z
	var half_t := WALL_THICKNESS * 0.5
	var outer_x := hx + half_t
	var inner_z := hz - half_t
	# La escalera contra la pared oeste: arriba (en el cuello) al sur, el pie hacia el fondo.
	var stair := StairSpec.new()
	stair.portal_id = "stairs_0"
	stair.level = 0
	stair.side = -1
	stair.x0 = -hx + half_t
	stair.x1 = stair.x0 + NECK_STAIR_WIDTH
	stair.top_z = -inner_z + TOP_CLEAR
	stair.foot_z = stair.top_z + CELLAR_STAIR_RUN
	if stair.foot_z + FOOT_CLEAR > inner_z:
		return null
	layout.stairs.append(stair)
	var vault_height := layout.wall_height(0)
	layout.walls.append_array([
		_wall("S", 0, true, -hz, -outer_x, outer_x, vault_height), _wall("N", 0, true, hz, -outer_x, outer_x, vault_height),
		_wall("W", 0, false, -hx, -inner_z, inner_z, vault_height), _wall("E", 0, false, hx, -inner_z, inner_z, vault_height),
	] as Array[Wall])
	layout.rooms.append(_room_spec("L0_cellar", "bodega", 0, Rect2(-hx, -hz, 2 * hx, 2 * hz), vault_height))
	# El cuello tapa el rellano y el tramo de escalera sin altura de paso bajo la tierra: a `d` m del borde de arriba, el
	# peldaño está FLOOR_HEIGHT·d/largo más abajo; bajo el forjado queda libre eso menos su espesor. Desde ahí, el forjado
	# tapa la escalera (el hueco se recorta).
	stair.hole_end = _snap(stair.top_z + (HEADROOM + SLAB_THICKNESS) * CELLAR_STAIR_RUN / FLOOR_HEIGHT)
	var neck_x1 := stair.x1 + half_t
	var neck := Rect2(-hx, -hz, neck_x1 + hx, stair.hole_end + hz)
	layout.main_rect = neck
	var south := _wall("S", 1, true, -hz, -outer_x, neck_x1 + half_t, NECK_CEILING)
	layout.walls.append(south)
	layout.rooms.append(_room_spec("L1_entry", "entrada de la bodega", 1, neck, NECK_CEILING))
	var door_x := stair.center_x()
	var center := Vector3(door_x, FLOOR_HEIGHT, -hz)
	_add_door(south, door_x, "front", center, Vector3(0, 0, -1), _rng.randf() < 0.5)
	layout.front_door = center
	# Estantes contra la pared este y barriles al fondo (lejos del pie de la escalera).
	var shelf_x := hx - half_t - FURNITURE_WALL_GAP - SHELF_DEPTH * 0.5
	var shelf_from := -inner_z + 0.3
	var shelf_to := inner_z - 1.1
	if _rng.randf() < 0.9:
		_furniture("Shelf1", 0, Vector3(shelf_x, 0, (shelf_from + shelf_to) * 0.5), Vector3(SHELF_DEPTH, SHELF_HEIGHT, shelf_to - shelf_from))
	if _rng.randf() < 0.8:
		_furniture("Barrels", 0, Vector3(_snap(_rng.randf_range(stair.x1 + FOOT_PASSAGE + BARRELS_SIZE.x * 0.5, hx - half_t - FURNITURE_WALL_GAP - BARRELS_SIZE.x * 0.5)), 0, inner_z - FURNITURE_WALL_GAP - BARRELS_SIZE.z * 0.5),
			BARRELS_SIZE)
	layout.cellar = _entrance_spec(stair, neck_x1 + half_t)
	return layout


func _entrance_spec(stair: StairSpec, neck_end_x: float) -> CellarSpec:
	var layout := _layout
	var half_t := WALL_THICKNESS * 0.5
	var spec := CellarSpec.new()
	spec.half = Vector2(layout.half_x, layout.half_z) + Vector2.ONE * half_t
	spec.front = _rng.randf() < FRONT_CHANCE
	spec.neck = Rect2(-spec.half.x, -spec.half.y, neck_end_x + spec.half.x, stair.hole_end + spec.half.y)
	spec.ceiling = NECK_CEILING
	spec.bend_z = stair.top_z + NECK_FLAT
	spec.end_z = stair.hole_end
	var styles: Array = ["flat", "gable", "flat", "arch"] if spec.front else ["slab", "gable", "arch", "slab"]
	spec.top_style = styles[_rng.randi_range(0, 3)]
	spec.mound_height = _range(Vector2(1.0, 1.2)) if spec.front else _range(Vector2(0.6, 0.85))
	spec.reach = 2.0 if spec.front else 1.15
	spec.vent = Vector2(_rng.randf_range(0.5, layout.half_x - 0.6), layout.half_z - _rng.randf_range(0.8, 1.6))
	return spec


func _room_spec(room_id: String, display_name: String, level: int, rect: Rect2, height: float) -> RoomSpec:
	var room := RoomSpec.new()
	room.room_id = room_id
	room.display_name = display_name
	room.level = level
	room.rect = rect
	room.height = height
	room.is_hall = true
	return room


func _furniture(furniture_id: String, level: int, center: Vector3, size: Vector3) -> void:
	var furniture := FurnitureSpec.new()
	furniture.furniture_id = furniture_id
	furniture.level = level
	furniture.center = center
	furniture.size = size
	_layout.furniture.append(furniture)
