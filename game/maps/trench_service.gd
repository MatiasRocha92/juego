class_name TrenchService
extends Node

## JUG-117/118 (D309, D310, doc 12): trincheras de una batalla. Único que escribe su estado (Trench) y su
## geometría.
## - Geometría: por cada tramo recto, un fondo de tierra (tres vértices de ancho: los dos bordes y el
##   medio, cada SAMPLE m) y paredes en talud desde el borde del fondo hasta el borde de arriba, en el
##   suelo del terreno (Trench.BATTER más afuera). Los tramos se alargan en cada codo para que se junten.
##   Las paredes van por el contorno de arriba de cada tramo, quitando lo que cae sobre el fondo de otro
##   tramo, de esta trinchera o de otra: dos trincheras que se cruzan se abren la una a la otra.
## - Parapeto: a los lados de cada pared lateral, un lomo de tierra (Trench.BERM_*) que baja con lo que se
##   derrumba de esa pared; no se pone sobre otro tramo ni sobre una casa. Dentro y debajo del parapeto no
##   crece el pasto (MapTerrain.set_grass_clear).
## - Un cuerpo estático por trinchera (capa del mundo, bajo la región de navegación): física, líneas de
##   visión y navegación lo leen como el terreno. Malla con la textura de barro de la biblioteca
##   (categoría MUD_CATEGORY), aclarada donde hay tierra caída o suelta.
## - Coberturas: cada tramo de pared lateral (de hasta COVER_CHUNK m) es un CoverVolume con la caja de
##   tierra detrás de la pared; CoverService ofrece sitios en el medio del fondo (a WIDTH/2 de la pared).
##   En una trinchera siempre se dispara por encima del borde. Al rehacerse la geometría se cambian por
##   otras (CoverService.prune_dead + add_volume): quien tenía una reservada busca otra.
## - Terreno: cada tramo recorta el terreno (MapTerrain.set_cutouts, como las plantas de las casas) por su
##   borde de arriba, desde que se empieza a cavar; la previsualización no recorta ni protege.
## - Sigue al terreno: el fondo se mide desde el suelo de cada punto, y un cráter al lado rehace la
##   geometría (la pared acaba en el suelo nuevo).
## - Explosiones: con la carga (kg de TNT) k = ∛carga, alcance REACH_PER_K·k; cada tira dentro del
##   alcance recibe tierra contra sus paredes: DEPTH·min(0,9; COLLAPSE_PER_K2·k²·(1 − d/alcance)), toda
##   en la pared del lado de la explosión y FAR_SIDE en la otra. Una granada o un mortero ligero solo
##   desprenden algo de tierra; un proyectil de 152/155 mm al lado hace ceder las paredes.
## - JUG-119 (D311): solo existen en el mundo las tiras empezadas (Trench.is_section_open); las planeadas se
##   ven como una banda en el suelo (sin colisión ni protección). Cada tramo de tiras seguidas es una pieza
##   con su recorte. Cada explosión desgasta las tiras (Trench.wear); con Trench.WEAR_LIMIT una tira
##   desaparece: se quita su recorte y allí queda un cráter poco hondo de suelo removido (CraterService).
##   Lo planeado sin empezar también se desgasta y se quita del plan (sin cráter propio).
##   Quien estaba de pie en esa tira queda sobre el suelo nuevo (desplazamiento vertical acotado, no fuera
##   de la zona). Sin tiras, la trinchera se quita (`trench_destroyed`).
## - JUG-319 (D633): cada trinchera va en trozos de TrenchShape.CHUNK m, cada uno con su cuerpo, su malla, sus coberturas,
##   sus enlaces y lo que lleva encima (TrenchChunk, TrenchDressing). Un cambio marca solo los trozos que toca y los de las
##   vecinas que se juntan ahí (`_dirty`). La tanda se arma en los hilos de trabajo; cuando está entera, en un mismo paso
##   cambian las mallas y los recortes del terreno (`_apply_visuals`) y en los siguientes, de a poco (APPLY_BUDGET_USEC),
##   lo que choca, las coberturas y los enlaces (`_queue`); al terminar, una sola vuelta a la navegación.
## - Al cambiar la geometría de una trinchera, los soldados que están en ella vuelven a buscar el suelo
##   (Soldier.ground_changed): bajan con lo que se cava.

signal trench_changed(trench: Trench)
## JUG-177 (D393): la zona del mundo cuya geometría cambió (solo las tiras que cambiaron desde la última
## superficie aplicada, con su pared, parapeto y unión con las vecinas). Quien copia lo sólido (humo, onda)
## rehace solo esa zona: antes se rehacía la trinchera entera tras cada bomba.
signal geometry_changed(box: AABB)
signal trench_destroyed(trench: Trench)
## JUG-320: cedió una pared reforzada de la tira `k` (`left`: la izquierda).
signal brace_broken(trench: Trench, k: int, left: bool)
signal navigation_dirty

const SAMPLE: float = 0.5
## JUG-269: una oruga que pasa por el borde echa esto × hondo contra la pared por pasada, y la pisa desde EDGE_REACH_M
## fuera del borde de arriba.
const CRUSH_PER_PASS: float = 0.35
const EDGE_REACH_M: float = 0.6
const REACH_PER_K: float = 2.5
const COLLAPSE_PER_K2: float = 0.25
const FAR_SIDE: float = 0.6
const MAX_COLLAPSE: float = 0.9
const WORLD_LAYER: int = 1
const ID_PREFIX: String = "TR"
## Textura de la biblioteca (assets/terrain/<categoría>) para la tierra de las trincheras.
const MUD_CATEGORY: String = "mud"
const EARTH_SHADER: Shader = preload("res://game/maps/trench_earth.gdshader")
## Metros por repetición del barro del fondo si su textura no trae el suyo.
const WET_MUD_TILE_M: float = 3.0
## JUG-177 (D394): el recorte del terreno pasa CUT_MARGIN m del borde de arriba: el borde a pala y las esquinas
## curvas de las uniones pueden salir un poco sin que el terreno los tape (la malla cubre esa franja).
const CUT_MARGIN: float = 0.55
const MUD_TILE_M: float = 2.0
## Sin textura de barro: el color de la tierra (multiplicado por los tonos de abajo).
const EARTH_COLOR: Color = Color(0.4, 0.3, 0.2)
## Coberturas: largo máximo de cada tramo de pared y grosor de la caja de tierra detrás.
const COVER_CHUNK: float = 3.0
const COVER_THICKNESS: float = 0.6
const COVER_MIN_LENGTH: float = 0.9
const COVER_MIN_HEIGHT: float = 0.6
## Al buscar una trinchera bajo el cursor, margen fuera del borde (m).
const PICK_MARGIN: float = 0.3
## Una tira que desaparece deja un cráter de suelo removido (uno cada GONE_CRATER_SPACING m como mucho).
const GONE_PREFIX: String = "trinchera-"
const GONE_CRATER_RADIUS: float = 1.1
const GONE_CRATER_DEPTH: float = 0.25
const GONE_CRATER_SPACING: float = 0.9
## Banda de lo planeado sin empezar.
const PLAN_COLOR: Color = Color(0.95, 0.8, 0.3, 0.35)
const PLAN_LIFT: float = 0.06
## Piezas más cortas que esto no se construyen (m).
const MIN_PIECE: float = 0.4
## JUG-176 (D391): trepar fuera de la trinchera.
## JUG-319: lo que se gasta por paso en poner colisiones, coberturas y enlaces (µs).
const APPLY_BUDGET_USEC: int = 2000
const GRID_CELL: float = 8.0
const CLIMB_SPACING: float = 3.0
const CLIMB_SECONDS: float = 2.0
const CLIMB_COST: float = 8.0
const CLIMB_MIN_DEPTH: float = 0.6
const CLIMB_END_MARGIN: float = 0.8
const CLIMB_HALF_SPAN: float = 0.4
## JUG-175 (C-12, D384): tramos del creador cuyas puntas quedan a menos de esto se unen en una trinchera.
const JOIN_DISTANCE: float = 0.75
## Una punta que cae a menos de top_half() + esto de otra trinchera (sobre su banda con el parapeto) se mete en
## ella: se lleva hasta su eje, sin rampa.
const TEE_MARGIN: float = 1.1

## JUG-269: veces que un vehículo derrumbó un borde (pruebas).
var edge_crumbles: int = 0
## JUG-319: la tierra suelta que cae adentro (null: ninguna, como en las pruebas sin escena).
var litter: TrenchLitter
## Lo sólido para el humo y la tierra que salta: se le avisa de cada trozo nuevo (SolidField.register_heights).
var solids: SolidField
var trenches: Array[Trench] = []
## Si está, las paredes de las trincheras son coberturas.
var cover: CoverService
## Soldados de la batalla (la lista compartida del laboratorio): bajan con lo cavado y suben si la
## trinchera desaparece bajo sus pies.
var soldiers: Array[Soldier] = []
## Para pruebas: tiras desaparecidas por las explosiones.
var sections_destroyed: int = 0
## Para pruebas y medidas.
var collapses: int = 0
var rebuilds: int = 0
var _map: MapData
var _terrain: MapTerrain
var _root: Node3D
var _base_cutouts: Array[Dictionary] = []
var _bodies: Dictionary = {} # "trench_id:trozo" -> StaticBody3D
var _dirty: Dictionary = {} # Trench -> {trozo: true}
## Lo puesto de cada trozo: "trench_id:trozo" -> {trench, index, body, mesh, collider, views, cover, links, volumes, nodes}.
var _parts: Dictionary = {}
## La tanda que se está armando en los hilos ({} si no hay): {items, results, contexts, task, group}.
var _batch: Dictionary = {}
## Trozos ya a la vista que esperan su colisión, coberturas y enlaces: "trench_id:trozo" -> resultado.
var _queue: Dictionary = {}
var _boxes: Dictionary = {} # trench_id -> Array[Rect2], uno por trozo
var _line_cache: Dictionary = {}
var _touched: Dictionary = {}
var _boot: bool = true
var _cover_serial: int = 0
## Casillas de GRID_CELL m -> [{grid, body}] para buscar el suelo de un punto sin mirar todas las trincheras.
var _grid_cells: Dictionary = {}
var _grids_stale: bool = true
## JUG-330: las mismas alturas para el código en C++.
var _sampler: RefCounted
var _sampler_stale: bool = true
var _serial: int = 0
static var _shared_material: ShaderMaterial
var _plan_material: StandardMaterial3D
var _plans: Dictionary = {} # trench_id -> MeshInstance3D
var _craters: CraterService
## Tiras desaparecidas que aún esperan su cráter: [{trench_id, k, point}].
var _pending_gone: Array[Dictionary] = []
## JUG-176 (D387): en la partida, la superficie se arma en otro hilo (TrenchShape.prepare/build_prepared) y se
## aplica cuando está, junto con el recorte del terreno de ese momento (el hueco y la tierra aparecen
## juntos). Las pruebas lo apagan para medir en el mismo cuadro.
static var async_builds: bool = true
## Recortes y franjas sin pasto que se ven de cada trinchera (los de su última superficie aplicada).
var _shown: Dictionary = {} # trench_id -> {trozo: {cut: Array, grass: Array}}


## `root`: dónde van los cuerpos (la región de navegación). Las plantas que ya recortaban el terreno se
## conservan.
func setup(explosions: ExplosionService, terrain: MapTerrain, map: MapData, root: Node3D, craters: CraterService = null) -> void:
	_terrain = terrain
	_map = map
	_root = root
	_base_cutouts = terrain.cutouts.duplicate()
	_craters = craters
	if explosions != null:
		explosions.exploded.connect(_on_exploded)
	if craters != null:
		craters.crater_made.connect(func(_id: String, point: Vector3, radius: float, _depth: float) -> void:
			_mark_near(point, radius + 0.5))


## Trinchera nueva con el trazado `line` (puntos en el suelo). Sin cavar: no cambia nada del mundo hasta
## que se cava.
## JUG-319: `style`: a mano o con excavadora (TrenchStyle.Kind).
func add_trench(line: PackedVector3Array, style: int = TrenchStyle.Kind.HAND) -> Trench:
	_serial += 1
	var trench := Trench.create("%s-%d" % [ID_PREFIX, _serial], TrenchStyle.route(line, style))
	if trench.segment_count() < 1:
		return null
	trench.style = style
	trench.width = TrenchStyle.default_width(style)
	trenches.append(trench)
	return trench


## JUG-175 (C-12, D384, D386): trincheras y pozos puestos en el creador, ya cavados. `pieces`:
## [{line: PackedVector3Array (línea quebrada), ramp_start, ramp_end, join}]: las trincheras trazadas con la
## herramienta de caminos (TrenchBand.polyline) y los pozos (MapObjectBuilder.trench_piece_of).
## Se unen con join_pieces. Devuelve las trincheras nuevas.
func add_author_trenches(pieces: Array[Dictionary]) -> Array[Trench]:
	var added: Array[Trench] = []
	# JUG-179 (D403): no bajo casas, caminos, árboles, muros ni vallas.
	var obstacles := TrenchObstacles.build(_map)
	for joined in join_pieces(pieces):
		var trench := add_trench(joined["line"], int(joined.get("style", TrenchStyle.Kind.HAND)))
		if trench == null:
			continue
		trench.ramp_start = float(joined["ramp_start"])
		trench.ramp_end = float(joined["ramp_end"])
		trench.width = clampf(float(joined.get("width", Trench.WIDTH)), Trench.MIN_WIDTH, Trench.MAX_WIDTH)
		trench.depth = clampf(float(joined.get("depth", Trench.DEPTH)), Trench.MIN_DEPTH, Trench.DEPTH)
		trench.author = true
		trench.dig_all()
		obstacles.clear_blocked(trench)
		if bool(joined.get("braced", false)):
			brace_all(trench)
		mark_dirty(trench)
		added.append(trench)
	return added


## ¿Hay en la lista guardada `list` (capture_field) alguna trinchera del autor?
static func has_author_trenches(list: Array) -> bool:
	for data: Variant in list:
		if data is Dictionary and bool((data as Dictionary).get("author", false)):
			return true
	return false


## Une las trincheras del creador: las que se pueden unir (`join`) y se tocan por la punta (JOIN_DISTANCE), solo
## de a dos en cada punto, quedan en una sola línea quebrada; así el codo es el de una trinchera (sin rampas en
## medio). Después, una punta que cae sobre otra trinchera (una T, o tres tramos en un punto) pierde su rampa y
## se lleva hasta el eje de la otra: su fondo se abre al de la otra y su pared del final queda dentro del fondo
## de la otra (no se levanta). Devuelve [{line, ramp_start, ramp_end, width, depth}] (JUG-176: solo se unen por
## la punta las del mismo ancho y hondura).
static func join_pieces(pieces: Array[Dictionary]) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	for piece in pieces:
		var line: PackedVector3Array = piece["line"]
		if line.size() < 2:
			continue
		var flat := PackedVector3Array()
		for point in line:
			flat.append(GroundMath.flat(point))
		lines.append({"line": flat,
			"ramp_start": float(piece.get("ramp_start", Trench.RAMP)), "ramp_end": float(piece.get("ramp_end", Trench.RAMP)),
			"join": bool(piece.get("join", false)), "width": float(piece.get("width", Trench.WIDTH)),
			"depth": float(piece.get("depth", Trench.DEPTH)), "style": int(piece.get("style", TrenchStyle.Kind.HAND)), "braced": bool(piece.get("braced", false))})
	var used: Array[bool] = []
	used.resize(lines.size())
	var out: Array[Dictionary] = []
	for i in lines.size():
		if used[i]:
			continue
		used[i] = true
		var chain := {"line": (lines[i]["line"] as PackedVector3Array).duplicate(), "ramp_start": lines[i]["ramp_start"],
			"ramp_end": lines[i]["ramp_end"], "width": lines[i]["width"], "depth": lines[i]["depth"], "style": lines[i]["style"], "braced": lines[i]["braced"]}
		var members: Array[int] = [i]
		if bool(lines[i]["join"]):
			for at_end: bool in [true, false]:
				while true:
					var chain_line: PackedVector3Array = chain["line"]
					var tip := chain_line[chain_line.size() - 1] if at_end else chain_line[0]
					var touching: Array[int] = []
					for j in lines.size():
						# JUG-176: solo se unen las del mismo ancho y hondura.
						if members.has(j) or not bool(lines[j]["join"]) or int(lines[j]["style"]) != int(chain["style"]) or bool(lines[j]["braced"]) != bool(chain["braced"]) \
								or absf(float(lines[j]["width"]) - float(chain["width"])) > 0.05 								or absf(float(lines[j]["depth"]) - float(chain["depth"])) > 0.05:
							continue
						var other: PackedVector3Array = lines[j]["line"]
						if other[0].distance_to(tip) <= JOIN_DISTANCE or other[other.size() - 1].distance_to(tip) <= JOIN_DISTANCE:
							touching.append(j)
					if touching.size() != 1 or used[touching[0]]:
						break
					var j := touching[0]
					used[j] = true
					members.append(j)
					var other_line: PackedVector3Array = (lines[j]["line"] as PackedVector3Array).duplicate()
					# Se pega por la punta que toca (sin repetirla); la rampa que queda es la de su otra punta.
					var near_start := other_line[0].distance_to(tip) <= other_line[other_line.size() - 1].distance_to(tip)
					var far_ramp: float = lines[j]["ramp_end"] if near_start else lines[j]["ramp_start"]
					if not near_start:
						other_line.reverse()
					if at_end:
						for k in range(1, other_line.size()):
							chain_line.append(other_line[k])
						chain["ramp_end"] = far_ramp
					else:
						for k in range(1, other_line.size()):
							chain_line.insert(0, other_line[k])
						chain["ramp_start"] = far_ramp
					chain["line"] = chain_line
		out.append(chain)
	# Puntas dentro de otra trinchera (de las ya unidas).
	for n in out.size():
		var line: PackedVector3Array = out[n]["line"]
		for at_end: bool in [false, true]:
			var tip := line[line.size() - 1] if at_end else line[0]
			var inner := line[line.size() - 2] if at_end else line[1]
			var target := Vector3.INF
			var best := INF
			for m in out.size():
				if m == n:
					continue
				var reach := float(out[m]["width"]) * 0.5 + Trench.BATTER + TEE_MARGIN
				var closest := _closest_on_line(out[m]["line"], tip)
				var distance := GroundMath.flat_distance(closest, tip)
				if distance <= reach and distance <= best:
					best = distance
					target = closest
			# Sin otra trinchera cerca, o si llevarla al eje la dejaría casi sin largo, queda como está.
			if not target.is_finite() or GroundMath.flat_distance(target, inner) < float(out[n]["width"]) * 0.5 + Trench.BATTER:
				continue
			if at_end:
				line[line.size() - 1] = target
				out[n]["ramp_end"] = 0.0
			else:
				line[0] = target
				out[n]["ramp_start"] = 0.0
		out[n]["line"] = line
	return out


## Punto de la línea quebrada `line` (en el plano) más cercano a `point`.
static func _closest_on_line(line: PackedVector3Array, point: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_distance := INF
	var flat := GroundMath.flat(point)
	for i in range(1, line.size()):
		var closest := Geometry3D.get_closest_point_to_segment(flat, GroundMath.flat(line[i - 1]), GroundMath.flat(line[i]))
		var distance := closest.distance_to(flat)
		if distance < best_distance:
			best_distance = distance
			best = closest
	return best


## Quita la trinchera: su cuerpo, sus coberturas y su recorte (el terreno vuelve a estar entero). Las que
## se cruzaban con ella se rehacen (vuelven a tener sus paredes).
func remove_trench(trench: Trench) -> void:
	if not trenches.has(trench):
		return
	trenches.erase(trench)
	_dirty.erase(trench)
	# JUG-176: las que se juntaban con ella (las cercanas) recuperan sus paredes.
	for box in _boxes_of(trench):
		_mark_box(box)
	_drop_parts(trench)
	_drop_plan(trench)
	_boxes.erase(trench.trench_id)
	_apply_cutouts()
	navigation_dirty.emit()


func _drop_parts(trench: Trench) -> void:
	for index in TrenchChunk.count_of(trench):
		_drop_part(trench, index)
	_shown.erase(trench.trench_id)
	if cover != null:
		cover.prune_dead()


## Quita el trozo `index` de `trench` (sin tocar el recorte que se ve: _apply_cutouts).
func _drop_part(trench: Trench, index: int) -> void:
	var key := _key(trench, index)
	_queue.erase(key)
	if _shown.has(trench.trench_id):
		(_shown[trench.trench_id] as Dictionary).erase(index)
	if not _parts.has(key):
		return
	var part: Dictionary = _parts[key]
	_parts.erase(key)
	_bodies.erase(key)
	_grids_stale = true
	_sampler_stale = true
	var body: StaticBody3D = part["body"]
	body.get_parent().remove_child(body)
	body.queue_free()
	geometry_changed.emit(_chunk_box(trench, index))


static func _key(trench: Trench, index: int) -> String:
	return "%s:%d" % [trench.trench_id, index]


func _drop_plan(trench: Trench) -> void:
	if not _plans.has(trench.trench_id):
		return
	var view: MeshInstance3D = _plans[trench.trench_id]
	_plans.erase(trench.trench_id)
	view.queue_free()


## Cancela lo planeado sin empezar de `trench` (lo cavado se queda). Sin nada cavado, la quita entera.
## Devuelve si la trinchera sigue.
func cancel_planned(trench: Trench) -> bool:
	if not trench.is_dug():
		remove_trench(trench)
		return false
	for k in trench.section_count():
		if trench.is_section_planned(k):
			trench.gone[k] = 1
	trench.revision += 1
	mark_dirty(trench)
	return true


func clear_all() -> void:
	for trench in trenches.duplicate():
		remove_trench(trench)


## JUG-180 (D406): alto de la superficie de las trincheras en `point` (la rejilla de alturas de su malla, la misma
## que lee SolidField), o NAN si no hay trinchera allí. Para lo que se posa sin rayo (cascotes chicos, escombros).
func surface_height(point: Vector3) -> float:
	var out := NAN
	for entry: Array in _grids_at(point):
		var grid: Dictionary = entry[0]
		var ix := floori(point.x / SolidField.CELL) - int(grid["ix"])
		var iz := floori(point.z / SolidField.CELL) - int(grid["iz"])
		if ix < 0 or iz < 0 or ix >= int(grid["nx"]) or iz >= int(grid["nz"]):
			continue
		var h: float = (grid["heights"] as PackedFloat32Array)[iz * int(grid["nx"]) + ix]
		if not is_nan(h):
			out = h if is_nan(out) else minf(out, h)
	return out


## JUG-319: rejillas de alturas (y su cuerpo) que pueden tener a `point` o quedar a menos de EXACT_MARGIN_M.
func _grids_at(point: Vector3) -> Array:
	if _grids_stale:
		_grids_stale = false
		_grid_cells.clear()
		for body: StaticBody3D in _bodies.values():
			var grid: Dictionary = body.get_meta(SolidField.HEIGHTS_META, {})
			if grid.is_empty():
				continue
			var low := Vector2(int(grid["ix"]), int(grid["iz"])) * SolidField.CELL - Vector2.ONE * EXACT_MARGIN_M
			var high := low + Vector2(int(grid["nx"]), int(grid["nz"])) * SolidField.CELL + Vector2.ONE * EXACT_MARGIN_M * 2.0
			for cz in range(floori(low.y / GRID_CELL), floori(high.y / GRID_CELL) + 1):
				for cx in range(floori(low.x / GRID_CELL), floori(high.x / GRID_CELL) + 1):
					var cell := Vector2i(cx, cz)
					if not _grid_cells.has(cell):
						_grid_cells[cell] = []
					(_grid_cells[cell] as Array).append([grid, body])
	return _grid_cells.get(Vector2i(floori(point.x / GRID_CELL), floori(point.z / GRID_CELL)), [])


## JUG-330: el suelo de `ground_height` y `exact_height` para el código en C++, listo para usarse ya (quien lo pide llama a
## `end` al terminar). null sin la extensión.
func sampler(map: MapData) -> RefCounted:
	if _sampler == null:
		_sampler = NativeCode.make(&"GroundSampler")
		_sampler_stale = true
	if _sampler == null or not NativeCode.enabled:
		return null
	if _sampler_stale:
		_sampler_stale = false
		var grids: Array = []
		for body: StaticBody3D in _bodies.values():
			grids.append(body.get_meta(SolidField.HEIGHTS_META, {}))
		_sampler.call(&"set_grids", grids)
	_sampler.call(&"begin", map.heights, map.size_m, get_viewport().find_world_3d().direct_space_state if is_inside_tree() else null)
	return _sampler


## Suelo en `point`: el terreno, o el fondo de una trinchera si es más bajo.
func ground_height(map: MapData, point: Vector3) -> float:
	var ground := map.height_at(point)
	var trench := surface_height(point)
	return ground if is_nan(trench) else minf(ground, trench)


## JUG-284: suelo de verdad en `point` cerca de una trinchera (la rejilla de `ground_height` no trae el borde amontonado y en la
## pared promedia): rayo contra la geometría. Lejos de toda trinchera, el terreno. Solo dibujo; en el hilo principal.
const EXACT_MARGIN_M: float = 1.5
const EXACT_ABOVE_M: float = 0.7
func exact_height(map: MapData, point: Vector3) -> float:
	var ground := map.height_at(point)
	var near: StaticBody3D = null
	for entry: Array in _grids_at(point):
		var grid: Dictionary = entry[0]
		var corner := Vector2(int(grid["ix"]), int(grid["iz"])) * SolidField.CELL
		var size := Vector2(int(grid["nx"]), int(grid["nz"])) * SolidField.CELL
		if Rect2(corner, size).grow(EXACT_MARGIN_M).has_point(Vector2(point.x, point.z)):
			near = entry[1]
			break
	if near == null or not near.is_inside_tree():
		return ground
	var from := Vector3(point.x, ground + EXACT_ABOVE_M, point.z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (Trench.DEPTH + 4.0), 1)
	var hit := near.get_world_3d().direct_space_state.intersect_ray(query)
	return ground_height(map, point) if hit.is_empty() else float(hit["position"].y)


## Trinchera (cavada o planeada) bajo `point` (en el plano; hasta PICK_MARGIN fuera del borde), o null.
func trench_at(point: Vector3) -> Trench:
	for trench in trenches:
		for rect in _rects(trench, true):
			if MapTerrain.in_cutout([rect["cut"]] as Array[Dictionary], point, PICK_MARGIN):
				return trench
	return null


## Algo cambió en toda la trinchera: se rehace en el próximo paso físico.
func mark_dirty(trench: Trench) -> void:
	if not _dirty.has(trench):
		_dirty[trench] = {}
	var chunks: Dictionary = _dirty[trench]
	for index in TrenchChunk.count_of(trench):
		chunks[index] = true


## JUG-319: cambiaron las tiras de `from` a `to`: los trozos a los que llega su forma (una rampa más allá).
func mark_sections(trench: Trench, from: int, to: int) -> void:
	if not _dirty.has(trench):
		_dirty[trench] = {}
	var chunks: Dictionary = _dirty[trench]
	var reach := Trench.RAMP + Trench.SECTION
	for index in range(TrenchChunk.at(trench, from * Trench.SECTION - reach), TrenchChunk.at(trench, (to + 1) * Trench.SECTION + reach) + 1):
		chunks[index] = true


## Los trozos de cualquier trinchera cavada que tocan `box`.
func _mark_box(box: Rect2) -> void:
	for trench in trenches:
		if not trench.is_dug():
			continue
		var boxes := _boxes_of(trench)
		for index in boxes.size():
			if boxes[index].intersects(box):
				if not _dirty.has(trench):
					_dirty[trench] = {}
				(_dirty[trench] as Dictionary)[index] = true


## Cajas (en el plano) de los trozos de `trench`, con su parapeto y lo que cambian una unión.
func _boxes_of(trench: Trench) -> Array[Rect2]:
	if _boxes.has(trench.trench_id):
		return _boxes[trench.trench_id]
	var out: Array[Rect2] = []
	var reach := trench.half_top() + Trench.BERM_WIDTH + TrenchShape.OUTER_MARGIN + 0.1
	for index in TrenchChunk.count_of(trench):
		var a := index * TrenchShape.CHUNK
		var b := minf(a + TrenchShape.CHUNK, trench.length)
		var first := trench.point_at(a)
		var box := Rect2(Vector2(first.x, first.z), Vector2.ZERO)
		for s in trench.distances:
			if s > a and s < b:
				var p := trench.point_at(s)
				box = box.expand(Vector2(p.x, p.z))
		var last := trench.point_at(b)
		out.append(box.expand(Vector2(last.x, last.z)).grow(reach))
	_boxes[trench.trench_id] = out
	return out


## Cava `metres` en la tira `k` de `trench`. Devuelve lo cavado.
func dig(trench: Trench, k: int, metres: float) -> float:
	var before := trench.revision
	var done := trench.dig(k, metres)
	if trench.revision != before:
		mark_sections(trench, k, k)
	return done


## JUG-320 (D634): trabaja `share` en el refuerzo de la tira `k`. Devuelve lo trabajado.
func brace(trench: Trench, k: int, share: float) -> float:
	var before := trench.revision
	var done := trench.add_brace(k, share)
	if trench.revision != before:
		mark_sections(trench, k, k)
	return done


## Refuerza `trench` entera de una vez (creador de mapas y pruebas).
func brace_all(trench: Trench) -> void:
	for k in trench.section_count():
		brace(trench, k, 1.0)


## Avisa de las paredes de la tira `k` que ya no aguantan (antes aguantaban `left` y `right`).
func _report_broken(trench: Trench, k: int, left: float, right: float) -> void:
	if left > 0.0 and trench.brace_left[k] <= 0.0:
		brace_broken.emit(trench, k, true)
	if right > 0.0 and trench.brace_right[k] <= 0.0:
		brace_broken.emit(trench, k, false)


func _physics_process(_delta: float) -> void:
	_advance_batch(false)
	_drain_queue(APPLY_BUDGET_USEC)
	if _dirty.is_empty() or not _batch.is_empty():
		# JUG-328: ya empezó. Un mapa sin trincheras cavadas nunca lo apagaba y el primer derrumbe se ponía entero en un paso (40 ms).
		if _batch.is_empty() and _queue.is_empty():
			_boot = false
		return
	for trench: Trench in _dirty.keys():
		if trenches.has(trench) and not trench.has_sections():
			_dirty.erase(trench)
			remove_trench(trench)
			trench_destroyed.emit(trench)
	_start_batch(_dirty)
	if not async_builds:
		finish_jobs()


## Empieza a armar los trozos de `wanted` (Trench -> {trozo: true}) y los de las vecinas que se juntan con ellos.
func _start_batch(wanted: Dictionary) -> void:
	var first := wanted.duplicate()
	for trench: Trench in first:
		if not trenches.has(trench):
			continue
		var boxes := _boxes_of(trench)
		var chunks: Dictionary = first[trench]
		for other in trenches:
			if other == trench or not other.is_dug():
				continue
			var theirs := _boxes_of(other)
			for index: int in chunks:
				if index >= boxes.size():
					continue
				for n in theirs.size():
					if theirs[n].intersects(boxes[index]):
						if not wanted.has(other):
							wanted[other] = {}
						(wanted[other] as Dictionary)[n] = true
	var items: Array[Dictionary] = []
	var copies := {}
	var dug: Array[Trench] = []
	for trench in trenches:
		if trench.is_dug():
			copies[trench] = trench.snapshot()
			dug.append(copies[trench])
	var dropped := false
	for trench: Trench in wanted.keys():
		if not trenches.has(trench):
			continue
		_rebuild_plan(trench)
		if not copies.has(trench):
			if _shown.has(trench.trench_id):
				_drop_parts(trench)
				dropped = true
			continue
		for index: int in wanted[trench]:
			items.append({"trench": trench, "copy": copies[trench], "index": index, "cuts": TrenchChunk.cuts_of(trench, index)})
	wanted.clear()
	if dropped:
		_apply_cutouts()
		navigation_dirty.emit()
	if items.is_empty():
		_make_gone_craters()
		return
	# Copia del terreno (el arreglo se comparte por referencia: un cráter lo cambia mientras el hilo lo lee).
	var ground := MapData.new()
	ground.size_m = _map.size_m
	ground.heights = _map.heights.duplicate()
	var results: Array[Dictionary] = []
	results.resize(items.size())
	var contexts := {}
	var houses := _base_cutouts
	if _line_cache.size() > 200:
		_line_cache = {}
	var cache := _line_cache
	_batch = {"items": items, "results": results, "contexts": contexts, "group": -1}
	# Primero las líneas (las comparten todos los trozos), después cada trozo en su hilo.
	_batch["task"] = WorkerThreadPool.add_task(func() -> void:
		for item in items:
			var copy: Trench = item["copy"]
			if not contexts.has(copy):
				contexts[copy] = TrenchShape.prepare(ground, copy, dug, houses, cache), false, "Trench lines")


## Pasa la tanda a la etapa que sigue si terminó la que estaba (con `wait`, la espera hasta ponerla).
func _advance_batch(wait: bool) -> void:
	if _batch.is_empty():
		return
	if int(_batch["group"]) < 0:
		if not wait and not WorkerThreadPool.is_task_completed(_batch["task"]):
			return
		WorkerThreadPool.wait_for_task_completion(_batch["task"])
		var items: Array[Dictionary] = _batch["items"]
		var results: Array[Dictionary] = _batch["results"]
		var contexts: Dictionary = _batch["contexts"]
		var materials: Array[ShaderMaterial] = [earth_material(0), earth_material(1)]
		_batch["group"] = WorkerThreadPool.add_group_task(func(n: int) -> void:
			var copy: Trench = items[n]["copy"]
			results[n] = TrenchChunk.build(contexts[copy], items[n]["index"], materials[copy.style]), items.size(), -1, false, "Trench chunks")
		if not wait:
			return
	if not wait and not WorkerThreadPool.is_group_task_completed(_batch["group"]):
		return
	WorkerThreadPool.wait_for_group_task_completion(_batch["group"])
	var done := _batch
	_batch = {}
	_apply_visuals(done["items"], done["results"])


## Lo que se ve de la tanda, todo en el mismo paso: mallas, lo de encima y recortes del terreno.
func _apply_visuals(items: Array[Dictionary], results: Array[Dictionary]) -> void:
	for n in items.size():
		var trench: Trench = items[n]["trench"]
		var index: int = items[n]["index"]
		if not trenches.has(trench):
			continue
		var result := results[n]
		if result.get("mesh") == null:
			_drop_part(trench, index)
			_touched[trench] = true
			continue
		var key := _key(trench, index)
		var part := _part(trench, index)
		(part["mesh"] as MeshInstance3D).mesh = result["mesh"]
		var body: StaticBody3D = part["body"]
		var views: Dictionary = part["views"]
		for item: int in result["dressing"]:
			var view: MultiMeshInstance3D = views.get(item)
			var now := TrenchDressing.apply(view, item, result["dressing"][item])
			if now != null and view == null:
				body.add_child(now)
			views[item] = now
		if not _shown.has(trench.trench_id):
			_shown[trench.trench_id] = {}
		(_shown[trench.trench_id] as Dictionary)[index] = items[n]["cuts"]
		result["trench"] = trench
		result["index"] = index
		_queue.erase(key)
		_queue[key] = result
		_touched[trench] = true
	_apply_cutouts()
	_make_gone_craters()
	if _queue.is_empty():
		_all_applied()


## El trozo puesto (o uno nuevo, vacío).
func _part(trench: Trench, index: int) -> Dictionary:
	var key := _key(trench, index)
	if _parts.has(key):
		return _parts[key]
	var body := StaticBody3D.new()
	body.name = "Trench_%s_%d" % [trench.trench_id, index]
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.set_meta(NavTiles.LOOSE_EARTH_META, true)
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	body.add_child(mesh)
	var collider := CollisionShape3D.new()
	body.add_child(collider)
	_root.add_child(body)
	_bodies[key] = body
	var volumes: Array[CoverVolume] = []
	var nodes: Array[VaultLink] = []
	_parts[key] = {"trench": trench, "index": index, "body": body, "mesh": mesh, "collider": collider, "views": {},
		"cover": [], "links": [], "volumes": volumes, "nodes": nodes}
	return _parts[key]


## Pone colisiones, coberturas y enlaces de la cola hasta gastar `budget` µs (al empezar la partida, todo).
func _drain_queue(budget: int) -> void:
	if _queue.is_empty():
		return
	var start := Time.get_ticks_usec()
	while not _queue.is_empty():
		var key: String = _queue.keys()[0]
		var result: Dictionary = _queue[key]
		_queue.erase(key)
		_apply_physics(result["trench"], result["index"], result)
		if not _boot and Time.get_ticks_usec() - start > budget:
			break
	if _queue.is_empty():
		_all_applied()


func _all_applied() -> void:
	_boot = false
	if cover != null:
		cover.prune_dead()
	for trench: Trench in _touched:
		if trenches.has(trench):
			trench_changed.emit(trench)
	_touched.clear()
	navigation_dirty.emit()


func _apply_physics(trench: Trench, index: int, result: Dictionary) -> void:
	var part := _part(trench, index)
	var body: StaticBody3D = part["body"]
	# JUG-177 (D392): lo sólido para el humo y la onda, como rejilla de alturas (SolidField).
	body.set_meta(SolidField.HEIGHTS_META, result["grid"])
	_grids_stale = true
	_sampler_stale = true
	if solids != null:
		solids.register_heights(body)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(result["faces"])
	(part["collider"] as CollisionShape3D).shape = shape
	rebuilds += 1
	_apply_cover(trench, part, result["cover"])
	_apply_links(part, result["links"])
	var box := _chunk_box(trench, index)
	_wake_soldiers(box)
	geometry_changed.emit(box)


## Coberturas del trozo: las que no se movieron quedan (quien las tenía reservadas las conserva).
func _apply_cover(trench: Trench, part: Dictionary, boxes: Array[Dictionary]) -> void:
	if cover == null:
		return
	var old: Array = part["cover"]
	var volumes: Array[CoverVolume] = part["volumes"]
	var same := old.size() == boxes.size() and volumes.size() == boxes.size()
	if same:
		for n in boxes.size():
			if not (old[n]["position"] as Vector3).is_equal_approx(boxes[n]["position"]) \
					and ((old[n]["position"] as Vector3).distance_to(boxes[n]["position"]) > 0.04 or (old[n]["size"] as Vector3).distance_to(boxes[n]["size"]) > 0.05):
				same = false
				break
	if same:
		return
	var body: StaticBody3D = part["body"]
	for volume in volumes:
		if is_instance_valid(volume):
			body.remove_child(volume)
			volume.queue_free()
	volumes.clear()
	part["cover"] = boxes
	for box in boxes:
		var volume := CoverVolume.new()
		volume.name = "Cover%d" % _cover_serial
		volume.box_size = box["size"]
		var depths: Array[float] = [trench.width * 0.5]
		volume.depths = depths
		body.add_child(volume)
		volume.global_transform = Transform3D(box["basis"], box["position"])
		cover.add_volume(volume, "%s#%d" % [trench.trench_id, _cover_serial])
		volumes.append(volume)
		_cover_serial += 1


## Enlaces para trepar del trozo (JUG-176, D391): se cruzan despacio (CLIMB_SECONDS) y solo si ahorran CLIMB_COST m de
## ruta (las rampas siguen siendo el camino normal).
func _apply_links(part: Dictionary, specs: Array[Dictionary]) -> void:
	var old: Array = part["links"]
	var nodes: Array[VaultLink] = part["nodes"]
	if old.size() == specs.size() and nodes.size() == specs.size():
		var same := true
		for n in specs.size():
			same = same and (old[n]["start"] as Vector3).distance_to(specs[n]["start"]) < 0.05 and (old[n]["end"] as Vector3).distance_to(specs[n]["end"]) < 0.05
		if same:
			return
	for link in nodes:
		if is_instance_valid(link):
			link.queue_free()
	nodes.clear()
	part["links"] = specs
	for spec in specs:
		var link := VaultLink.new()
		link.name = "Climb"
		link.bidirectional = true
		link.enter_cost = CLIMB_COST
		link.crossing_seconds = CLIMB_SECONDS
		link.min_saving = CLIMB_COST
		link.navigation_layers = VaultLink.NAV_LAYER
		link.obstacle_height = spec["depth"]
		link.obstacle_depth = spec["span"]
		link.crossing = spec["crossing"]
		link.normal = spec["normal"]
		link.span_center = link.crossing
		link.half_span = CLIMB_HALF_SPAN
		link.rim_back = spec["rim"]
		(part["body"] as StaticBody3D).add_child(link)
		link.global_transform = Transform3D.IDENTITY
		link.start_position = spec["start"]
		link.end_position = spec["end"]
		nodes.append(link)


## Caja (en el mundo) del trozo `index`.
func _chunk_box(trench: Trench, index: int) -> AABB:
	var flat := _boxes_of(trench)[index]
	var middle := _map.height_at(Vector3(flat.get_center().x, 0, flat.get_center().y))
	var tall := trench.depth + 2.0
	return AABB(Vector3(flat.position.x, middle - tall, flat.position.y), Vector3(flat.size.x, tall * 2.0, flat.size.y))


## Rehace ya, entera, la geometría de `trench`.
func rebuild(trench: Trench) -> void:
	finish_jobs()
	mark_dirty(trench)
	var wanted := {trench: _dirty[trench]}
	_dirty.erase(trench)
	_start_batch(wanted)
	finish_jobs()


## Espera lo que está en marcha y lo pone entero (al salir, o para medir).
func finish_jobs() -> void:
	_advance_batch(true)
	_drain_queue(1 << 60)


func _exit_tree() -> void:
	if _batch.is_empty():
		return
	if int(_batch["group"]) < 0:
		WorkerThreadPool.wait_for_task_completion(_batch["task"])
	else:
		WorkerThreadPool.wait_for_group_task_completion(_batch["group"])
	_batch = {}


## Los soldados que están en la zona vuelven a buscar el suelo (lo cavado baja bajo sus pies).
func _wake_soldiers(box: AABB) -> void:
	for soldier in soldiers:
		if is_instance_valid(soldier) and soldier.is_inside_tree() and box.has_point(soldier.global_position):
			soldier.ground_changed()


## Banda en el suelo sobre lo planeado sin empezar (solo se dibuja).
func _rebuild_plan(trench: Trench) -> void:
	var faces := PackedVector3Array()
	var top := trench.half_top()
	for r in _rects(trench, true, true):
		var a: Vector3 = r["a"]
		var dir: Vector3 = r["dir"]
		var left: Vector3 = r["left"]
		var ts := _steps(r["t0c"], r["t1c"], 1.0)
		for n in range(1, ts.size()):
			var p0 := a + dir * float(ts[n - 1])
			var p1 := a + dir * float(ts[n])
			for side in [1.0, -1.0]:
				var corners := [_lifted(p0 + left * top * side), _lifted(p0), _lifted(p1), _lifted(p1 + left * top * side)]
				faces.append_array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]])
	if faces.is_empty():
		_drop_plan(trench)
		return
	var view: MeshInstance3D = _plans.get(trench.trench_id)
	if view == null:
		view = MeshInstance3D.new()
		view.name = "Plan_%s" % trench.trench_id
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(view)
		_plans[trench.trench_id] = view
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _plan_material == null:
		_plan_material = StandardMaterial3D.new()
		_plan_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_plan_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_plan_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_plan_material.albedo_color = PLAN_COLOR
	mesh.surface_set_material(0, _plan_material)
	view.mesh = mesh


func _lifted(point: Vector3) -> Vector3:
	return Vector3(point.x, _map.height_at(point) + PLAN_LIFT, point.z)


## Banda de lo planeado de `trench` (null si no queda nada planeado).
func plan_view_of(trench: Trench) -> MeshInstance3D:
	return _plans.get(trench.trench_id)


## Cuerpo del primer trozo de `trench` que hay (null si aún no se cavó).
func body_of(trench: Trench) -> StaticBody3D:
	for index in TrenchChunk.count_of(trench):
		if _bodies.has(_key(trench, index)):
			return _bodies[_key(trench, index)]
	return null


## Coberturas de `trench` puestas ahora.
func cover_volumes_of(trench: Trench) -> Array[CoverVolume]:
	var out: Array[CoverVolume] = []
	for index in TrenchChunk.count_of(trench):
		if _parts.has(_key(trench, index)):
			out.append_array(_parts[_key(trench, index)]["volumes"])
	return out


## La superficie entera de `trench` como una sola pieza (medidas y capturas): ver TrenchShape.build.
func build_faces(trench: Trench) -> Dictionary:
	var dug: Array[Trench] = []
	for other in trenches:
		if other.is_dug():
			dug.append(other)
	if not dug.has(trench):
		dug.append(trench)
	var shape := TrenchShape.build(_map, trench, dug, _base_cutouts)
	shape["all"] = shape["faces"]
	return shape


## `count` + 1 valores de `from` a `to`, con `count` para que los pasos midan como mucho SAMPLE m sobre
## `length` m.
static func _steps(from: float, to: float, length: float) -> Array[float]:
	var count := maxi(1, ceili(absf(to - from) * length / SAMPLE))
	var out: Array[float] = []
	for n in count + 1:
		out.append(lerpf(from, to, float(n) / count))
	return out


## Lo cavado a la distancia `s`, que en las puntas de la trinchera baja a cero (la rampa empieza a ras
## del suelo: un escalón despegaba del suelo a quien entraba).
## Profundidad del fondo en `s`: lo cavado, en rampa (RAMP) hacia los extremos de la trinchera y hacia los
## bordes de su tramo de tiras abiertas (JUG-119: se puede entrar y salir de lo cavado a medias; al juntarse
## dos tramos, la rampa entre ellos desaparece), y sin más pendiente que la rampa entre tiras abiertas.
static func depth_at(trench: Trench, s: float) -> float:
	return _depth_at(trench, s)


static func _depth_at(trench: Trench, s: float) -> float:
	var count := trench.section_count()
	var k := clampi(floori(s / Trench.SECTION), 0, count - 1)
	var start := 0.0
	var end := trench.length
	# JUG-178 (D398): una tira derrumbada (o sin cavar) no tiene hueco. Antes, una derrumbada conservaba lo
	# cavado y la malla seguía honda bajo el terreno que ya no estaba recortado: un techo invisible (los
	# cascotes quedaban flotando sobre la trinchera).
	if not trench.is_section_open(k):
		return 0.0
	if trench.is_section_open(k):
		var lo := k
		while lo > 0 and trench.is_section_open(lo - 1) and (k - lo) * Trench.SECTION < Trench.RAMP:
			lo -= 1
		if lo > 0 and not trench.is_section_open(lo - 1):
			start = lo * Trench.SECTION
		var hi := k
		while hi < count - 1 and trench.is_section_open(hi + 1) and (hi - k) * Trench.SECTION < Trench.RAMP:
			hi += 1
		if hi < count - 1 and not trench.is_section_open(hi + 1):
			end = minf(trench.length, (hi + 1) * Trench.SECTION)
	# JUG-175 (D383): en las puntas de la trinchera, su propia rampa (0: sin rampa, pared recta).
	var to_start := INF
	var start_ramp := trench.ramp_start if start <= 0.0 else Trench.RAMP
	if start_ramp > 0.0:
		to_start = (s - start) / start_ramp
	var to_end := INF
	var end_ramp := trench.ramp_end if end >= trench.length else Trench.RAMP
	if end_ramp > 0.0:
		to_end = (end - s) / end_ramp
	var depth := minf(trench.sample(trench.dug, s), trench.depth * minf(to_start, to_end))
	# Sin más pendiente que la rampa respecto a las tiras abiertas de al lado: a medio cavar, una tira que
	# acabó antes (las de la rampa del extremo) no deja un hoyo de paredes empinadas en el fondo (además,
	# el horneado de navegación daba aristas superpuestas en esos hoyos).
	var window := ceili(Trench.RAMP / Trench.SECTION)
	for j in range(maxi(0, k - window), mini(count, k + window + 1)):
		if j != k and trench.is_section_open(j):
			depth = minf(depth, trench.dug[j] + absf(s - trench.section_distance(j)) * trench.depth / Trench.RAMP)
	return maxf(0.0, depth)


## Rectángulos (en el plano) de los tramos: {index, a, dir, left, length}, el borde de arriba (t0c, t1c:
## alargado top_half en los codos; el fondo llega hasta él), el recorte del
## terreno ("cut") y la franja sin pasto con el parapeto ("grass").
## JUG-119: solo las tiras que existen (`with_planned`: también las planeadas; `only_planned`: solo las
## planeadas), en piezas de tiras seguidas; una pieza se alarga en un codo solo si sigue al otro lado.
func _rects(trench: Trench, with_planned: bool = false, only_planned: bool = false) -> Array[Dictionary]:
	return rects_of(trench, with_planned, only_planned)


## JUG-176: como `_rects`, sin servicio (también en el creador).
static func rects_of(trench: Trench, with_planned: bool = false, only_planned: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var last := trench.segment_count() - 1
	var top := trench.half_top()
	var count := trench.section_count()
	var wanted := func(k: int) -> bool:
		if only_planned:
			return trench.is_section_planned(k)
		return trench.is_section_open(k) or (with_planned and trench.is_section_planned(k))
	for i in trench.segment_count():
		var a := trench.points[i]
		var b := trench.points[i + 1]
		var seg_length := a.distance_to(b)
		var dir := (b - a) / maxf(seg_length, 0.001)
		var d0 := trench.distances[i]
		var d1 := trench.distances[i + 1]
		var pieces: Array[Vector2] = []
		var start := -1.0
		for k in range(clampi(floori(d0 / Trench.SECTION), 0, count - 1), clampi(ceili(d1 / Trench.SECTION), 1, count)):
			var from := maxf(k * Trench.SECTION, d0) - d0
			if wanted.call(k):
				if start < 0.0:
					start = from
			elif start >= 0.0:
				pieces.append(Vector2(start, from))
				start = -1.0
		if start >= 0.0:
			pieces.append(Vector2(start, seg_length))
		for piece in pieces:
			var before := clampi(floori((d0 - 0.01) / Trench.SECTION), 0, count - 1)
			var after := clampi(floori((d1 + 0.01) / Trench.SECTION), 0, count - 1)
			var t0c: float = -top if piece.x <= 0.001 and i > 0 and wanted.call(before) else piece.x
			var t1c: float = seg_length + top if piece.y >= seg_length - 0.001 and i < last and wanted.call(after) else piece.y
			if t1c - t0c < MIN_PIECE:
				continue
			var middle := a + dir * ((t0c + t1c) * 0.5)
			var yaw := atan2(-dir.z, dir.x)
			out.append({"index": i, "a": a, "dir": dir, "left": Vector3.UP.cross(dir), "length": seg_length,
				"t0c": t0c, "t1c": t1c,
				"cut": {"center": Vector2(middle.x, middle.z), "half": Vector2((t1c - t0c) * 0.5 + CUT_MARGIN, top + CUT_MARGIN), "yaw": yaw},
				"grass": {"center": Vector2(middle.x, middle.z), "half": Vector2((t1c - t0c) * 0.5 + Trench.BERM_WIDTH, top + Trench.BERM_WIDTH), "yaw": yaw}})
	return out


## Enlaces para trepar de `trench` (los de su cuerpo).
func climb_links_of(trench: Trench) -> Array[VaultLink]:
	var out: Array[VaultLink] = []
	for index in TrenchChunk.count_of(trench):
		if _parts.has(_key(trench, index)):
			out.append_array(_parts[_key(trench, index)]["nodes"])
	return out


## Recortes del terreno: las plantas de siempre más los tramos de las trincheras ya empezadas; y el pasto
## fuera de la trinchera y su parapeto.
func _apply_cutouts() -> void:
	var list := _base_cutouts.duplicate()
	var grass: Array[Dictionary] = []
	for trench in trenches:
		var shown: Dictionary = _shown.get(trench.trench_id, {})
		for index in TrenchChunk.count_of(trench):
			if not shown.has(index):
				continue
			for cut: Dictionary in shown[index]["cut"]:
				list.append(cut)
			for strip: Dictionary in shown[index]["grass"]:
				grass.append(strip)
	_terrain.set_cutouts(list)
	_terrain.set_grass_clear(grass)


## Material de la tierra (JUG-177, D396): trench_earth.gdshader con la tierra de la biblioteca en paredes y
## parapeto y el barro procedural del juego (con charcos) en el fondo; sin texturas, el color de la tierra.
## JUG-319: uno por tipo de trinchera.
func earth_material(style: int = TrenchStyle.Kind.HAND) -> ShaderMaterial:
	return trench_material(style)


static var _style_materials: Array[ShaderMaterial] = []


## El de `shared_earth_material` con las capas de tierra y las marcas de pala o de cuchara (también en el creador).
static func trench_material(style: int) -> ShaderMaterial:
	if _style_materials.is_empty():
		for kind in TrenchStyle.SHAPES.size():
			var material := shared_earth_material().duplicate() as ShaderMaterial
			material.set_shader_parameter("layered", true)
			material.set_shader_parameter("machine", kind == TrenchStyle.Kind.MACHINE)
			_style_materials.append(material)
	return _style_materials[clampi(style, 0, _style_materials.size() - 1)]


## JUG-178 (D402): cuánta agua hay en el fondo de las trincheras: 0 seco, 0,5 lo de siempre, 1 inundado (los
## charcos crecen hasta cubrir el fondo). Para cuando haya lluvia o estaciones; hoy nadie lo cambia.
static func set_water(amount: float) -> void:
	for style in TrenchStyle.SHAPES.size():
		trench_material(style).set_shader_parameter("water_amount", clampf(amount, 0.0, 1.0))
	shared_earth_material().set_shader_parameter("water_amount", clampf(amount, 0.0, 1.0))


## JUG-176: el mismo material en la partida y en el creador.
static func shared_earth_material() -> ShaderMaterial:
	if _shared_material != null:
		return _shared_material
	_shared_material = ShaderMaterial.new()
	_shared_material.shader = EARTH_SHADER
	_shared_material.set_shader_parameter("earth_color", EARTH_COLOR)
	var earth := TextureLibrary.get_entry(TextureLibrary.first_downloaded(MUD_CATEGORY))
	if earth != null and not earth.albedo_path.is_empty():
		_shared_material.set_shader_parameter("has_earth", true)
		_shared_material.set_shader_parameter("earth_albedo", load(earth.albedo_path))
		_shared_material.set_shader_parameter("earth_tile_m", MUD_TILE_M)
		# JUG-179 (D404): la tierra removida, al tamaño de la de los cráteres (misma textura: la primera de la categoría).
		_shared_material.set_shader_parameter("soil_tile_m", MapTerrain.CRATER_SOIL_TILE_M)
		if not earth.roughness_path.is_empty():
			_shared_material.set_shader_parameter("has_earth_rough", true)
			_shared_material.set_shader_parameter("earth_rough", load(earth.roughness_path))
	var mud := _procedural_mud()
	if mud != null and not mud.albedo_path.is_empty():
		_shared_material.set_shader_parameter("has_mud", true)
		_shared_material.set_shader_parameter("mud_albedo", load(mud.albedo_path))
		_shared_material.set_shader_parameter("mud_tile_m", mud.tile_m if mud.tile_m > 0.0 else WET_MUD_TILE_M)
		if not mud.normal_path.is_empty():
			_shared_material.set_shader_parameter("has_mud_normal", true)
			_shared_material.set_shader_parameter("mud_normal", load(mud.normal_path))
		if not mud.roughness_path.is_empty():
			_shared_material.set_shader_parameter("has_mud_rough", true)
			_shared_material.set_shader_parameter("mud_rough", load(mud.roughness_path))
	return _shared_material


## JUG-177: el «Barro» procedural del juego (manchas mojadas); si no está, cualquier barro de la biblioteca.
static func _procedural_mud() -> TextureLibrary.Entry:
	var fallback: TextureLibrary.Entry = null
	for id in TextureLibrary.ids(MUD_CATEGORY):
		var entry := TextureLibrary.get_entry(id)
		if entry == null:
			continue
		if entry.procedural:
			return entry
		if fallback == null:
			fallback = entry
	return fallback


## Cráteres poco hondos donde desaparecieron tiras (ya sin recorte, así que CraterService sí cava), y los
## soldados que estaban de pie en ellas quedan sobre el suelo nuevo.
func _make_gone_craters() -> void:
	if _pending_gone.is_empty():
		return
	var made: Array[Vector3] = []
	for entry in _pending_gone:
		var point: Vector3 = entry["point"]
		var near := false
		for other in made:
			if GroundMath.flat_distance(other, point) < GONE_CRATER_SPACING:
				near = true
		if not near and _craters != null:
			_craters.make_crater("%s%s-%d" % [GONE_PREFIX, entry["trench_id"], entry["k"]], _map.on_ground(point),
				GONE_CRATER_RADIUS, GONE_CRATER_DEPTH)
			made.append(point)
		var direction: Vector3 = entry["direction"]
		var left := Vector3.UP.cross(direction)
		for soldier in soldiers:
			if not is_instance_valid(soldier) or not soldier.is_inside_tree():
				continue
			var d := soldier.global_position - point
			if absf(d.dot(left)) > Trench.top_half() + PICK_MARGIN or absf(d.dot(direction)) > Trench.SECTION:
				continue
			var ground := _map.height_at(soldier.global_position)
			if soldier.global_position.y < ground - 0.05:
				soldier.global_position.y = ground + 0.02
				soldier.ground_changed()
	_pending_gone.clear()


## Tiras dentro del alcance de cada explosión: tierra contra sus paredes.
func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	if report.definition == null or report.definition.charge_kg <= 0.0:
		return
	collapse_at(report.origin, report.definition.charge_kg)
	_shake_edges(report.origin, REACH_PER_K * pow(report.definition.charge_kg, 1.0 / 3.0))


## JUG-319: más allá del derrumbe la sacudida suelta algún terrón del borde, cada vez menos cuanto más lejos.
func _shake_edges(origin: Vector3, reach: float) -> void:
	if litter == null:
		return
	var far := reach * TrenchLitter.SHAKE_REACH
	var from := Vector2(origin.x, origin.z)
	for trench in trenches:
		if not trench.centers_box().grow(far).has_point(from):
			continue
		var centers := trench.centers()
		for n in trench.section_count():
			var d := centers[n].distance_to(from)
			if d < reach or d > far or not trench.is_section_open(n) or trench.roofed or trench.brace_left[n] > 0.0:
				continue
			var share := 0.09 * (1.0 - (d - reach) / (far - reach))
			litter.crumble(trench, n, share, share)


## Derrumbe por una carga de `charge_kg` en `origin`. Devuelve cuántas tiras recibieron tierra.
func collapse_at(origin: Vector3, charge_kg: float) -> int:
	var k := pow(charge_kg, 1.0 / 3.0)
	var reach := REACH_PER_K * k
	var touched := 0
	var flat_origin := Vector2(origin.x, origin.z)
	for trench in trenches:
		# JUG-320: el hueco de un refugio lo castiga TrenchShelters.
		if (trench.roofed and trench.is_dug()) or not trench.centers_box().grow(reach).has_point(flat_origin):
			continue
		var changed := false
		var centers := trench.centers()
		for n in trench.section_count():
			if trench.gone[n] != 0 or centers[n].distance_squared_to(flat_origin) > reach * reach:
				continue
			var planned := trench.is_section_planned(n)
			var s := trench.section_distance(n)
			var center := trench.point_at(s)
			var flat := Vector3(origin.x - center.x, 0.0, origin.z - center.z)
			var d := flat.length()
			if d > reach or absf(origin.y - _map.height_at(center)) > reach:
				continue
			var amount := trench.depth * minf(MAX_COLLAPSE, COLLAPSE_PER_K2 * k * k * (1.0 - d / reach))
			var left := Vector3.UP.cross(trench.direction_at(s))
			var offset := flat.dot(left)
			var inside := absf(offset) < trench.width * 0.5
			var near_left := offset > 0.0
			var to_left := amount if inside or near_left else amount * FAR_SIDE
			var to_right := amount if inside or not near_left else amount * FAR_SIDE
			if not planned:
				var before := trench.revision
				var strong := Vector2(trench.brace_left[n], trench.brace_right[n])
				trench.collapse(n, to_left, to_right)
				if trench.revision != before:
					touched += 1
					changed = true
					mark_sections(trench, n, n)
					if litter != null:
						litter.crumble(trench, n, to_left * (Trench.BRACE_LEAK if trench.brace_left[n] > 0.0 else 1.0),
							to_right * (Trench.BRACE_LEAK if trench.brace_right[n] > 0.0 else 1.0))
				_report_broken(trench, n, strong.x, strong.y)
				# Reforzada, tarda mucho más en desaparecer.
				if minf(strong.x, strong.y) > 0.0:
					trench.wear[n] -= maxf(to_left, to_right) / Trench.DEPTH * (1.0 - Trench.BRACED_WEAR)
			# JUG-119: desgaste; con WEAR_LIMIT la tira desaparece entre los cráteres. Lo planeado sin empezar
			# también: en suelo destrozado ya no se cava (se quita del plan, sin cráter propio).
			if planned:
				trench.wear[n] += maxf(to_left, to_right) / Trench.DEPTH
				if trench.wear[n] >= Trench.WEAR_LIMIT:
					trench.gone[n] = 1
					trench.revision += 1
					changed = true
					mark_sections(trench, n, n)
				continue
			trench.wear[n] += maxf(to_left, to_right) / Trench.DEPTH
			if trench.wear[n] >= Trench.WEAR_LIMIT and trench.gone[n] == 0:
				trench.gone[n] = 1
				trench.revision += 1
				sections_destroyed += 1
				changed = true
				mark_sections(trench, n, n)
				_pending_gone.append({"trench_id": trench.trench_id, "k": n, "point": center, "direction": trench.direction_at(s)})
		if changed:
			collapses += 1
	return touched


## JUG-269 (D529): un vehículo pisa el borde de una trinchera: la pared de ese lado se desmorona hacia adentro.
## `center`, `forward` (xz), `length` y `width`: el rectángulo que pisa la oruga; `share`: qué parte de una pasada
## (lo que avanzó / largo). Una pasada entera echa CRUSH_PER_PASS × hondo contra la pared (más cuanto más cerca del
## borde); cruzarla de lado a lado derrumba las dos. Devuelve cuántas tiras recibieron tierra.
func crumble_edge(center: Vector3, forward: Vector2, length: float, width: float, share: float) -> int:
	if share <= 0.0 or trenches.is_empty():
		return 0
	var dir := forward.normalized()
	var samples: Array[Vector2] = []
	var steps := maxi(1, ceili(length / Trench.SECTION))
	for i in steps + 1:
		var along := -length * 0.5 + length * float(i) / steps
		for lateral: float in [-width * 0.5, 0.0, width * 0.5]:
			samples.append(Vector2(center.x, center.z) + dir * along + Vector2(-dir.y, dir.x) * lateral)
	var touched := 0
	var flat_center := Vector2(center.x, center.z)
	var near_enough := (length + width) * 0.5 + Trench.MAX_WIDTH + EDGE_REACH_M + 1.0
	for trench in trenches:
		if trench.roofed or not trench.centers_box().grow(near_enough).has_point(flat_center):
			continue
		var changed := false
		var centers := trench.centers()
		for n in trench.section_count():
			if not trench.is_section_open(n) or centers[n].distance_squared_to(flat_center) > near_enough * near_enough:
				continue
			var s := trench.section_distance(n)
			var c := trench.point_at(s)
			var d3 := trench.direction_at(s)
			var d := Vector2(d3.x, d3.z).normalized()
			var left := Vector2(-d.y, d.x)
			var best_left := 0.0
			var best_right := 0.0
			for q in samples:
				var rel := q - Vector2(c.x, c.z)
				if absf(rel.dot(d)) > Trench.SECTION * 0.5 + 0.05:
					continue
				var o := rel.dot(left)
				var from_edge := absf(o) - trench.width * 0.5 - Trench.BATTER
				if from_edge > EDGE_REACH_M or from_edge < -trench.width * 0.5:
					continue
				var weight := 1.0 - clampf(from_edge / EDGE_REACH_M, 0.0, 1.0)
				# ¿Qué pared? La del lado del punto (adentro de la zanja: la del lado por el que entró, ambas a medias).
				if o >= 0.0:
					best_left = maxf(best_left, weight)
				else:
					best_right = maxf(best_right, weight)
			if best_left <= 0.0 and best_right <= 0.0:
				continue
			var amount := CRUSH_PER_PASS * trench.depth * share
			var before := trench.revision
			var strong := Vector2(trench.brace_left[n], trench.brace_right[n])
			trench.collapse(n, amount * best_left, amount * best_right)
			_report_broken(trench, n, strong.x, strong.y)
			if trench.revision != before:
				touched += 1
				changed = true
				mark_sections(trench, n, n)
				if litter != null:
					litter.crumble(trench, n, amount * best_left * 2.0, amount * best_right * 2.0)
		if changed:
			edge_crumbles += 1
	return touched


func _mark_near(point: Vector3, reach: float) -> void:
	_mark_box(Rect2(point.x - reach, point.z - reach, reach * 2.0, reach * 2.0))


func capture_field() -> Array:
	var out: Array = []
	for trench in trenches:
		out.append(trench.to_dict())
	return out


func restore_field(list: Array) -> void:
	for data: Variant in list:
		if not data is Dictionary:
			continue
		var trench := Trench.from_dict(data)
		if trench.segment_count() < 1:
			continue
		_serial += 1
		trench.trench_id = "%s-%d" % [ID_PREFIX, _serial]
		trenches.append(trench)
		mark_dirty(trench)
