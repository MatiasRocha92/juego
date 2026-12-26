class_name MudSplats
extends Node3D

## JUG-273 (D534): barro que lanzan las explosiones en suelo embarrado y que queda donde cae: manchas (MAX_SPLATS) en el
## suelo, los caminos y las paredes, y pedazos (MAX_LUMPS) medio enterrados. Dos MultiMesh (dos dibujos); al llenarse
## se reemplaza lo más viejo. Solo dibujo.
## - Un cráter nuevo borra lo que había; una oruga aplasta los pedazos; una trinchera o una pared que se rompe se lleva
##   lo suyo; si el suelo cambia de altura, se vuelven a apoyar.
## - Se guarda con el campo (capture/restore).

const SPLAT_SHADER: Shader = preload("res://game/effects/mud_splat.gdshader")
const MAX_SPLATS: int = 1500
const MAX_LUMPS: int = 500
const WORLD_MASK: int = 1
const CRATER_REACH: float = 1.3
## Por debajo de esto (coseno con la vertical) es pared: el pedazo no queda, solo la mancha.
const FLOOR_COS: float = 0.6
## Barro mojado: más oscuro que el polvo del mismo suelo.
const SHADE: float = 0.88
const FIELDS: int = 13

class Pool:
	var mesh: MultiMesh
	var limit: int = 0
	var next: int = 0
	var at := PackedVector3Array()
	var normal := PackedVector3Array()
	## Ancho, largo, giro y semilla.
	var shape := PackedVector4Array()
	var color := PackedColorArray()
	var alive := PackedByteArray()
	var on_terrain := PackedByteArray()

	func reset(count: int) -> void:
		limit = count
		next = 0
		at.resize(count)
		normal.resize(count)
		shape.resize(count)
		color.resize(count)
		alive.resize(count)
		alive.fill(0)
		on_terrain.resize(count)
		mesh.visible_instance_count = 0

var map: MapData
var terrain: MapTerrain
var usec: int = 0
var _splats := Pool.new()
var _lumps := Pool.new()
var _rng := RandomNumberGenerator.new()
static var _lump_mesh: ArrayMesh


func setup(map_terrain: MapTerrain, map_data: MapData) -> void:
	terrain = map_terrain
	map = map_data
	_rng.seed = 2731
	if _splats.mesh == null:
		_build()
	if terrain != null and not terrain.heights_changed.is_connected(reseat):
		terrain.heights_changed.connect(reseat)
		terrain.cutouts_changed.connect(recheck)
	clear()


func clear() -> void:
	_splats.reset(MAX_SPLATS)
	_lumps.reset(MAX_LUMPS)


func splat_count() -> int:
	return _splats.alive.count(1)


func lump_count() -> int:
	return _lumps.alive.count(1)


## Manchas a menos de `radius` m de `point` (pruebas): [{at, normal}].
func near(point: Vector3, radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in _splats.limit:
		if _splats.alive[i] == 1 and _splats.at[i].distance_to(point) <= radius:
			out.append({"at": _splats.at[i], "normal": _splats.normal[i]})
	return out


## Color del barro mojado del suelo en `point`.
func color_at(point: Vector3) -> Color:
	var c := GroundDust.at(map, map.on_ground(point)) if map != null else Color(0.26, 0.21, 0.16)
	# El barro de los mapas es más gris que su polvo.
	var gray := c.get_luminance()
	return Color(Color(gray, gray, gray).lerp(c, 0.55) * SHADE, 1.0)


## Algo de barro de `size` m llegó a `point` con `velocity`: queda la mancha y, si `lump` y es suelo, el pedazo.
## Falso si no había dónde pegarse.
func land(point: Vector3, velocity: Vector3, size: float, color: Color, lump: bool = false) -> bool:
	var started := Time.get_ticks_usec()
	var hit := _surface(point, velocity)
	if hit.is_empty():
		usec += Time.get_ticks_usec() - started
		return false
	var at: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var ground: bool = hit["terrain"]
	# De refilón la mancha se estira hacia donde iba.
	var slide := velocity - normal * velocity.dot(normal)
	var stretch := clampf(slide.length() / maxf(absf(velocity.dot(normal)), 0.5), 0.0, 1.0)
	var width := clampf(size * _rng.randf_range(1.7, 3.0) + 0.12, 0.18, 1.1)
	var axes := axes_of(normal)
	var spin := atan2(slide.dot(axes.x), slide.dot(axes.z)) if slide.length_squared() > 0.01 else _rng.randf() * TAU
	_put(_splats, at, normal, Vector4(width, width * (1.0 + stretch * 0.5), spin, _rng.randf()), color, ground)
	if lump and normal.y > FLOOR_COS:
		_put(_lumps, at, normal, Vector4(size * _rng.randf_range(0.8, 1.15), size * _rng.randf_range(0.5, 0.85), _rng.randf() * TAU, _rng.randf()), color, ground)
	usec += Time.get_ticks_usec() - started
	return true


func erase_circle(center: Vector3, radius: float) -> void:
	for pool: Pool in [_splats, _lumps]:
		for i in pool.limit:
			if pool.alive[i] == 1 and pool.on_terrain[i] == 1 and Vector2(pool.at[i].x - center.x, pool.at[i].z - center.z).length() < radius:
				_erase(pool, i)


## Lo que pisó una oruga: aplasta los pedazos (las manchas quedan debajo de la huella).
func crush(center: Vector3, forward: Vector2, length: float, width: float) -> void:
	if _lumps.mesh.visible_instance_count == 0:
		return
	var side := Vector2(-forward.y, forward.x)
	for i in _lumps.mesh.visible_instance_count:
		if _lumps.alive[i] == 0:
			continue
		var rel := Vector2(_lumps.at[i].x - center.x, _lumps.at[i].z - center.z)
		if absf(rel.dot(forward)) < length * 0.5 and absf(rel.dot(side)) < width * 0.5 + 0.05:
			_erase(_lumps, i)


## Cambió la altura del suelo en `area` (vértices).
func reseat(area: Rect2i) -> void:
	for pool: Pool in [_splats, _lumps]:
		for i in pool.mesh.visible_instance_count:
			if pool.alive[i] == 0 or pool.on_terrain[i] == 0:
				continue
			var g := map.grid_of(pool.at[i])
			if area.grow(1).has_point(Vector2i(g)):
				pool.at[i].y = map.height_at(pool.at[i])
				pool.normal[i] = _ground_normal(pool.at[i])
				_seat(pool, i)


## Cambió lo construido en `box` (casa rota, trinchera): lo que quedó sin apoyo se va.
func recheck(box: AABB) -> void:
	var zone := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(1.0)
	for pool: Pool in [_splats, _lumps]:
		for i in pool.mesh.visible_instance_count:
			if pool.alive[i] == 0 or not zone.has_point(Vector2(pool.at[i].x, pool.at[i].z)):
				continue
			if pool.on_terrain[i] == 1:
				if terrain != null and MapTerrain.in_cutout(terrain.cutouts, pool.at[i], 0.1):
					_erase(pool, i)
			elif _ray(pool.at[i] + pool.normal[i] * 0.15, pool.at[i] - pool.normal[i] * 0.15).is_empty():
				_erase(pool, i)


func capture() -> Dictionary:
	return {} if splat_count() + lump_count() == 0 else {"splats": _pack(_splats), "lumps": _pack(_lumps)}


func restore(data: Dictionary) -> void:
	clear()
	_unpack(_splats, str(data.get("splats", "")))
	_unpack(_lumps, str(data.get("lumps", "")))


func _pack(pool: Pool) -> String:
	var out := PackedFloat32Array()
	for k in pool.limit:
		var i := (pool.next + k) % pool.limit
		if pool.alive[i] == 0:
			continue
		var s := pool.shape[i]
		out.append_array([pool.at[i].x, pool.at[i].y, pool.at[i].z, pool.normal[i].x, pool.normal[i].y, pool.normal[i].z,
			s.x, s.y, s.z, s.w, pool.color[i].r, pool.color[i].g, pool.color[i].b * (1.0 if pool.on_terrain[i] == 1 else -1.0)])
	return "" if out.is_empty() else Marshalls.raw_to_base64(out.to_byte_array())


func _unpack(pool: Pool, text: String) -> void:
	if text.is_empty():
		return
	var d := Marshalls.base64_to_raw(text).to_float32_array()
	for k in range(0, d.size() - FIELDS + 1, FIELDS):
		_put(pool, Vector3(d[k], d[k + 1], d[k + 2]), Vector3(d[k + 3], d[k + 4], d[k + 5]),
			Vector4(d[k + 6], d[k + 7], d[k + 8], d[k + 9]), Color(d[k + 10], d[k + 11], absf(d[k + 12])), d[k + 12] >= 0.0)


## Dónde se pega: lo que hay en el camino (casa, camino, terreno); nunca un vehículo. {} si nada.
func _surface(point: Vector3, velocity: Vector3) -> Dictionary:
	var dir := velocity.normalized() if velocity.length_squared() > 0.01 else Vector3.DOWN
	var hit := _ray(point - dir * 0.7, point + dir * 0.9)
	if hit.is_empty():
		hit = _ray(point + Vector3.UP * 0.7, point + Vector3.DOWN * 0.9)
	if not hit.is_empty():
		return hit
	if is_inside_tree() or map == null or not map.contains(point) or absf(point.y - map.height_at(point)) > 1.0:
		return {}
	# Sin mundo físico (pruebas de datos).
	var at := map.on_ground(point)
	return {"position": at, "normal": _ground_normal(at), "terrain": true}


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	if not is_inside_tree():
		return {}
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK))
	if hit.is_empty() or hit["collider"] is RigidBody3D or hit["collider"] is CharacterBody3D:
		return {}
	var node := hit["collider"] as Node
	return {"position": hit["position"], "normal": hit["normal"],
		"terrain": terrain != null and (node == terrain or terrain.is_ancestor_of(node))}


func _ground_normal(p: Vector3) -> Vector3:
	var e := 0.5
	return Vector3(map.height_at(p - Vector3(e, 0, 0)) - map.height_at(p + Vector3(e, 0, 0)), 2.0 * e,
		map.height_at(p - Vector3(0, 0, e)) - map.height_at(p + Vector3(0, 0, e))).normalized()


## Base con Y en `normal`.
static func axes_of(normal: Vector3) -> Basis:
	var x := normal.cross(Vector3.FORWARD if absf(normal.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, normal, x.cross(normal))


func _put(pool: Pool, at: Vector3, normal: Vector3, shape: Vector4, color: Color, ground: bool) -> void:
	var i := pool.next
	pool.next = (pool.next + 1) % pool.limit
	pool.at[i] = at
	pool.normal[i] = normal
	pool.shape[i] = shape
	pool.color[i] = color
	pool.alive[i] = 1
	pool.on_terrain[i] = 1 if ground else 0
	pool.mesh.visible_instance_count = maxi(pool.mesh.visible_instance_count, i + 1)
	_seat(pool, i)
	pool.mesh.set_instance_color(i, color.srgb_to_linear())
	pool.mesh.set_instance_custom_data(i, Color(shape.w, 0, 0))


func _seat(pool: Pool, i: int) -> void:
	var s := pool.shape[i]
	var turned := axes_of(pool.normal[i]) * Basis(Vector3.UP, s.z)
	var scaled := turned * (Basis.from_scale(Vector3(s.x, s.y, s.x)) if pool == _lumps else Basis.from_scale(Vector3(s.x, 1.0, s.y)))
	# El pedazo, medio enterrado.
	pool.mesh.set_instance_transform(i, Transform3D(scaled, pool.at[i] + pool.normal[i] * (s.y * 0.15 if pool == _lumps else 0.01)))


func _erase(pool: Pool, i: int) -> void:
	pool.alive[i] = 0
	pool.mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), pool.at[i]))


func _build() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var material := ShaderMaterial.new()
	material.shader = SPLAT_SHADER
	material.render_priority = -2
	quad.material = material
	_splats.mesh = _multimesh("Splats", quad, MAX_SPLATS)
	_lumps.mesh = _multimesh("Lumps", lump_mesh(), MAX_LUMPS)


func _multimesh(node_name: String, mesh: Mesh, limit: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = limit
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var half := map.half_size() + 10.0
	node.custom_aabb = AABB(Vector3(-half, -200, -half), Vector3(half * 2.0, 600, half * 2.0))
	add_child(node)
	return mm


## Pedazo de barro: una bola abollada (diámetro 1), con brillo de mojado. También lo usan los que vuelan (EjectaClods).
static func lump_mesh() -> ArrayMesh:
	if _lump_mesh != null:
		return _lump_mesh
	var noise := FastNoiseLite.new()
	noise.seed = 41
	noise.frequency = 1.3
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 10
	ball.rings = 5
	var arrays := ball.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		var p := points[index]
		tool.add_vertex(p * (1.0 + noise.get_noise_3dv(p * 2.0) * 0.9))
	tool.index()
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.24
	material.metallic_specular = 0.5
	tool.set_material(material)
	_lump_mesh = tool.commit()
	return _lump_mesh
