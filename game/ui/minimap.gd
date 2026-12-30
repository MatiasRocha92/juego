class_name Minimap
extends Control

## Minimapa (RTS-019, D122), abajo a la derecha, con el norte (−z) arriba aunque gire la cámara:
## - obstáculos: las cajas de colisión del mundo (no el suelo), más claras cuanto más altas;
## - mis soldados en azul (seleccionados con borde blanco); mis heridos que necesitan ayuda
##   (abatido, crítico, estabilizado) en naranja, latiendo; los muertos no salen;
## - enemigos solo según la memoria de mis soldados (doc 11): rojo si alguno lo ve ahora,
##   círculo rojo con la confianza como opacidad si solo lo recuerda; las zonas oídas o
##   señaladas no salen;
## - el recuadro de lo que ve la cámara.
## Clic izquierdo (y arrastrar) centra la cámara en ese punto, como en Company of Heroes. Lo
## único que escribe es la posición de la cámara (`TacticalCamera.center_on`).

enum Mark { ALLY, ALLY_SELECTED, CASUALTY, ENEMY_SEEN, ENEMY_REMEMBERED }

const MARGIN: int = 12
## Lado mayor del minimapa en píxeles; el otro sigue la proporción del mapa.
const MAX_SIDE_PX: float = 220.0
const BACKGROUND: Color = Color(0.1, 0.13, 0.08, 0.85)
const BORDER: Color = Color(0.85, 0.85, 0.8, 0.9)
const OBSTACLE_LOW: Color = Color(0.45, 0.42, 0.33)
const OBSTACLE_HIGH: Color = Color(0.75, 0.75, 0.75)
## Altura a partir de la cual un obstáculo se dibuja con el color de los altos.
const HIGH_OBSTACLE_HEIGHT: float = 2.0
## Una caja cuyo techo está por debajo de esto es suelo.
const GROUND_TOP: float = 0.05
const ALLY_COLOR: Color = Color(0.3, 0.6, 1.0)
const CASUALTY_COLOR: Color = Color(1.0, 0.55, 0.0)
const ENEMY_COLOR: Color = Color(0.95, 0.2, 0.15)
const VIEW_COLOR: Color = Color(1, 1, 1, 0.8)
const DOT_RADIUS_PX: float = 3.0
const CASUALTY_RADIUS_PX: float = 5.0
## El naranja late de 1 a 1,6 veces su radio, dos veces por segundo.
const PULSE_HZ: float = 2.0
const PULSE_SCALE: float = 0.6
const WORLD_LAYER_MASK: int = 1
## JUG-019: repintar todo el minimapa a cada cuadro costaba ≈ 2,7 ms por cuadro con dibujado
## (100 soldados): cada `draw_circle` crea un polígono nuevo en el servidor de dibujado. Ahora
## el fondo, los obstáculos y el borde se dibujan al montar o cambiar de tamaño; el recuadro
## de la cámara, a cada cuadro; y las marcas son instancias de dos MultiMesh (círculos y
## anillos) cuyas posiciones y colores se actualizan a 30 Hz (a esta escala un soldado
## corriendo se mueve ≈ 0,3 px entre actualizaciones) sin volver a crear geometría.
const MARKS_REFRESH_SECONDS: float = 1.0 / 30.0
## Lados del círculo de las marcas: a 3–8 px de radio no se distingue del de `draw_circle`.
const DISC_SEGMENTS: int = 64
## Anillo de un enemigo recordado: como `draw_arc(…, 16 puntos, ancho 1,5)`.
const RING_RADIUS_PX: float = DOT_RADIUS_PX + 1.0
const RING_WIDTH_PX: float = 1.5
const RING_SEGMENTS: int = 15


## Capa del minimapa (JUG-019): un Control que dibuja con `painter` y solo se repinta cuando
## se le pide, para que lo que no cambia no se vuelva a enviar al servidor de dibujado.
class Layer extends Control:
	var painter: Callable

	func _draw() -> void:
		painter.call(self)

var _lab: Lab
var _map_rect: Rect2 = Rect2(-32, -32, 64, 64)
## {"polygon": planta en píxeles, "color"} de cada obstáculo.
var _obstacles: Array[Dictionary] = []
## JUG-189: los obstáculos en una sola malla 2D (se rehace al repintar la capa del fondo).
var _obstacle_mesh: ArrayMesh
var _dragging: bool = false
var _time: float = 0.0
var _marks_left: float = 0.0
## Capas de abajo arriba: fondo y obstáculos, recuadro de la cámara, marcas, borde.
var _terrain_layer: Layer
var _view_layer: Layer
var _marks_layer: Layer
var _border_layer: Layer
## Círculos rellenos (radio 1, escalados por instancia) y anillos de enemigos recordados.
var _discs: MultiMesh
var _rings: MultiMesh
## Lo último que se puso en cada MultiMesh: [[posición, radio, color], …] (para las pruebas; sin
## ventana el servidor de dibujado no guarda las instancias).
var _disc_entries: Array = []
var _ring_entries: Array = []


func setup(lab: Lab) -> void:
	_lab = lab
	name = "Minimap"
	_map_rect = lab.map_rect()
	var scale_px := MAX_SIDE_PX / maxf(_map_rect.size.x, _map_rect.size.y)
	custom_minimum_size = _map_rect.size * scale_px
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, MARGIN)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	_collect_obstacles(lab.navigation_region)
	if _terrain_layer == null:
		_terrain_layer = _add_layer("Terrain", _draw_terrain)
		_view_layer = _add_layer("View", _draw_view)
		_discs = _new_multimesh(_disc_mesh())
		_rings = _new_multimesh(_ring_mesh())
		_marks_layer = _add_layer("Marks", _draw_marks)
		_border_layer = _add_layer("Border", _draw_border)
	for layer: Layer in [_terrain_layer, _marks_layer, _border_layer]:
		layer.queue_redraw()
	update_marks()


func _add_layer(layer_name: String, painter: Callable) -> Layer:
	var layer := Layer.new()
	layer.name = layer_name
	layer.painter = painter
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.resized.connect(layer.queue_redraw)
	return layer


## Punto del mundo (plano x, z) → píxel del minimapa.
func world_to_map(point: Vector3) -> Vector2:
	var uv := (Vector2(point.x, point.z) - _map_rect.position) / _map_rect.size
	return uv * size


## Píxel del minimapa → punto del mundo en el suelo (y = 0).
func map_to_world(pixel: Vector2) -> Vector3:
	var flat := _map_rect.position + pixel / size * _map_rect.size
	return Vector3(flat.x, 0.0, flat.y)


## Lo que se dibuja, para las pruebas: [{"mark": Mark, "position": Vector3, "alpha": float, "id": String}].
func marks() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if _lab == null:
		return found
	var faction := _lab.controlled_faction_id
	# Enemigos: lo mejor que sabe cualquiera de los míos (visto gana a recordado; si no, la confianza).
	var enemies: Dictionary = {}
	for unit in _lab.units:
		if unit.faction_id != faction or unit.is_dead():
			continue
		if unit.is_capable():
			found.append({"mark": Mark.ALLY_SELECTED if unit.is_selected() else Mark.ALLY,
				"position": unit.global_position, "alpha": 1.0, "id": unit.entity_id})
		else:
			found.append({"mark": Mark.CASUALTY, "position": unit.global_position, "alpha": 1.0, "id": unit.entity_id})
		# JUG-019: [visto, confianza, posición] en un Array, más barato que un diccionario por registro.
		for record in unit.memory.records():
			var entity_id := record.entity_id
			if entity_id.is_empty():
				continue
			var known: Array = enemies.get(entity_id, [])
			var better: bool = known.is_empty() or record.is_visible and not known[0] \
				or record.is_visible == known[0] and record.confidence > known[1]
			if better:
				enemies[entity_id] = [record.is_visible, record.confidence, record.last_position]
	for entity_id: String in enemies:
		var entry: Array = enemies[entity_id]
		found.append({"mark": Mark.ENEMY_SEEN if entry[0] else Mark.ENEMY_REMEMBERED,
			"position": entry[2], "alpha": 1.0 if entry[0] else entry[1], "id": entity_id})
	return found


## Hasta dónde se dibuja lo que ve la cámara cuando mira al horizonte.
const VIEW_REACH_M: float = 3000.0


## Esquinas en el suelo de lo que ve la cámara (y = 0), en el mundo.
func view_corners() -> PackedVector3Array:
	var corners := PackedVector3Array()
	var camera := _lab.tactical_camera.camera
	var viewport_size := get_viewport_rect().size
	for pixel in [Vector2.ZERO, Vector2(viewport_size.x, 0), viewport_size, Vector2(0, viewport_size.y)]:
		var origin := camera.project_ray_origin(pixel)
		var direction := camera.project_ray_normal(pixel)
		# Un borde que mira al cielo no toca el suelo: se corta lejos, en esa misma dirección.
		var flat := Vector3(direction.x, 0.0, direction.z)
		var reach := origin.y * flat.length() / -direction.y if direction.y < -0.0001 else INF
		corners.append(Vector3(origin.x, 0.0, origin.z) + flat.normalized() * minf(reach, VIEW_REACH_M))
	return corners


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_center_at(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_center_at(event.position)
		accept_event()
	elif event is InputEventMouseButton:
		# Ni la rueda ni el clic derecho pasan al mundo desde el minimapa.
		accept_event()


func _center_at(pixel: Vector2) -> void:
	var clamped := pixel.clamp(Vector2.ZERO, size)
	_lab.tactical_camera.center_on(map_to_world(clamped))


func _process(delta: float) -> void:
	_time += delta
	if _view_layer == null:
		return
	if not is_visible_in_tree():
		return
	_view_layer.queue_redraw()
	_marks_left -= delta
	if _marks_left <= 0.0001:
		_marks_left = maxf(_marks_left + MARKS_REFRESH_SECONDS, 0.0)
		update_marks()


## JUG-189: los obstáculos van en una sola malla con el color en los vértices (una llamada de dibujo). Antes
## era un `draw_colored_polygon` por caja, y cada uno es una llamada en cada cuadro aunque la capa no se
## repinte: con 100 casas, 4700 llamadas de dibujo (más que todo el 3D). Mismo orden y mismos colores.
func _draw_terrain(layer: Control) -> void:
	layer.draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND, true)
	# La malla tiene que seguir viva mientras se dibuja (el lienzo solo guarda su RID).
	_obstacle_mesh = obstacle_mesh()
	if _obstacle_mesh != null:
		layer.draw_mesh(_obstacle_mesh, null)


## Malla 2D de los obstáculos (null si no hay): cada planta en abanico, en el orden en que se recogieron.
func obstacle_mesh() -> ArrayMesh:
	var arrays := obstacle_arrays()
	if (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		return null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Vértices, colores e índices de la malla de los obstáculos (también para las pruebas: sin ventana el
## servidor de dibujado no devuelve los datos de una malla).
func obstacle_arrays() -> Array:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for obstacle in _obstacles:
		var polygon: PackedVector2Array = obstacle["polygon"]
		var first := points.size()
		points.append_array(polygon)
		var tint: Color = obstacle["color"]
		for k in polygon.size():
			colors.append(tint)
		for k in range(1, polygon.size() - 1):
			indices.append_array([first, first + k, first + k + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _draw_view(layer: Control) -> void:
	if _lab == null:
		return
	var corners := view_corners()
	if corners.size() == 4:
		var outline := PackedVector2Array()
		for corner in corners:
			outline.append(world_to_map(corner).clamp(Vector2.ZERO, size))
		outline.append(outline[0])
		layer.draw_polyline(outline, VIEW_COLOR, 1.0)


## La capa de marcas dibuja una sola vez los dos MultiMesh; lo que cambia son sus instancias.
func _draw_marks(layer: Control) -> void:
	layer.draw_multimesh(_discs, null)
	layer.draw_multimesh(_rings, null)


## Pone las marcas de `marks()` en las instancias, en el mismo orden en que se dibujaban: por
## cada marca, el halo o el borde blanco debajo y el círculo encima. Los anillos de los enemigos
## recordados van todos encima de los círculos (antes se intercalaban con los enemigos vistos;
## solo cambia cuál tapa a cuál si dos marcas rojas se solapan).
func update_marks() -> void:
	if _discs == null:
		return
	var discs: Array = []
	var rings: Array = []
	if _lab != null:
		var pulse := 1.0 + PULSE_SCALE * (0.5 + 0.5 * sin(_time * TAU * PULSE_HZ))
		for mark in marks():
			var at := world_to_map(mark["position"])
			match mark["mark"]:
				Mark.ALLY:
					discs.append([at, DOT_RADIUS_PX, ALLY_COLOR])
				Mark.ALLY_SELECTED:
					discs.append([at, DOT_RADIUS_PX + 1.5, Color.WHITE])
					discs.append([at, DOT_RADIUS_PX, ALLY_COLOR])
				Mark.CASUALTY:
					discs.append([at, CASUALTY_RADIUS_PX * pulse, Color(CASUALTY_COLOR, 0.35)])
					discs.append([at, CASUALTY_RADIUS_PX, CASUALTY_COLOR])
				Mark.ENEMY_SEEN:
					discs.append([at, DOT_RADIUS_PX, ENEMY_COLOR])
				Mark.ENEMY_REMEMBERED:
					rings.append([at, 1.0, Color(ENEMY_COLOR, clampf(mark["alpha"], 0.15, 1.0))])
	_fill(_discs, discs)
	_fill(_rings, rings)
	_disc_entries = discs
	_ring_entries = rings


## Instancias dibujadas: [{"position": Vector2, "radius": float, "color": Color}] de los
## círculos (`rings` false) o de los anillos (true). Para las pruebas.
func drawn_instances(rings: bool = false) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry: Array in (_ring_entries if rings else _disc_entries):
		found.append({"position": entry[0], "radius": entry[1], "color": entry[2]})
	return found


static func _fill(multimesh: MultiMesh, entries: Array) -> void:
	if entries.size() > multimesh.instance_count:
		# Cambiar el número de instancias borra los datos; se vuelven a poner todos.
		multimesh.instance_count = maxi(entries.size(), multimesh.instance_count * 2)
	for i in entries.size():
		var entry: Array = entries[i]
		var radius: float = entry[1]
		multimesh.set_instance_transform_2d(i, Transform2D(Vector2(radius, 0), Vector2(0, radius), entry[0]))
		multimesh.set_instance_color(i, entry[2])
	multimesh.visible_instance_count = entries.size()


static func _new_multimesh(mesh: Mesh) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = 128
	multimesh.visible_instance_count = 0
	return multimesh


## Círculo relleno de radio 1 en abanico, como el que genera `draw_circle`.
static func _disc_mesh() -> ArrayMesh:
	var points := PackedVector2Array([Vector2.ZERO])
	var indices := PackedInt32Array()
	for i in DISC_SEGMENTS:
		var angle := TAU * i / DISC_SEGMENTS
		points.append(Vector2(cos(angle), sin(angle)))
		indices.append_array([0, 1 + i, 1 + (i + 1) % DISC_SEGMENTS])
	return _mesh_2d(points, indices)


## Anillo del enemigo recordado, en píxeles (las instancias no lo escalan).
static func _ring_mesh() -> ArrayMesh:
	var points := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in RING_SEGMENTS:
		var direction := Vector2.from_angle(TAU * i / RING_SEGMENTS)
		points.append(direction * (RING_RADIUS_PX - RING_WIDTH_PX * 0.5))
		points.append(direction * (RING_RADIUS_PX + RING_WIDTH_PX * 0.5))
		var next := (i + 1) % RING_SEGMENTS
		indices.append_array([2 * i, 2 * i + 1, 2 * next + 1, 2 * i, 2 * next + 1, 2 * next])
	return _mesh_2d(points, indices)


static func _mesh_2d(points: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _draw_border(layer: Control) -> void:
	layer.draw_rect(Rect2(Vector2.ZERO, size), BORDER, false, 1.0)


## Cajas de colisión estáticas de la capa del mundo bajo `root`, salvo el suelo: su planta
## (cuatro esquinas, con su giro) en píxeles, coloreada por altura.
func _collect_obstacles(root: Node) -> void:
	_obstacles.clear()
	for node in root.find_children("*", "CollisionShape3D", true, false):
		var shape_node := node as CollisionShape3D
		var body := shape_node.get_parent() as StaticBody3D
		var box := shape_node.shape as BoxShape3D
		if body == null or box == null or body.collision_layer & WORLD_LAYER_MASK == 0:
			continue
		var transform := shape_node.global_transform if shape_node.is_inside_tree() else body.transform * shape_node.transform
		var half := box.size * 0.5
		var top := (transform * Vector3(0, half.y, 0)).y
		if top < GROUND_TOP or box.size.x >= _map_rect.size.x * 0.9:
			continue
		var polygon := PackedVector2Array()
		for corner in [Vector3(-half.x, 0, -half.z), Vector3(half.x, 0, -half.z), Vector3(half.x, 0, half.z), Vector3(-half.x, 0, half.z)]:
			polygon.append(world_to_map(transform * corner))
		_obstacles.append({"polygon": polygon, "color": OBSTACLE_HIGH if top >= HIGH_OBSTACLE_HEIGHT else OBSTACLE_LOW})
