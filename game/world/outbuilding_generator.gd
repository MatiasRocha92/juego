class_name OutbuildingGenerator
extends HouseGenerator

## JUG-170 (D367): edificios chicos del patio por semilla (doc 19): la cocina de verano (літня кухня) y
## el cobertizo (сарай). Son edificios como las casas (HouseLayout → HouseBuilder): se entra, la IA los
## despeja y se rompen con el grafo estructural (StructureService), con sus paredes, tejado, puerta y
## ventanas. Una planta y una sola habitación. La huella no pasa de la de la definición del catálogo
## (para que la parcela los acomode igual). Variantes por semilla:
## - cocina de verano: encalada, enlucida amarilla, ladrillo rojo o silicocalcáreo; tejado a dos aguas
##   de pizarra o chapa; chimenea del horno (pich) en un extremo; puerta a la izquierda, al medio o a la
##   derecha del frente; 1 o 2 ventanas (frente y costado) y a veces una atrás; horno y a veces mesa;
## - cobertizo: tablas grises o pardas (paredes ligeras: se rompen y se atraviesan con más facilidad) o
##   de ladrillo; tejado a dos aguas bajo o plano (de tela asfáltica); portón cerrado o abierto; a veces
##   un ventanuco; leña apilada y cajones adentro.
## Marco local como HouseGenerator: la puerta en el frente sur (−z).

const KITCHEN_HALF_X: Vector2 = Vector2(1.375, 1.625)
const KITCHEN_HALF_Z: Vector2 = Vector2(1.625, 1.875)
const SHED_HALF_X: Vector2 = Vector2(1.25, 1.375)
const SHED_HALF_Z: Vector2 = Vector2(1.625, 1.875)
const KITCHEN_WALL_HEIGHT: float = 2.4
const SHED_WALL_HEIGHT: float = 2.2
const KITCHEN_PITCH: Vector2 = Vector2(24.0, 34.0)
const SHED_PITCH: Vector2 = Vector2(14.0, 22.0)
const KITCHEN_STOVE: Vector3 = Vector3(1.1, 1.5, 1.0)
const WOODPILE: Vector3 = Vector3(0.6, 1.3, 1.8)
const CRATES: Vector3 = Vector3(0.8, 0.7, 0.8)

const KITCHEN_PALETTES: Array[Dictionary] = [
	{"surface": "limewash", "wall": Color(0.93, 0.92, 0.87), "trim": Color(0.25, 0.42, 0.68), "plinth": Color(0.3, 0.38, 0.55)},
	{"surface": "plaster", "wall": Color(0.88, 0.8, 0.55), "trim": Color(0.3, 0.52, 0.34), "plinth": Color(0.4, 0.36, 0.33)},
	{"surface": "brick", "wall": Color(0.6, 0.3, 0.22), "trim": Color(0.93, 0.93, 0.9), "plinth": Color(0.35, 0.3, 0.28)},
	{"surface": "brick", "wall": Color(0.85, 0.84, 0.8), "trim": Color(0.55, 0.3, 0.25), "plinth": Color(0.45, 0.45, 0.44)},
]
const KITCHEN_ROOFS: Array[Color] = [Color(0.58, 0.6, 0.57), Color(0.44, 0.46, 0.45), Color(0.24, 0.42, 0.3), Color(0.5, 0.22, 0.17)]
## Tablas: gris de madera vieja, parda, verde gastada; ladrillo.
const SHED_WOODS: Array[Color] = [Color(0.48, 0.45, 0.4), Color(0.42, 0.33, 0.24), Color(0.36, 0.42, 0.34)]
const SHED_BRICK: Color = Color(0.58, 0.36, 0.28)
const SHED_ROOFS: Array[Color] = [Color(0.25, 0.25, 0.26), Color(0.5, 0.52, 0.52), Color(0.44, 0.24, 0.18)]

var _style: String = "summer_kitchen"


## El edificio `style` ("summer_kitchen" o "shed") de `outbuilding_seed` (siempre el mismo).
static func create(outbuilding_seed: int, style: String) -> HouseLayout:
	var generator := OutbuildingGenerator.new()
	generator._style = style if style == "shed" else "summer_kitchen"
	return generator._generate(outbuilding_seed)


## Estilos que hace este generador.
static func handles(style: String) -> bool:
	return style == "summer_kitchen" or style == "shed"


func _try_layout(outbuilding_seed: int) -> HouseLayout:
	_layout = HouseLayout.new()
	var layout := _layout
	layout.house_seed = outbuilding_seed
	layout.style = _style
	layout.floors = 1
	var kitchen := _style == "summer_kitchen"
	layout.half_x = _range(KITCHEN_HALF_X if kitchen else SHED_HALF_X)
	layout.half_z = _range(KITCHEN_HALF_Z if kitchen else SHED_HALF_Z)
	layout.top_wall_height = KITCHEN_WALL_HEIGHT if kitchen else SHED_WALL_HEIGHT
	layout.roof_overhang = 0.3 if kitchen else 0.2
	var wooden := false
	if kitchen:
		var palette: Dictionary = KITCHEN_PALETTES[_rng.randi_range(0, KITCHEN_PALETTES.size() - 1)]
		layout.wall_color = palette["wall"]
		layout.wall_surface = palette["surface"]
		layout.trim_color = palette["trim"]
		layout.plinth_color = palette["plinth"]
		layout.roof_color = KITCHEN_ROOFS[_rng.randi_range(0, KITCHEN_ROOFS.size() - 1)]
		layout.roof_kind = "gable"
		layout.roof_pitch_degrees = roundf(_rng.randf_range(KITCHEN_PITCH.x, KITCHEN_PITCH.y))
		layout.floor_raise = 0.2
		layout.shutters = _rng.randf() < 0.3
	else:
		wooden = _rng.randf() < 0.7
		layout.wall_color = SHED_WOODS[_rng.randi_range(0, SHED_WOODS.size() - 1)] if wooden else SHED_BRICK
		layout.wall_surface = "planks" if wooden else "brick"
		layout.trim_color = layout.wall_color.darkened(0.3)
		layout.plinth_color = layout.wall_color.darkened(0.35)
		layout.roof_color = SHED_ROOFS[_rng.randi_range(0, SHED_ROOFS.size() - 1)]
		# JUG-173 (D374): a una agua (lo más común en un sarai), a dos aguas bajo o plano.
		var roof_roll := _rng.randf()
		layout.roof_kind = "mono" if roof_roll < 0.45 else ("gable" if roof_roll < 0.8 else "flat")
		layout.roof_pitch_degrees = roundf(_rng.randf_range(SHED_PITCH.x, SHED_PITCH.y))
		layout.floor_raise = 0.05
	layout.annex_color = layout.wall_color
	layout.annex_surface = layout.wall_surface
	# JUG-306: rojos y verdes, chapa; grises, pizarra ondulada.
	layout.roof_surface = "metal" if layout.roof_color.s > 0.25 else "slate"
	var hx := layout.half_x
	var hz := layout.half_z
	layout.main_rect = Rect2(-hx, -hz, 2 * hx, 2 * hz)
	var half_t := WALL_THICKNESS * 0.5
	var outer_x := hx + half_t
	var inner_z := hz - half_t
	var height := layout.wall_height(0)
	var walls := {
		"S": _wall("S", 0, true, -hz, -outer_x, outer_x, height),
		"N": _wall("N", 0, true, hz, -outer_x, outer_x, height),
		"W": _wall("W", 0, false, -hx, -inner_z, inner_z, height),
		"E": _wall("E", 0, false, hx, -inner_z, inner_z, height),
	}
	# Las de tablas son paredes ligeras (tabique en el grafo); las demás, de mampostería.
	layout.masonry_walls = ([] as Array[String]) if wooden else (["S", "N", "W", "E"] as Array[String])
	var room := RoomSpec.new()
	room.room_id = "L0_kitchen" if kitchen else "L0_shed"
	room.display_name = "cocina de verano" if kitchen else "cobertizo"
	room.level = 0
	room.rect = Rect2(-hx, -hz, 2 * hx, 2 * hz)
	room.height = height
	room.is_hall = true
	layout.rooms.append(room)
	# Puerta al frente: a la izquierda, al medio o a la derecha.
	var span := hx - half_t - END_DOOR_MARGIN - DOOR_WIDTH * 0.5
	var choice := _rng.randi_range(-1, 1)
	var door_at := _snap(choice * span * 0.75)
	var closed := (not kitchen and _rng.randf() < 0.6) or (kitchen and _rng.randf() < 0.3)
	_add_door(walls["S"], door_at, "front", Vector3(door_at, 0, -hz), Vector3(0, 0, -1), closed)
	layout.front_door = Vector3(door_at, 0, -hz)
	# Ventanas.
	if kitchen:
		_window_on(walls["S"], -hx, hx, "L0_kitchen_win_s", -hz, Vector3(0, 0, -1))
		var side := "E" if _rng.randf() < 0.5 else "W"
		_window_on(walls[side], -hz, hz, "L0_kitchen_win_" + side.to_lower(), hx if side == "E" else -hx,
			Vector3(1, 0, 0) if side == "E" else Vector3(-1, 0, 0))
		if _rng.randf() < 0.35:
			_window_on(walls["N"], -hx, hx, "L0_kitchen_win_n", hz, Vector3(0, 0, 1))
	elif _rng.randf() < 0.35:
		var side := "E" if _rng.randf() < 0.5 else "W"
		_window_on(walls[side], -hz, hz, "L0_shed_win", hx if side == "E" else -hx, Vector3(1, 0, 0) if side == "E" else Vector3(-1, 0, 0))
	for key: String in walls:
		var wall: Wall = walls[key]
		wall.holes.sort_custom(func(a: Hole, b: Hole) -> bool: return a.at < b.at)
		layout.walls.append(wall)
	# Adentro, contra el fondo (lejos de la puerta): horno y chimenea en la cocina; leña y cajones en el
	# cobertizo. Con paso libre delante.
	var inset := half_t + FURNITURE_WALL_GAP
	var left := _rng.randf() < 0.5
	if kitchen:
		var x := (-hx + inset + KITCHEN_STOVE.x * 0.5) if left else (hx - inset - KITCHEN_STOVE.x * 0.5)
		var z := hz - inset - KITCHEN_STOVE.z * 0.5
		_furniture("Stove", Vector3(x, 0, z), KITCHEN_STOVE)
		layout.chimney = Vector2(_snap(x), _snap(z - 0.2))
		if _rng.randf() < 0.6:
			_furniture("Table", Vector3(-x * 0.6, 0, hz - inset - 0.35), Vector3(1.0, 0.75, 0.7))
	else:
		var x := (-hx + inset + WOODPILE.x * 0.5) if left else (hx - inset - WOODPILE.x * 0.5)
		_furniture("Woodpile", Vector3(x, 0, hz - inset - WOODPILE.z * 0.5), WOODPILE)
		if _rng.randf() < 0.6:
			_furniture("Crates", Vector3(-x, 0, hz - inset - CRATES.z * 0.5), CRATES)
	return layout


func _furniture(furniture_id: String, center: Vector3, size: Vector3) -> void:
	var furniture := FurnitureSpec.new()
	furniture.furniture_id = furniture_id
	furniture.level = 0
	furniture.center = center
	furniture.size = size
	_layout.furniture.append(furniture)


func _window_on(wall: Wall, from: float, to: float, window_id: String, line: float, normal: Vector3) -> void:
	var at := _spot_on(wall, from, to, WINDOW_WIDTH)
	if is_nan(at):
		return
	var center := Vector3(at, 0, line) if wall.along_x else Vector3(line, 0, at)
	_add_window(wall, at, window_id, center, normal)
