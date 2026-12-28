class_name HouseProps
extends RefCounted

## JUG-109 (D299): muebles, escaleras, escalones, barandillas y puertas de una casa del juego ante la
## destrucción. No son piezas del grafo estructural (no sostienen nada): cada uno recuerda en qué
## piezas del grafo se apoya y reacciona a las explosiones con la distancia escalada (Z = R / W^(1/3)):
## - más cerca que `break_z`: se rompe en trozos y astillas (StructureService.shatter);
## - más cerca que `push_z` (muebles, barandillas, puertas): sale despedido con física
##   (StructureService.launch_static, con sus mismas formas y mallas);
## - si se rompen o caen todas las piezas en que se apoya (el forjado de debajo; en la escalera, también
##   el de arriba), cae con física.
## Las puertas: se arrancan (Building.tear_door: el portal queda roto, abierto para la IA) por la
## explosión o cuando se rompe la pared que las rodea (dintel o paños de los lados), y la hoja cae.
## Las granadas no llegan aquí (no rompen edificios).

const FURNITURE_DENSITY: float = 350.0
const STAIR_DENSITY: float = 450.0
const STEP_DENSITY: float = 1800.0
const DOOR_DENSITY: float = 500.0
## Distancias escaladas (m/kg^(1/3)): romperse y salir despedido, por clase.
const RULES: Dictionary = {
	"furniture": {"break_z": 0.7, "push_z": 2.2, "density": FURNITURE_DENSITY},
	"rail": {"break_z": 0.8, "push_z": 2.0, "density": FURNITURE_DENSITY},
	"stairs": {"break_z": 0.75, "push_z": 0.0, "density": STAIR_DENSITY},
	"steps": {"break_z": 0.55, "push_z": 0.0, "density": STEP_DENSITY},
	"door": {"break_z": 0.6, "push_z": 2.6, "density": DOOR_DENSITY},
}
## Empujón (m/s de velocidad que gana) de quien sale despedido justo en `break_z`; baja hasta 0 en `push_z`.
const PUSH_SPEED: float = 9.0
## Parte del marco que sostiene la puerta.
const DOOR_HOLD: float = 0.5

var service: StructureService
var structure: DestructibleStructure
var building: Building
## Cada cosa: {body, kind, box (marco de la casa), supports (PackedInt32Array), color}. `body` null: ya no está.
var props: Array[Dictionary] = []
## Puertas: {portal_id, box, walls (piezas de alrededor)}.
var doors: Array[Dictionary] = []
## Contadores (pruebas).
var broken_count: int = 0
var launched_count: int = 0
var fallen_count: int = 0
var torn_doors: int = 0
var _doors_queued: bool = false


func setup(structure_service: StructureService, house: DestructibleStructure, builder: HouseBuilder) -> void:
	service = structure_service
	structure = house
	building = builder.building
	var to_local := structure.global_transform.affine_inverse()
	for body in builder.bodies:
		if not is_instance_valid(body):
			continue
		var kind := _kind_of(str(body.name).trim_prefix(builder.prefix))
		# JUG-309: los peldaños de la bodega están cortados en la tierra (JUG-311: los rompe CellarStair).
		if kind.is_empty() or (kind == "stairs" and builder.layout.cellar != null):
			continue
		var box := _bounds(body, to_local)
		props.append({"body": body, "kind": kind, "box": box, "supports": _supports(kind, box), "color": _color_of(body)})
	for portal_id in building.door_portals():
		var leaf := _leaf_of(portal_id)
		if leaf == null:
			continue
		var box := _bounds(leaf, to_local)
		doors.append({"portal_id": portal_id, "box": box, "walls": _walls_around(box), "cells": _cells_around(box)})
	structure.blasted.connect(_on_blasted)
	structure.cells_removed.connect(func(_i: int, _gone: PackedInt32Array, _at: Vector3, _kg: float) -> void: _check_doors_later())
	structure.cells_detached.connect(func(_i: int, _gone: PackedInt32Array) -> void: _check_doors_later())
	structure.elements_gone.connect(_on_elements_gone)


## JUG-112 (D303): muebles, escaleras y escalones que ya no están y puertas arrancadas (índices), para
## guardarlos en el mapa.
func capture_state() -> Dictionary:
	var gone: Array = []
	for k in props.size():
		if props[k]["body"] == null:
			gone.append(k)
	var torn: Array = []
	for k in doors.size():
		if str(doors[k]["portal_id"]).is_empty():
			torn.append(k)
	return {"props_gone": gone, "doors_torn": torn}


## JUG-112: los quita otra vez (lo que cayó de ellos ya está guardado como escombro).
func restore_state(data: Dictionary) -> void:
	for entry: Variant in data.get("props_gone", []):
		var k := int(entry)
		if k < 0 or k >= props.size() or props[k]["body"] == null:
			continue
		var body: StaticBody3D = props[k]["body"]
		props[k]["body"] = null
		if is_instance_valid(body):
			body.get_parent().remove_child(body)
			body.queue_free()
	for entry: Variant in data.get("doors_torn", []):
		var k := int(entry)
		if k < 0 or k >= doors.size() or str(doors[k]["portal_id"]).is_empty():
			continue
		var leaf := building.tear_door(doors[k]["portal_id"])
		doors[k]["portal_id"] = ""
		torn_doors += 1
		if leaf != null:
			if leaf.get_parent() != null:
				leaf.get_parent().remove_child(leaf)
			leaf.queue_free()


## Cosas que siguen en su sitio (sin contar puertas).
func standing_count() -> int:
	var total := 0
	for prop in props:
		total += 1 if prop["body"] != null and is_instance_valid(prop["body"]) else 0
	return total


func _kind_of(body_name: String) -> String:
	if body_name.begins_with("FurnitureDebris") or body_name.begins_with("FurnitureRubble"):
		return ""
	if body_name.begins_with("Furniture"):
		return "furniture"
	if body_name.begins_with("Stairs"):
		return "stairs"
	if body_name.begins_with("Steps_"):
		return "steps"
	if body_name.begins_with("Rail"):
		return "rail"
	# JUG-309: el caño de ventilación de la bodega.
	if body_name == "Vent":
		return "rail"
	return ""


## Piezas del grafo en las que se apoya: las que hay justo debajo (varios puntos de su base); la escalera,
## también las de su llegada arriba. En la planta baja, el suelo: ninguna (no cae).
func _supports(kind: String, box: AABB) -> PackedInt32Array:
	var result := PackedInt32Array()
	var graph := structure.graph
	var bottom := box.position.y
	var samples: Array[Vector3] = []
	var inset := box.size * 0.25
	for sx in [inset.x, box.size.x - inset.x]:
		for sz in [inset.z, box.size.z - inset.z]:
			samples.append(Vector3(box.position.x + sx, bottom - 0.08, box.position.z + sz))
	if kind == "stairs":
		var top := box.end.y
		for sx in [inset.x, box.size.x - inset.x]:
			for sz in [0.1, box.size.z - 0.1]:
				samples.append(Vector3(box.position.x + sx, top - 0.15, box.position.z + sz))
	if kind != "stairs" and bottom < 0.2:
		return result
	for i in graph.element_count():
		var kind_i := graph.kinds[i]
		if kind_i != StructureGraph.Kind.SLAB and kind_i != StructureGraph.Kind.ROOF:
			continue
		var element_box := graph.world_box(i).grow(0.1)
		for sample in samples:
			if element_box.has_point(sample):
				result.append(i)
				break
	return result


## Piezas de pared que rodean la puerta (el dintel y los paños de los lados).
func _walls_around(box: AABB) -> PackedInt32Array:
	var result := PackedInt32Array()
	var graph := structure.graph
	var around := box.grow(0.2)
	for i in graph.element_count():
		var kind_i := graph.kinds[i]
		if (kind_i == StructureGraph.Kind.WALL or kind_i == StructureGraph.Kind.LINTEL) and graph.world_box(i).intersects(around):
			result.append(i)
	return result


## JUG-311: celdas de pared que tocan el marco de la puerta (pares pieza, celda), sin las de abajo de la hoja.
func _cells_around(box: AABB) -> PackedInt32Array:
	var result := PackedInt32Array()
	var graph := structure.graph
	var around := box.grow(0.2)
	for i in _walls_around(box):
		for c in graph.cell_count(i):
			if graph.cell_alive(i, c) and (graph.frames[i] * graph.cell_box(i, c)).intersects(around):
				result.append_array([i, c])
	return result


func _check_doors_later() -> void:
	if not _doors_queued:
		_doors_queued = true
		_check_doors.call_deferred()


## La hoja cae cuando ya no le queda la mitad del marco, aunque ninguna pared haya caído entera.
func _check_doors() -> void:
	_doors_queued = false
	if not is_instance_valid(structure) or not is_instance_valid(building):
		return
	var graph := structure.graph
	for door in doors:
		var cells: PackedInt32Array = door["cells"]
		if door["portal_id"] == "" or cells.is_empty():
			continue
		var standing := 0
		for n in range(0, cells.size(), 2):
			standing += 1 if graph.alive[cells[n]] == 1 and graph.cell_alive(cells[n], cells[n + 1]) else 0
		if standing * 2 < cells.size() * DOOR_HOLD:
			_tear(door, Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)), false, Vector3.ZERO)


func _on_blasted(world_point: Vector3, charge_kg: float) -> void:
	var local := structure.global_transform.affine_inverse() * world_point
	var root := pow(maxf(charge_kg, 0.001), 1.0 / 3.0)
	for prop in props:
		var body: StaticBody3D = prop["body"]
		if body == null or not is_instance_valid(body):
			continue
		var box: AABB = prop["box"]
		if structure.vault != null and structure.vault.shelters(world_point, box):
			continue
		var z := local.clamp(box.position, box.end).distance_to(local) / root
		var rule: Dictionary = RULES[prop["kind"]]
		if z < float(rule["break_z"]):
			_shatter(prop, world_point)
		elif z < float(rule["push_z"]):
			var strength := 1.0 - (z - float(rule["break_z"])) / (float(rule["push_z"]) - float(rule["break_z"]))
			var away := (structure.global_transform * box.get_center() - world_point).normalized()
			_launch(prop, (away + Vector3.UP * 0.4).normalized() * PUSH_SPEED * strength)
	for door in doors:
		if door["portal_id"] == "":
			continue
		var box: AABB = door["box"]
		var z := local.clamp(box.position, box.end).distance_to(local) / root
		if z < float(RULES["door"]["push_z"]):
			var strength := clampf(1.0 - z / float(RULES["door"]["push_z"]), 0.2, 1.0)
			var away := (structure.global_transform * box.get_center() - world_point).normalized()
			_tear(door, (away + Vector3.UP * 0.3).normalized() * PUSH_SPEED * strength, z < float(RULES["door"]["break_z"]), world_point)


## JUG-309: lo que hay en `box` (marco de la casa) queda enterrado, y las puertas caen.
func bury(box: AABB) -> void:
	for prop in props:
		var body: StaticBody3D = prop["body"]
		if body != null and is_instance_valid(body) and box.has_point((prop["box"] as AABB).get_center()):
			prop["body"] = null
			broken_count += 1
			body.get_parent().remove_child(body)
			body.queue_free()
	for door in doors:
		if door["portal_id"] != "":
			_tear(door, Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)), false, Vector3.ZERO)


func _on_elements_gone(elements: PackedInt32Array) -> void:
	var graph := structure.graph
	for prop in props:
		var body: StaticBody3D = prop["body"]
		if body == null or not is_instance_valid(body):
			continue
		var supports: PackedInt32Array = prop["supports"]
		if supports.is_empty():
			continue
		var touched := false
		for i in elements:
			if supports.has(i):
				touched = true
				break
		if not touched:
			continue
		var left := 0
		for i in supports:
			left += graph.alive[i]
		if left == 0:
			fallen_count += 1
			_launch(prop, Vector3.DOWN * 0.5)
	for door in doors:
		if door["portal_id"] == "":
			continue
		for i in elements:
			if (door["walls"] as PackedInt32Array).has(i):
				_tear(door, Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)), false, Vector3.ZERO)
				break


func _shatter(prop: Dictionary, point: Vector3) -> void:
	var body: StaticBody3D = prop["body"]
	var box: AABB = prop["box"]
	var rule: Dictionary = RULES[prop["kind"]]
	prop["body"] = null
	broken_count += 1
	var center := structure.global_transform * box.get_center()
	service.disturb(structure.global_transform * box)
	service.shatter(Transform3D(structure.global_transform.basis, center), box.size, prop["color"], float(rule["density"]) * 0.5, point)
	body.get_parent().remove_child(body)
	body.queue_free()
	service.navigation_dirty.emit()


func _launch(prop: Dictionary, velocity: Vector3) -> void:
	var body: StaticBody3D = prop["body"]
	var rule: Dictionary = RULES[prop["kind"]]
	var box: AABB = prop["box"]
	var mass := clampf(box.size.x * box.size.y * box.size.z * float(rule["density"]) * 0.3, 5.0, StructureService.MAX_BODY_MASS)
	prop["body"] = null
	var rigid := service.launch_static(body, velocity * mass, float(rule["density"]) * 0.3, prop["color"])
	if rigid == null:
		# Demasiados cuerpos en movimiento: se rompe.
		prop["body"] = body
		_shatter(prop, structure.global_transform * box.get_center() - velocity.normalized())
		return
	launched_count += 1


func _tear(door: Dictionary, velocity: Vector3, smash: bool, point: Vector3) -> void:
	var portal_id: String = door["portal_id"]
	door["portal_id"] = ""
	var leaf := building.tear_door(portal_id)
	if leaf == null:
		return
	torn_doors += 1
	var color := _color_of(leaf)
	if smash:
		var size := (door["box"] as AABB).size
		service.shatter(leaf.transform, Vector3(maxf(size.x, size.z), size.y, minf(size.x, size.z)), color, DOOR_DENSITY * 0.5, point)
		leaf.queue_free()
		return
	service.debris_root.add_child(leaf)
	leaf.global_transform = leaf.transform
	var mass := clampf(0.9 * 2.0 * 0.05 * DOOR_DENSITY, 5.0, 60.0)
	if service.launch_static(leaf, velocity * mass, DOOR_DENSITY, color) == null:
		leaf.queue_free()


func _leaf_of(portal_id: String) -> StaticBody3D:
	var portal: Building.Portal = building._portals.get(portal_id)
	return portal.leaf_body if portal != null else null


static func _bounds(body: Node3D, to_local: Transform3D) -> AABB:
	var box := AABB()
	var first := true
	for child in body.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var part := (to_local * mesh.global_transform) * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


static func _color_of(body: Node) -> Color:
	for child in body.get_children():
		var mesh := child as MeshInstance3D
		if mesh != null and mesh.material_override != null:
			return HouseSurfaces.color_of(mesh.material_override, Color(0.5, 0.36, 0.24))
	return Color(0.5, 0.36, 0.24)
