class_name TacticalMap
extends Minimap

## JUG-297: el mapa del monitor BMIS. Es el minimapa de siempre (mismas marcas y las mismas reglas: de los
## enemigos, solo lo que saben mis soldados), a pantalla entera del monitor y con relieve, curvas de nivel,
## caminos, árboles, cuadrícula, mis vehículos y aumento. Con aumento, sigue a la cámara.

const TOPO_MAX_PX: int = 256
const CONTOUR_M: float = 2.0
const LOW_GROUND: Color = Color(0.085, 0.115, 0.085)
const HIGH_GROUND: Color = Color(0.25, 0.30, 0.21)
const CONTOUR: Color = Color(0.40, 0.47, 0.33)
const TREE: Color = Color(0.13, 0.27, 0.12)
const OUTSIDE: Color = Color(0.035, 0.045, 0.04)
const GRID: Color = Color(0.65, 0.78, 0.6, 0.13)
const ASPHALT: Color = Color(0.56, 0.57, 0.53)
const DIRT: Color = Color(0.52, 0.44, 0.30)
const TRENCH: Color = Color(0.72, 0.60, 0.36)
const GRID_STEPS: Array[float] = [10.0, 20.0, 50.0, 100.0, 200.0]
## Un cuadro de la cuadrícula no baja de esta fracción del alto de la pantalla.
const GRID_MIN_FRACTION: float = 0.16

var zoom: float = 1.0
var vehicle_force: VehicleForce
var topo_msec: float = 0.0
## Borde de arriba de la consola, en px de pantalla (0: la pantalla entera).
var dock_top: float = 0.0
var _view: Rect2 = Rect2()
var _collecting: bool = false
var _topo: ImageTexture
var _roads: Array[Dictionary] = []
var _vehicle_layer: Layer


func setup(lab: Lab) -> void:
	super.setup(lab)
	name = "TacticalMap"
	custom_minimum_size = Vector2.ZERO
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_border_layer.visible = false
	var play := lab as MapLab
	if play != null and play.map != null:
		_topo = ImageTexture.create_from_image(_topo_image(play.map))
		_read_roads(play.map)
	if _vehicle_layer == null:
		_vehicle_layer = _add_layer("Vehicles", _draw_vehicles)


func view_bottom() -> float:
	return dock_top if dock_top > 0.0 else super.view_bottom()


func _collect_obstacles(root: Node) -> void:
	# Las plantas quedan en metros del mundo: el aumento solo cambia la transformación con que se dibujan.
	_collecting = true
	super._collect_obstacles(root)
	_collecting = false


func world_to_map(point: Vector3) -> Vector2:
	if _collecting:
		return Vector2(point.x, point.z)
	return (Vector2(point.x, point.z) - _view.position) / _view.size * size if _view.has_area() else Vector2.ZERO


func map_to_world(pixel: Vector2) -> Vector3:
	var flat := _view.position + pixel / size * _view.size
	return Vector3(flat.x, 0.0, flat.y)


## La parte del mundo (x, z) que muestra ahora.
func view_rect() -> Rect2:
	return _view


func set_zoom(value: float) -> void:
	zoom = maxf(value, 1.0)
	refresh_view()


## Recalcula lo que se ve: entero con aumento 1 (con franjas si la pantalla es más ancha que el mapa); si no,
## alrededor de la cámara sin salirse.
func refresh_view() -> void:
	if size.x < 1.0 or size.y < 1.0 or _lab == null:
		return
	var aspect := size.x / size.y
	var whole := _map_rect
	var wanted := Vector2(maxf(whole.size.x, whole.size.y * aspect), maxf(whole.size.y, whole.size.x / aspect))
	var full := Rect2(whole.get_center() - wanted * 0.5, wanted)
	var next := full
	if zoom > 1.0:
		var pivot := _lab.tactical_camera.position
		var part := full.size / zoom
		var corner := (Vector2(pivot.x, pivot.z) - part * 0.5).clamp(full.position, full.end - part)
		next = Rect2(corner, part)
	if not next.is_equal_approx(_view):
		_view = next
		if _terrain_layer != null:
			_terrain_layer.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	refresh_view()
	super._process(delta)
	if _vehicle_layer != null:
		_vehicle_layer.queue_redraw()


func grid_step() -> float:
	for step in GRID_STEPS:
		if step >= _view.size.y * GRID_MIN_FRACTION:
			return step
	return GRID_STEPS[-1]


func _draw_terrain(layer: Control) -> void:
	layer.draw_rect(Rect2(Vector2.ZERO, size), OUTSIDE, true)
	if not _view.has_area():
		return
	var pixels := size / _view.size
	var area := Rect2(world_to_map(Vector3(_map_rect.position.x, 0, _map_rect.position.y)), _map_rect.size * pixels)
	if _topo != null:
		layer.draw_texture_rect(_topo, area, false)
	else:
		layer.draw_rect(area, LOW_GROUND.lerp(HIGH_GROUND, 0.35), true)
	for road: Dictionary in _roads:
		var line := PackedVector2Array()
		for point: Vector3 in road["line"]:
			line.append(world_to_map(point))
		if line.size() >= 2:
			layer.draw_polyline(line, road["color"], maxf(float(road["width"]) * pixels.x, 1.5), true)
	_obstacle_mesh = obstacle_mesh()
	if _obstacle_mesh != null:
		layer.draw_set_transform_matrix(Transform2D(Vector2(pixels.x, 0), Vector2(0, pixels.y), -_view.position * pixels))
		layer.draw_mesh(_obstacle_mesh, null)
		layer.draw_set_transform_matrix(Transform2D.IDENTITY)
	var step := grid_step()
	var x := ceilf(_view.position.x / step) * step
	while x < _view.end.x:
		var at := (x - _view.position.x) * pixels.x
		layer.draw_line(Vector2(at, 0), Vector2(at, size.y), GRID, 1.0)
		x += step
	var z := ceilf(_view.position.y / step) * step
	while z < _view.end.y:
		var at := (z - _view.position.y) * pixels.y
		layer.draw_line(Vector2(0, at), Vector2(size.x, at), GRID, 1.0)
		z += step


## Mis vehículos, con su frente y su cañón (de los del enemigo no hay memoria: no se muestran).
func _draw_vehicles(layer: Control) -> void:
	if vehicle_force == null:
		return
	var pixels := size.x / maxf(_view.size.x, 1.0)
	for v in vehicle_force.vehicles:
		if not is_instance_valid(v) or vehicle_force.faction_by_vehicle.get(v, "") != _lab.controlled_faction_id:
			continue
		var at := world_to_map(v.global_position)
		var forward3 := -v.global_basis.z
		var forward := Vector2(forward3.x, forward3.z).normalized()
		var side := forward.orthogonal()
		var length := maxf(v.definition.hull_length * 0.5 * pixels, 7.0)
		var width := length * 0.55
		var dead := v.damage_model != null and v.damage_model.is_destroyed()
		var hull := PackedVector2Array([at + forward * length, at + forward * length * 0.5 + side * width, at - forward * length + side * width,
			at - forward * length - side * width, at + forward * length * 0.5 - side * width])
		layer.draw_colored_polygon(hull, CASUALTY_COLOR if dead else ALLY_COLOR)
		hull.append(hull[0])
		layer.draw_polyline(hull, Color.WHITE if vehicle_force.selected.has(v) else Color(0, 0, 0, 0.7), 1.5, true)
		if not dead:
			layer.draw_line(at, at + forward.rotated(-v.state.turret_yaw) * length * 1.7, Color.WHITE, 1.5, true)


func _read_roads(map: MapData) -> void:
	_roads.clear()
	for road in map.roads:
		if road.points.size() < 2:
			continue
		_roads.append({"line": TrenchBand.polyline(road.points), "width": road.width,
			"color": TRENCH if road.is_trench() else (ASPHALT if road.kind == MapData.Road.KIND_ASPHALT else DIRT)})


## Relieve en una imagen chica: más claro cuanto más alto, sombreado desde el noroeste, curvas de nivel cada
## CONTOUR_M y los árboles. Se hace una vez, al cargar.
func _topo_image(map: MapData) -> Image:
	var started := Time.get_ticks_usec()
	var side := map.side()
	var pixels := mini(side, TOPO_MAX_PX)
	var step := float(side - 1) / maxf(pixels - 1, 1)
	var lowest := INF
	var highest := -INF
	for height in map.heights:
		lowest = minf(lowest, height)
		highest = maxf(highest, height)
	var span := maxf(highest - lowest, 6.0)
	var image := Image.create_empty(pixels, pixels, false, Image.FORMAT_RGB8)
	for py in pixels:
		var row := mini(roundi(py * step), side - 1) * side
		var row_up := maxi(roundi((py - 1) * step), 0) * side
		for px in pixels:
			var ix := mini(roundi(px * step), side - 1)
			var here := map.heights[row + ix]
			var west := map.heights[row + maxi(roundi((px - 1) * step), 0)]
			var north := map.heights[row_up + ix]
			var slope := ((here - west) + (here - north)) / step
			var color := LOW_GROUND.lerp(HIGH_GROUND, (here - lowest) / span)
			color = color.lightened(clampf(slope * 0.5, 0.0, 0.3)) if slope > 0.0 else color.darkened(clampf(-slope * 0.7, 0.0, 0.5))
			var band := floori(here / CONTOUR_M)
			if band != floori(west / CONTOUR_M) or band != floori(north / CONTOUR_M):
				color = color.lerp(CONTOUR, 0.55)
			image.set_pixel(px, py, color)
	var per_meter := pixels / float(map.size_m)
	for item in map.objects:
		var definition := MapObjectCatalog.get_definition(item.definition_id)
		if definition != null and definition.kind == "tree":
			var center := (Vector2(item.x, item.z) + Vector2.ONE * map.half_size()) * per_meter
			var reach := maxi(roundi(MapObjectCatalog.TREE_CROWN_RADIUS * 1.6 * per_meter), 1)
			image.fill_rect(Rect2i(Vector2i(center) - Vector2i.ONE * (reach / 2), Vector2i.ONE * reach), TREE)
	topo_msec = (Time.get_ticks_usec() - started) / 1000.0
	return image
