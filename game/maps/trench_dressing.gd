class_name TrenchDressing
extends RefCounted

## JUG-319 (D633): lo que lleva encima un trozo de trinchera, solo para la vista: terrones sueltos en los montones, el
## hombro y el pie de las paredes; pasto y raíces que cuelgan del borde; ramitas. Todo por instancias, siempre igual para el
## mismo lugar (azar fijo por trinchera y trozo) y apoyado en la superficie de verdad (TrenchShape.surface): si la pared
## cede, lo de encima baja con ella o queda tapado. Sin fotos: las mallas se hacen aquí.
## Los terrones no chocan: el montón que para balas es el de TrenchShape, con su tope para poder tirar por encima.

## JUG-320: PLANK y LOG, las tablas y los troncos del refuerzo (TrenchRevetment); SACK, los sacos de tierra de un refugio.
enum Item { CLOD, STRAW, STICK, PLANK, LOG, SACK }

const SHADER: Shader = preload("res://game/maps/trench_dressing.gdshader")
## Hasta dónde se ve cada cosa (m).
const RANGES: Array[float] = [70.0, 32.0, 30.0, 130.0, 160.0, 130.0]
## Cantidad por metro de trinchera, por tipo.
const CLODS_PER_M: Array[float] = [62.0, 58.0]
const STRAW_PER_M: Array[float] = [16.0, 4.0]
const STICKS_PER_M: Array[float] = [3.0, 3.0]
## Terrones: la tierra oscura de los montones y, menos, la arcilla (JUG-321: igual en los dos tipos).
const TOPSOIL: Color = Color(0.29, 0.23, 0.188)
const SUBSOIL: Color = Color(0.43, 0.315, 0.24)

static var _meshes: Array[ArrayMesh] = []
static var _material: ShaderMaterial


## Datos de las MultiMesh del trozo `index`: {Item: PackedFloat32Array (12 de la base y 4 de color por pieza)}.
static func build(context: Dictionary, index: int) -> Dictionary:
	var lines: Array[TrenchShape.Line] = context["lines"]
	var houses: Array[Dictionary] = context["houses"]
	var map: MapData = context["map"]
	var own := lines[0]
	var kind := own.trench.style
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([own.seed, index])
	var out := {Item.CLOD: PackedFloat32Array(), Item.STRAW: PackedFloat32Array(), Item.STICK: PackedFloat32Array()}
	var from := index * TrenchShape.CHUNK
	var length := minf(TrenchShape.CHUNK, own.trench.length - from)
	if length <= 0.0:
		return out
	for n in roundi(CLODS_PER_M[kind] * length):
		_clod(out[Item.CLOD], map, lines, houses, from + rng.randf() * length, rng)
	for n in roundi(STRAW_PER_M[kind] * length):
		_straw(out[Item.STRAW], map, lines, houses, from + rng.randf() * length, rng)
	for n in roundi(STICKS_PER_M[kind] * length):
		_stick(out[Item.STICK], map, lines, houses, from + rng.randf() * length, rng)
	return out


static func _clod(buffer: PackedFloat32Array, map: MapData, lines: Array[TrenchShape.Line], houses: Array[Dictionary], s: float, rng: RandomNumberGenerator) -> void:
	var own := lines[0]
	var hand := own.trench.style == TrenchStyle.Kind.HAND
	# El azar se gasta siempre igual: lo que se quita no corre lo demás.
	var side := 1.0 if rng.randf() < (0.5 if hand else 0.7) else -1.0
	var where := rng.randf()
	var spread := rng.randf()
	var dice := rng.randf()
	var tone := rng.randf()
	var turn := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	var squash := Vector3(rng.randf_range(0.75, 1.25), rng.randf_range(0.6, 0.95), rng.randf_range(0.75, 1.25))
	var look := own.look
	var size := 0.045 + 0.25 * pow(dice, 4.0)
	var u := 0.0
	if where < (0.14 if hand else 0.05):
		# Al pie de la pared, caídos.
		u = own.half * lerpf(0.55, 0.98, sqrt(spread))
		size *= 0.75
	elif where < 0.24:
		# Rodados afuera, sobre el pasto.
		u = own.foot * lerpf(0.85, 1.22, spread)
		size *= 0.7
	else:
		var near := own.top + float(look["shoulder"]) * 0.8 + 0.06
		u = lerpf(near, own.foot - 0.05, spread)
		# Los grandes, en lo alto del montón.
		size *= 1.15 - 0.55 * absf((u - near) / (own.foot - near) - 0.4)
	if TrenchShape.depth_on(own, s) < 0.2 or (u < own.top + 0.05 and TrenchShape.rough_on(own, s, side) < 0.5):
		return
	var p := own.point_on(s) + own.left_at(s) * side * u
	var at := TrenchShape.surface(lines, houses, p)
	var kind: int = at[1]
	if kind == TrenchShape.Kind.WALL or (kind == TrenchShape.Kind.NONE and u < own.top + 0.6):
		return
	if not houses.is_empty() and MapTerrain.in_cutout(houses, Vector3(p.x, 0, p.y), 0.2):
		return
	# Donde la pared cedió no queda montón: tampoco sus terrones grandes.
	if kind == TrenchShape.Kind.BERM and size > 0.16 and float(at[0]) < 0.07:
		size *= 0.5
	var y := map.height_at(Vector3(p.x, 0, p.y)) + float(at[0]) + size * squash.y * 0.16
	var color := TOPSOIL.lerp(SUBSOIL, smoothstep(0.4, 0.95, tone + 0.15 * TrenchShape.noise(p, 0.9, 31)))
	color = color.darkened(0.25 * rng.randf())
	put(buffer, Basis.from_euler(turn).scaled(squash * size), Vector3(p.x, y, p.y), color)


## Matas secas y verdes con las raíces al aire: cuelgan sobre el borde.
static func _straw(buffer: PackedFloat32Array, map: MapData, lines: Array[TrenchShape.Line], houses: Array[Dictionary], s: float, rng: RandomNumberGenerator) -> void:
	var own := lines[0]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var spread := rng.randf()
	var outside := rng.randf() < 0.45
	var lean := rng.randf_range(0.35, 1.25)
	var turn := rng.randf_range(-0.7, 0.7)
	var size := rng.randf_range(0.7, 1.25)
	var green := rng.randf()
	# Manchones: hay tramos con pasto en el borde y tramos pelados.
	if TrenchShape.noise(Vector2(s, side * 9.0 + own.seed), 2.2, 32) < -0.12 or TrenchShape.depth_on(own, s) < 0.25:
		return
	if TrenchShape.fill_on(own, s, side) > 0.25:
		return
	var u := lerpf(own.top + 0.02, own.top + 0.2, spread) if not outside else lerpf(own.foot * 0.8, own.foot * 1.03, spread)
	var left := own.left_at(s) * side
	var p := own.point_on(s) + left * u
	var at := TrenchShape.surface(lines, houses, p)
	if int(at[1]) == TrenchShape.Kind.FLOOR or int(at[1]) == TrenchShape.Kind.WALL:
		return
	if not houses.is_empty() and MapTerrain.in_cutout(houses, Vector3(p.x, 0, p.y), 0.2):
		return
	var y := map.height_at(Vector3(p.x, 0, p.y)) + float(at[0]) - 0.02
	# La mata se acuesta hacia el hueco (las de afuera, hacia cualquier lado).
	var inward := -left if not outside else left.rotated(turn * 3.0)
	inward = inward.rotated(turn)
	var axis := Vector3(inward.y, 0.0, -inward.x)
	if outside:
		lean *= 0.5
	var basis := Basis(axis, lean) * Basis(Vector3.UP, green * 40.0)
	var color := Color(0.5, 0.42, 0.26).lerp(Color(0.27, 0.34, 0.15), smoothstep(0.55, 0.9, green))
	color.a = 1.0
	put(buffer, basis.scaled(Vector3.ONE * size), Vector3(p.x, y, p.y), color.lightened(spread * 0.12))


## Ramitas tiradas en el montón y el hombro, y raíces que asoman de la pared.
static func _stick(buffer: PackedFloat32Array, map: MapData, lines: Array[TrenchShape.Line], houses: Array[Dictionary], s: float, rng: RandomNumberGenerator) -> void:
	var own := lines[0]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var root := rng.randf() < 0.55
	var spread := rng.randf()
	var turn := rng.randf() * TAU
	var droop := rng.randf_range(0.2, 1.1)
	var size := rng.randf_range(0.5, 1.2)
	var depth := TrenchShape.depth_on(own, s)
	if depth < 0.5 or TrenchShape.fill_on(own, s, side) > 0.2 or (root and TrenchShape.rough_on(own, s, side) < 0.5):
		return
	var left := own.left_at(s) * side
	if root:
		var under := lerpf(0.06, 0.4, spread)
		var p := own.point_on(s) + left * (own.top - 0.02)
		var y := map.height_at(Vector3(p.x, 0, p.y)) - under
		var out_dir := Vector3(-left.x, -droop * 0.8, -left.y).normalized()
		var x_axis := out_dir.cross(Vector3.UP).normalized()
		var basis := Basis(x_axis, out_dir, x_axis.cross(out_dir)) * Basis(Vector3.UP, turn)
		put(buffer, basis.scaled(Vector3(0.55, 0.34 * size, 0.55)), Vector3(p.x, y, p.y), Color(0.42, 0.33, 0.25))
		return
	var u := lerpf(own.top + 0.1, own.foot * 1.1, spread)
	var p := own.point_on(s) + left * u
	var at := TrenchShape.surface(lines, houses, p)
	if int(at[1]) == TrenchShape.Kind.FLOOR or int(at[1]) == TrenchShape.Kind.WALL:
		return
	if not houses.is_empty() and MapTerrain.in_cutout(houses, Vector3(p.x, 0, p.y), 0.3):
		return
	var y := map.height_at(Vector3(p.x, 0, p.y)) + float(at[0]) + 0.02
	var basis := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, PI * 0.5 - 0.06)
	put(buffer, basis.scaled_local(Vector3(size, size * 0.9, size)), Vector3(p.x, y, p.y), Color(0.5, 0.42, 0.33).darkened(droop * 0.25))


static func put(buffer: PackedFloat32Array, basis: Basis, at: Vector3, color: Color) -> void:
	buffer.append_array([basis.x.x, basis.y.x, basis.z.x, at.x, basis.x.y, basis.y.y, basis.z.y, at.y,
		basis.x.z, basis.y.z, basis.z.z, at.z, color.r, color.g, color.b, 1.0])


## Pone (o quita) las piezas de `item` con los datos `buffer` en el nodo `view` (null: uno nuevo). Devuelve el nodo o null.
static func apply(view: MultiMeshInstance3D, item: int, buffer: PackedFloat32Array) -> MultiMeshInstance3D:
	if buffer.is_empty():
		if view != null:
			view.queue_free()
		return null
	if view == null:
		view = MultiMeshInstance3D.new()
		view.name = "Dressing%d" % item
		view.visibility_range_end = RANGES[item]
		view.material_override = material() if item < Item.PLANK else FieldWorks.material()
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if item == Item.CLOD or item >= Item.PLANK else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh_of(item)
	multimesh.instance_count = buffer.size() / 16
	multimesh.buffer = buffer
	view.multimesh = multimesh
	return view


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		var earth := TextureLibrary.get_entry(TextureLibrary.first_downloaded(TrenchService.MUD_CATEGORY))
		if earth != null and not earth.albedo_path.is_empty():
			_material.set_shader_parameter("has_earth", true)
			_material.set_shader_parameter("earth_albedo", load(earth.albedo_path))
	return _material


static func mesh_of(item: int) -> ArrayMesh:
	if _meshes.is_empty():
		_meshes = [_clod_mesh(), _straw_mesh(), _stick_mesh(), FieldWorks.plank_mesh(), FieldWorks.log_mesh(), FieldWorks.sack_mesh()]
	return _meshes[item]


# --- Mallas -------------------------------------------------------------------------------------------------
# Color del vértice: a = 1 tierra (lleva la textura), 0 planta.

## Terrón: un icosaedro abollado, con caras (la tierra parte en caras).
static func _clod_mesh() -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var points: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 319
	for n in points.size():
		points[n] = points[n].normalized() * rng.randf_range(0.36, 0.56)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Array in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
			[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		var a := points[face[0]]
		var b := points[face[1]]
		var c := points[face[2]]
		var flat := (b - a).cross(c - a).normalized()
		for p: Vector3 in [a, c, b]:
			# Entre cara y bola: se nota el quiebre sin parecer una piedra tallada.
			tool.set_normal((flat * 0.65 + p.normalized() * 0.35).normalized())
			tool.set_color(Color(1, 1, 1, 1))
			tool.add_vertex(p)
	tool.index()
	return tool.commit()


## Mata: hojas largas y finas que caen por la punta.
static func _straw_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 633
	for blade in 20:
		var yaw := rng.randf() * TAU
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		var across := Vector3(-out.z, 0.0, out.x) * rng.randf_range(0.0035, 0.0065)
		var tall := rng.randf_range(0.22, 0.46)
		var bend := rng.randf_range(0.15, 0.6)
		var root := Vector3(rng.randf_range(-0.05, 0.05), 0.0, rng.randf_range(-0.05, 0.05))
		var shade := rng.randf_range(0.65, 1.1)
		var before: Array[Vector3] = []
		for n in 4:
			var h := n / 3.0
			var center := root + out * bend * tall * h * h + Vector3.UP * tall * (h - 0.35 * bend * h * h)
			var wide := across * (1.0 - h * 0.9)
			var row: Array[Vector3] = [center - wide, center + wide]
			if n > 0:
				for p: Vector3 in [before[0], row[0], before[1], before[1], row[0], row[1]]:
					tool.set_normal((Vector3.UP + out * 0.35).normalized())
					var tone := shade * lerpf(0.55, 1.0, clampf(p.y / tall, 0.0, 1.0))
					tool.set_color(Color(tone, tone, tone, 0.0))
					tool.add_vertex(p)
			before = row
	tool.index()
	return tool.commit()


## Ramita: un tallo quebrado con una horqueta, a lo largo de y (0 a 1 m).
static func _stick_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_twig(tool, [Vector3.ZERO, Vector3(0.03, 0.3, 0.02), Vector3(-0.02, 0.62, 0.05), Vector3(0.05, 1.0, 0.03)], 0.013)
	_twig(tool, [Vector3(0.0, 0.45, 0.03), Vector3(0.14, 0.66, 0.0), Vector3(0.2, 0.85, -0.05)], 0.007)
	tool.index()
	return tool.commit()


static func _twig(tool: SurfaceTool, path: Array[Vector3], radius: float) -> void:
	var rings: Array = []
	for n in path.size():
		var thick := radius * (1.0 - 0.7 * n / (path.size() - 1))
		var ring: Array[Vector3] = []
		for k in 4:
			ring.append(path[n] + Vector3(cos(k * TAU / 4.0), 0.0, sin(k * TAU / 4.0)) * thick)
		rings.append(ring)
	for n in range(1, rings.size()):
		for k in 4:
			var a: Vector3 = rings[n - 1][k]
			var b: Vector3 = rings[n - 1][(k + 1) % 4]
			var c: Vector3 = rings[n][(k + 1) % 4]
			var d: Vector3 = rings[n][k]
			var normal := Vector3(cos((k + 0.5) * TAU / 4.0), 0.0, sin((k + 0.5) * TAU / 4.0))
			for p: Vector3 in [a, b, c, a, c, d]:
				tool.set_normal(normal)
				tool.set_color(Color(1, 1, 1, 0))
				tool.add_vertex(p)
