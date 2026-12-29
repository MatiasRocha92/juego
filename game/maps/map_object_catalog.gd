class_name MapObjectCatalog
extends RefCounted

## WB-2 (JUG-095, D284): definiciones de los objetos que se colocan en el creador de mapas.
## Definiciones compartidas e inmutables: el mapa guarda solo `definition_id` y la colocación.
## Geometría provisional (cajas y cilindros) hasta aprobar la jugabilidad; el modelo final se
## cambia aquí sin tocar los mapas.
## Tipos:
## - "box": una caja en la capa del mundo. Si `cover`, lleva CoverVolume (sitios de cobertura en
##   sus caras) y, si sus medidas lo permiten, VaultVolume (se salta; VaultVolume.is_vaultable).
## - "tree": tronco con colisión (para balas, vista y paso) y copa sin colisión.
## - "house" (WB-3, D285): casa de HouseGenerator por la semilla de `params.seed`, con texturas
##   de paredes y suelo (HouseBuilder). Su huella sale de la casa, no de `size`.
## - "fence" (JUG-100, doc 19): valla de pueblo; colisión de una caja fina y dibujo de postes,
##   travesaños y tablas (o chapa). Las de madera y chapa se atraviesan a tiros (`penetrable`) y no
##   son cobertura; tapan la vista.
## Pueblo ucraniano (doc 19): vallas de tablas (parkan), de chapa y de ladrillo, cobertizo (sarai),
## cocina de verano y pozo. Geometría provisional.
## - "gate" (JUG-164, JUG-165): hoja de portón de 1,5 m (tablas, tablas pintadas o chapa), dibujada como
##   valla. El objeto está en la bisagra y la hoja sale hacia +x; params «open»: giro en grados (0:
##   cerrada). En la partida, cerrada, se abre sola cuando llega alguien (GateLeaf) y no se hornea en la
##   navegación (cuelga fuera de la región, como las puertas de las casas).
## - "cellar" (JUG-101): bodega de montículo con interior (CellarGenerator), un edificio como la casa.
## - "outbuilding" (JUG-170, D367): cocina de verano y cobertizo (OutbuildingGenerator, por la semilla de
##   `params.seed`): edificios chicos con interior que se rompen como las casas.
## JUG-174 (C-11, D380–D382): obstáculos sueltos.
## - "wire": alambrada (concertina o de postes). Colisión solo en la capa de obstáculos
##   (MapObjectBuilder.OBSTACLE_LAYER: la chocan los soldados y la navegación; balas y vista la cruzan); se
##   cruza despacio por enlaces (VaultVolume con `crossing_seconds`) si rodear cuesta mucho más.
## - "hedgehog": erizo checo de vigas de acero: corta el paso a su pie (capa de obstáculos), no para balas.
## - "minefield": campo minado marcado (estacas, cinta y carteles); sin colisión; en la partida lo arma
##   MinefieldService. `size` x y z: el rectángulo del campo.
## - El diente de dragón es una caja con modelo de grafo (PropStructures), como los muros.
## JUG-175 (C-12, D383–D386): obras de tierra. Las trincheras se trazan con la herramienta de caminos
## (MapData.Road.KIND_TRENCH, D386); aquí, los pozos y las posiciones.
## - "trench": pozo de tirador. En el creador, una banda de tierra; en la partida lo cava ya hecho
##   TrenchService (MapObjectBuilder.trench_piece_of). Largo fijo: una punta recta (el frente para tirar) y una
##   rampa para salir.
## - "position": posición preparada. No existe como objeto: al ponerla se ponen sus piezas (PRESETS), cada una
##   un objeto normal (pozo, parapeto de sacos).
## Una definición desconocida (mapa de un addon que no está) no se construye y lo avisa el validador.

class Definition:
	extends RefCounted
	var definition_id: String
	var display_name: String
	var kind: String
	## Caja: ancho (x), alto, fondo (z). Árbol: ancho del tronco, alto total, ancho del tronco.
	var size: Vector3
	var color: Color
	var cover: bool
	## Las balas la atraviesan (LineOfFire.PENETRABLE_META): madera fina, chapa.
	var penetrable: bool
	## Valla: "boards" (tablas verticales) o "sheet" (chapa ondulada); vacío en las demás.
	var fence_style: String

	func _init(id: String, name: String, object_kind: String, object_size: Vector3, object_color: Color, is_cover: bool,
			is_penetrable: bool = false, style: String = "") -> void:
		definition_id = id
		display_name = name
		kind = object_kind
		size = object_size
		color = object_color
		cover = is_cover
		penetrable = is_penetrable
		fence_style = style

	## Medio tamaño de la huella en el suelo (x, z), para elegir y para asentar en el terreno.
	func footprint_half() -> Vector2:
		if kind == "tree":
			return Vector2(MapObjectCatalog.TREE_CROWN_RADIUS * 0.5, MapObjectCatalog.TREE_CROWN_RADIUS * 0.5)
		return Vector2(size.x, size.z) * 0.5


const TREE_CROWN_RADIUS: float = 2.4
const HOUSE_ID: String = "house"
## JUG-320 (D634): refugio de trinchera (kind "shelter"). En la partida lo pone MapLab ya construido, pegado a la trinchera más
## cercana (TrenchShelters.plan_at); en el creador, un bulto de tierra con su puerta.
const SHELTER_ID: String = "trench_shelter"
## JUG-321: el precario (ShelterKind "dugout"), casi a ras del suelo.
const DUGOUT_ID: String = "trench_dugout"
const SANDBAG_COLOR: Color = Color(0.66, 0.58, 0.42)
const CONCRETE_COLOR: Color = Color(0.6, 0.6, 0.58)
const BRICK_COLOR: Color = Color(0.58, 0.38, 0.3)
const WOOD_COLOR: Color = Color(0.5, 0.38, 0.24)
const FENCE_WOOD_COLOR: Color = Color(0.45, 0.4, 0.33)
const FENCE_GREEN_COLOR: Color = Color(0.25, 0.42, 0.3)
const SHEET_COLOR: Color = Color(0.36, 0.45, 0.55)
const WHITEWASH_COLOR: Color = Color(0.9, 0.89, 0.84)
const SHED_COLOR: Color = Color(0.48, 0.44, 0.38)
const EARTH_COLOR: Color = Color(0.4, 0.36, 0.27)
const WIRE_COLOR: Color = Color(0.34, 0.32, 0.3)
const STEEL_COLOR: Color = Color(0.3, 0.29, 0.27)
const MINE_SIGN_COLOR: Color = Color(0.78, 0.12, 0.1)

## Piezas de cada posición preparada, en su marco (x a lo largo, el frente hacia -z; grados): {id, x, z, yaw}.
## El pozo empieza en -x con la punta recta.
const PRESETS: Dictionary = {
	"position_rifle": [
		{"id": "foxhole", "x": 0.0, "z": 0.0, "yaw": 0.0},
		{"id": "sandbags_low_short", "x": -0.9, "z": -1.35, "yaw": 0.0},
		{"id": "sandbags_low_short", "x": -2.05, "z": -0.2, "yaw": 90.0},
	],
	"position_mg": [
		{"id": "foxhole_double", "x": 0.0, "z": 0.0, "yaw": 0.0},
		{"id": "sandbags_low", "x": -1.0, "z": -1.35, "yaw": 0.0},
		{"id": "sandbags_low_short", "x": -2.65, "z": -0.2, "yaw": 90.0},
		{"id": "sandbags_low_short", "x": 1.25, "z": -1.55, "yaw": -25.0},
	],
}

static var _definitions: Dictionary = {}
static var _order: Array[String] = []


static func _ensure() -> void:
	if not _definitions.is_empty():
		return
	for definition: Definition in [
		Definition.new("sandbags", "Sacos terreros (3 m)", "box", Vector3(3.0, 1.0, 0.8), SANDBAG_COLOR, true),
		Definition.new("sandbags_short", "Sacos terreros (1,5 m)", "box", Vector3(1.5, 1.0, 0.8), SANDBAG_COLOR, true),
		Definition.new("low_wall", "Muro bajo de ladrillo", "box", Vector3(4.0, 1.3, 0.6), BRICK_COLOR, true),
		Definition.new("concrete_wall", "Muro alto de hormigón", "box", Vector3(6.0, 2.5, 0.6), CONCRETE_COLOR, true),
		Definition.new("concrete_block", "Bloque de hormigón", "box", Vector3(1.2, 2.5, 1.2), CONCRETE_COLOR, true),
		Definition.new("crate", "Caja de madera", "box", Vector3(1.2, 1.0, 1.2), WOOD_COLOR, true),
		Definition.new("tree", "Árbol de hoja (8 m)", "tree", Vector3(0.5, 8.0, 0.5), WOOD_COLOR.darkened(0.2), false),
		Definition.new("tree_broad", "Árbol grande de copa ancha (13 m)", "tree", Vector3(1.0, 13.0, 1.0), WOOD_COLOR.darkened(0.2), false),
		Definition.new("tree_pine_tall", "Pino alto (12 m)", "tree", Vector3(0.35, 12.0, 0.35), WOOD_COLOR.darkened(0.2), false),
		Definition.new("tree_pine", "Pino (9 m)", "tree", Vector3(0.3, 9.0, 0.3), WOOD_COLOR.darkened(0.2), false),
		Definition.new("tree_pine_young", "Pino joven (7 m)", "tree", Vector3(0.25, 7.0, 0.25), WOOD_COLOR.darkened(0.2), false),
		Definition.new(HOUSE_ID, "Casa (por semilla)", "house", Vector3.ONE, Color.WHITE, true),
		Definition.new("fence_boards", "Valla de tablas (3 m)", "fence", Vector3(3.0, 1.5, 0.1), FENCE_WOOD_COLOR, false, true, "boards"),
		Definition.new("fence_boards_green", "Valla de tablas pintada (3 m)", "fence", Vector3(3.0, 1.5, 0.1), FENCE_GREEN_COLOR, false, true, "boards"),
		Definition.new("fence_sheet", "Valla de chapa (3 m)", "fence", Vector3(3.0, 2.0, 0.08), SHEET_COLOR, false, true, "sheet"),
		Definition.new("fence_brick", "Valla de ladrillo (3 m)", "box", Vector3(3.0, 1.8, 0.25), BRICK_COLOR, true),
		Definition.new("gate_leaf_boards", "Hoja de portón de tablas (1,5 m)", "gate", Vector3(1.5, 1.6, 0.1), FENCE_WOOD_COLOR, false, true, "boards"),
		Definition.new("gate_leaf_green", "Hoja de portón pintada (1,5 m)", "gate", Vector3(1.5, 1.6, 0.1), FENCE_GREEN_COLOR, false, true, "boards"),
		Definition.new("gate_leaf_sheet", "Hoja de portón de chapa (1,5 m)", "gate", Vector3(1.5, 2.0, 0.08), SHEET_COLOR, false, true, "sheet"),
		Definition.new("shed", "Cobertizo (sarai)", "outbuilding", Vector3(3.0, 2.4, 4.0), SHED_COLOR, true),
		Definition.new("summer_kitchen", "Cocina de verano", "outbuilding", Vector3(3.5, 2.6, 4.0), WHITEWASH_COLOR, true),
		Definition.new("well", "Pozo", "box", Vector3(1.1, 0.9, 1.1), CONCRETE_COLOR, true),
		Definition.new("cellar", "Bodega (pogreb)", "cellar", Vector3.ONE, EARTH_COLOR, true),
		Definition.new("wire_concertina", "Alambrada de concertina (6 m)", "wire", Vector3(6.0, 0.9, 1.0), WIRE_COLOR, false, true),
		Definition.new("wire_fence", "Alambrada de postes (6 m)", "wire", Vector3(6.0, 1.3, 0.35), WIRE_COLOR, false, true),
		Definition.new("dragon_tooth", "Diente de dragón", "box", Vector3(1.1, 1.0, 1.1), CONCRETE_COLOR, true),
		Definition.new("czech_hedgehog", "Erizo checo", "hedgehog", Vector3(1.6, 1.3, 1.6), STEEL_COLOR, false, true),
		Definition.new("minefield_small", "Campo minado marcado (10 × 10 m)", "minefield", Vector3(10.0, 1.0, 10.0), MINE_SIGN_COLOR, false),
		Definition.new("minefield", "Campo minado marcado (20 × 10 m)", "minefield", Vector3(20.0, 1.0, 10.0), MINE_SIGN_COLOR, false),
		Definition.new("minefield_large", "Campo minado marcado (30 × 20 m)", "minefield", Vector3(30.0, 1.0, 20.0), MINE_SIGN_COLOR, false),
		Definition.new("foxhole", "Pozo de tirador (1 soldado)", "trench", Vector3(3.2, 0.2, 3.8), EARTH_COLOR, false),
		Definition.new("foxhole_double", "Pozo de tirador doble (2 soldados)", "trench", Vector3(4.4, 0.2, 3.8), EARTH_COLOR, false),
		Definition.new(SHELTER_ID, "Refugio de trinchera (6 soldados)", "shelter", Vector3(3.5, 1.0, 3.9), EARTH_COLOR, false),
		Definition.new(DUGOUT_ID, "Refugio precario (4 soldados)", "shelter", Vector3(3.0, 0.3, 3.0), EARTH_COLOR, false),
		Definition.new("sandbags_low", "Parapeto de sacos (3 m)", "box", Vector3(3.0, 0.2, 0.8), SANDBAG_COLOR, false),
		Definition.new("sandbags_low_short", "Parapeto de sacos (1,5 m)", "box", Vector3(1.5, 0.2, 0.8), SANDBAG_COLOR, false),
		Definition.new("position_rifle", "Posición preparada: tirador", "position", Vector3(4.5, 0.2, 3.8), EARTH_COLOR, false),
		Definition.new("position_mg", "Posición preparada: ametralladora", "position", Vector3(5.5, 0.2, 3.8), EARTH_COLOR, false),
	]:
		_definitions[definition.definition_id] = definition
		_order.append(definition.definition_id)


static func get_definition(definition_id: String) -> Definition:
	_ensure()
	return _definitions.get(definition_id)


static func ids() -> Array[String]:
	_ensure()
	return _order.duplicate()
