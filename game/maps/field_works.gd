class_name FieldWorks
extends RefCounted

## JUG-320 (D634): piezas de las obras de campaña (refuerzo de trincheras, refugios): tabla, tronco y saco de tierra. Mallas
## hechas aquí, de 1 m (la instancia les da su tamaño), y un solo material (field_works.gdshader) sin fotos.
## - Tabla: caja con los cantos matados; a lo largo de x, alto y, grueso z.
## - Tronco: a lo largo de x, diámetro 1 en y y z, con un poco de conicidad y las testas a la vista.
## - Saco: x largo, y alto, z ancho.
## El alfa del color del vértice dice qué es: 0 tabla, 0,5 saco, 1 tronco.

const SHADER: Shader = preload("res://game/maps/field_works.gdshader")
const LOG_SIDES: int = 9

static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


static func plank_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Perfil en (y, z) con los cantos matados, extruido a lo largo de x.
	var bevel := Vector2(0.05, 0.22)
	var ring: Array[Vector2] = [Vector2(-0.5 + bevel.x, -0.5), Vector2(0.5 - bevel.x, -0.5), Vector2(0.5, -0.5 + bevel.y), Vector2(0.5, 0.5 - bevel.y),
		Vector2(0.5 - bevel.x, 0.5), Vector2(-0.5 + bevel.x, 0.5), Vector2(-0.5, 0.5 - bevel.y), Vector2(-0.5, -0.5 + bevel.y)]
	_extrude(tool, ring, ring, false, Color(1, 1, 1, 0.0))
	return tool.commit()


static func log_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 320
	var a: Array[Vector2] = []
	var b: Array[Vector2] = []
	for k in LOG_SIDES:
		var angle := k * TAU / LOG_SIDES
		var thick := rng.randf_range(0.47, 0.53)
		a.append(Vector2(cos(angle), sin(angle)) * thick)
		b.append(Vector2(cos(angle), sin(angle)) * thick * 0.9)
	_extrude(tool, a, b, true, Color(1, 1, 1, 1.0))
	return tool.commit()


## Une dos perfiles (en y, z) de x −0,5 a 0,5 y tapa las puntas.
static func _extrude(tool: SurfaceTool, a: Array[Vector2], b: Array[Vector2], round: bool, color: Color) -> void:
	var count := a.size()
	tool.set_color(color)
	for k in count:
		var n := (k + 1) % count
		var p := [Vector3(-0.5, a[k].x, a[k].y), Vector3(-0.5, a[n].x, a[n].y), Vector3(0.5, b[n].x, b[n].y), Vector3(0.5, b[k].x, b[k].y)]
		var flat := Vector3(0.0, a[n].y - a[k].y, -(a[n].x - a[k].x)).normalized()
		if flat.dot(Vector3(0.0, a[k].x + a[n].x, a[k].y + a[n].y)) < 0.0:
			flat = -flat
		var normals := [flat, flat, flat, flat]
		if round:
			normals = [Vector3(0.0, a[k].x, a[k].y).normalized(), Vector3(0.0, a[n].x, a[n].y).normalized(), Vector3(0.0, a[n].x, a[n].y).normalized(), Vector3(0.0, a[k].x, a[k].y).normalized()]
		_face(tool, [p[0], p[1], p[2]], [normals[0], normals[1], normals[2]], flat)
		_face(tool, [p[0], p[2], p[3]], [normals[0], normals[2], normals[3]], flat)
	for side: float in [-1.0, 1.0]:
		var ring := a if side < 0.0 else b
		var out := Vector3(side, 0.0, 0.0)
		for k in range(1, count - 1):
			_face(tool, [Vector3(side * 0.5, ring[0].x, ring[0].y), Vector3(side * 0.5, ring[k].x, ring[k].y), Vector3(side * 0.5, ring[k + 1].x, ring[k + 1].y)],
				[out, out, out], out)


## Triángulo con el frente (en Godot, el sentido de las agujas del reloj) hacia `outward`.
static func _face(tool: SurfaceTool, points: Array, normals: Array, outward: Vector3) -> void:
	var cross := ((points[1] as Vector3) - (points[0] as Vector3)).cross((points[2] as Vector3) - (points[0] as Vector3))
	var order := [0, 2, 1] if cross.dot(outward) > 0.0 else [0, 1, 2]
	for k: int in order:
		tool.set_normal(normals[k])
		tool.add_vertex(points[k])


## Saco lleno: una almohada con las puntas cosidas.
static func sack_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color(1, 1, 1, 0.5))
	var rings := 6
	var sides := 10
	var at := func(r: int, k: int) -> Vector3:
		var v := -1.0 + 2.0 * r / rings
		var fat := pow(1.0 - pow(absf(v), 3.2), 0.5)
		var angle := k * TAU / sides
		var c := cos(angle)
		var s := sin(angle)
		# Superelipse: panza aplastada.
		var y := signf(s) * pow(absf(s), 0.75) * lerpf(0.12, 1.0, fat) * 0.5
		var z := signf(c) * pow(absf(c), 0.6) * lerpf(0.86, 1.0, fat) * 0.5
		return Vector3(v * 0.5, y, z)
	for r in rings:
		for k in sides:
			var a: Vector3 = at.call(r, k)
			var b: Vector3 = at.call(r, k + 1)
			var c: Vector3 = at.call(r + 1, k + 1)
			var d: Vector3 = at.call(r + 1, k)
			var out := (a + b + c + d) * Vector3(0.1, 1.0, 1.0)
			_face(tool, [a, b, c], [_puff(a), _puff(b), _puff(c)], out)
			_face(tool, [a, c, d], [_puff(a), _puff(c), _puff(d)], out)
	return tool.commit()


static func _puff(p: Vector3) -> Vector3:
	return Vector3(p.x * 0.7, p.y * 1.6, p.z).normalized()
