class_name CellarEntrance
extends RefCounted

## JUG-308 (D622): lo que se ve de una bodega desde fuera, con las medidas de CellarSpec: el cuello de la escalera (paredes
## y techo que bajan hasta el suelo), el remate del frente o sus hombros, la puerta de tablas, el caño de ventilación y el
## montículo de tierra con pasto. La pared del frente y su hueco los pone HouseBuilder, como cualquier pared.
## Las piezas del cuello y la tierra son cuerpos de la planta 1 (se ocultan al mirar la bóveda); el techo del cuello, y la
## tierra que lo tapa, se ocultan con el techo del edificio. JUG-309: la tierra es de CellarEarth; las explosiones la cambian.

const COPING_COLOR: Color = Color(0.56, 0.55, 0.51)
const PIPE_COLOR: Color = Color(0.5, 0.5, 0.48)
const WOOD_COLOR: Color = Color(0.33, 0.27, 0.21)
const IRON_COLOR: Color = Color(0.16, 0.15, 0.14)
const COPING: Vector2 = Vector2(0.06, 0.36)
const COPING_PIECE: float = 0.4
const PLANKS: int = 6
const TUFTS_PER_M2: float = 4.5
const TUFT_DISTANCE: float = 70.0
## Lo que se hunden en la tierra las paredes que apoyan en ella (m).
const FOOTING: float = 0.5
## Lo más que sale la tierra fuera de la bóveda, en una ladera (m).
const MAX_MARGIN: float = 4.4
const LEVEL: float = HouseGenerator.FLOOR_HEIGHT
const T: float = HouseGenerator.WALL_THICKNESS

static var _grass_material: ShaderMaterial

var _builder: HouseBuilder
var _spec: CellarSpec
var _masonry: Material
var _cement: Material
var _roof: StaticBody3D
var _earth: CellarEarth
var _holder: Node3D
var _rng := RandomNumberGenerator.new()


func _init(builder: HouseBuilder) -> void:
	_builder = builder
	_spec = builder.layout.cellar
	_masonry = builder._wall_material("L1S", "S")
	_cement = builder.surfaces.material("render", COPING_COLOR, 0.3)
	_rng.seed = builder.layout.house_seed * 6151 + 11


func build() -> void:
	_holder = Node3D.new()
	_holder.name = "Entrance"
	_builder.building.add_child(_holder)
	_builder.building.add_view_decor(1, _holder)
	_side_walls()
	_front_top()
	if _spec.front:
		_shoulders()
	_neck_roof()
	_door()
	_vent()
	_mound()
	_builder.building.set_roof(_roof)
	# JUG-309: señalar la entrada (con el umbral) o la loma es mandar a la bóveda.
	var neck := _spec.neck
	var room_id := _builder.layout.rooms[0].room_id
	_builder.building.add_entrance(AABB(Vector3(neck.position.x - 0.3, LEVEL - 0.4, neck.position.y - 0.8), Vector3(neck.size.x + 0.6, 3.6,
		_spec.end_z - neck.position.y + 1.1)), room_id)
	_builder.building.add_entrance(AABB(Vector3(-_spec.half.x, LEVEL - 0.1, -_spec.half.y), Vector3(_spec.half.x * 2.0, 3.0, _spec.half.y * 2.0)), room_id)


# --- Cuello ----------------------------------------------------------------------------------

func _side_walls() -> void:
	var neck := _spec.neck
	var from := _spec.behind_front()
	for side: int in 2:
		var x := neck.position.x if side == 0 else neck.end.x - T
		var flat := _builder._house_box("NeckFlat%d" % side, 1, Vector3(x + T * 0.5, 0, (from + _spec.bend_z) * 0.5),
			Vector3(T, _spec.ceiling, _spec.bend_z - from), _masonry, true)
		flat.set_meta(HouseBuilder.WALL_META, "L1S")
		var body := _body("NeckSlope%d" % side)
		_prism(body, [Vector2(_spec.bend_z, 0), Vector2(_spec.end_z, 0), Vector2(_spec.end_z, _spec.roof_under(_spec.end_z)),
			Vector2(_spec.bend_z, _spec.ceiling)], x, x + T, _masonry)
		_place(body)


func _neck_roof() -> void:
	_roof = StaticBody3D.new()
	_roof.name = "Roof"
	var neck := _spec.neck
	var side := 0.0 if _spec.front else 0.1
	var material: Material = _cement if _spec.front else _builder._roof_material()
	var start := _spec.roof_start()
	var thick := CellarSpec.ROOF_THICKNESS
	# La losa sigue bajando hasta que su cara de arriba llega al suelo.
	var last := _spec.roof_end()
	_prism(_roof, [Vector2(start, _spec.ceiling), Vector2(_spec.bend_z, _spec.ceiling), Vector2(_spec.bend_z, _spec.ceiling + thick),
		Vector2(start, _spec.ceiling + thick)], neck.position.x - side, neck.end.x + side, material)
	_prism(_roof, [Vector2(_spec.bend_z, _spec.ceiling), Vector2(last, _spec.roof_under(last)), Vector2(last, _spec.roof_top(last)),
		Vector2(_spec.bend_z, _spec.ceiling + thick)], neck.position.x - side, neck.end.x + side, material)


# --- Frente ----------------------------------------------------------------------------------

## Remate de la pared del frente, por encima del techo del cuello, con su albardilla de cemento.
func _front_top() -> void:
	var line := _spec.top_line()
	if line.is_empty():
		return
	var neck := _spec.neck
	var base := _spec.ceiling
	var x0 := neck.position.x
	var x1 := neck.end.x
	var polygon: Array = [Vector2(x0, base), Vector2(x1, base)]
	for k in range(line.size() - 1, -1, -1):
		polygon.append(line[k])
	var body := _body("FrontTop")
	_panel(body, polygon, neck.position.y, neck.position.y + T, _masonry)
	_coping(line)
	_place(body)


## Paredes a los dos lados del frente, que bajan hacia afuera y sostienen la tierra.
func _shoulders() -> void:
	var neck := _spec.neck
	var long := _spec.shoulder_length()
	for side: float in [-1.0, 1.0]:
		var edge := neck.position.x if side < 0.0 else neck.end.x
		var body := _body("Shoulder%d" % (0 if side < 0.0 else 1))
		var high := Vector2(edge, _spec.shoulder(0.0))
		var low := Vector2(edge + side * long, 0.3)
		# El que queda sobre la bóveda apoya en su losa.
		var base := Vector2(-FOOTING, minf(_ground(low.x, neck.position.y), 0.0) - FOOTING) if side < 0.0 else Vector2.ZERO
		_panel(body, [Vector2(edge, base.x), high, low, Vector2(low.x, base.y)], neck.position.y, neck.position.y + T, _masonry)
		_coping([high, low] as Array[Vector2])
		_place(body)


## Albardilla a lo largo de `line` (x, alto), encima de la pared del frente.
func _coping(line: Array[Vector2]) -> void:
	# JUG-310: en tramos cortos, así cae solo el que perdió la pared que lo sostenía.
	var points: Array[Vector2] = [line[0]]
	for k in line.size() - 1:
		var parts := maxi(1, roundi(line[k].distance_to(line[k + 1]) / COPING_PIECE))
		for n in parts:
			points.append(line[k].lerp(line[k + 1], (n + 1.0) / parts))
	for k in points.size() - 1:
		var from := points[k]
		var to := points[k + 1]
		var along := to - from
		var mesh := MeshInstance3D.new()
		mesh.mesh = SharedMeshes.box(Vector3(snappedf(along.length() + 0.02, 0.001), COPING.x, COPING.y))
		var middle := (from + to) * 0.5
		mesh.transform = Transform3D(Basis(Vector3.BACK, along.angle() if along.x > 0.0 else along.angle() + PI),
			Vector3(middle.x, LEVEL + middle.y + COPING.x * 0.4, _spec.neck.position.y + T * 0.5))
		mesh.material_override = _cement
		_holder.add_child(mesh)


## Marco, umbral y hoja de tablas con herrajes: la del edificio si está cerrada; abierta, solo dibujo, contra el lado.
func _door() -> void:
	var portal := _builder.layout.portals[0]
	var holder := _holder
	var at := portal.center
	var face := at.z - T * 0.5
	var width := HouseGenerator.DOOR_WIDTH
	var tall := HouseGenerator.DOOR_HEIGHT
	var wood := SharedMeshes.color_material(WOOD_COLOR, 0.9)
	for side: float in [-1.0, 1.0]:
		_box(holder, Vector3(at.x + side * (width * 0.5 - 0.03), at.y + tall * 0.5, at.z), Vector3(0.06, tall, T + 0.03), wood)
	_box(holder, Vector3(at.x, at.y + tall - 0.03, at.z), Vector3(width, 0.06, T + 0.03), wood)
	_box(holder, Vector3(at.x, at.y - 0.07, face - 0.35), Vector3(1.5, 0.14, 0.7), _cement)
	var leaf := _builder.building.door_leaf(portal.portal_id)
	if leaf != null:
		_planks(leaf)
		return
	# Hoja abierta hacia afuera, sobre la bisagra del oeste.
	var hinge := Node3D.new()
	hinge.name = "OpenLeaf"
	hinge.position = Vector3(at.x - width * 0.5 + 0.06, at.y, face - 0.02)
	hinge.rotation.y = deg_to_rad(_rng.randf_range(98.0, 125.0))
	holder.add_child(hinge)
	var open := Node3D.new()
	open.position = Vector3((width - 0.04) * 0.5, tall * 0.5 - 0.02, 0)
	hinge.add_child(open)
	_box(open, Vector3.ZERO, Vector3(width - 0.12, tall - 0.08, 0.04), SharedMeshes.color_material(_builder.layout.trim_color.darkened(0.25), 0.9))
	_planks(open)


## Tablas y herrajes sobre las dos caras de una hoja centrada en su origen.
func _planks(leaf: Node3D) -> void:
	var width := HouseGenerator.DOOR_WIDTH - 0.13
	var tall := HouseGenerator.DOOR_HEIGHT - 0.09
	var step := width / PLANKS
	for k in PLANKS:
		var shade := snappedf(_rng.randf_range(0.0, 0.18), 0.03)
		_box(leaf, Vector3(-width * 0.5 + (k + 0.5) * step, -0.01, 0), Vector3(step - 0.012, tall, 0.07),
			SharedMeshes.color_material(_builder.layout.trim_color.darkened(shade), 0.9))
	var iron := SharedMeshes.color_material(IRON_COLOR, 0.6)
	for y: float in [-0.68, 0.68]:
		_box(leaf, Vector3(0, y, 0), Vector3(width - 0.1, 0.05, 0.085), iron)
	_box(leaf, Vector3(width * 0.5 - 0.1, 0.02, 0), Vector3(0.03, 0.16, 0.13), iron)


func _vent() -> void:
	var at := _spec.vent
	var ground := _spec.surface_at(at.x, at.y, _ground(at.x, at.y))
	var tall := ground + 0.75
	var body := _body("Vent")
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.08
	cylinder.height = tall
	shape.shape = cylinder
	shape.position = Vector3(at.x, LEVEL + tall * 0.5, at.y)
	body.add_child(shape)
	_tube(body, Vector3(at.x, LEVEL + tall * 0.5, at.y), 0.075, 0.075, tall, SharedMeshes.color_material(PIPE_COLOR))
	_tube(body, Vector3(at.x, LEVEL + tall + 0.1, at.y), 0.01, 0.17, 0.11, SharedMeshes.color_material(IRON_COLOR.lightened(0.2), 0.6))
	_tube(body, Vector3(at.x, LEVEL + tall + 0.02, at.y), 0.02, 0.02, 0.14, SharedMeshes.color_material(IRON_COLOR, 0.6))
	_place(body)


func _tube(body: Node3D, center: Vector3, top: float, bottom: float, height: float, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = top
	tube.bottom_radius = bottom
	tube.height = height
	tube.radial_segments = 12
	tube.rings = 0
	mesh.mesh = tube
	mesh.position = center
	mesh.material_override = material
	body.add_child(mesh)


# --- Tierra ----------------------------------------------------------------------------------

func _mound() -> void:
	_earth = CellarEarth.new()
	_earth.setup(_builder)
	_builder.building.add_child(_earth)
	var faces := _earth.initial_faces()
	var body := _body("Mound")
	_earth_piece(body, faces["ground"])
	_place(body)
	_earth.body = body
	_tufts(faces["ground"], 1)
	if (faces["neck"] as PackedVector3Array).is_empty():
		return
	# La tierra que tapa el techo del cuello se oculta con él.
	var over := _body("MoundNeck")
	_earth_piece(over, faces["neck"])
	over.transform = _builder._in_region(_builder.building.global_transform)
	_builder.region.add_child(over)
	_builder.bodies.append(over)
	_builder.building.add_roof_part(over)
	_earth.neck_body = over
	_tufts(faces["neck"], -1)


## Terreno en (x, z), sobre el suelo de la entrada.
func _ground(x: float, z: float) -> float:
	return float(_builder.ground_below.call(Vector3(x, 0, z))) - LEVEL if _builder.ground_below.is_valid() else -0.05


## Cortes de `from` a `to` con los obligados en `marks`, a `step` como mucho.
static func lines(from: float, to: float, marks: Array, step: float) -> PackedFloat32Array:
	var fixed: Array[float] = [from, to]
	for mark: float in marks:
		if mark > from + 0.02 and mark < to - 0.02:
			fixed.append(mark)
	fixed.sort()
	var result := PackedFloat32Array([from])
	for k in fixed.size() - 1:
		var length := fixed[k + 1] - fixed[k]
		if length < 0.01:
			continue
		var count := maxi(1, ceili(length / step - 0.001))
		for n in range(1, count + 1):
			result.append(fixed[k] + length * n / count)
	return result


func _earth_piece(body: StaticBody3D, faces: PackedVector3Array) -> void:
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)
	var skin := TerrainSkin.create(_builder.map, faces)
	skin.name = "Earth"
	body.add_child(skin)


## Matas de pasto sobre la tierra (solo dibujo), donde la loma ya se levanta.
func _tufts(faces: PackedVector3Array, level: int) -> void:
	var spots: Array[Transform3D] = []
	for k in range(0, faces.size(), 3):
		var a := faces[k]
		var b := faces[k + 1]
		var c := faces[k + 2]
		var amount := (b - a).cross(c - a).length() * 0.5 * TUFTS_PER_M2
		while amount > 0.0:
			if _rng.randf() < amount:
				var u := _rng.randf()
				var v := _rng.randf()
				if u + v > 1.0:
					u = 1.0 - u
					v = 1.0 - v
				var point := a + (b - a) * u + (c - a) * v
				if _spec.mound_at(point.x, point.z) > 0.12 or point.y - LEVEL - _ground(point.x, point.z) > 0.12:
					var size := _rng.randf_range(0.55, 1.0)
					var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size * _rng.randf_range(0.7, 1.2), size))
					var normal := (c - a).cross(b - a).normalized()
					# El manchón sigue la cuesta, como en MapGrass.
					basis.x.y -= (normal.x * basis.x.x + normal.z * basis.x.z) / maxf(normal.y, 0.4)
					basis.z.y -= (normal.x * basis.z.x + normal.z * basis.z.z) / maxf(normal.y, 0.4)
					spots.append(Transform3D(basis, point))
			amount -= 1.0
	if spots.is_empty():
		return
	if _grass_material == null:
		_grass_material = MapGrass.make_material()
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = MapGrass.CLUMP
	multimesh.instance_count = spots.size()
	for k in spots.size():
		multimesh.set_instance_transform(k, spots[k])
		multimesh.set_instance_color(k, Color.WHITE.darkened(_rng.randf_range(0.0, 0.25)))
	var node := MultiMeshInstance3D.new()
	node.name = "Tufts%d" % maxi(level, 0)
	node.multimesh = multimesh
	node.material_override = _grass_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = TUFT_DISTANCE
	var points := PackedVector3Array()
	for spot in spots:
		points.append(spot.origin)
	_earth.add_tufts(node, points)
	_builder.building.add_child(node)
	_builder.building.add_view_decor(level, node)


# --- Piezas ----------------------------------------------------------------------------------

func _body(body_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = _builder.prefix + body_name
	return body


func _place(body: StaticBody3D) -> void:
	body.transform = _builder._in_region(_builder.building.global_transform)
	_builder.region.add_child(body)
	_builder.bodies.append(body)
	_builder.building.add_level_body(1, body)


static func _box(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = SharedMeshes.box(size)
	mesh.position = center
	mesh.material_override = material
	parent.add_child(mesh)


## Pieza convexa con el perfil `profile` (z, alto) de `x0` a `x1`.
static func _prism(body: StaticBody3D, profile: Array, x0: float, x1: float, material: Material) -> void:
	var near: Array = []
	var far: Array = []
	for point: Vector2 in profile:
		near.append(Vector3(x0, LEVEL + point.y, point.x))
		far.append(Vector3(x1, LEVEL + point.y, point.x))
	_solid(body, near, far, material)


## Pieza convexa con el contorno `outline` (x, alto) de `z0` a `z1`.
static func _panel(body: StaticBody3D, outline: Array, z0: float, z1: float, material: Material) -> void:
	var near: Array = []
	var far: Array = []
	for point: Vector2 in outline:
		near.append(Vector3(point.x, LEVEL + point.y, z0))
		far.append(Vector3(point.x, LEVEL + point.y, z1))
	_solid(body, near, far, material)


static func _solid(body: StaticBody3D, near: Array, far: Array, material: Material) -> void:
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array(near + far)
	shape.shape = hull
	body.add_child(shape)
	var polygons: Array = [near, far]
	var center := Vector3.ZERO
	for k in near.size():
		var next := (k + 1) % near.size()
		polygons.append([near[k], near[next], far[next], far[k]])
		center += near[k] + far[k]
	# JUG-309: al romperse, DestructibleStructure lo cambia por sus piezas.
	body.set_meta(HouseBuilder.HOST_META, true)
	HouseBuilder._mesh(body, "Solid%d" % body.get_child_count(), HouseBuilder._faces(polygons, center / (near.size() * 2)), material)
