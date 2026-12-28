class_name VehicleWireframe
extends Control

## JUG-301 (D586): el vehículo elegido en alambre, con su modelo real, visto de tres cuartos. El casco y la torreta, en
## ámbar; cada pieza que se puede dañar (motor, combustible, munición, ruedas, orugas, faros, placas), del color de su
## estado: verde, amarillo, rojo y gris si se destruyó. La torreta y las ruedas siguen al vehículo. Solo lee.
## Tiene su propio mundo 3D chico y se redibuja REDRAW_HZ veces por segundo, solo mientras está a la vista. Las aristas
## se calculan una vez por modelo, en otro hilo (`warm_up` al empezar la partida).

const REDRAW_HZ: float = 12.0
const SHADER: Shader = preload("res://game/ui/bmis/wireframe.gdshader")
const VIEW_DIRECTION: Vector3 = Vector3(0.80, 0.46, -0.56)
const VIEW_DISTANCE: float = 15.0
const MARGIN: float = 1.06
const HULL_COLOR: Color = Color(0.90, 0.56, 0.18, 0.36)
const FIRE_COLOR: Color = Color("#FF8A2A")
## Relleno de una pieza sana y de una dañada (que tiene que saltar a la vista).
const FILL_ALPHA: float = 0.10
const HURT_FILL_ALPHA: float = 0.5
const TURRET_ROOM: float = 0.55
const TRACK_HALF_WIDTH: float = 0.19

## Malla (id) y caja → aristas ya hechas: {"lines": [ArrayMesh por grupo]} o {"task": id, "result": […]}.
var _cache: Dictionary = {}

var vehicle: TrackedVehicle
var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _root := Node3D.new()
var _material := ShaderMaterial.new()
var _fill := BoxMesh.new()
## Lo que se dibuja: {"node", "source" (nodo del vehículo), "frame", "kind", "id"}.
var _items: Array[Dictionary] = []
var _waiting: Array[Dictionary] = []
var _left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = " "
	_material.shader = SHADER
	_material.set_shader_parameter("near_depth", VIEW_DISTANCE - 3.5)
	_material.set_shader_parameter("far_depth", VIEW_DISTANCE + 5.0)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.handle_input_locally = false
	_viewport.gui_disable_input = true
	_viewport.positional_shadow_atlas_size = 0
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_viewport.add_child(_root)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.5
	_camera.far = VIEW_DISTANCE * 2.0
	_viewport.add_child(_camera)
	resized.connect(_fit)


## Deja listas las aristas de `v` antes de que haga falta mostrarlo.
func warm_up(v: TrackedVehicle) -> void:
	for source in _sources(v):
		_request(v, source)


func set_vehicle(v: TrackedVehicle) -> void:
	if v == vehicle:
		return
	vehicle = v
	for child in _root.get_children():
		_root.remove_child(child)
		child.queue_free()
	_items.clear()
	_waiting.clear()
	if _ready_model():
		_build()
		_fit()
		refresh()
	queue_redraw()


func is_built() -> bool:
	return not _items.is_empty() and _waiting.is_empty()


func _ready_model() -> bool:
	return vehicle != null and is_instance_valid(vehicle) and vehicle.model_root() != null and vehicle.damage_model != null


## Mallas del modelo que se dibujan: las visibles, sin el interior.
static func _sources(v: TrackedVehicle) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var pending: Array[Node] = []
	if v.model_root() != null:
		pending.append(v.model_root())
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node == v.interior_node() or (node is Node3D and not (node as Node3D).visible):
			continue
		var instance := node as MeshInstance3D
		if instance != null and instance.mesh is ArrayMesh:
			out.append(instance)
		pending.append_array(node.get_children())
	return out


static func _parts_of(v: TrackedVehicle, source: MeshInstance3D) -> Array[VehicleDamageLayout.ExternalPart]:
	var out: Array[VehicleDamageLayout.ExternalPart] = []
	if v.damage_model != null and v.damage_model.layout != null:
		for part in v.damage_model.layout.external_parts:
			if TrackedVehicle._model_node(v.model_root(), part.node) == source:
				out.append(part)
	return out


static func _key(v: TrackedVehicle, source: MeshInstance3D) -> String:
	var path := str(v.model_root().get_path_to(source))
	# Los nodos sin nombre propio (misiles cargados) cambian de ruta en cada vehículo.
	return "%s:%s" % [v.definition.vehicle_id, path if not path.contains("@") else str(source.mesh.get_instance_id())]


func _request(v: TrackedVehicle, source: MeshInstance3D) -> Dictionary:
	var key := _key(v, source)
	if _cache.has(key):
		return _cache[key]
	var boxes: Array[AABB] = []
	var to_local := VehicleRig._relative_transform(v.model_root(), source).affine_inverse()
	for part in _parts_of(v, source):
		boxes.append(to_local * part.box)
	var surfaces := WireframeMesh.surfaces_of(source.mesh)
	var result: Array = []
	var task := WorkerThreadPool.add_task(func() -> void: result.assign(WireframeMesh.edges_of(surfaces, boxes)), false, "alambre del HUD")
	var entry := {"result": result, "task": task}
	_cache[key] = entry
	return entry


## Las líneas, o vacío si todavía se están calculando.
func _take(entry: Dictionary) -> Array:
	if not entry.has("lines"):
		if not WorkerThreadPool.is_task_completed(entry["task"]):
			return []
		WorkerThreadPool.wait_for_task_completion(entry["task"])
		var made: Array[ArrayMesh] = []
		for points: PackedVector3Array in entry["result"]:
			made.append(WireframeMesh.lines(points))
		entry["lines"] = made
		entry.erase("result")
	return entry["lines"]


func _build() -> void:
	var wheel_of := {}
	for i in vehicle.wheel_nodes().size():
		wheel_of[vehicle.wheel_nodes()[i]] = vehicle.rig.wheels[i]
	for source in _sources(vehicle):
		_waiting.append({"entry": _request(vehicle, source), "source": source, "wheel": _wheel_index(source, wheel_of)})
	var layout := vehicle.damage_model.layout
	for c in layout.components:
		var on_turret := c.frame == VehicleDamageLayout.Frame.TURRET
		if c.shape == VehicleDamageLayout.Shape.RING:
			_add(WireframeMesh.ring_lines(c.center, (c.inner_radius + c.outer_radius) * 0.5, c.height), "component", c.id, null, false)
			continue
		_add(WireframeMesh.box_lines(c.box), "component", c.id, null, on_turret)
		var fill := _add(_fill, "fill", c.id, null, on_turret)
		fill["offset"] = Transform3D(Basis.from_scale(c.box.size), c.box.get_center())
	for track in vehicle.belts.size():
		var belt := vehicle.belts[track]
		var points := PackedVector3Array()
		var count := belt.link_positions.size()
		for i in count:
			var at := belt.link_positions[i]
			var next := belt.link_positions[(i + 1) % count]
			for x: float in [-TRACK_HALF_WIDTH, TRACK_HALF_WIDTH]:
				points.append(at + Vector3.RIGHT * x)
				points.append(next + Vector3.RIGHT * x)
			if i % 2 == 0:
				points.append(at + Vector3.LEFT * TRACK_HALF_WIDTH)
				points.append(at + Vector3.RIGHT * TRACK_HALF_WIDTH)
		_add(WireframeMesh.lines(points), "track", str(0 if belt.side < 0 else 1), null, false)
	_collect()


## A qué rueda de apoyo pertenece `source` (o una malla que cuelga de ella), o -1; las demás del tren, por su lado.
func _wheel_index(source: Node, wheel_of: Dictionary) -> String:
	var node := source
	while node != null and node != vehicle:
		if wheel_of.has(node):
			var spec: VehicleRig.WheelSpec = wheel_of[node]
			var road := vehicle.road_wheels.find(spec)
			return "wheel:%d" % road if road >= 0 else "track:%d" % (0 if spec.side < 0 else 1)
		node = node.get_parent()
	return ""


func _add(mesh: Mesh, kind: String, id: String, source: Node3D, on_turret: bool) -> Dictionary:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(node)
	var item := {"node": node, "kind": kind, "id": id, "source": source, "turret": on_turret, "offset": Transform3D.IDENTITY}
	_items.append(item)
	return item


## Pasa a la vista las mallas cuyas aristas ya terminaron de calcularse.
func _collect() -> void:
	for i in range(_waiting.size() - 1, -1, -1):
		var made := _take(_waiting[i]["entry"])
		if made.is_empty():
			continue
		var source: MeshInstance3D = _waiting[i]["source"]
		var wheel: String = _waiting[i]["wheel"]
		_waiting.remove_at(i)
		var parts := _parts_of(vehicle, source)
		for g in made.size():
			if (made[g] as ArrayMesh).get_surface_count() == 0:
				continue
			if g < parts.size():
				_add(made[g], "part", parts[g].id, source, false)
			elif not wheel.is_empty():
				_add(made[g], wheel.get_slice(":", 0), wheel.get_slice(":", 1), source, false)
			else:
				var turret := vehicle.turret_node != null and (source == vehicle.turret_node or vehicle.turret_node.is_ancestor_of(source))
				_add(made[g], "turret" if turret else "hull", "", source, false)


## Encuadra el casco entero con lo que sobresale de la torreta.
func _fit() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	# En píxeles de la ventana, no del HUD escalado: si no, las líneas salen borrosas.
	var scale_px := get_viewport().get_final_transform().get_scale().x if is_inside_tree() else 1.0
	_viewport.size = Vector2i((size * scale_px).max(Vector2(2, 2)))
	if not _ready_model():
		return
	var box := AABB(Vector3(-1, 0, -3), Vector3(2, 2, 6))
	var first := true
	for source in _sources(vehicle):
		# La torreta no cuenta (su antena achicaría todo): se le deja lugar arriba.
		if vehicle.turret_node != null and (source == vehicle.turret_node or vehicle.turret_node.is_ancestor_of(source)):
			continue
		var local := vehicle.global_transform.affine_inverse() * source.global_transform * source.mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	box.size.y += TURRET_ROOM
	var toward := VIEW_DIRECTION.normalized()
	_camera.look_at_from_position(box.get_center() + toward * VIEW_DISTANCE, box.get_center())
	var half := Vector2.ZERO
	for i in 8:
		var offset := box.get_endpoint(i) - box.get_center()
		half = half.max(Vector2(absf(offset.dot(_camera.basis.x)), absf(offset.dot(_camera.basis.y))))
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.size = maxf(half.y, half.x * size.y / size.x) * 2.0 * MARGIN


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _ready_model():
		return
	_left -= delta
	if _left <= 0.0:
		refresh()


func refresh() -> void:
	_left = 1.0 / REDRAW_HZ
	if not _ready_model():
		return
	if not _waiting.is_empty():
		_collect()
	var to_vehicle := vehicle.global_transform.affine_inverse()
	var pivot := vehicle.damage_model.layout.turret_pivot
	var turret := Transform3D(Basis(Vector3.UP, vehicle.state.turret_yaw), Vector3.ZERO)
	turret.origin = pivot - turret.basis * pivot
	for item in _items:
		var node: MeshInstance3D = item["node"]
		var source: Node3D = item["source"]
		if source != null:
			if not is_instance_valid(source):
				node.visible = false
				continue
			node.visible = source.visible
			node.transform = to_vehicle * source.global_transform
		else:
			node.transform = (turret if item["turret"] else Transform3D.IDENTITY) * (item["offset"] as Transform3D)
		node.set_instance_shader_parameter(&"tint", color_of(item["kind"], item["id"]))
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


## Color de una pieza según su daño (el que usa todo el HUD).
func color_of(kind: String, id: String) -> Color:
	var model := vehicle.damage_model
	if model.is_destroyed():
		return Color(BmisTheme.GREY, 0.10 if kind == "fill" else 0.6)
	match kind:
		"component", "fill":
			var color := BmisTheme.level_color(model.health_fraction(id))
			if model.burning_part(id):
				color = FIRE_COLOR.lerp(Color.WHITE, 0.25 + 0.25 * sin(Time.get_ticks_msec() * 0.012))
			var hurt := model.health_fraction(id) < BmisTheme.GOOD_FROM or model.burning_part(id)
			if kind == "fill":
				return Color(color, HURT_FILL_ALPHA if hurt else FILL_ALPHA)
			return Color(color, 1.0 if hurt else 0.55)
		"track":
			var track := int(id)
			return Color(BmisTheme.level_color(0.0 if vehicle.is_track_broken(track) else model.track_integrity_fraction(track)), 0.4)
		"wheel":
			return Color(BmisTheme.level_color(_wheel_health(int(id))), 0.45)
		"part":
			var state := model.part_state(id)
			if model.plate_state.get(id, 0) == 1:
				return Color(BmisTheme.YELLOW, 0.8)
			return Color(BmisTheme.GREY, 0.35) if state == VehicleDamageModel.PartState.DESTROYED or model.plate_state.get(id, 0) == 2 else HULL_COLOR
		"turret":
			if model.turret_jammed():
				return Color(BmisTheme.RED, 0.7)
	return HULL_COLOR


func _wheel_health(i: int) -> float:
	if vehicle.tires != null:
		match vehicle.tires.stage(i):
			VehicleTires.Stage.OK:
				return 0.65 if vehicle.tires.is_damaged(i) else 1.0
			VehicleTires.Stage.FLAT:
				return 0.6
			VehicleTires.Stage.BURST, VehicleTires.Stage.RIM:
				return 0.2
		return 0.0
	return 0.0 if vehicle.damage_model.part_state("wheel_%d" % i) == VehicleDamageModel.PartState.DESTROYED else 1.0


func _draw() -> void:
	if _ready_model():
		draw_texture_rect(_viewport.get_texture(), Rect2(Vector2.ZERO, size), false)


## Qué pieza hay bajo el ratón y cómo está.
func _get_tooltip(at: Vector2) -> String:
	if not _ready_model():
		return ""
	var model := vehicle.damage_model
	var best := ""
	var best_area := INF
	for item in _items:
		if item["kind"] != "component" and item["kind"] != "wheel" and item["kind"] != "track":
			continue
		var node: MeshInstance3D = item["node"]
		var box := node.transform * node.mesh.get_aabb()
		var rect := Rect2(_camera.unproject_position(box.position), Vector2.ZERO)
		for i in 8:
			rect = rect.expand(_camera.unproject_position(box.get_endpoint(i)))
		if rect.has_point(at) and rect.get_area() < best_area:
			best_area = rect.get_area()
			best = _describe(model, item["kind"], item["id"])
	return best


func _describe(model: VehicleDamageModel, kind: String, id: String) -> String:
	match kind:
		"component":
			return "%s: %s (%.0f %%)%s" % [model.part_name(id), VehicleDamageModel.STATE_TEXT[model.part_state(id)],
				model.health_fraction(id) * 100.0, " · ARDE" if model.burning_part(id) else ""]
		"track":
			var side := "izquierda" if id == "0" else "derecha"
			return "oruga %s: %s" % [side, "cortada" if vehicle.is_track_broken(int(id)) else "%.0f %%" % (model.track_integrity_fraction(int(id)) * 100.0)]
	var i := int(id)
	var where := "izq." if vehicle.road_track[i] == 0 else "der."
	if vehicle.tires != null:
		return "rueda %s %d: %s" % [where, vehicle.road_wheels[i].axle, vehicle.tires.describe(i)]
	return "rueda %s: %s" % [where, "rota" if _wheel_health(i) <= 0.0 else "sana"]


func _exit_tree() -> void:
	vehicle = null
	for entry: Dictionary in _cache.values():
		if not entry.has("lines"):
			WorkerThreadPool.wait_for_task_completion(entry["task"])
	_cache.clear()
