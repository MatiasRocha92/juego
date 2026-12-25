class_name Footprints
extends Node3D

## JUG-271 (D531): pisadas de bota en suelo blando (barro, arado, tierra). La máscara de GroundMarks (12,5 cm por píxel)
## no alcanza para una bota: cada pisada es un rectángulo propio, todas en un solo MultiMesh (un dibujo), hasta MAX_PRINTS;
## al llenarse se reemplaza la más vieja.
## - Cerca de la cámara (FEET_M) y a la vista, cada pisada va donde el pie de la animación se apoya (PLANTED_*);
##   lejos o fuera de la vista, cada tanto según lo que camina el soldado, un pie y el otro.
## - No marcan los tendidos, los muertos ni los que van en un vehículo; tampoco sobre caminos, casas o trincheras.
## - Se borran bajo una oruga y en un cráter; si el suelo cambia de altura, se vuelven a apoyar.
## Solo dibujo: no da rastros a la IA. Se guarda con el campo (capture/restore).

const MAX_PRINTS: int = 6000
## Ancho y largo del rectángulo (m): los mismos que SIZE_M de footprint.gdshader (la bota ocupa el medio).
const SIZE := Vector2(0.22, 0.42)
const CELL_M: float = 4.0
## Cuánto se marca una bota por categoría de suelo (TextureLibrary); lo que no está, nada.
const SOFT_BY_CATEGORY: Dictionary = {"mud": 1.0, "ploughed_field": 0.8, "dirt": 0.5}
const SOFT_BY_TEXTURE: Dictionary = {"proc_dirt_road": 0.2}
const MIN_SOFT: float = 0.15
const FEET_M: float = 45.0
## Pie apoyado: la suela a menos de CONTACT_M del suelo y, medido cada WATCH_S, más lento que PLANTED_PACE (m/s) o que
## esa parte de la rapidez del cuerpo. No vuelve a marcar hasta levantarse.
const CONTACT_M: float = 0.06
const WATCH_S: float = 0.06
const PLANTED_PACE: float = 0.5
const PLANTED_SHARE: float = 0.7
## Y a más de esto de su última marca (m).
const REARM_M: float = 0.12
## Sin ver los pies: largo del paso (m) = STRIDE_BASE + STRIDE_PER_SPEED × rapidez, y separación de cada pie al centro.
const STRIDE_BASE: float = 0.4
const STRIDE_PER_SPEED: float = 0.22
const STRIDE_MAX: float = 1.3
const FOOT_SIDE_M: float = 0.09
## Mirando los pies, si anduvo esto (m) sin ninguna pisada, va por paso.
const MISSED_M: float = 2.2
## Una pisada nueva borra las viejas a menos de esto (m): encimadas se verían negras.
const OVERLAP_M: float = 0.17
const GROUND_TOLERANCE_M: float = 0.3
const CRATER_REACH: float = 1.7

var registry: EntityRegistry
var map: MapData
var terrain: MapTerrain
var sun: DirectionalLight3D
## Pisadas puestas en total y por la animación del pie (pruebas).
var placed: int = 0
var placed_by_feet: int = 0
var usec: int = 0

var _mesh: MultiMesh
var _material: ShaderMaterial
var _soft_by_layer := PackedFloat32Array()
var _next: int = 0
## Por lugar: xz, rumbo, fuerza (0: libre) y pie (−1 izquierdo, 1 derecho).
var _at := PackedVector2Array()
var _yaw := PackedFloat32Array()
var _strength := PackedFloat32Array()
var _foot := PackedFloat32Array()
var _height := PackedFloat32Array()
var _cells: Dictionary = {}
var _walkers: Dictionary = {}


class Walker:
	var cell := Vector2i.MAX
	var soft: float = 0.0
	var last := Vector3.INF
	var walked: float = 0.0
	var side: int = 0
	## Rapidez del cuerpo (m/s, suavizada).
	var speed: float = 0.0
	## Por pie: dónde estaba al empezar la medida, cuánto lleva, si está apoyado y dónde marcó por última vez.
	var watched_at: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var watched_for := PackedFloat32Array([0.0, 0.0])
	var down := PackedInt32Array([0, 0])
	var marked_at: Array[Vector3] = [Vector3.INF, Vector3.INF]


func setup(map_terrain: MapTerrain, map_data: MapData) -> void:
	terrain = map_terrain
	map = map_data
	_soft_by_layer.resize(MapData.MAX_GROUND_LAYERS)
	for k in MapData.MAX_GROUND_LAYERS:
		_soft_by_layer[k] = soft_of(TextureLibrary.get_entry(map.ground_layers[k])) if k < map.ground_layers.size() else 0.0
	if _mesh == null:
		_build_mesh()
	if terrain != null and not terrain.heights_changed.is_connected(reseat):
		terrain.heights_changed.connect(reseat)
	clear()


static func soft_of(entry: TextureLibrary.Entry) -> float:
	if entry == null:
		return 0.0
	if SOFT_BY_TEXTURE.has(entry.texture_id):
		return float(SOFT_BY_TEXTURE[entry.texture_id])
	return float(SOFT_BY_CATEGORY.get(entry.category, 0.0))


func clear() -> void:
	_next = 0
	placed = 0
	placed_by_feet = 0
	_cells.clear()
	_walkers.clear()
	_at.resize(MAX_PRINTS)
	_yaw.resize(MAX_PRINTS)
	_strength.resize(MAX_PRINTS)
	_strength.fill(0.0)
	_foot.resize(MAX_PRINTS)
	_height.resize(MAX_PRINTS)
	if _mesh != null:
		_mesh.visible_instance_count = 0


## Cuánto se marca una bota en `point` (0 a 1) según las capas del vértice más cercano.
func soft_at(point: Vector3) -> float:
	if map == null or map.ground_weights.is_empty() or map.ground_layers.is_empty() or not map.contains(point):
		return 0.0
	var grid := map.grid_of(point)
	var w := map.index_of(clampi(roundi(grid.x), 0, map.side() - 1), clampi(roundi(grid.y), 0, map.side() - 1)) * 4
	var total := 0.0
	var soft := 0.0
	for k in MapData.MAX_GROUND_LAYERS:
		var weight := float(map.ground_weights[w + k])
		total += weight
		soft += weight * _soft_by_layer[k]
	return soft / total if total > 0.0 else 0.0


func count() -> int:
	var total := 0
	for value in _strength:
		if value > 0.0:
			total += 1
	return total


## Pisadas a menos de `radius` m de `point` (pruebas): [{at, height, yaw, foot, strength}].
func near(point: Vector3, radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot in _slots_near(Vector2(point.x, point.z), radius):
		out.append({"at": _at[slot], "height": _height[slot], "yaw": _yaw[slot], "foot": _foot[slot], "strength": _strength[slot]})
	return out


## Pone una pisada en `point`, con la punta hacia `forward` (xz). `foot`: −1 izquierdo, 1 derecho.
func add(point: Vector3, forward: Vector2, foot: float, strength: float) -> bool:
	if map == null or strength < MIN_SOFT or forward.length_squared() < 1e-6 or not map.contains(point):
		return false
	var c := Vector2(point.x, point.z)
	for slot in _slots_near(c, OVERLAP_M):
		_erase(slot)
	var slot := _next
	_next = (_next + 1) % MAX_PRINTS
	_erase(slot)
	_at[slot] = c
	_yaw[slot] = atan2(-forward.x, -forward.y)
	_foot[slot] = signf(foot)
	_strength[slot] = clampf(strength, 0.0, 1.0)
	var key := _cell_of(c)
	if not _cells.has(key):
		_cells[key] = [] as Array[int]
	(_cells[key] as Array[int]).append(slot)
	_mesh.visible_instance_count = maxi(_mesh.visible_instance_count, slot + 1)
	_seat(slot)
	_mesh.set_instance_custom_data(slot, Color(_strength[slot], _foot[slot], fposmod(c.x * 12.9898 + c.y * 78.233, 1.0), 0.0))
	placed += 1
	return true


func erase_circle(center: Vector3, radius: float) -> void:
	for slot in _slots_near(Vector2(center.x, center.z), radius):
		_erase(slot)


## Lo que pisó una oruga o rueda: rectángulo de `length` × `width` en `center` según `forward` (xz).
func erase_rect(center: Vector3, forward: Vector2, length: float, width: float) -> void:
	if _cells.is_empty() or forward.length_squared() < 1e-6:
		return
	var dir := forward.normalized()
	var side := Vector2(-dir.y, dir.x)
	var c := Vector2(center.x, center.z)
	for slot in _slots_near(c, Vector2(length, width).length() * 0.5 + 0.1):
		var rel := _at[slot] - c
		if absf(rel.dot(dir)) <= length * 0.5 and absf(rel.dot(side)) <= width * 0.5 + 0.08:
			_erase(slot)


## Las que quedaron dentro de una trinchera o una casa.
func erase_cut(box: AABB) -> void:
	if terrain == null:
		return
	var center := box.get_center()
	for slot in _slots_near(Vector2(center.x, center.z), Vector2(box.size.x, box.size.z).length() * 0.5 + 0.5):
		if MapTerrain.in_cutout(terrain.cutouts, Vector3(_at[slot].x, 0.0, _at[slot].y), 0.15):
			_erase(slot)


## Cambió la altura del suelo en `area` (vértices): las pisadas vuelven a apoyarse en él.
func reseat(area: Rect2i) -> void:
	if _cells.is_empty():
		return
	var a := map.vertex_position(area.position.x, area.position.y)
	var b := map.vertex_position(area.end.x, area.end.y)
	var low := _cell_of(Vector2(a.x, a.z))
	var high := _cell_of(Vector2(b.x, b.z))
	if (high.x - low.x + 1) * (high.y - low.y + 1) > _cells.size():
		for key: Vector2i in _cells:
			if key.x >= low.x and key.x <= high.x and key.y >= low.y and key.y <= high.y:
				for slot: int in _cells[key]:
					_seat(slot)
		return
	for z in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			for slot: int in _cells.get(Vector2i(x, z), []):
				_seat(slot)


## De la más vieja a la más nueva: x, z, rumbo, fuerza y pie, en base64.
func capture() -> String:
	var data := PackedFloat32Array()
	for k in MAX_PRINTS:
		var slot := (_next + k) % MAX_PRINTS
		if _strength[slot] > 0.0:
			data.append_array([_at[slot].x, _at[slot].y, _yaw[slot], _strength[slot], _foot[slot]])
	return "" if data.is_empty() else Marshalls.raw_to_base64(data.to_byte_array())


func restore(text: String) -> void:
	clear()
	if text.is_empty():
		return
	var data := Marshalls.base64_to_raw(text).to_float32_array()
	for k in range(0, data.size() - 4, 5):
		add(Vector3(data[k], 0.0, data[k + 1]), Vector2(-sin(data[k + 2]), -cos(data[k + 2])), data[k + 4], data[k + 3])


func _process(delta: float) -> void:
	if registry == null or map == null:
		return
	var started := Time.get_ticks_usec()
	if sun != null and is_instance_valid(sun):
		var toward := sun.global_transform.basis.z
		_material.set_shader_parameter("sun_slope", Vector2(toward.x, toward.z) / maxf(toward.y, 0.35))
	var camera := get_viewport().get_camera_3d()
	var alive := {}
	for soldier in registry.soldiers():
		if not is_instance_valid(soldier) or not soldier.is_inside_tree() or soldier.is_dead() or soldier.is_aboard():
			continue
		alive[soldier] = true
		var walker: Walker = _walkers.get(soldier)
		if walker == null:
			walker = Walker.new()
			_walkers[soldier] = walker
		_follow(soldier, walker, camera, delta)
	if alive.size() != _walkers.size():
		for soldier: Object in _walkers.keys():
			if not alive.has(soldier):
				_walkers.erase(soldier)
	usec += Time.get_ticks_usec() - started


func _follow(soldier: Soldier, walker: Walker, camera: Camera3D, delta: float) -> void:
	var p := soldier.global_position
	var cell := Vector2i(roundi(p.x), roundi(p.z))
	if cell != walker.cell:
		walker.cell = cell
		walker.soft = soft_at(p)
	var step := p - walker.last if walker.last != Vector3.INF else Vector3.ZERO
	step.y = 0.0
	walker.last = p
	if walker.soft < MIN_SOFT or (soldier.posture != null and soldier.posture.stance == Posture.Stance.PRONE):
		walker.walked = 0.0
		walker.watched_for.fill(0.0)
		walker.down.fill(0)
		return
	walker.walked += step.length()
	walker.speed = lerpf(walker.speed, step.length() / maxf(delta, 0.001), 0.2)
	var visual := soldier.visual()
	var watched := visual != null and visual.is_inside_tree() and camera != null \
		and camera.global_position.distance_squared_to(p) < FEET_M * FEET_M and visual.is_in_view(camera)
	if watched and _follow_feet(visual, walker, delta):
		if walker.walked < MISSED_M:
			return
	if step.length_squared() < 1e-8:
		return
	if walker.walked < minf(STRIDE_BASE + STRIDE_PER_SPEED * walker.speed, STRIDE_MAX):
		return
	var forward := Vector2(step.x, step.z).normalized()
	var foot := -1.0 if walker.side == 0 else 1.0
	walker.side = 1 - walker.side
	var side := Vector2(-forward.y, forward.x) * foot * FOOT_SIDE_M
	walker.walked = 0.0
	_print(p + Vector3(side.x, 0.0, side.y), forward, foot, walker.soft)


## Mira los pies de la animación y marca los que se apoyaron. Falso si el modelo no tiene datos de suela.
func _follow_feet(visual: SoldierVisual, walker: Walker, delta: float) -> bool:
	for side in 2:
		var sole := visual.foot_plant().sole_points(side)
		if sole.size() < 2:
			return false
		var middle := (sole[0] + sole[1]) * 0.5
		if minf(sole[0].y, sole[1].y) - map.height_at(middle) > CONTACT_M:
			walker.down[side] = 0
			walker.watched_for[side] = 0.0
			walker.watched_at[side] = middle
			continue
		walker.watched_for[side] += delta
		if walker.watched_for[side] < WATCH_S:
			continue
		# Al caminar despacio la animación patina: el pie apoyado no está quieto, va bastante más lento que el cuerpo.
		var pace := Vector2(middle.x - walker.watched_at[side].x, middle.z - walker.watched_at[side].z).length() / walker.watched_for[side]
		walker.watched_for[side] = 0.0
		walker.watched_at[side] = middle
		if pace > maxf(PLANTED_PACE, walker.speed * PLANTED_SHARE):
			if pace > maxf(PLANTED_PACE, walker.speed) * 1.3:
				walker.down[side] = 0
			continue
		if walker.down[side] == 1:
			continue
		walker.down[side] = 1
		if walker.marked_at[side].distance_squared_to(middle) < REARM_M * REARM_M:
			continue
		walker.marked_at[side] = middle
		var along := sole[1] - sole[0]
		if _print(middle, Vector2(along.x, along.z), -1.0 if side == 0 else 1.0, walker.soft):
			placed_by_feet += 1
		walker.side = 1 - side
		walker.walked = 0.0
	return true


## Marca si bajo `point` está el terreno (no un camino, una casa ni una trinchera).
func _print(point: Vector3, forward: Vector2, foot: float, soft: float) -> bool:
	var ground := map.height_at(point)
	if absf(point.y - ground) > GROUND_TOLERANCE_M:
		return false
	if terrain != null and is_inside_tree():
		var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, ground + 0.6, point.z), Vector3(point.x, ground - 0.4, point.z), 1)
		query.exclude = _soldier_bodies(point)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or not (hit["collider"] == terrain or terrain.is_ancestor_of(hit["collider"])):
			return false
	return add(point, forward, foot, soft * (0.85 + 0.15 * fposmod(point.x * 7.3 + point.z * 3.1, 1.0)))


func _soldier_bodies(point: Vector3) -> Array[RID]:
	var out: Array[RID] = []
	for soldier: Soldier in _walkers:
		if is_instance_valid(soldier) and soldier.global_position.distance_squared_to(point) < 4.0:
			out.append(soldier.get_rid())
	return out


func _seat(slot: int) -> void:
	if _strength[slot] <= 0.0:
		return
	var p := Vector3(_at[slot].x, 0.0, _at[slot].y)
	p.y = map.height_at(p)
	_height[slot] = p.y
	const D: float = 0.12
	var up := Vector3(map.height_at(p - Vector3(D, 0, 0)) - map.height_at(p + Vector3(D, 0, 0)), 2.0 * D,
		map.height_at(p - Vector3(0, 0, D)) - map.height_at(p + Vector3(0, 0, D))).normalized()
	var turned := Basis(Vector3.UP, _yaw[slot])
	_mesh.set_instance_transform(slot, Transform3D(Basis(Quaternion(Vector3.UP, up)) * turned, p + up * 0.004))


func _erase(slot: int) -> void:
	if _strength[slot] <= 0.0:
		return
	_strength[slot] = 0.0
	var key := _cell_of(_at[slot])
	var list: Array[int] = _cells[key]
	list.erase(slot)
	if list.is_empty():
		_cells.erase(key)
	_mesh.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func _slots_near(c: Vector2, radius: float) -> Array[int]:
	var out: Array[int] = []
	var low := _cell_of(c - Vector2.ONE * radius)
	var high := _cell_of(c + Vector2.ONE * radius)
	for z in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			for slot: int in _cells.get(Vector2i(x, z), []):
				if _at[slot].distance_squared_to(c) <= radius * radius:
					out.append(slot)
	return out


static func _cell_of(c: Vector2) -> Vector2i:
	return Vector2i(floori(c.x / CELL_M), floori(c.y / CELL_M))


func _build_mesh() -> void:
	var plane := PlaneMesh.new()
	plane.size = SIZE
	_material = ShaderMaterial.new()
	_material.shader = preload("res://game/maps/footprint.gdshader")
	plane.material = _material
	_mesh = MultiMesh.new()
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.use_custom_data = true
	_mesh.mesh = plane
	_mesh.instance_count = MAX_PRINTS
	_mesh.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = "Prints"
	node.multimesh = _mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var half := map.size_m * MapData.CELL_M * 0.5 + 10.0
	node.custom_aabb = AABB(Vector3(-half, -200, -half), Vector3(half * 2.0, 600, half * 2.0))
	add_child(node)
