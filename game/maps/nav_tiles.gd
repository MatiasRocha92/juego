class_name NavTiles
extends RefCounted

## JUG-184: navegación de un mapa grande del creador, horneada por teselas de TILE_M × TILE_M metros, cada
## una su región en el mapa de navegación (las regiones vecinas se unen por sus bordes, que coinciden gracias
## a `border_size` y `filter_baking_aabb`). Hornear un mapa de más de 256 m de una vez rompía Godot (cierre
## con el horneado de 512 m) y en 256 m ya tardaba 7,5 s; así:
## - el horneado inicial reparte las teselas entre los hilos de trabajo;
## - tras un cráter, una casa derrumbada o una trinchera solo se vuelven a hornear las teselas que tocan
##   (`mark_dirty` y `start`), en hilos, sin parar la partida.
## La geometría se toma en el hilo principal (`start`): el terreno como triángulos de las alturas de su
## colisión (con los pozos bajo las casas, `MapTerrain.collision_heights`), solo de la tesela; lo demás
## (casas, caminos, objetos, parches del terreno junto a las paredes) leído del árbol, hijo por hijo, y a
## cada tesela solo lo que la toca. En los hilos solo se arman los datos y se hornea.

const TILE_M: float = 64.0
## Margen que se hornea de más alrededor de cada tesela y luego se recorta (para que los bordes coincidan), en
## celdas del navmesh: 16 (potencia de dos) da un múltiplo exacto en coma flotante de la celda (con 2 m y celdas
## de 0,1 m Godot avisaba de que redondeaba el borde). Con celdas de 0,1 m son 1,6 m (más que el radio del agente).
const BORDER_CELLS: float = 16.0
## El horneado urgente usa la mitad de los hilos de trabajo: la física de Jolt usa los mismos, y con todos
## ocupados avisaba de que se le acababan los trabajos («exceeded the maximum number of jobs»).
const URGENT_THREAD_SHARE: float = 0.5
## Alto de la caja de cada tesela (el terreno del creador va de −20 a 60 m y los pozos bajan 55 m más).
const Y_MIN: float = -120.0
const Y_MAX: float = 160.0

var map_data: MapData
var terrain: MapTerrain
var root: Node3D
var template: NavigationMesh
var nav_map: RID
## Una región por tesela, fila a fila (vacías hasta el primer horneado).
var regions: Array[RID] = []
## Malla horneada de cada tesela (null hasta el primer horneado).
var meshes: Array[NavigationMesh] = []
var _boxes: Array[AABB] = []
var _dirty: Dictionary = {}
## Horneado en curso: índices de las teselas, sus mallas nuevas y la tarea de los hilos.
var _job_tiles: Array[int] = []
var _job_meshes: Array[NavigationMesh] = []
var _job_heights := PackedFloat32Array()
var _job_objects: Array[Dictionary] = []
var _job_task: int = -1
var _border: float = 1.6
## Medidas (pruebas y herramientas): teselas horneadas en total, tiempo del hilo principal en el último
## `start` y duración del último horneado completo.
var tiles_baked: int = 0
var last_start_usec: int = 0
var last_bake_msec: int = 0
var _job_started_msec: int = 0


func setup(data: MapData, map_terrain: MapTerrain, source_root: Node3D, navigation_mesh: NavigationMesh, map: RID) -> void:
	map_data = data
	terrain = map_terrain
	root = source_root
	template = navigation_mesh
	nav_map = map
	_boxes.clear()
	var half := data.half_size()
	_border = template.cell_size * BORDER_CELLS
	var count := tile_count()
	for tz in count:
		for tx in count:
			var lo := Vector3(-half + tx * TILE_M, Y_MIN, -half + tz * TILE_M)
			var hi := Vector3(minf(-half + (tx + 1) * TILE_M, half), Y_MAX, minf(-half + (tz + 1) * TILE_M, half))
			_boxes.append(AABB(lo, hi - lo))
	regions.resize(_boxes.size())
	regions.fill(RID())
	meshes.resize(_boxes.size())
	meshes.fill(null)


## Teselas por lado.
func tile_count() -> int:
	return ceili(map_data.size_m / TILE_M)


func tile_box(index: int) -> AABB:
	return _boxes[index]


## Teselas cuya caja (con el margen) toca `box` en el plano.
func tiles_in(box: AABB) -> Array[int]:
	var found: Array[int] = []
	var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(_border)
	for k in _boxes.size():
		var tile := _boxes[k]
		if Rect2(tile.position.x, tile.position.z, tile.size.x, tile.size.z).intersects(area, true):
			found.append(k)
	return found


func mark_dirty(box: AABB) -> void:
	restart_gather()
	for k in tiles_in(box):
		_dirty[k] = true


## Las teselas que aún no tienen malla (lo que falta del horneado inicial por partes).
func mark_missing() -> void:
	restart_gather()
	for k in _boxes.size():
		if meshes[k] == null:
			_dirty[k] = true


## ¿Todas las teselas tienen ya su malla?
func is_complete() -> bool:
	return not meshes.has(null)


func mark_all_dirty() -> void:
	restart_gather()
	for k in _boxes.size():
		_dirty[k] = true


func has_dirty() -> bool:
	return not _dirty.is_empty()


func is_baking() -> bool:
	return _job_task >= 0


## Empieza a hornear las teselas marcadas (false si no hay ninguna o ya hay un horneado en curso). Lee la
## geometría aquí, en el hilo principal; el resto va a los hilos de trabajo. Con `urgent` (el horneado al
## abrir la partida, que se espera) usa todos los hilos; si no, los de baja prioridad (no frena la partida).
func start(urgent: bool = false) -> bool:
	if is_baking() or _dirty.is_empty():
		return false
	var t0 := Time.get_ticks_usec()
	_job_started_msec = Time.get_ticks_msec()
	_job_tiles.clear()
	for k: int in _dirty:
		_job_tiles.append(k)
	_job_tiles.sort()
	_dirty.clear()
	_job_heights = terrain.collision_heights().duplicate()
	_job_objects = _parse_objects()
	_job_meshes.clear()
	for k in _job_tiles:
		var mesh := template.duplicate() as NavigationMesh
		mesh.border_size = _border
		mesh.filter_baking_aabb = _boxes[k].grow(_border)
		_job_meshes.append(mesh)
	_job_task = WorkerThreadPool.add_group_task(_bake_tile, _job_tiles.size(),
		maxi(1, floori(OS.get_processor_count() * URGENT_THREAD_SHARE)) if urgent else -1, urgent, "NavTiles")
	last_start_usec = Time.get_ticks_usec() - t0
	return true


## Llamar cada cuadro mientras `is_baking()`: si los hilos acabaron, pone las mallas nuevas en sus regiones
## y devuelve true (una vez por horneado).
func poll() -> bool:
	if _job_task < 0 or not WorkerThreadPool.is_group_task_completed(_job_task):
		return false
	WorkerThreadPool.wait_for_group_task_completion(_job_task)
	_job_task = -1
	for i in _job_tiles.size():
		var k := _job_tiles[i]
		if not regions[k].is_valid():
			regions[k] = NavigationServer3D.region_create()
			NavigationServer3D.region_set_map(regions[k], nav_map)
		NavigationServer3D.region_set_navigation_mesh(regions[k], _job_meshes[i])
		meshes[k] = _job_meshes[i]
	tiles_baked += _job_tiles.size()
	last_bake_msec = Time.get_ticks_msec() - _job_started_msec
	_job_meshes.clear()
	_job_objects.clear()
	_job_heights = PackedFloat32Array()
	return true


## Regiones ya creadas (para esperar a que el mapa de navegación las tenga).
func region_rids() -> Array[RID]:
	var list: Array[RID] = []
	for rid in regions:
		if rid.is_valid():
			list.append(rid)
	return list


## Polígonos de todas las teselas (medidas).
func polygon_count() -> int:
	var total := 0
	for mesh in meshes:
		if mesh != null:
			total += mesh.get_polygon_count()
	return total


## Libera las regiones (al salir de la escena). Espera a un horneado en curso.
func free_regions() -> void:
	if _job_task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_job_task)
		_job_task = -1
	for rid in regions:
		if rid.is_valid():
			NavigationServer3D.free_rid(rid)
	regions.fill(RID())


## Geometría de todo lo que no es terreno, hijo por hijo del nodo raíz, con su caja (para dar a cada
## tesela solo lo que la toca). Del terreno, solo sus parches junto a las paredes de las casas.
func _parse_objects() -> Array[Dictionary]:
	while not gather(1 << 30):
		pass
	_gathering = false
	_gather_restarts = 0
	var list := _gathered
	_gathered = []
	return list


## JUG-330: lee la geometría de a poco (hasta `budget_usec` por llamada), para que lanzar un horneado con casas y árboles no
## trabe un cuadro (21 ms). True: ya está todo; lo usa el próximo `start`. Lo que cambie mientras tanto ensucia sus teselas.
var _gathering: bool = false
## Un mapa chico, sin teselas: se lee también el terreno entero (`setup_whole` y `bake_whole`).
var whole: bool = false
var _gather_nodes: Array[Node] = []
var _gathered: Array[Dictionary] = []


## Algo cambió con la lectura empezada: lo leído puede ser viejo y se empieza de nuevo. A la tercera, se lee de una vez.
var _gather_restarts: int = 0


func restart_gather() -> void:
	if _gathering:
		_gathering = false
		_gather_nodes.clear()
		_gather_restarts += 1


func setup_whole(map_terrain: MapTerrain, source_root: Node3D, navigation_mesh: NavigationMesh) -> void:
	whole = true
	terrain = map_terrain
	root = source_root
	template = navigation_mesh


## Hornea en otro hilo una malla con todo lo leído; `poll_whole` la entrega al terminar.
var _whole_task: int = -1
var _whole_mesh: NavigationMesh


func bake_whole() -> void:
	var source := NavigationMeshSourceGeometryData3D.new()
	for entry in _parse_objects():
		source.merge(entry["source"])
	_whole_mesh = template.duplicate() as NavigationMesh
	_whole_task = WorkerThreadPool.add_task(NavigationServer3D.bake_from_source_geometry_data.bind(_whole_mesh, source), false, "NavWhole")


## La malla nueva cuando está; null si todavía no (o no hay nada en marcha).
func poll_whole() -> NavigationMesh:
	if _whole_task < 0 or not WorkerThreadPool.is_task_completed(_whole_task):
		return null
	finish_whole()
	return _whole_mesh


## Espera al hilo (también al salir de la partida).
func finish_whole() -> void:
	if _whole_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_whole_task)
		_whole_task = -1


func is_whole_baking() -> bool:
	return _whole_task >= 0


func gather(budget_usec: int) -> bool:
	var began := Time.get_ticks_usec()
	if _gather_restarts >= 3:
		budget_usec = 1 << 30
	if not _gathering:
		_gathering = true
		_gathered = []
		_gather_nodes = _list_objects(_gathered)
	while not _gather_nodes.is_empty():
		if Time.get_ticks_usec() - began > budget_usec:
			return false
		var node: Variant = _gather_nodes.pop_back()
		if not is_instance_valid(node) or not (node as Node).is_inside_tree():
			continue
		# Una carpeta (nodo sin forma propia): sus hijos, de a uno.
		if (node as Node).get_class() == "Node3D" and (node as Node).get_child_count() > 1:
			_gather_nodes.append_array((node as Node).get_children())
			continue
		var source := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(template, source, node)
		if not source.has_data() and source.get_projected_obstructions().is_empty():
			continue
		if node is Node3D and not (node as Node3D).global_transform.is_equal_approx(Transform3D.IDENTITY):
			_to_world(source, (node as Node3D).global_transform)
		_gathered.append({"source": source, "bounds": source.get_bounds()})
	return true


## El servidor da la geometría en el marco del nodo que lee: la pasa al mundo.
static func _to_world(source: NavigationMeshSourceGeometryData3D, xform: Transform3D) -> void:
	source.set_vertices(_moved(source.get_vertices(), xform))
	var solid := source.get_projected_obstructions()
	source.clear_projected_obstructions()
	for one: Dictionary in solid:
		var flat: PackedFloat32Array = _moved(one["vertices"], xform)
		var corners := PackedVector3Array()
		for i in range(0, flat.size() - 2, 3):
			corners.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
		source.add_projected_obstruction(corners, float(one["elevation"]) + xform.origin.y, one["height"], one["carve"])


static func _moved(points: PackedFloat32Array, xform: Transform3D) -> PackedFloat32Array:
	var tools := NativeCode.make(&"BlastTools")
	if tools != null:
		return tools.call(&"move_points", points, xform)
	for i in range(0, points.size() - 2, 3):
		var at := xform * Vector3(points[i], points[i + 1], points[i + 2])
		points[i] = at.x
		points[i + 1] = at.y
		points[i + 2] = at.z
	return points


## Los nodos que tiene que leer el servidor; los de tierra suelta van directo a `list`.
func _list_objects(list: Array[Dictionary]) -> Array[Node]:
	var nodes: Array[Node] = []
	var used := {}
	for child in root.get_children():
		if child == terrain and not whole:
			for part in terrain.get_children():
				if part is StaticBody3D and not _add_loose_earth(part, list, used):
					nodes.append(part)
		elif child == terrain or not (child.has_meta(LOOSE_EARTH_META) and _add_loose_earth(child, list, used)):
			nodes.append(child)
	_earth_cache = used
	return nodes


## JUG-319: cuerpo hecho solo de mallas de colisión que cambian cambiando de forma (los trozos de las trincheras, los parches del
## terreno): cada una se lee una vez y se guarda mientras siga siendo la misma. Leer todas en cada horneado costaba 12 ms con
## 300 m de trincheras. False: tiene otra cosa (lo lee el servidor, como siempre).
const LOOSE_EARTH_META: StringName = &"nav_loose_earth"
var _earth_cache: Dictionary = {}


func _add_loose_earth(body: Node, list: Array[Dictionary], used: Dictionary) -> bool:
	if (body as CollisionObject3D).collision_layer & template.geometry_collision_mask == 0:
		return false
	var shapes: Array[CollisionShape3D] = []
	for part in body.get_children():
		if part is CollisionShape3D:
			if (part as CollisionShape3D).disabled or ((part as CollisionShape3D).shape != null and not (part as CollisionShape3D).shape is ConcavePolygonShape3D):
				return false
			shapes.append(part)
		elif part is CollisionObject3D:
			return false
	for part in shapes:
		if part.shape == null:
			continue
		var key := part.shape.get_instance_id()
		if not _earth_cache.has(key):
			var source := NavigationMeshSourceGeometryData3D.new()
			source.add_faces((part.shape as ConcavePolygonShape3D).get_faces(), part.global_transform)
			# La forma se guarda con lo leído: así su número no lo hereda otra.
			_earth_cache[key] = {"source": source, "bounds": source.get_bounds(), "shape": part.shape}
		used[key] = _earth_cache[key]
		if (_earth_cache[key]["source"] as NavigationMeshSourceGeometryData3D).has_data():
			list.append(_earth_cache[key])
	return true


## Hilo de trabajo: arma la geometría de la tesela `i` del horneado en curso y la hornea.
func _bake_tile(i: int) -> void:
	var k := _job_tiles[i]
	var box := _boxes[k].grow(_border + MapData.CELL_M)
	var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	var source := NavigationMeshSourceGeometryData3D.new()
	for entry in _job_objects:
		var bounds: AABB = entry["bounds"]
		var projected := (entry["source"] as NavigationMeshSourceGeometryData3D).get_projected_obstructions()
		if not projected.is_empty() or Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z).intersects(area, true):
			source.merge(entry["source"])
	source.add_faces(terrain_faces(map_data, _job_heights, area), Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(_job_meshes[i], source)


## Triángulos del terreno dentro de `area` (x, z en metros) con las alturas `heights` (las de la colisión),
## partidos por la misma diagonal que HeightMapShape3D (de (1,0) a (0,1)) y en el orden de los parches.
static func terrain_faces(data: MapData, heights: PackedFloat32Array, area: Rect2) -> PackedVector3Array:
	var half := data.half_size()
	var side := data.side()
	var x0 := clampi(floori((area.position.x + half) / MapData.CELL_M), 0, data.size_m)
	var x1 := clampi(ceili((area.end.x + half) / MapData.CELL_M), 0, data.size_m)
	var z0 := clampi(floori((area.position.y + half) / MapData.CELL_M), 0, data.size_m)
	var z1 := clampi(ceili((area.end.y + half) / MapData.CELL_M), 0, data.size_m)
	var faces := PackedVector3Array()
	if x1 <= x0 or z1 <= z0:
		return faces
	faces.resize((x1 - x0) * (z1 - z0) * 6)
	var n := 0
	for iz in range(z0, z1):
		var z := iz * MapData.CELL_M - half
		var z_next := z + MapData.CELL_M
		var row := iz * side
		var row_next := row + side
		for ix in range(x0, x1):
			var x := ix * MapData.CELL_M - half
			var x_next := x + MapData.CELL_M
			var a := Vector3(x, heights[row + ix], z)
			var b := Vector3(x_next, heights[row + ix + 1], z)
			var c := Vector3(x, heights[row_next + ix], z_next)
			var d := Vector3(x_next, heights[row_next + ix + 1], z_next)
			faces[n] = a
			faces[n + 1] = b
			faces[n + 2] = c
			faces[n + 3] = b
			faces[n + 4] = d
			faces[n + 5] = c
			n += 6
	return faces
