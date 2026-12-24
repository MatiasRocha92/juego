class_name LabCasualty
extends LabField

## Laboratorio de rescate (RTS-012, D103): el campo de pruebas con un patio en el rincón
## sureste para el arrastre. Solo para pruebas.
## - Muro alto (2,5 m) en z = −52, de x = 18 a 40, con una puerta estrecha (1,5 m, centro
##   x = 26: con celdas de 0,25 m pasa un soldado, no la pareja) y otra ancha (2,6 m,
##   centro x = 34). Sus puestos de la cara sur protegen de lo que hay al norte.
## - Corral de muretes (0,35 m) de 2,6 × 2,6 m centrado en (21, −48), con una entrada de
##   1,5 m al este: dentro cabe el navmesh de pareja, pero no sale por la entrada.
## - Carril de arrastre (D104): pared de 1,3 m en z = −57, de x = 3 a 13. Con la amenaza en
##   DRAG_LANE_THREAT, quien cae al oeste de la pared está a la vista, y la ruta pegada a su
##   cara sur queda oculta casi entera: arrastrar compensa frente a tratar en el sitio.

const YARD_HEIGHT: float = 2.5
const DOOR_WALL_Z: float = -52.0
const NARROW_DOOR_X: float = 26.0
const WIDE_DOOR_X: float = 34.0
const PEN_CENTER: Vector2 = Vector2(21, -48)
const PEN_WALL_HEIGHT: float = 0.35
const DRAG_LANE_Z: float = -57.0
const DRAG_LANE_THREAT: Vector3 = Vector3(16, 0, -45)
const DRAG_LANE_VICTIM: Vector3 = Vector3(-1, 0, -58.5)
## [nombre, centro (x, z), tamaño (x, alto, z), cobertura].
const YARD_LAYOUT: Array = [
	["DoorWallWest", Vector2(21.625, DOOR_WALL_Z), Vector3(7.25, YARD_HEIGHT, 0.6), true],
	["DoorWallMiddle", Vector2(29.725, DOOR_WALL_Z), Vector3(5.95, YARD_HEIGHT, 0.6), true],
	["DoorWallEast", Vector2(37.65, DOOR_WALL_Z), Vector3(4.7, YARD_HEIGHT, 0.6), true],
	["PenNorth", Vector2(21, -46.55), Vector3(3.2, PEN_WALL_HEIGHT, 0.3), false],
	["PenSouth", Vector2(21, -49.45), Vector3(3.2, PEN_WALL_HEIGHT, 0.3), false],
	["PenWest", Vector2(19.55, -48), Vector3(0.3, PEN_WALL_HEIGHT, 2.6), false],
	["PenEastNorth", Vector2(22.45, -46.9), Vector3(0.3, PEN_WALL_HEIGHT, 0.7), false],
	["PenEastSouth", Vector2(22.45, -49.1), Vector3(0.3, PEN_WALL_HEIGHT, 0.7), false],
	["DragLaneWall", Vector2(8, DRAG_LANE_Z), Vector3(10, 1.3, 0.6), true],
]


func _build_world() -> void:
	super._build_world()
	for entry: Array in YARD_LAYOUT:
		var center: Vector2 = entry[1]
		var size: Vector3 = entry[2]
		_add_box("Yard" + entry[0], Vector3(center.x, size.y * 0.5, center.y), size, 0.0, _color_for(size.y), entry[3])
