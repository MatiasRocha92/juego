class_name LooseTrack
extends Node3D

## Oruga cortada (JUG-211): la cinta pasa a eslabones RigidBody3D unidos por bisagras (HingeJoint3D,
## eje = el perno del eslabón) que caen con gravedad, chocan con el terreno y con el vehículo, y se
## acomodan. Es la consecuencia física del estado `track_broken`, no una animación. Coste acotado:
## un tope global de eslabones con física (MAX_ACTIVE_LINKS; si se pasa, la oruga suelta más vieja
## se congela en el acto) y, cuando todos quedan quietos (o pasado MAX_ACTIVE_SECONDS), los cuerpos
## y bisagras se borran y los eslabones quedan dibujados en un MultiMesh estático, sin física.
## Se dibuja siempre con un MultiMesh (una llamada de dibujo), también mientras cae.
## Los eslabones que al congelarse quedan apoyados sobre el vehículo (`carrier`: encima de su plano de
## suelo y dentro de su planta) pasan a un MultiMesh hijo del vehículo (cinta colgando de las ruedas);
## si el vehículo se pone en marcha (más de RIDER_WAKE_SPEED), esos eslabones recuperan la física en
## una LooseTrack hija (caen o los arrastra). Los del suelo quedan quietos en el mundo. «Quieto» se
## mide respecto del vehículo.

signal settled

## Capa de los eslabones sueltos (9) y lo que chocan: mundo (1), obstáculos (7) y vehículos (8).
const LINK_LAYER: int = 1 << 8
const LINK_MASK: int = 1 | (1 << 6) | (1 << 7)
const MAX_ACTIVE_LINKS: int = 400
const MAX_ACTIVE_SECONDS: float = 15.0
## Quieto: todos los eslabones por debajo de esto durante SETTLE_SECONDS.
const SETTLE_LINEAR: float = 0.08
const SETTLE_ANGULAR: float = 0.5
const SETTLE_SECONDS: float = 0.75
## Empuje de la onda sobre los eslabones cercanos al corte (m/s a 0 m, nada a BLAST_REACH m).
const BLAST_SPEED: float = 3.0
const BLAST_REACH: float = 2.5
## Un eslabón congelado más alto que esto sobre el plano de suelo del vehículo queda sobre él.
const RIDER_HEIGHT: float = 0.15
## Con el vehículo a más de esto (m/s), los eslabones que lleva encima vuelven a tener física.
const RIDER_WAKE_SPEED: float = 0.6
## JUG-256: con la oruga cortada el vehículo gira en el lugar (casi sin velocidad lineal): el giro también cuenta, como
## la velocidad a esta distancia (m) del centro.
const RIDER_WAKE_LEVER: float = 3.0

static var _active: Array[LooseTrack] = []

## Vehículo del que salió la cinta (puede ser null).
var carrier: TrackedVehicle
## Eslabones congelados encima del vehículo (viajan con él).
var rider_count: int = 0
## Por eslabón congelado: si quedó sobre el vehículo.
var rider_flags: Array[bool] = []
var links: Array[RigidBody3D] = []
var joints: Array[HingeJoint3D] = []
var is_settled: bool = false
var age: float = 0.0
## Transformaciones finales (mundo) de los eslabones congelados.
var final_transforms: Array[Transform3D] = []
var _still_time: float = 0.0
var _mm_instance: MultiMeshInstance3D
var _riders: MultiMeshInstance3D
var _rider_transforms: Array[Transform3D] = []
var _rider_joined: Array[bool] = []
var _link_size: Vector3 = Vector3.ONE
var _link_mass: float = 30.0
var _buffer: PackedFloat32Array = PackedFloat32Array()


## Eslabones con física activos en todo el juego (pruebas y medidas).
static func active_link_count() -> int:
	var total := 0
	for track in _active:
		total += track.links.size()
	return total


## Arma la cadena abierta. `transforms`: mundo, en orden de cadena (el corte queda entre el último y
## el primero). `velocities`: velocidad inicial de cada eslabón. Llamar con el nodo ya en el árbol.
## `joined[i]` false: el eslabón i no está unido al i+1 (vacío: todos unidos).
func build(transforms: Array[Transform3D], velocities: PackedVector3Array, link_size: Vector3, link_mass: float,
		link_mesh: Mesh, blast_origin: Vector3 = Vector3.INF, joined: Array[bool] = []) -> void:
	_link_size = link_size
	_link_mass = link_mass
	_make_room(transforms.size())
	_active.append(self)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = link_mesh
	mm.instance_count = transforms.size()
	_mm_instance = MultiMeshInstance3D.new()
	_mm_instance.name = "Links"
	_mm_instance.multimesh = mm
	_mm_instance.top_level = true
	add_child(_mm_instance)
	_mm_instance.global_transform = Transform3D.IDENTITY
	_buffer.resize(transforms.size() * 12)
	var shape := BoxShape3D.new()
	# Un poco más chico que el paso: los vecinos no se tocan (además no chocan entre sí).
	shape.size = Vector3(link_size.x * 0.9, link_size.y, link_size.z * 0.82)
	for i in transforms.size():
		var body := RigidBody3D.new()
		body.name = "Link%03d" % i
		body.mass = link_mass
		body.collision_layer = LINK_LAYER
		body.collision_mask = LINK_MASK
		body.angular_damp = 0.8
		body.linear_damp = 0.05
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
		body.global_transform = transforms[i]
		var velocity := velocities[i] if i < velocities.size() else Vector3.ZERO
		if blast_origin != Vector3.INF:
			var away := transforms[i].origin - blast_origin
			var reach := clampf(1.0 - away.length() / BLAST_REACH, 0.0, 1.0)
			velocity += away.normalized() * BLAST_SPEED * reach
		body.linear_velocity = velocity
		links.append(body)
	for i in range(transforms.size() - 1):
		if i < joined.size() and not joined[i]:
			continue
		var joint := HingeJoint3D.new()
		joint.name = "Pin%03d" % i
		add_child(joint)
		var a := transforms[i]
		var b := transforms[i + 1]
		# El perno, en el borde entre los dos eslabones; la bisagra gira alrededor de su Z = eje X del eslabón.
		var axis := a.basis.x.normalized()
		var along := (b.origin - a.origin).normalized()
		var up := axis.cross(along).normalized()
		joint.global_transform = Transform3D(Basis(along, up, axis), (a.origin + b.origin) * 0.5)
		joint.node_a = joint.get_path_to(links[i])
		joint.node_b = joint.get_path_to(links[i + 1])
		joints.append(joint)
	_write_buffer()


func _physics_process(delta: float) -> void:
	# Reloj detenido (Engine.time_scale = 0): nada que integrar (y sin dividir por cero).
	if delta <= 0.0:
		return
	if is_settled:
		if rider_count > 0 and is_instance_valid(carrier) and carrier.linear_velocity.length() + carrier.angular_velocity.length() * RIDER_WAKE_LEVER > RIDER_WAKE_SPEED:
			_wake_riders()
		return
	age += delta
	var still := true
	var carrier_ok := is_instance_valid(carrier)
	var carrier_velocity := carrier.linear_velocity if carrier_ok else Vector3.ZERO
	var carrier_spin := carrier.angular_velocity if carrier_ok else Vector3.ZERO
	var carrier_center := carrier.global_position if carrier_ok else Vector3.ZERO
	for body in links:
		if body.sleeping:
			continue
		var relative := body.linear_velocity
		if carrier_ok and _on_carrier(body.global_transform.origin):
			relative -= carrier_velocity + carrier_spin.cross(body.global_position - carrier_center)
		if relative.length() > SETTLE_LINEAR or (body.angular_velocity - (carrier_spin if carrier_ok else Vector3.ZERO)).length() > SETTLE_ANGULAR:
			still = false
			break
	_still_time = _still_time + delta if still else 0.0
	if _still_time >= SETTLE_SECONDS or age >= MAX_ACTIVE_SECONDS:
		freeze()


func _process(_delta: float) -> void:
	if not is_settled:
		_write_buffer()


## Borra cuerpos y bisagras y deja los eslabones dibujados donde quedaron.
func freeze() -> void:
	if is_settled:
		return
	is_settled = true
	final_transforms.clear()
	rider_flags.clear()
	var carrier_ok := is_instance_valid(carrier) and carrier.is_inside_tree()
	var riders: Array[Transform3D] = []
	_rider_joined.clear()
	for i in links.size():
		var body := links[i]
		final_transforms.append(body.global_transform)
		var rides := carrier_ok and _on_carrier(body.global_position)
		rider_flags.append(rides)
		if rides:
			riders.append(carrier.global_transform.affine_inverse() * body.global_transform)
			# Unido al siguiente si el siguiente también va encima y había bisagra entre ellos.
			_rider_joined.append(i + 1 < links.size() and _on_carrier(links[i + 1].global_position) and _has_joint(i))
	_rider_transforms = riders
	rider_count = riders.size()
	_write_buffer()
	if rider_count > 0:
		_riders = MultiMeshInstance3D.new()
		_riders.name = "%sRiders" % name
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mm_instance.multimesh.mesh
		mm.instance_count = rider_count
		for i in rider_count:
			mm.set_instance_transform(i, riders[i])
		_riders.multimesh = mm
		carrier.add_child(_riders)
	for joint in joints:
		joint.queue_free()
	for body in links:
		body.queue_free()
	joints.clear()
	links.clear()
	_active.erase(self)
	settled.emit()


## Transformaciones actuales de los eslabones (mundo): de los cuerpos o, congelados, las finales.
func link_transforms() -> Array[Transform3D]:
	if is_settled:
		return final_transforms
	var result: Array[Transform3D] = []
	for body in links:
		result.append(body.global_transform)
	return result


func _exit_tree() -> void:
	_active.erase(self)
	if is_instance_valid(_riders):
		_riders.queue_free()


## El vehículo arrancó: los eslabones que llevaba encima vuelven a ser cuerpos con física.
func _wake_riders() -> void:
	var world: Array[Transform3D] = []
	var velocities := PackedVector3Array()
	for local in _rider_transforms:
		var t := carrier.global_transform * local
		world.append(t)
		velocities.append(carrier.linear_velocity + carrier.angular_velocity.cross(t.origin - carrier.global_position))
	rider_count = 0
	_rider_transforms.clear()
	if is_instance_valid(_riders):
		_riders.queue_free()
	var woken := LooseTrack.new()
	woken.name = "Woken"
	woken.carrier = carrier
	add_child(woken)
	woken.build(world, velocities, _link_size, _link_mass, _mm_instance.multimesh.mesh, Vector3.INF, _rider_joined.duplicate())


func _has_joint(i: int) -> bool:
	for joint in joints:
		if joint.name == "Pin%03d" % i:
			return true
	return false


## `point` (mundo) está apoyado sobre el vehículo: encima de su plano de suelo y dentro de su planta.
func _on_carrier(point: Vector3) -> bool:
	var local := carrier.global_transform.affine_inverse() * point
	var half_width := carrier.definition.hull_width * 0.5 + 0.2
	var half_length := carrier.definition.hull_length * 0.5 + 0.3
	return local.y > RIDER_HEIGHT - carrier.rig.ground_offset and absf(local.x) < half_width and absf(local.z) < half_length


func _make_room(incoming: int) -> void:
	while not _active.is_empty() and active_link_count() + incoming > MAX_ACTIVE_LINKS:
		_active[0].freeze()


func _write_buffer() -> void:
	var transforms := link_transforms()
	for i in transforms.size():
		var t := transforms[i]
		if is_settled and rider_flags[i]:
			# Va en el MultiMesh del vehículo: aquí se esconde (escala 0).
			t = Transform3D(Basis.from_scale(Vector3.ZERO), t.origin)
		var b := i * 12
		_buffer[b] = t.basis.x.x
		_buffer[b + 1] = t.basis.y.x
		_buffer[b + 2] = t.basis.z.x
		_buffer[b + 3] = t.origin.x
		_buffer[b + 4] = t.basis.x.y
		_buffer[b + 5] = t.basis.y.y
		_buffer[b + 6] = t.basis.z.y
		_buffer[b + 7] = t.origin.y
		_buffer[b + 8] = t.basis.x.z
		_buffer[b + 9] = t.basis.y.z
		_buffer[b + 10] = t.basis.z.z
		_buffer[b + 11] = t.origin.z
	_mm_instance.multimesh.buffer = _buffer
