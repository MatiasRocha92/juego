class_name CellarEarth
extends Node3D

## JUG-309 (D623): la tierra que cubre la bodega, en el marco de la casa (hija del edificio). La arma CellarEntrance y la
## cambian las explosiones:
## - cráter (`add_crater`): hunde CRATER_DEPTH y nunca más; los impactos siguientes en el mismo sitio solo remueven la
##   superficie. Sobre la bóveda siempre queda MIN_COVER de tierra encima de la losa;
## - paredes o techo rotos (`set_openings`): la tierra que sostenían se desmorona hasta su talud;
## - derrumbe (`collapse`): la tierra de encima cae adentro y queda un pozo con relleno, con una rampa hasta el suelo.
## Cada cambio se calcula en otro hilo y se aplica APPLY_TICKS pasos después (siempre los mismos, para que la partida dé
## igual en cualquier máquina). Las piezas ya colocadas conservan su cuerpo: solo cambian la malla y la colisión.

const GRID_STEP: float = 0.4
const DAMAGED_STEP: float = 0.3
const CRATER_DEPTH: float = 0.45
## Bultos de la tierra removida (m, arriba y abajo).
const CHURN: float = 0.04
const MIN_COVER: float = 0.06
const MAX_CRATERS: int = 40
## Pendiente del talud de la tierra sin sostén.
const SLUMP_SLOPE: float = 1.1
const APPLY_TICKS: int = 8
## Relleno del pozo: alto medio, bultos y largo de la rampa del fondo (m).
const FILL_HEIGHT: float = 0.8
const FILL_BUMPS: float = 0.22
const RAMP_LENGTH: float = 3.6
const SIDE_THICKNESS: float = 0.3
const SIDE_STEP: float = 0.5
const SURFACE_REACH: float = 0.7
const TUFT_DISTANCE: float = 70.0
const LEVEL: float = HouseGenerator.FLOOR_HEIGHT
const T: float = HouseGenerator.WALL_THICKNESS

## Lado de la pared que falta (`set_openings`): frente, oeste y este del cuello.
enum Side { FRONT, WEST, EAST }

## La superficie cambió (caja en el mundo).
signal changed(box: AABB)

## JUG-311: peldaños rotos.
var stair_state: CellarStair
var spec: CellarSpec
var map: MapData
## Terreno en (x, z), sobre el suelo de la entrada.
var ground_at: Callable
var body: StaticBody3D
var neck_body: StaticBody3D
var is_collapsed: bool = false
## Cráteres: Vector4(x, z, radio, impactos), en el marco de la casa.
var craters: Array[Vector4] = []
## Lo que tardó el último cambio en el hilo principal, al ponerlo y al pedirlo (µs, medidas).
var last_apply_usec: int = 0
var last_start_usec: int = 0
## Y lo que tardó el otro hilo.
var last_compute_usec: int = 0
var _builder: HouseBuilder
var _shapes: Array[TerrainCrater.Shape] = []
var _noise := FastNoiseLite.new()
var _outline: Rect2
var _cover_z: float = 0.0
## Tierra sin sostén: [x, z, alto que aguanta, Side] seguidos; tramos de z del cuello sin techo; tramos de x sin frente.
var _holds := PackedFloat32Array()
var _open_roof: Array[Rect2] = []
var _open_front: Array[Vector2] = []
var _tufts: Array[MultiMeshInstance3D] = []
var _tuft_spots: Array[PackedVector3Array] = []
var _fill: StaticBody3D
var _sides: StaticBody3D
var _task: int = -1
var _job: Dictionary = {}
var _wait: int = 0
var _again: bool = false
var _waiting: Array[Callable] = []


func setup(builder: HouseBuilder) -> void:
	_builder = builder
	name = "EarthCover"
	spec = builder.layout.cellar
	map = builder.map
	ground_at = _ground
	_noise.seed = builder.layout.house_seed * 31 + 5
	_noise.frequency = 1.0
	_cover_z = _cover_from()
	var half := spec.half
	var margin := _margin()
	var wide := spec.shoulder_length()
	var x0 := minf(-half.x - margin, spec.neck.position.x - wide)
	var x1 := maxf(half.x + margin, spec.neck.end.x + wide)
	var z0 := spec.neck.position.y - 0.4 - (margin - spec.reach)
	_outline = Rect2(x0, z0, x1 - x0, half.y + margin + 0.4 - z0)
	builder.building.hidden_outline = _outline
	set_physics_process(false)


## Caras de la tierra recién hecha: {"ground", "neck"}.
func initial_faces() -> Dictionary:
	return _faces(_grid(GRID_STEP))


## Alto de la superficie en (x, z) del marco de la casa, sobre el suelo de la entrada.
func height_at(x: float, z: float) -> float:
	if is_collapsed and _inside(x, z) and not _over_neck(x, z):
		return _fill_height(x, z) - LEVEL
	return _height(x, z, _ground(x, z))


## Si `point` (mundo) está en la superficie de esta tierra.
func covers(point: Vector3) -> bool:
	var local := to_local(point)
	if not _outline.has_point(Vector2(local.x, local.z)) or absf(local.y - LEVEL - height_at(local.x, local.z)) > SURFACE_REACH:
		return false
	if _over_neck(local.x, local.z):
		return local.z >= _cover_z and not in_holes(_open_roof, local.x, local.z)
	return true


## Suelo bajo `point` (mundo) dentro de la planta: la loma, el fondo del pozo o el piso de la bóveda. NAN si está afuera.
func floor_under(point: Vector3) -> float:
	var local := to_local(point)
	if not _inside(local.x, local.z):
		return NAN
	var step := _stair_height(local.x, local.z, local.y)
	if not is_nan(step):
		return global_position.y + (maxf(step, _fill_height(local.x, local.z)) if is_collapsed else step)
	if is_collapsed:
		return global_position.y + _fill_height(local.x, local.z)
	if local.y < LEVEL - HouseGenerator.SLAB_THICKNESS:
		return global_position.y
	return global_position.y + LEVEL + (0.0 if _over_neck(local.x, local.z) else height_at(local.x, local.z))


## JUG-310: alto del peldaño en (x, z), con el rellano de la puerta; NAN fuera de la escalera. Sin techo sobre ella, es lo que
## hay debajo: antes los cascotes se quedaban en el aire, a la altura de la puerta.
func _stair_height(x: float, z: float, y: float = INF) -> float:
	var stair := _builder.layout.stairs[0]
	if x < stair.x0 or x > stair.x1 or z > stair.foot_z:
		return NAN
	if stair_state != null:
		return stair_state.top_at(z, y)
	return LEVEL * clampf((stair.foot_z - z) / (stair.foot_z - stair.top_z), 0.0, 1.0)


func is_near(point: Vector3, reach: float) -> bool:
	var local := to_local(point)
	return _outline.grow(reach).has_point(Vector2(local.x, local.z))


## Impacto de `radius` m de cráter en `point` (mundo). El mismo sitio no se hunde más.
func add_crater(point: Vector3, radius: float) -> void:
	if _postpone(add_crater.bind(point, radius)):
		return
	var local := to_local(point)
	var at := Vector2(local.x, local.z)
	for k in craters.size():
		var old := craters[k]
		if radius <= old.z * 1.15 and Vector2(old.x, old.y).distance_to(at) < old.z * 0.4:
			craters[k].w += 1.0
			_start()
			return
	if craters.size() < MAX_CRATERS:
		craters.append(Vector4(at.x, at.y, radius, 1.0))
		_shapes.append(TerrainCrater.shape_for(Vector3(at.x, 0.0, at.y) + global_position))
	_start()


## El terreno de alrededor cambió: la tierra lo sigue.
func ground_changed() -> void:
	_start()


## Lo que ya no sostienen las paredes ni el techo (CellarVault).
func set_openings(holds: PackedFloat32Array, open_roof: Array[Rect2], open_front: Array[Vector2]) -> void:
	if _postpone(set_openings.bind(holds, open_roof, open_front)):
		return
	if holds == _holds and open_roof == _open_roof and open_front == _open_front:
		return
	_holds = holds
	_open_roof = open_roof
	_open_front = open_front
	_start()


func collapse() -> void:
	if _postpone(collapse):
		return
	is_collapsed = true
	show_sides()
	_start()


## Si el pozo del derrumbe y su relleno ya están puestos.
func has_pit() -> bool:
	return _fill != null


## Paredes de tierra detrás de las de la bóveda, para cuando se rompen.
func show_sides() -> void:
	if _sides != null:
		return
	_sides = StaticBody3D.new()
	_sides.name = _builder.prefix + "EarthSides"
	_build_sides()
	_place(_sides, 0)


## JUG-312: hasta donde llega la tierra de afuera en cada tramo. Eran cuatro cajas enteras: donde un cráter la hundía, su tapa
## quedaba en el aire, invisible, y los cascotes se posaban ahí.
func _build_sides() -> void:
	for child in _sides.get_children():
		_sides.remove_child(child)
		child.queue_free()
	var half := spec.half
	var faces := PackedVector3Array()
	var low := -0.2
	for k in 4:
		var along_x := k < 2
		var sign := -1.0 if k % 2 == 0 else 1.0
		var reach := (half.x if along_x else half.y) + 0.05
		var plane := sign * ((half.y if along_x else half.x) + 0.03)
		var out := plane + sign * (SIDE_THICKNESS * 0.5 + 0.02)
		var count := ceili(reach * 2.0 / SIDE_STEP)
		var tops := PackedFloat32Array()
		for n in count + 1:
			var u := lerpf(-reach, reach, float(n) / count)
			var top := INF
			for depth: float in [0.05, SIDE_THICKNESS]:
				var at := Vector2(u, plane + sign * depth) if along_x else Vector2(plane + sign * depth, u)
				top = minf(top, LEVEL + _height(at.x, at.y, _ground(at.x, at.y), false))
			tops.append(clampf(top - 0.04, 0.0, LEVEL - 0.1))
		for n in count:
			var u0 := lerpf(-reach, reach, float(n) / count)
			var u1 := lerpf(-reach, reach, float(n + 1) / count)
			for m in 6:
				var quad: Array[Vector3] = []
				for corner: Vector2 in [Vector2(u0, m), Vector2(u1, m), Vector2(u1, m + 1), Vector2(u0, m + 1)]:
					var y := lerpf(low, tops[n] if corner.x == u0 else tops[n + 1], corner.y / 6.0)
					var bump := (_noise.get_noise_3d(corner.x * 1.3, y * 1.3, k * 9.0) + 1.0) * 0.08 * sign
					quad.append(Vector3(corner.x, y, plane + bump) if along_x else Vector3(plane + bump, y, corner.x))
				var flip := (sign > 0.0) == along_x
				var order: Array = [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]
				for index: int in order:
					faces.append(quad[index])
			var high := minf(tops[n], tops[n + 1])
			if high - low < 0.25:
				continue
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(u1 - u0, high - low, SIDE_THICKNESS) if along_x else Vector3(SIDE_THICKNESS, high - low, u1 - u0)
			shape.shape = box
			var middle := (u0 + u1) * 0.5
			shape.position = Vector3(middle, (low + high) * 0.5, out) if along_x else Vector3(out, (low + high) * 0.5, middle)
			_sides.add_child(shape)
	_sides.add_child(_dirt_mesh(faces, 0.0))


## Termina ya lo que esté pendiente.
func finish() -> void:
	while _task >= 0:
		_apply()


func capture() -> Array:
	var list: Array = []
	for crater in craters:
		list.append([crater.x, crater.y, crater.z, crater.w])
	return list


func restore(list: Array) -> void:
	finish()
	craters.clear()
	_shapes.clear()
	for entry: Variant in list:
		if entry is Array and (entry as Array).size() >= 4:
			craters.append(Vector4(float(entry[0]), float(entry[1]), float(entry[2]), float(entry[3])))
			_shapes.append(TerrainCrater.shape_for(Vector3(float(entry[0]), 0.0, float(entry[1])) + global_position))
	_start()
	finish()


# --- Construcción ----------------------------------------------------------------------------

func add_tufts(node: MultiMeshInstance3D, spots: PackedVector3Array) -> void:
	_tufts.append(node)
	_tuft_spots.append(spots)


func _place(target: StaticBody3D, level: int) -> void:
	target.transform = _builder._in_region(_builder.building.global_transform)
	_builder.region.add_child(target)
	_builder.bodies.append(target)
	_builder.building.add_level_body(level, target)


## `loose`: tierra removida (1) o el corte del terreno (0).
func _dirt_mesh(faces: PackedVector3Array, loose: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Dirt"
	var colors := PackedColorArray()
	colors.resize(faces.size())
	colors.fill(Color(1, 1, 1, 0))
	var soil := PackedFloat32Array()
	soil.resize(faces.size())
	soil.fill(loose)
	node.mesh = TrenchShape.make_mesh({"faces": faces, "colors": colors, "soil": soil, "normals": TrenchShape.vertex_normals(faces)},
		TrenchService.shared_earth_material())
	return node


# --- Cambios ---------------------------------------------------------------------------------

## Mientras el otro hilo lee la forma, los cambios esperan a que termine.
func _postpone(change: Callable) -> bool:
	if _task >= 0:
		_waiting.append(change)
	return _task >= 0


func _start() -> void:
	if _task >= 0:
		_again = true
		return
	if body == null or not is_inside_tree():
		return
	var start := Time.get_ticks_usec()
	_job = _grid(DAMAGED_STEP)
	_job["transform"] = body.global_transform
	# Los nodos se piden acá: el otro hilo solo hace cuentas.
	_job["skin_node"] = _skin_of(body)
	_task = WorkerThreadPool.add_task(_compute.bind(_job), false, "tierra de la bodega")
	_wait = APPLY_TICKS
	last_start_usec = Time.get_ticks_usec() - start
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	_wait -= 1
	if _wait <= 0 and _task >= 0:
		_apply()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## En otro hilo: solo lee.
func _compute(job: Dictionary) -> void:
	var start := Time.get_ticks_usec()
	job.merge(_faces(job))
	var skin: TerrainSkin = job["skin_node"]
	job["skin"] = TerrainSkin.arrays_of(job["ground"])
	job["skin_colors"] = skin.colors_for(job["skin"], job["transform"])
	job["neck_skin"] = TerrainSkin.arrays_of(job["neck"])
	job["neck_colors"] = skin.colors_for(job["neck_skin"], job["transform"])
	var kept: Array[PackedByteArray] = []
	for spots in _tuft_spots:
		var mask := PackedByteArray()
		mask.resize(spots.size())
		for k in spots.size():
			var spot := spots[k]
			var gone := is_collapsed and _inside(spot.x, spot.z)
			if not gone:
				for crater in craters:
					gone = gone or Vector2(spot.x - crater.x, spot.z - crater.y).length() < crater.z * 1.05
			if not gone and not _holds.is_empty():
				gone = _held_height(spot.x, spot.z) < spot.y - LEVEL - 0.05
			if not gone and _over_neck(spot.x, spot.z):
				gone = in_holes(_open_roof, spot.x, spot.z)
			mask[k] = 0 if gone else 1
		kept.append(mask)
	job["tufts"] = kept
	job["usec"] = Time.get_ticks_usec() - start


func _apply() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var start := Time.get_ticks_usec()
	var job := _job
	_job = {}
	_dress(body, job["ground"], job["skin"], job["skin_colors"])
	if neck_body != null:
		_dress(neck_body, job["neck"], job["neck_skin"], job["neck_colors"])
	for k in _tufts.size():
		if not is_instance_valid(_tufts[k]):
			continue
		var mask: PackedByteArray = job["tufts"][k]
		var hidden := Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -2, 0))
		for n in mask.size():
			if mask[n] == 0:
				_tufts[k].multimesh.set_instance_transform(n, hidden)
	if is_collapsed:
		_dress_fill(job["fill"])
	if _sides != null:
		_build_sides()
	last_apply_usec = Time.get_ticks_usec() - start
	last_compute_usec = job["usec"]
	set_physics_process(false)
	var box := AABB(Vector3(_outline.position.x, 0.0, _outline.position.y), Vector3(_outline.size.x, LEVEL + 3.0, _outline.size.y))
	changed.emit(global_transform * box)
	var waiting := _waiting
	_waiting = []
	for change in waiting:
		change.call()
	if _again:
		_again = false
		_start()


func _dress(target: StaticBody3D, faces: PackedVector3Array, arrays: Array, colors: PackedColorArray) -> void:
	for child in target.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = faces.is_empty()
			if not faces.is_empty():
				((child as CollisionShape3D).shape as ConcavePolygonShape3D).set_faces(faces)
	_skin_of(target).replace(arrays, colors)


func _dress_fill(faces: PackedVector3Array) -> void:
	if _fill == null:
		_fill = StaticBody3D.new()
		_fill.name = _builder.prefix + "EarthFill"
		var shape := CollisionShape3D.new()
		var concave := ConcavePolygonShape3D.new()
		concave.set_faces(faces)
		shape.shape = concave
		_fill.add_child(shape)
		_fill.add_child(_dirt_mesh(faces, 1.0))
		_place(_fill, 0)


static func _skin_of(target: Node) -> TerrainSkin:
	return target.get_node("Earth") as TerrainSkin


# --- Superficie ------------------------------------------------------------------------------

func _ground(x: float, z: float) -> float:
	return float(_builder.ground_below.call(Vector3(x, 0, z))) - LEVEL if _builder.ground_below.is_valid() else -0.05


func _inside(x: float, z: float) -> bool:
	return absf(x) < spec.half.x and absf(z) < spec.half.y


func _over_neck(x: float, z: float) -> bool:
	return x > spec.neck.position.x and x < spec.neck.end.x and z > spec.neck.position.y and z < spec.end_z


static func in_holes(holes: Array[Rect2], x: float, z: float) -> bool:
	for hole in holes:
		if hole.has_point(Vector2(x, z)):
			return true
	return false


static func _in_spans(spans: Array[Vector2], at: float) -> bool:
	for span in spans:
		if at > span.x and at < span.y:
			return true
	return false


## Cortes de la superficie y el terreno de debajo (se lee en el hilo principal).
func _grid(step: float) -> Dictionary:
	var neck := spec.neck
	var half := spec.half
	var wide := spec.shoulder_length()
	var xs := CellarEntrance.lines(_outline.position.x, _outline.end.x, [-half.x, half.x, neck.position.x, neck.end.x, neck.position.x - wide,
		neck.end.x + wide], step)
	var zs := CellarEntrance.lines(_outline.position.y, _outline.end.y, [neck.position.y, spec.behind_front(), half.y, spec.bend_z, spec.end_z, _cover_z], step)
	var grounds := PackedFloat32Array()
	for z in zs:
		for x in xs:
			grounds.append(_ground(x, z))
	return {"xs": xs, "zs": zs, "grounds": grounds}


func _faces(grid: Dictionary) -> Dictionary:
	var xs: PackedFloat32Array = grid["xs"]
	var zs: PackedFloat32Array = grid["zs"]
	var grounds: PackedFloat32Array = grid["grounds"]
	var points := PackedVector3Array()
	for iz in zs.size():
		for ix in xs.size():
			points.append(Vector3(xs[ix], LEVEL + _height(xs[ix], zs[iz], grounds[points.size()]), zs[iz]))
	# Un cráter al lado del cuello deja a la vista su pared: ahí la tierra no trepa hasta el techo.
	var beside := points
	if not craters.is_empty():
		beside = points.duplicate()
		for ix in xs.size():
			if absf(xs[ix] - spec.neck.position.x) > 0.001 and absf(xs[ix] - spec.neck.end.x) > 0.001:
				continue
			for iz in zs.size():
				var k := iz * xs.size() + ix
				beside[k].y = LEVEL + _height(xs[ix], zs[iz], grounds[k], false)
	var z_front := spec.neck.position.y
	var z_back := spec.behind_front()
	var wide := spec.shoulder_length()
	var ground := PackedVector3Array()
	var neck := PackedVector3Array()
	for iz in zs.size() - 1:
		for ix in xs.size() - 1:
			var x := (xs[ix] + xs[ix + 1]) * 0.5
			var z := (zs[iz] + zs[iz + 1]) * 0.5
			var over_neck := _over_neck(x, z)
			if over_neck and (z < _cover_z or in_holes(_open_roof, x, z)):
				continue
			# Dentro del grueso del frente y de sus hombros no hay tierra, salvo donde cayeron.
			if spec.front and z > z_front and z < z_back and x > spec.neck.position.x - wide and x < spec.neck.end.x + wide and not _in_spans(_open_front, x):
				continue
			if is_collapsed and not over_neck and _inside(x, z):
				continue
			var a := iz * xs.size() + ix
			var c := a + xs.size()
			if over_neck:
				neck.append_array(PackedVector3Array([points[a], points[a + 1], points[c], points[a + 1], points[c + 1], points[c]]))
			else:
				ground.append_array(PackedVector3Array([beside[a], beside[a + 1], beside[c], beside[a + 1], beside[c + 1], beside[c]]))
	return {"ground": ground, "neck": neck, "fill": _fill_faces() if is_collapsed else PackedVector3Array()}


## `over_roof`: en el borde del cuello, la tierra que tapa su techo (si no, la de al lado).
func _height(x: float, z: float, ground: float, over_roof: bool = true) -> float:
	var y := spec.surface_at(x, z, ground)
	var least := ground - CellarSpec.RIM_DEPTH
	if absf(x) <= spec.half.x + 0.001 and absf(z) <= spec.half.y + 0.001:
		least = maxf(ground, 0.0) + 0.015
	var on_neck := over_roof and x >= spec.neck.position.x - 0.001 and x <= spec.neck.end.x + 0.001 and z >= _cover_z - 0.001 and z < spec.end_z + 0.3
	if on_neck:
		least = maxf(least, spec.roof_top(z) + 0.02)
		y = maxf(y, least)
	if not craters.is_empty():
		y = _cratered(x, z, y, least)
	if is_collapsed:
		var outside := CellarSpec._distance(Rect2(-spec.half, spec.half * 2.0), x, z)
		y = lerpf(minf(y, least), y, smoothstep(0.0, 0.8, outside)) if not on_neck else y
	if not _holds.is_empty() and not on_neck:
		y = minf(y, maxf(_held_height(x, z), least))
	return y


## Un solo hundimiento: el mayor de todos los cráteres, no la suma.
func _cratered(x: float, z: float, y: float, least: float) -> float:
	var down := 0.0
	var up := 0.0
	var churn := 0.0
	for k in craters.size():
		var crater := craters[k]
		var offset := Vector2(x - crater.x, z - crater.y)
		if offset.length_squared() > pow(crater.z * TerrainCrater.REACH, 2.0):
			continue
		var change := TerrainCrater.profile_at(offset, crater.z, 1.0, _shapes[k]) * CRATER_DEPTH
		down = minf(down, change)
		up = maxf(up, change)
		churn = maxf(churn, smoothstep(1.0, 0.7, offset.length() / crater.z))
	var hits := 0.0
	for crater in craters:
		hits += crater.w
	var bump := _noise.get_noise_3d(x * 2.6, z * 2.6, hits * 7.0) * CHURN * churn
	var floor_y := least + MIN_COVER * churn
	return maxf(y + (maxf(down, -CRATER_DEPTH) if down < 0.0 else up) + bump, minf(floor_y, y))


## Alto hasta el que se queda la tierra junto a lo que falta.
func _held_height(x: float, z: float) -> float:
	var cap := INF
	for k in range(0, _holds.size(), 4):
		var side := int(_holds[k + 3])
		if (side == Side.WEST and x > _holds[k] + 0.01) or (side == Side.EAST and x < _holds[k] - 0.01) \
				or (side == Side.FRONT and z < _holds[k + 1] - T - 0.01):
			continue
		var gap := Vector2(x - _holds[k], maxf(z - _holds[k + 1], 0.0) if side == Side.FRONT else z - _holds[k + 1]).length()
		cap = minf(cap, _holds[k + 2] + maxf(gap - 0.15, 0.0) * SLUMP_SLOPE)
	return cap


# --- Pozo ------------------------------------------------------------------------------------

## Alto del relleno sobre el suelo de la bóveda.
func _fill_height(x: float, z: float) -> float:
	var inner := spec.half - Vector2.ONE * T
	var bumps := _noise.get_noise_2d(x * 1.1, z * 1.1) * FILL_BUMPS + _noise.get_noise_2d(x * 3.1 + 40.0, z * 3.1) * FILL_BUMPS * 0.35
	var beside := minf(inner.x - absf(x), z + inner.y)
	var height := FILL_HEIGHT + bumps + 0.4 * smoothstep(1.1, 0.0, beside)
	var ramp := clampf((z - (inner.y - RAMP_LENGTH)) / RAMP_LENGTH, 0.0, 1.0)
	return maxf(height * (1.0 - ramp), 0.0) + lerpf(0.0, LEVEL - 0.03, ramp)


func _fill_faces() -> PackedVector3Array:
	var half := spec.half
	var xs := CellarEntrance.lines(-half.x, half.x, [], DAMAGED_STEP)
	var zs := CellarEntrance.lines(-half.y, half.y, [half.y - T], DAMAGED_STEP)
	var faces := PackedVector3Array()
	for iz in zs.size() - 1:
		for ix in xs.size() - 1:
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(xs[ix], zs[iz]), Vector2(xs[ix + 1], zs[iz]), Vector2(xs[ix], zs[iz + 1]), Vector2(xs[ix + 1], zs[iz + 1])]:
				corners.append(Vector3(corner.x, _fill_height(corner.x, corner.y), corner.y))
			faces.append_array(PackedVector3Array([corners[0], corners[1], corners[2], corners[1], corners[3], corners[2]]))
	return faces


# --- Medidas ---------------------------------------------------------------------------------

## Cuánto sale la tierra de la bóveda: en una ladera, lo que necesita para llegar al terreno del lado bajo.
func _margin() -> float:
	var half := spec.half
	var margin := spec.reach
	while margin < CellarEntrance.MAX_MARGIN:
		var hanging := false
		for k in 9:
			var u := lerpf(-1.0, 1.0, k / 8.0)
			for at: Vector2 in [Vector2(u * (half.x + margin), half.y + margin), Vector2(u * (half.x + margin), -half.y - margin),
					Vector2(half.x + margin, u * half.y), Vector2(-half.x - margin, u * half.y)]:
				hanging = hanging or _ground(at.x, at.y) < -margin * CellarSpec.EXPOSED_SLOPE
		if not hanging:
			break
		margin += GRID_STEP
	return margin


## z desde donde la tierra tapa el techo del cuello: todo, con el frente; si no, donde la loma lo alcanza.
func _cover_from() -> float:
	if spec.front:
		return spec.behind_front()
	var x := spec.neck.get_center().x
	var z := spec.bend_z
	while z < spec.end_z and spec.surface_at(x, z, _ground(x, z)) < spec.roof_top(z) + 0.02:
		z += 0.02
	return minf(z, spec.end_z)
