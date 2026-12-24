class_name SoundLab
extends Node3D

## JUG-196 (S-1e, doc 20 §9): laboratorio de sonido del modo DEV. Un campo grande (3 km de lado) con
## una casa, la cámara táctica de siempre, el sonido del jugador (SoundService) y su interfaz
## (SoundLabHud). Sirve para probar las fichas y grabaciones del usuario sin tocar código: elegir un
## sonido, ponerlo a una distancia y dirección, cambiar el entorno, dispararlo y ver la demora, la
## banda de lejanía, el eco y las voces en uso. Se escucha desde el punto del suelo en el centro de la
## pantalla (D409). Es solo presentación: no hay simulación de batalla.
## Clic izquierdo en el suelo: mover la fuente. Geometría provisional.

const GROUND_SIZE_M: float = 3200.0
## La cámara puede ir hasta la fuente más lejana del mapa de escucha.
const CAMERA_LIMIT_M: float = 1500.0
const HOUSE_CENTER: Vector3 = Vector3(16.0, 0.0, -6.0)
const HOUSE_SIZE: Vector3 = Vector3(9.0, 3.2, 7.0)
const FLASH_SECONDS: float = 0.12

var sound := SoundService.new()
var controller := SoundLabController.new()
var hud := SoundLabHud.new()
## Recibe las explosiones del laboratorio para el sonido (no se configura: solo su señal).
var explosion_relay := ExplosionService.new()
## La casa (S-4: el sonido sabe si la fuente está adentro).
var building: Building

var _source_marker: Node3D
var _listener_marker: Node3D
var _link: MeshInstance3D
var _flash: OmniLight3D
var _flash_ball: MeshInstance3D
var _flash_left: float = 0.0

@onready var camera: TacticalCamera = $TacticalCamera


func _ready() -> void:
	camera.bounds_half_extent = CAMERA_LIMIT_M
	_build_ground()
	_build_house()
	_build_markers()
	sound.name = "SoundService"
	add_child(sound)
	sound.setup(camera)
	sound.buildings = [building] as Array[Building]
	explosion_relay.name = "ExplosionRelay"
	add_child(explosion_relay)
	controller.setup(sound, explosion_relay)
	controller.place_relative(100.0, 0.0)
	controller.fired.connect(_on_fired)
	controller.impacted.connect(_on_impacted)
	hud.name = "SoundLabHud"
	add_child(hud)
	hud.build(controller, camera)


func _process(delta: float) -> void:
	controller.process(delta)
	_place_markers()
	if _flash_left > 0.0:
		_flash_left -= delta
		_flash.visible = _flash_left > 0.0
		_flash_ball.visible = _flash.visible


func _exit_tree() -> void:
	controller.close()


## Clic izquierdo en el suelo (fuera de los paneles): la fuente va ahí.
func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	var point: Variant = ground_point_at(button.position)
	if point == null:
		return
	controller.place_source(point)
	get_viewport().set_input_as_handled()


## Punto del suelo (y = 0) bajo `screen_position`, o null si se mira al cielo.
func ground_point_at(screen_position: Vector2) -> Variant:
	var view := camera.camera
	var origin := view.project_ray_origin(screen_position)
	var direction := view.project_ray_normal(screen_position)
	return Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)


func _on_fired(shot: SoundLabController.Shot) -> void:
	# JUG-199: mortero, artillería y Grad: el fogonazo se ve cuando cae, no cuando dispara la pieza.
	if shot.entry == null or shot.in_flight():
		return
	_flash_at(shot, shot.source)


func _on_impacted(shot: SoundLabController.Shot, point: Vector3) -> void:
	_flash_at(shot, point)


func _flash_at(shot: SoundLabController.Shot, point: Vector3) -> void:
	var big := shot.entry.kind == SoundLabController.Kind.EXPLOSION
	_flash.position = point + Vector3(0.0, 1.5, 0.0)
	_flash.omni_range = 18.0 if big else 6.0
	_flash_ball.position = _flash.position
	_flash_ball.scale = Vector3.ONE * (2.5 if big else 0.6)
	_flash_left = FLASH_SECONDS
	_flash.visible = true
	_flash_ball.visible = true


func _place_markers() -> void:
	var listener := controller.listener_point()
	_listener_marker.position = listener
	_source_marker.position = controller.source_position
	var offset := controller.source_position - listener
	offset.y = 0.0
	var length := offset.length()
	_link.visible = length > 1.0
	if _link.visible:
		_link.position = listener + offset * 0.5 + Vector3(0.0, 0.05, 0.0)
		_link.basis = Basis(Vector3.UP, atan2(offset.x, offset.z)) * Basis.from_scale(Vector3(1.0, 1.0, length))


func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(GROUND_SIZE_M, 1.0, GROUND_SIZE_M)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE_M, GROUND_SIZE_M)
	mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#5B6B45")
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var texture := NoiseTexture2D.new()
	texture.noise = noise
	# Poco contraste: manchas suaves de pasto, no una alfombra.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.84, 0.86, 0.80))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	texture.color_ramp = ramp
	texture.seamless = true
	texture.width = 256
	texture.height = 256
	material.albedo_texture = texture
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(0.02, 0.02, 0.02)
	material.roughness = 1.0
	mesh.material_override = material
	body.add_child(mesh)
	# Algunos árboles sueltos para tener referencia de distancia al mover la cámara.
	var rng := RandomNumberGenerator.new()
	rng.seed = 196
	for i in 140:
		var reach := 70.0 if i < 50 else 300.0
		var at := Vector3(rng.randf_range(-reach, reach), 0.0, rng.randf_range(-reach, reach))
		if at.distance_to(HOUSE_CENTER) < 12.0 or at.length() < 15.0:
			continue
		add_child(_tree(at, rng.randf_range(0.8, 1.3)))


func _tree(at: Vector3, size: float) -> Node3D:
	var root := Node3D.new()
	root.position = at
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.18 * size
	trunk_mesh.bottom_radius = 0.25 * size
	trunk_mesh.height = 2.4 * size
	trunk.mesh = trunk_mesh
	trunk.position.y = 1.2 * size
	trunk.material_override = _flat(Color("#5A4632"))
	root.add_child(trunk)
	var crown := MeshInstance3D.new()
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.8 * size
	crown_mesh.height = 3.2 * size
	crown.mesh = crown_mesh
	crown.position.y = 3.6 * size
	crown.material_override = _flat(Color("#3F5530"))
	root.add_child(crown)
	return root


## Casa simple (cuatro paredes con puerta y techo), con colisión: las balas que paran en ella suenan a
## ladrillo según las reglas del sonido. JUG-197 (S-4): es un Building con una habitación y la puerta
## como hueco; el sonido la conoce (`sound.buildings`): con la fuente adentro (clic dentro de la casa)
## suena apagado, o claro si sale por la puerta hacia el punto de escucha.
func _build_house() -> void:
	building = Building.new()
	building.name = "HouseBuilding"
	building.building_id = "BLD-SOUND-LAB"
	building.position = HOUSE_CENTER
	add_child(building)
	var house := StaticBody3D.new()
	house.name = "House"
	building.add_child(house)
	var wall := _flat(Color("#B9A98C"))
	var t := 0.3
	var w := HOUSE_SIZE.x
	var d := HOUSE_SIZE.z
	var h := HOUSE_SIZE.y
	_box(house, Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, t), wall)
	_box(house, Vector3(-w * 0.5, h * 0.5, 0), Vector3(t, h, d), wall)
	_box(house, Vector3(w * 0.5, h * 0.5, 0), Vector3(t, h, d), wall)
	# Frente con una puerta de 1,2 m.
	var side := (w - 1.2) * 0.5
	_box(house, Vector3(-w * 0.5 + side * 0.5, h * 0.5, d * 0.5), Vector3(side, h, t), wall)
	_box(house, Vector3(w * 0.5 - side * 0.5, h * 0.5, d * 0.5), Vector3(side, h, t), wall)
	_box(house, Vector3(0, h - 0.4, d * 0.5), Vector3(1.2, 0.8, t), wall)
	_box(house, Vector3(0, h + 0.15, 0), Vector3(w + 0.6, 0.3, d + 0.6), _flat(Color("#7A4A38")))
	house.set_meta(&"sound_material", "brick")
	building.add_room("room", "casa", AABB(Vector3(-w * 0.5, 0, -d * 0.5), Vector3(w, h, d)))
	building.add_portal("front", Building.PortalKind.OPENING, Vector3(0, 0, d * 0.5), Vector3.BACK, 1.2, h - 0.8)
	building.rebuild_graph()


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = at
	mesh.material_override = material
	parent.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	shape.position = at
	parent.add_child(shape)


func _build_markers() -> void:
	# Fuente: un poste ámbar con una bola arriba.
	_source_marker = Node3D.new()
	_source_marker.name = "SourceMarker"
	add_child(_source_marker)
	var accent := _glow(DevTheme.ACCENT)
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.12
	pole_mesh.bottom_radius = 0.12
	pole_mesh.height = 3.0
	pole.mesh = pole_mesh
	pole.position.y = 1.5
	pole.material_override = accent
	_source_marker.add_child(pole)
	var ball := MeshInstance3D.new()
	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = 0.6
	ball_mesh.height = 1.2
	ball.mesh = ball_mesh
	ball.position.y = 3.3
	ball.material_override = accent
	_source_marker.add_child(ball)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.6
	ring_mesh.outer_radius = 1.9
	ring.mesh = ring_mesh
	ring.scale = Vector3(1.0, 0.05, 1.0)
	ring.position.y = 0.05
	ring.material_override = accent
	_source_marker.add_child(ring)
	# Punto de escucha: una cruz blanca en el suelo con un anillo.
	_listener_marker = Node3D.new()
	_listener_marker.name = "ListenerMarker"
	add_child(_listener_marker)
	var white := _glow(DevTheme.TEXT)
	for along_x: bool in [true, false]:
		var bar := MeshInstance3D.new()
		var bar_mesh := BoxMesh.new()
		bar_mesh.size = Vector3(2.4, 0.04, 0.2) if along_x else Vector3(0.2, 0.04, 2.4)
		bar.mesh = bar_mesh
		bar.position.y = 0.03
		bar.material_override = white
		_listener_marker.add_child(bar)
	var listener_ring := MeshInstance3D.new()
	var listener_ring_mesh := TorusMesh.new()
	listener_ring_mesh.inner_radius = 1.7
	listener_ring_mesh.outer_radius = 1.9
	listener_ring.mesh = listener_ring_mesh
	listener_ring.scale = Vector3(1.0, 0.05, 1.0)
	listener_ring.position.y = 0.04
	listener_ring.material_override = white
	_listener_marker.add_child(listener_ring)
	# Línea en el suelo entre el punto de escucha y la fuente.
	_link = MeshInstance3D.new()
	_link.name = "SourceLink"
	var link_mesh := BoxMesh.new()
	link_mesh.size = Vector3(0.15, 0.02, 1.0)
	_link.mesh = link_mesh
	var link_material := _glow(DevTheme.ACCENT)
	link_material.albedo_color = Color(DevTheme.ACCENT, 0.55)
	link_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_link.material_override = link_material
	add_child(_link)
	# Fogonazo: se ve al disparar; el sonido llega después (la demora).
	_flash = OmniLight3D.new()
	_flash.name = "Flash"
	_flash.light_color = Color("#FFD9A0")
	_flash.light_energy = 6.0
	_flash.visible = false
	add_child(_flash)
	_flash_ball = MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.5
	flash_mesh.height = 1.0
	_flash_ball.mesh = flash_mesh
	_flash_ball.material_override = _glow(Color("#FFE2B0"))
	_flash_ball.visible = false
	add_child(_flash_ball)


static func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	return material


static func _glow(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
