class_name TireMeshes
extends RefCounted

## JUG-293 (D562): formas de una goma rota, hechas a partir de la malla de la goma sana (cualquiera, centrada en su eje y con
## el eje en X), una sola vez por modelo:
## - `flat`: la goma entera, con SECTORS formas (blend shapes), cada una aplastada contra el suelo hacia un ángulo. Al girar
##   la rueda se mezclan las dos vecinas: lo aplastado queda siempre abajo mientras el dibujo de la goma da vueltas;
## - `burst`: rasgada, hundida y con partes de menos, también con sus formas aplastadas;
## - `shreds`: pedazos de la banda que se sueltan.

const SECTORS: int = 12
## Cuánto se ensancha el costado aplastado (fracción de lo que baja).
const BULGE: float = 0.75
const SHRED_COUNT: int = 3
## JUG-294: formas distintas de llanta doblada.
const WARPS: int = 3
const SHRED_HALF_ANGLE: float = 0.38

static var _cache: Dictionary = {}

var flat: ArrayMesh
var burst: ArrayMesh
var shreds: Array[ArrayMesh] = []
var radius: float = 0.6
var width: float = 0.4


## Las de `key` (id del vehículo); `source`: goma sana; `rim`: radio de la llanta.
static func of(key: String, source: Mesh, rim: float) -> TireMeshes:
	if not _cache.has(key):
		var made := TireMeshes.new()
		made._build(source, rim)
		_cache[key] = made
	return _cache[key]


func _build(source: Mesh, rim: float) -> void:
	var arrays := source.surface_get_arrays(0)
	var material := source.surface_get_material(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	radius = 0.0
	var half := 0.01
	for v in vertices:
		radius = maxf(radius, Vector2(v.y, v.z).length())
		half = maxf(half, absf(v.x))
	width = half * 2.0
	var outer := radius
	var flat_floor := rim + VehicleTires.FLAT_CUSHION
	flat = _with_shapes(arrays, vertices, index, material, func(v: Vector3, down: Vector3) -> Vector3:
		return _squash(v, down, flat_floor, rim, half, outer))
	var torn := PackedVector3Array()
	for v in vertices:
		torn.append(_tear(v, rim))
	var kept := PackedInt32Array()
	for k in range(0, index.size(), 3):
		var c := (vertices[index[k]] + vertices[index[k + 1]] + vertices[index[k + 2]]) / 3.0
		if not _missing(c, rim, half):
			kept.append_array(index.slice(k, k + 3))
	var burst_floor := rim + VehicleTires.BURST_CUSHION
	burst = _with_shapes(arrays, torn, kept, material, func(v: Vector3, down: Vector3) -> Vector3:
		return _press(v, down, burst_floor))
	for n in SHRED_COUNT:
		shreds.append(_shred(arrays, vertices, index, material, TAU * (n + 0.3) / SHRED_COUNT, rim))


## JUG-294: `source` (llanta o rueda con el eje en X) doblada: ondulada como un plato torcido y con un borde hundido y
## plegado. `variant`, una de WARPS formas. Se arma una vez por malla.
static func warped(source: Mesh, variant: int) -> Mesh:
	var key := "w%d_%d" % [source.get_instance_id(), variant]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (variant + 1)
	var phase := rng.randf_range(0.0, TAU)
	var wave := rng.randf_range(0.16, 0.26) * (1.0 if variant % 2 == 0 else -1.0)
	var bite := Vector2.from_angle(rng.randf_range(0.0, TAU))
	var chord := rng.randf_range(0.35, 0.55)
	var fold := rng.randf_range(0.5, 0.9) * (1.0 if rng.randf() < 0.5 else -1.0)
	var size := source.get_aabb()
	var big := maxf(size.end.y, size.end.z)
	var made := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			var p := points[i]
			var flat_at := Vector2(p.y, p.z)
			var r := flat_at.length() / big
			p.x += wave * big * r * sqrt(r) * sin(2.0 * flat_at.angle() + phase)
			var over := flat_at.dot(bite) - chord * big
			if over > 0.0:
				# El borde se hunde hacia el eje y se dobla hacia un costado.
				flat_at -= bite * over * 0.6
				p.x += fold * over
			points[i] = Vector3(p.x, flat_at.x, flat_at.y)
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface(arrays, points, _index(arrays)))
		made.surface_set_material(s, source.surface_get_material(s))
	_cache[key] = made
	return made


## JUG-294: las dos mitades de `source`, partida por un corte quebrado que pasa por el eje.
static func halves(source: Mesh) -> Array[ArrayMesh]:
	var key := "h%d" % source.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var made: Array[ArrayMesh] = [ArrayMesh.new(), ArrayMesh.new()]
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index := _index(arrays)
		var sides: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
		for k in range(0, index.size(), 3):
			var c := (points[index[k]] + points[index[k + 1]] + points[index[k + 2]]) / 3.0
			sides[0 if c.y + 0.035 * sin(c.z * 40.0) > 0.0 else 1].append_array(index.slice(k, k + 3))
		# Se ve el lado de adentro del corte.
		var material := source.surface_get_material(s)
		if material is BaseMaterial3D:
			material = material.duplicate()
			(material as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		for side in 2:
			if not sides[side].is_empty():
				made[side].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface(arrays, points, sides[side]))
				made[side].surface_set_material(made[side].get_surface_count() - 1, material)
	_cache[key] = made
	return made


static func _index(arrays: Array) -> PackedInt32Array:
	if arrays[Mesh.ARRAY_INDEX] != null:
		return arrays[Mesh.ARRAY_INDEX]
	return PackedInt32Array(range((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))


## Dirección del suelo de la forma `k`, en el sistema de la goma.
static func sector_direction(k: int) -> Vector3:
	var a := TAU * k / SECTORS
	return Vector3(0.0, -cos(a), sin(a))


## Peso de cada forma para el suelo hacia `down` (sistema de la goma): [forma, siguiente, parte de la siguiente].
static func sector_blend(down: Vector3) -> Vector3:
	var at := fposmod(atan2(down.z, -down.y) / TAU * SECTORS, SECTORS)
	var first := floori(at) % SECTORS
	return Vector3(first, (first + 1) % SECTORS, at - floorf(at))


## Goma sin aire: lo de abajo, entre la llanta y el suelo, se comprime y los costados se abren.
static func _squash(v: Vector3, down: Vector3, floor_at: float, rim: float, half: float, radius: float) -> Vector3:
	var depth := v.dot(down)
	if depth <= 0.0:
		return v
	var along := v - down * depth
	along.x = 0.0
	var s := along.length()
	# Hasta dónde llega la goma sana en esta vertical y dónde empieza (la llanta).
	var outer := maxf(sqrt(maxf(radius * radius - s * s, 0.0)), depth)
	if outer <= floor_at:
		return v
	var inner := rim * sqrt(maxf(0.0, 1.0 - (s / rim) * (s / rim)))
	if depth <= inner:
		return v
	var t := (depth - inner) / maxf(outer - inner, 0.001)
	var squeezed := inner + (floor_at - inner) * t
	var lost := outer - floor_at
	var side := signf(v.x) * minf(1.0, absf(v.x) / half * 1.2)
	return v + down * (squeezed - depth) + Vector3(side * lost * BULGE * sin(PI * clampf(t, 0.0, 1.0)), 0.0, 0.0)


## Lo que pasa del suelo se dobla hacia los costados.
static func _press(v: Vector3, down: Vector3, floor_at: float) -> Vector3:
	var over := v.dot(down) - floor_at
	if over <= 0.0:
		return v
	return v - down * over + Vector3(signf(v.x) * over * 0.35, 0.0, 0.0)


## Ruido suave alrededor de la rueda (−1 a 1).
static func _wave(angle: float, shift: float) -> float:
	return (sin(angle * 2.0 + shift) + sin(angle * 5.0 + shift * 2.3) * 0.7 + sin(angle * 9.0 + shift * 4.1) * 0.4) / 2.1


static func _tear(v: Vector3, rim: float) -> Vector3:
	var flat_r := Vector2(v.y, v.z)
	var r := flat_r.length()
	var a := atan2(v.z, v.y)
	var beyond := maxf(r - rim, 0.0)
	var keep := 0.62 + 0.22 * _wave(a, 0.7)
	# Tiras que cuelgan hacia afuera.
	if _wave(a, 3.9) > 0.55:
		keep = 1.02
	var out := flat_r * ((rim + beyond * keep) / r if r > rim else 1.0)
	return Vector3(v.x * (1.0 + 0.28 * _wave(a * 1.0, 5.2) * minf(beyond * 5.0, 1.0)), out.x, out.y)


## ¿Falta el triángulo de centro `c`? Un tramo abierto en la banda y un costado comido.
static func _missing(c: Vector3, rim: float, half: float) -> bool:
	var r := Vector2(c.y, c.z).length()
	if r < rim + 0.05:
		return false
	var a := atan2(c.z, c.y)
	if _wave(a, 1.9) > 0.42:
		return true
	return absf(c.x) > half * 0.45 and _wave(a, 4.6 if c.x > 0.0 else 0.2) > 0.3 and r < rim + 0.24


static func _with_shapes(arrays: Array, base: PackedVector3Array, index: PackedInt32Array, material: Material, shape: Callable) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var data := _surface(arrays, base, index)
	var shapes: Array = []
	for k in SECTORS:
		mesh.add_blend_shape("s%02d" % k)
		var down := sector_direction(k)
		var moved := PackedVector3Array()
		moved.resize(base.size())
		for i in base.size():
			moved[i] = shape.call(base[i], down)
		var entry: Array = []
		entry.resize(Mesh.ARRAY_MAX)
		entry[Mesh.ARRAY_VERTEX] = moved
		entry[Mesh.ARRAY_NORMAL] = _normals(moved, index)
		if data[Mesh.ARRAY_TANGENT] != null:
			entry[Mesh.ARRAY_TANGENT] = data[Mesh.ARRAY_TANGENT]
		shapes.append(entry)
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, shapes)
	mesh.surface_set_material(0, material)
	# Lo aplastado se abre más que la goma sana.
	mesh.custom_aabb = mesh.get_aabb().grow(0.25)
	return mesh


static func _surface(arrays: Array, vertices: PackedVector3Array, index: PackedInt32Array) -> Array:
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = _normals(vertices, index)
	data[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
	data[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
	data[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR]
	data[Mesh.ARRAY_INDEX] = index
	return data


static func _normals(vertices: PackedVector3Array, index: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for k in range(0, index.size(), 3):
		var a := index[k]
		var b := index[k + 1]
		var c := index[k + 2]
		# Godot: las caras de frente van en el sentido del reloj.
		var n := (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 1e-14 else Vector3.UP
	return normals


## Pedazo de banda alrededor del ángulo `angle`, centrado en su medio.
static func _shred(arrays: Array, vertices: PackedVector3Array, index: PackedInt32Array, material: Material, angle: float, rim: float) -> ArrayMesh:
	var kept := PackedInt32Array()
	var middle := Vector3.ZERO
	for k in range(0, index.size(), 3):
		var c := (vertices[index[k]] + vertices[index[k + 1]] + vertices[index[k + 2]]) / 3.0
		if Vector2(c.y, c.z).length() < rim + 0.17:
			continue
		if absf(angle_difference(atan2(c.z, c.y), angle)) < SHRED_HALF_ANGLE * (0.75 + 0.35 * sin(c.x * 23.0 + angle)):
			kept.append_array(index.slice(k, k + 3))
			middle += c
	middle /= maxf(kept.size() / 3.0, 1.0)
	var moved := PackedVector3Array()
	for v in vertices:
		moved.append(v - middle)
	var mesh := ArrayMesh.new()
	if kept.is_empty():
		return mesh
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface(arrays, moved, kept))
	mesh.surface_set_material(0, material)
	return mesh
