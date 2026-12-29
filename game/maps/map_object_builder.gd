class_name MapObjectBuilder
extends RefCounted

## WB-2 (JUG-095, D284) y WB-3 (JUG-096, D285): construye el nodo de un objeto del mapa desde su
## definición (MapObjectCatalog) y su colocación (MapData.MapObject). Lo usan el editor y la
## partida, para que lo que se ve al editar sea lo que se juega.
## Asiento en el terreno:
## - cajas y árboles: la base, a la altura más baja bajo la huella (nunca flotan; en cuesta quedan
##   algo enterrados del lado alto);
## - casas: el suelo de la planta baja, a la más alta (más HOUSE_FLOOR_RAISE) y un cimiento macizo
##   hasta por debajo de la más baja. Con mucho desnivel la puerta queda alta: lo avisa el validador
##   (`unevenness`) y el editor tiene «Aplanar bajo la casa».
## `gameplay`: añade CoverVolume y VaultVolume (solo en la partida: registran cobertura y enlaces
## de salto en la navegación; en el editor sobran).
## JUG-100 (D288): `params.style` elige el generador: "ua" (casa rural ucraniana, por defecto, doc 19)
## o "lab" (la de los laboratorios). En "ua" el suelo queda a la altura del zócalo sobre lo más alto.
## Una casa es un nodo con el ID del objeto que contiene su Building (metadato BUILDING_META) y todos
## sus cuerpos; el ID del edificio es el del objeto.
## JUG-101 (D290): `params.floors` (1 o 2; casas «ua») y `params.damage` ("" o "damaged"; JUG-111: "ruined" carga "damaged",
## HouseDamage). La bodega (`kind` "cellar") es un edificio más (CellarGenerator).
## JUG-102 (D291): un edificio con la altura fijada (`MapObject.y`) no sigue al terreno: su planta es
## un recorte del terreno (`cutouts`, MapTerrain) y el terreno de alrededor se puede subir contra
## una pared o bajar sin mover la casa. El cimiento baja hasta lo más bajo del terreno bajo la planta.
## La bodega va enterrada: su `y` es el suelo de la bóveda, una planta por debajo del terreno.

## JUG-156: tamaño permitido de un objeto (params «scale»).
const MIN_OBJECT_SCALE: float = 0.5
const MAX_OBJECT_SCALE: float = 2.0
const TRUNK_HEIGHT_FACTOR: float = 0.6
const BUILDING_META: String = "building"
## JUG-108: el HouseBuilder de la casa (en la partida, para hacerla destructible).
const BUILDER_META: String = "house_builder"
const HOUSE_FLOOR_RAISE: float = 0.05
## El cimiento baja esto por debajo del punto más bajo del terreno bajo la casa.
const FOUNDATION_EXTRA: float = 0.3
## JUG-102: el desnivel alrededor de la casa se mide a esto de sus paredes (m).
const EXPOSURE_RING: float = 0.4
## Vallas: separación de los postes y de las tablas (m).
const FENCE_POST_STEP: float = 1.5
const FENCE_BOARD_STEP: float = 0.14

const DEFAULT_HOUSE_STYLE: String = "ua"
const HOUSE_STYLES: Array[String] = ["ua", "lab"]

const GATE_META: StringName = &"gate_leaf"
const PROP_META: StringName = &"prop_model"
## JUG-174 (D380–D381): capa física de los obstáculos (bit 7): la chocan los soldados y la lee la horneada de
## la navegación; la vista, las balas y las coberturas (máscara 1) no.
const OBSTACLE_LAYER: int = 64
const MINEFIELD_META: StringName = &"minefield"
const MINE_STAKE_STEP: float = 3.0
## Cruce de alambrada: segundos y lo que cuesta en metros de ruta (rodear tiene que salir más largo que esto).
const WIRE_CONCERTINA_SECONDS: float = 6.0
const WIRE_CONCERTINA_COST: float = 14.0
const WIRE_FENCE_SECONDS: float = 4.0
const WIRE_FENCE_COST: float = 9.0

## JUG-175 (C-12, D383): pozos de tirador. En la partida el nodo lleva TRENCH_META ({line, ramp_start, ramp_end,
## join}) y TrenchService lo cava; en el creador se ve una banda de tierra (TrenchBand).
const TRENCH_META: StringName = &"trench_piece"
const TRENCH_DEFAULT_LENGTH: float = 10.0
const TRENCH_MIN_LENGTH: float = 2.0
const TRENCH_MAX_LENGTH: float = 200.0
## Pozos: [largo, rampa del principio, rampa del final] (m). Sin forma: `params.length` y rampas en las dos puntas.
## JUG-176 (D391): sin rampas: se entra y se sale trepando (TrenchService, enlaces para trepar).
const TRENCH_SHAPES: Dictionary = {"foxhole": [3.2, 0.0, 0.0], "foxhole_double": [4.4, 0.0, 0.0]}
## JUG-175 (D385): parapeto de sacos bajo (0,2 m, para tirar por encima desde el pozo). La navegación subiría
## encima (sube escalones de 0,25 m) y el cuerpo no: en la partida lleva una caja en la capa de obstáculos
## (STEP_BLOCK_HEIGHT de alto) que se rodea o se cruza por encima en STEP_SECONDS (enlaces de VaultVolume).
const LOW_PARAPETS: Array[String] = ["sandbags_low", "sandbags_low_short"]
const STEP_BLOCK_HEIGHT: float = 1.0
const STEP_SECONDS: float = 1.0
const STEP_COST: float = 2.0

static var _layouts: Dictionary = {}

const DOOR_STRIP: float = 1.2


## Casa de la semilla, el estilo ("ua", "lab" o "cellar"), las plantas (solo «ua») y el estado (en
## caché: la generación es determinista).
## JUG-172: `house_kind`, el tipo de la casa «ua» de una planta (UkrainianHouseGenerator.HOUSE_TYPES o "auto").
static func house_layout(house_seed_value: int, style: String = DEFAULT_HOUSE_STYLE, floors: int = 1,
		damage: String = "", house_kind: String = "veranda") -> HouseGenerator.HouseLayout:
	var kind := UkrainianHouseGenerator.resolve_type(house_kind, house_seed_value, floors) if style == "ua" else ""
	var key := "%s:%d:%d:%s:%s" % [style, house_seed_value, floors, damage, kind]
	if not _layouts.has(key):
		var layout: HouseGenerator.HouseLayout
		match style:
			"lab":
				layout = HouseGenerator.generate(house_seed_value)
			"cellar":
				layout = CellarGenerator.create(house_seed_value)
			"summer_kitchen", "shed":
				layout = OutbuildingGenerator.create(house_seed_value, style)
			_:
				layout = UkrainianHouseGenerator.create(house_seed_value, floors, kind)
		_layouts[key] = HouseDamage.apply(layout, damage)
	return _layouts[key]


static func house_style(item: MapData.MapObject) -> String:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	if definition != null and definition.kind == "cellar":
		return "cellar"
	# JUG-170: la cocina de verano y el cobertizo, por su definición.
	if definition != null and definition.kind == "outbuilding":
		return definition.definition_id
	var style := str(item.params.get("style", DEFAULT_HOUSE_STYLE))
	return style if HOUSE_STYLES.has(style) else DEFAULT_HOUSE_STYLE


## JUG-172 (D369): tipo de la casa («type»). Los mapas viejos no lo tienen: la casa de veranda de siempre.
static func house_kind(item: MapData.MapObject) -> String:
	var kind := str(item.params.get("type", "veranda"))
	return kind if kind == UkrainianHouseGenerator.AUTO_TYPE or UkrainianHouseGenerator.HOUSE_TYPES.has(kind) else "veranda"


static func house_floors(item: MapData.MapObject) -> int:
	return clampi(int(item.params.get("floors", 1)), 1, 2)


static func house_damage(item: MapData.MapObject) -> String:
	var damage := str(item.params.get("damage", ""))
	# JUG-111: las ruinas ya no existen; un mapa viejo las carga dañadas.
	if damage == HouseDamage.RUINED:
		return HouseDamage.DAMAGED
	return damage if HouseDamage.STATES.has(damage) else ""


static func layout_of(item: MapData.MapObject) -> HouseGenerator.HouseLayout:
	var style := house_style(item)
	return house_layout(house_seed(item), style, house_floors(item) if style == "ua" else 1,
		house_damage(item) if style == "ua" or style == "lab" else "", house_kind(item))


## ¿Es un edificio (casa o bodega: Building con habitaciones)?
static func is_building_kind(kind: String) -> bool:
	return kind == "house" or kind == "cellar" or kind == "outbuilding"


## Altura del suelo de la casa sobre lo más alto del terreno bajo ella.
static func floor_raise(item: MapData.MapObject) -> float:
	return maxf(HOUSE_FLOOR_RAISE, layout_of(item).floor_raise)


## JUG-173 (D375): la bodega y los edificios del patio de un mapa viejo sin semilla salen del id (no todos
## iguales).
static func house_seed(item: MapData.MapObject) -> int:
	if not item.params.has("seed"):
		var definition := MapObjectCatalog.get_definition(item.definition_id)
		if definition != null and (definition.kind == "cellar" or definition.kind == "outbuilding"):
			return absi(hash(item.object_id)) % 1000000
	return int(item.params.get("seed", 0))


## Medio tamaño de la huella (x, z) en el marco del objeto.
static func footprint_half(item: MapData.MapObject) -> Vector2:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	if definition == null:
		return Vector2(0.5, 0.5)
	if is_building_kind(definition.kind):
		return HouseBuilder.outer_half(layout_of(item))
	if definition.kind == "trench":
		return Vector2(trench_length(item) * 0.5, Trench.top_half() + Trench.BERM_WIDTH * 0.5)
	return definition.footprint_half() * object_scale(item)


## JUG-156 (D353): tamaño de un objeto que no es edificio (params «scale», 0,5–2; 1 si no tiene). Las
## casas y bodegas no se escalan.
static func object_scale(item: MapData.MapObject) -> float:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	if definition == null or is_building_kind(definition.kind) or definition.kind in ["trench", "position", "shelter"]:
		return 1.0
	return clampf(float(item.params.get("scale", 1.0)), MIN_OBJECT_SCALE, MAX_OBJECT_SCALE)


## Definición con la medida escalada (la misma si el tamaño es 1): la geometría, la colisión, la
## cobertura y el salto salen de la medida escalada, en el creador y en la partida.
static func sized_definition(item: MapData.MapObject, definition: MapObjectCatalog.Definition) -> MapObjectCatalog.Definition:
	var factor := object_scale(item)
	if is_equal_approx(factor, 1.0):
		return definition
	return MapObjectCatalog.Definition.new(definition.definition_id, definition.display_name, definition.kind,
		definition.size * factor, definition.color, definition.cover, definition.penetrable, definition.fence_style)


## Alturas del terreno bajo la huella: [más baja, más alta] (rejilla de muestras de ≤ 1 m).
static func ground_range(map: MapData, item: MapData.MapObject) -> Vector2:
	var half := footprint_half(item)
	var basis := Basis(Vector3.UP, deg_to_rad(item.yaw_degrees))
	var center := Vector3(item.x, 0, item.z)
	var steps := Vector2i(maxi(1, ceili(half.x * 2.0)), maxi(1, ceili(half.y * 2.0)))
	var lowest := INF
	var highest := -INF
	for iz in steps.y + 1:
		for ix in steps.x + 1:
			var local := Vector3(-half.x + 2.0 * half.x * ix / steps.x, 0, -half.y + 2.0 * half.y * iz / steps.y)
			var ground := map.height_at(center + basis * local)
			lowest = minf(lowest, ground)
			highest = maxf(highest, ground)
	return Vector2(lowest, highest)


## Desnivel del terreno bajo la huella (m).
static func unevenness(map: MapData, item: MapData.MapObject) -> float:
	var ground := ground_range(map, item)
	return ground.y - ground.x


## Altura de la base del objeto (el suelo de la planta baja en una casa).
static func base_height(map: MapData, item: MapData.MapObject) -> float:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	if definition != null and is_building_kind(definition.kind) and item.has_height():
		return item.y
	return auto_base_height(map, item)


## La base que tomaría el objeto sobre el terreno de debajo: la casa, con el suelo sobre lo más alto
## (más su zócalo); la bodega, con la puerta a ras del suelo de delante; lo demás, sobre lo más bajo.
static func auto_base_height(map: MapData, item: MapData.MapObject) -> float:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	if definition != null and definition.kind == "cellar":
		return _ground_at_door(map, item) + HOUSE_FLOOR_RAISE - HouseGenerator.FLOOR_HEIGHT
	var ground := ground_range(map, item)
	if definition != null and is_building_kind(definition.kind):
		return ground.y + floor_raise(item)
	return ground.x


## JUG-308: lo más alto del terreno delante de la puerta de la bodega (a lo ancho del cuello, hasta DOOR_STRIP m). En una
## ladera se entierra a esa altura, no a la del punto más alto de la planta, que dejaba el frente en el aire.
static func _ground_at_door(map: MapData, item: MapData.MapObject) -> float:
	var neck := layout_of(item).cellar.neck
	var basis := Basis(Vector3.UP, deg_to_rad(item.yaw_degrees))
	var highest := -INF
	for ix in 3:
		for iz in 3:
			var local := Vector3(lerpf(neck.position.x, neck.end.x, ix * 0.5), 0, neck.position.y - DOOR_STRIP * iz * 0.5)
			highest = maxf(highest, map.height_at(Vector3(item.x, 0, item.z) + basis * local))
	return highest


## ¿Es un edificio que guarda su altura (casa o bodega)?
static func is_building(item: MapData.MapObject) -> bool:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	return definition != null and is_building_kind(definition.kind)


## JUG-102: el suelo por el que se entra (el de la casa; en la bodega, el de la caseta, a ras de suelo).
static func floor_level(map: MapData, item: MapData.MapObject) -> float:
	var base := base_height(map, item)
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	return base + HouseGenerator.FLOOR_HEIGHT if definition != null and definition.kind == "cellar" else base


## JUG-102: a qué altura debería quedar el terreno alrededor (el suelo de entrada menos el zócalo).
static func ground_level(map: MapData, item: MapData.MapObject) -> float:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	var raise := HOUSE_FLOOR_RAISE if definition != null and definition.kind == "cellar" else floor_raise(item)
	return floor_level(map, item) - raise


## JUG-102: lo más que queda el suelo de entrada por encima del terreno, alrededor de la planta (a
## EXPOSURE_RING m de las paredes, cada metro). El terreno más alto que el suelo (tierra contra una
## pared) no cuenta.
static func max_exposure(map: MapData, item: MapData.MapObject) -> float:
	var half := footprint_half(item) + Vector2.ONE * EXPOSURE_RING
	var basis := Basis(Vector3.UP, deg_to_rad(item.yaw_degrees))
	var center := Vector3(item.x, 0, item.z)
	var level := floor_level(map, item)
	var worst := 0.0
	var steps := Vector2i(maxi(1, ceili(half.x * 2.0)), maxi(1, ceili(half.y * 2.0)))
	for i in steps.x + 1:
		for z_side: float in [-1.0, 1.0]:
			var local := Vector3(-half.x + 2.0 * half.x * i / steps.x, 0, z_side * half.y)
			worst = maxf(worst, level - map.height_at(center + basis * local))
	for i in steps.y + 1:
		for x_side: float in [-1.0, 1.0]:
			var local := Vector3(x_side * half.x, 0, -half.y + 2.0 * half.y * i / steps.y)
			worst = maxf(worst, level - map.height_at(center + basis * local))
	return worst


## JUG-102: plantas de los edificios del mapa, que el terreno recorta: [{center (x, z), half, yaw
## (rad)}].
static func cutouts(map: MapData) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in map.objects:
		var definition := MapObjectCatalog.get_definition(item.definition_id)
		if definition != null and is_building_kind(definition.kind):
			result.append({"center": Vector2(item.x, item.z), "half": footprint_half(item), "yaw": deg_to_rad(item.yaw_degrees)})
	return result


## Construye el objeto como hijo de `parent` (null si la definición no existe). Una casa pone su
## Building en `building_parent` (si no, dentro de su nodo): en la partida tiene que quedar fuera de
## la región de navegación, porque las hojas de las puertas cerradas son colisión del mundo y el
## horneado las tomaría por paredes (en los laboratorios el edificio cuelga de World por lo mismo).
static func add(parent: Node, map: MapData, item: MapData.MapObject, gameplay: bool, building_parent: Node = null) -> Node3D:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	if definition == null:
		return null
	var root: Node3D
	if is_building_kind(definition.kind) or definition.kind in ["gate", "minefield", "trench", "position", "shelter"]:
		root = Node3D.new()
	else:
		root = StaticBody3D.new()
	root.name = item.object_id
	root.rotation_degrees.y = item.yaw_degrees
	root.position = Vector3(item.x, base_height(map, item), item.z)
	parent.add_child(root)
	var sized := sized_definition(item, definition)
	match definition.kind:
		"tree":
			_build_tree(root as StaticBody3D, sized)
		"house", "cellar", "outbuilding":
			_build_house(root, map, item, gameplay, building_parent)
		"fence":
			_build_fence(root as StaticBody3D, sized)
		"gate":
			_build_gate(root, sized, item, gameplay, building_parent)
		"wire":
			_build_wire(root as StaticBody3D, sized, gameplay)
		"hedgehog":
			_build_hedgehog(root as StaticBody3D, sized)
		"minefield":
			_build_minefield(root, sized, map, item, gameplay)
		"trench":
			_build_trench(root, map, item, gameplay)
		"shelter":
			if not gameplay:
				_build_shelter_marker(root, sized)
		"position":
			# Solo existe como plantilla de piezas (MapObjectCatalog.PRESETS); un objeto suelto así no dibuja nada.
			pass
		_:
			if PropStructures.has_model(definition.definition_id):
				_build_model(root as StaticBody3D, sized, item, gameplay)
			else:
				_build_box(root as StaticBody3D, sized, gameplay)
	return root


## JUG-108: HouseBuilder de una casa construida por `add` en la partida (null si no lo es).
static func builder_of(node: Node) -> HouseBuilder:
	return node.get_meta(BUILDER_META) as HouseBuilder if node != null and node.has_meta(BUILDER_META) else null


## Building de una casa construida por `add` (null si no es una casa).
static func building_of(node: Node) -> Building:
	return node.get_meta(BUILDING_META) as Building if node != null and node.has_meta(BUILDING_META) else null


static func _build_house(root: Node3D, map: MapData, item: MapData.MapObject, gameplay: bool, building_parent: Node) -> void:
	var builder := HouseBuilder.new()
	builder.layout = layout_of(item)
	builder.region = root
	builder.prefix = item.object_id + "_"
	builder.gameplay = gameplay
	builder.wall_texture = str(item.params.get("wall_texture", ""))
	var overrides: Variant = item.params.get("wall_textures", {})
	builder.wall_textures = overrides if overrides is Dictionary else {}
	builder.floor_texture = str(item.params.get("floor_texture", ""))
	builder.map = map
	var ground := ground_range(map, item)
	var base := base_height(map, item)
	builder.foundation_depth = maxf(base - ground.x, 0.0) + FOUNDATION_EXTRA
	# Escalones hasta el terreno de delante de cada puerta (marco de la casa → altura sobre el suelo).
	var yaw := Basis(Vector3.UP, deg_to_rad(item.yaw_degrees))
	builder.ground_below = func(local: Vector3) -> float:
		var world := Vector3(item.x, 0, item.z) + yaw * Vector3(local.x, 0, local.z)
		return map.height_at(world) - base
	var world := building_parent if building_parent != null else root
	var transform := root.global_transform if building_parent != null else Transform3D.IDENTITY
	if building_parent is Node3D:
		transform = (building_parent as Node3D).global_transform.affine_inverse() * root.global_transform
	var building := builder.build(world, item.object_id, transform)
	root.set_meta(BUILDING_META, building)
	if gameplay:
		root.set_meta(BUILDER_META, builder)


## JUG-171 (D368): modelo con variantes (PropStructures): la misma caja de colisión de siempre (con su
## cobertura y su salto en la partida) y el dibujo por piezas. En la partida, los de grafo guardan sus
## piezas (PROP_META) para que StructureService los haga destructibles como las casas.
static func _build_model(body: StaticBody3D, definition: MapObjectCatalog.Definition, item: MapData.MapObject, gameplay: bool) -> void:
	_build_box(body, definition, gameplay, false)
	var model := PropStructures.parts(definition.definition_id, definition.size, PropStructures.variant_of(item))
	for part in model:
		var box: AABB = part["box"]
		var mesh := MeshInstance3D.new()
		mesh.name = str(part["name"])
		mesh.mesh = SharedMeshes.box(box.size)
		var basis := Basis(Vector3.UP, deg_to_rad(float(part.get("yaw", 0.0)))) * Basis(Vector3.RIGHT, deg_to_rad(float(part.get("tilt", 0.0))))
		mesh.transform = Transform3D(basis, box.get_center())
		mesh.material_override = SurfacePatterns.material(part["color"], str(part.get("pattern", "")))
		body.add_child(mesh)
	if gameplay and PropStructures.is_structural(definition.definition_id):
		body.set_meta(PROP_META, model)
	if gameplay and LOW_PARAPETS.has(definition.definition_id):
		_add_step_block(body, definition.size)


## Caja de la capa de obstáculos sobre el parapeto bajo, con enlaces para pasar por encima despacio. Va dentro
## del cuerpo del parapeto: si una explosión lo rompe, se va con él.
static func _add_step_block(body: StaticBody3D, size: Vector3) -> void:
	var block := StaticBody3D.new()
	block.name = "StepBlock"
	block.collision_layer = OBSTACLE_LAYER
	block.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, STEP_BLOCK_HEIGHT, size.z)
	shape.shape = box
	shape.position.y = STEP_BLOCK_HEIGHT * 0.5
	block.add_child(shape)
	var crossing := VaultVolume.new()
	crossing.name = "StepOver"
	crossing.crossing_seconds = STEP_SECONDS
	crossing.cost = STEP_COST
	crossing.spacing = 1.0
	block.add_child(crossing)
	body.add_child(block)


static func _shared_material(color: Color) -> StandardMaterial3D:
	return _material(color)


## JUG-171: piezas del modelo con grafo de un objeto construido por `add` en la partida (vacío si no tiene).
static func prop_model_of(node: Node) -> Array:
	return node.get_meta(PROP_META) as Array if node != null and node.has_meta(PROP_META) else []


static func _build_box(body: StaticBody3D, definition: MapObjectCatalog.Definition, gameplay: bool, draw: bool = true) -> void:
	var size := definition.size
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	if draw:
		var mesh := MeshInstance3D.new()
		mesh.name = "Mesh"
		mesh.mesh = SharedMeshes.box(size)
		mesh.position.y = size.y * 0.5
		mesh.material_override = _material(definition.color)
		body.add_child(mesh)
	if gameplay and definition.cover:
		var volume := CoverVolume.new()
		volume.name = "CoverVolume"
		body.add_child(volume)
		if VaultVolume.is_vaultable(size):
			var vault := VaultVolume.new()
			vault.name = "VaultVolume"
			body.add_child(vault)


## Valla: una caja fina de colisión (pasos, balas y vista) y su dibujo: postes cada FENCE_POST_STEP y
## tablas verticales con hueco, o una chapa ondulada (pliegues). La atraviesan las balas.
static func _build_fence(body: StaticBody3D, definition: MapObjectCatalog.Definition) -> void:
	var size := definition.size
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	if definition.penetrable:
		body.set_meta(LineOfFire.PENETRABLE_META, true)
	var post_material := _material(definition.color.darkened(0.3))
	var posts := maxi(1, roundi(size.x / FENCE_POST_STEP))
	for i in posts + 1:
		_fence_piece(body, Vector3(-size.x * 0.5 + size.x * i / posts, size.y * 0.5 + 0.05, 0), Vector3(0.1, size.y + 0.1, 0.1), post_material)
	var material := _material(definition.color)
	if definition.fence_style == "sheet":
		var folds := roundi(size.x / 0.25)
		for i in folds:
			var lit := material if i % 2 == 0 else _material(definition.color.darkened(0.12))
			_fence_piece(body, Vector3(-size.x * 0.5 + (i + 0.5) * size.x / folds, size.y * 0.5, size.z * (0.25 if i % 2 == 0 else -0.25)),
				Vector3(size.x / folds, size.y, size.z * 0.5), lit)
		return
	for rail_y in [0.35, size.y - 0.3]:
		_fence_piece(body, Vector3(0, rail_y, -0.04), Vector3(size.x, 0.08, 0.04), post_material)
	var boards := floori(size.x / FENCE_BOARD_STEP)
	for i in boards:
		_fence_piece(body, Vector3(-size.x * 0.5 + (i + 0.5) * size.x / boards, size.y * 0.5 - 0.02, 0.02),
			Vector3(FENCE_BOARD_STEP * 0.7, size.y - 0.1, 0.025), material)


## JUG-165 (D362): hoja de portón: una GateLeaf en la bisagra (el origen del objeto). En la partida, con
## `building_parent`, cuelga de él (fuera de la región de navegación: la hoja no se hornea y el camino
## pasa por el hueco); cerrada, se abre al llegar alguien.
static func _build_gate(root: Node3D, definition: MapObjectCatalog.Definition, item: MapData.MapObject, gameplay: bool,
		building_parent: Node) -> void:
	var leaf := GateLeaf.new()
	leaf.name = "Gate"
	var holder: Node3D = root
	if gameplay and building_parent is Node3D:
		holder = building_parent as Node3D
		leaf.name = item.object_id + "_Gate"
	holder.add_child(leaf)
	if holder != root:
		leaf.global_transform = root.global_transform
	leaf.setup(definition, float(item.params.get("open", 0.0)), gameplay)
	root.set_meta(GATE_META, leaf)


## JUG-165: la GateLeaf de un portón construido por `add` (null si no lo es).
static func gate_of(node: Node) -> GateLeaf:
	return node.get_meta(GATE_META) as GateLeaf if node != null and node.has_meta(GATE_META) else null


static func _fence_piece(body: StaticBody3D, center: Vector3, size: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = SharedMeshes.box(size)
	mesh.position = center
	mesh.material_override = material
	body.add_child(mesh)


static func _build_tree(body: StaticBody3D, definition: MapObjectCatalog.Definition) -> void:
	var trunk_height := definition.size.y * TRUNK_HEIGHT_FACTOR
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(definition.size.x, trunk_height, definition.size.z)
	shape.shape = box
	shape.position.y = trunk_height * 0.5
	body.add_child(shape)
	# JUG-275: el modelo (tronco y copa en una malla, con niveles de detalle), escalado al alto de la definición.
	body.add_child(TreeModels.instance(definition.definition_id, definition.size.y, body.name))
	body.set_meta(StructureService.STANDING_TREE, true)


## JUG-189: material compartido (SharedMeshes): los objetos del mismo color se dibujan juntos. No se modifica.
static func _material(color: Color) -> StandardMaterial3D:
	return SharedMeshes.color_material(color, 0.95)


# --- JUG-174 (C-11): obstáculos ---------------------------------------------------------------------

## Alambrada: caja de colisión solo en la capa de obstáculos (la chocan los soldados y la horneada de la
## navegación; balas, vista y coberturas no la ven) y su dibujo (una malla de alambres y piquetes). En la
## partida, enlaces para cruzarla despacio (VaultVolume con `crossing_seconds`).
static func _build_wire(body: StaticBody3D, definition: MapObjectCatalog.Definition, gameplay: bool) -> void:
	var size := definition.size
	body.collision_layer = OBSTACLE_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.name = "Wire"
	mesh.mesh = _wire_mesh(definition.definition_id, size)
	mesh.material_override = _shared_material(definition.color)
	body.add_child(mesh)
	if gameplay:
		var crossing := VaultVolume.new()
		crossing.name = "WireCrossing"
		var concertina := definition.definition_id == "wire_concertina"
		crossing.crossing_seconds = WIRE_CONCERTINA_SECONDS if concertina else WIRE_FENCE_SECONDS
		crossing.cost = WIRE_CONCERTINA_COST if concertina else WIRE_FENCE_COST
		crossing.spacing = 1.5
		body.add_child(crossing)


static var _wire_meshes: Dictionary = {}


## Malla de la alambrada (compartida por definición y tamaño): concertina (espirales y piquetes) o de
## postes (postes, hilos y aspas).
static func _wire_mesh(definition_id: String, size: Vector3) -> ArrayMesh:
	var key := "%s|%s" % [definition_id, size]
	if _wire_meshes.has(key):
		return _wire_meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size.x * 0.5
	if definition_id == "wire_concertina":
		var radius := minf(size.y, size.z) * 0.5
		var loops := roundi(size.x / 0.22)
		var steps := loops * 14
		var previous := Vector3.ZERO
		for i in steps + 1:
			var t := float(i) / steps
			var angle := t * loops * TAU
			var point := Vector3(-half + size.x * t + cos(angle) * 0.06, radius + sin(angle) * radius * 0.95, cos(angle) * radius * 0.95)
			if i > 0:
				_tube(st, previous, point, 0.012)
			previous = point
		var pickets := maxi(2, roundi(size.x / 3.0) + 1)
		for k in pickets:
			var x := -half + size.x * k / (pickets - 1)
			_tube(st, Vector3(x, 0, -radius * 0.7), Vector3(x, size.y * 0.95, -radius * 0.7), 0.025)
	else:
		var posts := maxi(2, roundi(size.x / 2.0) + 1)
		for k in posts:
			var x := -half + size.x * k / (posts - 1)
			_tube(st, Vector3(x, 0, 0), Vector3(x, size.y, 0), 0.04)
		for strand in 5:
			var y := 0.2 + (size.y - 0.3) * strand / 4.0
			_tube(st, Vector3(-half, y, 0), Vector3(half, y, 0), 0.01)
		for k in posts - 1:
			var x0 := -half + size.x * k / (posts - 1)
			var x1 := -half + size.x * (k + 1) / (posts - 1)
			_tube(st, Vector3(x0, 0.2, 0.02), Vector3(x1, size.y - 0.1, 0.02), 0.01)
			_tube(st, Vector3(x0, size.y - 0.1, -0.02), Vector3(x1, 0.2, -0.02), 0.01)
	st.generate_normals()
	var mesh := st.commit()
	_wire_meshes[key] = mesh
	return mesh


## Un tramo de alambre (prisma de cuatro caras) de `a` a `b` con medio grosor `r`.
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized() * r
	var up := side.cross(axis).normalized() * r
	var corners: Array[Vector3] = [side + up, -side + up, -side - up, side - up]
	for k in 4:
		var c0 := corners[k]
		var c1 := corners[(k + 1) % 4]
		st.add_vertex(a + c0)
		st.add_vertex(b + c0)
		st.add_vertex(b + c1)
		st.add_vertex(a + c0)
		st.add_vertex(b + c1)
		st.add_vertex(a + c1)


## Erizo checo: tres vigas de acero cruzadas; la colisión (capa de obstáculos) es una caja en su pie.
static func _build_hedgehog(body: StaticBody3D, definition: MapObjectCatalog.Definition) -> void:
	var size := definition.size
	body.collision_layer = OBSTACLE_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(size.x * 0.7, size.y, size.z * 0.7)
	shape.shape = box
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	var material := _shared_material(definition.color)
	var length := size.y * 1.45
	for k in 3:
		var beam := MeshInstance3D.new()
		beam.name = "Beam%d" % k
		beam.mesh = SharedMeshes.box(Vector3(0.12, 0.12, length))
		beam.material_override = material
		var basis := Basis(Vector3.UP, deg_to_rad(120.0 * k)) * Basis(Vector3.RIGHT, deg_to_rad(52.0))
		beam.transform = Transform3D(basis, Vector3(0, size.y * 0.5, 0))
		body.add_child(beam)


## Campo minado marcado: estacas cada MINE_STAKE_STEP m del borde, cinta entre ellas y un cartel rojo «МІНИ»
## cada dos estacas, hacia fuera. En el creador, además, el rectángulo en rojo claro. En la partida lo arma
## MinefieldService (metadato MINEFIELD_META).
static func _build_minefield(root: Node3D, definition: MapObjectCatalog.Definition, map: MapData, item: MapData.MapObject,
		gameplay: bool) -> void:
	var half := Vector2(definition.size.x, definition.size.z) * 0.5
	var base := root.position.y
	var yaw := Basis(Vector3.UP, deg_to_rad(item.yaw_degrees))
	var ground := func(local: Vector3) -> float:
		return map.height_at(Vector3(item.x, 0, item.z) + yaw * Vector3(local.x, 0, local.z)) - base
	var stake_material := _shared_material(Color(0.42, 0.33, 0.22))
	var tape_material := _shared_material(Color(0.85, 0.82, 0.2))
	var sign_material := _shared_material(definition.color)
	var corners: Array[Vector3] = [Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(half.x, 0, half.y),
		Vector3(-half.x, 0, half.y)]
	var serial := 0
	for side in 4:
		var a := corners[side]
		var b := corners[(side + 1) % 4]
		var count := maxi(1, roundi(a.distance_to(b) / MINE_STAKE_STEP))
		var outward: Vector3 = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)][side]
		for k in count:
			var p0 := a.lerp(b, float(k) / count)
			var p1 := a.lerp(b, float(k + 1) / count)
			p0.y = float(ground.call(p0))
			p1.y = float(ground.call(p1))
			_fence_piece_node(root, p0 + Vector3.UP * 0.5, Vector3(0.05, 1.0, 0.05), stake_material, Basis.IDENTITY)
			var tape_from := p0 + Vector3.UP * 0.85
			var tape_to := p1 + Vector3.UP * 0.85
			var tape_basis := Basis.looking_at(tape_to - tape_from, Vector3.UP)
			_fence_piece_node(root, (tape_from + tape_to) * 0.5, Vector3(0.015, 0.05, tape_from.distance_to(tape_to)), tape_material,
				tape_basis)
			if (k + serial) % 2 == 0:
				var sign := MeshInstance3D.new()
				sign.name = "Sign%d_%d" % [side, k]
				var prism := PrismMesh.new()
				prism.size = Vector3(0.42, 0.36, 0.02)
				sign.mesh = prism
				sign.material_override = sign_material
				var facing := Basis.looking_at(-outward, Vector3.UP)
				sign.transform = Transform3D(facing, p0 + Vector3.UP * 0.62 + outward * 0.04)
				root.add_child(sign)
				var text := Label3D.new()
				text.name = "SignText%d_%d" % [side, k]
				text.text = "МІНИ"
				text.font_size = 32
				text.pixel_size = 0.0035
				text.outline_size = 0
				text.modulate = Color.WHITE
				text.transform = Transform3D(facing, p0 + Vector3.UP * 0.57 + outward * 0.06)
				root.add_child(text)
		serial += count
	if not gameplay:
		var area := MeshInstance3D.new()
		area.name = "Area"
		var plane := PlaneMesh.new()
		plane.size = half * 2.0
		area.mesh = plane
		area.position.y = 0.06
		var tint := StandardMaterial3D.new()
		tint.albedo_color = Color(definition.color, 0.25)
		tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tint.cull_mode = BaseMaterial3D.CULL_DISABLED
		area.material_override = tint
		root.add_child(area)
	else:
		root.set_meta(MINEFIELD_META, definition.size)


static func _fence_piece_node(root: Node3D, center: Vector3, size: Vector3, material: Material, basis: Basis) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = SharedMeshes.box(size)
	mesh.transform = Transform3D(basis, center)
	mesh.material_override = material
	root.add_child(mesh)


## JUG-175: largo de la trinchera o del pozo `item` (m).
static func trench_length(item: MapData.MapObject) -> float:
	var shape: Array = TRENCH_SHAPES.get(item.definition_id, [])
	if not shape.is_empty():
		return float(shape[0])
	return clampf(float(item.params.get("length", TRENCH_DEFAULT_LENGTH)), TRENCH_MIN_LENGTH, TRENCH_MAX_LENGTH)


## Rampas (principio, final) de la trinchera o del pozo `item` (m; 0: punta recta).
static func trench_ramps(item: MapData.MapObject) -> Vector2:
	var shape: Array = TRENCH_SHAPES.get(item.definition_id, [])
	if not shape.is_empty():
		return Vector2(float(shape[1]), float(shape[2]))
	return Vector2(Trench.RAMP, Trench.RAMP)


## Puntas de la trinchera o del pozo `item` en el mapa (en el plano): de -x a +x de su marco.
static func trench_ends(item: MapData.MapObject) -> PackedVector3Array:
	var half := trench_length(item) * 0.5
	var basis := Basis(Vector3.UP, deg_to_rad(item.yaw_degrees))
	var center := Vector3(item.x, 0.0, item.z)
	return PackedVector3Array([center + basis * Vector3(-half, 0, 0), center + basis * Vector3(half, 0, 0)])


## Pozo de tirador. En la partida, solo los datos para TrenchService (TRENCH_META); en el creador, su banda de
## tierra (TrenchBand).
static func _build_trench(root: Node3D, map: MapData, item: MapData.MapObject, gameplay: bool) -> void:
	var ramps := trench_ramps(item)
	var ends := trench_ends(item)
	if gameplay:
		root.set_meta(TRENCH_META, {"line": ends, "ramp_start": ramps.x, "ramp_end": ramps.y, "join": false,
			"object_id": item.object_id})
		return
	# JUG-176 (D390): el hueco lo dibuja RoadNetwork (como en la partida); aquí, el contorno del borde (se ve
	# también al ponerlo, en el fantasma).
	var band := TrenchBand.outline(map, PackedVector2Array([Vector2(ends[0].x, ends[0].z), Vector2(ends[1].x, ends[1].z)]),
		Trench.top_half(), root.position)
	band.name = "TrenchPreview"
	# La banda está en coordenadas del mundo menos la posición: deshacer el giro del nodo.
	band.rotation_degrees.y = -item.yaw_degrees
	root.add_child(band)


## JUG-320: el refugio en el creador: la loma y, del lado de la trinchera (−z), la puerta.
static func _build_shelter_marker(root: Node3D, definition: MapObjectCatalog.Definition) -> void:
	var size := definition.size
	for part: Array in [[Vector3(0, size.y * 0.5, 0), size, definition.color],
			[Vector3(0, size.y + 0.12, 0.15), Vector3(size.x * 0.7, 0.24, size.z * 0.7), definition.color.darkened(0.12)],
			[Vector3(0, size.y * 0.45, -size.z * 0.5 - 0.02), Vector3(TrenchShelter.DOOR, size.y * 0.9, 0.06), ShelterCurtain.CLOTHS[0]]]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = SharedMeshes.box(part[1])
		mesh.position = part[0]
		mesh.material_override = SharedMeshes.color_material(part[2])
		root.add_child(mesh)


## JUG-175: datos de la trinchera o del pozo construido por `add` en la partida ({} si no lo es).
static func trench_piece_of(node: Node) -> Dictionary:
	return node.get_meta(TRENCH_META) as Dictionary if node != null and node.has_meta(TRENCH_META) else {}


## JUG-174: tamaño del campo minado construido por `add` en la partida (Vector3.ZERO si no lo es).
static func minefield_size_of(node: Node) -> Vector3:
	return node.get_meta(MINEFIELD_META) as Vector3 if node != null and node.has_meta(MINEFIELD_META) else Vector3.ZERO
