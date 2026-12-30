class_name VehicleVisibleSurface
extends RefCounted
## JUG-235: la chapa que se VE de un vehículo, para poner chispas, destellos y marcas sobre ella. La colisión del casco
## (VehicleHullShape) no coincide con la malla dibujada: en partes queda hasta 0,7 m adentro (los efectos nacían
## tapados por la chapa) y en otras sobresale (las marcas quedaban en el aire). Solo presentación: el daño y la
## balística siguen con la colisión real; esto no crea cuerpos ni formas de física (nadie más puede tocarla).
##
## Cruza segmentos contra los triángulos de las mallas visibles del modelo (casco, torreta, cañón, ruedas, rampa) y los
## eslabones de las orugas, cada uno con su pose de ahora (la torreta gira, las ruedas suben y bajan). Los triángulos
## de cada malla van en una rejilla (celdas de CELL_M) que se arma una vez por recurso de malla y se comparte entre
## vehículos iguales; cada malla se arma recién la primera vez que un segmento pasa por su caja.

const CELL_M: float = 0.25
## Celdas por eje en la clave (x + y·K + z·K²).
const KEY_SPAN: int = 1024
## Eslabones de oruga a menos de esto (m) del segmento se prueban.
const LINK_REACH_M: float = 0.6
## Holgura de la esfera de descarte (un modelo de un mod puede traer algo de escala).
const MESH_SCALE_MARGIN: float = 1.2
## Nombres de las MultiMesh de las orugas (TrackedVehicle).
const TRACK_NODES: Array[StringName] = [&"TrackLeft", &"TrackRight"]


## Triángulos de una malla y su rejilla (en el espacio de la malla).
class MeshGrid:
	var tris := PackedVector3Array()
	var origin := Vector3.ZERO
	var cells: Dictionary = {}
	## Lista: se puede consultar. Mientras no, la está armando otro hilo (JUG-318).
	var ready: bool = false
	var _task: int = -1
	## Vértices e índices de cada superficie de triángulos.
	var _source: Array[Array] = []
	## Primer triángulo de cada superficie de la malla (en `tris`).
	var _first: Array[int] = []
	## Triángulos quitados (por superficie) antes de que terminara el otro hilo.
	var _gone: Array[Array] = []
	var _box := AABB()
	## Número de consulta en que se probó cada triángulo (para no probarlo dos veces en la misma).
	var _stamp := PackedInt32Array()
	var _query: int = 0

	## Lee la malla (en el hilo principal: viene del servidor de dibujo) y arma las celdas en otro hilo.
	func begin(mesh: Mesh) -> void:
		for s in mesh.get_surface_count():
			# Las primitivas (BoxMesh…) son siempre triángulos; de un ArrayMesh, solo las superficies de triángulos.
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays := mesh.surface_get_arrays(s)
			_source.append([arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX]])
		_start(mesh.get_aabb())

	## Lo mismo con las superficies (de triángulos) ya leídas.
	func begin_with(surfaces: Array, box: AABB) -> void:
		for arrays: Array in surfaces:
			_source.append([arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX]])
		_start(box)

	func _start(box: AABB) -> void:
		_box = box
		_task = WorkerThreadPool.add_task(_build, true, "chapa visible")

	## ¿Terminó el otro hilo? (sin esperar)
	func poll() -> bool:
		if not ready and WorkerThreadPool.is_task_completed(_task):
			finish()
		return ready

	## Espera a que esté lista.
	func finish() -> void:
		if ready:
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		ready = true
		VehicleVisibleSurface.grids_built += 1
		for lists in _gone:
			erase(lists)
		_gone.clear()

	## Quita los triángulos `lists` (por superficie): quedan en un punto y ningún segmento los cruza.
	func erase(lists: Array) -> void:
		if not ready:
			_gone.append(lists)
			return
		for s in mini(lists.size(), _first.size()):
			for t: int in lists[s]:
				var k := (_first[s] + t) * 3
				tris[k + 1] = tris[k]
				tris[k + 2] = tris[k]

	func _build() -> void:
		for pair in _source:
			var verts: PackedVector3Array = pair[0]
			var index: Variant = pair[1]
			_first.append(tris.size() / 3)
			if index != null and not (index as PackedInt32Array).is_empty():
				for i in (index as PackedInt32Array):
					tris.append(verts[i])
			else:
				tris.append_array(verts)
		_source.clear()
		origin = _box.position - Vector3.ONE * CELL_M
		var lists: Dictionary = {}
		var count := tris.size() / 3
		for t in count:
			var a := tris[t * 3]
			var b := tris[t * 3 + 1]
			var c := tris[t * 3 + 2]
			var lo := _cell(a.min(b).min(c))
			var hi := _cell(a.max(b).max(c))
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1):
					for z in range(lo.z, hi.z + 1):
						var key := x + y * KEY_SPAN + z * KEY_SPAN * KEY_SPAN
						if not lists.has(key):
							lists[key] = []
						(lists[key] as Array).append(t)
		# Los Packed*Array se copian al leerlos del diccionario: se arma con Array y se pasa al final.
		for key: int in lists:
			cells[key] = PackedInt32Array(lists[key] as Array)
		_stamp.resize(count)
		_stamp.fill(-1)

	func _cell(p: Vector3) -> Vector3i:
		var q := (p - origin) / CELL_M
		return Vector3i(clampi(floori(q.x), 0, KEY_SPAN - 1), clampi(floori(q.y), 0, KEY_SPAN - 1),
			clampi(floori(q.z), 0, KEY_SPAN - 1))

	## Cruces del segmento `a`→`b` (espacio de la malla): [t (0–1), punto, normal del triángulo] por cada uno.
	func crossings(a: Vector3, b: Vector3, out: Array) -> void:
		_query += 1
		var length := a.distance_to(b)
		# Recorre exactamente las celdas que cruza el segmento (DDA 3D, Amanatides–Woo).
		var ga := (a - origin) / CELL_M
		var gb := (b - origin) / CELL_M
		var d := gb - ga
		var cell := Vector3i(floori(ga.x), floori(ga.y), floori(ga.z))
		var last := Vector3i(floori(gb.x), floori(gb.y), floori(gb.z))
		var step := Vector3i(signi(int(signf(d.x))), signi(int(signf(d.y))), signi(int(signf(d.z))))
		var t_max := Vector3(_first_t(ga.x, d.x), _first_t(ga.y, d.y), _first_t(ga.z, d.z))
		var t_delta := Vector3(1.0 / absf(d.x) if d.x != 0.0 else INF, 1.0 / absf(d.y) if d.y != 0.0 else INF,
			1.0 / absf(d.z) if d.z != 0.0 else INF)
		var guard := absi(last.x - cell.x) + absi(last.y - cell.y) + absi(last.z - cell.z) + 2
		while guard > 0:
			guard -= 1
			_test_cell(cell, a, b, length, out)
			if cell == last:
				break
			if t_max.x < t_max.y and t_max.x < t_max.z:
				cell.x += step.x
				t_max.x += t_delta.x
			elif t_max.y < t_max.z:
				cell.y += step.y
				t_max.y += t_delta.y
			else:
				cell.z += step.z
				t_max.z += t_delta.z

	## Fracción del segmento hasta el primer borde de celda en un eje.
	static func _first_t(g: float, d: float) -> float:
		if d > 0.0:
			return (floorf(g) + 1.0 - g) / d
		if d < 0.0:
			return (g - floorf(g)) / -d
		return INF

	func _test_cell(c: Vector3i, a: Vector3, b: Vector3, length: float, out: Array) -> void:
		if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= KEY_SPAN or c.y >= KEY_SPAN or c.z >= KEY_SPAN:
			return
		var key := c.x + c.y * KEY_SPAN + c.z * KEY_SPAN * KEY_SPAN
		if not cells.has(key):
			return
		for t: int in (cells[key] as PackedInt32Array):
			if _stamp[t] == _query:
				continue
			_stamp[t] = _query
			var p0 := tris[t * 3]
			var p1 := tris[t * 3 + 1]
			var p2 := tris[t * 3 + 2]
			var hit: Variant = Geometry3D.segment_intersects_triangle(a, b, p0, p1, p2)
			if hit == null:
				continue
			var n := (p1 - p0).cross(p2 - p0)
			if n.length_squared() < 1e-12:
				continue
			out.append([(hit as Vector3).distance_to(a) / maxf(length, 1e-6), hit, n.normalized()])


## Hay algo dibujado donde buscar.
func has_meshes() -> bool:
	return not _meshes.is_empty() or not _tracks.is_empty()


## Rejillas por recurso de malla (se comparten entre vehículos).
static var _grids: Dictionary = {}
## Superficies por vehículo.
static var _by_vehicle: Dictionary = {}

## Rejillas armadas en total (pruebas y medida).
static var grids_built: int = 0
## Rejillas por armar de a poco (warm_step), por id del recurso de malla.
static var _warm: Array[int] = []

var vehicle: Node3D
var turret: Node3D
var _meshes: Array[MeshInstance3D] = []
## Mallas del blindaje añadido y mallas de la torreta (malla → true).
var _in_kit: Dictionary = {}
var _on_turret: Dictionary = {}
## Esfera de cada malla en su espacio: centro en `normal`, radio al cuadrado en `d`.
var _balls: Dictionary = {}
var _tracks: Array[MultiMeshInstance3D] = []
## Rejilla en uso por malla dibujada (id del MeshInstance3D): si le cambian la malla (VehiclePartVisuals la copia sin
## las piezas rotas), se sigue usando esta hasta que la nueva quede armada de a poco.
var _in_use: Dictionary = {}


## La superficie visible de `vehicle` (se arma una vez por vehículo).
static func of(vehicle: Node3D) -> VehicleVisibleSurface:
	if vehicle == null or not is_instance_valid(vehicle):
		return null
	var key := vehicle.get_instance_id()
	var surface: VehicleVisibleSurface = _by_vehicle.get(key)
	if surface == null or not surface._valid():
		# Se olvidan las de vehículos que ya no están (nueva superficie: pasa pocas veces).
		for k: int in _by_vehicle.keys():
			if not (_by_vehicle[k] as VehicleVisibleSurface)._valid():
				_by_vehicle.erase(k)
		surface = VehicleVisibleSurface.new()
		surface._collect(vehicle)
		_by_vehicle[key] = surface
	return surface


func _valid() -> bool:
	return is_instance_valid(vehicle) and (_meshes.is_empty() or is_instance_valid(_meshes[0]))


func _collect(v: Node3D) -> void:
	vehicle = v
	turret = v.get("turret_node") as Node3D if "turret_node" in v else null
	var model := v.get_node_or_null(^"Model") as Node3D
	if model == null:
		model = v.get_node_or_null(^"ProvisionalModel") as Node3D
	if model != null:
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var m := node as MeshInstance3D
			if m.mesh != null and not (m.is_in_group(VehicleArmorKit.GROUP) and String(m.name).begins_with(VehicleArmorKit.OPEN_PREFIX)):
				_meshes.append(m)
				if m.is_in_group(VehicleArmorKit.GROUP):
					_in_kit[m] = true
				if turret != null and (m == turret or turret.is_ancestor_of(m)):
					_on_turret[m] = true
		if model is MeshInstance3D and (model as MeshInstance3D).mesh != null:
			_meshes.append(model as MeshInstance3D)
	for track_name in TRACK_NODES:
		var track := v.get_node_or_null(NodePath(String(track_name))) as MultiMeshInstance3D
		if track != null and track.multimesh != null and track.multimesh.mesh != null:
			_tracks.append(track)


## La rejilla de `mesh`, lista para consultar (si no estaba, o estaba a medias, se termina ahora).
static func _grid(mesh: Mesh) -> MeshGrid:
	var grid := _grid_started(mesh)
	grid.finish()
	return grid


static func _grid_started(mesh: Mesh) -> MeshGrid:
	var key := mesh.get_instance_id()
	var grid: MeshGrid = _grids.get(key)
	if grid == null:
		grid = MeshGrid.new()
		grid.begin(mesh)
		_grids[key] = grid
	return grid


## JUG-318: malla nueva de un vehículo (sin sus piezas rotas) con sus superficies ya leídas.
static func add_mesh(mesh: Mesh, surfaces: Array) -> void:
	var key := mesh.get_instance_id()
	var grid := MeshGrid.new()
	grid.begin_with(surfaces, mesh.get_aabb())
	_grids[key] = grid
	_warm.append(key)


## JUG-318: se rompió otra pieza de esa malla.
static func erase_triangles(mesh: Mesh, lists: Array) -> void:
	var grid: MeshGrid = _grids.get(mesh.get_instance_id())
	if grid != null:
		grid.erase(lists)


## La rejilla de la malla de `m`. Si la malla cambió y la nueva no está armada, la anterior (y la nueva a la cola).
func _grid_for(m: MeshInstance3D) -> MeshGrid:
	var key := m.mesh.get_instance_id()
	var grid: MeshGrid = _grids.get(key)
	if grid != null and grid.poll():
		_in_use[m.get_instance_id()] = grid
		return grid
	var old: MeshGrid = _in_use.get(m.get_instance_id())
	if old != null:
		if not _warm.has(key):
			_grid_started(m.mesh)
			_warm.append(key)
		old.finish()
		return old
	grid = _grid(m.mesh)
	_in_use[m.get_instance_id()] = grid
	return grid


## Deja para armar de a poco (warm_step) las rejillas de las mallas de este vehículo: así el primer impacto no se
## lleva el armado (~17 ms el casco del Bradley).
func queue_warm() -> void:
	var meshes: Array[Mesh] = []
	for m in _meshes:
		if is_instance_valid(m) and m.mesh != null:
			meshes.append(m.mesh)
			# Si la malla cambia antes del primer impacto, vale la original hasta que la nueva esté armada.
			_in_use[m.get_instance_id()] = _grid_started(m.mesh)
	for track in _tracks:
		meshes.append(track.multimesh.mesh)
	if vehicle is TrackedVehicle and (vehicle as TrackedVehicle).tire_visuals != null:
		meshes.append_array((vehicle as TrackedVehicle).tire_visuals.spare_meshes())
	for mesh in meshes:
		var key := mesh.get_instance_id()
		if _warm.has(key) or (_grids.has(key) and (_grids[key] as MeshGrid).ready):
			continue
		_grid_started(mesh)
		_warm.append(key)


## Da por listas las que terminó el otro hilo. Devuelve si quedan.
static func warm_step() -> bool:
	for i in range(_warm.size() - 1, -1, -1):
		var grid: MeshGrid = _grids.get(_warm[i])
		if grid == null or grid.poll():
			_warm.remove_at(i)
	return not _warm.is_empty()


## Espera a las que se están armando (al salir de la escena).
static func finish_warm() -> void:
	for grid: MeshGrid in _grids.values():
		grid.finish()
	_warm.clear()


## Todos los cruces del segmento `from`→`to` (mundo) con la chapa visible, ordenados desde `from`. Cada uno:
## {"position", "normal" (mundo, hacia `from`), "t" (m desde `from`), "turret" (es de la torreta)}.
## JUG-336: con `with_kit` false, sin el blindaje añadido.
func crossings(from: Vector3, to: Vector3, with_kit: bool = true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var segment := AABB(from, Vector3.ZERO).expand(to).grow(0.05)
	var dir := (to - from).normalized()
	var length := from.distance_to(to)
	for m in _meshes:
		if not is_instance_valid(m):
			continue
		var xf := m.global_transform
		# JUG-338: primero la esfera de la malla contra el segmento (lo más barato; las mallas del modelo van sin escala).
		# Se guarda por malla: al romperse una pieza la caja solo se achica o se dobla un poco (la holgura alcanza).
		var ball: Variant = _balls.get(m)
		if ball == null:
			var whole := m.get_aabb()
			var middle := whole.get_center()
			var reach := whole.size.length() * 0.5 * MESH_SCALE_MARGIN + 0.05
			ball = Plane(middle.x, middle.y, middle.z, reach * reach) if m.mesh != null else Plane(0.0, 0.0, 0.0, 1.0)
			_balls[m] = ball
		var center := xf * (ball as Plane).normal
		var near := from + dir * clampf((center - from).dot(dir), 0.0, length)
		if near.distance_squared_to(center) > (ball as Plane).d:
			continue
		# JUG-315: una pieza arrancada entera se queda sin malla.
		if m.mesh == null or (not with_kit and _in_kit.has(m)):
			continue
		var bounds := m.get_aabb()
		# JUG-336: en el espacio de la malla la caja es justa y el segmento no se agranda: se descartan casi todas.
		var inv := xf.affine_inverse()
		var a := inv * from
		var b := inv * to
		var box := bounds.grow(0.02)
		if (not box.has_point(a) and box.intersects_segment(a, b) == null) or not m.is_visible_in_tree():
			continue
		var found: Array = []
		_grid_for(m).crossings(a, b, found)
		for f: Array in found:
			var c := _crossing(xf * (f[1] as Vector3), xf.basis * (f[2] as Vector3), from, dir, _on_turret.has(m))
			c["kit"] = _in_kit.has(m)
			result.append(c)
	for track in _tracks:
		if not track.is_visible_in_tree():
			continue
		var mm := track.multimesh
		var txf := track.global_transform
		# Descarte rápido por la caja de toda la oruga (los eslabones se recorren uno por uno).
		if not (txf * mm.get_aabb()).grow(LINK_REACH_M).intersects(segment):
			continue
		var grid := _grid(mm.mesh)
		var count := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in count:
			# JUG-318: de la cinta, no de la MultiMesh: pedírsela esperaba a la placa de video (4 ms la primera vez).
			var xf := txf * ((track as TrackBelt).link_transform(i) if track is TrackBelt else mm.get_instance_transform(i))
			var closest := Geometry3D.get_closest_point_to_segment(xf.origin, from, to)
			if closest.distance_squared_to(xf.origin) > LINK_REACH_M * LINK_REACH_M:
				continue
			var inv := xf.affine_inverse()
			var found: Array = []
			grid.crossings(inv * from, inv * to, found)
			for f: Array in found:
				result.append(_crossing(xf * (f[1] as Vector3), xf.basis * (f[2] as Vector3), from, dir, false))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	for r in result:
		r["t"] = minf(float(r["t"]), length)
	return result


static func _crossing(p: Vector3, n: Vector3, from: Vector3, dir: Vector3, on_turret: bool) -> Dictionary:
	var normal := n.normalized()
	if normal.dot(dir) > 0.0:
		normal = -normal
	return {"position": p, "normal": normal, "t": (p - from).dot(dir), "turret": on_turret}


## El punto de la chapa visible más cercano a `point` (mundo) sobre la recta de `axis` (mundo; la normal de la
## chapa hacia adentro, o el tiro), buscando `out_m` m hacia afuera (hacia `-axis`) y `in_m` m hacia adentro. Vacío si no hay chapa en ese tramo.
func snap(point: Vector3, axis: Vector3, out_m: float, in_m: float) -> Dictionary:
	var d := axis.normalized()
	var from := point - d * out_m
	var best: Dictionary = {}
	var best_off := INF
	for c in crossings(from, point + d * in_m):
		var off := absf(float(c["t"]) - out_m)
		if off < best_off:
			best_off = off
			best = c
	return best
