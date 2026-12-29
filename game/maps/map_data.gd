class_name MapData
extends RefCounted

## WB-1 (JUG-094, D283): datos de un mapa del creador de mapas (doc 18). Formato versionado
## (`SCHEMA_VERSION`) en JSON: el mapa se construye desde estos datos al jugar; nunca se guarda una
## copia de nodos. Único escritor de las alturas (los pinceles pasan por `set_height`).
## Terreno: cuadrado de `size_m` m centrado en el origen, alturas cada CELL_M m, (size_m + 1)²
## valores, fila a fila en z y dentro de cada fila en x (índice = iz · (size_m + 1) + ix).

## JUG-151 (D345): versión 2 agrega las capas de edición (`layers`) y `layer_id` en apariciones,
## caminos y objetos. Los mapas de la versión 1 cargan con las capas por defecto.
const SCHEMA_VERSION: int = 2
const CELL_M: float = 1.0
const MAPS_DIR: String = "user://maps"
const EXTENSION: String = ".map.json"
const MIN_SIZE: int = 32
## JUG-184: 1024 m (2048 m se midió: ver docs/tareas/JUG-184.md; aún no va bien).
const MAX_SIZE: int = 1024
const DEFAULT_SQUAD: int = 4
## Separación de los soldados de una aparición, en fila perpendicular a donde miran.
const SQUAD_SPACING: float = 1.6
## WB-4 (JUG-097, D286): texturas de suelo por mapa (la 0 es la base) y peso de cada una por
## vértice (4 bytes por vértice, suman 255).
const MAX_GROUND_LAYERS: int = 4
const FULL_WEIGHT: int = 255

## Aparición de un escuadrón: `count` soldados de `faction_id` alrededor de (x, z).
class Spawn:
	extends RefCounted
	var spawn_id: String = ""
	var faction_id: String = ""
	var x: float = 0.0
	var z: float = 0.0
	var yaw_degrees: float = 0.0
	var count: int = DEFAULT_SQUAD
	## JUG-151: capa de edición (vacío: la capa por defecto de las apariciones).
	var layer_id: String = ""

	func to_dict() -> Dictionary:
		return {"spawn_id": spawn_id, "faction_id": faction_id, "x": x, "z": z, "yaw_degrees": yaw_degrees, "count": count,
			"layer_id": layer_id}

	static func from_dict(data: Dictionary) -> Spawn:
		var spawn := Spawn.new()
		spawn.spawn_id = str(data.get("spawn_id", ""))
		spawn.faction_id = str(data.get("faction_id", ""))
		spawn.x = float(data.get("x", 0.0))
		spawn.z = float(data.get("z", 0.0))
		spawn.yaw_degrees = float(data.get("yaw_degrees", 0.0))
		spawn.count = int(data.get("count", DEFAULT_SQUAD))
		spawn.layer_id = str(data.get("layer_id", ""))
		return spawn

	## Hacia dónde mira el escuadrón (yaw 0: hacia −z, como Vector3.FORWARD).
	func facing() -> Vector3:
		return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw_degrees))


## WB-2 (JUG-095): un objeto colocado: definición (MapObjectCatalog) y colocación en el suelo.
## La altura no se guarda: sale del terreno al construirlo (MapObjectBuilder.base_height).
## JUG-145 (WB-6, D339): camino trazado con la herramienta de línea. `points`: puntos de control (x, z)
## por los que pasa la curva (Catmull-Rom centrípeta: RoadPath). `kind`: KIND_ASPHALT (carpeta elevada
## que se rompe con las explosiones) o KIND_DIRT (tierra apisonada a ras del suelo, con huellas).
class Road:
	extends RefCounted
	const KIND_ASPHALT: String = "asphalt"
	const KIND_DIRT: String = "dirt"
	## JUG-175 (D386): trinchera trazada con la herramienta de caminos (puntos, curva, uniones). No es un
	## camino: RoadNetwork solo la dibuja en el creador (TrenchBand) y en la partida la cava TrenchService.
	const KIND_TRENCH: String = "trench"
	## JUG-176 (D389): hondura de la trinchera (solo KIND_TRENCH).
	var trench_depth: float = Trench.DEPTH
	## JUG-319: a mano o con excavadora (TrenchStyle.Kind; solo KIND_TRENCH).
	var trench_style: int = TrenchStyle.Kind.HAND
	## JUG-320: ya reforzada con tablas y troncos (solo KIND_TRENCH).
	var trench_braced: bool = false
	var road_id: String = ""
	var kind: String = KIND_ASPHALT
	var width: float = 6.0
	var points: PackedVector2Array = PackedVector2Array()
	## JUG-148 (D342): textura de la superficie (ID de TextureLibrary; vacío: la del tipo), ancho de la
	## banquina de ripio y pasto a cada lado (m; solo asfalto) y su textura (vacío: ripio procedural).
	var surface: String = ""
	var shoulder: float = DEFAULT_SHOULDER
	var shoulder_texture: String = ""
	## JUG-151: capa de edición (vacío: la capa por defecto de los caminos).
	var layer_id: String = ""
	const DEFAULT_SHOULDER: float = 1.0
	## JUG-162 (D359): movimiento de tierra (Earthwork). `graded`: el camino nivela el terreno (corona,
	## talud y cuneta); si no, se apoya en el terreno como está. `elevations`: altura de cada nodo sobre el
	## terreno suavizado (positiva: terraplén; negativa: desmonte), una por punto. `bank_slope`: talud, m
	## horizontales por metro de alto. `berm`: corona plana de más a cada lado (m). `ditch`: cunetas.
	var graded: bool = true
	var elevations := PackedFloat32Array()
	var bank_slope: float = DEFAULT_BANK_SLOPE
	var berm: float = 0.0
	var ditch: bool = true
	## JUG-163: tramos de puente: uno por tramo entre nodos (k -> k + 1); 1: puente (sin tierra debajo,
	## tablero recto entre los estribos, pilas y barandas).
	var bridges := PackedByteArray()
	const DEFAULT_BANK_SLOPE: float = 2.0
	const MIN_BANK_SLOPE: float = 0.5
	const MAX_BANK_SLOPE: float = 6.0
	const MAX_ELEVATION: float = 20.0
	const MAX_BERM: float = 8.0

	func is_trench() -> bool:
		return kind == KIND_TRENCH

	## JUG-176 (D389): ancho del fondo de la trinchera (`width` es el de arriba: fondo más los dos taludes).
	func trench_floor_width() -> float:
		return clampf(width - 2.0 * Trench.BATTER, Trench.MIN_WIDTH, Trench.MAX_WIDTH)

	## Altura del nodo `k` (0 si falta).
	func elevation_at(k: int) -> float:
		return elevations[k] if k >= 0 and k < elevations.size() else 0.0

	## Deja una altura por punto (rellena con ceros o corta) y una marca de puente por tramo.
	func fit_elevations() -> void:
		if elevations.size() != points.size():
			var old := elevations
			elevations = PackedFloat32Array()
			elevations.resize(points.size())
			for k in points.size():
				elevations[k] = old[k] if k < old.size() else 0.0
		var spans := maxi(points.size() - 1, 0)
		if bridges.size() != spans:
			var old_spans := bridges
			bridges = PackedByteArray()
			bridges.resize(spans)
			for k in spans:
				bridges[k] = old_spans[k] if k < old_spans.size() else 0

	## JUG-163: ¿el tramo `k` (del nodo k al k + 1) es puente?
	func is_bridge(k: int) -> bool:
		return k >= 0 and k < bridges.size() and bridges[k] != 0

	func has_bridge() -> bool:
		for value in bridges:
			if value != 0:
				return true
		return false

	## JUG-163: agrega el nodo `p` en el lugar `k` (con su altura): los dos tramos nuevos heredan si el
	## tramo partido era puente.
	func insert_point(k: int, p: Vector2, elevation: float) -> void:
		fit_elevations()
		var split := is_bridge(k - 1) if k > 0 else false
		points.insert(k, p)
		elevations.insert(k, elevation)
		if k > 0 and k - 1 < bridges.size():
			bridges.insert(k - 1, 1 if split else 0)
		elif k == 0:
			bridges.insert(0, 0)
		else:
			bridges.append(0)
		fit_elevations()

	## JUG-163: quita el nodo `k`: los dos tramos que se juntan quedan como puente si alguno lo era.
	func remove_point(k: int) -> void:
		fit_elevations()
		var merged := is_bridge(k - 1) or is_bridge(k)
		points.remove_at(k)
		elevations.remove_at(k)
		if bridges.size() > 0:
			if k == 0:
				bridges.remove_at(0)
			elif k >= bridges.size():
				bridges.remove_at(bridges.size() - 1)
			else:
				bridges.remove_at(k)
				bridges[k - 1] = 1 if merged else 0
		fit_elevations()

	## ¿Algún nodo subido o bajado?
	func is_raised() -> bool:
		for e in elevations:
			if absf(e) > 0.001:
				return true
		return false

	func to_dict() -> Dictionary:
		var list: Array = []
		for p in points:
			list.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
		var heights: Array = []
		for k in points.size():
			heights.append(snappedf(elevation_at(k), 0.01))
		return {"road_id": road_id, "kind": kind, "width": width, "points": list, "surface": surface,
			"shoulder": shoulder, "shoulder_texture": shoulder_texture, "layer_id": layer_id,
			"graded": graded, "elevations": heights, "bank_slope": snappedf(bank_slope, 0.01), "berm": snappedf(berm, 0.01),
			"ditch": ditch, "bridges": _bridge_list(), "trench_depth": snappedf(trench_depth, 0.01), "trench_style": trench_style, "trench_braced": trench_braced}

	func _bridge_list() -> Array:
		var list: Array = []
		for k in bridges.size():
			if bridges[k] != 0:
				list.append(k)
		return list

	## Copia todo menos el ID (deshacer y rehacer).
	func assign(other: Road) -> void:
		kind = other.kind
		width = other.width
		points = other.points.duplicate()
		surface = other.surface
		shoulder = other.shoulder
		shoulder_texture = other.shoulder_texture
		layer_id = other.layer_id
		graded = other.graded
		elevations = other.elevations.duplicate()
		bank_slope = other.bank_slope
		berm = other.berm
		ditch = other.ditch
		bridges = other.bridges.duplicate()
		trench_depth = other.trench_depth
		trench_style = other.trench_style
		trench_braced = other.trench_braced

	static func from_dict(data: Dictionary) -> Road:
		var road := Road.new()
		road.road_id = str(data.get("road_id", ""))
		road.kind = str(data.get("kind", KIND_ASPHALT))
		road.width = float(data.get("width", 6.0))
		road.surface = str(data.get("surface", ""))
		road.shoulder = float(data.get("shoulder", DEFAULT_SHOULDER))
		road.shoulder_texture = str(data.get("shoulder_texture", ""))
		road.layer_id = str(data.get("layer_id", ""))
		for entry: Variant in data.get("points", []):
			if entry is Array and (entry as Array).size() >= 2:
				road.points.append(Vector2(float(entry[0]), float(entry[1])))
		# JUG-162: opcionales (los caminos de antes nivelaban con la casilla prendida y cunetas).
		road.graded = bool(data.get("graded", true))
		road.bank_slope = clampf(float(data.get("bank_slope", DEFAULT_BANK_SLOPE)), MIN_BANK_SLOPE, MAX_BANK_SLOPE)
		road.berm = clampf(float(data.get("berm", 0.0)), 0.0, MAX_BERM)
		road.ditch = bool(data.get("ditch", true))
		road.trench_depth = clampf(float(data.get("trench_depth", Trench.DEPTH)), Trench.MIN_DEPTH, Trench.DEPTH)
		road.trench_style = clampi(int(data.get("trench_style", TrenchStyle.Kind.HAND)), 0, TrenchStyle.SHAPES.size() - 1)
		road.trench_braced = bool(data.get("trench_braced", false))
		for value: Variant in data.get("elevations", []):
			road.elevations.append(clampf(float(value), -MAX_ELEVATION, MAX_ELEVATION))
		road.fit_elevations()
		for value: Variant in data.get("bridges", []):
			var k := int(value)
			if k >= 0 and k < road.bridges.size():
				road.bridges[k] = 1
		return road


class MapObject:
	extends RefCounted
	var object_id: String = ""
	var definition_id: String = ""
	var x: float = 0.0
	var z: float = 0.0
	var yaw_degrees: float = 0.0
	## JUG-102 (D291): altura fija de la base (edificios: el suelo de la planta baja; la bodega, el de
	## la bóveda). NAN: sale del terreno (los demás objetos, y los edificios de mapas anteriores).
	var y: float = NAN
	## WB-3: datos propios del tipo (casa: seed, wall_texture, wall_textures, floor_texture).
	var params: Dictionary = {}
	## JUG-151: capa de edición (vacío: la capa por defecto de su tipo, edificio u objeto).
	var layer_id: String = ""

	func to_dict() -> Dictionary:
		var result := {"object_id": object_id, "definition_id": definition_id, "x": x, "z": z, "yaw_degrees": yaw_degrees,
			"params": params.duplicate(true), "layer_id": layer_id}
		if is_finite(y):
			result["y"] = y
		return result

	## ¿Tiene la altura fijada (no sigue al terreno)?
	func has_height() -> bool:
		return is_finite(y)

	static func from_dict(data: Dictionary) -> MapObject:
		var item := MapObject.new()
		item.object_id = str(data.get("object_id", ""))
		item.definition_id = str(data.get("definition_id", ""))
		item.x = float(data.get("x", 0.0))
		item.z = float(data.get("z", 0.0))
		item.yaw_degrees = float(data.get("yaw_degrees", 0.0))
		item.y = float(data.get("y", NAN))
		var loaded: Variant = data.get("params", {})
		item.params = (loaded as Dictionary).duplicate(true) if loaded is Dictionary else {}
		item.layer_id = str(data.get("layer_id", ""))
		return item

	## Copia los campos de `data` (deshacer, rehacer, mover).
	func assign(data: Dictionary) -> void:
		x = float(data.get("x", x))
		z = float(data.get("z", z))
		yaw_degrees = float(data.get("yaw_degrees", yaw_degrees))
		y = float(data.get("y", NAN))
		layer_id = str(data.get("layer_id", layer_id))
		var loaded: Variant = data.get("params", params)
		params = (loaded as Dictionary).duplicate(true) if loaded is Dictionary else {}

	## Si (x, z) de `point` cae dentro de la huella (girada), con `margin` m de más.
	func covers(point: Vector3, margin: float = 0.0) -> bool:
		var half := MapObjectBuilder.footprint_half(self)
		var local := Basis(Vector3.UP, deg_to_rad(yaw_degrees)).inverse() * Vector3(point.x - x, 0, point.z - z)
		return absf(local.x) <= half.x + margin and absf(local.z) <= half.y + margin


## JUG-151 (D345): capa (o grupo) de edición. Ordenadas como en `layers`; `parent_id` es el grupo.
## Tipos: KIND_GROUP; las tres capas de campo (terreno, suelo y pasto alto, una de cada una, no se
## borran ni copian); KIND_ITEMS (objetos, caminos y apariciones). `default_for`: la capa a la que van
## las cosas de ese tipo con `layer_id` vacío (ITEM_KINDS); no se borra. Ocultar y bloquear son del
## creador: la partida no mira las capas.
class Layer:
	extends RefCounted
	const KIND_GROUP: String = "group"
	const KIND_TERRAIN: String = "terrain"
	const KIND_GROUND: String = "ground"
	const KIND_GRASS: String = "grass"
	const KIND_ITEMS: String = "items"
	var layer_id: String = ""
	var name: String = ""
	var kind: String = KIND_ITEMS
	var parent_id: String = ""
	var hidden: bool = false
	var locked: bool = false
	var default_for: String = ""

	func is_group() -> bool:
		return kind == KIND_GROUP

	func is_field() -> bool:
		return kind == KIND_TERRAIN or kind == KIND_GROUND or kind == KIND_GRASS

	func to_dict() -> Dictionary:
		return {"layer_id": layer_id, "name": name, "kind": kind, "parent_id": parent_id, "hidden": hidden, "locked": locked,
			"default_for": default_for}

	static func from_dict(data: Dictionary) -> Layer:
		var layer := Layer.new()
		layer.layer_id = str(data.get("layer_id", ""))
		layer.name = str(data.get("name", layer.layer_id))
		layer.kind = str(data.get("kind", KIND_ITEMS))
		layer.parent_id = str(data.get("parent_id", ""))
		layer.hidden = bool(data.get("hidden", false))
		layer.locked = bool(data.get("locked", false))
		layer.default_for = str(data.get("default_for", ""))
		return layer

	static func make(id: String, layer_name: String, layer_kind: String, parent: String = "", default_kind: String = "") -> Layer:
		var layer := Layer.new()
		layer.layer_id = id
		layer.name = layer_name
		layer.kind = layer_kind
		layer.parent_id = parent
		layer.default_for = default_kind
		return layer


## JUG-151: tipos de cosas que van a una capa de cosas.
const ITEM_KINDS: Array[String] = ["roads", "buildings", "objects", "spawns"]

var map_id: String = "nuevo"
var display_name: String = "Mapa nuevo"
var size_m: int = 128
var heights: PackedFloat32Array = PackedFloat32Array()
var spawns: Array[Spawn] = []
var objects: Array[MapObject] = []
## WB-4: IDs de TextureLibrary (vacío: el terreno se colorea por la pendiente, como en WB-1).
var ground_layers: Array[String] = []
## JUG-144 (D338): giro de cada capa en grados (surcos, rastrojo); vacío o corto: 0.
var ground_angles: PackedFloat32Array = PackedFloat32Array()
## (size_m + 1)² × 4 bytes: peso de cada capa en cada vértice.
var ground_weights: PackedByteArray = PackedByteArray()
## JUG-157 (D354): 1 en los vértices de suelo pintados a mano (pincel, borrar suelo, cubo); el pintado
## automático puede respetarlos. Vacío: ninguno. Opcional en el archivo.
var ground_manual: PackedByteArray = PackedByteArray()
## JUG-159 (D356): reglas del pintado automático del creador, guardadas con el mapa (opcional; vacío: las
## de fábrica). Cada una: enabled, texture, mode (0–5), value, blend, rough, grass.
var auto_rules: Array[Dictionary] = []
const MAX_AUTO_RULES: int = 8
## WB-4 (JUG-098, D287): densidad de pasto alto (0..255) por vértice; vacío si no hay.
var grass_density: PackedByteArray = PackedByteArray()
## Contador para IDs persistentes nuevos (no se reutilizan aunque se borre).
var next_id: int = 1
## JUG-145 (WB-6): caminos trazados.
var roads: Array[Road] = []
## JUG-162 (D359): terreno original bajo los movimientos de tierra de los caminos (Earthwork): índice de
## vértice -> altura antes de toda obra. Solo los vértices tocados. Opcional en el archivo.
var earth_base: Dictionary = {}
## JUG-151 (D345): capas y grupos de edición, en orden (ver Layer).
var layers: Array[Layer] = []
## JUG-112 (D303): el campo guardado tras una partida de prueba (StructureService.capture_field y
## CraterService.capture_field): daño de cada casa, escombros, cascotes, manchas y marcas de quemado. Los
## cráteres y el pasto quemado ya van en `heights` y `grass_density`. Vacío: nada guardado.
var battle: Dictionary = {}
## JUG-185: imagen de fondo para calcar (solo del creador; la partida no la usa). Vacío: ninguna.
## {file: nombre del archivo junto al mapa en MAPS_DIR, source: nombre de la imagen original, x, z: centro (m), yaw: giro (°), width, height:
## lado de la imagen en el mapa (m), opacity: 0–1, visible}. Campo opcional: no cambia SCHEMA_VERSION.
var backdrop: Dictionary = {}


static func create(size: int, id: String = "nuevo") -> MapData:
	var data := MapData.new()
	data.map_id = id
	data.display_name = id
	data.size_m = clampi(size, MIN_SIZE, MAX_SIZE)
	data.heights.resize((data.size_m + 1) * (data.size_m + 1))
	data.heights.fill(0.0)
	data.ensure_layers()
	return data


# --- Capas de edición (JUG-151, D345) ---------------------------------------------------------------

## Pone las capas que falten: grupos Entorno y Poblado, las tres de campo y una por defecto para cada
## tipo de cosa (mapas de la versión 1 y mapas nuevos). Lo que ya hay no se toca.
func ensure_layers() -> void:
	var defaults := [
		Layer.make("entorno", "Entorno", Layer.KIND_GROUP),
		Layer.make("terrain", "Terreno", Layer.KIND_TERRAIN, "entorno"),
		Layer.make("ground", "Suelo", Layer.KIND_GROUND, "entorno"),
		Layer.make("grass", "Vegetación", Layer.KIND_GRASS, "entorno"),
		Layer.make("roads", "Caminos", Layer.KIND_ITEMS, "entorno", "roads"),
		Layer.make("poblado", "Poblado", Layer.KIND_GROUP),
		Layer.make("buildings", "Casas y bodegas", Layer.KIND_ITEMS, "poblado", "buildings"),
		Layer.make("objects", "Objetos y vallas", Layer.KIND_ITEMS, "poblado", "objects"),
		Layer.make("spawns", "Apariciones", Layer.KIND_ITEMS, "", "spawns"),
	]
	var fresh := layers.is_empty()
	for layer: Layer in defaults:
		var has_kind := layer.is_field() and layers.any(func(other: Layer) -> bool: return other.kind == layer.kind)
		var has_default := not layer.default_for.is_empty() and default_layer(layer.default_for) != null
		if find_layer(layer.layer_id) != null or has_kind or has_default:
			continue
		# Los grupos solo en un mapa sin capas (el usuario pudo borrarlos).
		if layer.is_group() and not fresh:
			continue
		if not layer.parent_id.is_empty() and find_layer(layer.parent_id) == null:
			layer.parent_id = ""
		layers.append(layer)


func find_layer(layer_id: String) -> Layer:
	for layer in layers:
		if layer.layer_id == layer_id:
			return layer
	return null


## La capa a la que va lo de tipo `item_kind` (ITEM_KINDS) con `layer_id` vacío.
func default_layer(item_kind: String) -> Layer:
	for layer in layers:
		if layer.default_for == item_kind:
			return layer
	return null


## La capa de campo de tipo `kind` (terreno, suelo o pasto).
func field_layer(kind: String) -> Layer:
	for layer in layers:
		if layer.kind == kind:
			return layer
	return null


## ID de la capa efectiva de algo con `layer_id` (vacío o desconocido: la de su tipo).
func resolve_layer(layer_id: String, item_kind: String) -> String:
	var layer := find_layer(layer_id) if not layer_id.is_empty() else null
	if layer != null and layer.kind == Layer.KIND_ITEMS:
		return layer.layer_id
	var fallback := default_layer(item_kind)
	return fallback.layer_id if fallback != null else ""


static func object_kind(item: MapObject) -> String:
	return "buildings" if MapObjectBuilder.is_building(item) else "objects"


func layer_of_object(item: MapObject) -> String:
	return resolve_layer(item.layer_id, object_kind(item))


func layer_of_road(road: Road) -> String:
	return resolve_layer(road.layer_id, "roads")


func layer_of_spawn(spawn: Spawn) -> String:
	return resolve_layer(spawn.layer_id, "spawns")


## `layer_id` y todos sus grupos de arriba (el primero es la capa).
func layer_chain(layer_id: String) -> Array[Layer]:
	var chain: Array[Layer] = []
	var layer := find_layer(layer_id)
	while layer != null and not chain.has(layer):
		chain.append(layer)
		layer = find_layer(layer.parent_id) if not layer.parent_id.is_empty() else null
	return chain


## Capas hijas directas de `parent_id` (vacío: las de arriba de todo), en orden.
func layer_children(parent_id: String) -> Array[Layer]:
	var list: Array[Layer] = []
	for layer in layers:
		if layer.parent_id == parent_id:
			list.append(layer)
	return list


## Lo de las capas para el historial (capas y cosas). `with_grass` agrega la densidad de pasto.
func capture_sections(with_grass: bool = false) -> Dictionary:
	var data := {
		"layers": layers.map(func(l: Layer) -> Dictionary: return l.to_dict()),
		"objects": objects.map(func(o: MapObject) -> Dictionary: return o.to_dict()),
		"roads": roads.map(func(r: Road) -> Dictionary: return r.to_dict()),
		"spawns": spawns.map(func(sp: Spawn) -> Dictionary: return sp.to_dict()),
	}
	if with_grass:
		data["grass"] = grass_density.duplicate()
	return data


## JUG-162: agrega a dos fotos de capture_sections la obra de tierra que cambió entre una y otra
## (`changes`: lo que devuelve Earthwork.rebuild) para que deshacer y rehacer la vuelvan exacta.
static func add_earth_to_sections(before: Dictionary, after: Dictionary, changes: Dictionary) -> void:
	var heights: Dictionary = changes.get("heights", {})
	var base: Dictionary = changes.get("base", {})
	if heights.is_empty() and base.is_empty():
		return
	var h0 := {}
	var h1 := {}
	for index: int in heights:
		h0[index] = (heights[index] as Vector2).x
		h1[index] = (heights[index] as Vector2).y
	var b0 := {}
	var b1 := {}
	for index: int in base:
		b0[index] = (base[index] as Vector2).x
		b1[index] = (base[index] as Vector2).y
	before["earth_heights"] = h0
	after["earth_heights"] = h1
	before["earth_base"] = b0
	after["earth_base"] = b1


## Vuelve a lo de `data` (capture_sections). Ocultar y bloquear se quedan como están ahora (no entran
## en deshacer).
func restore_sections(data: Dictionary) -> void:
	if data.has("layers"):
		var flags: Dictionary = {}
		for layer in layers:
			flags[layer.layer_id] = [layer.hidden, layer.locked]
		layers.clear()
		for entry: Dictionary in data["layers"]:
			var layer := Layer.from_dict(entry)
			if flags.has(layer.layer_id):
				layer.hidden = flags[layer.layer_id][0]
				layer.locked = flags[layer.layer_id][1]
			layers.append(layer)
	if data.has("objects"):
		objects.clear()
		for entry: Dictionary in data["objects"]:
			objects.append(MapObject.from_dict(entry))
	if data.has("roads"):
		roads.clear()
		for entry: Dictionary in data["roads"]:
			roads.append(Road.from_dict(entry))
	if data.has("spawns"):
		spawns.clear()
		for entry: Dictionary in data["spawns"]:
			spawns.append(Spawn.from_dict(entry))
	if data.has("grass"):
		grass_density = (data["grass"] as PackedByteArray).duplicate()
	# JUG-165 (parcela): capas y pesos del suelo, marcas de pintado a mano y pasto alto, por vértice.
	if data.has("ground_layers"):
		ground_layers.assign(data["ground_layers"])
		if ground_layers.is_empty():
			ground_weights = PackedByteArray()
	if data.has("ground_weights_full"):
		ground_weights = (data["ground_weights_full"] as PackedByteArray).duplicate()
	for index: int in data.get("ground_cells", {}):
		set_ground_word(index, int(data["ground_cells"][index]))
	for index: int in data.get("manual_cells", {}):
		set_ground_manual(index, int(data["manual_cells"][index]) != 0)
	if not grass_density.is_empty():
		for index: int in data.get("grass_cells", {}):
			grass_density[index] = int(data["grass_cells"][index])
	# JUG-162: obra de tierra (NAN en el original: sin guardar).
	for index: int in data.get("earth_heights", {}):
		heights[index] = float(data["earth_heights"][index])
	for index: int in data.get("earth_base", {}):
		var value := float(data["earth_base"][index])
		if is_nan(value):
			earth_base.erase(index)
		else:
			earth_base[index] = value


## Vértices por lado.
func side() -> int:
	return size_m + 1


func half_size() -> float:
	return size_m * CELL_M * 0.5


func index_of(ix: int, iz: int) -> int:
	return iz * side() + ix


func height_at_index(ix: int, iz: int) -> float:
	return heights[index_of(clampi(ix, 0, size_m), clampi(iz, 0, size_m))]


func set_height(ix: int, iz: int, value: float) -> void:
	heights[index_of(ix, iz)] = value


## Vértice de la rejilla en el mundo.
func vertex_position(ix: int, iz: int) -> Vector3:
	return Vector3(ix * CELL_M - half_size(), height_at_index(ix, iz), iz * CELL_M - half_size())


## Coordenadas de rejilla (fraccionarias) de un punto del mundo.
func grid_of(point: Vector3) -> Vector2:
	return Vector2((point.x + half_size()) / CELL_M, (point.z + half_size()) / CELL_M)


func contains(point: Vector3) -> bool:
	return absf(point.x) <= half_size() and absf(point.z) <= half_size()


## Altura del terreno en (x, z), interpolada en el triángulo de la celda como la colisión
## (HeightMapShape3D parte cada celda por la diagonal de (1,0) a (0,1); comprobado en ME-04).
## JUG-149: las mismas cuentas sin llamar a otras funciones (los caminos la llaman miles de veces).
func height_at(point: Vector3) -> float:
	var half := size_m * CELL_M * 0.5
	var gx := (point.x + half) / CELL_M
	var gz := (point.z + half) / CELL_M
	var ix := clampi(floori(gx), 0, size_m - 1)
	var iz := clampi(floori(gz), 0, size_m - 1)
	var fx := clampf(gx - ix, 0.0, 1.0)
	var fz := clampf(gz - iz, 0.0, 1.0)
	var row := size_m + 1
	var k := iz * row + ix
	var h00 := heights[k]
	var h10 := heights[k + 1]
	var h01 := heights[k + row]
	var h11 := heights[k + row + 1]
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


## El punto (x, z) sobre el terreno.
func on_ground(point: Vector3) -> Vector3:
	return Vector3(point.x, height_at(point), point.z)


func new_id(prefix: String) -> String:
	var id := "%s-%d" % [prefix, next_id]
	next_id += 1
	return id


func add_spawn(faction_id: String, point: Vector3, yaw_degrees: float, count: int = DEFAULT_SQUAD) -> Spawn:
	var spawn := Spawn.new()
	spawn.spawn_id = new_id("SPW")
	spawn.faction_id = faction_id
	spawn.x = point.x
	spawn.z = point.z
	spawn.yaw_degrees = yaw_degrees
	spawn.count = count
	spawns.append(spawn)
	return spawn


func add_object(definition_id: String, point: Vector3, yaw_degrees: float, params: Dictionary = {}) -> MapObject:
	var item := MapObject.new()
	item.params = params.duplicate(true)
	item.object_id = new_id("OBJ")
	item.definition_id = definition_id
	item.x = point.x
	item.z = point.z
	item.yaw_degrees = yaw_degrees
	objects.append(item)
	return item


## JUG-145: camino nuevo con los puntos `points` (x, z).
func add_road(kind: String, width: float, points: PackedVector2Array) -> Road:
	var road := Road.new()
	road.road_id = new_id("camino")
	road.kind = kind
	road.width = width
	road.points = points.duplicate()
	road.fit_elevations()
	roads.append(road)
	return road


func find_road(road_id: String) -> Road:
	for road in roads:
		if road.road_id == road_id:
			return road
	return null


func find_object(object_id: String) -> MapObject:
	for item in objects:
		if item.object_id == object_id:
			return item
	return null


## El objeto bajo `point` (el más cercano a su centro si hay varios), con `margin` m de tolerancia.
func object_at(point: Vector3, margin: float = 0.3) -> MapObject:
	var best: MapObject = null
	var best_distance := INF
	for item in objects:
		if not item.covers(point, margin):
			continue
		var distance := Vector2(item.x - point.x, item.z - point.z).length()
		if distance < best_distance:
			best_distance = distance
			best = item
	return best


## WB-4: índice de la capa de suelo `texture_id`; la añade si cabe (con la primera capa, todo el
## suelo queda con ella). -1 si ya hay MAX_GROUND_LAYERS.
func ground_layer_index(texture_id: String, add: bool = true) -> int:
	var index := ground_layers.find(texture_id)
	if index >= 0 or not add:
		return index
	if ground_layers.size() >= MAX_GROUND_LAYERS:
		return -1
	ground_layers.append(texture_id)
	if ground_layers.size() == 1:
		ground_weights.resize(side() * side() * 4)
		ground_weights.fill(0)
		for i in side() * side():
			ground_weights[i * 4] = FULL_WEIGHT
	return ground_layers.size() - 1


## JUG-144: giro (grados) de la capa `layer`.
func ground_angle(layer: int) -> float:
	return ground_angles[layer] if layer >= 0 and layer < ground_angles.size() else 0.0


## JUG-144: fija el giro (grados, 0–180) de la capa `layer`.
func set_ground_angle(layer: int, degrees: float) -> void:
	if layer < 0 or layer >= MAX_GROUND_LAYERS:
		return
	if ground_angles.size() < MAX_GROUND_LAYERS:
		ground_angles.resize(MAX_GROUND_LAYERS)
	ground_angles[layer] = fposmod(degrees, 180.0)


## Peso (0..255) de la capa `layer` en el vértice `index`.
func ground_weight(index: int, layer: int) -> int:
	return ground_weights[index * 4 + layer] if not ground_weights.is_empty() else (FULL_WEIGHT if layer == 0 else 0)


## Los cuatro pesos del vértice `index` en un entero (para el historial).
func ground_word(index: int) -> int:
	if ground_weights.is_empty():
		return FULL_WEIGHT
	return ground_weights.decode_u32(index * 4)


func set_ground_word(index: int, word: int) -> void:
	if not ground_weights.is_empty():
		ground_weights.encode_u32(index * 4, word)


## JUG-157: ¿el suelo del vértice `index` se pintó a mano?
func is_ground_manual(index: int) -> bool:
	return index >= 0 and index < ground_manual.size() and ground_manual[index] != 0


func set_ground_manual(index: int, on: bool) -> void:
	if ground_manual.size() != side() * side():
		if not on:
			return
		ground_manual.resize(side() * side())
		ground_manual.fill(0)
	ground_manual[index] = 1 if on else 0


## Dónde aparece cada soldado de `spawn`: en fila perpendicular a donde mira, sobre el terreno.
func squad_points(spawn: Spawn) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var lateral := spawn.facing().cross(Vector3.UP).normalized()
	for i in spawn.count:
		var offset := (i - (spawn.count - 1) * 0.5) * SQUAD_SPACING
		points.append(on_ground(Vector3(spawn.x, 0, spawn.z) + lateral * offset))
	return points


func find_spawn(spawn_id: String) -> Spawn:
	for spawn in spawns:
		if spawn.spawn_id == spawn_id:
			return spawn
	return null


## La aparición más cercana a `point` a menos de `radius` m (o null).
func spawn_near(point: Vector3, radius: float) -> Spawn:
	var best: Spawn = null
	var best_distance := radius
	for spawn in spawns:
		var distance := Vector2(spawn.x - point.x, spawn.z - point.z).length()
		if distance <= best_distance:
			best_distance = distance
			best = spawn
	return best


func to_dict() -> Dictionary:
	var spawn_list: Array = []
	for spawn in spawns:
		spawn_list.append(spawn.to_dict())
	var object_list: Array = []
	for item in objects:
		object_list.append(item.to_dict())
	var data := {
		"schema_version": SCHEMA_VERSION,
		"map_id": map_id,
		"display_name": display_name,
		"size_m": size_m,
		"cell_m": CELL_M,
		"next_id": next_id,
		"heights": Marshalls.raw_to_base64(heights.to_byte_array()),
		"spawns": spawn_list,
		"objects": object_list,
		"ground_layers": ground_layers.duplicate(),
		"ground_angles": Array(ground_angles),
		"roads": roads.map(func(r: Road) -> Dictionary: return r.to_dict()),
		"ground_weights": Marshalls.raw_to_base64(ground_weights) if not ground_weights.is_empty() else "",
		"ground_manual": Marshalls.raw_to_base64(ground_manual) if ground_manual.has(1) else "",
		"grass_density": Marshalls.raw_to_base64(grass_density) if not grass_density.is_empty() else "",
		"battle": battle.duplicate(true),
		"layers": layers.map(func(l: Layer) -> Dictionary: return l.to_dict()),
		"auto_rules": auto_rules.map(func(rule: Dictionary) -> Dictionary: return normalize_auto_rule(rule)),
		"earth_base": _earth_base_dict(),
	}
	if not backdrop.is_empty():
		data["backdrop"] = normalize_backdrop(backdrop)
	return data


## JUG-162: el terreno original de la obra de tierra para el archivo (índices y alturas en base64).
func _earth_base_dict() -> Dictionary:
	if earth_base.is_empty():
		return {}
	var keys := earth_base.keys()
	keys.sort()
	var indices := PackedInt32Array()
	var values := PackedFloat32Array()
	for index: int in keys:
		indices.append(index)
		values.append(float(earth_base[index]))
	return {"indices": Marshalls.raw_to_base64(indices.to_byte_array()), "heights": Marshalls.raw_to_base64(values.to_byte_array())}


## JUG-185: la imagen de fondo con sus campos y tipos (lo que falte, por defecto; tamaños de 1 m a 100 km).
static func normalize_backdrop(entry: Dictionary) -> Dictionary:
	return {
		"file": str(entry.get("file", "")).get_file(),
		"source": str(entry.get("source", "")).get_file(),
		"x": float(entry.get("x", 0.0)),
		"z": float(entry.get("z", 0.0)),
		"yaw": wrapf(float(entry.get("yaw", 0.0)), -180.0, 180.0),
		"width": clampf(float(entry.get("width", 100.0)), 1.0, 100000.0),
		"height": clampf(float(entry.get("height", 100.0)), 1.0, 100000.0),
		"opacity": clampf(float(entry.get("opacity", 0.6)), 0.0, 1.0),
		"visible": bool(entry.get("visible", true)),
	}


## JUG-159: una regla del pintado automático con sus campos y tipos (lo que falte, por defecto).
static func normalize_auto_rule(rule: Dictionary) -> Dictionary:
	return {
		"enabled": bool(rule.get("enabled", true)),
		"texture": str(rule.get("texture", "")),
		"mode": clampi(int(rule.get("mode", 0)), 0, 5),
		"value": float(rule.get("value", 0.0)),
		"blend": maxf(float(rule.get("blend", 0.0)), 0.0),
		"rough": maxf(float(rule.get("rough", 0.0)), 0.0),
		"grass": clampf(float(rule.get("grass", -1.0)), -1.0, 1.0),
	}


## null si los datos no son un mapa válido de una versión conocida.
static func from_dict(data: Dictionary) -> MapData:
	var version := int(data.get("schema_version", -1))
	if version < 1 or version > SCHEMA_VERSION:
		push_error("Mapa con versión desconocida: %d" % version)
		return null
	var map := MapData.create(int(data.get("size_m", 128)), str(data.get("map_id", "nuevo")))
	map.display_name = str(data.get("display_name", map.map_id))
	map.next_id = int(data.get("next_id", 1))
	var raw: PackedByteArray = Marshalls.base64_to_raw(str(data.get("heights", "")))
	var loaded := raw.to_float32_array()
	if loaded.size() != map.heights.size():
		push_error("Mapa %s: %d alturas, se esperaban %d" % [map.map_id, loaded.size(), map.heights.size()])
		return null
	map.heights = loaded
	for entry: Variant in data.get("spawns", []):
		if entry is Dictionary:
			map.spawns.append(Spawn.from_dict(entry))
	for entry: Variant in data.get("objects", []):
		if entry is Dictionary:
			map.objects.append(MapObject.from_dict(entry))
	# WB-4: las capas de suelo son opcionales (mapas de WB-1…3 no las tienen).
	for layer: Variant in data.get("ground_layers", []):
		map.ground_layers.append(str(layer))
	for angle: Variant in data.get("ground_angles", []):
		map.ground_angles.append(float(angle))
	for entry: Variant in data.get("roads", []):
		if entry is Dictionary:
			var road := Road.from_dict(entry)
			if road.points.size() >= 2:
				map.roads.append(road)
	var weights := Marshalls.base64_to_raw(str(data.get("ground_weights", "")))
	if not map.ground_layers.is_empty():
		if weights.size() != map.side() * map.side() * 4:
			push_error("Mapa %s: pesos de suelo de tamaño %d, se esperaban %d" % [map.map_id, weights.size(), map.side() * map.side() * 4])
			return null
		map.ground_weights = weights
	# JUG-157: marca de pintado a mano (opcional; de otro tamaño se ignora).
	var manual := Marshalls.base64_to_raw(str(data.get("ground_manual", "")))
	if manual.size() == map.side() * map.side():
		map.ground_manual = manual
	# JUG-159: reglas del pintado automático (opcional).
	for entry: Variant in data.get("auto_rules", []):
		if entry is Dictionary and map.auto_rules.size() < MAX_AUTO_RULES:
			map.auto_rules.append(normalize_auto_rule(entry))
	var grass := Marshalls.base64_to_raw(str(data.get("grass_density", "")))
	if not grass.is_empty():
		if grass.size() != map.side() * map.side():
			push_error("Mapa %s: densidad de pasto de tamaño %d, se esperaban %d" % [map.map_id, grass.size(), map.side() * map.side()])
			return null
		map.grass_density = grass
	# JUG-162: terreno original de la obra de tierra (opcional).
	var earth: Variant = data.get("earth_base", {})
	if earth is Dictionary and (earth as Dictionary).has("indices"):
		var indices := Marshalls.base64_to_raw(str(earth["indices"])).to_int32_array()
		var values := Marshalls.base64_to_raw(str(earth.get("heights", ""))).to_float32_array()
		if indices.size() == values.size():
			for k in indices.size():
				# JUG-163: las claves negativas son retoques a mano encima de la obra (Earthwork.offset_key).
				if indices[k] >= -map.heights.size() and indices[k] < map.heights.size():
					map.earth_base[indices[k]] = values[k]
	# JUG-112: opcional (los mapas de antes no lo tienen).
	var saved_battle: Variant = data.get("battle", {})
	if saved_battle is Dictionary:
		map.battle = saved_battle
	# JUG-185: imagen de fondo (opcional; sin nombre de archivo no hay imagen).
	var saved_backdrop: Variant = data.get("backdrop", {})
	if saved_backdrop is Dictionary and not str((saved_backdrop as Dictionary).get("file", "")).is_empty():
		map.backdrop = normalize_backdrop(saved_backdrop)
	# JUG-151: versión 2. En la 1 (o si faltan) se ponen las capas por defecto (create ya las puso).
	var saved_layers: Variant = data.get("layers", [])
	if saved_layers is Array and not (saved_layers as Array).is_empty():
		map.layers.clear()
		for entry: Variant in saved_layers:
			if entry is Dictionary:
				map.layers.append(Layer.from_dict(entry))
		map.ensure_layers()
	return map


static func path_for(id: String) -> String:
	return MAPS_DIR.path_join(id + EXTENSION)


## Nombre de archivo seguro a partir de lo que escribe el usuario.
static func sanitize_id(text: String) -> String:
	var id := ""
	for character in text.strip_edges().to_lower():
		if (character >= "a" and character <= "z") or (character >= "0" and character <= "9") or character == "-" or character == "_":
			id += character
		elif character == " ":
			id += "_"
	return id if not id.is_empty() else "mapa"


func save(path: String = "") -> Error:
	var target := path if not path.is_empty() else path_for(map_id)
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_dict(), "\t"))
	return OK


static func load_file(path: String) -> MapData:
	if not FileAccess.file_exists(path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("Mapa ilegible: %s" % path)
		return null
	return from_dict(parsed)


## IDs de los mapas guardados.
static func saved_ids() -> Array[String]:
	var ids: Array[String] = []
	var dir := DirAccess.open(MAPS_DIR)
	if dir == null:
		return ids
	for file_name in dir.get_files():
		if file_name.ends_with(EXTENSION):
			ids.append(file_name.trim_suffix(EXTENSION))
	ids.sort()
	return ids


## Bytes en base64 para los archivos del mapa; vacío para una lista vacía (Godot da error al codificarla).
static func encode_bytes(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes) if not bytes.is_empty() else ""
