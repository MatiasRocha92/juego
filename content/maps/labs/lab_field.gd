class_name LabField
extends Lab

## Campo de pruebas (RTS-005): arena de 80 × 120 m (z de −60 a 60) con coberturas de
## superficie (CoverVolume: puestos en toda la cara, D080) de tres alturas:
## - bajas (1 m): sacos terreros y cajas, se dispara por encima;
## - de media altura (1,3 m): paredes largas y cortas, como las de los otros laboratorios;
## - altas (2,5–3 m): muros, pilares, una esquina en L y un bloque grande; no se dispara
##   por encima, se asoma por los extremos.
## El lado de A (sur) y el de B (norte) son el mismo trazado girado 180° alrededor del
## centro, y en tierra de nadie hay coberturas sueltas. Cada bando aparece con un escuadrón de seis (D121)
## por delante de su línea principal (a 38 m del otro) y sin órdenes: deciden solos.
## Herramientas (FieldTools): añadir azules o rojos con un clic en el suelo y cambiar el
## bando que manda el jugador (D083).

const HOSTILE_FACTION_ID: String = "B"
const ARENA_SIZE: Vector2 = Vector2(80, 120)
const LOW_HEIGHT: float = 1.0
const MID_HEIGHT: float = 1.3
const HIGH_HEIGHT: float = 2.5
const LOW_COLOR: Color = Color(0.66, 0.58, 0.42)
const MID_COLOR: Color = Color(0.62, 0.58, 0.5)
const HIGH_COLOR: Color = Color(0.55, 0.55, 0.57)
const GROUND_COLOR: Color = Color(0.36, 0.42, 0.26)
## Coberturas del lado de A (y de tierra de nadie, z < 0): [nombre, centro (x, z), tamaño
## (ancho en x, alto, fondo en z), giro en grados]. El lado de B es su giro de 180°.
const SOUTH_LAYOUT: Array = [
	# Línea principal (z = −25): dos paredes largas de media altura y un muro alto en medio.
	["MainWallWest", Vector2(-14, -25), Vector3(10, MID_HEIGHT, 0.6), 0.0],
	["MainTallWall", Vector2(0, -25), Vector3(6, HIGH_HEIGHT, 0.6), 0.0],
	["MainWallEast", Vector2(14, -25), Vector3(10, MID_HEIGHT, 0.6), 0.0],
	# Por delante: cajas sueltas y sacos terreros.
	["CrateWest", Vector2(-24, -19), Vector3(1.2, LOW_HEIGHT, 1.2), 0.0],
	["CrateCenter", Vector2(-5, -18), Vector3(1.2, LOW_HEIGHT, 1.2), 0.0],
	["CrateEast", Vector2(7, -19), Vector3(1.2, LOW_HEIGHT, 1.2), 15.0],
	["SandbagsWest", Vector2(-9, -12), Vector3(3, LOW_HEIGHT, 0.8), 0.0],
	["SandbagsEast", Vector2(10, -11), Vector3(3, LOW_HEIGHT, 0.8), -10.0],
	["ShortWallFront", Vector2(-18, -10), Vector3(4, MID_HEIGHT, 0.6), 0.0],
	# Por detrás y en los flancos: pilares, esquina en L y un bloque grande.
	["PillarWest", Vector2(-22, -31), Vector3(1.2, HIGH_HEIGHT, 1.2), 0.0],
	["PillarEast", Vector2(22, -31), Vector3(1.2, HIGH_HEIGHT, 1.2), 0.0],
	["CornerNorth", Vector2(27, -36), Vector3(6, HIGH_HEIGHT, 0.6), 0.0],
	["CornerSide", Vector2(29.7, -39), Vector3(0.6, HIGH_HEIGHT, 6.6), 0.0],
	["Block", Vector2(-28, -42), Vector3(8, 3.0, 6), 0.0],
	["ShortWallRear", Vector2(4, -36), Vector3(4, MID_HEIGHT, 0.6), 30.0],
	# Tierra de nadie (lado sur; el norte es el giro).
	["NoMansWall", Vector2(-12, -4), Vector3(4, MID_HEIGHT, 0.6), 0.0],
	["NoMansCrate", Vector2(2, -6), Vector3(1.2, LOW_HEIGHT, 1.2), 0.0],
	["NoMansPillar", Vector2(-27, -3), Vector3(1.2, HIGH_HEIGHT, 1.2), 0.0],
]
## Aparición de A (un escuadrón de seis, D121), 6 m por delante de su línea principal y a 38 m de B: entran en contacto
## al empezar y tienen que cubrirse. La de B es el giro.
const SOUTH_SPAWNS: Array[Vector2] = [Vector2(-15, -19), Vector2(-11, -19), Vector2(11, -19), Vector2(15, -19),
	Vector2(-7, -20), Vector2(4, -20)]


func _build_world() -> void:
	# Cada vez una batalla distinta (D086); la semilla sale en el registro para repetirla.
	battle_seed = randi()
	_add_box("Ground", Vector3(0, -0.1, 0), Vector3(ARENA_SIZE.x, 0.2, ARENA_SIZE.y), 0.0, GROUND_COLOR, false)
	for side in [1.0, -1.0]:
		var prefix := "South" if side > 0.0 else "North"
		for entry: Array in SOUTH_LAYOUT:
			var center: Vector2 = entry[1] * side
			var size: Vector3 = entry[2]
			var yaw: float = entry[3] + (0.0 if side > 0.0 else 180.0)
			_add_box(prefix + entry[0], Vector3(center.x, size.y * 0.5, center.y), size, yaw, _color_for(size.y), true)


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for spawn in SOUTH_SPAWNS:
		plan.append({"faction_id": FACTION_ID, "position": Vector3(spawn.x, 0, spawn.y), "facing": Vector3.BACK})
	for spawn in SOUTH_SPAWNS:
		plan.append({"faction_id": HOSTILE_FACTION_ID, "position": Vector3(-spawn.x, 0, -spawn.y), "facing": Vector3.FORWARD})
	return plan


## Frente por defecto de cada bando al añadirlo: hacia el otro lado.
static func facing_of(faction_id: String) -> Vector3:
	return Vector3.BACK if faction_id == FACTION_ID else Vector3.FORWARD


func _start_battle() -> void:
	var tools := FieldTools.new()
	tools.name = "FieldTools"
	var layer := CanvasLayer.new()
	layer.name = "FieldToolsLayer"
	add_child(layer)
	layer.add_child(tools)
	tools.setup(self)


func _color_for(height: float) -> Color:
	if height <= LOW_HEIGHT:
		return LOW_COLOR
	return MID_COLOR if height <= MID_HEIGHT else HIGH_COLOR


func _add_box(box_name: String, center: Vector3, size: Vector3, yaw_degrees: float, color: Color,
		is_cover: bool) -> void:
	var body := StaticBody3D.new()
	body.name = box_name
	body.position = center
	body.rotation_degrees.y = yaw_degrees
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
	if is_cover:
		var volume := CoverVolume.new()
		volume.name = "CoverVolume"
		body.add_child(volume)
		# JUG-065 (D249): las coberturas bajas y finas (sacos terreros, muros bajos) se saltan.
		if _vaultable(box_name, size):
			var vault := VaultVolume.new()
			vault.name = "VaultVolume"
			body.add_child(vault)
	navigation_region.add_child(body)


## JUG-065 (D249): si la cobertura `box_name` de tamaño `size` se salta (enlaces de salto).
func _vaultable(_box_name: String, size: Vector3) -> bool:
	return VaultVolume.is_vaultable(size)


func map_rect() -> Rect2:
	return Rect2(-ARENA_SIZE * 0.5, ARENA_SIZE)


func _ready_text() -> String:
	return "Campo principal integrado: combate, cobertura, asomo, posturas, espacio del fusil y rescate activos. %d soldados del Bando %s y %d del Bando %s; %d superficies de cobertura. 1/2: normales · 6/7: prueba inmortal · Tab: bando. Semilla %d." % [
		player_units.size(), FACTION_ID, hostile_units.size(), HOSTILE_FACTION_ID, cover.surfaces().size(), battle_seed]
