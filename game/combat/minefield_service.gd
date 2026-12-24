class_name MinefieldService
extends Node

## JUG-174 (D381): campos minados marcados del mapa (MapObjectBuilder, definición de tipo "minefield"). Cada
## campo es un rectángulo con estacas, cinta y carteles; sus minas no se ven. En la partida:
## - las minas salen de la semilla del objeto (`params.seed`, o del id): una cada tanto, repartidas en una
##   rejilla con desvío, a MINE_MARGIN del borde; `params.density` minas cada 100 m² (DEFAULT_DENSITY);
## - un NavigationObstacle3D recorta el campo del navmesh principal y una región propia (rejilla de
##   GRID m sobre el terreno) lo cubre con la capa NAV_LAYER y un coste alto (TRAVEL_COST). La región se
##   une al navmesh con NavigationLink3D cada LINK_SPACING m del borde (las uniones de bordes de Godot no
##   unían un campo girado). Locomotion solo pide la capa si la orden del jugador lleva dentro del campo:
##   la IA lo rodea por su cuenta; y aun con la capa, el coste hace que se rodee si se puede;
## - quien pisa una mina (a TRIGGER_RADIUS de ella, en el suelo y vivo) la hace estallar
##   (ExplosionService.detonate con `mine_definition`);
## - una explosión cercana (distancia escalada menor que CLEAR_Z) destruye las minas sin hacerlas estallar.
## Escribe el estado de las minas y llama a la explosión; nada más. Hilo principal.

signal mine_exploded(field_id: String, index: int, position: Vector3)

## Capa de navegación de las regiones de los campos minados (bit 3).
const NAV_LAYER: int = 4
const GRID: float = 2.0
const LINK_SPACING: float = 2.0
## Cada punta de un enlace del borde, a esto del borde dentro de la región y a esto más allá del recorte fuera.
const LINK_REACH: float = 0.7
## El recorte del navmesh es el campo agrandado esto (m): quien lo rodea no roza la cinta.
const CUT_MARGIN: float = 0.6
const TRAVEL_COST: float = 6.0
const TRIGGER_RADIUS: float = 0.35
const MINE_MARGIN: float = 0.5
const DEFAULT_DENSITY: float = 6.0
const CLEAR_Z: float = 2.5
## Alto (m) de la columna que recorta el obstáculo, centrada en la base del campo (cubre el desnivel).
const OBSTACLE_HEIGHT: float = 40.0
## Un punto está en un campo si su punto más cercano del navmesh es de una región del campo y está a menos de esto.
const POINT_TOLERANCE: float = 1.0

var explosions: ExplosionService
var mine_definition: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mine_pmn2.tres")
## Cada campo: {node, item_id, half (Vector2), mines (PackedVector3Array, en el marco del campo), alive
## (PackedByteArray), region (NavigationRegion3D)}.
var fields: Array[Dictionary] = []
var exploded_count: int = 0
var cleared_count: int = 0


func setup(explosion_service: ExplosionService) -> void:
	explosions = explosion_service
	if explosions != null:
		explosions.exploded.connect(_on_exploded)


## Minas del campo de medio tamaño `half` (x, z) con semilla `seed_value` y `density` minas cada 100 m², en
## el plano del campo (y = 0). La misma semilla da siempre las mismas.
static func mine_layout(half: Vector2, seed_value: int, density: float) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var usable := Vector2(maxf(half.x - MINE_MARGIN, 0.1), maxf(half.y - MINE_MARGIN, 0.1))
	var count := maxi(1, roundi(4.0 * usable.x * usable.y * density / 100.0))
	# Rejilla de casillas tan cuadradas como se pueda, una mina en un punto al azar de cada una (sin repetir).
	var columns := maxi(1, roundi(sqrt(count * usable.x / usable.y)))
	var rows := maxi(1, ceili(float(count) / columns))
	var cells: Array[int] = []
	for c in columns * rows:
		cells.append(c)
	var result := PackedVector2Array()
	for k in count:
		var pick := rng.randi_range(k, cells.size() - 1)
		var cell := cells[pick]
		cells[pick] = cells[k]
		cells[k] = cell
		var cx := cell % columns
		var cz := cell / columns
		var x := -usable.x + (cx + rng.randf()) * 2.0 * usable.x / columns
		var z := -usable.y + (cz + rng.randf()) * 2.0 * usable.y / rows
		result.append(Vector2(x, z))
	return result


## Semilla de las minas del objeto `item`: `params.seed` o la del id.
static func seed_of(item: MapData.MapObject) -> int:
	return int(item.params["seed"]) if item.params.has("seed") else absi(hash(item.object_id)) % 1000000


## Registra el campo construido en `node` (su origen en el centro, en la base). `height_at`: altura del
## terreno en un punto del mundo. Crea el recorte, la región y los enlaces.
func add(node: Node3D, item: MapData.MapObject, size: Vector3, height_at: Callable) -> void:
	var half := Vector2(size.x, size.z) * 0.5
	var density := float(item.params.get("density", DEFAULT_DENSITY))
	var mines := PackedVector3Array()
	var alive := PackedByteArray()
	for point in mine_layout(half, seed_of(item), density):
		var world := node.global_transform * Vector3(point.x, 0, point.y)
		mines.append(Vector3(point.x, float(height_at.call(world)) - node.global_position.y, point.y))
		alive.append(1)
	var obstacle := NavigationObstacle3D.new()
	obstacle.name = "MineCut"
	obstacle.avoidance_enabled = false
	obstacle.affect_navigation_mesh = true
	obstacle.carve_navigation_mesh = true
	obstacle.height = OBSTACLE_HEIGHT
	obstacle.position.y = -OBSTACLE_HEIGHT * 0.5
	var cut := half + Vector2(CUT_MARGIN, CUT_MARGIN)
	obstacle.vertices = PackedVector3Array([Vector3(-cut.x, 0, -cut.y), Vector3(cut.x, 0, -cut.y), Vector3(cut.x, 0, cut.y),
		Vector3(-cut.x, 0, cut.y)])
	node.add_child(obstacle)
	var region := NavigationRegion3D.new()
	region.name = "MineRegion"
	region.navigation_layers = NAV_LAYER
	region.travel_cost = TRAVEL_COST
	region.use_edge_connections = false
	region.navigation_mesh = _region_mesh(node, half, height_at)
	node.add_child(region)
	_add_links(node, half, height_at)
	fields.append({"node": node, "item_id": item.object_id, "half": half, "mines": mines, "alive": alive, "region": region})


## Rejilla de GRID m sobre el terreno (en el marco del campo).
func _region_mesh(node: Node3D, half: Vector2, height_at: Callable) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	var nx := maxi(1, ceili(2.0 * half.x / GRID))
	var nz := maxi(1, ceili(2.0 * half.y / GRID))
	var vertices := PackedVector3Array()
	for iz in nz + 1:
		for ix in nx + 1:
			var local := Vector3(-half.x + 2.0 * half.x * ix / nx, 0, -half.y + 2.0 * half.y * iz / nz)
			local.y = _ground(node, local, height_at)
			vertices.append(local)
	mesh.vertices = vertices
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			mesh.add_polygon(PackedInt32Array([a, a + nx + 1, a + nx + 2, a + 1]))
	return mesh


func _add_links(node: Node3D, half: Vector2, height_at: Callable) -> void:
	var serial := 0
	for side in 4:
		var normal: Vector3 = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)][side]
		var along := Vector3(-normal.z, 0, normal.x)
		var reach := half.y if side % 2 == 0 else half.x
		var length := half.x if side % 2 == 0 else half.y
		var count := maxi(1, floori(2.0 * length / LINK_SPACING))
		for k in count:
			var t := -length + (k + 0.5) * 2.0 * length / count
			var edge := normal * reach + along * t
			var outside := edge + normal * (CUT_MARGIN + LINK_REACH)
			var inside := edge - normal * LINK_REACH
			outside.y = _ground(node, outside, height_at)
			inside.y = _ground(node, inside, height_at)
			var link := NavigationLink3D.new()
			link.name = "MineLink%d" % serial
			link.bidirectional = true
			link.navigation_layers = NAV_LAYER
			link.start_position = outside
			link.end_position = inside
			node.add_child(link)
			serial += 1


static func _ground(node: Node3D, local: Vector3, height_at: Callable) -> float:
	return float(height_at.call(node.global_transform * Vector3(local.x, 0, local.z))) - node.global_position.y


## JUG-174: ¿`point` está dentro de un campo minado (su punto más cercano del navmesh es de un campo)?
static func is_minefield_point(map: RID, point: Vector3) -> bool:
	if not map.is_valid():
		return false
	var closest := NavigationServer3D.map_get_closest_point(map, point)
	if GroundMath.flat_distance(closest, point) > POINT_TOLERANCE:
		return false
	var owner := NavigationServer3D.map_get_closest_point_owner(map, point)
	return owner.is_valid() and NavigationServer3D.region_get_navigation_layers(owner) & NAV_LAYER != 0


## Mira si algún soldado pisa una mina (cada paso de física, desde la escena).
func check(soldiers: Array) -> void:
	for field in fields:
		var node: Node3D = field["node"]
		if node == null or not is_instance_valid(node):
			continue
		var half: Vector2 = field["half"]
		var inverse := node.global_transform.affine_inverse()
		for item in soldiers:
			var soldier := item as Soldier
			if soldier == null or not is_instance_valid(soldier) or soldier.is_dead() or soldier.locomotion.is_traversing():
				continue
			var local := inverse * soldier.global_position
			if absf(local.x) > half.x + TRIGGER_RADIUS or absf(local.z) > half.y + TRIGGER_RADIUS:
				continue
			var index := _mine_under(field, Vector2(local.x, local.z))
			if index >= 0:
				_explode(field, index, soldier.entity_id)


func _mine_under(field: Dictionary, local: Vector2) -> int:
	var mines: PackedVector3Array = field["mines"]
	var alive: PackedByteArray = field["alive"]
	for i in mines.size():
		if alive[i] == 1 and Vector2(mines[i].x, mines[i].z).distance_to(local) <= TRIGGER_RADIUS:
			return i
	return -1


func _explode(field: Dictionary, index: int, source_id: String) -> void:
	var alive: PackedByteArray = field["alive"]
	alive[index] = 0
	field["alive"] = alive
	exploded_count += 1
	var node: Node3D = field["node"]
	var point := node.global_transform * (field["mines"] as PackedVector3Array)[index]
	mine_exploded.emit(str(field["item_id"]), index, point)
	if explosions != null:
		explosions.detonate(mine_definition, point, source_id)


func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	if report.definition == null or report.definition.charge_kg <= 0.0:
		return
	clear_near(report.origin, report.definition.charge_kg)


## Una explosión de `charge_kg` en `point` destruye (sin estallar) las minas a menos de CLEAR_Z de
## distancia escalada. Devuelve cuántas.
func clear_near(point: Vector3, charge_kg: float) -> int:
	var reach := CLEAR_Z * pow(maxf(charge_kg, 0.001), 1.0 / 3.0)
	var cleared := 0
	for field in fields:
		var node: Node3D = field["node"]
		if node == null or not is_instance_valid(node):
			continue
		var half: Vector2 = field["half"]
		var local := node.global_transform.affine_inverse() * point
		if absf(local.x) > half.x + reach or absf(local.z) > half.y + reach:
			continue
		var mines: PackedVector3Array = field["mines"]
		var alive: PackedByteArray = field["alive"]
		for i in mines.size():
			if alive[i] == 1 and mines[i].distance_to(local) <= reach:
				alive[i] = 0
				cleared += 1
		field["alive"] = alive
	cleared_count += cleared
	return cleared


## Minas que quedan.
func mines_left() -> int:
	var count := 0
	for field in fields:
		count += (field["alive"] as PackedByteArray).count(1)
	return count


## Para «Guardar el campo»: {id del campo: [índices de las minas que ya no están]}.
func capture_state() -> Dictionary:
	var result := {}
	for field in fields:
		var gone: Array = []
		var alive: PackedByteArray = field["alive"]
		for i in alive.size():
			if alive[i] == 0:
				gone.append(i)
		if not gone.is_empty():
			result[str(field["item_id"])] = gone
	return result


## Quita sin efectos las minas de un campo guardado (capture_state). Devuelve cuántas quitó.
func restore_state(state: Dictionary) -> int:
	var removed := 0
	for field in fields:
		var gone: Variant = state.get(str(field["item_id"]), [])
		if not gone is Array:
			continue
		var alive: PackedByteArray = field["alive"]
		for index: Variant in gone:
			var i := int(index)
			if i >= 0 and i < alive.size() and alive[i] == 1:
				alive[i] = 0
				removed += 1
		field["alive"] = alive
	return removed
