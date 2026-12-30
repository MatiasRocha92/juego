class_name HouseFloor
extends RefCounted

## JUG-334 (D648): el piso de la planta baja de una casa sin bodega se rompe con un impacto directo: un cráter de tierra dentro de la
## casa, con el borde de tablas partidas y pocos cascotes. El piso es la caja del cimiento (HouseBuilder._build_foundation): al
## romperse pasa a cajas alrededor del hueco, y en el hueco va un cuenco de tierra con su colisión, así que se puede pasar por él.
## Bajo una pared en pie y bajo la escalera el piso no se rompe. El borde sin pared (la terraza de la casa en L, una fachada caída) sí:
## ahí la tierra baja hasta el terreno de afuera.

const STEP: float = 0.25
## Cráter más chico que esto (m, ExplosiveDefinition.crater_radius) no rompe el piso.
const MIN_RADIUS: float = 0.7
## La losa y las tablas gastan parte de la carga: el cráter, más chico que afuera.
const RADIUS_SHARE: float = 0.62
const DEPTH_SHARE: float = 0.68
const MAX_DEPTH: float = 0.95
## Hondo como mucho (parte del radio): con más, la ladera pasa de lo que un soldado puede caminar.
const MAX_STEEP: float = 0.42
## Altura del estallido sobre el piso (m) que cuenta como impacto directo.
const REACH_UP: float = 0.9
const REACH_DOWN: float = 0.6
## Grueso del piso a la vista en el borde del hueco.
const LIP: float = 0.1
## Un impacto afuera, a menos de esta parte del radio del borde, también lo rompe.
const OUTSIDE_SHARE: float = 0.75
## Pendiente con que la tierra llega al terreno de afuera.
const BANK: float = 0.8
const MAX_CRATERS: int = 24
const BOARD_COLOR := Color(0.36, 0.26, 0.17)
const SOIL_COLOR := Color(0.27, 0.2, 0.14)

var service: StructureService
var structure: DestructibleStructure
## [x, z, radio, hondo] en el marco de la casa.
var craters: Array[PackedFloat32Array] = []
var nx: int = 0
var nz: int = 0
var step := Vector2.ONE
var half := Vector2.ZERO
var broken := PackedByteArray()

var _body: StaticBody3D
var _thickness: float = 0.0
var _plinth: MeshInstance3D
var _boards: MeshInstance3D
var _stairs: Array[Rect2] = []
var _bowl: StaticBody3D
var _noise := FastNoiseLite.new()
## Lo que falta rehacer (se reparte en pasos para no dar tirones) y la altura de la tierra en cada esquina ya calculada.
var _stage: int = 0
var _view: MeshInstance3D
var _heights := PackedFloat32Array()
## Borde roto: puntos del contorno (x, z) con la altura del terreno de afuera (y).
var _bank := PackedVector3Array()
var _cement := Color.GRAY
var _spots: Array[Vector2] = []
var _rims: Array[Array] = []


## Null si la casa no tiene un piso que se pueda romper.
static func of(owner: StructureService, target: DestructibleStructure, builder: HouseBuilder) -> HouseFloor:
	if builder.layout.cellar != null:
		return null
	for body in builder.bodies:
		if is_instance_valid(body) and str(body.name) == builder.prefix + "Foundation":
			var made := HouseFloor.new()
			made._setup(owner, target, builder, body)
			return made if made._body != null else null
	return null


func _setup(owner: StructureService, target: DestructibleStructure, builder: HouseBuilder, body: StaticBody3D) -> void:
	service = owner
	structure = target
	for child in body.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			var size := ((child as CollisionShape3D).shape as BoxShape3D).size
			half = Vector2(size.x, size.z) * 0.5
			_thickness = size.y
		elif child.name == &"Floor":
			_boards = child
		elif child is MeshInstance3D:
			_plinth = child
	if _plinth == null or _thickness <= 0.0:
		return
	_body = body
	_cement = builder.layout.plinth_color
	nx = maxi(roundi(half.x * 2.0 / STEP), 1)
	nz = maxi(roundi(half.y * 2.0 / STEP), 1)
	step = Vector2(half.x * 2.0 / nx, half.y * 2.0 / nz)
	broken.resize(nx * nz)
	for stair in builder.layout.stairs:
		if stair.level == 0:
			_stairs.append(Rect2(stair.x0, minf(stair.foot_z, stair.top_z), stair.x1 - stair.x0, absf(stair.top_z - stair.foot_z)).grow(0.1))
	_noise.seed = hash(str(target.name))
	_noise.frequency = 1.1


## Impacto en `point` (mundo) con el cráter que dejaría en el terreno. Devuelve si es directo contra el piso.
func hit(point: Vector3, radius: float, depth: float) -> bool:
	if radius < MIN_RADIUS or craters.size() >= MAX_CRATERS or not is_instance_valid(_body):
		return false
	var at := structure.global_transform.affine_inverse() * point
	var out := maxf(absf(at.x) - half.x, absf(at.z) - half.y)
	if at.y > REACH_UP or at.y < -(REACH_DOWN if out < 0.0 else _thickness + 0.3) or out > radius * RADIUS_SHARE * OUTSIDE_SHARE:
		return false
	craters.append(PackedFloat32Array([at.x, at.z, radius * RADIUS_SHARE, clampf(depth * DEPTH_SHARE, 0.15, minf(MAX_DEPTH, radius * RADIUS_SHARE * MAX_STEEP))]))
	return true


func is_open(at: Vector3) -> bool:
	var x := floori((at.x + half.x) / step.x)
	var z := floori((at.z + half.y) / step.y)
	return x >= 0 and z >= 0 and x < nx and z < nz and broken[z * nx + x] == 1


## Altura de la tierra en (x, z), marco de la casa. Donde se juntan dos cráteres manda el más hondo.
func height_at(x: float, z: float) -> float:
	var deepest := 0.0
	for crater in craters:
		var away := Vector2(x - crater[0], z - crater[1]).length() / (crater[2] * (1.0 + 0.18 * _noise.get_noise_2d(x * 2.0, z * 2.0)))
		if away < 1.0:
			deepest = maxf(deepest, crater[3] * (1.0 - away * away) * (1.0 - away * away) * (1.0 + 0.1 * _noise.get_noise_2d(x * 3.0 + 40.0, z * 3.0)))
	var level := -LIP - maxf(deepest, 0.0)
	for point in _bank:
		var reach := Vector2(x - point.x, z - point.z).length() * BANK
		level = clampf(level, point.y - reach, point.y + reach)
	return minf(level, -0.02)


## Rehace el piso de una vez (al cargar). Devuelve la caja que cambió (mundo), vacía si nada se rompió.
func rebuild() -> AABB:
	if not break_cells():
		return AABB()
	while build_step():
		pass
	return changed_box()


## Marca las celdas que rompen los cráteres de ahora. Devuelve si hay hueco; entonces hay que llamar a `build_step`.
func break_cells() -> bool:
	var solid := _standing()
	for crater in craters:
		var center := Vector2(crater[0], crater[1])
		var reached := {}
		for z in nz:
			for x in nx:
				var cell := z * nx + x
				var at := Vector2((x + 0.5) * step.x - half.x, (z + 0.5) * step.y - half.y)
				# El borde de las tablas, irregular.
				if solid[cell] == 0 and at.distance_to(center) < crater[2] * (0.93 + 0.22 * _noise.get_noise_2d(at.x * 4.0, at.y * 4.0)):
					reached[cell] = true
		if absf(center.x) > half.x or absf(center.y) > half.y:
			reached = _from_outside(reached)
		for cell: int in reached:
			broken[cell] = 1
	# Aunque no haya celdas nuevas: el cuenco puede ser más hondo, o quedar trabajo a medias del impacto anterior.
	if broken.count(1) == 0:
		return false
	_find_bank()
	_heights.resize((nx + 1) * (nz + 1))
	_heights.fill(NAN)
	_stage = 1
	return true


## De un impacto de afuera, solo lo que alcanza desde el borde: una pared en pie protege lo de adentro.
func _from_outside(reached: Dictionary) -> Dictionary:
	var out := {}
	var work: Array[int] = []
	for cell: int in reached:
		var x := cell % nx
		if x == 0 or x == nx - 1 or cell < nx or cell >= nx * (nz - 1):
			out[cell] = true
			work.append(cell)
	while not work.is_empty():
		var cell: int = work.pop_back()
		var x := cell % nx
		for next: int in [cell - 1 if x > 0 else -1, cell + 1 if x < nx - 1 else -1, cell - nx, cell + nx]:
			if reached.has(next) and not out.has(next):
				out[next] = true
				work.append(next)
	return out


func _find_bank() -> void:
	_bank.clear()
	var corners := {}
	for x in nx:
		for z: int in [0, nz - 1]:
			if broken[z * nx + x] == 1:
				corners[Vector2i(x, 0 if z == 0 else nz)] = true
				corners[Vector2i(x + 1, 0 if z == 0 else nz)] = true
	for z in nz:
		for x: int in [0, nx - 1]:
			if broken[z * nx + x] == 1:
				corners[Vector2i(0 if x == 0 else nx, z)] = true
				corners[Vector2i(0 if x == 0 else nx, z + 1)] = true
	for corner: Vector2i in corners:
		var at := Vector3(corner.x * step.x - half.x, 0.0, corner.y * step.y - half.y)
		# Un poco por fuera: justo en el contorno el terreno está recortado.
		var out := at + Vector3(signf(at.x) * 0.02 if absf(at.x) > half.x - 0.01 else 0.0, 0.0, signf(at.z) * 0.02 if absf(at.z) > half.y - 0.01 else 0.0)
		at.y = clampf(service.terrain_height(structure.global_transform * out) - structure.global_position.y - 0.01, -_thickness, -0.02)
		_bank.append(at)


## Un trozo del trabajo. El cuenco va antes que el hueco: nunca hay un cuadro sin suelo. Devuelve si queda más.
func build_step() -> bool:
	match _stage:
		1:
			_rebuild_bowl()
		2:
			_rebuild_solid()
		3:
			_view.add_sibling(_scatter(_spots, _rims))
			structure.appearance_changed.emit()
			_stage = 0
			return false
		_:
			return false
	_stage += 1
	return true


func changed_box() -> AABB:
	var box := AABB()
	for crater in craters:
		var part := AABB(Vector3(crater[0] - crater[2], -1.2, crater[1] - crater[2]), Vector3(crater[2] * 2.0, 1.5, crater[2] * 2.0))
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return structure.global_transform * box


## Celdas que no se rompen: bajo paredes en pie, escalera y borde de la casa.
func _standing() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(nx * nz)
	var near := Rect2()
	for crater in craters:
		var part := Rect2(crater[0], crater[1], 0, 0).grow(crater[2] * 1.2 + 0.3)
		near = part if near.size == Vector2.ZERO else near.merge(part)
	for z in nz:
		for x in nx:
			var at := Vector2((x + 0.5) * step.x - half.x, (z + 0.5) * step.y - half.y)
			for stair in _stairs:
				if stair.has_point(at):
					out[z * nx + x] = 1
	var graph := structure.graph
	for i in graph.element_count():
		if graph.alive[i] == 0 or graph.kinds[i] == StructureGraph.Kind.SLAB or graph.kinds[i] == StructureGraph.Kind.ROOF or graph.world_box(i).position.y > 0.3:
			continue
		var whole := graph.world_box(i)
		if not near.intersects(Rect2(whole.position.x, whole.position.z, whole.size.x, whole.size.z), true):
			continue
		for c in graph.cell_count(i):
			if graph.cells[graph.cell_start[i] + c] == 0:
				continue
			var box := graph.frames[i] * graph.cell_box(i, c)
			if box.position.y > 0.3 or not near.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z), true):
				continue
			for z in range(maxi(floori((box.position.z + half.y) / step.y), 0), mini(ceili((box.end.z + half.y) / step.y), nz)):
				for x in range(maxi(floori((box.position.x + half.x) / step.x), 0), mini(ceili((box.end.x + half.x) / step.x), nx)):
					out[z * nx + x] = 1
	return out


## Rectángulos de piso entero (marco de la casa: x, z).
func _rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var used := broken.duplicate()
	for z in nz:
		for x in nx:
			if used[z * nx + x] == 1:
				continue
			var end_x := x
			while end_x + 1 < nx and used[z * nx + end_x + 1] == 0:
				end_x += 1
			var end_z := z
			while end_z + 1 < nz:
				var full := true
				for k in range(x, end_x + 1):
					if used[(end_z + 1) * nx + k] == 1:
						full = false
						break
				if not full:
					break
				end_z += 1
			for kz in range(z, end_z + 1):
				for kx in range(x, end_x + 1):
					used[kz * nx + kx] = 1
			out.append(Rect2(Vector2(x * step.x, z * step.y) - half, Vector2((end_x - x + 1) * step.x, (end_z - z + 1) * step.y)))
	return out


func _rebuild_solid() -> void:
	for child in _body.get_children():
		if child is CollisionShape3D:
			_body.remove_child(child)
			child.queue_free()
	var plinth := DestructibleStructure.MeshData.new()
	var boards := DestructibleStructure.MeshData.new()
	var indoors := Rect2(-half, half * 2.0)
	if _boards != null and _boards.mesh != null:
		var plane := _boards.mesh.get_aabb()
		indoors = Rect2(plane.position.x, plane.position.z, plane.size.x, plane.size.z)
	for rect in _rects():
		var at := rect.get_center()
		var size := Vector3(rect.size.x, _thickness, rect.size.y)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position = Vector3(at.x, 0.0, at.y)
		_body.add_child(shape)
		DestructibleStructure.append_box(plinth, shape.position, size)
		# Las tablas asoman un poco sobre el hueco.
		var top := rect.grow(0.025).intersection(indoors)
		if top.has_area():
			DestructibleStructure.append_box(boards, Vector3(top.get_center().x, -0.02, top.get_center().y), Vector3(top.size.x, 0.04, top.size.y))
	_plinth.mesh = plinth.commit()
	if _boards != null:
		_boards.mesh = boards.commit()


func _corner(x: int, z: int) -> float:
	x = clampi(x, 0, nx)
	z = clampi(z, 0, nz)
	var k := z * (nx + 1) + x
	if is_nan(_heights[k]):
		_heights[k] = height_at(x * step.x - half.x, z * step.y - half.y)
	return _heights[k]


## El cuenco de tierra, las tablas partidas del borde y unos pocos cascotes.
func _rebuild_bowl() -> void:
	if _bowl == null:
		_bowl = StaticBody3D.new()
		_bowl.name = str(_body.name) + "Crater"
		_bowl.collision_layer = StructureService.WORLD_LAYER
		_bowl.collision_mask = 0
		_body.get_parent().add_child(_bowl)
		_bowl.global_transform = structure.global_transform
		if structure.building != null:
			structure.building.add_level_body(0, _bowl)
	for child in _bowl.get_children():
		_bowl.remove_child(child)
		child.queue_free()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var custom := PackedFloat32Array()
	var faces := PackedVector3Array()
	var spots: Array[Vector2] = []
	var rims: Array[Array] = []
	var slopes: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
	for z in nz:
		for x in nx:
			if broken[z * nx + x] == 0:
				continue
			var quad: Array[Vector3] = []
			for corner in 4:
				var cx := x + (corner & 1)
				var cz := z + (corner >> 1)
				quad.append(Vector3(cx * step.x - half.x, _corner(cx, cz), cz * step.y - half.y))
				slopes[corner] = Vector3((_corner(cx - 1, cz) - _corner(cx + 1, cz)) / (2.0 * step.x), 1.0,
					(_corner(cx, cz - 1) - _corner(cx, cz + 1)) / (2.0 * step.y)).normalized()
			for corner: int in [0, 1, 2, 1, 3, 2]:
				var p := quad[corner]
				vertices.append(p)
				normals.append(slopes[corner])
				custom.append_array([p.y, 1.0, 1.0, 0.5])
			faces.append_array([quad[0], quad[1], quad[2], quad[1], quad[3], quad[2]])
			spots.append(Vector2((x + 0.5) * step.x, (z + 0.5) * step.y) - half)
			for side: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var next := Vector2i(x, z) + side
				if next.x >= 0 and next.y >= 0 and next.x < nx and next.y < nz and broken[next.y * nx + next.x] == 0:
					rims.append([spots[-1] + Vector2(side) * step * 0.5, -Vector2(side)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var view := MeshInstance3D.new()
	view.name = "Mesh"
	view.mesh = mesh
	view.material_override = RubblePile.material()
	view.set_instance_shader_parameter(&"earth", 1.0)
	view.set_instance_shader_parameter(&"tint", _rubble_look().core)
	view.set_instance_shader_parameter(&"piece_kind", float(_rubble_look().kind))
	_bowl.add_child(view)
	var shape := CollisionShape3D.new()
	var surface := ConcavePolygonShape3D.new()
	surface.backface_collision = true
	surface.set_faces(faces)
	shape.shape = surface
	_bowl.add_child(shape)
	_view = view
	_spots = spots
	_rims = rims


## De qué son los pocos cascotes: de la fachada de la casa.
func _rubble_look() -> DebrisLook:
	for i in structure.graph.element_count():
		if structure.graph.kinds[i] == StructureGraph.Kind.WALL:
			return structure.element_look(i)
	return DebrisLook.plain(SOIL_COLOR)


func _scatter(spots: Array[Vector2], rims: Array[Array]) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = _noise.seed + spots.size()
	var wood := DebrisLook.new(DebrisLook.Kind.WOOD, BOARD_COLOR, BOARD_COLOR)
	var clod := DebrisLook.new(DebrisLook.Kind.LUMP, SOIL_COLOR, SOIL_COLOR)
	var wall := _rubble_look()
	wall = DebrisLook.new(wall.kind, wall.core, wall.core)
	var made: Array = []
	for rim: Array in rims:
		# Tablas y viguetas partidas que cuelgan hacia el hueco.
		for n in 2:
			if rng.randf() < 0.3:
				continue
			var inward: Vector2 = rim[1]
			var along := Vector2(-inward.y, inward.x)
			var size := Vector3(rng.randf_range(0.16, 0.46), rng.randf_range(0.022, 0.034), rng.randf_range(0.08, 0.13))
			var at: Vector2 = (rim[0] as Vector2) + along * rng.randf_range(-0.12, 0.12) + inward * (size.x * 0.5 - 0.08)
			# Unas siguen a ras del piso (borde irregular), otras se vencieron.
			var tilt := 0.0 if rng.randf() < 0.45 else rng.randf_range(0.1, 0.5)
			var turn := Basis(Vector3.UP, atan2(-inward.y, inward.x) + rng.randf_range(-0.25, 0.25)) * Basis(Vector3.BACK, -tilt)
			made.append([Transform3D(turn * Basis.from_scale(size), Vector3(at.x, -0.012 - sin(tilt) * size.x * 0.5, at.y)), wood])
	for spot in spots:
		if rng.randf() > 0.4:
			continue
		var look := clod if rng.randf() < 0.62 else wall if rng.randf() < 0.6 else wood
		var size := look.piece_with(rng, rng.randf_range(0.06, 0.17))
		var at := spot + Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12))
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.6, 0.6))
		made.append([Transform3D(turn * Basis.from_scale(size), Vector3(at.x, height_at(at.x, at.y) + size.y * 0.25, at.y)), look])
	# Pedazos del borde de cemento, adentro y caídos afuera.
	var cement := DebrisLook.new(DebrisLook.Kind.LUMP, _cement, _cement)
	for point in _bank:
		for n in 3:
			var size := cement.piece_with(rng, rng.randf_range(0.09, 0.24))
			var at := Vector2(point.x, point.z) + Vector2(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.55, 0.55))
			var inside := absf(at.x) < half.x and absf(at.y) < half.y
			var level := height_at(at.x, at.y) if inside else \
				service.terrain_height(structure.global_transform * Vector3(at.x, 0.0, at.y)) - structure.global_position.y
			if inside and not is_open(Vector3(at.x, 0.0, at.y)):
				continue
			made.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, 0.0)) * Basis.from_scale(size), Vector3(at.x, level + size.y * 0.25, at.y)), cement])
	var buffer := PackedFloat32Array()
	buffer.resize(made.size() * DebrisLook.STRIDE)
	for k in made.size():
		var place: Transform3D = made[k][0]
		DebrisLook.write_transform(buffer, k * DebrisLook.STRIDE, place.basis, place.origin)
		(made[k][1] as DebrisLook).write(buffer, k * DebrisLook.STRIDE + 12, false, rng.randf() * 0.25)
		buffer[k * DebrisLook.STRIDE + 15] = rng.randf()
	var node := MultiMeshInstance3D.new()
	node.name = "Pieces"
	node.multimesh = DebrisLook.multimesh(false, made.size())
	if not made.is_empty():
		node.multimesh.buffer = buffer
	return node


func capture() -> Array:
	var out: Array = []
	for crater in craters:
		out.append(Array(crater))
	return out


func restore(data: Variant) -> bool:
	if not data is Array or not is_instance_valid(_body):
		return false
	for entry: Variant in (data as Array).slice(0, MAX_CRATERS):
		if not entry is Array or (entry as Array).size() != 4:
			continue
		var crater := PackedFloat32Array()
		for value: Variant in entry:
			crater.append(float(value) if (value is float or value is int) and is_finite(float(value)) else NAN)
		if is_nan(crater[0] + crater[1] + crater[2] + crater[3]) or absf(crater[0]) > half.x + 4.0 or absf(crater[1]) > half.y + 4.0:
			continue
		crater[2] = clampf(crater[2], 0.2, 4.0)
		crater[3] = clampf(crater[3], 0.05, MAX_DEPTH)
		craters.append(crater)
	return not craters.is_empty()
