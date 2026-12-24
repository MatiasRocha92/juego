class_name CellarGenerator
extends HouseGenerator

## JUG-101 (D290), JUG-102 (D291): bodega enterrada (погріб, pogreb) por semilla (doc 19 §4). Es el
## sótano típico del campo ucraniano: una bóveda de ladrillo bajo tierra a la que se baja por una
## escalera desde una caseta de entrada con tejado a dos aguas; encima de la bóveda, tierra a ras del
## suelo con un respiradero. En la guerra hace de refugio. Es un edificio con dos plantas:
## - planta 0: la bóveda (estantes, barriles), una planta por debajo del terreno;
## - planta 1: la caseta (la puerta y el arranque de la escalera), a ras del suelo; el resto de esa
##   planta es la tierra sobre la bóveda, por la que se puede andar.
## La IA la despeja bajando por la escalera, como en una casa de dos plantas. La base del edificio
## (`MapObject.y`) es el suelo de la bóveda.
## Medidas (JUG-169, D366): la escalera es más empinada que la de las casas (CELLAR_STAIR_RUN: unos 40°,
## dentro de los 45° que acepta la navegación), y la caseta solo cubre el rellano y el primer tramo (lo
## que no tiene altura de paso bajo la tierra): una entrada angosta y baja, de unos 1,9 × 3,6 m, con
## tejado bajo; más abajo, la escalera sigue bajo la tierra. La bóveda, de unos 3,3 × 6 m por dentro.
## Marco local como HouseGenerator: la caseta y su puerta en el lado sur (−z), contra la pared oeste.

const HALF_X_RANGE_CELLAR: Vector2 = Vector2(1.75, 2.0)
const HALF_Z_RANGE_CELLAR: Vector2 = Vector2(3.0, 3.4)
## Sitio libre en lo alto de la escalera (rellano de la caseta) y mínimo al pie (m).
const TOP_CLEAR: float = 1.0
const FOOT_CLEAR: float = 1.2
## Largo de la escalera de la bodega (sube FLOOR_HEIGHT): unos 40°.
const CELLAR_STAIR_RUN: float = 3.6
## Altura libre que necesita quien baja (m): hasta donde la tierra de encima deja menos, va la caseta.
const HEADROOM: float = 2.0
## Ancho de la caseta, entre los ejes de sus paredes (m).
const HUT_WIDTH: float = 1.7
const HUT_WALL_HEIGHT: float = 2.25
const HUT_ROOF_PITCH: float = 16.0
const SHELF_DEPTH: float = 0.4
const SHELF_HEIGHT: float = 1.6
const BARRELS_SIZE: Vector3 = Vector3(1.0, 0.9, 0.6)
const VENT_SIZE: Vector3 = Vector3(0.25, 0.8, 0.25)
const BRICK: Color = Color(0.55, 0.3, 0.22)
const WHITEWASH: Color = Color(0.86, 0.85, 0.8)
const TIN_ROOF: Color = Color(0.45, 0.47, 0.48)
const BOARD_ROOF: Color = Color(0.36, 0.3, 0.24)


static func create(cellar_seed: int) -> HouseLayout:
	var generator := CellarGenerator.new()
	return generator._generate(cellar_seed)


func _try_layout(cellar_seed: int) -> HouseLayout:
	_layout = HouseLayout.new()
	var layout := _layout
	layout.house_seed = cellar_seed
	layout.style = "cellar"
	layout.floors = 2
	layout.top_wall_height = HUT_WALL_HEIGHT
	layout.roof_kind = "gable"
	layout.roof_pitch_degrees = HUT_ROOF_PITCH
	layout.roof_overhang = 0.15
	layout.chimney = Vector2.INF
	layout.half_x = _range(HALF_X_RANGE_CELLAR)
	layout.half_z = _range(HALF_Z_RANGE_CELLAR)
	layout.wall_color = BRICK if _rng.randf() < 0.6 else WHITEWASH
	layout.trim_color = layout.wall_color
	layout.plinth_color = layout.wall_color.darkened(0.2)
	layout.roof_color = TIN_ROOF if _rng.randf() < 0.5 else BOARD_ROOF
	layout.masonry_walls = ["S", "N", "W", "E"] as Array[String]
	var hx := layout.half_x
	var hz := layout.half_z
	var half_t := WALL_THICKNESS * 0.5
	var outer_x := hx + half_t
	var inner_z := hz - half_t
	# La escalera contra la pared oeste: arriba (en la caseta) al sur, el pie hacia el fondo.
	var stair := StairSpec.new()
	stair.portal_id = "stairs_0"
	stair.level = 0
	stair.side = -1
	stair.x0 = -hx + half_t
	stair.x1 = stair.x0 + STAIR_WIDTH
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
	# La caseta tapa el rellano y el tramo de escalera sin altura de paso bajo la tierra: a `d` m del
	# borde de arriba, el peldaño está FLOOR_HEIGHT·d/largo más abajo; bajo el forjado queda libre eso
	# menos su espesor. Desde ahí, el forjado tapa la escalera (el hueco se recorta hasta la caseta).
	var hut_x1 := -hx + HUT_WIDTH
	var covered := (HEADROOM + SLAB_THICKNESS) * CELLAR_STAIR_RUN / FLOOR_HEIGHT
	var hut_z1 := _snap(stair.top_z + covered + half_t)
	stair.hole_end = hut_z1 - half_t
	var hut := Rect2(-hx, -hz, HUT_WIDTH, hut_z1 + hz)
	layout.main_rect = hut
	var south := _wall("S", 1, true, -hz, -outer_x, hut_x1 + half_t, HUT_WALL_HEIGHT)
	layout.walls.append_array([
		south, _wall("N", 1, true, hut_z1, -outer_x, hut_x1 + half_t, HUT_WALL_HEIGHT),
		_wall("W", 1, false, -hx, -hz + half_t, hut_z1 - half_t, HUT_WALL_HEIGHT),
		_wall("E", 1, false, hut_x1, -hz + half_t, hut_z1 - half_t, HUT_WALL_HEIGHT),
	] as Array[Wall])
	layout.rooms.append(_room_spec("L1_entry", "entrada de la bodega", 1, hut, HUT_WALL_HEIGHT))
	var door_x := _snap(-hx + HUT_WIDTH * 0.5)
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
		_furniture("Barrels", 0, Vector3(_snap(_rng.randf_range(0.25, hx - 0.8)), 0, inner_z - FURNITURE_WALL_GAP - BARRELS_SIZE.z * 0.5),
			BARRELS_SIZE)
	# Respiradero en la tierra de encima, hacia el fondo.
	_furniture("Vent", 1, Vector3(_snap(_rng.randf_range(0.3, hx - 0.5)), 0, _snap(inner_z - 1.0)), VENT_SIZE)
	return layout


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
