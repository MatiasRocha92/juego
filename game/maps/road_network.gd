class_name RoadNetwork
extends Node3D

## JUG-145/146/147 (WB-6, D339/D340/D341): los caminos del mapa en la escena (creador y partida).
## - Cada camino: tramos de RoadBuilder.SEGMENT_M m, cada uno con su malla, su material (road.gdshader) y,
##   en la partida, su colisión en la capa del mundo (los soldados pisan la carpeta; la navegación la lee).
## - Cruces: el camino con más prioridad (asfalto antes que tierra, después el más ancho, después el de ID
##   menor) queda entero; el otro se corta debajo y se hunde un poco. La línea central de los dos se corta
##   en el cruce (`junctions` del material).
## - `preview`: camino a medio trazar del creador (sin colisión).
## - Daños, Vector4 (x, z, radio, tipo):
##   - `damage_at(punto, radio)` (cráter de CraterService, KIND_HOLE): rompe la carpeta: hueco con la forma
##     del cráter, paredes del corte, placas rotas, grietas y trozos sueltos alrededor.
##   - `scar_at(punto, radio)` (KIND_SCAR): granada o explosión cerca del suelo que no rompe el asfalto:
##     bache, grietas, hollín y unas esquirlas. `resists` le dice a CraterService que no haga cráter
##     debajo de la carpeta entera si la carga no llega a BREAK_CHARGE_KG.
##   Los daños se guardan con el campo (capture/restore).
## - Trozos sueltos: MultiMesh y, en la partida, colisión (losas bajas de bordes inclinados: se pisan y
##   frenan balas; muy bajas para cubrirse).
## - JUG-175 (D386): las trincheras trazadas con la herramienta de caminos (MapData.Road.KIND_TRENCH) no son
##   carpeta: en el creador se dibujan como banda de tierra (TrenchBand), sin cruces ni uniones con los
##   caminos; en la partida no se construyen aquí (las cava TrenchService).
## Solo dibujo y colisión: los datos son MapData.roads.

const SHADER: Shader = preload("res://game/maps/road.gdshader")
const WORLD_LAYER: int = 1
const ASPHALT_TEXTURE: String = "proc_asphalt"
const DIRT_TEXTURE: String = "proc_dirt_road"
## JUG-148: banquina por defecto, pasto de la banquina y metros por repetición de las descargadas.
const SHOULDER_TEXTURE: String = "proc_dirt_road"
## JUG-149: hasta dónde se ven el pasto y las piedras de las banquinas (como el pasto del terreno).
const SCATTER_DISTANCE: float = 140.0
const GRASS_TEXTURE: String = "proc_grass"
const DOWNLOADED_TILE_M: float = 3.0
## Trozos de asfalto sueltos por cada metro de radio del cráter, y esquirlas por metro de una marca.
const CHUNKS_PER_M: float = 7.0
const CHIPS_PER_M: float = 5.0
## Impactos con grietas por tramo, y cruces por tramo.
const MAX_DAMAGE: int = 32
const MAX_JUNCTIONS: int = 8
## Carga (kg) desde la que una explosión sobre el asfalto entero lo rompe.
const BREAK_CHARGE_KG: float = 0.3
## Hasta esta altura sobre el camino, una explosión sin cráter deja marca.
const SCAR_HEIGHT: float = 2.5
## Pendiente de los costados de los trozos (tangente): se pisan sin trabarse.
const CHUNK_SLOPE: float = 0.7

var map: MapData
## JUG-146: terreno del que leer la máscara de cráteres (quemado y tierra encima del asfalto).
var terrain: MapTerrain
## Con colisión (partida) o sin ella (creador).
var with_collision: bool = false
## Daños: (x, z, radio, tipo). `build` los borra; `restore_field` los pone.
var damages: Array[Vector4] = []
var _nodes: Dictionary = {}
## road_id -> IDs de los caminos con los que se cruzaba en su última construcción.
var _crossings: Dictionary = {}
## road_id -> Array de Vector3 (x, z, radio) de cada tramo, de su última construcción entera.
var _segments: Dictionary = {}
## road_id -> [hash de los puntos, RoadPath.Samples cada 1 m].
var _curves: Dictionary = {}
## JUG-191 (D428): lo que solo depende del trazado de los caminos (quién se cruza con quién, la huella de los que
## mandan y los cruces), guardado por camino mientras ningún camino cambie de forma. Antes se recalculaba en cada
## explosión sobre un camino: 40–135 ms de los 140–330 ms del tirón.
var _layout_cache: Dictionary = {}
var _layout_signature: int = 0
var _preview: MeshInstance3D
## JUG-325: arma la vista previa en otro hilo; `_preview_hides`: el camino de verdad que tapa (al arrastrarlo).
var _preview_job := LatestJob.new()
var _preview_hides: String = ""
var _chunks: MultiMeshInstance3D
var _chunk_body: Node3D
var _shared_materials: Dictionary = {}
## JUG-149: malla y material de las matas (los del pasto del terreno) y de las piedras sueltas.
var _grass_mesh: ArrayMesh
var _grass_material: ShaderMaterial
var _stone_mesh: ArrayMesh
## JUG-149: pasto y piedras de banquina por armar (al soltar un camino o tras un cráter): se arman en los
## cuadros siguientes, SCATTER_BUDGET_MS por cuadro como mucho. Al cargar el mapa, enseguida.
var _scatter_queue: Array[Dictionary] = []
## JUG-191 (D428): en la partida, los tramos que rompe una explosión se arman en otro hilo y se aplican
## DAMAGE_DELAY_FRAMES cuadros de física después (si el hilo no terminó, se espera ahí): siempre el mismo cuadro,
## así la partida se repite igual. Las pruebas lo apagan (lo miden en el mismo cuadro).
static var async_damage: bool = true
const DAMAGE_DELAY_FRAMES: int = 6
## [{task, road_id, only, near, result: Array (el Result), due: int, rect: Rect2}]
var _damage_jobs: Array[Dictionary] = []
const SCATTER_BUDGET_MS: float = 3.0
var _chunk_unit: ArrayMesh
var _surface: Dictionary = {}
## JUG-162 (D359): uniones (RoadJoins) y sus parches.
var joins: Array[RoadJoins.Join] = []
var _joins_node: Node3D
## JUG-163: road_id -> forma (_shape_key) en su última construcción entera.
var _built_shape: Dictionary = {}
## JUG-186: estado completo (hash de Road.to_dict) con que se armó entero cada camino: rebuild_changed rehace
## solo los que cambiaron desde entonces.
var _built_state: Dictionary = {}
## JUG-176 (D390): en el creador, recortes del terreno de las trincheras (los de la partida) y aviso al cambiar.
var trench_cutouts: Array[Dictionary] = []
signal trench_cutouts_changed
var _trench_root: Node3D
var _trenches_queued: bool = false
## Trincheras armadas en el creador (copias sin estado, como las de la partida al empezar).
var editor_trenches: Array[Trench] = []
## JUG-188 (D423): malla de cada trinchera del creador por su clave (trazado, tiras quitadas, vecinas y casas cerca):
## una trinchera que no cambió no se vuelve a armar.
var _trench_views: Dictionary = {}
## Trabajos en otro hilo: [{task, key, name, result}].
var _trench_jobs: Array[Dictionary] = []
## JUG-188: por trazado de trinchera, {cells, sig, gone}: las tiras que esquivan obstáculos, que se recalculan solo si
## cambió algún obstáculo en las casillas que toca.
var _blocked_cache: Dictionary = {}
var _polyline_cache: Dictionary = {}
var _pieces_key: int = 0
var _line_cache: Dictionary = {}


func build(map_data: MapData, collision: bool = false) -> void:
	map = map_data
	with_collision = collision
	damages.clear()
	for child in get_children():
		child.queue_free()
	_nodes.clear()
	_crossings.clear()
	_segments.clear()
	_built_state.clear()
	_preview = null
	_preview_job.cancel()
	_preview_hides = ""
	_chunks = null
	_chunk_body = null
	_chunk_groups.clear()
	_joins_node = null
	_trench_root = null
	_drop_scatter()
	_find_joins()
	for road in map.roads:
		_rebuild_one(road.road_id, [], false, false)
	_rebuild_chunks()
	_build_join_meshes()
	queue_trenches()
	# JUG-318: el primer hueco en el asfalto cargaba aquí su textura (20 ms en plena explosión).
	if with_collision and map.roads.any(func(road: MapData.Road) -> bool: return road.kind == MapData.Road.KIND_ASPHALT):
		_chunk_mesh()


func _process(_delta: float) -> void:
	if not _trench_jobs.is_empty() or not _pending_wanted.is_empty():
		_collect_trench_jobs(false)
	_show_preview(_preview_job.collect())
	if _scatter_queue.is_empty():
		if _trench_jobs.is_empty() and not _preview_job.is_busy():
			set_process(false)
		return
	var start := Time.get_ticks_usec()
	while not _scatter_queue.is_empty() and (Time.get_ticks_usec() - start) < SCATTER_BUDGET_MS * 1000.0:
		_run_scatter(_scatter_queue.pop_front())


## Arma ya todo el pasto y las piedras pendientes (pruebas, capturas).
func flush_scatter() -> void:
	while not _scatter_queue.is_empty():
		_run_scatter(_scatter_queue.pop_front())


func pending_scatter() -> int:
	return _scatter_queue.size()


func _exit_tree() -> void:
	_drop_scatter()
	_preview_job.cancel()
	_preview_job.finish()
	for job in _damage_jobs:
		if job.has("task"):
			WorkerThreadPool.wait_for_task_completion(job["task"])
	_damage_jobs.clear()
	for job in _trench_jobs:
		WorkerThreadPool.wait_for_task_completion(job["task"])
	_trench_jobs.clear()


## Descarta lo pendiente. Cada trabajo guarda su tramo y el tramo guarda el trabajo: hay que cortar ese
## ciclo para que se liberen.
func _drop_scatter() -> void:
	for job in _scatter_queue:
		(job["segment"] as RoadBuilder.Segment).scatter_jobs.clear()
	_scatter_queue.clear()


func _run_scatter(job: Dictionary) -> void:
	var segment: RoadBuilder.Segment = job["segment"]
	var node: Variant = job["mesh"]
	var mesh := node as MeshInstance3D if is_instance_valid(node) else null
	var road := map.find_road(str(job["road_id"])) if map != null else null
	if mesh == null or mesh.is_queued_for_deletion() or road == null:
		segment.scatter_jobs.clear()
		return
	for work: Callable in segment.scatter_jobs:
		work.call()
	segment.scatter_jobs.clear()
	_add_scatter(mesh, road, segment, job["near"])


## Rehace un camino (o lo quita si ya no está en el mapa) y los que se cruzan con él (antes o ahora).
## `draft`: malla liviana (el creador mientras se arrastra un punto).
func rebuild(road_id: String, draft: bool = false) -> void:
	var touched: Dictionary = {road_id: true}
	for id: String in _crossings.get(road_id, []):
		touched[id] = true
	var road := map.find_road(road_id) if map != null else null
	if road != null:
		for other in _overlapping(road):
			touched[other.road_id] = true
	# JUG-162: los que se unían o se unen ahora en T también cambian de corte.
	_find_joins()
	for join in joins:
		if join.through.road_id == road_id or join.joining.road_id == road_id:
			touched[join.through.road_id] = true
			touched[join.joining.road_id] = true
	for id: String in touched:
		_rebuild_one(id, [], draft)
	_build_join_meshes()


## JUG-163: cambió el terreno en `rect` (planta): rehace solo los tramos de los caminos que lo pisan (y
## sus puentes) y los parches de las uniones. Un camino cuya forma cambió desde su última construcción
## entera se rehace entero.
## JUG-325: `zones`: las partes de `rect` que cambiaron de verdad (vacío: todo).
func refresh_ground(rect: Rect2, zones: Array[Rect2] = []) -> void:
	if map == null:
		return
	for trench in editor_trenches:
		var box := Rect2(Vector2(trench.points[0].x, trench.points[0].z), Vector2.ZERO)
		for point in trench.points:
			box = box.expand(Vector2(point.x, point.z))
		if box.grow(trench.half_top() + Trench.BERM_WIDTH + 0.5).intersects(rect):
			queue_trenches()
			break
	var whole: Array[String] = []
	var any := false
	for road in map.roads:
		if road.points.size() < 2 or not bounds_of(road).intersects(rect):
			continue
		any = true
		if str(_built_shape.get(road.road_id, "")) != _shape_key(road) or not _segments.has(road.road_id):
			whole.append(road.road_id)
			continue
		var only: Array[int] = []
		var info: Array = _segments[road.road_id]
		for k in info.size():
			var s: Vector3 = info[k]
			if not is_finite(s.x):
				continue
			var reach := s.z + 1.5
			var at := Vector2(s.x, s.y)
			if rect.grow(reach).has_point(at) and (zones.is_empty() or zones.any(func(zone: Rect2) -> bool: return zone.grow(reach).has_point(at))):
				only.append(k)
		if not only.is_empty():
			_rebuild_one(road.road_id, only)
	if not whole.is_empty():
		rebuild_many(whole)
	elif any:
		_build_join_meshes(rect)


## Lo que cambia la malla de un camino además del terreno de abajo.
static func _shape_key(road: MapData.Road) -> String:
	return str(hash([road.points, road.width, road.kind, road.shoulder, road.surface, road.shoulder_texture, road.bridges]))


## JUG-163: rehace varios caminos de una vez: cada camino (y los que se cruzan con ellos) una sola vez y
## las uniones al final (no una vez por camino).
func rebuild_many(road_ids: Array[String]) -> void:
	if road_ids.is_empty():
		return
	if road_ids.size() == 1:
		rebuild(road_ids[0])
		return
	var touched := {}
	for road_id in road_ids:
		touched[road_id] = true
		for other: String in _crossings.get(road_id, []):
			touched[other] = true
		var road := map.find_road(road_id) if map != null else null
		if road != null:
			for other in _overlapping(road):
				touched[other.road_id] = true
	_find_joins()
	for join in joins:
		if touched.has(join.through.road_id) or touched.has(join.joining.road_id):
			touched[join.through.road_id] = true
			touched[join.joining.road_id] = true
	for road_id: String in touched:
		_rebuild_one(road_id)
	_build_join_meshes()


## JUG-186: rehace solo los caminos que cambiaron desde que se armaron (y los que se cruzan o unen con
## ellos), y quita los que ya no están: deshacer o rehacer un objeto ya no rehace todos los caminos.
## Devuelve cuántos cambiaron.
func rebuild_changed() -> int:
	if map == null:
		return 0
	var changed: Array[String] = []
	var present := {}
	for road in map.roads:
		present[road.road_id] = true
		if not _built_state.has(road.road_id) or int(_built_state[road.road_id]) != hash(road.to_dict()):
			changed.append(road.road_id)
	for id: String in _nodes.keys():
		if not present.has(id):
			changed.append(id)
	for id: String in _built_state.keys():
		if not present.has(id) and not changed.has(id):
			changed.append(id)
	if not changed.is_empty():
		rebuild_many(changed)
	return changed.size()


func rebuild_all() -> void:
	if map == null:
		return
	_find_joins()
	for id: String in _nodes.keys():
		if map.find_road(id) == null:
			_rebuild_one(id)
	for road in map.roads:
		_rebuild_one(road.road_id)
	_build_join_meshes()


## JUG-176 (D390): rehace las trincheras del creador en el próximo cuadro (una vez aunque se pida varias).
func queue_trenches() -> void:
	if with_collision or _trenches_queued:
		return
	_trenches_queued = true
	_rebuild_trenches.call_deferred(false)


## JUG-176 (D390): en el creador, las trincheras como quedan al probar el mapa: las trazadas con la
## herramienta de caminos y los pozos, unidas (TrenchService.join_pieces), cavadas y con la misma superficie
## (TrenchShape); el terreno se recorta con `trench_cutouts` (quien lo dibuja escucha trench_cutouts_changed).
## Sin colisión ni estado. JUG-188 (D423): solo se arman las que cambiaron (por su clave); al llamarla
## directamente (pruebas) se arman ya; desde la cola (cada edición), en otro hilo, y la malla vieja queda hasta
## que llega la nueva.
func rebuild_trenches() -> void:
	_rebuild_trenches(true)


func _rebuild_trenches(wait: bool) -> void:
	_trenches_queued = false
	if with_collision or map == null or not is_inside_tree():
		return
	if _trench_root == null or not is_instance_valid(_trench_root):
		_trench_root = Node3D.new()
		_trench_root.name = "_Trenches"
		add_child(_trench_root)
	var pieces: Array[Dictionary] = []
	var lines := {}
	var signature: Array = []
	for road in map.roads:
		if road.is_trench() and road.points.size() >= 2:
			# JUG-188: la curva de cada trinchera, guardada por sus puntos (no cambia si no se tocó).
			var line_key := str(road.points)
			var line: PackedVector3Array = _polyline_cache.get(line_key, PackedVector3Array())
			if line.is_empty():
				line = TrenchBand.polyline(road.points)
			lines[line_key] = line
			pieces.append({"line": line, "ramp_start": Trench.RAMP, "ramp_end": Trench.RAMP, "join": true,
				"width": road.trench_floor_width(), "depth": road.trench_depth, "style": road.trench_style, "braced": road.trench_braced})
			signature.append([line_key, road.trench_floor_width(), road.trench_depth, road.trench_style, road.trench_braced])
	for item in map.objects:
		if MapObjectBuilder.TRENCH_SHAPES.has(item.definition_id):
			var ramps := MapObjectBuilder.trench_ramps(item)
			pieces.append({"line": MapObjectBuilder.trench_ends(item), "ramp_start": ramps.x, "ramp_end": ramps.y, "join": false})
			signature.append([item.definition_id, item.x, item.z, item.yaw_degrees, ramps])
	# JUG-186: sin trincheras ni pozos no hay nada que armar (antes se armaban igual los obstáculos de todo
	# el mapa: 11 ms con 1000 objetos en cada cambio).
	if pieces.is_empty():
		editor_trenches.clear()
		_drop_trench_views({})
		_pending_wanted = {}
		if not trench_cutouts.is_empty():
			trench_cutouts.clear()
			trench_cutouts_changed.emit()
		return
	# JUG-188 (D423): mismas trincheras y mismas casas que la última vez (se colocó o movió otro objeto): solo se
	# mira si cambió algún obstáculo en las casillas de cada trinchera; si no, no se toca nada.
	var houses := MapObjectBuilder.cutouts(map)
	signature.append(str(houses))
	var pieces_key := hash(signature)
	if not wait and pieces_key == _pieces_key and not editor_trenches.is_empty():
		var near := TrenchObstacles.build(map)
		var changed := false
		for trench in editor_trenches:
			var cached: Dictionary = _blocked_cache.get(trench.get_meta(&"obstacle_base", ""), {})
			if cached.is_empty():
				continue
			var sig := near.signature_of(cached["cells"])
			if sig == int(cached["sig"]):
				continue
			trench.gone.fill(0)
			trench.dig_all()
			near.clear_blocked(trench)
			cached["sig"] = sig
			cached["gone"] = trench.gone.duplicate()
			changed = true
		if changed:
			_finish_trench_rebuild(wait, houses)
		return
	_pieces_key = pieces_key
	editor_trenches.clear()
	var serial := 0
	# JUG-179 (D403): como en la partida, sin tiras bajo casas, caminos, árboles, muros ni vallas.
	_polyline_cache = lines
	var obstacles := TrenchObstacles.build(map)
	var used_cache := {}
	for joined in TrenchService.join_pieces(pieces):
		serial += 1
		var trench := Trench.create("ED-%d" % serial, TrenchStyle.route(joined["line"], int(joined["style"])))
		trench.style = int(joined["style"])
		if trench.segment_count() < 1:
			continue
		trench.ramp_start = float(joined["ramp_start"])
		trench.ramp_end = float(joined["ramp_end"])
		trench.width = clampf(float(joined.get("width", Trench.WIDTH)), Trench.MIN_WIDTH, Trench.MAX_WIDTH)
		trench.depth = clampf(float(joined.get("depth", Trench.DEPTH)), Trench.MIN_DEPTH, Trench.DEPTH)
		trench.author = true
		trench.dig_all()
		var base := "%s|%.3f|%.3f|%d" % [trench.points, trench.width, trench.depth, trench.style]
		var cached: Dictionary = _blocked_cache.get(base, {})
		if cached.is_empty():
			cached = {"cells": obstacles.cells_of_trench(trench), "sig": 0, "gone": PackedByteArray()}
		var sig := obstacles.signature_of(cached["cells"])
		if sig != int(cached["sig"]) or (cached["gone"] as PackedByteArray).size() != trench.section_count():
			obstacles.clear_blocked(trench)
			cached["sig"] = sig
			cached["gone"] = trench.gone.duplicate()
		else:
			trench.gone = (cached["gone"] as PackedByteArray).duplicate()
		used_cache[base] = cached
		trench.set_meta(&"obstacle_base", base)
		# JUG-320: ya reforzada.
		if bool(joined.get("braced", false)):
			for k in trench.section_count():
				trench.add_brace(k, 1.0)
		editor_trenches.append(trench)
	_blocked_cache = used_cache
	_finish_trench_rebuild(wait, houses)


## Recortes y mallas de `editor_trenches` (solo se arman las de clave nueva).
func _finish_trench_rebuild(wait: bool, houses: Array[Dictionary]) -> void:
	trench_cutouts.clear()
	for trench in editor_trenches:
		for index in TrenchChunk.count_of(trench):
			for cut: Dictionary in TrenchChunk.cuts_of(trench, index)["cut"]:
				trench_cutouts.append(cut)
	var keys := _trench_keys(editor_trenches, houses)
	# JUG-188: solo se guardan las líneas de las trincheras de ahora, en su revisión de ahora.
	var live := {}
	for trench in editor_trenches:
		var line_key := [trench.get_instance_id(), trench.revision, hash(trench.gone)]
		if _line_cache.has(line_key):
			live[line_key] = _line_cache[line_key]
	_line_cache = live
	var wanted := {}
	var ground: MapData = null
	for n in editor_trenches.size():
		var key: String = keys[n]
		wanted[key] = true
		if _trench_views.has(key) and is_instance_valid(_trench_views[key]):
			continue
		if _trench_jobs.any(func(job: Dictionary) -> bool: return job["key"] == key):
			continue
		# JUG-319: en un hilo, con copia del terreno (el pincel lo sigue cambiando).
		if ground == null:
			ground = map
			if not wait:
				ground = MapData.new()
				ground.size_m = map.size_m
				ground.heights = map.heights.duplicate()
		var context := TrenchShape.prepare(ground, editor_trenches[n], editor_trenches, houses, _line_cache)
		var result := {}
		var job := {"key": key, "name": editor_trenches[n].trench_id, "result": result, "task": -1}
		var material := TrenchService.trench_material(editor_trenches[n].style)
		if wait:
			result["mesh"] = TrenchShape.make_mesh(TrenchShape.build_prepared(context), material)
			_add_trench_view(job)
		else:
			# JUG-319: la malla también en el hilo.
			job["task"] = WorkerThreadPool.add_task(func() -> void:
				result["mesh"] = TrenchShape.make_mesh(TrenchShape.build_prepared(context), material))
			_trench_jobs.append(job)
	if wait:
		finish_trench_builds()
		_drop_trench_views(wanted)
	else:
		_pending_wanted = wanted
		set_process(true)
	trench_cutouts_changed.emit()


## Claves de las trincheras: su trazado y medidas, las tiras quitadas, y lo mismo de las vecinas que tocan su caja y
## las casas que la tocan (la forma de las uniones y el borde junto a una casa dependen de ellas).
func _trench_keys(list: Array[Trench], houses: Array[Dictionary]) -> PackedStringArray:
	var own := PackedStringArray()
	var boxes: Array[Rect2] = []
	for trench in list:
		own.append("%s|%s|%s|%.3f|%.3f|%.3f|%.3f|%d" % [trench.points, trench.gone, trench.dug, trench.ramp_start, trench.ramp_end,
			trench.width, trench.depth, trench.style])
		var box := Rect2(Vector2(trench.points[0].x, trench.points[0].z), Vector2.ZERO)
		for point in trench.points:
			box = box.expand(Vector2(point.x, point.z))
		boxes.append(box.grow(trench.half_top() + Trench.BERM_WIDTH + 2.0))
	var out := PackedStringArray()
	for n in list.size():
		var key := own[n]
		for m in list.size():
			if m != n and boxes[n].intersects(boxes[m]):
				key += "#" + own[m]
		for house in houses:
			var center: Vector2 = house["center"]
			var reach: float = (house["half"] as Vector2).length()
			if boxes[n].grow(reach).has_point(center):
				key += "@%s" % str(house)
		out.append(str(key.hash()) + ":" + str(key.length()))
	return out


var _pending_wanted: Dictionary = {}


func _add_trench_view(job: Dictionary) -> void:
	var result: Dictionary = job["result"]
	if result.is_empty():
		return
	var mesh: ArrayMesh = result.get("mesh")
	if mesh == null:
		return
	var view := MeshInstance3D.new()
	view.name = str(job["name"])
	view.mesh = mesh
	_trench_root.add_child(view, true)
	_trench_views[job["key"]] = view


## Quita las mallas cuyas claves ya no están en `wanted`.
func _drop_trench_views(wanted: Dictionary) -> void:
	for key: String in _trench_views.keys():
		if wanted.has(key):
			continue
		var view: Node = _trench_views[key]
		_trench_views.erase(key)
		if is_instance_valid(view):
			view.get_parent().remove_child(view)
			view.queue_free()


## Aplica las trincheras armadas en otro hilo (`wait`: espera las que falten).
func _collect_trench_jobs(wait: bool) -> void:
	var done: Array[Dictionary] = []
	for job in _trench_jobs:
		if not wait and not WorkerThreadPool.is_task_completed(job["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(job["task"])
		done.append(job)
	for job in done:
		_trench_jobs.erase(job)
		if _pending_wanted.has(job["key"]) and _trench_root != null and is_instance_valid(_trench_root):
			_add_trench_view(job)
	if _trench_jobs.is_empty() and not _pending_wanted.is_empty():
		_drop_trench_views(_pending_wanted)
		_pending_wanted = {}


## Espera y aplica las trincheras pendientes (pruebas, capturas, guardar).
func finish_trench_builds() -> void:
	_collect_trench_jobs(true)


func pending_trench_builds() -> int:
	return _trench_jobs.size()


## Mallas de las trincheras del creador.
func trench_views() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if _trench_root != null and is_instance_valid(_trench_root):
		for child in _trench_root.get_children():
			if child is MeshInstance3D and not child.is_queued_for_deletion():
				out.append(child)
	return out


## Camino a medio trazar (creador) con lo de `template` (tipo, ancho, texturas, banquina). Vacío o con
## menos de dos puntos: lo esconde.
## JUG-325 (D639): la malla se arma en otro hilo y se cambia al estar (un camino de 400 m costaba 14 ms por movimiento
## del ratón, y crecía con el largo).
func preview(template: MapData.Road, points: PackedVector2Array) -> void:
	_preview_hides = ""
	if points.size() < 2 or map == null:
		_preview_job.cancel()
		_clear_preview()
		if _preview != null:
			_preview.visible = false
		return
	var road := MapData.Road.new()
	road.assign(template)
	road.points = points
	if road.is_trench():
		_preview_job.cancel()
		_clear_preview()
		_preview.visible = true
		_preview.add_child(TrenchBand.build(map, points))
		return
	_request_preview(road)


## JUG-325: el camino `road_id` mientras se arrastra uno de sus puntos: su borrador tapa al de verdad, que queda
## escondido (con sus uniones) hasta el próximo `rebuild`. Los que se cruzan con él no se rehacen hasta soltar.
func preview_drag(road_id: String) -> void:
	var road := map.find_road(road_id) if map != null else null
	if road == null or road.points.size() < 2:
		return
	var draft := MapData.Road.new()
	draft.assign(road)
	draft.road_id = road_id
	_preview_hides = road_id
	_built_state.erase(road_id)
	_request_preview(draft)


## ¿Se está mostrando (o armando) el borrador de un camino que se arrastra?
func is_drag_previewing() -> bool:
	return not _preview_hides.is_empty()


## Espera y muestra la vista previa pendiente (pruebas, capturas).
func finish_preview() -> void:
	_show_preview(_preview_job.finish())


func _request_preview(road: MapData.Road) -> void:
	var ground := MapData.new()
	ground.size_m = map.size_m
	ground.heights = map.heights.duplicate()
	_preview_job.request(func() -> Array: return [road, RoadBuilder.build(ground, road, [], null, [], true)])
	set_process(true)


func _clear_preview() -> void:
	if _preview == null:
		_preview = MeshInstance3D.new()
		_preview.name = "Preview"
		_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_preview)
	for child in _preview.get_children():
		child.queue_free()


## `built`: [camino, RoadBuilder.Result] o null (nada nuevo).
func _show_preview(built: Variant) -> void:
	if built == null:
		return
	var road: MapData.Road = built[0]
	_clear_preview()
	_preview.visible = true
	for segment in (built[1] as RoadBuilder.Result).segments:
		var piece := MeshInstance3D.new()
		piece.mesh = segment.mesh
		_apply_materials(piece, road, segment, _shared_material(road))
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_preview.add_child(piece)
	if _preview_hides.is_empty():
		return
	var real: Node3D = _nodes.get(_preview_hides)
	if real != null:
		real.visible = false
	for k in joins.size():
		if _joins_node == null or not (joins[k].through.road_id == _preview_hides or joins[k].joining.road_id == _preview_hides):
			continue
		for part: String in ["Join%d" % k, "JoinShoulder%d" % k]:
			var piece := _joins_node.get_node_or_null(part) as Node3D
			if piece != null:
				piece.visible = false


## JUG-146: una explosión hizo un cráter de `radius` m en `point`: rompe los caminos que toca.
## Devuelve los IDs de los caminos dañados.
func damage_at(point: Vector3, radius: float) -> Array[String]:
	return _add_damage(Vector4(point.x, point.z, radius, RoadBuilder.KIND_HOLE), radius * 1.1)


## JUG-147: explosión sin cráter sobre un camino (granada sobre el asfalto, o en el aire cerca del suelo).
func scar_at(point: Vector3, radius: float) -> Array[String]:
	return _add_damage(Vector4(point.x, point.z, radius, RoadBuilder.KIND_SCAR), radius)


## JUG-147: la carpeta entera aguanta la explosión (no hay que hacer cráter debajo).
func resists(point: Vector3, definition: ExplosiveDefinition) -> bool:
	if definition == null or definition.charge_kg >= BREAK_CHARGE_KG:
		return false
	return on_intact_asphalt(point)


## JUG-147: CraterService no hizo cráter (la carpeta aguantó, o la explosión fue en el aire): marca.
func on_blast_without_crater(origin: Vector3, definition: ExplosiveDefinition) -> void:
	if definition == null or map == null:
		return
	var above := origin.y - surface_height(Vector2(origin.x, origin.z))
	if above > SCAR_HEIGHT or not _on_road_kind(Vector2(origin.x, origin.z), MapData.Road.KIND_ASPHALT, 0.3):
		return
	var radius := maxf(0.45, maxf(definition.crater_radius, 0.6) * 1.2) * (1.0 - clampf(above / SCAR_HEIGHT, 0.0, 0.7))
	scar_at(origin, radius)


## En el asfalto y fuera de los huecos.
func on_intact_asphalt(point: Vector3) -> bool:
	var p := Vector2(point.x, point.z)
	if not _on_road_kind(p, MapData.Road.KIND_ASPHALT, 0.0):
		return false
	for d in damages:
		if d.w >= 0.5 and p.distance_to(Vector2(d.x, d.y)) < d.z * RoadBuilder.HOLE_FACTOR:
			return false
	return true


## Altura de lo que se pisa en (x, z): la carpeta si hay camino entero, si no el terreno.
func surface_height(p: Vector2) -> float:
	var ground := map.height_at(Vector3(p.x, 0.0, p.y))
	for road in map.roads:
		if road.is_trench():
			continue
		# JUG-163: sobre un puente, el tablero.
		var deck := bridge_deck_at(road, p)
		if not is_nan(deck):
			return deck + _thickness(road)
		if _distance_to(road, p) < road.width * 0.5:
			var inside_hole := false
			for d in damages:
				if d.w >= 0.5 and p.distance_to(Vector2(d.x, d.y)) < d.z * RoadBuilder.HOLE_FACTOR:
					inside_hole = true
					break
			if not inside_hole:
				return ground + (RoadBuilder.ASPHALT_THICKNESS if road.kind == MapData.Road.KIND_ASPHALT else RoadBuilder.DIRT_THICKNESS)
	return ground


## JUG-163: altura del tablero (sin carpeta) de `road` en `p` si `p` cae sobre uno de sus puentes; NAN si no.
func bridge_deck_at(road: MapData.Road, p: Vector2) -> float:
	if not road.has_bridge() or road.points.size() < 2:
		return NAN
	var samples := _coarse(road)
	var near := RoadPath.nearest(samples, p)
	if near.x > road.width * 0.5:
		return NAN
	var deck := RoadBuilder.deck_heights(map, road, samples)
	if deck.is_empty():
		return NAN
	var f := clampf(near.y, 0.0, deck.size() - 1.0)
	var i := mini(floori(f), deck.size() - 2)
	if is_nan(deck[i]) or is_nan(deck[i + 1]):
		return NAN
	return lerpf(deck[i], deck[i + 1], f - i)


## JUG-163: pilas del puente de `road_id` (pruebas).
func bridge_piers(road_id: String) -> int:
	var holder: Node3D = _nodes.get(road_id)
	var bridge := holder.get_node_or_null("Bridge") if holder != null else null
	return int(bridge.get_meta("piers", 0)) if bridge != null else 0


func _add_bridge(holder: Node3D, road: MapData.Road) -> void:
	var built := RoadBuilder.bridge_mesh(map, road)
	if built[0] == null:
		return
	var piece := MeshInstance3D.new()
	piece.name = "Bridge"
	piece.mesh = built[0]
	piece.set_meta("piers", built[2])
	holder.add_child(piece)
	if with_collision:
		var body := StaticBody3D.new()
		body.name = "BridgeCollision"
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(built[1])
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		holder.add_child(body)


## Celdas de la malla de `road_id` que se llevaron las explosiones (pruebas).
func removed_cells(road_id: String) -> int:
	var road := map.find_road(road_id) if map != null else null
	return RoadBuilder.build(map, road, _damages_near(road), _footprint_for(road)).removed_cells if road != null else 0


func chunk_count() -> int:
	return _chunks.multimesh.instance_count if _chunks != null and _chunks.multimesh != null else 0


## Cuerpos de colisión de los trozos (pruebas).
func chunk_shape_count() -> int:
	var count := 0
	for group in _chunk_groups:
		var body: Node = group.get("body")
		if body != null and is_instance_valid(body) and not body.is_queued_for_deletion():
			count += body.get_child_count()
	return count


func road_node(road_id: String) -> Node3D:
	return _nodes.get(road_id)


## Tramos (MeshInstance3D) de un camino.
func segment_meshes(road_id: String) -> Array[MeshInstance3D]:
	var list: Array[MeshInstance3D] = []
	var holder := road_node(road_id)
	if holder != null:
		for child in holder.get_children():
			if child is MeshInstance3D:
				list.append(child)
	return list


func capture_field() -> Array:
	var list: Array = []
	for d in damages:
		list.append([snappedf(d.x, 0.01), snappedf(d.y, 0.01), snappedf(d.z, 0.01), int(d.w)])
	return list


func restore_field(list: Array) -> void:
	damages.clear()
	for entry: Variant in list:
		if entry is Array and (entry as Array).size() >= 3:
			var kind := float(entry[3]) if (entry as Array).size() >= 4 else RoadBuilder.KIND_HOLE
			damages.append(Vector4(float(entry[0]), float(entry[1]), float(entry[2]), kind))
	rebuild_all()
	_rebuild_chunks()


# --- Construcción -----------------------------------------------------------------------------------

func _add_damage(damage: Vector4, reach: float) -> Array[String]:
	var hit: Array[String] = []
	if map == null or damage.z <= 0.0:
		return hit
	var p := Vector2(damage.x, damage.y)
	for road in map.roads:
		if not road.is_trench() and _distance_to(road, p) < road.width * 0.5 + reach:
			hit.append(road.road_id)
	if hit.is_empty():
		return hit
	damages.append(damage)
	# Solo los tramos que tocan el hueco o sus grietas (un camino largo no se rehace entero).
	var spread := damage.z * 2.2 + 1.0
	# JUG-191 (D428): solo las uniones que alcanza el daño (antes, todas: ~35 ms en cada explosión).
	var rect := Rect2(p, Vector2.ZERO).grow(damage.z * RoadBuilder.HOLE_FACTOR * 2.0 + 2.0)
	var later := async_damage and with_collision and is_inside_tree()
	for id in hit:
		var only: Array[int] = []
		var info: Array = _segments.get(id, [])
		for k in info.size():
			var piece: Vector3 = info[k]
			if Vector2(piece.x, piece.y).distance_to(p) < piece.z + spread:
				only.append(k)
		if info.is_empty() or only.is_empty():
			only.clear()
		if later and not only.is_empty():
			# JUG-318: un trabajo por tramo: cada uno se pone en un paso distinto (3 ms cada uno).
			for k in only:
				_start_damage_job(id, [k] as Array[int], rect)
		else:
			_rebuild_one(id, only)
	if later:
		_damage_jobs.append({"chunks": true, "rect": rect, "due": Engine.get_physics_frames() + DAMAGE_DELAY_FRAMES})
		_start_join_jobs(rect)
		set_physics_process(true)
		return hit
	_rebuild_chunks(rect)
	_build_join_meshes(rect)
	return hit


## JUG-191: arma en otro hilo los tramos `only` de `road_id` con los daños de ahora, sobre una copia de las alturas.
func _start_damage_job(road_id: String, only: Array[int], rect: Rect2) -> void:
	var road := map.find_road(road_id)
	if road == null:
		return
	var near := _damages_near(road)
	var footprint := _footprint_for(road)
	var ground := _ground_copy()
	var holder: Array = []
	var job := {"road_id": road_id, "only": only, "near": near, "result": holder, "rect": rect,
		"due": Engine.get_physics_frames() + DAMAGE_DELAY_FRAMES}
	job["task"] = WorkerThreadPool.add_task(func() -> void:
		holder.append(RoadBuilder.build(ground, road, near, footprint, only, false, true)))
	_damage_jobs.append(job)
	set_physics_process(true)


func _ground_copy() -> MapData:
	var ground := MapData.new()
	ground.size_m = map.size_m
	ground.heights = map.heights
	return ground


## JUG-318: las uniones que toca el daño se arman en otro hilo (10 ms) y se ponen de a una por paso.
func _start_join_jobs(rect: Rect2) -> void:
	var ground := _ground_copy()
	var holes := _hole_list()
	for k in joins.size():
		if not _join_touches(joins[k], rect):
			continue
		var join := joins[k]
		var holder: Array = []
		_damage_jobs.append({"join": k, "of": join, "result": holder, "due": Engine.get_physics_frames() + DAMAGE_DELAY_FRAMES,
			"task": WorkerThreadPool.add_task(func() -> void: holder.append_array(_build_join(ground, join, holes)))})


func _physics_process(_delta: float) -> void:
	if _damage_jobs.is_empty():
		set_physics_process(false)
		return
	if int(_damage_jobs[0]["due"]) > Engine.get_physics_frames():
		return
	# JUG-318: una cosa por paso (un tramo, los trozos sueltos o una unión); todo junto costaba 20–30 ms.
	_apply_damage_job(_damage_jobs.pop_front())


func _apply_damage_job(job: Dictionary) -> void:
	if job.has("chunks"):
		_rebuild_chunks(job["rect"])
		return
	WorkerThreadPool.wait_for_task_completion(job["task"])
	var holder: Array = job["result"]
	if holder.is_empty():
		return
	if job.has("join"):
		# Si las uniones cambiaron mientras tanto, ya se armaron de nuevo.
		if int(job["join"]) < joins.size() and joins[job["join"]] == job["of"]:
			_place_join(job["join"], holder[0], holder[1])
		return
	_rebuild_one(job["road_id"], job["only"], false, true, holder[0], job["near"])


## Aplica ya los tramos rotos pendientes (pruebas, guardar la partida).
func finish_damage() -> void:
	while not _damage_jobs.is_empty():
		_apply_damage_job(_damage_jobs.pop_front())


func pending_damage() -> int:
	return _damage_jobs.size()


## `only`: solo esos tramos (el resto queda como estaba). `draft`: malla liviana.
## `defer`: el pasto y las piedras de la banquina se arman en los cuadros siguientes.
## JUG-191: `prebuilt` y `prebuilt_near`: tramos ya armados en otro hilo con esos daños.
func _rebuild_one(road_id: String, only: Array[int] = [], draft: bool = false, defer: bool = true,
		prebuilt: RoadBuilder.Result = null, prebuilt_near: Array[Vector4] = []) -> void:
	var road := map.find_road(road_id) if map != null else null
	var holder: Node3D = _nodes.get(road_id)
	if not only.is_empty() and holder != null and road != null:
		for k in only:
			for name: String in ["Segment%d" % k, "Collision%d" % k]:
				var old := holder.get_node_or_null(name)
				if old != null:
					holder.remove_child(old)
					old.queue_free()
	else:
		only = []
		if holder != null:
			holder.queue_free()
			_nodes.erase(road_id)
			holder = null
	if road == null:
		_crossings.erase(road_id)
		_segments.erase(road_id)
		_built_state.erase(road_id)
		return
	# Por tramos (cambió el terreno) el estado no cambia; en borrador queda pendiente de armar entero.
	if draft:
		_built_state.erase(road_id)
	elif only.is_empty():
		_built_state[road_id] = hash(road.to_dict())
	# JUG-175 (D386): una trinchera no es carpeta: en el creador, su banda; en la partida, nada (la cava
	# TrenchService).
	if road.is_trench():
		_crossings[road_id] = [] as Array[String]
		_segments.erase(road_id)
		if not with_collision:
			holder = Node3D.new()
			holder.name = road_id
			add_child(holder)
			_nodes[road_id] = holder
			queue_trenches()
		return
	var crossing: Array[String] = []
	for other in _overlapping(road):
		crossing.append(other.road_id)
	_crossings[road_id] = crossing
	var near := prebuilt_near if prebuilt != null else _damages_near(road)
	var result := prebuilt if prebuilt != null else RoadBuilder.build(map, road, near, _footprint_for(road), only, draft, defer)
	if only.is_empty():
		var info: Array = []
		for segment in result.segments:
			while info.size() < segment.index:
				info.append(Vector3(INF, INF, 0.0))
			info.append(Vector3(segment.center.x, segment.center.y, segment.radius))
		_segments[road_id] = info
	if result.segments.is_empty() and holder == null:
		return
	var junctions := _junctions(road)
	if holder == null:
		holder = Node3D.new()
		holder.name = road_id
		add_child(holder)
		_nodes[road_id] = holder
	# JUG-163: losa, barandas y pilas de los puentes (siguen a los estribos: también con unos tramos).
	for old_name: String in ["Bridge", "BridgeCollision"]:
		var old_part := holder.get_node_or_null(old_name)
		if old_part != null:
			holder.remove_child(old_part)
			old_part.queue_free()
	if road.has_bridge() and not draft:
		_add_bridge(holder, road)
	if only.is_empty() and not draft:
		_built_shape[road_id] = _shape_key(road)
	for segment in result.segments:
		var k := segment.index
		var mesh := MeshInstance3D.new()
		mesh.name = "Segment%d" % k
		mesh.mesh = segment.mesh
		_apply_materials(mesh, road, segment, _segment_material(road, segment, near, junctions))
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mesh)
		if segment.scatter_jobs.is_empty():
			_add_scatter(mesh, road, segment, near)
		else:
			_scatter_queue.append({"mesh": mesh, "road_id": road_id, "segment": segment, "near": near})
			set_process(true)
		if with_collision and not segment.faces.is_empty():
			var body := StaticBody3D.new()
			body.name = "Collision%d" % k
			body.collision_layer = WORLD_LAYER
			body.collision_mask = 0
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(segment.faces)
			var collider := CollisionShape3D.new()
			collider.shape = shape
			body.add_child(collider)
			holder.add_child(body)
	_nodes[road_id] = holder


## JUG-149: pasto y piedras de la banquina del tramo, como hijos de su malla (se van con ella). Saca los
## que caen sobre otro camino (de cualquier prioridad) o en un cráter.
func _add_scatter(mesh: MeshInstance3D, road: MapData.Road, segment: RoadBuilder.Segment, near: Array[Vector4]) -> void:
	if segment.grass.is_empty() and segment.stones.is_empty():
		return
	var others := RoadBuilder.Footprint.new()
	for other in _overlapping(road):
		others.add(other)
	var grass := _keep_scatter(segment.grass, others, near, 0.3, joins)
	var stones := _keep_scatter(segment.stones, others, near, 0.1, joins)
	if _grass_mesh == null:
		_grass_mesh = MapGrass.CLUMP
		_grass_material = MapGrass.make_material()
		_stone_mesh = _make_stone()
	if not grass.is_empty():
		mesh.add_child(_scatter_node("Grass", _grass_mesh, _grass_material, grass))
	if not stones.is_empty():
		mesh.add_child(_scatter_node("Stones", _stone_mesh, null, stones))


## Las instancias del búfer que no caen sobre otro camino (a menos de `margin` m) ni en un cráter.
static func _keep_scatter(buffer: PackedFloat32Array, others: RoadBuilder.Footprint, near: Array[Vector4], margin: float,
		join_list: Array[RoadJoins.Join] = []) -> PackedFloat32Array:
	if others.is_empty() and near.is_empty() and join_list.is_empty():
		return buffer
	var stride := RoadBuilder.SCATTER_STRIDE
	var kept := PackedFloat32Array()
	for n in buffer.size() / stride:
		var p := Vector2(buffer[n * stride + 3], buffer[n * stride + 11])
		if not others.is_empty() and others.depth(p) > -margin:
			continue
		# JUG-162: nada encima del parche de una unión.
		if not join_list.is_empty() and RoadJoins.covers(join_list, p, margin):
			continue
		var hit := false
		for d in near:
			if p.distance_to(Vector2(d.x, d.y)) < d.z:
				hit = true
				break
		if not hit:
			kept.append_array(buffer.slice(n * stride, n * stride + stride))
	return kept


func _scatter_node(node_name: String, shape: Mesh, material: Material, buffer: PackedFloat32Array) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = shape
	var stride := RoadBuilder.SCATTER_STRIDE
	multimesh.instance_count = buffer.size() / stride
	multimesh.buffer = buffer
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	# El servidor de dibujo sin pantalla no devuelve las posiciones: se guardan aparte (pruebas).
	var points := PackedVector3Array()
	for n in buffer.size() / stride:
		points.append(Vector3(buffer[n * stride + 3], buffer[n * stride + 7], buffer[n * stride + 11]))
	node.set_meta("points", points)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = SCATTER_DISTANCE
	node.visibility_range_end_margin = 20.0
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if material != null:
		node.material_override = material
	return node


## JUG-276: el material de las matas de banquina (null si no hay).
func grass_material() -> ShaderMaterial:
	return _grass_material


## Matas y piedras en total (para las pruebas).
func scatter_count(road_id: String, node_name: String) -> int:
	var total := 0
	var holder: Node3D = _nodes.get(road_id)
	if holder == null:
		return 0
	for child in holder.get_children():
		var scatter := child.get_node_or_null(node_name) as MultiMeshInstance3D
		if scatter != null and not child.is_queued_for_deletion():
			total += scatter.multimesh.instance_count
	return total


## Dónde está cada mata o piedra de un camino (para las pruebas).
func scatter_positions(road_id: String, node_name: String) -> PackedVector3Array:
	var all := PackedVector3Array()
	var holder: Node3D = _nodes.get(road_id)
	if holder == null:
		return all
	for child in holder.get_children():
		var scatter := child.get_node_or_null(node_name) as MultiMeshInstance3D
		if scatter != null and not child.is_queued_for_deletion():
			all.append_array(scatter.get_meta("points", PackedVector3Array()))
	return all


## Piedra: icosaedro de radio 0,5 con los vértices corridos (siempre la misma), color de piedra con tierra.
static func _make_stone() -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var corners: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2],
		[10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11],
		[6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for n in corners.size():
		var jitter := 0.75 + 0.5 * fposmod(sin(n * 91.7) * 43758.5453, 1.0)
		var c := corners[n].normalized() * 0.5 * jitter
		# Apoyada: la parte de abajo un poco hundida y aplanada.
		c.y = maxf(c.y, -0.15)
		corners[n] = c
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.5, 0.49, 0.47)
	material.roughness = 0.95
	material.vertex_color_use_as_albedo = true
	tool.set_material(material)
	for f: Array in faces:
		var a := corners[f[0]]
		var b := corners[f[2]]
		var c := corners[f[1]]
		tool.set_normal((b - a).cross(c - a).normalized() * -1.0)
		for v: Vector3 in [a, b, c]:
			tool.set_color(Color(1, 1, 1))
			tool.add_vertex(v)
	var mesh := tool.commit()
	return mesh


## JUG-162: ¿`a` manda sobre `b` en un cruce? (para el creador y la obra de tierra).
static func outranks(a: MapData.Road, b: MapData.Road) -> bool:
	return _priority_over(a, b)


## JUG-162: rectángulo en planta que contiene la curva de `road` (con margen).
static func bounds_of(road: MapData.Road) -> Rect2:
	return _bounds(road)


static func _priority_over(a: MapData.Road, b: MapData.Road) -> bool:
	var ra := 1 if a.kind == MapData.Road.KIND_ASPHALT else 0
	var rb := 1 if b.kind == MapData.Road.KIND_ASPHALT else 0
	if ra != rb:
		return ra > rb
	if not is_equal_approx(a.width, b.width):
		return a.width > b.width
	return a.road_id < b.road_id


static func _bounds(road: MapData.Road) -> Rect2:
	var rect := Rect2(road.points[0], Vector2.ZERO)
	for p in road.points:
		rect = rect.expand(p)
	# La curva puede salirse un poco de los puntos de control.
	return rect.grow(road.width + 6.0)


## Caminos cuya planta se cruza con la de `road`.
func _overlapping(road: MapData.Road) -> Array[MapData.Road]:
	var cached: Variant = _layout_get(road, &"overlapping")
	if cached != null:
		return cached
	var list := _compute_overlapping(road)
	_layout_put(road, &"overlapping", list)
	return list


## Firma de la forma de todos los caminos (sin daños): si cambia, lo guardado en `_layout_cache` ya no vale.
func _roads_signature() -> int:
	var parts: Array = []
	if map != null:
		for other in map.roads:
			parts.append([other.road_id, _shape_key(other)])
	return hash(parts)


func _layout_get(road: MapData.Road, what: StringName) -> Variant:
	if road == null or road.road_id == "":
		return null
	var signature := _roads_signature()
	if signature != _layout_signature:
		_layout_signature = signature
		_layout_cache.clear()
		return null
	var entry: Dictionary = _layout_cache.get(road.road_id, {})
	return entry.get(what)


func _layout_put(road: MapData.Road, what: StringName, value: Variant) -> void:
	if road == null or road.road_id == "":
		return
	if not _layout_cache.has(road.road_id):
		_layout_cache[road.road_id] = {}
	(_layout_cache[road.road_id] as Dictionary)[what] = value


func _compute_overlapping(road: MapData.Road) -> Array[MapData.Road]:
	var list: Array[MapData.Road] = []
	if road.points.size() < 2:
		return list
	if road.is_trench():
		return list
	var box := _bounds(road)
	var samples := _coarse(road)
	for other in map.roads:
		if other == road or other.is_trench() or other.points.size() < 2 or not box.intersects(_bounds(other)):
			continue
		var reach := (road.width + other.width) * 0.5
		var other_samples := _coarse(other)
		for p in samples.positions:
			if RoadPath.nearest(other_samples, p).x < reach:
				list.append(other)
				break
	return list


## Huella de los caminos con más prioridad que se cruzan con `road` (null si ninguno).
func _footprint_for(road: MapData.Road) -> RoadBuilder.Footprint:
	if road == null or road.road_id == "":
		return null
	var cached: Variant = _layout_get(road, &"footprint")
	if cached != null:
		return (cached as Array)[0]
	var footprint := _compute_footprint(road)
	_layout_put(road, &"footprint", [footprint])
	return footprint


func _compute_footprint(road: MapData.Road) -> RoadBuilder.Footprint:
	var footprint: RoadBuilder.Footprint = null
	for other in _overlapping(road):
		# JUG-162: en una T, el que llega se corta en el borde del que pasa (aunque mande); el que pasa
		# sigue entero.
		var cut := _priority_over(other, road)
		if RoadJoins.tees_onto(road, other, _coarse):
			cut = true
		elif RoadJoins.tees_onto(other, road, _coarse):
			cut = false
		if cut:
			if footprint == null:
				footprint = RoadBuilder.Footprint.new()
			footprint.add(other)
	return footprint


## Cruces de `road` con los demás: (x, z, radio sin línea central, 0).
func _junctions(road: MapData.Road) -> Array[Vector4]:
	var cached: Variant = _layout_get(road, &"junctions")
	if cached != null:
		return cached
	var list := _compute_junctions(road)
	_layout_put(road, &"junctions", list)
	return list


func _compute_junctions(road: MapData.Road) -> Array[Vector4]:
	var list: Array[Vector4] = []
	var samples := _coarse(road)
	for other in _overlapping(road):
		var other_samples := _coarse(other)
		var run := PackedVector2Array()
		for n in samples.positions.size() + 1:
			var inside := n < samples.positions.size() and RoadPath.nearest(other_samples, samples.positions[n]).x < other.width * 0.5
			if inside:
				run.append(samples.positions[n])
			elif not run.is_empty():
				var mean := Vector2.ZERO
				for q in run:
					mean += q
				mean /= run.size()
				var radius := maxf(other.width * 0.5, run.size() * 0.5) + 1.2
				list.append(Vector4(mean.x, mean.y, radius, 0.0))
				run.clear()
	# Los caminos que terminan en el borde de este (T) también le cortan la línea.
	for other in _overlapping(road):
		var mine := samples
		for end: Vector2 in [other.points[0], other.points[other.points.size() - 1]]:
			var near := RoadPath.nearest(mine, end)
			if near.x < road.width * 0.5 + 1.0:
				list.append(Vector4(end.x, end.y, other.width * 0.5 + 1.2, 0.0))
	return list


func _damages_near(road: MapData.Road) -> Array[Vector4]:
	var near: Array[Vector4] = []
	if damages.is_empty() or road == null:
		return near
	var samples := _coarse(road)
	for d in damages:
		var reach := d.z * 1.1 if d.w >= 0.5 else d.z
		if RoadPath.nearest(samples, Vector2(d.x, d.y)).x < road.width * 0.5 + reach:
			near.append(d)
	return near


## Curva de `road` cada 1 m, guardada mientras sus puntos no cambien.
func _coarse(road: MapData.Road) -> RoadPath.Samples:
	var key := hash(road.points) + hash(road.road_id)
	var cached: Array = _curves.get(road.road_id, [])
	if not cached.is_empty() and int(cached[0]) == key:
		return cached[1]
	var samples := RoadPath.sample(road.points, 1.0)
	if road.road_id != "":
		_curves[road.road_id] = [key, samples]
	return samples


func _distance_to(road: MapData.Road, p: Vector2) -> float:
	if road.points.size() < 2 or not _bounds(road).has_point(p):
		return INF
	return RoadPath.nearest(_coarse(road), p).x


func _on_road_kind(p: Vector2, kind: String, margin: float) -> bool:
	for road in map.roads:
		if road.kind == kind and _distance_to(road, p) < road.width * 0.5 + margin:
			return true
	return false


# --- Materiales -------------------------------------------------------------------------------------

## JUG-148: textura de la superficie de `road` (la elegida si existe; si no, la del tipo).
static func surface_texture(road: MapData.Road) -> String:
	if not road.surface.is_empty() and TextureLibrary.get_entry(road.surface) != null:
		return road.surface
	return DIRT_TEXTURE if road.kind == MapData.Road.KIND_DIRT else ASPHALT_TEXTURE


static func shoulder_texture(road: MapData.Road) -> String:
	if not road.shoulder_texture.is_empty() and TextureLibrary.get_entry(road.shoulder_texture) != null:
		return road.shoulder_texture
	return SHOULDER_TEXTURE


static func _set_texture(material: ShaderMaterial, texture_id: String) -> void:
	var entry := TextureLibrary.get_entry(texture_id)
	if entry == null:
		return
	material.set_shader_parameter("surface_albedo", load(entry.albedo_path))
	if not entry.normal_path.is_empty():
		material.set_shader_parameter("surface_normal", load(entry.normal_path))
	if not entry.roughness_path.is_empty():
		material.set_shader_parameter("surface_rough", load(entry.roughness_path))
	material.set_shader_parameter("tile_m", entry.tile_m if entry.tile_m > 0.0 else DOWNLOADED_TILE_M)
	# Adoquines y losas: sin la segunda lectura girada (cruzaría las juntas).
	material.set_shader_parameter("regular", entry.regular or entry.category == "brick-block")


func _base_material(road: MapData.Road) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("is_dirt", road.kind == MapData.Road.KIND_DIRT)
	material.set_shader_parameter("width_m", road.width)
	_set_texture(material, surface_texture(road))
	_set_list(material, "damage", "damage_count", [] as Array[Vector4], MAX_DAMAGE)
	_set_list(material, "junctions", "junction_count", [] as Array[Vector4], MAX_JUNCTIONS)
	_set_scorch(material)
	return material


## Material compartido de los tramos sin daños ni cruces.
func _shared_material(road: MapData.Road) -> ShaderMaterial:
	var key := "%s@%.2f@%s" % [road.kind, road.width, surface_texture(road)]
	if not _shared_materials.has(key):
		_shared_materials[key] = _base_material(road)
	var material: ShaderMaterial = _shared_materials[key]
	_set_scorch(material)
	return material


## JUG-148: material de la banquina (ripio o la textura elegida, mezclada con pasto; borde deshilachado).
func _shoulder_material(road: MapData.Road) -> ShaderMaterial:
	var key := "banquina@%s" % shoulder_texture(road)
	if not _shared_materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("is_shoulder", true)
		_set_texture(material, shoulder_texture(road))
		var grass := TextureLibrary.get_entry(GRASS_TEXTURE)
		if grass != null:
			material.set_shader_parameter("grass_albedo", load(grass.albedo_path))
			material.set_shader_parameter("grass_tile_m", grass.tile_m if grass.tile_m > 0.0 else 4.0)
		_set_list(material, "damage", "damage_count", [] as Array[Vector4], MAX_DAMAGE)
		_set_list(material, "junctions", "junction_count", [] as Array[Vector4], MAX_JUNCTIONS)
		_shared_materials[key] = material
	var shared: ShaderMaterial = _shared_materials[key]
	_set_scorch(shared)
	return shared


## Pone los materiales de un tramo (superficie y, si tiene, banquina).
func _apply_materials(mesh: MeshInstance3D, road: MapData.Road, segment: RoadBuilder.Segment, surface: ShaderMaterial) -> void:
	mesh.set_surface_override_material(0, surface)
	if segment.has_shoulder and mesh.mesh.get_surface_count() > 1:
		mesh.set_surface_override_material(1, _shoulder_material(road))


func _segment_material(road: MapData.Road, segment: RoadBuilder.Segment, near: Array[Vector4], junctions: Array[Vector4]) -> ShaderMaterial:
	var own: Array[Vector4] = []
	for d in near:
		if Vector2(d.x, d.y).distance_to(segment.center) < segment.radius + d.z * 2.2:
			own.append(d)
	var crossings: Array[Vector4] = []
	for j in junctions:
		if Vector2(j.x, j.y).distance_to(segment.center) < segment.radius + j.z:
			crossings.append(j)
	if own.is_empty() and crossings.is_empty():
		return _shared_material(road)
	# Más de MAX_DAMAGE: los más grandes (los huecos antes que las marcas).
	if own.size() > MAX_DAMAGE:
		own.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w * 100.0 + a.z > b.w * 100.0 + b.z)
	var material := _base_material(road)
	var list: Array[Vector4] = []
	for d in own:
		var seed := fposmod(d.x * 1.37 + d.y * 0.71, 10.0)
		list.append(Vector4(d.x, d.y, d.z, seed + (0.0 if d.w >= 0.5 else 100.0)))
	_set_list(material, "damage", "damage_count", list, MAX_DAMAGE)
	_set_list(material, "junctions", "junction_count", crossings, MAX_JUNCTIONS)
	return material


func _set_scorch(material: ShaderMaterial) -> void:
	var texture := terrain.scorch_map() if terrain != null else null
	material.set_shader_parameter("has_scorch", texture != null)
	if texture == null:
		return
	var rect := terrain.scorch_rect()
	material.set_shader_parameter("scorch_map", texture)
	material.set_shader_parameter("scorch_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))


static func _set_list(material: ShaderMaterial, name: String, count_name: String, items: Array[Vector4], size: int) -> void:
	var list: Array[Vector4] = []
	for v in items:
		if list.size() >= size:
			break
		list.append(v)
	var count := list.size()
	while list.size() < size:
		list.append(Vector4.ZERO)
	material.set_shader_parameter(count_name, count)
	material.set_shader_parameter(name, list)


# --- Trozos sueltos ---------------------------------------------------------------------------------

## Trozos de carpeta sueltos alrededor de cada hueco en el asfalto y esquirlas de las marcas.
## JUG-191 (D428): `changed` (planta) = solo se recalculan los trozos de los daños que la alcanzan; los demás quedan
## (antes se rehacían todos, con su colisión, en cada explosión: crecía con la partida). La colisión va en un cuerpo
## por daño (cambiar uno no rehace los otros); el dibujo, en una sola malla múltiple, en el mismo orden de siempre.
func _rebuild_chunks(changed: Rect2 = Rect2()) -> void:
	if map == null or damages.is_empty():
		_drop_chunks()
		return
	var partial := changed.size != Vector2.ZERO and _chunk_groups.size() <= damages.size()
	if not partial:
		_drop_chunks()
	var any := false
	for i in damages.size():
		var d := damages[i]
		if i < _chunk_groups.size() and partial:
			var reach := d.z * CHUNK_REACH + 0.5
			if not changed.intersects(Rect2(Vector2(d.x, d.y), Vector2.ZERO).grow(reach)):
				any = any or not (_chunk_groups[i]["transforms"] as Array).is_empty()
				continue
		var group := _chunk_group(d)
		if i < _chunk_groups.size():
			var old: Dictionary = _chunk_groups[i]
			if int(old["sig"]) == int(group["sig"]):
				any = any or not (old["transforms"] as Array).is_empty()
				continue
			var old_body: Node = old.get("body")
			if old_body != null and is_instance_valid(old_body):
				old_body.queue_free()
			_chunk_groups[i] = group
		else:
			_chunk_groups.append(group)
		any = any or not (group["transforms"] as Array).is_empty()
		if with_collision and not (group["transforms"] as Array).is_empty():
			group["body"] = _chunk_group_body(group, i)
	if _chunks != null:
		_chunks.queue_free()
		_chunks = null
	if not any:
		return
	var transforms: Array[Transform3D] = []
	for group in _chunk_groups:
		var list: Array = group["transforms"]
		var sizes: Array = group["sizes"]
		for n in list.size():
			transforms.append(Transform3D((list[n] as Transform3D).basis.scaled_local(sizes[n]), (list[n] as Transform3D).origin))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _chunk_mesh()
	mm.instance_count = transforms.size()
	for n in transforms.size():
		mm.set_instance_transform(n, transforms[n])
	_chunks = MultiMeshInstance3D.new()
	_chunks.name = "AsphaltChunks"
	_chunks.multimesh = mm
	_chunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_chunks)


## Hasta dónde llegan los trozos de un daño (en radios): huecos √3,2 ≈ 1,79, marcas 2,2.
const CHUNK_REACH: float = 2.3
## Por daño (en el orden de `damages`): {sig, transforms, sizes, body}.
var _chunk_groups: Array[Dictionary] = []


func _drop_chunks() -> void:
	if _chunks != null:
		_chunks.queue_free()
		_chunks = null
	if _chunk_body != null:
		_chunk_body.queue_free()
		_chunk_body = null
	_chunk_groups.clear()


## Trozos de un daño (el mismo azar de siempre, por su posición).
func _chunk_group(d: Vector4) -> Dictionary:
	var transforms: Array[Transform3D] = []
	var sizes: Array[Vector3] = []
	var hole := d.w >= 0.5
	if _on_road_kind(Vector2(d.x, d.y), MapData.Road.KIND_ASPHALT, d.z * 0.6 if hole else 0.3):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2i(roundi(d.x * 10.0), roundi(d.y * 10.0)))
		var count := roundi(d.z * (CHUNKS_PER_M if hole else CHIPS_PER_M))
		for n in count:
			var angle := rng.randf() * TAU
			var dist := d.z * (sqrt(rng.randf_range(0.15, 3.2)) if hole else rng.randf_range(0.3, 2.2))
			var at := Vector2(d.x, d.y) + Vector2.from_angle(angle) * dist
			if not _on_any_road(at, 2.5):
				continue
			var size := Vector3(rng.randf_range(0.2, 0.7), 0.0, rng.randf_range(0.15, 0.5)) if hole \
				else Vector3(rng.randf_range(0.06, 0.18), 0.0, rng.randf_range(0.05, 0.14))
			# Costados con pendiente CHUNK_SLOPE como mucho (la cara de arriba entra un 19 % de cada lado).
			size.y = minf(rng.randf_range(0.05, 0.08), 0.19 * minf(size.x, size.z) * CHUNK_SLOPE)
			var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)) \
				* Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12))
			var y := surface_height(at)
			transforms.append(Transform3D(basis, Vector3(at.x, y - 0.005, at.y)))
			sizes.append(size)
	return {"sig": hash([transforms, sizes]), "transforms": transforms, "sizes": sizes, "body": null}


func _chunk_group_body(group: Dictionary, index: int) -> StaticBody3D:
	if _chunk_body == null or not is_instance_valid(_chunk_body):
		_chunk_body = Node3D.new()
		_chunk_body.name = "AsphaltChunkBodies"
		add_child(_chunk_body)
	var body := StaticBody3D.new()
	body.name = "Chunks%d" % index
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	var transforms: Array = group["transforms"]
	var sizes: Array = group["sizes"]
	for n in transforms.size():
		var shape := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for p in CHUNK_POINTS:
			points.append(p * (sizes[n] as Vector3))
		shape.points = points
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.transform = transforms[n]
		body.add_child(collider)
	_chunk_body.add_child(body, true)
	return body


## Losa de 1 m de lado y 1 m de alto (se escala): la cara de arriba más chica, costados inclinados.
const CHUNK_POINTS: Array[Vector3] = [
	Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5),
	Vector3(-0.32, 1, -0.3), Vector3(0.3, 1, -0.33), Vector3(0.33, 1, 0.31), Vector3(-0.3, 1, 0.32),
]


func _on_any_road(at: Vector2, margin: float) -> bool:
	for road in map.roads:
		if not road.is_trench() and _distance_to(road, at) < road.width * 0.5 + margin:
			return true
	return false


## Trozo de carpeta (CHUNK_POINTS): arriba asfalto, los costados más claros.
func _chunk_mesh() -> Mesh:
	if _chunk_unit != null:
		return _chunk_unit
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := CHUNK_POINTS
	var quads: Array[Array] = [[4, 5, 6, 7], [0, 3, 2, 1], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	for q in quads:
		var a: Vector3 = p[q[0]]
		var b: Vector3 = p[q[1]]
		var c: Vector3 = p[q[2]]
		var d: Vector3 = p[q[3]]
		var n := (b - a).cross(c - a).normalized()
		# Que mire hacia afuera.
		if n.dot((a + b + c + d) * 0.25 - Vector3(0, 0.5, 0)) < 0.0:
			n = -n
			var t := b
			b = d
			d = t
		for v: Vector3 in [a, b, c, a, c, d]:
			st.set_normal(n)
			st.set_uv(Vector2(v.x, v.z) * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(v)
	_chunk_unit = st.commit()
	var material := StandardMaterial3D.new()
	var asphalt := TextureLibrary.material(ASPHALT_TEXTURE, 1.0)
	if asphalt != null:
		material = asphalt.duplicate() as StandardMaterial3D
	material.albedo_color = Color(0.8, 0.8, 0.8)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_chunk_unit.surface_set_material(0, material)
	return _chunk_unit



# --- Uniones (JUG-162, D359) ------------------------------------------------------------------------

func _find_joins() -> void:
	joins = RoadJoins.find(map, _coarse) if map != null else ([] as Array[RoadJoins.Join])


## Parches de las uniones (con el material del camino que pasa o del que manda; en la partida, con
## colisión). Sin parche donde hay un hueco de explosión. JUG-163: con `only` (planta), solo los parches
## que la tocan (las uniones son las mismas; cambió el terreno de abajo).
func _build_join_meshes(only: Rect2 = Rect2()) -> void:
	var partial := only.size != Vector2.ZERO and _joins_node != null
	if not partial and _joins_node != null:
		remove_child(_joins_node)
		_joins_node.queue_free()
		_joins_node = null
	if joins.is_empty() or map == null:
		return
	if _joins_node == null:
		_joins_node = Node3D.new()
		_joins_node.name = "Joins"
		add_child(_joins_node)
	var holes := _hole_list()
	for k in joins.size():
		if partial and not _join_touches(joins[k], only):
			continue
		var built := _build_join(map, joins[k], holes)
		_place_join(k, built[0], built[1])


func _hole_list() -> Array[Vector3]:
	var holes: Array[Vector3] = []
	for d in damages:
		if d.w >= 0.5:
			holes.append(Vector3(d.x, d.y, d.z * RoadBuilder.HOLE_FACTOR))
	return holes


static func _join_touches(join: RoadJoins.Join, rect: Rect2) -> bool:
	var box := Rect2(join.polygon[0], Vector2.ZERO)
	for q in join.polygon:
		box = box.expand(q)
	return box.grow(join.through.shoulder + 1.0).intersects(rect)


## [[malla, caras], banquina] de una unión. Vale en otro hilo (con una copia de las alturas).
static func _build_join(ground: MapData, join: RoadJoins.Join, holes: Array[Vector3]) -> Array:
	var thickness := maxf(_thickness(join.through), _thickness(join.joining))
	# JUG-163: banquina por los bordes sueltos (arcos y cuña del codo), la del que pasa.
	var shoulder_width := maxf(join.through.shoulder, join.joining.shoulder)
	return [RoadJoins.build_mesh(ground, join, thickness, join.through.width, holes),
		RoadJoins.build_shoulder(ground, join, shoulder_width)]


## Pone la unión `k` ya armada en lugar de la que había.
func _place_join(k: int, built: Array, shoulder: ArrayMesh) -> void:
	var join := joins[k]
	if _joins_node == null:
		_joins_node = Node3D.new()
		_joins_node.name = "Joins"
		add_child(_joins_node)
	for old_name: String in ["Join%d" % k, "JoinShoulder%d" % k, "JoinCollision%d" % k]:
		var old := _joins_node.get_node_or_null(old_name)
		if old != null:
			_joins_node.remove_child(old)
			old.queue_free()
	if built[0] == null:
		return
	var main := join.through
	var piece := MeshInstance3D.new()
	piece.name = "Join%d" % k
	piece.mesh = built[0]
	piece.material_override = _join_material(main)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_joins_node.add_child(piece)
	if shoulder != null:
		var strip := MeshInstance3D.new()
		strip.name = "JoinShoulder%d" % k
		strip.mesh = shoulder
		strip.material_override = _shoulder_material(main if main.shoulder > 0.05 else join.joining)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_joins_node.add_child(strip)
	if with_collision:
		var body := StaticBody3D.new()
		body.name = "JoinCollision%d" % k
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(built[1])
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		_joins_node.add_child(body)


static func _thickness(road: MapData.Road) -> float:
	return RoadBuilder.ASPHALT_THICKNESS if road.kind == MapData.Road.KIND_ASPHALT else RoadBuilder.DIRT_THICKNESS


func _join_material(road: MapData.Road) -> ShaderMaterial:
	var key := "union@%s@%.2f@%s" % [road.kind, road.width, surface_texture(road)]
	if not _shared_materials.has(key):
		var material := _base_material(road)
		material.set_shader_parameter("apron", true)
		material.set_shader_parameter("regular", true)
		_shared_materials[key] = material
	var shared: ShaderMaterial = _shared_materials[key]
	_set_scorch(shared)
	return shared


## Parches de unión armados (pruebas).
func join_meshes() -> Array[MeshInstance3D]:
	var list: Array[MeshInstance3D] = []
	if _joins_node != null:
		for child in _joins_node.get_children():
			if child is MeshInstance3D and str(child.name).begins_with("Join") and not str(child.name).begins_with("JoinShoulder"):
				list.append(child)
	return list


## JUG-163: banquinas de las uniones (pruebas).
func join_shoulders() -> Array[MeshInstance3D]:
	var list: Array[MeshInstance3D] = []
	if _joins_node != null:
		for child in _joins_node.get_children():
			if child is MeshInstance3D and str(child.name).begins_with("JoinShoulder"):
				list.append(child)
	return list
