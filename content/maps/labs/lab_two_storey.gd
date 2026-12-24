class_name LabTwoStorey
extends LabHouse

## Laboratorio de la casa de dos plantas (JUG-072, F4-4, D257): casa de pueblo de 12 × 8 m.
## - Planta baja (suelo a 0 m, techo a 2,8 m): pasillo de norte a sur con la escalera pegada a su
##   pared este, cocina (suroeste), salón (noroeste), taller (sureste) y dormitorio (noreste).
## - Planta alta (suelo a 3,0 m, techo a 5,6 m): rellano sobre el pasillo, con el hueco de la
##   escalera rodeado por una barandilla; dormitorios suroeste y noroeste, y una habitación grande
##   al este.
## - Escalera de 18 peldaños (0,167 × 0,267 m, 32°) del sur al norte. Su colisión es una rampa que
##   pasa por el centro de cada huella; los peldaños sólo se dibujan.
## - Puertas: la delantera (sur) y la trasera (norte) del pasillo; la trasera, la del dormitorio de
##   abajo y la del dormitorio noroeste de arriba, cerradas (se tumban de una patada).
## - Ventanas en las dos plantas (se ve y se dispara, no se pasa).
## Vista por plantas: con un soldado tuyo dentro se ven las plantas hasta la de los seleccionados
## que están dentro (o, sin ninguno, la más baja con soldados tuyos); Re Pág / Av Pág la eligen a
## mano y Fin vuelve a la automática. Lo de encima sólo se oculta en pantalla.

const FLOOR_HEIGHT: float = 3.0
const SLAB_THICKNESS: float = 0.2
## Altura de las paredes de cada planta (la baja llega al forjado; la alta, al techo).
const STOREY_WALLS: Array[float] = [2.8, 2.6]
const TWO_HALF_X: float = 6.0
const TWO_HALF_Z: float = 4.0
## Paredes interiores del pasillo (x) y la que separa norte y sur (z).
const HALL_HALF_X: float = 1.5
## Escalera (espacio de la casa): de x = STAIR_X0 a la cara de la pared este del pasillo; el pie del
## primer peldaño en z = STAIR_Z0 y el borde del último en z = STAIR_Z1.
const STAIR_X0: float = 0.175
const STAIR_Z0: float = -2.4
const STAIR_Z1: float = 2.4
const STAIR_STEPS: int = 18
const STAIR_COLOR: Color = Color(0.55, 0.45, 0.35)
const SLAB_COLOR: Color = Color(0.6, 0.58, 0.55)
## Barandilla del hueco de la escalera, arriba: alto y grueso (m).
const RAIL_HEIGHT: float = 1.0
const RAIL_THICKNESS: float = 0.1
## Pasamanos de la escalera (abajo): alto sobre la rampa (m).
const BANISTER_HEIGHT: float = 0.9
const ROOM_NAMES: Dictionary = {
	"hall": "pasillo (planta baja)", "kitchen": "cocina (planta baja)", "living": "salón (planta baja)",
	"workshop": "taller (planta baja)", "bedroom": "dormitorio (planta baja)", "landing": "rellano (planta alta)",
	"upper_sw": "dormitorio suroeste (planta alta)", "upper_nw": "dormitorio noroeste (planta alta)",
	"upper_east": "habitación este (planta alta)",
}

## Vista elegida a mano (-1: automática).
var manual_level: int = -1
## JUG-076 (D260): botones para elegir la planta que se ve (arriba, junto a la ayuda).
var floor_panel := FloorViewPanel.new()
var _inside_levels: Array[int] = []
var _selected_levels: Array[int] = []


func _build_world() -> void:
	_add_box("Ground", Vector3(0, -0.1, 0), Vector3(HOUSE_ARENA_SIZE.x, 0.2, HOUSE_ARENA_SIZE.y), 0.0, GROUND_COLOR, false)
	building = Building.new()
	building.name = "House"
	building.building_id = "BLD-HOUSE-02"
	building.position = HOUSE_CENTER
	$World.add_child(building)
	var door := {"bottom": 0.0, "top": DOOR_HEIGHT, "width": DOOR_WIDTH}
	var window := {"bottom": WINDOW_SILL, "top": WINDOW_TOP, "width": WINDOW_WIDTH}
	var outer_x := TWO_HALF_X + WALL_THICKNESS * 0.5
	var inner_z := TWO_HALF_Z - WALL_THICKNESS * 0.5
	var mid_west := -TWO_HALF_X + WALL_THICKNESS * 0.5
	var hall_west := -HALL_HALF_X - WALL_THICKNESS * 0.5
	var hall_east := HALL_HALF_X + WALL_THICKNESS * 0.5
	# Planta baja.
	_storey_wall("South", 0, -TWO_HALF_Z, true, -outer_x, outer_x,
		[_hole(window, -3.75), _hole(door, -0.5), _hole(window, 3.75)])
	_storey_wall("North", 0, TWO_HALF_Z, true, -outer_x, outer_x,
		[_hole(window, -3.75), _hole(door, -0.5), _hole(window, 3.75)])
	_storey_wall("West", 0, -TWO_HALF_X, false, -inner_z, inner_z, [_hole(window, 2.0)])
	_storey_wall("East", 0, TWO_HALF_X, false, -inner_z, inner_z, [_hole(window, -2.0), _hole(window, 2.0)])
	_storey_wall("HallWest", 0, -HALL_HALF_X, false, -inner_z, inner_z, [_hole(door, -2.0), _hole(door, 2.0)])
	_storey_wall("HallEast", 0, HALL_HALF_X, false, -inner_z, inner_z, [_hole(door, -3.2), _hole(door, 3.2)])
	_storey_wall("MiddleWest", 0, 0.0, true, mid_west, hall_west, [_hole(door, -3.75)])
	_storey_wall("MiddleEast", 0, 0.0, true, hall_east, -mid_west, [])
	# Planta alta.
	_storey_wall("South", 1, -TWO_HALF_Z, true, -outer_x, outer_x, [_hole(window, -3.75), _hole(window, 3.75)])
	_storey_wall("North", 1, TWO_HALF_Z, true, -outer_x, outer_x,
		[_hole(window, -3.75), _hole(window, -0.5), _hole(window, 3.75)])
	_storey_wall("West", 1, -TWO_HALF_X, false, -inner_z, inner_z, [_hole(window, -2.0), _hole(window, 2.0)])
	_storey_wall("East", 1, TWO_HALF_X, false, -inner_z, inner_z, [_hole(window, -2.0), _hole(window, 2.0)])
	_storey_wall("HallWest", 1, -HALL_HALF_X, false, -inner_z, inner_z, [_hole(door, -2.0), _hole(door, 2.0)])
	_storey_wall("HallEast", 1, HALL_HALF_X, false, -inner_z, inner_z, [_hole(door, 3.2)])
	_storey_wall("MiddleWest", 1, 0.0, true, mid_west, hall_west, [])
	_build_slab()
	_build_stairs()
	_build_railing()
	# Muebles: una mesa en el salón (baja) y un armario en el dormitorio noroeste (alto).
	_level_box("LivingTable", 0, Vector3(-4.2, 0, 2.2), Vector3(1.2, 0.75, 0.7), FURNITURE_COLOR, true)
	_level_box("Wardrobe", 1, Vector3(-5.4, 0, 3.2), Vector3(0.6, 1.9, 1.0), FURNITURE_COLOR, true)
	# Habitaciones hasta la línea media de las paredes.
	var heights := [STOREY_WALLS[0], STOREY_WALLS[1]]
	var plan := {
		"hall": [0, -HALL_HALF_X, HALL_HALF_X, -TWO_HALF_Z, TWO_HALF_Z],
		"kitchen": [0, -TWO_HALF_X, -HALL_HALF_X, -TWO_HALF_Z, 0.0],
		"living": [0, -TWO_HALF_X, -HALL_HALF_X, 0.0, TWO_HALF_Z],
		"workshop": [0, HALL_HALF_X, TWO_HALF_X, -TWO_HALF_Z, 0.0],
		"bedroom": [0, HALL_HALF_X, TWO_HALF_X, 0.0, TWO_HALF_Z],
		"landing": [1, -HALL_HALF_X, HALL_HALF_X, -TWO_HALF_Z, TWO_HALF_Z],
		"upper_sw": [1, -TWO_HALF_X, -HALL_HALF_X, -TWO_HALF_Z, 0.0],
		"upper_nw": [1, -TWO_HALF_X, -HALL_HALF_X, 0.0, TWO_HALF_Z],
		"upper_east": [1, HALL_HALF_X, TWO_HALF_X, -TWO_HALF_Z, TWO_HALF_Z],
	}
	for room_id: String in plan:
		var r: Array = plan[room_id]
		var level: int = r[0]
		var base := level * FLOOR_HEIGHT
		building.add_room(room_id, ROOM_NAMES[room_id],
			AABB(Vector3(r[1], base, r[3]), Vector3(r[2] - r[1], heights[level], r[4] - r[3])), level)
	var up := Vector3.UP * FLOOR_HEIGHT
	var portals := [
		["front", Building.PortalKind.OPENING, Vector3(-0.5, 0, -TWO_HALF_Z), Vector3.BACK],
		["back", Building.PortalKind.DOOR, Vector3(-0.5, 0, TWO_HALF_Z), Vector3.FORWARD],
		["kitchen", Building.PortalKind.OPENING, Vector3(-HALL_HALF_X, 0, -2.0), Vector3.LEFT],
		["living", Building.PortalKind.OPENING, Vector3(-HALL_HALF_X, 0, 2.0), Vector3.LEFT],
		["kitchen_living", Building.PortalKind.OPENING, Vector3(-3.75, 0, 0.0), Vector3.BACK],
		["workshop", Building.PortalKind.OPENING, Vector3(HALL_HALF_X, 0, -3.2), Vector3.RIGHT],
		["bedroom", Building.PortalKind.DOOR, Vector3(HALL_HALF_X, 0, 3.2), Vector3.RIGHT],
		["upper_sw", Building.PortalKind.OPENING, Vector3(-HALL_HALF_X, 0, -2.0) + up, Vector3.LEFT],
		["upper_nw", Building.PortalKind.DOOR, Vector3(-HALL_HALF_X, 0, 2.0) + up, Vector3.LEFT],
		["upper_east", Building.PortalKind.OPENING, Vector3(HALL_HALF_X, 0, 3.2) + up, Vector3.RIGHT],
	]
	for p: Array in portals:
		building.add_portal(p[0], p[1], p[2], p[3], DOOR_WIDTH, DOOR_HEIGHT)
	var stair_x := (STAIR_X0 + HALL_HALF_X - WALL_THICKNESS * 0.5) * 0.5
	building.add_stairs("stairs", Vector3(stair_x, 0, STAIR_Z0), Vector3(stair_x, FLOOR_HEIGHT, STAIR_Z1),
		HALL_HALF_X - WALL_THICKNESS * 0.5 - STAIR_X0)
	for w: Array in [["kitchen_window", -3.75, -TWO_HALF_Z, Vector3.BACK, 0], ["workshop_window", 3.75, -TWO_HALF_Z, Vector3.BACK, 0],
			["living_window_n", -3.75, TWO_HALF_Z, Vector3.FORWARD, 0], ["bedroom_window_n", 3.75, TWO_HALF_Z, Vector3.FORWARD, 0],
			["living_window_w", -TWO_HALF_X, 2.0, Vector3.LEFT, 0], ["workshop_window_e", TWO_HALF_X, -2.0, Vector3.RIGHT, 0],
			["bedroom_window_e", TWO_HALF_X, 2.0, Vector3.RIGHT, 0],
			["upper_sw_window_s", -3.75, -TWO_HALF_Z, Vector3.BACK, 1], ["upper_east_window_s", 3.75, -TWO_HALF_Z, Vector3.BACK, 1],
			["upper_nw_window_n", -3.75, TWO_HALF_Z, Vector3.FORWARD, 1], ["landing_window", -0.5, TWO_HALF_Z, Vector3.FORWARD, 1],
			["upper_east_window_n", 3.75, TWO_HALF_Z, Vector3.FORWARD, 1],
			["upper_sw_window_w", -TWO_HALF_X, -2.0, Vector3.LEFT, 1], ["upper_nw_window_w", -TWO_HALF_X, 2.0, Vector3.LEFT, 1],
			["upper_east_window_e1", TWO_HALF_X, -2.0, Vector3.RIGHT, 1], ["upper_east_window_e2", TWO_HALF_X, 2.0, Vector3.RIGHT, 1]]:
		var normal: Vector3 = w[3]
		var along_x := absf(normal.z) > 0.5
		var center := Vector3(w[1], w[4] * FLOOR_HEIGHT, w[2]) if along_x else Vector3(w[1], w[4] * FLOOR_HEIGHT, w[2])
		building.add_window(w[0], center, normal, WINDOW_WIDTH, WINDOW_SILL, WINDOW_TOP)
	building.rebuild_graph()
	dispatcher.buildings.append(building)
	for portal_id in ["back", "bedroom", "upper_nw"]:
		building.add_door(portal_id, DOOR_COLOR)
	var problems := building.validate()
	if not problems.is_empty():
		push_error("Casa de dos plantas inválida: %s" % [problems])
	var roof_y := FLOOR_HEIGHT + STOREY_WALLS[1] + ROOF_THICKNESS * 0.5
	var roof := _box_body("Roof", HOUSE_CENTER + Vector3(0, roof_y, 0),
		Vector3(2 * outer_x + 0.3, ROOF_THICKNESS, 2 * (TWO_HALF_Z + WALL_THICKNESS * 0.5) + 0.3), ROOF_COLOR)
	roof.position -= HOUSE_CENTER
	building.set_roof(roof)
	_add_floor_panel()


## JUG-076: el panel «Ver planta» de `building` (después de añadir sus habitaciones).
func _add_floor_panel() -> void:
	$Presentation/HudLayer.add_child(floor_panel)
	floor_panel.setup(building.top_level() + 1)
	floor_panel.level_chosen.connect(choose_level)


## Caja de la planta `level` con el centro de su base en `base_center` (espacio de la casa, la y
## sobre el suelo de la planta); se registra en el edificio para ocultarla con su planta.
func _level_box(box_name: String, level: int, base_center: Vector3, size: Vector3, color: Color, is_cover: bool) -> void:
	var center := HOUSE_CENTER + base_center + Vector3(0, level * FLOOR_HEIGHT + size.y * 0.5, 0)
	_add_box(box_name, center, size, 0.0, color, is_cover)
	building.add_level_body(level, navigation_region.get_node(box_name) as StaticBody3D)


## Pared de la planta `level` a lo largo de x (`along_x`) o de z, en `line`, de `from` a `to`, con
## huecos ({at, width, bottom, top}, ordenados por `at`) como `LabHouse._wall_with_holes`.
func _storey_wall(wall_name: String, level: int, line: float, along_x: bool, from: float, to: float, holes: Array) -> void:
	var prefix := "L%d%s" % [level, wall_name]
	var height: float = STOREY_WALLS[level]
	var start := from
	var index := 0
	for hole: Dictionary in holes:
		var half: float = hole["width"] * 0.5
		var at: float = hole["at"]
		_storey_piece("%sA%d" % [prefix, index], level, along_x, line, (start + at - half) * 0.5, at - half - start, 0.0, height, true)
		var bottom: float = hole["bottom"]
		if bottom > 0.0:
			_storey_piece("%sSill%d" % [prefix, index], level, along_x, line, at, hole["width"], 0.0, bottom, true)
		_storey_piece("%sLintel%d" % [prefix, index], level, along_x, line, at, hole["width"], hole["top"], height, false)
		start = at + half
		index += 1
	_storey_piece("%sB%d" % [prefix, index], level, along_x, line, (start + to) * 0.5, to - start, 0.0, height, true)


## Trozo de pared de `width` centrado en `at`, de `bottom` a `top` sobre el suelo de su planta.
func _storey_piece(piece_name: String, level: int, along_x: bool, line: float, at: float, width: float, bottom: float,
		top: float, is_cover: bool) -> void:
	if width <= 0.01:
		return
	var height := top - bottom
	var size := Vector3(width, height, WALL_THICKNESS) if along_x else Vector3(WALL_THICKNESS, height, width)
	var base := Vector3(at, bottom, line) if along_x else Vector3(line, bottom, at)
	_level_box(piece_name, level, base, size, WALL_COLOR, is_cover)


## Forjado de la planta alta (de 2,8 a 3,0 m) con el hueco de la escalera; es su suelo.
func _build_slab() -> void:
	var outer_x := TWO_HALF_X + WALL_THICKNESS * 0.5
	var outer_z := TWO_HALF_Z + WALL_THICKNESS * 0.5
	var hole_east := HALL_HALF_X - WALL_THICKNESS * 0.5
	var y := STOREY_WALLS[0] - FLOOR_HEIGHT
	# En la planta 1, la base de la caja queda SLAB_THICKNESS por debajo de su suelo.
	var pieces := [
		["SlabWest", Vector3((-outer_x + STAIR_X0) * 0.5, y, 0), Vector3(STAIR_X0 + outer_x, SLAB_THICKNESS, 2 * outer_z)],
		["SlabEast", Vector3((hole_east + outer_x) * 0.5, y, 0), Vector3(outer_x - hole_east, SLAB_THICKNESS, 2 * outer_z)],
		["SlabSouth", Vector3((STAIR_X0 + hole_east) * 0.5, y, (-outer_z + STAIR_Z0) * 0.5),
			Vector3(hole_east - STAIR_X0, SLAB_THICKNESS, STAIR_Z0 + outer_z)],
		["SlabNorth", Vector3((STAIR_X0 + hole_east) * 0.5, y, (STAIR_Z1 + outer_z) * 0.5),
			Vector3(hole_east - STAIR_X0, SLAB_THICKNESS, outer_z - STAIR_Z1)],
	]
	for piece: Array in pieces:
		_level_box(piece[0], 1, piece[1], piece[2], SLAB_COLOR, false)


## Escalera: colisión de rampa (convexa, maciza hasta el suelo: no se pasa por debajo) que pasa por
## el centro de cada huella, y los peldaños dibujados.
func _build_stairs() -> void:
	var x1 := HALL_HALF_X - WALL_THICKNESS * 0.5
	var tread := (STAIR_Z1 - STAIR_Z0) / STAIR_STEPS
	var rise := FLOOR_HEIGHT / STAIR_STEPS
	var body := StaticBody3D.new()
	body.name = "Stairs"
	body.position = HOUSE_CENTER
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var z_start := STAIR_Z0 - tread * 0.5
	var z_top := STAIR_Z1 - tread * 0.5
	var points := PackedVector3Array()
	for x in [STAIR_X0, x1]:
		points.append(Vector3(x, 0, z_start))
		points.append(Vector3(x, 0, STAIR_Z1))
		points.append(Vector3(x, FLOOR_HEIGHT, z_top))
		points.append(Vector3(x, FLOOR_HEIGHT, STAIR_Z1))
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	var material := StandardMaterial3D.new()
	material.albedo_color = STAIR_COLOR
	for i in STAIR_STEPS:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		var top := (i + 1) * rise
		box.size = Vector3(x1 - STAIR_X0, top, tread)
		mesh.mesh = box
		mesh.position = Vector3((STAIR_X0 + x1) * 0.5, top * 0.5, STAIR_Z0 + (i + 0.5) * tread)
		mesh.material_override = material
		body.add_child(mesh)
	# Pasamanos macizo por el costado abierto (oeste), de BANISTER_HEIGHT sobre la rampa: sólo se
	# sube y se baja por delante (por el costado se caía al pasillo).
	var banister := CollisionShape3D.new()
	var side := ConvexPolygonShape3D.new()
	var side_points := PackedVector3Array()
	for x in [STAIR_X0 - RAIL_THICKNESS, STAIR_X0]:
		side_points.append(Vector3(x, 0, z_start))
		side_points.append(Vector3(x, 0, STAIR_Z1))
		side_points.append(Vector3(x, BANISTER_HEIGHT, z_start))
		side_points.append(Vector3(x, FLOOR_HEIGHT + BANISTER_HEIGHT, z_top))
		side_points.append(Vector3(x, FLOOR_HEIGHT + BANISTER_HEIGHT, STAIR_Z1))
	side.points = side_points
	banister.shape = side
	body.add_child(banister)
	var panel := MeshInstance3D.new()
	var panel_box := BoxMesh.new()
	var slope := atan2(FLOOR_HEIGHT, z_top - z_start)
	var length := Vector2(z_top - z_start, FLOOR_HEIGHT).length()
	panel_box.size = Vector3(RAIL_THICKNESS, BANISTER_HEIGHT * cos(slope), length)
	panel.mesh = panel_box
	panel.rotation.x = -slope
	panel.position = Vector3(STAIR_X0 - RAIL_THICKNESS * 0.5, FLOOR_HEIGHT * 0.5 + BANISTER_HEIGHT * 0.5, (z_start + z_top) * 0.5)
	var panel_material := StandardMaterial3D.new()
	panel_material.albedo_color = WALL_COLOR
	panel.material_override = panel_material
	body.add_child(panel)
	navigation_region.add_child(body)


## Barandilla del hueco, arriba: a lo largo de su lado oeste y en su extremo sur (por el norte se
## llega desde la escalera). Por fuera del hueco, para no estrechar la escalera.
func _build_railing() -> void:
	var x1 := HALL_HALF_X - WALL_THICKNESS * 0.5
	var size_west := Vector3(RAIL_THICKNESS, RAIL_HEIGHT, STAIR_Z1 - STAIR_Z0 + RAIL_THICKNESS)
	_level_box("RailWest", 1, Vector3(STAIR_X0 - RAIL_THICKNESS * 0.5, 0, (STAIR_Z0 + STAIR_Z1 - RAIL_THICKNESS) * 0.5),
		size_west, WALL_COLOR, false)
	_level_box("RailSouth", 1, Vector3((STAIR_X0 + x1) * 0.5, 0, STAIR_Z0 - RAIL_THICKNESS * 0.5),
		Vector3(x1 - STAIR_X0, RAIL_HEIGHT, RAIL_THICKNESS), WALL_COLOR, false)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey:
		var key := (event as InputEventKey).keycode
		if key == KEY_PAGEUP or key == KEY_PAGEDOWN:
			choose_level(clampi(building.view_level() + (1 if key == KEY_PAGEUP else -1), 0, building.top_level()))
			return
		if key == KEY_END:
			choose_level(FloorViewPanel.AUTO)
			return
	super._unhandled_key_input(event)


## JUG-076 (D260): la planta que se ve: `level` fija (con la casa sin techo, aunque no haya nadie
## dentro) o FloorViewPanel.AUTO (la de los seleccionados o de los tuyos dentro). Desde los botones
## y desde Re Pág / Av Pág / Fin.
func choose_level(level: int) -> void:
	manual_level = clampi(level, 0, building.top_level()) if level != FloorViewPanel.AUTO else -1
	_apply_view()
	hud.add_log("[EDIF] vista: %s" % (view_text() if manual_level >= 0 else "automática (%s)" % view_text()))


## «planta baja» / «planta alta» / «toda la casa» (la vista actual).
func view_text() -> String:
	if building.view_level() >= building.top_level() and not building.is_roof_hidden():
		return "toda la casa"
	if building.top_level() <= 1:
		return "planta baja" if building.view_level() == 0 else "planta alta"
	# JUG-074: casas generadas de tres plantas.
	var names := HouseGenerator.LEVEL_NAMES
	return names[building.view_level()] if building.view_level() < names.size() else "planta %d" % building.view_level()


func _physics_process(_delta: float) -> void:
	if not is_ready_for_commands:
		return
	var inside_levels: Array[int] = []
	var selected_levels: Array[int] = []
	var selected := selection.selected_units()
	for soldier in units:
		if not is_instance_valid(soldier):
			continue
		var room_id := building.room_at(soldier.global_position)
		var previous: String = _rooms_by_unit.get(soldier.entity_id, Building.OUTSIDE)
		if room_id != previous:
			_rooms_by_unit[soldier.entity_id] = room_id
			hud.add_log("[EDIF] %s: de %s a %s" % [soldier.entity_id, building.display_name_of(previous),
				building.display_name_of(room_id)])
		if room_id != Building.OUTSIDE and soldier.faction_id == controlled_faction_id:
			var level := building.room(room_id).level
			inside_levels.append(level)
			if selected.has(soldier):
				selected_levels.append(level)
	_inside_levels = inside_levels
	_selected_levels = selected_levels
	_apply_view()


## Vista de la casa según la elección (a mano o automática) y quién está dentro.
func _apply_view() -> void:
	# JUG-076: con una planta elegida a mano se quita el techo aunque no haya nadie dentro (si no,
	# elegir la planta alta desde fuera no enseñaría nada).
	building.set_roof_hidden(not _inside_levels.is_empty() or manual_level >= 0)
	if manual_level >= 0:
		building.set_view_level(manual_level)
	elif not _selected_levels.is_empty():
		building.set_view_level(_selected_levels.min())
	elif not _inside_levels.is_empty():
		building.set_view_level(_inside_levels.min())
	else:
		building.set_view_level(building.top_level())
	floor_panel.show_state(manual_level if manual_level >= 0 else FloorViewPanel.AUTO, view_text())


func _ready_text() -> String:
	return "Casa de dos plantas (F4-4): abajo pasillo con escalera, cocina, salón, taller y dormitorio; arriba rellano, dos dormitorios y una habitación grande. Puertas cerradas: trasera, dormitorio de abajo y dormitorio noroeste de arriba (se tumban de una patada). Con soldados tuyos dentro se ve la planta de los seleccionados; botones «Ver planta» (arriba, junto a la ayuda) o Re Pág / Av Pág: elegir planta · Fin: automática. 1 / 2: añadir azul / rojo · Tab: cambiar de bando."
