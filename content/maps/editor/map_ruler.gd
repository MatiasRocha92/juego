class_name MapRuler
extends Node3D

## JUG-152 (C-1, D348): regla del creador de mapas. Clic pone puntos y la línea va pegada al terreno.
## Cada tramo muestra su largo y la punta muestra el total. `summary()` da el largo en planta, el largo
## sobre el terreno, el desnivel, lo que sube y baja, y la pendiente más fuerte.
## La medida es solo para mirar: no se guarda en el mapa ni entra en deshacer.

signal changed

## Altura de la línea sobre el terreno (m) y paso del muestreo a lo largo de cada tramo (m).
const LINE_LIFT: float = 0.25
## Ancho de la cinta de la línea (m).
const LINE_WIDTH: float = 0.35
const SAMPLE_STEP: float = 0.5
const LINE_COLOR: Color = Color(0.957, 0.737, 0.392)
const HOVER_COLOR: Color = Color(0.957, 0.737, 0.392, 0.55)
## Altura de los carteles sobre la línea (m).
const LABEL_LIFT: float = 1.2

var map: MapData
## Puntos puestos (sobre el terreno).
var points: Array[Vector3] = []
## Punta provisoria bajo el ratón (INF: ninguna).
var hover: Vector3 = Vector3.INF
## Terminada: el próximo clic empieza otra medida.
var finished: bool = false

var _mesh := ImmediateMesh.new()
var _labels := Node3D.new()


func _ready() -> void:
	var line := MeshInstance3D.new()
	line.name = "Line"
	line.mesh = _mesh
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.render_priority = 2
	line.material_override = material
	add_child(line)
	_labels.name = "Labels"
	add_child(_labels)


func add_point(point: Vector3) -> void:
	if finished:
		clear()
	points.append(_on_ground(point))
	_rebuild()


## Punta provisoria que sigue al ratón.
func set_hover(point: Vector3) -> void:
	if finished or points.is_empty():
		return
	var at := _on_ground(point) if point.is_finite() else Vector3.INF
	if at == hover:
		return
	hover = at
	_rebuild()


## Termina la medida (con menos de dos puntos, la borra).
func finish() -> void:
	if points.size() < 2:
		clear()
		return
	finished = true
	hover = Vector3.INF
	_rebuild()


func remove_last() -> void:
	if points.is_empty():
		return
	points.pop_back()
	finished = false
	_rebuild()


func clear() -> void:
	points.clear()
	hover = Vector3.INF
	finished = false
	_rebuild()


func is_measuring() -> bool:
	return not points.is_empty()


## Resumen de la medida, con la punta provisoria si `with_hover`. Claves:
## - segments: largo en planta de cada tramo (m);
## - horizontal: largo en planta;
## - surface: largo sobre el terreno;
## - rise: desnivel del último punto contra el primero (m);
## - climb, descent: lo que sube y lo que baja;
## - max_slope: pendiente más fuerte (%), medida en pasos de SAMPLE_STEP.
func summary(with_hover: bool = true) -> Dictionary:
	var path := _path(with_hover)
	var segments: Array[float] = []
	var result := {"segments": segments, "horizontal": 0.0, "surface": 0.0, "rise": 0.0, "climb": 0.0, "descent": 0.0,
		"max_slope": 0.0, "points": path.size()}
	if path.size() < 2:
		return result
	for i in range(1, path.size()):
		var flat := _flat(path[i - 1]).distance_to(_flat(path[i]))
		segments.append(flat)
		result["horizontal"] += flat
		var samples := _samples(path[i - 1], path[i])
		for k in range(1, samples.size()):
			var a := samples[k - 1]
			var b := samples[k]
			result["surface"] += a.distance_to(b)
			var dy := b.y - a.y
			if dy > 0.0:
				result["climb"] += dy
			else:
				result["descent"] -= dy
			var run := _flat(a).distance_to(_flat(b))
			if run > 0.001:
				result["max_slope"] = maxf(result["max_slope"], absf(dy) / run * 100.0)
	result["rise"] = path[path.size() - 1].y - path[0].y
	return result


## Metros con coma decimal («12,5 m»; desde 1000 m, «1,25 km»).
static func meters(value: float) -> String:
	if absf(value) >= 1000.0:
		return ("%.2f km" % (value / 1000.0)).replace(".", ",")
	return ("%.1f m" % value).replace(".", ",")


func _path(with_hover: bool) -> Array[Vector3]:
	var path: Array[Vector3] = points.duplicate()
	if with_hover and not finished and hover.is_finite() and not points.is_empty():
		path.append(hover)
	return path


func _on_ground(point: Vector3) -> Vector3:
	return Vector3(point.x, map.height_at(point) if map != null else point.y, point.z)


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


## Puntos sobre el terreno cada SAMPLE_STEP entre `a` y `b` (los dos incluidos).
func _samples(a: Vector3, b: Vector3) -> Array[Vector3]:
	var count := maxi(1, ceili(_flat(a).distance_to(_flat(b)) / SAMPLE_STEP))
	var list: Array[Vector3] = []
	for k in count + 1:
		list.append(_on_ground(a.lerp(b, float(k) / count)))
	return list


func _rebuild() -> void:
	_mesh.clear_surfaces()
	for child in _labels.get_children():
		_labels.remove_child(child)
		child.queue_free()
	var path := _path(true)
	if path.size() >= 2:
		# Cinta plana de LINE_WIDTH sobre el terreno (dos triángulos por muestra).
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(1, path.size()):
			var provisional := i == path.size() - 1 and path.size() > points.size()
			var color := HOVER_COLOR if provisional else LINE_COLOR
			var along := path[i] - path[i - 1]
			along.y = 0.0
			if along.length() < 0.001:
				continue
			var side := Vector3(-along.z, 0.0, along.x).normalized() * (LINE_WIDTH * 0.5)
			var samples := _samples(path[i - 1], path[i])
			for k in range(1, samples.size()):
				var a := samples[k - 1] + Vector3.UP * LINE_LIFT
				var b := samples[k] + Vector3.UP * LINE_LIFT
				for vertex: Vector3 in [a - side, a + side, b + side, a - side, b + side, b - side]:
					_mesh.surface_set_color(color)
					_mesh.surface_add_vertex(vertex)
		_mesh.surface_end()
	var info := summary(true)
	var segments: Array[float] = info["segments"]
	for i in segments.size():
		if segments.size() > 1:
			var middle := path[i].lerp(path[i + 1], 0.5)
			_add_label(meters(segments[i]), _on_ground(middle) + Vector3.UP * LABEL_LIFT, 24)
	for point in path:
		_add_label("●", point + Vector3.UP * LINE_LIFT, 18)
	if path.size() >= 2:
		var total := "Total %s" % meters(info["horizontal"])
		var rise: float = info["rise"]
		if absf(rise) >= 0.05:
			total += "  ·  %s%s" % ["↑ " if rise > 0.0 else "↓ ", meters(absf(rise))]
		_add_label(total, path[path.size() - 1] + Vector3.UP * (LABEL_LIFT + 1.0), 30)
	changed.emit()


func _add_label(text: String, at: Vector3, font_size: int) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0008
	label.font_size = font_size
	label.outline_size = 8
	label.modulate = Color.WHITE if font_size < 30 else LINE_COLOR
	label.outline_modulate = Color(0.08, 0.08, 0.07)
	label.render_priority = 3
	label.outline_render_priority = 2
	_labels.add_child(label)
