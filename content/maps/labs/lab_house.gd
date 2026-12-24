class_name LabHouse
extends LabField

## Laboratorio de la casa (JUG-036, F4-1): campo de 40 × 60 m con una casa de una planta y dos
## habitaciones (oeste y este) de 10 × 6 m y tres portales:
## - entrada delantera, al sur de la habitación oeste: hueco sin puerta (como casi todas);
## - interior, entre las dos: puerta cerrada (JUG-037, D220);
## - trasera, al norte de la habitación este: puerta cerrada.
## JUG-059 (F4-3, D243): dos ventanas en la habitación este, al sur (x = 2,5) y al este (z = 0):
## hueco de 1,2 m con alféizar a 0,9 m (cobertura baja: de rodillas se dispara por encima; corta
## el navmesh) y dintel desde 2,0 m. Dentro de esa habitación, una mesa (cobertura baja) y un
## armario (alta), lejos de las puertas. La habitación oeste no cambia.
## Quien cruza una puerta cerrada la tumba de una patada (`DoorBreaching`), y se oye.
## Paredes de 2,6 m (cobertura alta, se asoma por los marcos), dinteles sobre las puertas y un
## techo que se oculta (solo en pantalla) mientras haya dentro un soldado del bando que manda el
## jugador. Dos azules fuera, al sur; las herramientas del campo añaden más. Cada cambio de
## habitación sale en el registro.

const HOUSE_ARENA_SIZE: Vector2 = Vector2(40, 60)
const HOUSE_CENTER: Vector3 = Vector3(0, 0, 0)
## Medidas de la casa (m), en su espacio: x de −5 a 5, z de −3 a 3 (líneas medias de las paredes).
const HALF_X: float = 5.0
const HALF_Z: float = 3.0
const WALL_HEIGHT: float = 2.6
const WALL_THICKNESS: float = 0.25
const DOOR_WIDTH: float = 1.2
const DOOR_HEIGHT: float = 2.1
const ROOF_THICKNESS: float = 0.2
## Centro de cada puerta en su pared: la delantera en x, la interior en z, la trasera en x.
const FRONT_DOOR_X: float = -2.5
const INNER_DOOR_Z: float = 1.0
const BACK_DOOR_X: float = 2.5
## JUG-059: ventanas (m): ancho, alféizar y dintel; la del sur en x y la del este en z.
const WINDOW_WIDTH: float = 1.2
const WINDOW_SILL: float = 0.9
const WINDOW_TOP: float = 2.0
const SOUTH_WINDOW_X: float = 2.5
const EAST_WINDOW_Z: float = 0.0
## JUG-059: muebles de la habitación este: centro en planta (m, espacio de la casa) y tamaño.
## La mesa, al sureste, entre las dos ventanas. Pegada a la pared norte, el puesto de delante
## miraba a la pared (alta) y no a la mesa; en medio de la habitación cortaba el paso de los cuatro
## del despeje con granadas (BE-04); en (2,5, −0,9) el que iba al alféizar del sur se trababa con
## los compañeros al rodearla (WIN-05).
const TABLE_CENTER: Vector2 = Vector2(3.6, -1.4)
const TABLE_SIZE: Vector3 = Vector3(1.2, 0.75, 0.7)
const CABINET_CENTER: Vector2 = Vector2(0.5, -2.2)
const CABINET_SIZE: Vector3 = Vector3(0.6, 1.9, 1.0)
const FURNITURE_COLOR: Color = Color(0.5, 0.36, 0.24)
const WALL_COLOR: Color = Color(0.78, 0.74, 0.66)
const ROOF_COLOR: Color = Color(0.48, 0.27, 0.22)
const DOOR_COLOR: Color = Color(0.42, 0.3, 0.2)
const SPAWNS: Array[Vector3] = [Vector3(-3, 0, -9), Vector3(-1.5, 0, -9.5)]

var building: Building
var door_breaching := DoorBreaching.new()
var clearing := RoomClearing.new()
var _rooms_by_unit: Dictionary = {}


func _build_world() -> void:
	_add_box("Ground", Vector3(0, -0.1, 0), Vector3(HOUSE_ARENA_SIZE.x, 0.2, HOUSE_ARENA_SIZE.y), 0.0, GROUND_COLOR, false)
	building = Building.new()
	building.name = "House"
	building.building_id = "BLD-HOUSE-01"
	building.position = HOUSE_CENTER
	$World.add_child(building)
	var outer_x := HALF_X + WALL_THICKNESS * 0.5
	# Paredes largas (sur y norte) con el hueco de su puerta; de esquina a esquina. La del sur,
	# también con la ventana de la habitación este (JUG-059).
	var door := {"bottom": 0.0, "top": DOOR_HEIGHT, "width": DOOR_WIDTH}
	var window := {"bottom": WINDOW_SILL, "top": WINDOW_TOP, "width": WINDOW_WIDTH}
	_wall_with_holes("South", -HALF_Z, true, -outer_x, outer_x, [_hole(door, FRONT_DOOR_X), _hole(window, SOUTH_WINDOW_X)])
	_wall_with_holes("North", HALF_Z, true, -outer_x, outer_x, [_hole(door, BACK_DOOR_X)])
	# Cortas (oeste y este) entre las largas, y la interior con su puerta.
	var inner_z := HALF_Z - WALL_THICKNESS * 0.5
	_wall_segment("WestWall", false, -HALF_X, -inner_z, inner_z)
	_wall_with_holes("EastWall", HALF_X, false, -inner_z, inner_z, [_hole(window, EAST_WINDOW_Z)])
	_wall_with_holes("Inner", 0.0, false, -inner_z, inner_z, [_hole(door, INNER_DOOR_Z)])
	# JUG-059: muebles de la habitación este (cobertura interior).
	_add_box("Table", HOUSE_CENTER + Vector3(TABLE_CENTER.x, TABLE_SIZE.y * 0.5, TABLE_CENTER.y), TABLE_SIZE, 0.0,
		FURNITURE_COLOR, true)
	_add_box("Cabinet", HOUSE_CENTER + Vector3(CABINET_CENTER.x, CABINET_SIZE.y * 0.5, CABINET_CENTER.y), CABINET_SIZE, 0.0,
		FURNITURE_COLOR, true)
	# Habitaciones hasta la línea media de las paredes.
	building.add_room("west", "habitación oeste", AABB(Vector3(-HALF_X, 0, -HALF_Z), Vector3(HALF_X, WALL_HEIGHT, 2 * HALF_Z)))
	building.add_room("east", "habitación este", AABB(Vector3(0, 0, -HALF_Z), Vector3(HALF_X, WALL_HEIGHT, 2 * HALF_Z)))
	building.add_portal("front", Building.PortalKind.OPENING, Vector3(FRONT_DOOR_X, 0, -HALF_Z), Vector3.BACK,
		DOOR_WIDTH, DOOR_HEIGHT)
	building.add_portal("inner", Building.PortalKind.DOOR, Vector3(0, 0, INNER_DOOR_Z), Vector3.RIGHT,
		DOOR_WIDTH, DOOR_HEIGHT)
	building.add_portal("back", Building.PortalKind.DOOR, Vector3(BACK_DOOR_X, 0, HALF_Z), Vector3.FORWARD,
		DOOR_WIDTH, DOOR_HEIGHT)
	building.add_window("south_window", Vector3(SOUTH_WINDOW_X, 0, -HALF_Z), Vector3.BACK, WINDOW_WIDTH, WINDOW_SILL, WINDOW_TOP)
	building.add_window("east_window", Vector3(HALF_X, 0, EAST_WINDOW_Z), Vector3.RIGHT, WINDOW_WIDTH, WINDOW_SILL, WINDOW_TOP)
	building.rebuild_graph()
	dispatcher.buildings.append(building)
	building.add_door("inner", DOOR_COLOR)
	building.add_door("back", DOOR_COLOR)
	var problems := building.validate()
	if not problems.is_empty():
		push_error("Casa del laboratorio inválida: %s" % [problems])
	var roof := _box_body("Roof", HOUSE_CENTER + Vector3(0, WALL_HEIGHT + ROOF_THICKNESS * 0.5, 0),
		Vector3(2 * outer_x + 0.3, ROOF_THICKNESS, 2 * (HALF_Z + WALL_THICKNESS * 0.5) + 0.3), ROOF_COLOR)
	roof.position -= HOUSE_CENTER
	building.set_roof(roof)


static func _hole(kind: Dictionary, at: float) -> Dictionary:
	var hole := kind.duplicate()
	hole["at"] = at
	return hole


## Pared recta a lo largo de x (`along_x`) o de z, en `line` (la otra coordenada), de `from` a
## `to`, con huecos (`holes`: {at, width, bottom, top}, ordenados por `at`). JUG-059: un hueco con
## `bottom` > 0 es una ventana: el alféizar, debajo, es cobertura (y corta el navmesh); el dintel,
## encima, no (queda por encima de la cabeza), como el de las puertas.
func _wall_with_holes(wall_name: String, line: float, along_x: bool, from: float, to: float, holes: Array) -> void:
	var start := from
	var index := 0
	for hole: Dictionary in holes:
		var half: float = hole["width"] * 0.5
		var at: float = hole["at"]
		# Las paredes de una sola puerta conservan los nombres de antes (A, B y Lintel).
		var suffix := "" if holes.size() == 1 else str(index)
		_wall_segment(wall_name + "A" + suffix, along_x, line, start, at - half)
		var bottom: float = hole["bottom"]
		var top: float = hole["top"]
		if bottom > 0.0:
			_wall_piece(wall_name + "Sill" + suffix, along_x, line, at, hole["width"], 0.0, bottom, true)
		_wall_piece(wall_name + "Lintel" + suffix, along_x, line, at, hole["width"], top, WALL_HEIGHT, false)
		start = at + half
		index += 1
	_wall_segment(wall_name + "B" + ("" if holes.size() == 1 else str(index)), along_x, line, start, to)


## Trozo de pared de `width` centrado en `at`, de la altura `bottom` a `top`.
func _wall_piece(piece_name: String, along_x: bool, line: float, at: float, width: float, bottom: float, top: float,
		is_cover: bool) -> void:
	var height := top - bottom
	var size := Vector3(width, height, WALL_THICKNESS) if along_x else Vector3(WALL_THICKNESS, height, width)
	var center := Vector3(at, bottom + height * 0.5, line) if along_x else Vector3(line, bottom + height * 0.5, at)
	_add_box(piece_name, HOUSE_CENTER + center, size, 0.0, WALL_COLOR, is_cover)


func _wall_segment(segment_name: String, along_x: bool, line: float, from: float, to: float) -> void:
	var length := to - from
	var middle := (from + to) * 0.5
	var size := Vector3(length, WALL_HEIGHT, WALL_THICKNESS) if along_x else Vector3(WALL_THICKNESS, WALL_HEIGHT, length)
	var center := Vector3(middle, WALL_HEIGHT * 0.5, line) if along_x else Vector3(line, WALL_HEIGHT * 0.5, middle)
	_add_box(segment_name, HOUSE_CENTER + center, size, 0.0, WALL_COLOR, true)


## JUG-065 (D249): en la casa no se salta nada: el alféizar de una ventana mide lo que un muro bajo,
## pero entrar por las ventanas no está pedido y cambiaría el despeje (se entra por las puertas).
func _vaultable(_box_name: String, _size: Vector3) -> bool:
	return false


func _box_body(body_name: String, center: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = center
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	body.add_child(mesh)
	return body


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for spawn in SPAWNS:
		plan.append({"faction_id": FACTION_ID, "position": spawn, "facing": Vector3.BACK})
	return plan


func _start_battle() -> void:
	super._start_battle()
	door_breaching.name = "DoorBreaching"
	$Services.add_child(door_breaching)
	door_breaching.setup(units, [building] as Array[Building], clock, hearing)
	door_breaching.door_breached.connect(func(_building: Building, portal_id: String, kicker_id: String) -> void:
		hud.add_log("[EDIF] %s tumba de una patada la puerta %s" % [kicker_id, portal_id]))
	# JUG-040: entrar despejando las habitaciones.
	clearing.name = "RoomClearing"
	$Services.add_child(clearing)
	clearing.setup(dispatcher, registry, clock, squads, [building] as Array[Building], navigation_region.get_navigation_map(),
		grenades, cover)
	smoke.buildings = [building] as Array[Building]
	dispatcher.set_clearing(clearing)
	# Desde el sur, por donde llegan los azules: la puerta delantera de frente.
	tactical_camera.rotation.y = PI
	tactical_camera.center_on(HOUSE_CENTER + Vector3(0, 0, -3))


func _physics_process(_delta: float) -> void:
	if not is_ready_for_commands:
		return
	var player_inside := false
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
			player_inside = true
	building.set_roof_hidden(player_inside)


func map_rect() -> Rect2:
	return Rect2(-HOUSE_ARENA_SIZE * 0.5, HOUSE_ARENA_SIZE)


func _ready_text() -> String:
	return "Casa de una planta (F4-1): habitaciones oeste y este, entrada delantera (sur) sin puerta; la interior y la trasera (norte), cerradas: se tumban de una patada. La habitación este tiene dos ventanas (se dispara por ellas, no se pasa) y una mesa y un armario. El techo se oculta mientras haya dentro un soldado tuyo. 1 / 2: añadir azul / rojo · Tab: cambiar de bando."
