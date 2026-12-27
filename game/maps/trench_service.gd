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
## - Al cambiar la geometría de una trinchera, los soldados que están en ella vuelven a buscar el suelo
##   (Soldier.ground_changed): bajan con lo que se cava.

signal trench_changed(trench: Trench)
## JUG-177 (D393): la zona del mundo cuya geometría cambió (solo las tiras que cambiaron desde la última
## superficie aplicada, con su pared, parapeto y unión con las vecinas). Quien copia lo sólido (humo, onda)
## rehace solo esa zona: antes se rehacía la trinchera entera tras cada bomba.
signal geometry_changed(box: AABB)
signal trench_destroyed(trench: Trench)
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
const TEE_MARGIN: float = Trench.BERM_WIDTH

## JUG-269: veces que un vehículo derrumbó un borde (pruebas).
var edge_crumbles: int = 0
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
var _bodies: Dictionary = {} # trench_id -> StaticBody3D
var _dirty: Dictionary = {} # Trench -> true
var _serial: int = 0
var _material: ShaderMaterial
static var _shared_material: ShaderMaterial
var _plan_material: StandardMaterial3D
var _plans: Dictionary = {} # trench_id -> MeshInstance3D
var _craters: CraterService
## Tiras desaparecidas que aún esperan su cráter: [{trench_id, k, point}].
var _pending_gone: Array[Dictionary] = []
var _cut_signature: String = ""
## JUG-176: cajas de las trincheras quitadas desde el último paso (las cercanas se rehacen).
var _removed_boxes: Array[Rect2] = []
## JUG-177: estado de las tiras con que se armó la última superficie aplicada de cada trinchera.
var _applied: Dictionary = {} # trench_id -> {dug, fill_left, fill_right, gone}
## JUG-176 (D387): en la partida, la superficie se arma en otro hilo (TrenchShape.prepare/build_prepared) y se
## aplica cuando está, junto con el recorte del terreno de ese momento (el hueco y la tierra aparecen
## juntos). Las pruebas lo apagan para medir en el mismo cuadro.
static var async_builds: bool = true
var _jobs: Dictionary = {} # Trench -> {task, result, cuts}
## Recortes y franjas sin pasto que se ven de cada trinchera (los de su última superficie aplicada).
var _shown: Dictionary = {} # trench_id -> {cut: Array, grass: Array}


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
			_mark_near(point, radius + Trench.top_half() + Trench.BERM_WIDTH))


## Trinchera nueva con el trazado `line` (puntos en el suelo). Sin cavar: no cambia nada del mundo hasta
## que se cava.
func add_trench(line: PackedVector3Array) -> Trench:
	_serial += 1
	var trench := Trench.create("%s-%d" % [ID_PREFIX, _serial], line)
	if trench.segment_count() < 1:
		return null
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
		var trench := add_trench(joined["line"])
		if trench == null:
			continue
		trench.ramp_start = float(joined["ramp_start"])
		trench.ramp_end = float(joined["ramp_end"])
		trench.width = clampf(float(joined.get("width", Trench.WIDTH)), Trench.MIN_WIDTH, Trench.MAX_WIDTH)
		trench.depth = clampf(float(joined.get("depth", Trench.DEPTH)), Trench.MIN_DEPTH, Trench.DEPTH)
		trench.author = true
		trench.dig_all()
		obstacles.clear_blocked(trench)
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
			"depth": float(piece.get("depth", Trench.DEPTH))})
	var used: Array[bool] = []
	used.resize(lines.size())
	var out: Array[Dictionary] = []
	for i in lines.size():
		if used[i]:
			continue
		used[i] = true
		var chain := {"line": (lines[i]["line"] as PackedVector3Array).duplicate(), "ramp_start": lines[i]["ramp_start"],
			"ramp_end": lines[i]["ramp_end"], "width": lines[i]["width"], "depth": lines[i]["depth"]}
		var members: Array[int] = [i]
		if bool(lines[i]["join"]):
			for at_end: bool in [true, false]:
				while true:
					var chain_line: PackedVector3Array = chain["line"]
					var tip := chain_line[chain_line.size() - 1] if at_end else chain_line[0]
					var touching: Array[int] = []
					for j in lines.size():
						# JUG-176: solo se unen las del mismo ancho y hondura.
						if members.has(j) or not bool(lines[j]["join"]) or absf(float(lines[j]["width"]) - float(chain["width"])) > 0.05 								or absf(float(lines[j]["depth"]) - float(chain["depth"])) > 0.05:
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
	_removed_boxes.append(_reach_box(trench))
	_shown.erase(trench.trench_id)
	trenches.erase(trench)
	_dirty.erase(trench)
	_drop_body(trench)
	_drop_plan(trench)
	# JUG-176: las que se juntaban con ella (las cercanas) recuperan sus paredes.
	var gone := _removed_boxes[-1]
	for other in trenches:
		if other.is_dug() and _reach_box(other).intersects(gone):
			mark_dirty(other)
	_apply_cutouts()
	navigation_dirty.emit()


func _drop_body(trench: Trench) -> void:
	_applied.erase(trench.trench_id)
	if not _bodies.has(trench.trench_id):
		return
	geometry_changed.emit(_whole_box(trench))
	var body: StaticBody3D = _bodies[trench.trench_id]
	_bodies.erase(trench.trench_id)
	body.get_parent().remove_child(body)
	body.queue_free()
	if cover != null:
		cover.prune_dead()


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
	for body: StaticBody3D in _bodies.values():
		if not is_instance_valid(body):
			continue
		var grid: Dictionary = body.get_meta(SolidField.HEIGHTS_META, {})
		if grid.is_empty():
			continue
		var ix := floori(point.x / SolidField.CELL) - int(grid["ix"])
		var iz := floori(point.z / SolidField.CELL) - int(grid["iz"])
		if ix < 0 or iz < 0 or ix >= int(grid["nx"]) or iz >= int(grid["nz"]):
			continue
		var h: float = (grid["heights"] as PackedFloat32Array)[iz * int(grid["nx"]) + ix]
		if not is_nan(h):
			out = h if is_nan(out) else minf(out, h)
	return out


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
	for body: StaticBody3D in _bodies.values():
		if not is_instance_valid(body):
			continue
		var grid: Dictionary = body.get_meta(SolidField.HEIGHTS_META, {})
		if grid.is_empty():
			continue
		var corner := Vector2(int(grid["ix"]), int(grid["iz"])) * SolidField.CELL
		var size := Vector2(int(grid["nx"]), int(grid["nz"])) * SolidField.CELL
		if Rect2(corner, size).grow(EXACT_MARGIN_M).has_point(Vector2(point.x, point.z)):
			near = body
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


## Algo cambió en la trinchera (se cavó o se derrumbó): se rehace en el próximo paso físico.
func mark_dirty(trench: Trench) -> void:
	_dirty[trench] = true


## Cava `metres` en la tira `k` de `trench`. Devuelve lo cavado.
func dig(trench: Trench, k: int, metres: float) -> float:
	var before := trench.revision
	var done := trench.dig(k, metres)
	if trench.revision != before:
		mark_dirty(trench)
	return done


func _physics_process(_delta: float) -> void:
	_collect_jobs()
	if _dirty.is_empty():
		return
	for trench: Trench in _dirty.keys():
		if trenches.has(trench) and not trench.has_sections():
			_dirty.erase(trench)
			remove_trench(trench)
			trench_destroyed.emit(trench)
	# Si cambian los recortes (tiras nuevas o desaparecidas), cambia la superficie de las que se juntan con
	# ellas (JUG-176: solo las cercanas a las que cambiaron; antes, todas).
	var signature := _signature()
	if signature != _cut_signature:
		_cut_signature = signature
		var changed: Array[Rect2] = []
		for trench: Trench in _dirty.keys():
			if trenches.has(trench):
				changed.append(_reach_box(trench))
		changed.append_array(_removed_boxes)
		for trench in trenches:
			if _dirty.has(trench):
				continue
			var box := _reach_box(trench)
			for other in changed:
				if box.intersects(other):
					_dirty[trench] = true
					break
	_removed_boxes.clear()
	var waiting := {}
	var synced := false
	for trench: Trench in _dirty.keys():
		if not trenches.has(trench):
			continue
		if not async_builds or not trench.is_dug():
			rebuild(trench)
			synced = true
		elif _jobs.has(trench):
			waiting[trench] = true
		else:
			_start_job(trench)
	_dirty = waiting
	if synced or not async_builds:
		_apply_cutouts()
		_make_gone_craters()
		navigation_dirty.emit()


## JUG-176: caja de la trinchera con su parapeto (lo que puede tocar a otra).
func _reach_box(trench: Trench) -> Rect2:
	var box := Rect2(Vector2(trench.points[0].x, trench.points[0].z), Vector2.ZERO)
	for point in trench.points:
		box = box.expand(Vector2(point.x, point.z))
	return box.grow(trench.half_top() + Trench.BERM_WIDTH + TrenchShape.OUTER_MARGIN + 0.1)


func _signature() -> String:
	var parts := PackedStringArray()
	for trench in trenches:
		for rect in _rects(trench):
			parts.append(str(rect["cut"]))
	return "|".join(parts)


## Rehace ya la geometría de `trench` (cuerpo, malla, colisión y coberturas) y la banda de lo planeado.
func rebuild(trench: Trench) -> void:
	_rebuild_plan(trench)
	if not trench.is_dug():
		_drop_body(trench)
		_shown.erase(trench.trench_id)
		return
	_shown[trench.trench_id] = _cuts_now(trench)
	_apply_faces(trench, build_faces(trench))


## Recortes y franjas sin pasto de lo cavado ahora en `trench`.
func _cuts_now(trench: Trench) -> Dictionary:
	var cuts: Array = []
	var grass: Array = []
	for rect in _rects(trench):
		cuts.append(rect["cut"])
		grass.append(rect["grass"])
	return {"cut": cuts, "grass": grass}


## JUG-176: empieza a armar en otro hilo la superficie de `trench` (si ya hay una en marcha, espera).
func _start_job(trench: Trench) -> void:
	_rebuild_plan(trench)
	if not trench.is_dug():
		_drop_body(trench)
		_shown.erase(trench.trench_id)
		return
	var dug: Array[Trench] = []
	for other in trenches:
		if other.is_dug():
			dug.append(other)
	var context := TrenchShape.prepare(_map, trench, dug, _base_cutouts)
	var result := {}
	var material := earth_material()
	var task := WorkerThreadPool.add_task(func() -> void:
		var shape := TrenchShape.build_prepared(context)
		result["faces"] = shape["faces"]
		result["colors"] = shape["colors"]
		result["grid"] = shape["grid"]
		result["normals"] = shape["normals"]
		result["soil"] = shape["soil"]
		# JUG-187: la malla también se arma aquí (2–4 ms menos en el hilo principal al aplicarla); se pone en
		# la escena desde el principal (_apply_faces).
		result["mesh"] = TrenchShape.make_mesh(shape, material))
	_jobs[trench] = {"task": task, "result": result, "cuts": _cuts_now(trench)}


## Aplica las superficies que ya están armadas.
## Con `wait`, espera las que siguen en marcha (al salir, o para medir).
func _collect_jobs(wait: bool = false) -> void:
	if _jobs.is_empty():
		return
	var applied := false
	for trench: Trench in _jobs.keys():
		var job: Dictionary = _jobs[trench]
		# JUG-178: no preguntar por una tarea ya esperada (Godot la olvida: «Invalid Task ID», y la
		# superficie no se aplicaba nunca).
		if not wait and not WorkerThreadPool.is_task_completed(job["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(job["task"])
		_jobs.erase(trench)
		if not trenches.has(trench) or not trench.is_dug():
			continue
		var result: Dictionary = job["result"]
		_shown[trench.trench_id] = job["cuts"]
		var faces := _cover_faces(trench)
		faces["all"] = result.get("faces", PackedVector3Array())
		faces["colors"] = result.get("colors", PackedColorArray())
		faces["grid"] = result.get("grid", {})
		faces["normals"] = result.get("normals", PackedVector3Array())
		faces["soil"] = result.get("soil", PackedFloat32Array())
		if result.has("mesh"):
			faces["mesh"] = result["mesh"]
		_apply_faces(trench, faces)
		applied = true
	if applied:
		_apply_cutouts()
		_make_gone_craters()
		navigation_dirty.emit()


## Espera las superficies en marcha y las aplica (al salir, o para medir).
func finish_jobs() -> void:
	_collect_jobs(true)


func _exit_tree() -> void:
	for job: Dictionary in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(job["task"])
	_jobs.clear()


## Cuerpo, malla, colisión, coberturas y enlaces de `trench` con las caras `faces`.
func _apply_faces(trench: Trench, faces: Dictionary) -> void:
	var body: StaticBody3D = _bodies.get(trench.trench_id)
	if body == null:
		body = StaticBody3D.new()
		body.name = "Trench_%s" % trench.trench_id
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		_root.add_child(body)
		_bodies[trench.trench_id] = body
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	# JUG-177 (D392): lo sólido para el humo y la onda, como rejilla de alturas (SolidField).
	body.set_meta(SolidField.HEIGHTS_META, faces.get("grid", {}))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces["all"])
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = faces["mesh"] if faces.has("mesh") else _mesh(faces)
	body.add_child(mesh)
	rebuilds += 1
	if cover != null:
		cover.prune_dead()
		var n := 0
		for box: Dictionary in faces["cover"]:
			var volume := CoverVolume.new()
			volume.name = "Cover%d" % n
			volume.box_size = box["size"]
			var depths: Array[float] = [trench.width * 0.5]
			volume.depths = depths
			body.add_child(volume)
			volume.global_transform = Transform3D(box["basis"], box["position"])
			cover.add_volume(volume, "%s#%d.%d" % [trench.trench_id, rebuilds, n])
			n += 1
	_add_climb_links(trench, body)
	_wake_soldiers(trench)
	var box := _changed_box(trench)
	trench_changed.emit(trench)
	if box.size != Vector3.ZERO:
		geometry_changed.emit(box)


## JUG-177: caja de las tiras de `trench` que cambiaron desde la última superficie aplicada (toda la
## trinchera la primera vez), con su pared, su parapeto y lo que se junta con otras. Vacía si nada cambió.
func _changed_box(trench: Trench) -> AABB:
	var before: Dictionary = _applied.get(trench.trench_id, {})
	_applied[trench.trench_id] = {"dug": trench.dug.duplicate(), "fill_left": trench.fill_left.duplicate(),
		"fill_right": trench.fill_right.duplicate(), "gone": trench.gone.duplicate()}
	var reach := trench.half_top() + Trench.BERM_WIDTH + TrenchShape.OUTER_MARGIN + TrenchShape.JOIN_REACH
	var vertical := trench.depth + 1.5
	var box := AABB()
	var any := false
	var count := trench.section_count()
	var same_size := not before.is_empty() and (before["dug"] as PackedFloat32Array).size() == count
	for n in count:
		if same_size and is_equal_approx(before["dug"][n], trench.dug[n]) and is_equal_approx(before["fill_left"][n], trench.fill_left[n]) \
				and is_equal_approx(before["fill_right"][n], trench.fill_right[n]) and before["gone"][n] == trench.gone[n]:
			continue
		var center := trench.point_at(trench.section_distance(n))
		var piece := AABB(center - Vector3(reach + Trench.SECTION, vertical, reach + Trench.SECTION),
			Vector3(reach + Trench.SECTION, vertical, reach + Trench.SECTION) * 2.0)
		box = piece if not any else box.merge(piece)
		any = true
	return box if any else AABB()


## JUG-177: caja de toda la trinchera (al quitarla).
func _whole_box(trench: Trench) -> AABB:
	var reach := _reach_box(trench)
	var low := INF
	var high := -INF
	for point in trench.points:
		low = minf(low, point.y)
		high = maxf(high, point.y)
	return AABB(Vector3(reach.position.x, low - trench.depth - 1.5, reach.position.y),
		Vector3(reach.size.x, high - low + trench.depth + 3.0, reach.size.y))


## Los soldados que están en la trinchera vuelven a buscar el suelo (lo cavado baja bajo sus pies).
func _wake_soldiers(trench: Trench) -> void:
	var cuts: Array[Dictionary] = []
	for rect in _rects(trench):
		cuts.append(rect["cut"])
	for soldier in soldiers:
		if is_instance_valid(soldier) and soldier.is_inside_tree() and MapTerrain.in_cutout(cuts, soldier.global_position, PICK_MARGIN):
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


## Cuerpo de `trench` (null si aún no se cavó).
func body_of(trench: Trench) -> StaticBody3D:
	return _bodies.get(trench.trench_id)


## Coberturas de `trench` puestas ahora.
func cover_volumes_of(trench: Trench) -> Array[CoverVolume]:
	var out: Array[CoverVolume] = []
	var body := body_of(trench)
	if body != null:
		for child in body.get_children():
			if child is CoverVolume:
				out.append(child)
	return out


## Caras de la geometría (triángulos en el mundo): {"floor", "walls", "berm", "all"}, los tonos por vértice
## del fondo ("floor_loose": 0 = fondo, 1 = tierra suelta) y las cajas de cobertura ("cover": {position,
## basis, size}). El fondo cubre todo el recorte de cada tramo (también por debajo de los taludes; los
## codos se solapan); las paredes van por el contorno de la unión de los recortes (cada lado de arriba
## menos lo que cae dentro del recorte de otro tramo, de esta o de otra trinchera), con su pie BATTER
## hacia dentro, en el borde del fondo. Así lo recortado del terreno queda siempre cerrado.
func build_faces(trench: Trench) -> Dictionary:
	var faces := _cover_faces(trench)
	var dug: Array[Trench] = []
	for other in trenches:
		if other.is_dug():
			dug.append(other)
	if not dug.has(trench):
		dug.append(trench)
	var shape := TrenchShape.build(_map, trench, dug, _base_cutouts)
	faces["all"] = shape["faces"]
	faces["colors"] = shape["colors"]
	faces["grid"] = shape["grid"]
	faces["normals"] = shape["normals"]
	faces["soil"] = shape["soil"]
	return faces


## Cajas de cobertura de `trench`: {"cover": [...]}.
func _cover_faces(trench: Trench) -> Dictionary:
	var boxes: Array[Dictionary] = []
	var rects := _rects(trench)
	var clips := _clip_rects()
	var top := trench.half_top()
	for i in rects.size():
		var r := rects[i]
		var a: Vector3 = r["a"]
		var dir: Vector3 = r["dir"]
		var left: Vector3 = r["left"]
		var t0c: float = r["t0c"]
		var t1c: float = r["t1c"]
		var key := "%s:%d" % [trench.trench_id, i]
		# Los lados largos del borde de arriba (izquierdo y derecho), hacia fuera: las coberturas.
		for side: Array in [[a + dir * t0c + left * top, a + dir * t1c + left * top, left], [a + dir * t1c - left * top, a + dir * t0c - left * top, -left]]:
			var p: Vector3 = side[0]
			var q: Vector3 = side[1]
			for span: Vector2 in _outside_spans(clips, key, p, q):
				_cover_boxes(boxes, trench, r, p.lerp(q, span.x), p.lerp(q, span.y), side[2])
	return {"cover": boxes}


## `count` + 1 valores de `from` a `to`, con `count` para que los pasos midan como mucho SAMPLE m sobre
## `length` m.
static func _steps(from: float, to: float, length: float) -> Array[float]:
	var count := maxi(1, ceili(absf(to - from) * length / SAMPLE))
	var out: Array[float] = []
	for n in count + 1:
		out.append(lerpf(from, to, float(n) / count))
	return out


## Distancia a lo largo de la trinchera y lado (true: izquierda) de `point` respecto del tramo `r`.
func _place(trench: Trench, r: Dictionary, point: Vector3) -> Array:
	var d := point - (r["a"] as Vector3)
	var s := trench.distances[int(r["index"])] + clampf(d.dot(r["dir"]), 0.0, r["length"])
	return [s, d.dot(r["left"]) > 0.0]


## Punto del fondo bajo `point` (en el borde del fondo del tramo `r`).
func _floor_point(trench: Trench, r: Dictionary, point: Vector3) -> Vector3:
	var place := _place(trench, r, point)
	var s: float = place[0]
	var fill := trench.sample(trench.fill_left, s) if place[1] else trench.sample(trench.fill_right, s)
	var h := _map.height_at(point)
	return Vector3(point.x, minf(h, h - _depth_at(trench, s) + fill), point.z)


## Cajas de cobertura a lo largo de una pared lateral, de `p` a `q` (en el borde de arriba), en trozos de
## hasta COVER_CHUNK m. La cara de dentro va en el borde del fondo; su alto es del fondo a la cresta del
## parapeto (como mucho CoverVolume.FIRE_OVER_HEIGHT: en una trinchera siempre se dispara por encima).
func _cover_boxes(boxes: Array[Dictionary], trench: Trench, r: Dictionary, p: Vector3, q: Vector3, n_out: Vector3) -> void:
	var length := p.distance_to(q)
	var chunks := maxi(1, ceili(length / COVER_CHUNK))
	for c in chunks:
		var pa := p.lerp(q, float(c) / chunks) - n_out * Trench.BATTER
		var pb := p.lerp(q, float(c + 1) / chunks) - n_out * Trench.BATTER
		if pa.distance_to(pb) < COVER_MIN_LENGTH:
			continue
		var floor_y := 0.0
		var top_y := 0.0
		for f: float in [0.15, 0.5, 0.85]:
			var inner := pa.lerp(pb, f)
			floor_y += _floor_point(trench, r, inner).y / 3.0
			var place := _place(trench, r, inner)
			var s: float = place[0]
			var berm := trench.berm_height() * clampf(_depth_at(trench, s) / trench.depth, 0.0, 1.0)
			top_y += (_map.height_at(inner + n_out * Trench.BATTER) + berm) / 3.0
		var height := minf(top_y - floor_y, CoverVolume.FIRE_OVER_HEIGHT)
		if height < COVER_MIN_HEIGHT:
			continue
		var middle := (pa + pb) * 0.5 + n_out * COVER_THICKNESS * 0.5
		boxes.append({
			"position": Vector3(middle.x, floor_y + height * 0.5, middle.z),
			"basis": Basis(Vector3.UP.cross(n_out), Vector3.UP, n_out),
			"size": Vector3(pa.distance_to(pb), height, COVER_THICKNESS),
		})


## Partes (en [0, 1]) del lado de `p` a `q` que no caen dentro del recorte de ningún otro tramo (de esta o
## de otra trinchera; `own`: la clave del tramo propio).
static func _outside_spans(clips: Array[Dictionary], own: String, p: Vector3, q: Vector3) -> Array[Vector2]:
	var spans: Array[Vector2] = [Vector2(0.0, 1.0)]
	for clip in clips:
		if clip["key"] == own:
			continue
		var inside := _clip(clip, p, q)
		if inside.y - inside.x < 0.001:
			continue
		var next: Array[Vector2] = []
		for span in spans:
			if inside.y <= span.x or inside.x >= span.y:
				next.append(span)
				continue
			if inside.x > span.x:
				next.append(Vector2(span.x, inside.x))
			if inside.y < span.y:
				next.append(Vector2(inside.y, span.y))
		spans = next
	var out: Array[Vector2] = []
	for span in spans:
		if span.y - span.x > 0.002:
			out.append(span)
	return out


## Tramo (en [0, 1]) del segmento de `p` a `q` dentro del rectángulo `r` ({a, dir, left, t0, t1, half};
## Liang–Barsky; vacío: x ≥ y).
static func _clip(r: Dictionary, p: Vector3, q: Vector3) -> Vector2:
	var dir: Vector3 = r["dir"]
	var left: Vector3 = r["left"]
	var a: Vector3 = r["a"]
	var half: float = float(r["half"]) - 0.005
	var p_along := (p - a).dot(dir)
	var p_across := (p - a).dot(left)
	var d_along := (q - p).dot(dir)
	var d_across := (q - p).dot(left)
	var low := 0.0
	var high := 1.0
	for bound: Array in [[p_along, d_along, float(r["t0"]) + 0.005, float(r["t1"]) - 0.005], [p_across, d_across, -half, half]]:
		var start: float = bound[0]
		var delta: float = bound[1]
		var lo: float = bound[2]
		var hi: float = bound[3]
		if absf(delta) < 1e-6:
			if start <= lo or start >= hi:
				return Vector2(1.0, 0.0)
			continue
		var ta := (lo - start) / delta
		var tb := (hi - start) / delta
		low = maxf(low, minf(ta, tb))
		high = minf(high, maxf(ta, tb))
	return Vector2(low, high)


## Recortes de todos los tramos de las trincheras cavadas: {key, trench, rect, a, dir, left, t0, t1, half}.
func _clip_rects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for trench in trenches:
		if not trench.is_dug():
			continue
		var rects := _rects(trench)
		for i in rects.size():
			var r := rects[i]
			out.append({"key": "%s:%d" % [trench.trench_id, i], "trench": trench, "rect": r, "a": r["a"], "dir": r["dir"], "left": r["left"],
				"t0": r["t0c"], "t1": r["t1c"], "half": trench.half_top()})
	return out


## Recortes (borde de arriba) de los tramos de las demás trincheras cavadas y de los demás tramos de esta.
func _other_cuts(trench: Trench) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for other in trenches:
		if not other.is_dug() and other != trench:
			continue
		for rect in _rects(other):
			out.append(rect["cut"])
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


## JUG-176 (D391): enlaces para trepar fuera de la trinchera (y saltar dentro) a los dos lados, cada
## CLIMB_SPACING m de cada tramo abierto donde ya es honda: se cruzan despacio (CLIMB_SECONDS) y solo si
## ahorran CLIMB_COST m de ruta (las rampas siguen siendo el camino normal). No donde el otro lado cae en otra
## trinchera, en una casa o fuera del mapa. Cuelgan del cuerpo: se rehacen con la geometría.
func _add_climb_links(trench: Trench, body: StaticBody3D) -> int:
	var others := _other_cuts(trench)
	var made := 0
	var half := trench.width * 0.5
	var foot := trench.half_top() + Trench.BERM_WIDTH
	var span := foot - half
	for run in TrenchShape.runs_of(trench):
		var length := run.y - run.x
		var usable := length - 2.0 * CLIMB_END_MARGIN
		var count := maxi(1, floori(usable / CLIMB_SPACING) + 1) if usable > 0.0 else 1
		for c in count:
			var s := run.x + length * 0.5 if count == 1 else run.x + CLIMB_END_MARGIN + usable * c / (count - 1)
			var depth := _depth_at(trench, s)
			if depth < CLIMB_MIN_DEPTH:
				continue
			var center := trench.point_at(s)
			var left := Vector3.UP.cross(trench.direction_at(s))
			for side: float in [1.0, -1.0]:
				var normal := left * side
				var crossing := center + normal * (half + foot) * 0.5
				var end_flat := center + normal * (foot + VaultVolume.LINK_REACH)
				if not _map.contains(end_flat) or MapTerrain.in_cutout(others, end_flat, 0.3) or MapTerrain.in_cutout(_base_cutouts, end_flat, 0.3):
					continue
				var start_flat := crossing - normal * (span * 0.5 + VaultVolume.LINK_REACH)
				var link := VaultLink.new()
				link.name = "Climb%d" % made
				link.bidirectional = true
				link.enter_cost = CLIMB_COST
				link.crossing_seconds = CLIMB_SECONDS
				link.min_saving = CLIMB_COST
				link.navigation_layers = VaultLink.NAV_LAYER
				link.obstacle_height = depth
				link.obstacle_depth = span
				link.crossing = _map.on_ground(crossing)
				link.normal = normal
				link.span_center = link.crossing
				link.half_span = CLIMB_HALF_SPAN
				link.rim_back = (half + foot) * 0.5 - trench.half_top()
				body.add_child(link)
				link.global_transform = Transform3D.IDENTITY
				var start := _map.on_ground(start_flat)
				start.y -= depth
				link.start_position = start
				link.end_position = _map.on_ground(end_flat)
				made += 1
	return made


## Enlaces para trepar de `trench` (los de su cuerpo).
func climb_links_of(trench: Trench) -> Array[VaultLink]:
	var out: Array[VaultLink] = []
	var body := body_of(trench)
	if body != null:
		for child in body.get_children():
			if child is VaultLink:
				out.append(child)
	return out


## Recortes del terreno: las plantas de siempre más los tramos de las trincheras ya empezadas; y el pasto
## fuera de la trinchera y su parapeto.
func _apply_cutouts() -> void:
	var list := _base_cutouts.duplicate()
	var grass: Array[Dictionary] = []
	for trench in trenches:
		var shown: Dictionary = _shown.get(trench.trench_id, {})
		for cut: Dictionary in shown.get("cut", []):
			list.append(cut)
		for strip: Dictionary in shown.get("grass", []):
			grass.append(strip)
	_terrain.set_cutouts(list)
	_terrain.set_grass_clear(grass)


func _mesh(faces: Dictionary) -> ArrayMesh:
	return TrenchShape.make_mesh({"faces": faces["all"], "colors": faces["colors"], "normals": faces.get("normals", PackedVector3Array()),
		"soil": faces.get("soil", PackedFloat32Array())},
		earth_material())


## Material de la tierra (JUG-177, D396): trench_earth.gdshader con la tierra de la biblioteca en paredes y
## parapeto y el barro procedural del juego (con charcos) en el fondo; sin texturas, el color de la tierra.
func earth_material() -> ShaderMaterial:
	if _material == null:
		_material = shared_earth_material()
	return _material


## JUG-178 (D402): cuánta agua hay en el fondo de las trincheras: 0 seco, 0,5 lo de siempre, 1 inundado (los
## charcos crecen hasta cubrir el fondo). Para cuando haya lluvia o estaciones; hoy nadie lo cambia.
static func set_water(amount: float) -> void:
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


## Derrumbe por una carga de `charge_kg` en `origin`. Devuelve cuántas tiras recibieron tierra.
func collapse_at(origin: Vector3, charge_kg: float) -> int:
	var k := pow(charge_kg, 1.0 / 3.0)
	var reach := REACH_PER_K * k
	var touched := 0
	for trench in trenches:
		var changed := false
		for n in trench.section_count():
			if trench.gone[n] != 0:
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
				trench.collapse(n, to_left, to_right)
				if trench.revision != before:
					touched += 1
					changed = true
			# JUG-119: desgaste; con WEAR_LIMIT la tira desaparece entre los cráteres. Lo planeado sin empezar
			# también: en suelo destrozado ya no se cava (se quita del plan, sin cráter propio).
			if planned:
				trench.wear[n] += maxf(to_left, to_right) / Trench.DEPTH
				if trench.wear[n] >= Trench.WEAR_LIMIT:
					trench.gone[n] = 1
					trench.revision += 1
					changed = true
				continue
			trench.wear[n] += maxf(to_left, to_right) / Trench.DEPTH
			if trench.wear[n] >= Trench.WEAR_LIMIT and trench.gone[n] == 0:
				trench.gone[n] = 1
				trench.revision += 1
				sections_destroyed += 1
				changed = true
				_pending_gone.append({"trench_id": trench.trench_id, "k": n, "point": center, "direction": trench.direction_at(s)})
		if changed:
			collapses += 1
			mark_dirty(trench)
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
	for trench in trenches:
		var changed := false
		for n in trench.section_count():
			if not trench.is_section_open(n):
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
			trench.collapse(n, amount * best_left, amount * best_right)
			if trench.revision != before:
				touched += 1
				changed = true
		if changed:
			edge_crumbles += 1
			mark_dirty(trench)
	return touched


func _mark_near(point: Vector3, reach: float) -> void:
	for trench in trenches:
		for n in trench.section_count():
			var center := trench.point_at(trench.section_distance(n))
			if Vector2(point.x - center.x, point.z - center.z).length() < reach:
				mark_dirty(trench)
				break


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
