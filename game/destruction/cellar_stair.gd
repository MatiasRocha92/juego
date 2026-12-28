class_name CellarStair
extends RefCounted

## JUG-311 (D625), JUG-312 (D626): escalera de la bodega: peldaños de hormigón sobre una losa inclinada, hueca por debajo (lo que cae
## al costado llega al piso). Se rompe por tramos de un peldaño: primero el peldaño, y queda la losa, por la que se sigue pasando;
## con otro impacto encima, la losa. Lo que se queda sin apoyo arriba ni abajo, o con mucho voladizo, cae por su peso.

enum State { WHOLE, BARE, GONE }

## Un peldaño se rompe a menos de esto (m por raíz cúbica de kilo) de la explosión; la losa y el pasamanos, a menos de esto otro.
const BREAK_Z: float = 0.55
const SLAB_Z: float = 0.3
## Impactos encima que aguanta la losa ya sin peldaño: la bajada tiene que poder usarse mientras la bóveda está en pie.
const SLAB_HITS: int = 4
const BANISTER_Z: float = 0.45
## Granadas y proyectiles chicos solo lo rayan.
const MIN_CHARGE: float = 0.5
## Lo que la losa queda por debajo de los peldaños, y su alto.
const DROP: float = 0.16
const THICK: float = 0.2
const ROUGH: float = 0.03
## Peldaños seguidos que la losa aguanta colgada de arriba.
const MAX_HANGING: int = 6
const COLOR := Color(0.55, 0.54, 0.51)
const DENSITY: float = 2000.0
const LEVEL: float = HouseGenerator.FLOOR_HEIGHT
const STEPS: int = HouseGenerator.STAIR_STEPS

## Estado de cada peldaño (State), de abajo arriba.
var states := PackedByteArray()
## Impactos que lleva la losa de cada peldaño.
var wear := PackedByteArray()
var banister_gone: bool = false
var _service: StructureService
var _structure: DestructibleStructure
var _body: StaticBody3D
var _stair: HouseGenerator.StairSpec
var _material: Material
var _tread: float
var _direction: float


func setup(service: StructureService, structure: DestructibleStructure, builder: HouseBuilder, earth: CellarEarth) -> void:
	_service = service
	_structure = structure
	_stair = builder.layout.stairs[0]
	_direction = signf(_stair.top_z - _stair.foot_z)
	_tread = absf(_stair.top_z - _stair.foot_z) / STEPS
	states.resize(STEPS)
	wear.resize(STEPS)
	for body in builder.bodies:
		if is_instance_valid(body) and str(body.name) == builder.prefix + "Stairs0":
			_body = body
	if _body == null:
		return
	_material = (_body.get_node("Step0") as MeshInstance3D).material_override
	structure.blasted.connect(_on_blasted)
	if earth != null:
		earth.stair_state = self


func broken_count() -> int:
	return STEPS - states.count(State.WHOLE)


# --- Forma -----------------------------------------------------------------------------------

## Alto de la línea que pasa por el centro de las huellas en `z`, desde el piso de la bóveda.
static func line_of(stair: HouseGenerator.StairSpec, z: float) -> float:
	var run := stair.top_z - stair.foot_z
	return clampf(((z - stair.foot_z) / run * STEPS + 0.5) * LEVEL / STEPS, 0.0, LEVEL)


## Pone en `body` la colisión y el dibujo de la escalera en el estado `now` (los anteriores se quitan; el pasamanos no).
static func dress(body: StaticBody3D, stair: HouseGenerator.StairSpec, now: PackedByteArray, material: Material) -> void:
	for child in body.get_children():
		if str(child.name).begins_with("Step") or str(child.name).begins_with("Slab"):
			body.remove_child(child)
			child.queue_free()
	var tread := (stair.top_z - stair.foot_z) / STEPS
	var rise := LEVEL / STEPS
	var first := 0
	while first < STEPS:
		var last := first
		while last + 1 < STEPS and now[last + 1] == now[first]:
			last += 1
		if now[first] != State.GONE:
			_add_run(body, stair, first, last + 1, now[first] == State.BARE, material)
		first = last + 1
	for k in STEPS:
		if now[k] != State.WHOLE:
			continue
		var top := (k + 1) * rise
		var low := maxf(line_of(stair, stair.foot_z + tread * k) - DROP - 0.03, 0.0)
		var mesh := MeshInstance3D.new()
		mesh.name = "Step%d" % k
		mesh.mesh = SharedMeshes.box(Vector3(stair.x1 - stair.x0, top - low, absf(tread)))
		mesh.position = Vector3(stair.center_x(), (top + low) * 0.5, stair.foot_z + (k + 0.5) * tread)
		mesh.material_override = material
		body.add_child(mesh)


## Losa de los peldaños [from, to): una caja inclinada para chocar y su dibujo (con la cara de arriba rota si va sin peldaños).
static func _add_run(body: StaticBody3D, stair: HouseGenerator.StairSpec, from: int, to: int, bare: bool, material: Material) -> void:
	var tread := (stair.top_z - stair.foot_z) / STEPS
	var z0 := stair.foot_z + tread * (from - (0.5 if from == 0 else 0.0))
	var z1 := stair.foot_z + tread * to
	var over := 0.0 if not bare else DROP
	var points := PackedVector3Array()
	var profile: Array[Vector2] = [Vector2(z0, maxf(line_of(stair, z0) - over, 0.0)), Vector2(z1, maxf(line_of(stair, z1) - over, 0.02))]
	if to == STEPS:
		profile.append(Vector2(z1 - tread * 0.5, LEVEL - over))
	for z: float in [z0, z1]:
		profile.append(Vector2(z, maxf(line_of(stair, z) - DROP - THICK, 0.0)))
	if from == 0:
		# La losa apoya en el piso hasta donde su cara de abajo despega.
		profile.append(Vector2(stair.foot_z + tread * ((DROP + THICK) / LEVEL * STEPS - 0.5), 0.0))
	for at in profile:
		points.append(Vector3(stair.x0, at.y, at.x))
		points.append(Vector3(stair.x1, at.y, at.x))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.name = "SlabShape%d" % from
	shape.shape = hull
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.name = "Slab%d" % from
	mesh.mesh = _slab_mesh(stair, from, to, bare)
	mesh.material_override = material
	body.add_child(mesh)


static func _slab_mesh(stair: HouseGenerator.StairSpec, from: int, to: int, bare: bool) -> ArrayMesh:
	var tread := (stair.top_z - stair.foot_z) / STEPS
	var across := 6 if bare else 1
	var along := (to - from) * 2
	var tool := DestructibleStructure.MeshData.new()
	var spot := func(i: int, j: int, top: bool) -> Vector3:
		var x := lerpf(stair.x0, stair.x1, float(i) / across)
		var z := stair.foot_z + tread * (from + j * 0.5)
		var line := line_of(stair, z)
		# Los cantos rotos quedan mellados.
		var end := j == 0 and from > 0 or j == along and to < STEPS
		if end and bare:
			z += sin(x * 21.0 + from * 3.0) * absf(tread) * 0.3
		if top:
			return Vector3(x, maxf(line - DROP + (sin(x * 17.0 + z * 9.0) * cos(z * 23.0 - x * 5.0) * ROUGH if bare else 0.0), 0.01), z)
		return Vector3(x, maxf(line - DROP - THICK, 0.0), z)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
		for corners: Array in [[a, b, c], [a, c, d]]:
			var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0])
			if normal.length_squared() < 0.0000001:
				continue
			normal = normal.normalized()
			if normal.dot(out) > 0.0:
				tool.add(normal, corners[0], corners[1], corners[2])
			else:
				tool.add(-normal, corners[0], corners[2], corners[1])
	for j in along:
		for i in across:
			quad.call(spot.call(i, j, true), spot.call(i + 1, j, true), spot.call(i + 1, j + 1, true), spot.call(i, j + 1, true), Vector3.UP)
			quad.call(spot.call(i, j, false), spot.call(i + 1, j, false), spot.call(i + 1, j + 1, false), spot.call(i, j + 1, false), Vector3.DOWN)
		for side in 2:
			quad.call(spot.call(across * side, j, true), spot.call(across * side, j + 1, true), spot.call(across * side, j + 1, false), spot.call(across * side, j, false),
				Vector3.RIGHT if side == 1 else Vector3.LEFT)
	for i in across:
		for j: int in [0, along]:
			quad.call(spot.call(i, j, true), spot.call(i + 1, j, true), spot.call(i + 1, j, false), spot.call(i, j, false), Vector3(0, 0, signf(tread) * (-1.0 if j == 0 else 1.0)))
	return tool.commit()


# --- Roturas ---------------------------------------------------------------------------------

## Peldaño que corresponde a `z` (marco de la casa).
func _step_at(z: float) -> int:
	return clampi(floori((z - _stair.foot_z) * _direction / _tread), 0, STEPS - 1)


## Alto de lo que se pisa en `z` para algo que está a la altura `y`; NAN si está por debajo de la losa o ahí ya no hay.
func top_at(z: float, y: float) -> float:
	var state := states[_step_at(z)]
	var line := line_of(_stair, z)
	if state == State.GONE or y < line - DROP - THICK:
		return NAN
	return maxf(line - (DROP if state == State.BARE else 0.0), 0.0)


func _on_blasted(point: Vector3, charge_kg: float) -> void:
	if _body == null or not is_instance_valid(_body) or charge_kg < MIN_CHARGE:
		return
	var local := _structure.to_local(point)
	var root := pow(charge_kg, 1.0 / 3.0)
	var before := states.duplicate()
	for k in STEPS:
		if states[k] == State.GONE:
			continue
		var box := _step_box(k)
		var gap := local.clamp(box.position, box.end).distance_to(local)
		if gap < (BREAK_Z if states[k] == State.WHOLE else SLAB_Z) * root and _reaches(point, box):
			if states[k] == State.BARE:
				wear[k] += 1
				if wear[k] < SLAB_HITS:
					continue
			states[k] += 1
	if not banister_gone:
		var x := _stair.x0 if _stair.side > 0 else _stair.x1
		var z := clampf(local.z, minf(_stair.foot_z, _stair.top_z), maxf(_stair.foot_z, _stair.top_z))
		var line := line_of(_stair, z)
		var near := Vector3(x, clampf(local.y, line, line + HouseBuilder.BANISTER_HEIGHT), z)
		if near.distance_to(local) < BANISTER_Z * root and _reaches(point, AABB(near, Vector3.ZERO).grow(0.1)):
			_break_banister(point, x)
	if states == before:
		return
	_drop_unheld()
	for k in STEPS:
		if states[k] == before[k]:
			continue
		var box := _step_box(k)
		if before[k] == State.WHOLE:
			_service.shatter(_structure.global_transform * Transform3D(Basis.IDENTITY, box.get_center()), box.size, COLOR, DENSITY, point, 2)
		if states[k] == State.GONE:
			var slab := AABB(box.position - Vector3(0.0, THICK, 0.0), Vector3(box.size.x, THICK, box.size.z))
			_service.shatter(_structure.global_transform * Transform3D(Basis.IDENTITY, slab.get_center()), slab.size, COLOR, DENSITY, point, 2)
	if not banister_gone and states.count(State.GONE) > 2:
		_break_banister(point, _stair.x0 if _stair.side > 0 else _stair.x1)
	_rebuild()


## Los tramos de losa que no llegan al piso ni al rellano caen; el de arriba, también si cuelga de más.
func _drop_unheld() -> void:
	if states.count(State.GONE) == 0:
		return
	var first := 0
	while first < STEPS and states[first] != State.GONE:
		first += 1
	var last := STEPS - 1
	while last > first and states[last] != State.GONE:
		last -= 1
	for k in range(first, last + 1):
		states[k] = State.GONE
	if STEPS - 1 - last > MAX_HANGING:
		for k in range(last + 1, STEPS):
			states[k] = State.GONE


## Lo que se rompe de un peldaño.
func _step_box(k: int) -> AABB:
	var top := (k + 1) * LEVEL / STEPS
	var z := _stair.foot_z + _direction * (k + 0.5) * _tread
	return AABB(Vector3(_stair.x0, top - DROP, z - _tread * 0.5), Vector3(_stair.x1 - _stair.x0, DROP, _tread))


## Si nada fijo tapa el peldaño: desde fuera, la bóveda y la tierra lo protegen.
func _reaches(point: Vector3, box: AABB) -> bool:
	var space := _body.get_world_3d().direct_space_state
	var target := _structure.to_global(box.get_center() + Vector3.UP * (box.size.y * 0.5 + 0.15))
	var from := point + (target - point).limit_length(0.05) + Vector3.UP * 0.1
	var ray := PhysicsRayQueryParameters3D.create(from, target, StructureService.WORLD_LAYER, [_body.get_rid()])
	var hit := space.intersect_ray(ray)
	return hit.is_empty() or _service.is_loose(hit["collider"])


func _break_banister(point: Vector3, x: float) -> void:
	_drop_banister()
	var low_z := minf(_stair.foot_z, _stair.top_z)
	var run := absf(_stair.top_z - _stair.foot_z)
	var pieces := 5
	for k in pieces:
		var z := low_z + run * (k + 0.5) / pieces
		var low := line_of(_stair, z)
		var size := Vector3(HouseGenerator.RAIL_THICKNESS, minf(HouseBuilder.BANISTER_HEIGHT, LEVEL - low) * 0.9, run / pieces * 0.95)
		if size.y > 0.15:
			_service.shatter(_structure.global_transform * Transform3D(Basis.IDENTITY, Vector3(x, low + size.y * 0.5, z)), size, COLOR, DENSITY, point, 2)
	_changed()


func _drop_banister() -> void:
	banister_gone = true
	for child in _body.get_children():
		if str(child.name).begins_with("Banister"):
			_body.remove_child(child)
			child.queue_free()


func _rebuild() -> void:
	dress(_body, _stair, states, _material)
	_changed()


func _changed() -> void:
	var low_z := minf(_stair.foot_z, _stair.top_z)
	_service.disturb(_structure.global_transform * AABB(Vector3(_stair.x0 - 0.2, 0.0, low_z), Vector3(_stair.x1 - _stair.x0 + 0.4, LEVEL + 0.9, absf(_stair.top_z - _stair.foot_z))))
	_service.navigation_dirty.emit()
	_structure.appearance_changed.emit()


func capture() -> Dictionary:
	return {"steps": Array(states), "wear": Array(wear), "banister_gone": banister_gone}


func restore(data: Dictionary) -> void:
	if _body == null:
		return
	if bool(data.get("banister_gone", false)) and not banister_gone:
		_drop_banister()
	var steps: Array = data.get("steps", [])
	if steps.size() == STEPS and steps.any(func(value: Variant) -> bool: return int(value) != State.WHOLE):
		for k in STEPS:
			states[k] = clampi(int(steps[k]), State.WHOLE, State.GONE)
		var worn: Array = data.get("wear", [])
		for k in mini(worn.size(), STEPS):
			wear[k] = clampi(int(worn[k]), 0, SLAB_HITS)
		_rebuild()
