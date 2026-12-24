class_name VehiclePartVisuals
extends Node

## JUG-226: lo que se ve de las piezas externas que se rompen (antenas, faros, lanzahumos, placas de blindaje).
## Están horneadas en las mallas del casco y de la torreta: se buscan una vez por malla (cacheado, compartido por
## todos los vehículos del tipo) los triángulos cuyo centro cae en la caja de cada pieza (VehicleDamageLayout).
## Mientras nada se rompe no cambia nada (ni llamadas de dibujo ni memoria por vehículo). Al romperse una pieza,
## ese vehículo pasa a tener su propia copia de la malla sin esos triángulos (se arma en ~1–3 ms, una vez por
## pieza) y, si la pieza cae (placa), sale un cuerpo rígido con esos triángulos que cae al suelo (LooseTrack usa
## la misma capa). Solo presentación: el estado lo decide VehicleDamageModel.

const DEBRIS_LAYER: int = LooseTrack.LINK_LAYER
const DEBRIS_MASK: int = 1 | (1 << 6)
## Una placa caída deja de simular a los FALLEN_SLEEP_SECONDS.
const FALLEN_SLEEP_SECONDS: float = 20.0

## Por malla (instance id): {"arrays": [surface arrays], "materials": [...], "parts": {part_id: [PackedInt32Array por superficie]}}.
static var _cache: Dictionary = {}

var vehicle: TrackedVehicle
var layout: VehicleDamageLayout
## Piezas ocultas por nodo ("Hull", "Hull/Turret") → ids.
var hidden: Dictionary = {}
## Triángulos por pieza (pruebas): id → cantidad.
var triangle_counts: Dictionary = {}
var fallen_bodies: Array[RigidBody3D] = []
var _instances: Dictionary = {}
var _keys: Dictionary = {}


func setup(owner_vehicle: TrackedVehicle, damage_layout: VehicleDamageLayout) -> void:
	vehicle = owner_vehicle
	layout = damage_layout
	var model := vehicle.model_root()
	if model == null:
		return
	var by_node: Dictionary = {}
	for part in layout.external_parts:
		if not by_node.has(part.node):
			by_node[part.node] = []
		(by_node[part.node] as Array).append(part)
	for node_path: String in by_node:
		var instance := TrackedVehicle._model_node(model, node_path) as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		_instances[node_path] = instance
		var key := instance.mesh.get_instance_id()
		_keys[node_path] = key
		if not _cache.has(key):
			_cache[key] = _index_mesh(instance, model, by_node[node_path])
		var parts: Dictionary = (_cache[key] as Dictionary)["parts"]
		for part: VehicleDamageLayout.ExternalPart in by_node[node_path]:
			var total := 0
			for list: PackedInt32Array in parts.get(part.id, []):
				total += list.size()
			triangle_counts[part.id] = total


## Oculta la pieza `part_id`; con `fall`, además cae un cuerpo con sus triángulos. false si no tiene malla.
func break_part(part_id: String, fall: bool = false, push: Vector3 = Vector3.ZERO) -> bool:
	var part := layout.external_part(part_id)
	if part == null or not _instances.has(part.node):
		return false
	var ids: Array = hidden.get(part.node, [])
	if ids.has(part_id):
		return false
	ids.append(part_id)
	hidden[part.node] = ids
	var instance: MeshInstance3D = _instances[part.node]
	var data: Dictionary = _cache[_keys[part.node]]
	if fall:
		_drop(instance, data, part_id, push)
	instance.mesh = _mesh_without(data, ids)
	return true


func is_hidden(part_id: String) -> bool:
	var part := layout.external_part(part_id)
	return part != null and (hidden.get(part.node, []) as Array).has(part_id)


## Vuelve a mostrar todo (reparación de laboratorio): la malla compartida original.
func restore_all() -> void:
	for node_path: String in hidden:
		var instance: MeshInstance3D = _instances[node_path]
		var data: Dictionary = _cache[_keys[node_path]]
		instance.mesh = data["mesh"]
	hidden.clear()


static func _index_mesh(instance: MeshInstance3D, model: Node3D, parts: Array) -> Dictionary:
	var mesh := instance.mesh
	var arrays: Array = []
	var materials: Array = []
	var by_part: Dictionary = {}
	# La caja de la pieza está en el sistema del modelo; los vértices, en el del nodo.
	var to_local := VehicleRig._relative_transform(model, instance).affine_inverse()
	var boxes: Array[AABB] = []
	for part: VehicleDamageLayout.ExternalPart in parts:
		boxes.append(to_local * part.box)
		by_part[part.id] = []
	for surface in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(surface)
		arrays.append(a)
		materials.append(instance.get_active_material(surface))
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(vertices.size())
			for i in vertices.size():
				indices[i] = i
			a[Mesh.ARRAY_INDEX] = indices
		var lists: Array[PackedInt32Array] = []
		for p in parts.size():
			lists.append(PackedInt32Array())
		for t in indices.size() / 3:
			var c := (vertices[indices[t * 3]] + vertices[indices[t * 3 + 1]] + vertices[indices[t * 3 + 2]]) / 3.0
			for p in parts.size():
				if boxes[p].has_point(c):
					lists[p].append(t)
					break
		for p in parts.size():
			(by_part[(parts[p] as VehicleDamageLayout.ExternalPart).id] as Array).append(lists[p])
	return {"mesh": mesh, "arrays": arrays, "materials": materials, "parts": by_part, "blend": mesh.get_blend_shape_count()}


## Copia de la malla sin los triángulos de las piezas `ids`.
static func _mesh_without(data: Dictionary, ids: Array) -> ArrayMesh:
	var result := ArrayMesh.new()
	var arrays: Array = data["arrays"]
	var parts: Dictionary = data["parts"]
	for surface in arrays.size():
		var a: Array = (arrays[surface] as Array).duplicate()
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var drop := {}
		for id: String in ids:
			var lists: Array = parts.get(id, [])
			if surface < lists.size():
				for t: int in lists[surface]:
					drop[t] = true
		if not drop.is_empty():
			var kept := PackedInt32Array()
			kept.resize(indices.size())
			var n := 0
			for t in indices.size() / 3:
				if drop.has(t):
					continue
				kept[n] = indices[t * 3]
				kept[n + 1] = indices[t * 3 + 1]
				kept[n + 2] = indices[t * 3 + 2]
				n += 3
			kept.resize(n)
			a[Mesh.ARRAY_INDEX] = kept
		if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		result.surface_set_material(result.get_surface_count() - 1, data["materials"][surface])
	return result


## Cuerpo rígido con los triángulos de la pieza, donde está ahora, que cae.
func _drop(instance: MeshInstance3D, data: Dictionary, part_id: String, push: Vector3) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lists: Array = (data["parts"] as Dictionary).get(part_id, [])
	var arrays: Array = data["arrays"]
	var low := Vector3.INF
	var high := -Vector3.INF
	var any := false
	var material: Material = null
	for surface in mini(lists.size(), arrays.size()):
		var a: Array = arrays[surface]
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t: int in lists[surface]:
			for k in 3:
				var vi := indices[t * 3 + k]
				if vi < normals.size():
					tool.set_normal(normals[vi])
				if vi < uvs.size():
					tool.set_uv(uvs[vi])
				tool.add_vertex(vertices[vi])
				low = low.min(vertices[vi])
				high = high.max(vertices[vi])
				any = true
		if material == null:
			material = data["materials"][surface]
	if not any:
		return
	var center := (low + high) * 0.5
	var mesh := tool.commit()
	var body := RigidBody3D.new()
	body.name = "%sFallen_%s" % [vehicle.name, part_id]
	body.collision_layer = DEBRIS_LAYER
	body.collision_mask = DEBRIS_MASK
	body.mass = 60.0
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = -center
	body.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = (high - low).max(Vector3.ONE * 0.04)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	var parent := vehicle.debris_parent if vehicle.debris_parent != null else vehicle.get_parent() as Node3D
	parent.add_child(body)
	var xf := instance.global_transform
	body.global_transform = Transform3D(xf.basis, xf * center)
	body.linear_velocity = vehicle.linear_velocity + push
	body.angular_velocity = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
	fallen_bodies.append(body)
	# El temporizador va dentro de la placa: si la placa se borra, se borra con ella.
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = FALLEN_SLEEP_SECONDS
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	timer.autostart = true
	timer.timeout.connect(body.set.bind(&"freeze", true))
	body.add_child(timer)
