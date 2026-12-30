class_name VehicleArmorKit
extends RefCounted

## JUG-336 (D650): blindaje añadido de un vehículo (ladrillos reactivos, rejas, escudos), en una escena aparte del modelo:
## `VehicleDefinition.armor_kit_path`. Cada nodo de primer nivel lleva el nombre del nodo del vehículo del que cuelga su
## contenido («Hull», «Turret»…), con las piezas en el sistema del modelo y la torreta a 0°. No cambia la colisión (se arma
## con el modelo solo) ni la protección. Como cuelga del casco y de la torreta, se embarra, se quema y vuela con ellos.
##
## JUG-337 (D651): se rompe por piezas y solo con explosiones (`apply_blast`), nunca con proyectiles. La segunda UV de la
## malla trae el número de cada pieza suelta (x = (n + 0,5) / PIECE_SCALE; 0 = fija). En una malla maciza la pieza es un
## ladrillo: se suelta entero y cae. En una calada (OPEN_PREFIX: rejas, varillas) es un tramo de barra: cerca de la
## explosión se corta y sale volando; alrededor, la barra se dobla hacia adentro y queda doblada. Una malla con el nombre de
## una placa del rig («plate_left_mid») pierde los ladrillos que le queden cuando esa placa se cae.

## Las piezas caladas (rejas, varillas) empiezan así: ni chispas ni marcas las buscan (VehicleVisibleSurface).
const OPEN_PREFIX: String = "Open"
const GROUP: StringName = &"armor_kit"
const PIECE_SCALE: float = 2048.0
## Menos carga que esto (kg) no suelta nada: los proyectiles HE de 25 y 30 mm (0,03–0,05 kg) y las granadas de 30 y 40 mm.
const MIN_CHARGE_KG: float = 0.15
## Hasta dónde suelta ladrillos una explosión: BRICK_REACH_M · kg^BRICK_POWER (0,5 kg: 0,43 m, dos o tres; 2,2 kg: 1 m;
## 10,8 kg: 2,4 m).
const BRICK_REACH_M: float = 0.64
const BRICK_POWER: float = 0.56
## Distancias escaladas (m / kg^⅓) a las que se corta una barra y a las que se dobla.
const CUT_SCALED: float = 0.40
const BEND_SCALED: float = 1.5
## Cuánto se dobla una barra pegada a la explosión (m) y el tope acumulado (no entra en el casco).
const BEND_M: float = 0.34
const BEND_MAX_M: float = 0.38
## Cuerpos sueltos por explosión: los demás ladrillos caen juntos en uno de ellos.
const MAX_BODIES: int = 8
const BRICK_MASS_KG: float = 18.0


## Una malla del blindaje, separada en piezas. Los datos de lectura se comparten entre vehículos iguales.
class Piece:
	extends RefCounted
	var instance: MeshInstance3D
	var open: bool = false
	var shared: Dictionary = {}
	## Piezas que ya no están (número → true) y vértices de este vehículo (vacío: los de fábrica).
	var gone: Dictionary = {}
	var vertices := PackedVector3Array()
	## Explosiones por calcular en otro hilo ([origen local, kg^⅓, origen en el mundo]) y la tarea en curso (−1: ninguna).
	var queue: Array[Array] = []
	var task: int = -1

static var _shared: Dictionary = {}

var vehicle: TrackedVehicle
var pieces: Array[MeshInstance3D] = []
## Malla por nombre.
var linked: Dictionary = {}
var _parts: Array[Piece] = []
## Cuántas piezas volaron y cuántas barras se cortaron (pruebas).
var bricks_lost: int = 0
var bars_cut: int = 0


## Cuelga el blindaje de `path` en `model` (recién armado, torreta a 0°); null si no hay.
static func attach(path: String, model: Node3D, owner_vehicle: TrackedVehicle) -> VehicleArmorKit:
	if path.is_empty() or model == null:
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("no se pudo abrir el blindaje %s" % path)
		return null
	var kit := VehicleArmorKit.new()
	kit.vehicle = owner_vehicle
	var source := scene.instantiate() as Node3D
	for group in source.get_children():
		var target := TrackedVehicle._model_node(model, String(group.name))
		if target == null:
			push_warning("%s: el vehículo no tiene «%s»" % [path, group.name])
			continue
		var to_target := VehicleRig._relative_transform(model, target).affine_inverse()
		for node in group.get_children():
			var instance := node as MeshInstance3D
			if instance == null:
				continue
			var at := to_target * instance.transform
			group.remove_child(instance)
			instance.owner = null
			instance.add_to_group(GROUP)
			target.add_child(instance)
			instance.transform = at
			kit.pieces.append(instance)
			kit.linked[String(instance.name)] = instance
			var part := Piece.new()
			part.instance = instance
			part.open = String(instance.name).begins_with(OPEN_PREFIX)
			part.shared = _split(instance.mesh)
			kit._parts.append(part)
	source.free()
	return kit


## Separa una malla en sus piezas (una vez por recurso): triángulos, centro y cara de cada una.
static func _split(mesh: Mesh) -> Dictionary:
	var key := mesh.get_instance_id()
	if _shared.has(key):
		return _shared[key]
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tags: Variant = arrays[Mesh.ARRAY_TEX_UV2]
	var lists: Dictionary = {}
	if tags != null:
		for t in indices.size() / 3:
			var id := floori((tags as PackedVector2Array)[indices[t * 3]].x * PIECE_SCALE)
			if id > 0:
				if not lists.has(id):
					lists[id] = []
				(lists[id] as Array).append(t)
	var found: Dictionary = {}
	for id: int in lists:
		var triangles := PackedInt32Array(lists[id] as Array)
		var box := AABB(vertices[indices[triangles[0] * 3]], Vector3.ZERO)
		for t in triangles:
			for k in 3:
				box = box.expand(vertices[indices[t * 3 + k]])
		# La cara de un ladrillo: la dirección de su mayor superficie, del lado de afuera (la base, pegada al casco, es
		# igual de grande y mira hacia adentro).
		var face := Vector3.ZERO
		var best := 0.0
		for t in triangles:
			var a := vertices[indices[t * 3]]
			var area := (vertices[indices[t * 3 + 1]] - a).cross(vertices[indices[t * 3 + 2]] - a).length()
			var n := normals[indices[t * 3]]
			if area > best:
				best = area
				face = n if n.dot(box.get_center()) >= 0.0 else -n
		found[id] = {"triangles": triangles, "center": box.get_center(), "box": box, "face": face}
	var data := {"mesh": mesh, "arrays": arrays, "pieces": found, "material": mesh.surface_get_material(0)}
	_shared[key] = data
	return data


## Explosión de `charge_kg` en `origin` (mundo): suelta los ladrillos que tiene cerca y dobla o corta las rejas.
## Devuelve cuántos ladrillos se fueron. Las rejas (miles de vértices) se calculan en otro hilo y cambian un par de cuadros
## después; `flush` las espera.
func apply_blast(origin: Vector3, charge_kg: float) -> int:
	if charge_kg < MIN_CHARGE_KG:
		return 0
	var cube := pow(charge_kg, 1.0 / 3.0)
	var falling: Array[Array] = []
	var lost := 0
	for part in _parts:
		if not is_instance_valid(part.instance) or not part.instance.is_inside_tree():
			continue
		var local := part.instance.global_transform.affine_inverse() * origin
		var brick_reach := BRICK_REACH_M * pow(charge_kg, BRICK_POWER)
		var reach := cube * BEND_SCALED if part.open else brick_reach
		if not part.instance.get_aabb().grow(reach).has_point(local):
			continue
		if part.open:
			part.queue.append([local, cube, origin])
			_next_open(part)
			continue
		var out: Array[int] = []
		var all: Dictionary = part.shared["pieces"]
		for id: int in all:
			if part.gone.has(id):
				continue
			var info: Dictionary = all[id]
			var box: AABB = info["box"]
			# Desde el punto más cercano del ladrillo: el que toca la explosión se va aunque su centro quede lejos.
			var gap := (local.clamp(box.position, box.end) - local).length()
			var center: Vector3 = info["center"]
			if minf(gap + 0.12, local.distance_to(center)) >= brick_reach:
				continue
			# Una explosión del otro lado del vehículo no lo alcanza.
			if (local - center).dot(info["face"]) < -0.25:
				continue
			out.append(id)
		if out.is_empty():
			continue
		for id in out:
			part.gone[id] = true
			falling.append([part, id])
		lost += out.size()
		bricks_lost += out.size()
		_rebuild(part)
	_throw(falling, origin, cube)
	return lost


## Espera a que las rejas terminen de doblarse (pruebas y guardado).
func flush() -> void:
	for part in _parts:
		while part.task >= 0:
			_finish_open(part)


func _next_open(part: Piece) -> void:
	if part.task >= 0 or part.queue.is_empty():
		return
	var job: Array = part.queue.pop_front()
	part.task = WorkerThreadPool.add_task(_work_open.bind(part, job), false, "rejas dobladas")
	part.set_meta(&"job", job)


## En otro hilo: qué tramos se cortan, cómo queda doblada la malla y sus arreglos. Solo toca datos de `part`, que nadie más
## usa hasta que termina.
func _work_open(part: Piece, job: Array) -> void:
	var local: Vector3 = job[0]
	var cube: float = job[1]
	var out: Array[int] = []
	var all: Dictionary = part.shared["pieces"]
	for id: int in all:
		if not part.gone.has(id) and local.distance_to(all[id]["center"]) < cube * CUT_SCALED:
			out.append(id)
	_bend(part, local, cube)
	for id in out:
		part.gone[id] = true
	job.append(out)
	job.append(_arrays_now(part))
	_finish_open.call_deferred(part)


## De vuelta en el hilo principal: cambia la malla y suelta los tramos cortados.
func _finish_open(part: Piece) -> void:
	if part.task < 0 or not part.has_meta(&"job"):
		return
	WorkerThreadPool.wait_for_task_completion(part.task)
	part.task = -1
	var job: Array = part.get_meta(&"job")
	part.remove_meta(&"job")
	if not is_instance_valid(part.instance):
		part.queue.clear()
		return
	_put_mesh(part, job[4])
	var falling: Array[Array] = []
	for id: int in job[3]:
		falling.append([part, id])
	bars_cut += falling.size()
	_throw(falling, job[2], job[1])
	_next_open(part)


## Se cayó la placa `part_id`: caen los ladrillos que le quedaban (el casco queda como estaba).
func drop_all(part_id: String, push: Vector3) -> void:
	for part in _parts:
		if part.open or String(part.instance.name) != part_id:
			continue
		var falling: Array[Array] = []
		for id: int in part.shared["pieces"]:
			if not part.gone.has(id):
				part.gone[id] = true
				falling.append([part, id])
		if falling.is_empty():
			continue
		bricks_lost += falling.size()
		_rebuild(part)
		_throw(falling, part.instance.global_transform * part.instance.get_aabb().get_center() - push.normalized() * 1.5, 0.6)


## ¿Le queda algún ladrillo a la malla `piece_name`?
func bricks_left(piece_name: String) -> int:
	for part in _parts:
		if String(part.instance.name) == piece_name:
			return (part.shared["pieces"] as Dictionary).size() - part.gone.size()
	return 0


## Todo como de fábrica (reparación de laboratorio).
func restore() -> void:
	for part in _parts:
		part.queue.clear()
	flush()
	for part in _parts:
		part.gone.clear()
		part.vertices = PackedVector3Array()
		part.instance.mesh = part.shared["mesh"]
	bricks_lost = 0
	bars_cut = 0


## Dobla las barras hacia el lado contrario de la explosión, con caída suave; cada barra cede distinto.
static func _bend(part: Piece, local: Vector3, cube: float) -> void:
	var rest: PackedVector3Array = part.shared["arrays"][Mesh.ARRAY_VERTEX]
	if part.vertices.is_empty():
		part.vertices = rest.duplicate()
	var radius := BEND_SCALED * cube
	for i in part.vertices.size():
		var v := part.vertices[i]
		var away := v - local
		var d := away.length()
		if d >= radius:
			continue
		var f := 1.0 - d / radius
		# La fila de la barra (su alto) le cambia la fuerza: quedan onduladas y desparejas, no un hueco liso.
		var row := roundf(rest[i].y / 0.075)
		var uneven := 0.7 + 0.3 * sin(row * 2.4 + 1.3) + 0.18 * sin((rest[i].x + rest[i].z) * 9.0 + row * 1.7)
		var push := away / maxf(d, 0.05)
		push.y = push.y * 0.6 - 0.15
		var shift := v + push * BEND_M * minf(cube, 1.6) * f * f * uneven - rest[i]
		part.vertices[i] = rest[i] + shift.limit_length(BEND_MAX_M)


func _rebuild(part: Piece) -> void:
	_put_mesh(part, _arrays_now(part))


## Los arreglos de la malla de este vehículo: sin las piezas que se fueron y con los vértices doblados.
static func _arrays_now(part: Piece) -> Array:
	var arrays: Array = (part.shared["arrays"] as Array).duplicate()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX].duplicate()
	for id: int in part.gone:
		for t: int in part.shared["pieces"][id]["triangles"]:
			indices[t * 3 + 1] = indices[t * 3]
			indices[t * 3 + 2] = indices[t * 3]
	arrays[Mesh.ARRAY_INDEX] = indices
	if not part.vertices.is_empty():
		arrays[Mesh.ARRAY_VERTEX] = part.vertices
	return arrays


func _put_mesh(part: Piece, arrays: Array) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, part.shared["material"])
	part.instance.mesh = mesh
	if not part.open:
		VehicleVisibleSurface.add_mesh(mesh, [arrays])


## Los cuerpos que salen volando: `falling` es [[malla, número], …].
func _throw(falling: Array[Array], origin: Vector3, cube: float) -> void:
	if falling.is_empty() or vehicle == null or not vehicle.is_inside_tree():
		return
	var parent := vehicle.debris_parent if vehicle.debris_parent != null else vehicle.get_parent() as Node3D
	if parent == null:
		return
	var count := mini(falling.size(), MAX_BODIES)
	for k in count:
		var group: Array[Array] = []
		if (falling[0][0] as Piece).open or falling.size() <= MAX_BODIES:
			# Tramos seguidos de la misma barra salen juntos.
			group = falling.slice(k * falling.size() / count, (k + 1) * falling.size() / count)
		else:
			group = [falling[k * falling.size() / count]]
		_body(group, origin, cube, parent)


func _body(group: Array[Array], origin: Vector3, cube: float, parent: Node3D) -> void:
	var part: Piece = group[0][0]
	var arrays: Array = part.shared["arrays"]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if part.vertices.is_empty() else part.vertices
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first: Vector3 = part.shared["pieces"][group[0][1]]["center"]
	var box := AABB()
	var any := false
	for entry in group:
		if entry[0] != part:
			continue
		var info: Dictionary = part.shared["pieces"][entry[1]]
		if (info["center"] as Vector3).distance_to(first) > 0.6:
			continue
		for t: int in info["triangles"]:
			for k in 3:
				var i := indices[t * 3 + k]
				tool.set_normal(normals[i])
				tool.set_uv(uvs[i])
				if tangents.size() >= i * 4 + 4:
					tool.set_tangent(Plane(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2], tangents[i * 4 + 3]))
				tool.add_vertex(vertices[i])
				box = box.expand(vertices[i]) if any else AABB(vertices[i], Vector3.ZERO)
				any = true
	if not any:
		return
	var center := box.get_center()
	var body := RigidBody3D.new()
	body.name = "%sFallenArmor" % vehicle.name
	body.collision_layer = VehiclePartVisuals.DEBRIS_LAYER
	body.collision_mask = VehiclePartVisuals.DEBRIS_MASK
	body.mass = 2.0 if part.open else BRICK_MASS_KG
	var visual := MeshInstance3D.new()
	visual.mesh = tool.commit()
	visual.material_override = part.shared["material"]
	visual.position = -center
	body.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3.ONE * 0.04)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	var xf := part.instance.global_transform
	body.global_transform = Transform3D(xf.basis, xf * center)
	# Sale despedido hacia afuera del vehículo (rebota en el casco), con algo de suerte.
	var out := (body.global_position - vehicle.global_transform * Vector3(0.0, 1.3, 0.0)).normalized()
	var away := (body.global_position - origin).normalized()
	var speed := (3.0 if part.open else 1.6) * clampf(cube, 0.5, 2.2)
	body.linear_velocity = vehicle.linear_velocity + (out + away * 0.35 + Vector3.UP * 0.7) * speed * randf_range(0.7, 1.3)
	body.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	if vehicle.part_visuals != null:
		vehicle.part_visuals.fallen_bodies.append(body)
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = VehiclePartVisuals.FALLEN_SLEEP_SECONDS
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	timer.autostart = true
	timer.timeout.connect(body.set.bind(&"freeze", true))
	body.add_child(timer)
