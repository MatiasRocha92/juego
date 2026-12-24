class_name SoundTestHouse
extends RefCounted

## Casa de prueba del sonido (JUG-197, S-4), armada por código para las pruebas, la demostración
## `tools/listen_sound_indoor.gd` y la medición `tools/probe_sound_load.gd`. Geometría provisional: no
## es contenido del juego.
##
## Una habitación de 8 × 6 m y 2,8 m de alto, con su centro en `center`:
## - pared sur (−z) con la puerta de 1,2 m (cerrada al armarla: hoja con colisión);
## - pared norte (+z) entera; `break_wall` le abre una brecha de 2 m (como StructureService: un portal
##   OPENING con el nombre «BREACH-…»);
## - pared este (+x) con una ventana de 1,2 m si se pide `with_window` (si no, entera);
## - pared oeste entera y techo.
## Cada pared es un cuerpo propio: el rayo de las paredes (WallCount) cuenta cada una.

const HALF_X: float = 4.0
const HALF_Z: float = 3.0
const HEIGHT: float = 2.8
const THICKNESS: float = 0.25
const DOOR_WIDTH: float = 1.2
const DOOR_HEIGHT: float = 2.1
const WINDOW_WIDTH: float = 1.2
const WINDOW_SILL: float = 0.9
const WINDOW_TOP: float = 2.0
const BREACH_WIDTH: float = 2.0
const DOOR_PORTAL: String = "front"
const WINDOW_ID: String = "east_window"
const COLOR_WALL: Color = Color(0.74, 0.68, 0.58)


## Arma la casa como hija de `parent` (que ya está en el árbol) y la devuelve.
static func build(parent: Node3D, center: Vector3, with_window: bool = false, building_id: String = "BLD-SOUND") -> Building:
	var building := Building.new()
	building.name = "SoundHouse_%s" % building_id
	building.building_id = building_id
	parent.add_child(building)
	building.global_position = center
	var side := HALF_X - DOOR_WIDTH * 0.5
	# Sur, con la puerta en el medio y su dintel.
	_wall(building, "SouthLeft", Vector3(-HALF_X + side * 0.5, HEIGHT * 0.5, -HALF_Z), Vector3(side, HEIGHT, THICKNESS))
	_wall(building, "SouthRight", Vector3(HALF_X - side * 0.5, HEIGHT * 0.5, -HALF_Z), Vector3(side, HEIGHT, THICKNESS))
	_wall(building, "SouthLintel", Vector3(0, (HEIGHT + DOOR_HEIGHT) * 0.5, -HALF_Z),
		Vector3(DOOR_WIDTH, HEIGHT - DOOR_HEIGHT, THICKNESS))
	_wall(building, "North", Vector3(0, HEIGHT * 0.5, HALF_Z), Vector3(2.0 * HALF_X + THICKNESS, HEIGHT, THICKNESS))
	_wall(building, "West", Vector3(-HALF_X, HEIGHT * 0.5, 0), Vector3(THICKNESS, HEIGHT, 2.0 * HALF_Z))
	if with_window:
		var piece := HALF_Z - WINDOW_WIDTH * 0.5
		_wall(building, "EastLeft", Vector3(HALF_X, HEIGHT * 0.5, -HALF_Z + piece * 0.5), Vector3(THICKNESS, HEIGHT, piece))
		_wall(building, "EastRight", Vector3(HALF_X, HEIGHT * 0.5, HALF_Z - piece * 0.5), Vector3(THICKNESS, HEIGHT, piece))
		_wall(building, "EastSill", Vector3(HALF_X, WINDOW_SILL * 0.5, 0), Vector3(THICKNESS, WINDOW_SILL, WINDOW_WIDTH))
		_wall(building, "EastLintel", Vector3(HALF_X, (HEIGHT + WINDOW_TOP) * 0.5, 0),
			Vector3(THICKNESS, HEIGHT - WINDOW_TOP, WINDOW_WIDTH))
	else:
		_wall(building, "East", Vector3(HALF_X, HEIGHT * 0.5, 0), Vector3(THICKNESS, HEIGHT, 2.0 * HALF_Z))
	_wall(building, "Roof", Vector3(0, HEIGHT + 0.1, 0), Vector3(2.0 * HALF_X + 0.6, 0.2, 2.0 * HALF_Z + 0.6))
	building.add_room("room", "habitación", AABB(Vector3(-HALF_X, 0, -HALF_Z), Vector3(2.0 * HALF_X, HEIGHT, 2.0 * HALF_Z)))
	building.add_portal(DOOR_PORTAL, Building.PortalKind.DOOR, Vector3(0, 0, -HALF_Z), Vector3.BACK, DOOR_WIDTH, DOOR_HEIGHT)
	if with_window:
		building.add_window(WINDOW_ID, Vector3(HALF_X, 0, 0), Vector3.RIGHT, WINDOW_WIDTH, WINDOW_SILL, WINDOW_TOP)
	building.rebuild_graph()
	building.add_door(DOOR_PORTAL, Color(0.42, 0.3, 0.2))
	return building


## Tumba la puerta (como la patada de DoorBreaching): sube la revisión del edificio.
static func open_door(building: Building) -> void:
	building.break_door(DOOR_PORTAL, Vector3.FORWARD)


## Rompe la pared norte: la cambia por dos trozos con un hueco de BREACH_WIDTH en el medio y agrega el
## portal de la brecha, como hace StructureService con una pared rota.
static func break_wall(building: Building) -> void:
	var north := building.get_node_or_null(^"North")
	if north == null:
		return
	building.remove_child(north)
	north.free()
	var piece := HALF_X + THICKNESS * 0.5 - BREACH_WIDTH * 0.5
	_wall(building, "NorthLeft", Vector3(-HALF_X - THICKNESS * 0.5 + piece * 0.5, HEIGHT * 0.5, HALF_Z),
		Vector3(piece, HEIGHT, THICKNESS))
	_wall(building, "NorthRight", Vector3(HALF_X + THICKNESS * 0.5 - piece * 0.5, HEIGHT * 0.5, HALF_Z),
		Vector3(piece, HEIGHT, THICKNESS))
	building.add_portal("%s-1" % StructureService.BREACH_PREFIX, Building.PortalKind.OPENING, Vector3(0, 0, HALF_Z),
		Vector3.BACK, BREACH_WIDTH, HEIGHT)
	building.rebuild_graph()


static func _wall(building: Building, wall_name: String, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = wall_name
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = SharedMeshes.box(size)
	mesh.material_override = SharedMeshes.color_material(COLOR_WALL)
	body.add_child(mesh)
	building.add_child(body)
