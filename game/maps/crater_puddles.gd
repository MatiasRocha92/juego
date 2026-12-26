class_name CraterPuddles
extends Node3D

## JUG-273 (D534): los cráteres hondos en el barro juntan agua en el fondo. Tras el cráter el agua va subiendo de a
## poco hasta su nivel. La forma sale del terreno: desde el punto más bajo se llena lo que queda por debajo del nivel;
## si se derramaría fuera del cráter, el nivel baja. Si el suelo cambia (otro cráter, una oruga) se vuelve a calcular.
## Solo dibujo: no frena, no moja y la colisión es la del fondo. Se guarda con el campo (capture/restore).

const SHADER: Shader = preload("res://game/maps/puddle.gdshader")
const MAX_PUDDLES: int = 60
## Barro mínimo en el centro (barro y campo arado; la tierra seca se la traga).
const MIN_MUD: float = 0.5
## Hondo mínimo del pozo bajo el suelo original y agua según lo hondo (m).
const MIN_PIT_M: float = 0.45
const WATER_SHARE: float = 0.48
const MIN_WATER_M: float = 0.08
const MAX_WATER_M: float = 0.65
## El agua no pasa de esto (radios del cráter) desde el centro.
const REACH: float = 1.2
const FILL_DELAY_S: float = 3.0
const FILL_SECONDS: float = 25.0

var map: MapData
var terrain: MapTerrain
## Alturas del suelo antes de los cráteres (CraterService.ground_heights).
var ground: Callable
## (punto) -> cuánto barro hay (0 a 1).
var mud_at: Callable
var _puddles: Array[Puddle] = []
var _material: ShaderMaterial


class Puddle:
	var center := Vector3.ZERO
	var radius: float = 0.0
	## Nivel final y altura del fondo.
	var level: float = 0.0
	var bottom: float = 0.0
	var age: float = 0.0
	var vertices: Dictionary = {}
	var node: MeshInstance3D


func setup(map_terrain: MapTerrain, map_data: MapData) -> void:
	terrain = map_terrain
	map = map_data
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		# Debajo del humo y encima de las salpicaduras.
		_material.render_priority = -1
	if terrain != null and not terrain.heights_changed.is_connected(_on_heights_changed):
		terrain.heights_changed.connect(_on_heights_changed)
		terrain.cutouts_changed.connect(_on_cutouts_changed)
	clear()


func clear() -> void:
	for p in _puddles:
		p.node.queue_free()
	_puddles.clear()


func count() -> int:
	return _puddles.size()


## Agua (m) que hay ahora sobre el suelo en `point` (0: seco).
func depth_at(point: Vector3) -> float:
	var g := map.grid_of(point)
	var key := Vector2i(roundi(g.x), roundi(g.y))
	for p in _puddles:
		if p.vertices.has(key):
			return maxf(p.node.position.y - map.height_at(point), 0.0)
	return 0.0


## Nuevo cráter en `center`. Devuelve si quedó con agua (o va a tenerla).
func add(center: Vector3, radius: float, full: bool = false) -> bool:
	if map == null or not mud_at.is_valid() or float(mud_at.call(center)) < MIN_MUD:
		return false
	var p := Puddle.new()
	p.center = center
	p.radius = radius
	p.age = FILL_DELAY_S + FILL_SECONDS if full else 0.0
	if not _fill(p):
		return false
	p.node = MeshInstance3D.new()
	p.node.material_override = _material
	p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p.node)
	_draw(p)
	_puddles.append(p)
	_drop_shared(p)
	if _puddles.size() > MAX_PUDDLES:
		_remove(_puddles[0])
	return true


func capture() -> Array:
	var out := []
	for p in _puddles:
		out.append([p.center.x, p.center.y, p.center.z, p.radius])
	return out


func restore(data: Array) -> void:
	clear()
	for item: Variant in data:
		if item is Array and (item as Array).size() >= 4:
			add(Vector3(item[0], item[1], item[2]), float(item[3]), true)


func _process(delta: float) -> void:
	for p in _puddles:
		if p.age < FILL_DELAY_S + FILL_SECONDS:
			p.age += delta
			_place(p)


func _place(p: Puddle) -> void:
	var t := clampf((p.age - FILL_DELAY_S) / FILL_SECONDS, 0.0, 1.0)
	p.node.visible = t > 0.0
	# La raíz: el fondo del cuenco es angosto y se llena rápido al principio.
	p.node.position = Vector3(0.0, lerpf(p.bottom, p.level, sqrt(t)), 0.0)


## Calcula nivel y vértices con agua. Falso si no junta agua.
func _fill(p: Puddle) -> bool:
	var g := map.grid_of(p.center)
	var reach := ceili(p.radius * REACH / MapData.CELL_M)
	var c := Vector2i(roundi(g.x), roundi(g.y))
	var lowest := Vector2i(-1, -1)
	p.bottom = INF
	for iz in range(maxi(c.y - reach, 0), mini(c.y + reach, map.size_m) + 1):
		for ix in range(maxi(c.x - reach, 0), mini(c.x + reach, map.size_m) + 1):
			if Vector2(ix, iz).distance_to(g) > p.radius * 0.7 + 0.5:
				continue
			var h := map.heights[map.index_of(ix, iz)]
			if h < p.bottom:
				p.bottom = h
				lowest = Vector2i(ix, iz)
	if lowest.x < 0:
		return false
	var before: PackedFloat32Array = ground.call() if ground.is_valid() else PackedFloat32Array()
	var original := before[map.index_of(lowest.x, lowest.y)] if before.size() == map.heights.size() else p.center.y
	var pit := original - p.bottom
	if pit < MIN_PIT_M:
		return false
	var water := clampf(pit * WATER_SHARE, MIN_WATER_M, MAX_WATER_M)
	while water >= MIN_WATER_M:
		if _flood(p, lowest, p.bottom + water, g):
			p.level = p.bottom + water
			return true
		water -= 0.04
	return false


## Llena desde `start` lo que está por debajo de `level`. Falso si se sale del cráter o toca una trinchera o casa.
func _flood(p: Puddle, start: Vector2i, level: float, g: Vector2) -> bool:
	p.vertices.clear()
	var pending: Array[Vector2i] = [start]
	p.vertices[start] = true
	while not pending.is_empty():
		var at: Vector2i = pending.pop_back()
		if Vector2(at).distance_to(g) > p.radius * REACH + 1.0 or at.x <= 0 or at.y <= 0 or at.x >= map.size_m or at.y >= map.size_m:
			return false
		if terrain != null and MapTerrain.in_cutout(terrain.cutouts, map.vertex_position(at.x, at.y), 1.0):
			return false
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var next := at + Vector2i(dx, dz)
				if not p.vertices.has(next) and map.heights[map.index_of(next.x, next.y)] < level:
					p.vertices[next] = true
					pending.append(next)
	return true


## La lámina: las celdas que tocan un vértice con agua (la orilla la recorta el suelo).
func _draw(p: Puddle) -> void:
	var cells := {}
	for v: Vector2i in p.vertices:
		for dz in range(-1, 1):
			for dx in range(-1, 1):
				cells[v + Vector2i(dx, dz)] = true
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for cell: Vector2i in cells:
		var a := map.vertex_position(cell.x, cell.y)
		a.y = 0.0
		var b := a + Vector3(MapData.CELL_M, 0, 0)
		var d := a + Vector3(0, 0, MapData.CELL_M)
		points.append_array([a, b, d, b, b + d - a, d])
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	p.node.mesh = mesh
	_place(p)


## Dos cráteres encimados comparten el agua: queda un solo charco (el nuevo).
func _drop_shared(p: Puddle) -> void:
	for k in range(_puddles.size() - 1, -1, -1):
		var other := _puddles[k]
		if other == p:
			continue
		for v: Vector2i in p.vertices:
			if other.vertices.has(v):
				p.age = maxf(p.age, other.age * 0.5)
				_remove(other)
				break


func _remove(p: Puddle) -> void:
	p.node.queue_free()
	_puddles.erase(p)


func _refill(p: Puddle) -> void:
	if _fill(p):
		_draw(p)
	else:
		_remove(p)


func _on_heights_changed(area: Rect2i) -> void:
	for p: Puddle in _puddles.duplicate():
		var g := map.grid_of(p.center)
		var reach := ceili(p.radius * REACH) + 1
		if area.grow(1).intersects(Rect2i(floori(g.x) - reach, floori(g.y) - reach, reach * 2 + 1, reach * 2 + 1)):
			_refill(p)


func _on_cutouts_changed(box: AABB) -> void:
	for p: Puddle in _puddles.duplicate():
		if Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(p.radius * REACH + 1.0).has_point(Vector2(p.center.x, p.center.z)):
			_refill(p)
