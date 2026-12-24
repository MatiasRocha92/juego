class_name LabMedical
extends LabField

## Laboratorio de heridos (D108): un llano de 60 × 60 m sin enemigos para ver a los
## rescatistas y las animaciones de los heridos. Un escuadrón de seis azules en el centro (D121); con las
## herramientas (FieldTools) se añaden abatidos (3), críticos (4, RCP antes de 20 s) y heridos
## leves (5) del bando que manda el jugador, y rojos (2) si se quiere ver el arrastre a
## cubierto. Hay una pared de media altura y sacos terreros para cubrirse, y una rampa de 12°
## que sube a una plataforma: el cuerpo tendido se inclina con el suelo. Cada soldado lleva
## MEDICAL_CHARGES cargas de botiquín, para poder repetir.

const LAB_SIZE: Vector2 = Vector2(60, 60)
const RAMP_DEGREES: float = 12.0
const RAMP_CENTER: Vector3 = Vector3(14, 0.55, 0)
const RAMP_SIZE: Vector3 = Vector3(8, 0.4, 12)
const PLATFORM_CENTER: Vector3 = Vector3(14, 1.0, -9)
const PLATFORM_SIZE: Vector3 = Vector3(8, 2.0, 6)
## Un punto sobre la rampa, a media altura (pruebas y capturas).
const RAMP_POINT: Vector3 = Vector3(14, 0.83, 0)
## Cargas de botiquín de cada soldado (las normales son 1, D102).
const MEDICAL_CHARGES: int = 99
## Tamaño inicial de la cámara ortogonal (m en vertical).
const START_CAMERA_SIZE: float = 16.0
const MEDIC_SPAWNS: Array[Vector2] = [Vector2(-5, 4), Vector2(-3, 4), Vector2(-1, 4), Vector2(1, 4), Vector2(3, 4), Vector2(5, 4)]


func _build_world() -> void:
	battle_seed = DEFAULT_BATTLE_SEED
	_add_box("Ground", Vector3(0, -0.1, 0), Vector3(LAB_SIZE.x, 0.2, LAB_SIZE.y), 0.0, GROUND_COLOR, false)
	_add_box("Wall", Vector3(-8, MID_HEIGHT * 0.5, -6), Vector3(8, MID_HEIGHT, 0.6), 0.0, MID_COLOR, true)
	_add_box("Sandbags", Vector3(4, LOW_HEIGHT * 0.5, -10), Vector3(3, LOW_HEIGHT, 0.8), 0.0, LOW_COLOR, true)
	_add_box("Platform", PLATFORM_CENTER, PLATFORM_SIZE, 0.0, HIGH_COLOR, false)
	_add_ramp()


func _add_ramp() -> void:
	var body := StaticBody3D.new()
	body.name = "Ramp"
	body.position = RAMP_CENTER
	body.rotation_degrees.x = RAMP_DEGREES
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = RAMP_SIZE
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = RAMP_SIZE
	mesh.mesh = box_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = MID_COLOR
	mesh.material_override = material
	body.add_child(mesh)
	navigation_region.add_child(body)


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for spawn in MEDIC_SPAWNS:
		plan.append({"faction_id": FACTION_ID, "position": Vector3(spawn.x, 0, spawn.y), "facing": Vector3.FORWARD})
	return plan


func map_rect() -> Rect2:
	return Rect2(-LAB_SIZE * 0.5, LAB_SIZE)


func _ready_text() -> String:
	return "Laboratorio de heridos listo: %d azules. 3: abatido · 4: crítico (RCP) · 5: herido leve · 1 / 2: azul / rojo · Tab: cambiar de bando. Clic izquierdo en el suelo para colocarlo; los compañeros acuden solos. La rampa (al este) inclina al tendido." % player_units.size()


func _start_battle() -> void:
	super._start_battle()
	# Cerca, para ver las animaciones (la rueda aleja).
	tactical_camera.camera.size = START_CAMERA_SIZE


## Para poder repetir sin quedarse sin botiquines: cada soldado del laboratorio lleva muchos.
func _create_soldier(faction_id: String, position: Vector3, facing: Vector3, roster: bool = true) -> Soldier:
	var soldier := super._create_soldier(faction_id, position, facing, roster)
	soldier.supplies.charges = MEDICAL_CHARGES
	return soldier
