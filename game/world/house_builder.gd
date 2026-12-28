class_name HouseBuilder
extends RefCounted

## WB-3 (JUG-096, D285): construye una casa de HouseGenerator (datos) en el mundo. Antes vivía en
## LabProcedural (JUG-074); ahora la usan el laboratorio, el creador de mapas y la partida en un mapa.
## - Edificio (`Building`): habitaciones, portales, escaleras, ventanas, puertas, techo y plantas.
## - Cuerpos de la capa del mundo bajo `region` (la región de navegación): paredes con sus huecos,
##   forjados, escaleras, barandillas y muebles, con el `prefix` en el nombre (en un mapa hay
##   varias casas y los nombres no pueden repetirse en la región).
## - `gameplay`: añade CoverVolume a lo que es cobertura (en el editor sobra). Nunca VaultVolume (en
##   las casas no se salta nada, como en LabHouse).
## - Texturas (TextureLibrary): `wall_texture` para todas las paredes, `wall_textures` por pared
##   (clave "L<planta><pared>", por ejemplo "L0S": fachada sur de la planta baja) y
##   `floor_texture` para forjados y cimiento. Sin textura, los colores de siempre.
## - `foundation_depth` > 0: cimiento macizo bajo la planta baja (en un mapa la casa está sobre el
##   terreno; en el laboratorio el suelo es la arena y no hace falta).
## Cada parte de pared lleva el metadato `house_wall` con su clave, para elegirla en el editor.
## JUG-100 (D288): el aspecto sale de la casa (`layout.style`, colores, tejado, zócalo):
## - tejado de cuatro o dos aguas con alero y chimenea, y el de una agua de la veranda; todo un solo
##   cuerpo (el techo del edificio, que se oculta junto);
## - zócalo: el cimiento lleva el color del zócalo y el suelo se dibuja encima; en cada puerta a la
##   calle, escalones (ganok) con una rampa de colisión que llega por debajo del terreno;
## - molduras alrededor de las ventanas de fachada y, a veces, contraventanas (solo dibujado);
## - sin textura, cada pared lleva el color de la casa (la veranda, el suyo; los tabiques, enlucido).
## JUG-101:
## - dos plantas: el forjado cubre solo el cuerpo de la casa (la veranda es de una planta) y el
##   tejado empieza en lo alto de la última planta;
## - casa dañada o en ruinas (HouseDamage): las brechas a ras de suelo hacia la calle llevan una
##   rampa de cascotes (como los escalones); los escombros son muebles «Rubble…» (dentro) y
##   «Debris…» (fuera, bajan hasta por debajo del terreno); marcas de hollín sobre los huecos
##   quemados; sin techo si `roof_kind` es "none";
## JUG-102 (D291, D292):
## - bodega (CellarGenerator) enterrada: la bóveda bajo el terreno; la entrada y la tierra de encima, CellarEntrance
##   y la caseta de la entrada va a ras de suelo;
## - escalones de cada puerta a la calle según lo que baja el terreno delante (`ground_below`);
## - daños y ruinas: HouseDressing (vidrios, agujeros del tejado, revoque saltado, puertas caídas,
##   remates rotos, vigas, ceniza, cascotes y la chimenea en pie).

## JUG-170: separación de los listones del cobertizo de tablas (m).
const BATTEN_STEP: float = 0.45
const WALL_META: String = "house_wall"
const FURNITURE_COLOR: Color = Color(0.5, 0.36, 0.24)
const WALL_COLOR: Color = Color(0.78, 0.74, 0.66)
const ROOF_COLOR: Color = Color(0.48, 0.27, 0.22)
const DOOR_COLOR: Color = Color(0.42, 0.3, 0.2)
const STAIR_COLOR: Color = Color(0.55, 0.45, 0.35)
const SLAB_COLOR: Color = Color(0.6, 0.58, 0.55)
const FOUNDATION_COLOR: Color = Color(0.5, 0.5, 0.48)
const ROOF_THICKNESS: float = 0.2
const RAIL_HEIGHT: float = 1.0
const INTERIOR_COLOR: Color = Color(0.86, 0.84, 0.78)
const WOOD_FLOOR_COLOR: Color = Color(0.45, 0.33, 0.22)
const SOFFIT_COLOR: Color = Color(0.32, 0.27, 0.22)
const CHIMNEY_COLOR: Color = Color(0.55, 0.3, 0.24)
const CHIMNEY_SIZE: Vector2 = Vector2(0.5, 0.5)
## Cuánto sobresale la chimenea por encima de la cumbrera (m).
const CHIMNEY_ABOVE_RIDGE: float = 0.35
## Tejado de la veranda: grueso y holgura bajo el alero del tejado principal.
const ANNEX_ROOF_THICKNESS: float = 0.12
## Escalones (ganok): plataforma ante la puerta, ancho, peldaño y pendiente de la rampa de colisión.
const STEP_PLATFORM: float = 0.9
const STEP_WIDTH: float = 1.8
const STEP_RISE: float = 0.17
const STEP_SLOPE_DEGREES: float = 30.0
## La rampa baja esto más que el zócalo (el terreno junto a la puerta puede estar más bajo).
const STEP_EXTRA_DEPTH: float = 0.45
## Desnivel máximo que salvan los escalones (m); más abajo, la escalinata queda colgando.
const MAX_STEP_DROP: float = 2.5
const BANISTER_HEIGHT: float = 0.9
const RUBBLE_COLOR: Color = Color(0.5, 0.45, 0.4)
const SOOT_COLOR: Color = Color(0.09, 0.08, 0.08)
const VAULT_COLOR: Color = Color(0.74, 0.72, 0.66)
## JUG-309: cuerpo que representa piezas del grafo de destrucción además de las paredes y los forjados.
const HOST_META: StringName = &"structure_host"
const EARTH_SIDE_COLOR: Color = Color(0.4, 0.36, 0.27)
## JUG-083 (D270): claves de las paredes de fachada; las demás son tabiques finos.
const EXTERIOR_WALLS: Array[String] = ["S", "N", "W", "E"]

## JUG-102: lo dibujado de los daños (se crea al construir).
var _dressing: HouseDressing
## JUG-306: superficies de esta casa (null en el laboratorio, de color liso).
var surfaces: HouseSurfaces
var layout: HouseGenerator.HouseLayout
var building: Building
var region: Node3D
var prefix: String = ""
var gameplay: bool = true
var wall_texture: String = ""
var wall_textures: Dictionary = {}
var floor_texture: String = ""
var foundation_depth: float = 0.0
## JUG-102 (D291): altura del terreno bajo un punto (marco de la casa), relativa al suelo de la planta
## baja. Vacío: el terreno queda a `layout.floor_raise` por debajo (laboratorios).
var ground_below: Callable
## JUG-308: el mapa (null en los laboratorios): la tierra sobre la bodega se dibuja con su suelo.
var map: MapData
## Cuerpos creados en la región (para quitarlos o moverlos juntos).
var bodies: Array[StaticBody3D] = []


## Crea el edificio como hijo de `world` con el `transform` dado y construye todo.
func build(world: Node, building_id: String, transform: Transform3D) -> Building:
	building = Building.new()
	building.name = building_id
	building.building_id = building_id
	building.transform = transform
	world.add_child(building)
	if layout.style != "lab":
		surfaces = HouseSurfaces.new(layout, building.global_transform.affine_inverse(), INTERIOR_COLOR)
	for wall in layout.walls:
		_build_wall(wall)
	for level in range(1, layout.floors):
		_build_floor_slab(level)
	if foundation_depth > 0.0:
		_build_foundation()
	for portal in layout.portals:
		if _is_outside_door(portal):
			_build_steps(portal)
	# JUG-173 (D378): escalones de la terraza de la casa en L (del suelo a la terraza, sobre el zócalo).
	if layout.terrace_entry.is_finite():
		var entry := HouseGenerator.PortalSpec.new()
		entry.portal_id = "terrace"
		entry.center = layout.terrace_entry + Vector3(0, 0, HouseGenerator.WALL_THICKNESS * 0.5)
		entry.normal = Vector3(0, 0, -1)
		_build_steps(entry)
	for stair in layout.stairs:
		_build_flight(stair)
		_build_hole_railing(stair)
	for furniture in layout.furniture:
		_build_furniture(furniture)
	for room in layout.rooms:
		building.add_room(room.room_id, room.display_name, AABB(Vector3(room.rect.position.x, room.level * HouseGenerator.FLOOR_HEIGHT,
			room.rect.position.y), Vector3(room.rect.size.x, room.height, room.rect.size.y)), room.level)
	for portal in layout.portals:
		building.add_portal(portal.portal_id, portal.kind, portal.center, portal.normal, HouseGenerator.DOOR_WIDTH,
			HouseGenerator.DOOR_HEIGHT)
	for stair in layout.stairs:
		var bottom := Vector3(stair.center_x(), stair.level * HouseGenerator.FLOOR_HEIGHT, stair.foot_z)
		building.add_stairs(stair.portal_id, bottom, Vector3(stair.center_x(), bottom.y + HouseGenerator.FLOOR_HEIGHT, stair.top_z),
			stair.x1 - stair.x0)
	for window in layout.windows:
		building.add_window(window.window_id, window.center, window.normal, window.width, window.sill, window.top)
	building.rebuild_graph()
	for portal in layout.portals:
		if portal.closed:
			building.add_door(portal.portal_id, DOOR_COLOR if layout.cellar == null else layout.trim_color)
	if layout.style != "lab" and layout.style != "cellar":
		_build_trims()
	if layout.cellar != null:
		CellarEntrance.new(self).build()
	if not layout.damage.is_empty():
		_build_soot()
	# JUG-102 (D292): marcas de batalla y restos de la ruina (solo dibujo, salvo la chimenea).
	_dressing = HouseDressing.new(self)
	_dressing.dress()
	# JUG-189: sustituto lejano (solo dibujo: las piezas fundidas por material, desde 50 m de la cámara).
	HouseFarProxy.attach(building, bodies)
	var top := layout.floors - 1
	match layout.roof_kind:
		"none", "neck":
			return building
		"hip", "gable", "mono":
			building.set_roof(_pitched_roof())
			return building
	var outer := Vector3(2 * layout.half_x + HouseGenerator.WALL_THICKNESS + 0.3, ROOF_THICKNESS,
		2 * layout.half_z + HouseGenerator.WALL_THICKNESS + 0.3)
	# El techo es hijo de la casa (marco local, gira con ella).
	building.set_roof(_roof_body(Vector3(0, top * HouseGenerator.FLOOR_HEIGHT + layout.wall_height(top) + ROOF_THICKNESS * 0.5, 0), outer))
	return building


## JUG-173 (D379): material de los faldones (con su dibujo si tiene, como la paja).
func _roof_material() -> Material:
	if surfaces != null and HouseSurfaces.has_surface(layout.roof_surface):
		return surfaces.material(layout.roof_surface, layout.roof_color)
	if SurfacePatterns.has_pattern(layout.roof_pattern):
		return SurfacePatterns.material(layout.roof_color, layout.roof_pattern)
	return SharedMeshes.color_material(layout.roof_color)


## JUG-173 (D378): tejado del ala de la casa en L: aleros a0 (oeste) y a1 (este) en el frente, b0 y b1 bajo la
## cumbrera del cuerpo, y la cumbrera del ala de r0 (frente) a r1. Vacío si la casa no es en L.
static func wing_roof_points(house: HouseGenerator.HouseLayout) -> Dictionary:
	if house.wing_rect.size == Vector2.ZERO or house.main_rect.size == Vector2.ZERO:
		return {}
	var half_t := HouseGenerator.WALL_THICKNESS * 0.5
	var ov := house.roof_overhang
	var top := house.top_height()
	var wing := house.wing_rect
	var x0 := wing.position.x - half_t - ov
	var x1 := wing.end.x + half_t + ov
	var z0 := wing.position.y - half_t - ov
	var z1 := house.main_rect.get_center().y
	var xc := (x0 + x1) * 0.5
	var rise := (x1 - x0) * 0.5 * tan(deg_to_rad(house.roof_pitch_degrees))
	return {"a0": Vector3(x0, top, z0), "a1": Vector3(x1, top, z0), "b0": Vector3(x0, top, z1), "b1": Vector3(x1, top, z1),
		"r0": Vector3(xc, top + rise, z0), "r1": Vector3(xc, top + rise, z1), "x0": x0, "x1": x1, "z0": z0, "z1": z1, "rise": rise}


## JUG-172 (D369): tejado a una agua de la veranda: [bajo_a, bajo_b, alto_a, alto_b] (marco de la casa; de
## bajo_a a bajo_b va el alero, alto_a queda sobre bajo_a contra la pared de la casa). La veranda va en el
## extremo oeste (o este) a lo hondo de la casa, o a lo largo del frente sur. Vacío si no hay veranda.
static func annex_roof_points(house: HouseGenerator.HouseLayout) -> Array:
	if house.annex_rect.size == Vector2.ZERO or house.annex_wall_height <= 0.0:
		return []
	var half_t := HouseGenerator.WALL_THICKNESS * 0.5
	var ov := house.roof_overhang
	var main := house.main_rect
	var annex := house.annex_rect
	var low := house.annex_wall_height
	var high := house.wall_height(0) - 0.02
	if annex.end.y <= main.position.y + 0.01:
		var x0 := annex.position.x - half_t - ov
		var x1 := annex.end.x + half_t + ov
		var az0 := annex.position.y - half_t - ov
		var az1 := main.position.y - half_t
		return [Vector3(x0, low, az0), Vector3(x1, low, az0), Vector3(x0, high, az1), Vector3(x1, high, az1)]
	var z0 := main.position.y - half_t - ov
	var z1 := main.end.y + half_t + ov
	if annex.position.x >= main.end.x - 0.01:
		var ex0 := annex.end.x + half_t + ov
		var ex1 := main.end.x + half_t
		return [Vector3(ex0, low, z1), Vector3(ex0, low, z0), Vector3(ex1, high, z1), Vector3(ex1, high, z0)]
	var ax0 := annex.position.x - half_t - ov
	var ax1 := main.position.x - half_t
	return [Vector3(ax0, low, z0), Vector3(ax0, low, z1), Vector3(ax1, high, z0), Vector3(ax1, high, z1)]


## Medio tamaño de la planta por fuera de las paredes (x, z), en el marco de la casa.
static func outer_half(house: HouseGenerator.HouseLayout) -> Vector2:
	return Vector2(house.half_x, house.half_z) + Vector2.ONE * HouseGenerator.WALL_THICKNESS * 0.5


## Clave de pared de un cuerpo (vacía si no es una pared de casa).
static func wall_key_of(body: Node) -> String:
	return str(body.get_meta(WALL_META, "")) if body != null else ""


## Quita los cuerpos y el edificio.
func free_all() -> void:
	for body in bodies:
		if is_instance_valid(body):
			body.get_parent().remove_child(body)
			body.queue_free()
	bodies.clear()
	if is_instance_valid(building):
		building.get_parent().remove_child(building)
		building.queue_free()


func _wall_material(wall_id: String, wall_key: String = "") -> Material:
	var texture := str(wall_textures.get(wall_id, wall_texture))
	var mat := TextureLibrary.material(texture) if not texture.is_empty() else null
	if mat == null and layout.cellar != null:
		# JUG-308: la bóveda, encalada; la entrada, de lo que toque.
		return surfaces.material(HouseSurfaces.INNER, VAULT_COLOR) if wall_id.begins_with("L0") else surfaces.material(layout.wall_surface, layout.wall_color, 0.75)
	if mat == null and surfaces != null:
		var surface := _wall_surface(wall_key)
		if not surface.is_empty():
			var facade := surface != HouseSurfaces.INNER or layout.masonry_walls.has(wall_key)
			return surfaces.material(surface, _wall_color(wall_key), 0.75 if facade else 0.0, facade and layout.style != "shed")
	if mat == null and layout.style == "shed" and layout.masonry_walls.is_empty():
		# JUG-173 (D376): tablas dibujadas (también en los trozos de la pared rota).
		return SurfacePatterns.material(_wall_color(wall_key), "planks")
	return mat if mat != null else SharedMeshes.color_material(_wall_color(wall_key))


## Color sin textura: el de siempre en el laboratorio; en una casa con estilo, el de su fachada, el
## de la veranda (paredes «V…») o el enlucido de dentro.
func _wall_color(wall_key: String) -> Color:
	if layout.style == "lab":
		return WALL_COLOR
	# JUG-170: el cobertizo de tablas (paredes ligeras) lleva el color de sus tablas.
	if layout.style == "shed":
		return layout.wall_color
	if wall_key.begins_with("V") and not layout.masonry_walls.has(wall_key):
		return layout.annex_color
	if layout.masonry_walls.has(wall_key) and not wall_key.begins_with("X") and wall_key != "VK":
		return layout.wall_color
	return INTERIOR_COLOR


## JUG-306: superficie de una pared: la de la fachada, la de la veranda (paredes «V…») o el enlucido de los tabiques.
func _wall_surface(wall_key: String) -> String:
	if layout.style == "shed":
		return layout.wall_surface
	if wall_key.begins_with("V") and not layout.masonry_walls.has(wall_key):
		return layout.annex_surface
	if layout.masonry_walls.has(wall_key) and not wall_key.begins_with("X") and wall_key != "VK":
		return layout.wall_surface
	return HouseSurfaces.INNER if not layout.wall_surface.is_empty() else ""


## JUG-306: hastiales: lo mismo que la fachada, o su color.
func _gable_material() -> Material:
	if surfaces != null and HouseSurfaces.has_surface(layout.wall_surface):
		return surfaces.material(layout.wall_surface, layout.wall_color)
	return SharedMeshes.color_material(layout.wall_color)


## JUG-306: zócalo y escalones: revoque grueso con tierra pegada.
func _plinth_material(color: Color) -> Material:
	return surfaces.material("render", color, 0.6) if surfaces != null else SharedMeshes.color_material(color)


func _floor_material(color: Color) -> Material:
	var mat := TextureLibrary.material(floor_texture) if not floor_texture.is_empty() else null
	return mat if mat != null else SharedMeshes.color_material(color)


static func _color_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


## Caja de la planta `level` con el centro de su base en `base_center` (marco de la casa; la y,
## sobre el suelo de la planta), girada con la casa; se registra para ocultarla con su planta.
func _house_box(box_name: String, level: int, base_center: Vector3, size: Vector3, mat: Material, is_cover: bool) -> StaticBody3D:
	var local := base_center + Vector3(0, level * HouseGenerator.FLOOR_HEIGHT + size.y * 0.5, 0)
	var body := StaticBody3D.new()
	body.name = prefix + box_name
	body.transform = _in_region(building.global_transform * Transform3D(Basis.IDENTITY, local))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = SharedMeshes.box(size)
	mesh.material_override = mat
	body.add_child(mesh)
	if is_cover and gameplay:
		var volume := CoverVolume.new()
		volume.name = "CoverVolume"
		body.add_child(volume)
	region.add_child(body)
	bodies.append(body)
	building.add_level_body(level, body)
	return body


## Pared con sus huecos: la parte bajo una ventana es cobertura; la de encima de los huecos, no.
func _build_wall(wall: HouseGenerator.Wall) -> void:
	var wall_id := "L%d%s" % [wall.level, wall.key]
	var mat := _wall_material(wall_id, wall.key)
	var start := wall.from
	var index := 0
	for hole in wall.holes:
		var half := hole.width * 0.5
		_wall_part("%sA%d" % [wall_id, index], wall, (start + hole.at - half) * 0.5, hole.at - half - start, 0.0, wall.height, true, mat)
		if hole.bottom > 0.0:
			_wall_part("%sSill%d" % [wall_id, index], wall, hole.at, hole.width, 0.0, hole.bottom, true, mat)
		_wall_part("%sLintel%d" % [wall_id, index], wall, hole.at, hole.width, hole.top, wall.height, false, mat)
		start = hole.at + half
		index += 1
	_wall_part("%sB%d" % [wall_id, index], wall, (start + wall.to) * 0.5, wall.to - start, 0.0, wall.height, true, mat)


func _wall_part(part_name: String, wall: HouseGenerator.Wall, at: float, width: float, bottom: float, top: float,
		is_cover: bool, mat: Material) -> void:
	if width <= 0.01 or top - bottom <= 0.01:
		return
	var thickness := HouseGenerator.WALL_THICKNESS
	var size := Vector3(width, top - bottom, thickness) if wall.along_x else Vector3(thickness, top - bottom, width)
	var base := Vector3(at, bottom, wall.line) if wall.along_x else Vector3(wall.line, bottom, at)
	var body := _house_box(part_name, wall.level, base, size, mat, is_cover)
	body.set_meta(WALL_META, "L%d%s" % [wall.level, wall.key])
	# JUG-083 (D270): los tabiques (todo lo que no es fachada) son paredes finas. JUG-100: la casa
	# dice cuáles son de obra (la veranda es de madera y cristal).
	if not layout.masonry_walls.has(wall.key):
		body.set_meta(LineOfFire.PENETRABLE_META, true)


## Forjado de la planta `level` (es su suelo), con el hueco del tramo que llega desde abajo.
func _build_floor_slab(level: int) -> void:
	var outer := outer_half(layout)
	# JUG-101: con un anexo (veranda) de una planta, el forjado cubre solo el cuerpo de la casa.
	var area := Rect2(-outer.x, -outer.y, 2 * outer.x, 2 * outer.y)
	# JUG-102: en la bodega, el forjado es la tierra sobre toda la bóveda (la caseta va encima).
	var cellar := layout.style == "cellar"
	if layout.main_rect.size != Vector2.ZERO and not cellar:
		area = layout.main_rect.grow(HouseGenerator.WALL_THICKNESS * 0.5)
	var y := -HouseGenerator.SLAB_THICKNESS
	var thickness := HouseGenerator.SLAB_THICKNESS
	var mat: Material = surfaces.material("render", SLAB_COLOR) if cellar else _floor_material(SLAB_COLOR)
	var hole := Rect2()
	for stair in layout.stairs:
		if stair.level + 1 == level:
			hole = stair.hole()
	if hole.size == Vector2.ZERO:
		var center := area.get_center()
		_house_box("Slab%d" % level, level, Vector3(center.x, y, center.y), Vector3(area.size.x, thickness, area.size.y), mat, false)
		return
	var x0 := area.position.x
	var x1 := area.end.x
	var z0 := area.position.y
	var z1 := area.end.y
	var pieces := [
		["W", Rect2(x0, z0, hole.position.x - x0, z1 - z0)],
		["E", Rect2(hole.end.x, z0, x1 - hole.end.x, z1 - z0)],
		["S", Rect2(hole.position.x, z0, hole.size.x, hole.position.y - z0)],
		["N", Rect2(hole.position.x, hole.end.y, hole.size.x, z1 - hole.end.y)],
	]
	for piece: Array in pieces:
		var rect: Rect2 = piece[1]
		if rect.size.x <= 0.01 or rect.size.y <= 0.01:
			continue
		_house_box("Slab%d%s" % [level, piece[0]], level, Vector3(rect.get_center().x, y, rect.get_center().y),
			Vector3(rect.size.x, thickness, rect.size.y), mat, false)


## Cimiento: caja maciza bajo la planta baja, de `foundation_depth` m, con la cara de arriba a la
## altura del suelo de la casa (es el suelo de la planta baja).
func _build_foundation() -> void:
	var outer := outer_half(layout)
	if layout.style == "lab":
		_house_box("Foundation", 0, Vector3(0, -foundation_depth, 0), Vector3(2 * outer.x, foundation_depth, 2 * outer.y),
			_floor_material(FOUNDATION_COLOR), false)
		return
	# JUG-100: el cimiento es el zócalo (su color) y el suelo se dibuja encima (sin colisión).
	var body := _house_box("Foundation", 0, Vector3(0, -foundation_depth, 0), Vector3(2 * outer.x, foundation_depth, 2 * outer.y),
		_plinth_material(layout.plinth_color), false)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(2 * layout.half_x - HouseGenerator.WALL_THICKNESS, 2 * layout.half_z - HouseGenerator.WALL_THICKNESS)
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(0, foundation_depth * 0.5 + 0.005, 0)
	var floor_color := WOOD_FLOOR_COLOR.darkened(0.45) if layout.damage == "ruined" else WOOD_FLOOR_COLOR
	if layout.style == "cellar":
		floor_color = EARTH_SIDE_COLOR.darkened(0.35)
	floor_mesh.material_override = surfaces.material("render" if layout.cellar != null else "floor", floor_color.lightened(0.12)) if surfaces != null and floor_texture.is_empty() else _floor_material(floor_color)
	body.add_child(floor_mesh)


## Tramo de escalera: rampa de colisión maciza hasta el suelo (pasa por el centro de cada huella),
## peldaños dibujados y pasamanos macizo por el costado abierto.
func _build_flight(stair: HouseGenerator.StairSpec) -> void:
	var height := HouseGenerator.FLOOR_HEIGHT
	var base := stair.level * height
	var direction := signf(stair.top_z - stair.foot_z)
	var tread := absf(stair.top_z - stair.foot_z) / HouseGenerator.STAIR_STEPS
	var rise := height / HouseGenerator.STAIR_STEPS
	var z_start := stair.foot_z - direction * tread * 0.5
	var z_top := stair.top_z - direction * tread * 0.5
	var body := StaticBody3D.new()
	body.name = prefix + "Stairs%d" % stair.level
	if layout.cellar != null:
		var whole := PackedByteArray()
		whole.resize(HouseGenerator.STAIR_STEPS)
		CellarStair.dress(body, stair, whole, surfaces.material("render", SLAB_COLOR))
		var inner := stair.x0 if stair.side > 0 else stair.x1
		_cellar_banister(body, stair, inner - (HouseGenerator.RAIL_THICKNESS if stair.side > 0 else 0.0), inner + (0.0 if stair.side > 0 else HouseGenerator.RAIL_THICKNESS))
		body.transform = _in_region(building.global_transform)
		region.add_child(body)
		bodies.append(body)
		return
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x in [stair.x0, stair.x1]:
		points.append(Vector3(x, base, z_start))
		points.append(Vector3(x, base, stair.top_z))
		points.append(Vector3(x, base + height, z_top))
		points.append(Vector3(x, base + height, stair.top_z))
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	var material: Material = SharedMeshes.color_material(STAIR_COLOR)
	for i in HouseGenerator.STAIR_STEPS:
		var mesh := MeshInstance3D.new()
		var step_top := (i + 1) * rise
		mesh.mesh = SharedMeshes.box(Vector3(stair.x1 - stair.x0, step_top, tread))
		mesh.position = Vector3(stair.center_x(), base + step_top * 0.5, stair.foot_z + direction * (i + 0.5) * tread)
		mesh.material_override = material
		body.add_child(mesh)
	# Pasamanos por el costado que da al pasillo.
	var rail := HouseGenerator.RAIL_THICKNESS
	var open_x := stair.x0 if stair.side > 0 else stair.x1
	var rail_xs := [open_x - rail, open_x] if stair.side > 0 else [open_x, open_x + rail]
	var banister := CollisionShape3D.new()
	var side := ConvexPolygonShape3D.new()
	var side_points := PackedVector3Array()
	for x: float in rail_xs:
		side_points.append(Vector3(x, base, z_start))
		side_points.append(Vector3(x, base, stair.top_z))
		side_points.append(Vector3(x, base + BANISTER_HEIGHT, z_start))
		side_points.append(Vector3(x, base + height + BANISTER_HEIGHT, z_top))
		side_points.append(Vector3(x, base + height + BANISTER_HEIGHT, stair.top_z))
	side.points = side_points
	banister.shape = side
	body.add_child(banister)
	var panel := MeshInstance3D.new()
	var panel_box := BoxMesh.new()
	var run := absf(z_top - z_start)
	var slope := atan2(height, run)
	panel_box.size = Vector3(rail, BANISTER_HEIGHT * cos(slope), Vector2(run, height).length())
	panel.mesh = panel_box
	panel.rotation.x = -slope * direction
	panel.position = Vector3((rail_xs[0] + rail_xs[1]) * 0.5, base + height * 0.5 + BANISTER_HEIGHT * 0.5, (z_start + z_top) * 0.5)
	panel.material_override = SharedMeshes.color_material(WALL_COLOR)
	body.add_child(panel)
	body.transform = _in_region(building.global_transform)
	region.add_child(body)
	bodies.append(body)


## JUG-310: el pasamanos de la bodega llega hasta la losa: más arriba está la pared del cuello, y cuando caía quedaba parada
## sobre él, en el aire.
func _cellar_banister(body: StaticBody3D, stair: HouseGenerator.StairSpec, x0: float, x1: float) -> void:
	var limit := HouseGenerator.FLOOR_HEIGHT - HouseGenerator.SLAB_THICKNESS - 0.02
	var slope := HouseGenerator.FLOOR_HEIGHT / (stair.top_z - stair.foot_z)
	var z_of := func(y: float) -> float: return stair.foot_z + y / slope
	var top: float = z_of.call(limit)
	# JUG-312: solo el antepecho y el canto de la losa: por debajo queda el hueco.
	var deep := CellarStair.DROP + CellarStair.THICK
	var seen: Array = [Vector2(stair.foot_z, 0.0), Vector2(z_of.call(deep), 0.0), Vector2(top, limit - deep), Vector2(top, limit),
		Vector2(z_of.call(limit - BANISTER_HEIGHT), limit), Vector2(stair.foot_z, BANISTER_HEIGHT)]
	var points := PackedVector3Array()
	var near: Array = []
	var far: Array = []
	for point: Vector2 in seen:
		points.append(Vector3(x0, point.y, point.x))
		points.append(Vector3(x1, point.y, point.x))
	var center := Vector3.ZERO
	for point: Vector2 in seen:
		near.append(Vector3(x0, point.y, point.x))
		far.append(Vector3(x1, point.y, point.x))
		center += (near[-1] + far[-1]) / (seen.size() * 2)
	var shape := CollisionShape3D.new()
	shape.name = "BanisterShape"
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	var polygons: Array = [near, far]
	for k in seen.size():
		var next := (k + 1) % seen.size()
		polygons.append([near[k], near[next], far[next], far[k]])
	_mesh(body, "Banister", _faces(polygons, center), surfaces.material("render", SLAB_COLOR))


## Barandilla del hueco, en la planta de llegada: a lo largo de su costado abierto y en el extremo
## del pie (por el otro se llega desde la escalera). Por fuera del hueco.
func _build_hole_railing(stair: HouseGenerator.StairSpec) -> void:
	# JUG-308: en la bodega el hueco va de pared a pared del cuello.
	if layout.cellar != null:
		return
	var level := stair.level + 1
	var rail := HouseGenerator.RAIL_THICKNESS
	var hole := stair.hole()
	var open_x := stair.x0 - rail * 0.5 if stair.side > 0 else stair.x1 + rail * 0.5
	var direction := signf(stair.top_z - stair.foot_z)
	var mat := SharedMeshes.color_material(WALL_COLOR)
	_house_box("Rail%dSide" % level, level, Vector3(open_x, 0, hole.get_center().y - direction * rail * 0.5),
		Vector3(rail, RAIL_HEIGHT, hole.size.y + rail), mat, false)
	_house_box("Rail%dEnd" % level, level, Vector3(stair.center_x(), 0, stair.foot_z - direction * rail * 0.5),
		Vector3(stair.x1 - stair.x0, RAIL_HEIGHT, rail), mat, false)


## Transformación global pasada al marco de la región (la región puede no estar en el origen: en
## un mapa, cada casa va en su propio nodo).
func _in_region(world_transform: Transform3D) -> Transform3D:
	return region.global_transform.affine_inverse() * world_transform


func _roof_body(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Roof"
	body.position = center
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = SharedMeshes.box(size)
	mesh.material_override = _roof_material() if surfaces != null else SharedMeshes.color_material(ROOF_COLOR)
	body.add_child(mesh)
	return body



## Puerta de la planta baja que da a la calle.
func _is_outside_door(portal: HouseGenerator.PortalSpec) -> bool:
	if portal.center.y > 0.01:
		return false
	var outside := Vector2(portal.center.x, portal.center.z) + Vector2(portal.normal.x, portal.normal.z) * 0.5
	return absf(outside.x) > layout.half_x or absf(outside.y) > layout.half_z


## Escalones ante una puerta a la calle: plataforma a la altura del suelo y peldaños hasta el
## zócalo; la colisión es una rampa (30°) que sigue por debajo hasta STEP_EXTRA_DEPTH más.
## JUG-101: con pendiente por delante y por los dos lados (escalinata). Con solo la de delante, el
## costado era un escalón de 0,4 m que el navmesh daba por subible y el cuerpo no: el soldado que
## llegaba de lado se atascaba contra él. Los peldaños de abajo rodean la plataforma.
## JUG-102: bajan hasta el terreno de delante (la casa ya no sigue al terreno); sin desnivel, nada.
func _build_steps(portal: HouseGenerator.PortalSpec) -> void:
	var out := Vector3(portal.normal.x, 0, portal.normal.z).normalized()
	var side := Vector3(-out.z, 0, out.x)
	var face := portal.center + out * HouseGenerator.WALL_THICKNESS * 0.5
	var drop := layout.floor_raise
	if ground_below.is_valid():
		drop = clampf(-float(ground_below.call(face + out * (STEP_PLATFORM + 0.4))), 0.0, MAX_STEP_DROP)
	if drop < STEP_RISE * 0.5:
		return
	var depth := drop + STEP_EXTRA_DEPTH
	var run := depth / tan(deg_to_rad(STEP_SLOPE_DEGREES))
	var body := StaticBody3D.new()
	body.name = prefix + "Steps_" + portal.portal_id
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for sign_x: float in [-1.0, 1.0]:
		var top_across: Vector3 = side * sign_x * STEP_WIDTH * 0.5
		var low_across: Vector3 = side * sign_x * (STEP_WIDTH * 0.5 + run)
		points.append(face + top_across)
		points.append(face + top_across + out * STEP_PLATFORM)
		points.append(face + low_across + out * (STEP_PLATFORM + run) + Vector3.DOWN * depth)
		points.append(face + low_across + Vector3.DOWN * depth)
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	var material := _plinth_material(layout.plinth_color.lightened(0.15))
	if portal.breach:
		body.name = prefix + "Rubble_" + portal.portal_id
		material = SharedMeshes.color_material(_rubble_color())
	var steps := maxi(1, ceili(drop / STEP_RISE))
	var rise := drop / steps
	var tread := rise / tan(deg_to_rad(STEP_SLOPE_DEGREES))
	# Plataforma y peldaños (cajas hasta por debajo del terreno).
	for k in steps + 1:
		var top := -k * rise
		# Cada peldaño llega hasta la pared y rodea los de encima por los lados.
		var length := STEP_PLATFORM + k * tread
		var start := 0.0
		var height := depth - k * rise
		var mesh := MeshInstance3D.new()
		var step_size := Vector3(STEP_WIDTH + 2.0 * k * tread, height, length)
		mesh.basis = Basis(side, Vector3.UP, out)
		if portal.breach:
			# Cascotes: peldaños torcidos y de ancho desigual.
			step_size.x *= 0.85 + 0.15 * ((k * 7 + portal.portal_id.length()) % 4) / 3.0
			mesh.basis = mesh.basis.rotated(Vector3.UP, deg_to_rad(6.0 * (k % 3 - 1)))
		mesh.mesh = SharedMeshes.box(step_size)
		mesh.position = face + out * (start + length * 0.5) + Vector3.UP * (top - height * 0.5)
		mesh.material_override = material
		body.add_child(mesh)
	body.transform = _in_region(building.global_transform)
	region.add_child(body)
	bodies.append(body)


## Ventanas, puertas, molduras y remates del tejado (HouseTrims) y los listones del cobertizo. Solo dibujado: no tienen
## colisión ni cambian la visión.
func _build_trims() -> void:
	HouseTrims.new(self).build()
	if layout.style == "shed" and layout.masonry_walls.is_empty():
		_build_battens(building.get_node("Trims") as Node3D)


## JUG-170 (D367): cobertizo de tablas: listones verticales por fuera de cada pared (saltean puertas y
## ventanas). Son adornos (caen con la pared que los lleva).
func _build_battens(holder: Node3D) -> void:
	var material := SharedMeshes.color_material(layout.wall_color.darkened(0.3))
	var half_t := HouseGenerator.WALL_THICKNESS * 0.5
	for wall in layout.walls:
		if wall.level != 0:
			continue
		var out := Vector3(0, 0, signf(wall.line)) if wall.along_x else Vector3(signf(wall.line), 0, 0)
		var side := Vector3(-out.z, 0, out.x)
		var basis := Basis(side, Vector3.UP, out)
		var along := wall.from + BATTEN_STEP * 0.5
		while along < wall.to - 0.1:
			var blocked := false
			for hole in wall.holes:
				if absf(along - hole.at) < hole.width * 0.5 + 0.08:
					blocked = true
					break
			if not blocked:
				var at := Vector3(along, 0, wall.line) if wall.along_x else Vector3(wall.line, 0, along)
				_trim_box(holder, basis, at + out * (half_t + 0.012) + Vector3.UP * wall.height * 0.5, Vector3(0.06, wall.height, 0.024), material)
			along += BATTEN_STEP


## Planta de la casa en la planta `level`: la baja entera; arriba, el cuerpo principal (JUG-101).
func _footprint(level: int) -> Rect2:
	if level > 0 and layout.main_rect.size != Vector2.ZERO:
		return layout.main_rect
	return Rect2(-layout.half_x, -layout.half_z, 2 * layout.half_x, 2 * layout.half_z)


func _trim_box(holder: Node3D, basis: Basis, center: Vector3, size: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = SharedMeshes.box(size)
	mesh.basis = basis
	mesh.position = center
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mesh)


## Tejado inclinado (cuatro o dos aguas) del cuerpo de la casa, el de una agua de la veranda y la
## chimenea: un cuerpo con una forma convexa por pieza y sus mallas (marco de la casa).
func _pitched_roof() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Roof"
	var half_t := HouseGenerator.WALL_THICKNESS * 0.5
	var top := layout.top_height()
	var ov := layout.roof_overhang
	var main := layout.main_rect
	var x0 := main.position.x - half_t - ov
	var x1 := main.end.x + half_t + ov
	var z0 := main.position.y - half_t - ov
	var z1 := main.end.y + half_t + ov
	var zc := (z0 + z1) * 0.5
	var rise := (z1 - z0) * 0.5 * tan(deg_to_rad(layout.roof_pitch_degrees))
	# JUG-173 (D374): a una agua: alto contra el frente (sin alero ahí) y bajo atrás.
	var mono := layout.roof_kind == "mono"
	if mono:
		z0 = main.position.y - half_t
		zc = z0
		rise = (z1 - z0) * tan(deg_to_rad(layout.roof_pitch_degrees))
	var e00 := Vector3(x0, top, z0)
	var e10 := Vector3(x1, top, z0)
	var e11 := Vector3(x1, top, z1)
	var e01 := Vector3(x0, top, z1)
	var r0: Vector3
	var r1: Vector3
	if layout.roof_kind == "hip":
		var inset := minf((z1 - z0) * 0.5, (x1 - x0) * 0.5)
		r0 = Vector3(x0 + inset, top + rise, zc)
		r1 = Vector3(x1 - inset, top + rise, zc)
	else:
		r0 = Vector3(x0, top + rise, zc)
		r1 = Vector3(x1, top + rise, zc)
	_hull(body, [e00, e10, e11, e01, r0, r1])
	var center := Vector3((x0 + x1) * 0.5, top + rise * 0.3, zc)
	var slopes := _faces([[e00, e10, r1, r0], [e11, e01, r0, r1]] if not mono else [[e11, e01, r0, r1]], center)
	var ends := _faces([[e01, e00, r0], [e10, e11, r1]] if not mono else [[e01, e00, r0], [e10, e11, r1], [e00, e10, r1, r0]], center)
	var soffit := _faces([[e00, e01, e11, e10]], center)
	# JUG-102: una casa dañada lleva agujeros de verdad en los faldones y en el techo de debajo.
	var holed: bool = not mono and layout.damage == HouseDamage.DAMAGED and _dressing != null and _dressing.perforated_roof(body,
		[[e00, e10, r1, r0], [e11, e01, r0, r1]], [e00, e10, e11, e01], center, layout.roof_color, SOFFIT_COLOR, _roof_material())
	if not holed:
		if layout.roof_kind == "gable":
			# JUG-306: el hastial va en la pared y el tejado sigue por fuera, con su cara de abajo a la vista.
			var inner0 := x0 + ov
			var inner1 := x1 - ov
			ends = _faces([[Vector3(inner0, top, z1), Vector3(inner0, top, z0), Vector3(inner0, top + rise, zc)],
				[Vector3(inner1, top, z0), Vector3(inner1, top, z1), Vector3(inner1, top + rise, zc)]], center)
			soffit = _faces([[Vector3(inner0, top, z0), Vector3(inner0, top, z1), Vector3(inner1, top, z1), Vector3(inner1, top, z0)]], center)
			for strip: Vector2 in [Vector2(x0, inner0), Vector2(inner1, x1)]:
				for side_z: float in [z0, z1]:
					_append_faces(soffit, _faces([[Vector3(strip.x, top - 0.02, side_z), Vector3(strip.y, top - 0.02, side_z),
						Vector3(strip.y, top + rise - 0.02, zc), Vector3(strip.x, top + rise - 0.02, zc)]], Vector3(strip.x, top + 1000.0, zc)))
		_mesh(body, "RoofSlopes", slopes, _roof_material())
		_mesh(body, "RoofSoffit", soffit, SharedMeshes.color_material(SOFFIT_COLOR))
	_mesh(body, "RoofEnds", ends, _roof_material() if layout.roof_kind == "hip" else _gable_material())
	# JUG-173 (D378): el ala de la casa en L, a dos aguas con la cumbrera a lo largo de z, metida bajo el
	# tejado del cuerpo hasta su cumbrera.
	var wing := wing_roof_points(layout)
	if not wing.is_empty():
		var a0: Vector3 = wing["a0"]
		var a1: Vector3 = wing["a1"]
		var b0: Vector3 = wing["b0"]
		var b1: Vector3 = wing["b1"]
		var w0: Vector3 = wing["r0"]
		var w1: Vector3 = wing["r1"]
		_hull(body, [a0, a1, b0, b1, w0, w1])
		var wing_center := (a0 + a1 + b0 + b1) * 0.25 + Vector3.UP * (w0.y - a0.y) * 0.3
		_mesh(body, "WingSlopes", _faces([[a0, b0, w1, w0], [a1, w0, w1, b1]], wing_center), _roof_material())
		var back := Vector3(0, 0, ov)
		_mesh(body, "WingEnds", _faces([[a0 + back, a1 + back, w0 + back]], wing_center), _gable_material())
		var wing_soffit := _faces([[a0 + back, a1 + back, b1, b0]], wing_center)
		var under := Vector3.DOWN * 0.02
		for low: Vector3 in [a0, a1]:
			_append_faces(wing_soffit, _faces([[low + under, low + back + under, w0 + back + under, w0 + under]], w0 + Vector3.UP * 1000.0))
		_mesh(body, "WingSoffit", wing_soffit, SharedMeshes.color_material(SOFFIT_COLOR))
	# Veranda: una agua, alta contra la casa (bajo el alero) y baja hacia fuera.
	var quad := annex_roof_points(layout)
	if not quad.is_empty():
		var lower := Vector3.DOWN * ANNEX_ROOF_THICKNESS
		var points := [quad[0], quad[1], quad[2], quad[3], quad[0] + lower, quad[1] + lower, quad[2] + lower, quad[3] + lower]
		_hull(body, points)
		var annex_center: Vector3 = ((quad[0] as Vector3) + quad[1] + quad[2] + quad[3]) * 0.25 + lower * 0.5
		var p: Array = points
		_mesh(body, "AnnexRoof", _faces([[p[0], p[2], p[3], p[1]]], annex_center), _roof_material())
		_mesh(body, "AnnexRoofSides", _faces([[p[4], p[5], p[7], p[6]], [p[0], p[1], p[5], p[4]], [p[2], p[6], p[7], p[3]],
			[p[0], p[4], p[6], p[2]], [p[1], p[3], p[7], p[5]]], annex_center), SharedMeshes.color_material(SOFFIT_COLOR))
	if layout.chimney.is_finite():
		var height := rise + CHIMNEY_ABOVE_RIDGE + 0.5
		var box_center := Vector3(layout.chimney.x, top + height * 0.5 - 0.25, layout.chimney.y)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(CHIMNEY_SIZE.x, height, CHIMNEY_SIZE.y)
		shape.shape = box
		shape.position = box_center
		body.add_child(shape)
		var mesh := MeshInstance3D.new()
		mesh.name = "Chimney"
		mesh.mesh = SharedMeshes.box(box.size)
		mesh.position = box_center
		mesh.material_override = surfaces.material("brick", CHIMNEY_COLOR) if surfaces != null else SharedMeshes.color_material(CHIMNEY_COLOR)
		body.add_child(mesh)
	return body


func _hull(body: StaticBody3D, points: Array) -> void:
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array(points)
	shape.shape = hull
	body.add_child(shape)


## Triángulos de caras planas (polígonos convexos), con la cara hacia fuera de `center`.
static func _faces(polygons: Array, center: Vector3) -> Dictionary:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for polygon: Array in polygons:
		var a: Vector3 = polygon[0]
		var b: Vector3 = polygon[1]
		var c: Vector3 = polygon[2]
		var normal := (b - a).cross(c - a).normalized()
		var centroid := Vector3.ZERO
		for point: Vector3 in polygon:
			centroid += point
		centroid /= polygon.size()
		var flip := normal.dot(centroid - center) < 0.0
		if flip:
			normal = -normal
		for i in range(1, polygon.size() - 1):
			# Godot dibuja la cara de delante con los vértices en sentido horario vistos de frente.
			var tri: Array = [a, polygon[i + 1], polygon[i]] if not flip else [a, polygon[i], polygon[i + 1]]
			for point: Vector3 in tri:
				vertices.append(point)
				normals.append(normal)
	return {"vertices": vertices, "normals": normals}


## Suma los triángulos de `extra` a los de `faces`.
static func _append_faces(faces: Dictionary, extra: Dictionary) -> void:
	for key: String in ["vertices", "normals"]:
		var joined: PackedVector3Array = faces[key]
		joined.append_array(extra[key])
		faces[key] = joined


static func _mesh(body: StaticBody3D, mesh_name: String, faces: Dictionary, material: Material) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces["vertices"]
	arrays[Mesh.ARRAY_NORMAL] = faces["normals"]
	var array_mesh := ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	HouseFarProxy.remember_arrays(array_mesh, arrays)
	var mesh := MeshInstance3D.new()
	mesh.name = mesh_name
	mesh.mesh = array_mesh
	mesh.material_override = material
	body.add_child(mesh)


## Muebles y escombros: «Rubble…» (cascotes dentro) y «Debris…» (fuera: de por debajo del terreno
## hasta su alto sobre el suelo de fuera). Todos son cobertura.
func _build_furniture(furniture: HouseGenerator.FurnitureSpec) -> void:
	var id := furniture.furniture_id
	var center := Vector3(furniture.center.x, 0, furniture.center.z)
	if id.begins_with("Debris"):
		var bottom := -maxf(foundation_depth, layout.floor_raise + 0.3)
		var top := -layout.floor_raise + furniture.size.y
		_house_box("Furniture%s" % id, 0, center + Vector3(0, bottom, 0), Vector3(furniture.size.x, top - bottom, furniture.size.z),
			SharedMeshes.color_material(_rubble_color()), true)
		return
	var color := FURNITURE_COLOR
	if id.begins_with("Rubble"):
		color = _rubble_color()
	elif id.begins_with("Shelf") or id.begins_with("Barrels"):
		color = FURNITURE_COLOR.darkened(0.2)
	var body := _house_box("Furniture%s" % id, furniture.level, center, furniture.size, SharedMeshes.color_material(color), true)
	if id.begins_with("Rubble"):
		body.rotation.y += deg_to_rad(float(id.hash() % 30) - 15.0)


func _rubble_color() -> Color:
	return layout.wall_color.lerp(RUBBLE_COLOR, 0.6).darkened(0.1)


## Hollín sobre los huecos de fachada que ha marcado HouseDamage (ventanas y brechas cuyo ID está
## en `layout.soot`): una mancha oscura en la pared, encima del hueco. Solo dibujado.
func _build_soot() -> void:
	var holder := Node3D.new()
	holder.name = "Soot"
	building.add_child(holder)
	var material := _color_material(SOOT_COLOR)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = 0.75
	# Huecos con hollín: [centro, normal, ancho, alto de arriba].
	var marked: Array = []
	for window in layout.windows:
		if layout.soot.has(window.window_id):
			marked.append([window.center, window.normal, window.width, window.top])
	for portal in layout.portals:
		if layout.soot.has(portal.portal_id):
			marked.append([portal.center, portal.normal, HouseDamage.BREACH_WIDTH.x, HouseGenerator.DOOR_HEIGHT])
	for entry: Array in marked:
		var center: Vector3 = entry[0]
		var normal: Vector3 = entry[1]
		var width: float = entry[2]
		var hole_top: float = entry[3]
		var out := Vector3(normal.x, 0, normal.z).normalized()
		var side := Vector3(-out.z, 0, out.x)
		var face := center + out * (HouseGenerator.WALL_THICKNESS * 0.5 + 0.01)
		var height := layout.wall_height(roundi(center.y / HouseGenerator.FLOOR_HEIGHT)) - hole_top
		if height < 0.1:
			continue
		_trim_box(holder, Basis(side, Vector3.UP, out), face + Vector3.UP * (hole_top + height * 0.5),
			Vector3(width * 1.15, height, 0.01), material)
		_trim_box(holder, Basis(side, Vector3.UP, out), face + Vector3.UP * (hole_top - 0.15),
			Vector3(width * 1.35, 0.3, 0.01), material)


## Punto (u, v) de un cuadrilátero [a, b, c, d] (u de a a b, v de a a d).
static func _bilerp(quad: Array, u: float, v: float) -> Vector3:
	var a: Vector3 = quad[0]
	var b: Vector3 = quad[1]
	var c: Vector3 = quad[2]
	var d: Vector3 = quad[3]
	return a.lerp(b, u).lerp(d.lerp(c, u), v)
