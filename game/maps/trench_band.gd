class_name TrenchBand
extends RefCounted

## JUG-175 (C-12, D386): dibujo de una trinchera o un pozo en el creador de mapas: una banda de tierra sobre
## el terreno a lo largo de la línea (el fondo oscuro, más claro en las rampas; el talud y el parapeto a los
## lados). Sin colisión: el hueco de verdad lo cava TrenchService al probar el mapa.

const STEP: float = 0.5
const LIFT: float = 0.05
const FLOOR_COLOR: Color = Color(0.2, 0.15, 0.1)
const RIM_COLOR: Color = Color(0.42, 0.33, 0.23)
const BERM_COLOR: Color = Color(0.55, 0.45, 0.32)
const OUTLINE_COLOR: Color = Color(0.85, 0.7, 0.35)
const OUTLINE_WIDTH: float = 0.1
const OUTLINE_LIFT: float = 0.08


## Banda a lo largo de la curva `points` (x, z del mundo; RoadPath: pasa por todos los puntos) con las rampas
## de las puntas (m; 0: punta recta). `origin`: se resta a los vértices (la posición del nodo que la lleva).
static func build(map: MapData, points: PackedVector2Array, ramp_start: float = Trench.RAMP, ramp_end: float = Trench.RAMP,
		origin: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var samples := RoadPath.sample(points, STEP)
	var view := MeshInstance3D.new()
	view.name = "TrenchBand"
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if samples.positions.size() < 2:
		return view
	var length := samples.length()
	var probe := Trench.create("band", PackedVector3Array([Vector3.ZERO, Vector3(length, 0, 0)]))
	probe.ramp_start = ramp_start
	probe.ramp_end = ramp_end
	var top := Trench.top_half()
	var half := Trench.WIDTH * 0.5
	var across: Array[float] = [top + Trench.BERM_WIDTH, top, half, -half, -top, -top - Trench.BERM_WIDTH]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for n in samples.positions.size():
		var center := samples.positions[n]
		var tangent := samples.tangents[n]
		var left := Vector2(tangent.y, -tangent.x)
		var share := clampf(probe.ramp_share(samples.distances[n]), 0.0, 1.0)
		var floor_color := RIM_COLOR.lerp(FLOOR_COLOR, share)
		var colors: Array[Color] = [BERM_COLOR, RIM_COLOR, floor_color, floor_color, RIM_COLOR, BERM_COLOR]
		var row: Array = []
		for c in across.size():
			var p := center + left * across[c]
			var world := Vector3(p.x, map.height_at(Vector3(p.x, 0, p.y)) + LIFT, p.y)
			row.append([world - origin, colors[c]])
		rows.append(row)
	for n in range(1, rows.size()):
		for c in across.size() - 1:
			var corners: Array = [rows[n - 1][c], rows[n][c], rows[n][c + 1], rows[n - 1][c + 1]]
			for index: int in [0, 1, 2, 0, 2, 3]:
				tool.set_color(corners[index][1])
				tool.add_vertex(corners[index][0])
	tool.generate_normals()
	view.mesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	view.material_override = material
	return view


## JUG-176 (D390): contorno del borde de arriba de un tramo recto (de `points[0]` a `points[1]`, medio ancho
## `half`): una cinta fina sobre el suelo. `origin`: se resta a los vértices.
static func outline(map: MapData, points: PackedVector2Array, half: float, origin: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = "TrenchOutline"
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if points.size() < 2 or points[0].distance_to(points[1]) < 0.01:
		return view
	var dir := (points[1] - points[0]).normalized()
	var left := Vector2(dir.y, -dir.x)
	var corners: Array[Vector2] = [points[0] + left * half, points[1] + left * half, points[1] - left * half, points[0] - left * half]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(OUTLINE_COLOR)
	for e in 4:
		var a := corners[e]
		var b := corners[(e + 1) % 4]
		var inward := (corners[(e + 2) % 4] + corners[(e + 3) % 4]) * 0.5 - (a + b) * 0.5
		var inner := inward.normalized() * OUTLINE_WIDTH
		var quad: Array[Vector2] = [a, b, b + inner, a + inner]
		var lifted: Array[Vector3] = []
		for p in quad:
			lifted.append(Vector3(p.x, map.height_at(Vector3(p.x, 0, p.y)) + OUTLINE_LIFT, p.y) - origin)
		for index: int in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(lifted[index])
	view.mesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	view.material_override = material
	return view


## Línea quebrada de la trinchera trazada con la curva de `points` (puntos cada `step` m, sin los que
## siguen casi derecho: menos tramos para TrenchService). En el plano (y 0).
static func polyline(points: PackedVector2Array, step: float = 1.0, max_turn_degrees: float = 7.0, max_span: float = 12.0) -> PackedVector3Array:
	var samples := RoadPath.sample(points, step)
	var out := PackedVector3Array()
	if samples.positions.size() < 2:
		return out
	var last := samples.positions.size() - 1
	out.append(Vector3(samples.positions[0].x, 0, samples.positions[0].y))
	var kept_dir := samples.tangents[0]
	var kept_at := 0.0
	for n in range(1, last):
		var turned := rad_to_deg(absf(kept_dir.angle_to(samples.tangents[n])))
		if turned > max_turn_degrees or samples.distances[n] - kept_at > max_span:
			out.append(Vector3(samples.positions[n].x, 0, samples.positions[n].y))
			kept_dir = samples.tangents[n]
			kept_at = samples.distances[n]
	out.append(Vector3(samples.positions[last].x, 0, samples.positions[last].y))
	return out
