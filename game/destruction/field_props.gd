class_name FieldProps
extends Node

## JUG-167 (D364): objetos sueltos del mapa ante las explosiones: vallas, hojas de portón, anexos de las
## parcelas (cocina de verano, cobertizo), pozos, cajas, sacos, muros y árboles. No son piezas de un
## grafo estructural: cada uno reacciona solo, como los muebles de las casas (HouseProps), con la
## distancia escalada desde la explosión hasta su caja (Z = R / W^(1/3), m/kg^(1/3)):
## - más cerca que `break_z`: se rompe en trozos y astillas con física (StructureService.shatter, como
##   mucho `pieces` trozos);
## - más cerca que `push_z`: sale despedido entero con física (StructureService.launch_static: sus mismas
##   formas y mallas; una valla vuela como panel, un árbol se tumba);
## Las reglas van por material: las vallas de tablas y las hojas de portón ceden con poco; los muros de
## hormigón casi nada. A diferencia de los edificios, también las granadas los alcanzan (una granada
## rompe una valla de tablas a su lado). Los trozos que se quedan quietos pasan a escombro estático y la
## navegación se vuelve a hornear (StructureService.navigation_dirty). Las casas y bodegas no van aquí
## (son DestructibleStructure). Hilo principal.

## Algo cambió en `box` (mundo): quien guarde geometría sólida en caché la invalida.
signal changed(box: AABB)

## break_z, push_z: distancias escaladas; density: kg/m³ del volumen de la caja (las vallas son casi
## aire); pieces: tope de trozos al romperse.
const RULES: Dictionary = {
	"wood_fence": {"break_z": 3.2, "push_z": 0.0, "density": 120.0, "pieces": 90, "splinter": true},
	"sheet_fence": {"break_z": 3.4, "push_z": 0.0, "density": 140.0, "pieces": 60, "splinter": true},
	"brick_fence": {"break_z": 1.3, "push_z": 0.0, "density": 1700.0, "pieces": 70, "splinter": true},
	"crate": {"break_z": 1.6, "push_z": 3.0, "density": 250.0, "pieces": 60, "splinter": true},
	"annex": {"break_z": 1.0, "push_z": 0.0, "density": 160.0, "pieces": 28},
	"well": {"break_z": 0.9, "push_z": 0.0, "density": 1800.0, "pieces": 70, "splinter": true},
	"sandbags": {"break_z": 0.5, "push_z": 0.0, "density": 1500.0, "pieces": 10},
	"brick_wall": {"break_z": 0.7, "push_z": 0.0, "density": 1800.0, "pieces": 20},
	"concrete_wall": {"break_z": 0.45, "push_z": 0.0, "density": 2300.0, "pieces": 24},
	"tree": {"break_z": 0.0, "push_z": 1.6, "density": 500.0, "pieces": 0},
	# JUG-174 (D380): la alambrada se corta (desaparece con sus enlaces de cruce); el erizo se tumba.
	"wire": {"break_z": 2.2, "push_z": 0.0, "density": 30.0, "pieces": 0, "cut": true},
	"steel_hedgehog": {"break_z": 0.0, "push_z": 1.1, "density": 150.0, "pieces": 0},
}
## JUG-168 (D365): las vallas y hojas de portón (`splinter`) nunca salen enteras: se rompen en muchos
## pedazos que vuelan, quedan unos segundos en el suelo y se hunden (SplinterField, como los terrones).
## Velocidad de los pedazos (m/s): SPLINTER_SPEED_MIN lejos (en break_z), hasta SPLINTER_SPEED_MAX pegado.
const SPLINTER_SPEED_MIN: float = 3.0
const SPLINTER_SPEED_MAX: float = 18.0
## Velocidad (m/s) de lo que sale despedido justo en `break_z`; baja hasta 0 en `push_z`.
const PUSH_SPEED: float = 9.0
## Un árbol se tumba más despacio (gira desde el pie).
const TREE_PUSH_SPEED: float = 2.5
## Más lejos que esto (m) de la explosión no se mira nada, sea cual sea la carga.
const MAX_REACH: float = 30.0

var service: StructureService
## JUG-277: quiebra los árboles por sus ramas (null: se tumban enteros, como antes).
var breaker: TreeBreaker
## Pedazos de vallas (null: se rompen como los muebles, en trozos de escombro).
var splinters: SplinterField
## Cada cosa: {body, kind, size (local), item_id, color, gate (GateLeaf o null)}. `body` null: ya no está.
var props: Array[Dictionary] = []
## Contadores (pruebas y registro).
var broken_count: int = 0
var launched_count: int = 0
var splinter_count: int = 0


func setup(explosions: ExplosionService, structure_service: StructureService) -> void:
	service = structure_service
	if explosions != null:
		explosions.exploded.connect(_on_exploded)


## Clase de reglas para una definición del catálogo ("" si no reacciona).
static func kind_of(definition: MapObjectCatalog.Definition) -> String:
	if definition == null or MapObjectBuilder.is_building_kind(definition.kind):
		return ""
	# JUG-171: los de grafo los rompe StructureService (como las casas).
	if PropStructures.is_structural(definition.definition_id):
		return ""
	match definition.kind:
		"fence", "gate":
			return "sheet_fence" if definition.fence_style == "sheet" else "wood_fence"
		"tree":
			return "tree"
		"wire":
			return "wire"
		"hedgehog":
			return "steel_hedgehog"
		"minefield", "trench", "position", "shelter":
			return ""
	match definition.definition_id:
		"fence_brick":
			return "brick_fence"
		"crate":
			return "crate"
		"well":
			return "well"
		"shed", "summer_kitchen":
			return "annex"
		"sandbags":
			return "sandbags"
		"low_wall":
			return "brick_wall"
		"concrete_wall":
			return "concrete_wall"
	return "crate" if definition.size.x * definition.size.y * definition.size.z < 2.0 else "brick_wall"


## Registra el objeto `item` construido en `node` (MapObjectBuilder.add). false si no reacciona.
func add(node: Node3D, item: MapData.MapObject) -> bool:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	var kind := kind_of(definition)
	if kind.is_empty() or node == null:
		return false
	var sized := MapObjectBuilder.sized_definition(item, definition)
	var gate := MapObjectBuilder.gate_of(node)
	var body: StaticBody3D = gate.body if gate != null else node as StaticBody3D
	if body == null:
		return false
	props.append({"body": body, "kind": kind, "size": sized.size, "item_id": item.object_id, "color": definition.color, "gate": gate})
	return true


## JUG-279: `body` deja de estar (lo quitó otro: TreeBreaker al desarraigarlo). Queda como despedido en el campo guardado.
func forget(body: StaticBody3D, box: AABB) -> void:
	for prop in props:
		if prop["body"] == body:
			prop["body"] = null
			launched_count += 1
	changed.emit(box)


func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	if report.definition == null or report.definition.charge_kg <= 0.0:
		return
	blast(report.origin, report.definition.charge_kg, report.carry, true)


## Explosión de `charge_kg` kilos de TNT en `point`. Devuelve cuántos objetos rompió o despidió.
## `spread` (JUG-288): los árboles se quiebran en los pasos que siguen, del más cercano al más lejano (ver _tree_jobs).
func blast(point: Vector3, charge_kg: float, carry: Vector3 = Vector3.ZERO, spread: bool = false) -> int:
	if service == null:
		return 0
	var root := pow(maxf(charge_kg, 0.001), 1.0 / 3.0)
	var touched := 0
	var dirty := AABB()
	var trees: Array = []
	for prop in props:
		var body: StaticBody3D = prop["body"]
		if body == null or not is_instance_valid(body) or not body.is_inside_tree():
			prop["body"] = null
			continue
		if body.global_position.distance_to(point) > MAX_REACH + (prop["size"] as Vector3).length():
			continue
		if prop["kind"] == "tree" and breaker != null:
			trees.append([body.global_position.distance_squared_to(point), prop])
			continue
		var rule: Dictionary = RULES[prop["kind"]]
		var box := _local_box(prop)
		var local := body.global_transform.affine_inverse() * point
		var z := local.clamp(box.position, box.end).distance_to(local) / root
		var break_z := float(rule["break_z"])
		var push_z := float(rule["push_z"])
		if z >= maxf(break_z, push_z):
			continue
		var world_box := body.global_transform * box
		dirty = world_box if dirty.size == Vector3.ZERO else dirty.merge(world_box)
		touched += 1
		if z < break_z:
			if rule.get("cut", false):
				_cut(prop)
			elif rule.get("splinter", false) and splinters != null:
				_splinter(prop, point, clampf(1.0 - z / break_z, 0.0, 1.0))
			else:
				_shatter(prop, point)
		else:
			var strength := clampf(1.0 - (z - break_z) / maxf(push_z - break_z, 0.01), 0.1, 1.0)
			var away := body.global_transform * box.get_center() - point
			away.y = 0.0
			away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
			var speed := TREE_PUSH_SPEED if prop["kind"] == "tree" else PUSH_SPEED
			_launch(prop, (away + Vector3.UP * (0.15 if prop["kind"] == "tree" else 0.4)).normalized() * speed * strength, point)
	if not trees.is_empty():
		trees.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var job := {"point": point, "kg": charge_kg, "carry": carry, "trees": trees, "next": 0,
			"pieces": maxi(TreeBreaker.MAX_PIECES / (_tree_jobs.size() + 1), MIN_PIECES), "trunk_reach": TreeBreaker.trunk_reach(charge_kg)}
		if spread:
			_tree_jobs.append(job)
			set_physics_process(true)
		else:
			touched += _break_trees(job, 1 << 30)
	if touched > 0 and dirty.size != Vector3.ZERO:
		changed.emit(dirty)
	return touched


## JUG-288 (D550): explosiones con árboles por quebrar. Un 155 en un monte revisa unos 60 árboles y suelta 20 pedazos: todo en
## el mismo paso eran 18 ms. Se reparte en unos quince pasos (0,25 s: lo que tarda la onda), los más cercanos primero.
const WORK_PER_STEP: int = 10
## Lo que cuesta soltar un pedazo, contado en árboles revisados.
const PIECE_WORK: int = 4
## JUG-328: en una salva los pedazos se reparten entre las explosiones que esperan, sin bajar de estos por explosión.
const MIN_PIECES: int = 8
var _tree_jobs: Array[Dictionary] = []


## Árboles que esperan (pruebas).
func trees_pending() -> int:
	return _tree_jobs.reduce(func(total: int, job: Dictionary) -> int: return total + (job["trees"] as Array).size() - int(job["next"]), 0)


func _physics_process(_delta: float) -> void:
	if _tree_jobs.is_empty():
		set_physics_process(false)
		return
	_break_trees(_tree_jobs[0], WORK_PER_STEP)
	if _tree_jobs[0]["next"] >= (_tree_jobs[0]["trees"] as Array).size():
		_tree_jobs.pop_front()


## Quiebra árboles de `job` hasta gastar `work`. Devuelve cuántos cayeron.
func _break_trees(job: Dictionary, work: int) -> int:
	var trees: Array = job["trees"]
	var fallen_count := 0
	var dirty := AABB()
	breaker.carry = job["carry"]
	breaker.pieces_left = job["pieces"]
	breaker.shared = true
	while work > 0 and int(job["next"]) < trees.size():
		# JUG-328: sin pedazos que soltar solo queda quebrar troncos, y desde aquí los más finos ya aguantan.
		if breaker.pieces_left <= 0 and float(trees[job["next"]][0]) > float(job["trunk_reach"]) * float(job["trunk_reach"]):
			job["next"] = trees.size()
			break
		var prop: Dictionary = trees[job["next"]][1]
		job["next"] += 1
		work -= 1
		var body: Variant = prop["body"]
		if not is_instance_valid(body) or not (body as Node).is_inside_tree():
			continue
		var before := breaker.pieces_left
		if breaker.blast(body, job["point"], job["kg"]):
			var fallen := (body as StaticBody3D).global_transform * _local_box(prop)
			dirty = fallen if dirty.size == Vector3.ZERO else dirty.merge(fallen)
			fallen_count += 1
			launched_count += 1
		work -= (before - breaker.pieces_left) * PIECE_WORK
	job["pieces"] = breaker.pieces_left
	breaker.carry = Vector3.ZERO
	breaker.shared = false
	breaker.pieces_left = TreeBreaker.MAX_PIECES
	if fallen_count > 0:
		service.navigation_dirty.emit()
		changed.emit(dirty)
	return fallen_count


## Caja del objeto en el marco de su cuerpo (las formas van de y = 0 a y = alto).
func _local_box(prop: Dictionary) -> AABB:
	var size: Vector3 = prop["size"]
	if prop["kind"] == "tree":
		# El tronco (la única colisión del árbol).
		var trunk := Vector3(size.x, size.y * MapObjectBuilder.TRUNK_HEIGHT_FACTOR, size.z)
		return AABB(Vector3(-trunk.x * 0.5, 0, -trunk.z * 0.5), trunk)
	return AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size)


func _release_gate(prop: Dictionary) -> void:
	var gate: GateLeaf = prop["gate"]
	if gate != null and is_instance_valid(gate):
		gate.break_off()


func _shatter(prop: Dictionary, point: Vector3) -> void:
	var body: StaticBody3D = prop["body"]
	var rule: Dictionary = RULES[prop["kind"]]
	if prop["kind"] == "tree":
		_launch(prop, Vector3.UP, point)
		return
	prop["body"] = null
	_release_gate(prop)
	broken_count += 1
	var box := _local_box(prop)
	var basis := body.global_transform.basis.orthonormalized()
	var center := body.global_transform * box.get_center()
	service.shatter(Transform3D(basis, center), box.size, prop["color"], float(rule["density"]), point, int(rule["pieces"]))
	body.get_parent().remove_child(body)
	body.queue_free()
	service.navigation_dirty.emit()


## JUG-174 (D380): la alambrada cortada desaparece (con sus enlaces de cruce) y se abre el paso.
func _cut(prop: Dictionary) -> void:
	var body: StaticBody3D = prop["body"]
	prop["body"] = null
	broken_count += 1
	service.disturb(body.global_transform * _local_box(prop))
	body.get_parent().remove_child(body)
	body.queue_free()
	service.navigation_dirty.emit()


## JUG-168: la valla o la hoja se hace pedazos (SplinterField) y desaparece.
func _splinter(prop: Dictionary, point: Vector3, strength: float) -> void:
	var body: StaticBody3D = prop["body"]
	var rule: Dictionary = RULES[prop["kind"]]
	prop["body"] = null
	_release_gate(prop)
	broken_count += 1
	var piece := 0.25 if prop["kind"] == "brick_fence" else 0.35
	splinter_count += splinters.shatter_meshes(body, point, lerpf(SPLINTER_SPEED_MIN, SPLINTER_SPEED_MAX, strength), piece, int(rule["pieces"]))
	service.disturb(body.global_transform * _local_box(prop))
	body.get_parent().remove_child(body)
	body.queue_free()
	service.navigation_dirty.emit()


func _launch(prop: Dictionary, velocity: Vector3, point: Vector3) -> void:
	var body: StaticBody3D = prop["body"]
	var rule: Dictionary = RULES[prop["kind"]]
	var size: Vector3 = prop["size"]
	var mass := clampf(size.x * size.y * size.z * float(rule["density"]), 5.0, StructureService.MAX_BODY_MASS)
	prop["body"] = null
	_release_gate(prop)
	var rigid := service.launch_static(body, velocity * mass, float(rule["density"]), prop["color"])
	if rigid == null:
		# Demasiados cuerpos en movimiento: se rompe (si se puede) o se queda.
		prop["body"] = body
		if prop["kind"] != "tree" and is_instance_valid(body):
			_shatter(prop, point)
		return
	launched_count += 1


## JUG-173 (D377): para «Guardar el campo»: los ids de los objetos que ya no están (rotos o despedidos;
## lo despedido queda como escombro en el campo de StructureService).
func capture_state() -> Array:
	var gone: Array = []
	for prop in props:
		var body: StaticBody3D = prop["body"]
		if body == null or not is_instance_valid(body):
			gone.append(str(prop["item_id"]))
	return gone


## JUG-173: quita, sin efectos, los objetos de un campo guardado (capture_state). Devuelve cuántos quitó.
func restore_state(gone: Array) -> int:
	var removed := 0
	for prop in props:
		var body: StaticBody3D = prop["body"]
		if body == null or not is_instance_valid(body) or not gone.has(str(prop["item_id"])):
			continue
		prop["body"] = null
		_release_gate(prop)
		var box := body.global_transform * _local_box(prop)
		body.get_parent().remove_child(body)
		body.queue_free()
		changed.emit(box)
		removed += 1
	if removed > 0:
		service.navigation_dirty.emit()
	return removed


## Objetos que siguen en pie.
func standing_count() -> int:
	var count := 0
	for prop in props:
		var body: StaticBody3D = prop["body"]
		if body != null and is_instance_valid(body):
			count += 1
	return count
