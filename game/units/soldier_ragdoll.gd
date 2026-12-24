class_name SoldierRagdoll
extends RefCounted

## Cuerpos físicos de presentación. No participan en salud, selección ni balística.
## Se crean al morir para no simular articulaciones de soldados vivos.
## JUG-048 (D232, pedido del usuario): también al caer abatido o crítico, y siguen todo el tiempo
## que está tendido, también mientras lo arrastran: el cuerpo se adapta al terreno. Quien lo
## mueve (SoldierVisual) solo tira con `pull` de un cuerpo hacia un punto; la posición lógica
## del soldado la siguen escribiendo Soldier y DragRelation. Al levantarse se funde a la
## animación (`influence`) y se quita (`stop`).
## JUG-049 (D233, pedido del usuario: «sensación de peso real… giros reales»):
## - Los cuerpos salen de los propios huesos: cada miembro va del hueso a su hijo, como en el
##   modelo (antes, las medidas a mano tenían la izquierda y la derecha cambiadas desde D113 y
##   las articulaciones tiraban de cada miembro a través del cuerpo: el «bollito»).
## - Articulaciones de seis ejes con límites del cuerpo humano, medidos desde la pose de reposo
##   (de pie, fusil al frente), no desde la pose en que cayó: Godot arma la articulación con
##   los cuerpos donde están, así que se arman en la pose de reposo y después se colocan en la
##   actual. Rodillas y codos solo se doblan hacia su lado.
## - Masas de un soldado con equipo (unos 83 kg), amortiguación de miembros pesados y choques
##   entre los miembros y el tronco (capa RAGDOLL_LAYER).

## Cada cuerpo: hueso; hasta dónde llega (`to`: hueso hijo, o `length` m por su eje Y); forma
## (capsule: `radius`; box: `size`, con `center` en el eje si no es el punto medio); masa (kg);
## y la articulación con su padre: hacia dónde se dobla (`toward`, en el modelo: +Z delante,
## +Y arriba), flexión `flex` [mín, máx], giro sobre el propio eje `twist` y apertura lateral
## `side` (grados, desde la pose de reposo). `bend_from`: el codo y la rodilla, que en reposo
## ya están algo doblados: la flexión se mide desde el miembro estirado.
const BODIES: Array[Dictionary] = [
	{"bone": "Hips", "to": "Spine", "shape": "box", "size": Vector3(.32, .22, .22), "center": 0.05, "mass": 14.0},
	{"bone": "Spine", "to": "Chest", "shape": "box", "size": Vector3(.28, .21, .20), "mass": 10.0,
		"toward": Vector3.BACK, "flex": Vector2(-25, 45), "twist": 20.0, "side": 20.0},
	{"bone": "Chest", "to": "Neck", "shape": "box", "size": Vector3(.36, .20, .24), "mass": 16.0,
		"toward": Vector3.BACK, "flex": Vector2(-15, 30), "twist": 20.0, "side": 15.0},
	{"bone": "Head", "length": 0.2, "shape": "ball", "radius": .11, "mass": 5.0,
		"toward": Vector3.BACK, "flex": Vector2(-40, 50), "twist": 60.0, "side": 30.0},
	{"bone": "LegUpper.L", "to": "LegLower.L", "shape": "capsule", "radius": .085, "mass": 9.0,
		"toward": Vector3.BACK, "flex": Vector2(-20, 110), "twist": 30.0, "side": 35.0},
	{"bone": "LegLower.L", "to": "Foot.L", "shape": "capsule", "radius": .065, "mass": 4.5,
		"toward": Vector3.FORWARD, "flex": Vector2(0, 140), "twist": 3.0, "side": 2.0, "bend_from": true},
	{"bone": "Foot.L", "length": 0.2, "shape": "box", "size": Vector3(.09, .22, .07), "mass": 1.2,
		"toward": Vector3.UP, "flex": Vector2(-30, 25), "twist": 10.0, "side": 15.0},
	{"bone": "LegUpper.R", "to": "LegLower.R", "shape": "capsule", "radius": .085, "mass": 9.0,
		"toward": Vector3.BACK, "flex": Vector2(-20, 110), "twist": 30.0, "side": 35.0},
	{"bone": "LegLower.R", "to": "Foot.R", "shape": "capsule", "radius": .065, "mass": 4.5,
		"toward": Vector3.FORWARD, "flex": Vector2(0, 140), "twist": 3.0, "side": 2.0, "bend_from": true},
	{"bone": "Foot.R", "length": 0.2, "shape": "box", "size": Vector3(.09, .22, .07), "mass": 1.2,
		"toward": Vector3.UP, "flex": Vector2(-30, 25), "twist": 10.0, "side": 15.0},
	{"bone": "ArmUpper.L", "to": "ArmLower.L", "shape": "capsule", "radius": .06, "mass": 2.5,
		"toward": Vector3.BACK, "flex": Vector2(-100, 100), "twist": 50.0, "side": 80.0},
	{"bone": "ArmLower.L", "to": "Hand.L", "shape": "capsule", "radius": .05, "extend": 0.08, "mass": 1.8,
		"toward": Vector3.ZERO, "flex": Vector2(0, 150), "twist": 50.0, "side": 3.0, "bend_from": true},
	{"bone": "ArmUpper.R", "to": "ArmLower.R", "shape": "capsule", "radius": .06, "mass": 2.5,
		"toward": Vector3.BACK, "flex": Vector2(-100, 100), "twist": 50.0, "side": 80.0},
	{"bone": "ArmLower.R", "to": "Hand.R", "shape": "capsule", "radius": .05, "extend": 0.08, "mass": 1.8,
		"toward": Vector3.ZERO, "flex": Vector2(0, 150), "twist": 50.0, "side": 3.0, "bend_from": true},
]
## JUG-048: el brazo que hace la seña de «ayuda» (`call_help`): mientras la hace, sin cuerpo
## físico, sigue la animación desde el pecho del ragdoll.
const HELP_ARM: Array[String] = ["ArmUpper.R", "ArmLower.R"]
## JUG-048: `pull` no da en un paso un impulso de más que esto por kg de todo el cuerpo (m/s).
const MAX_PULL_SPEED_STEP: float = 0.6
## JUG-049: capa propia (la 3): los miembros chocan entre sí y con el escenario, pero ni las
## balas, ni la vista, ni los soldados (capas 1 y 2) los notan.
const RAGDOLL_LAYER: int = 4
const WORLD_LAYER: int = 1
## JUG-049: amortiguación del aire (poca) y de los giros (miembros pesados, sin aletear).
const LINEAR_DAMP: float = 0.1
const ANGULAR_DAMP: float = 2.5
const FRICTION: float = 0.9
## JUG-049: pares que en reposo se tocan y no deben empujarse al empezar (el brazo pegado al
## costado del tronco).
const NO_COLLIDE: Array = [["ArmUpper.L", "Spine"], ["ArmUpper.R", "Spine"]]

var simulator: PhysicalBoneSimulator3D
var hips: PhysicalBone3D
var chest: PhysicalBone3D
## Masa de todos los cuerpos (kg).
var total_mass: float = 0.0
var _skeleton: Skeleton3D
## hueso → PhysicalBone3D.
var _bodies: Dictionary = {}
## JUG-066 (D250): huesos sin cuerpo (el miembro fue arrancado): no se crean ni se vuelven a crear.
var _missing: Dictionary = {}


## JUG-066: quita los cuerpos de `bones` (miembro arrancado), también con el ragdoll en marcha.
func remove_bodies(bones: Array[String]) -> void:
	for bone in bones:
		_missing[bone] = true
		var body: PhysicalBone3D = _bodies.get(bone)
		if body != null:
			total_mass -= body.mass
			_bodies.erase(bone)
			body.queue_free()


## `impulse` a la cadera y, JUG-049, `chest_impulse` al pecho (al desplomarse, para que el
## tronco caiga hacia un lado en vez de quedar sentado sobre los talones).
func start(skeleton: Skeleton3D, impulse: Vector3, chest_impulse: Vector3 = Vector3.ZERO) -> bool:
	# JUG-226: un soldado sentado dentro de un vehículo está desactivado (fuera del espacio físico): sin ragdoll.
	if skeleton == null or not skeleton.is_inside_tree() or not skeleton.can_process():
		return false
	_skeleton = skeleton
	simulator = PhysicalBoneSimulator3D.new()
	simulator.name = "DeathRagdoll"
	skeleton.add_child(simulator)
	var added: Array[PhysicalBone3D] = []
	for spec in BODIES:
		var body := _add(spec)
		if body != null:
			added.append(body)
	hips = _bodies.get("Hips")
	chest = _bodies.get("Chest")
	if hips == null or hips.get_bone_id() < 0:
		simulator.queue_free()
		simulator = null
		return false
	# Las articulaciones, armadas con el cuerpo en la pose de reposo; después, a la pose actual.
	for body in added:
		body.global_transform = skeleton.global_transform * _rest_body(body)
	for body in added:
		_build_joint(body, skeleton.global_transform)
	for body in added:
		body.global_transform = skeleton.global_transform * skeleton.get_bone_global_pose(body.get_bone_id()) * body.body_offset
	_add_exceptions()
	simulator.active = true
	simulator.physical_bones_start_simulation()
	hips.apply_central_impulse(impulse)
	if chest != null:
		chest.apply_central_impulse(chest_impulse)
	return simulator.is_simulating_physics()


## JUG-053 (D237): impulso en `point` (mundo) al cuerpo físico más cercano, con su brazo de
## palanca: un impacto de lado lo hace girar, uno de frente lo echa atrás.
func push_at(point: Vector3, impulse: Vector3) -> void:
	var nearest: PhysicalBone3D = null
	for body: PhysicalBone3D in _bodies.values():
		if nearest == null or body.global_position.distance_to(point) < nearest.global_position.distance_to(point):
			nearest = body
	if nearest != null:
		nearest.apply_impulse(impulse, point - nearest.global_position)


func is_running() -> bool:
	return simulator != null and is_instance_valid(simulator) and simulator.is_simulating_physics()


## JUG-048: quita el ragdoll (al terminar de levantarse).
func stop() -> void:
	if simulator != null and is_instance_valid(simulator):
		simulator.physical_bones_stop_simulation()
		simulator.queue_free()
	simulator = null
	hips = null
	chest = null
	_bodies.clear()
	total_mass = 0.0


## JUG-048: cuánto manda el ragdoll sobre la animación (1 del todo, 0 nada).
func set_influence(value: float) -> void:
	if simulator != null:
		simulator.influence = clampf(value, 0.0, 1.0)


func get_influence() -> float:
	return simulator.influence if simulator != null else 0.0


## JUG-048: con `free`, el brazo de la seña sin cuerpo físico (sigue la animación); sin él, otra
## vez con cuerpo, desde donde lo dejó la animación respecto al pecho.
func free_help_arm(free: bool) -> void:
	if simulator == null:
		return
	if free:
		for bone in HELP_ARM:
			var body: PhysicalBone3D = _bodies.get(bone)
			if body != null:
				total_mass -= body.mass
				_bodies.erase(bone)
				body.queue_free()
		return
	if chest == null:
		return
	var added: Array[PhysicalBone3D] = []
	for spec in BODIES:
		if HELP_ARM.has(spec["bone"]) and not _bodies.has(spec["bone"]):
			var body := _add(spec)
			if body != null:
				added.append(body)
	if added.is_empty():
		return
	# JUG-049: el esqueleto «virtual» que pone el pecho del ragdoll donde está: con él, el brazo
	# en reposo (para armar la articulación) y después como lo tiene la animación.
	var at_rest := chest.global_transform * _rest_body(chest).affine_inverse()
	var chest_pose := _skeleton.get_bone_global_pose(chest.get_bone_id()) * chest.body_offset
	var posed := chest.global_transform * chest_pose.affine_inverse()
	for body in added:
		body.global_transform = at_rest * _rest_body(body)
	for body in added:
		_build_joint(body, at_rest)
	var names: Array[StringName] = []
	for body in added:
		body.global_transform = posed * _skeleton.get_bone_global_pose(body.get_bone_id()) * body.body_offset
		names.append(body.bone_name)
	_add_exceptions()
	simulator.physical_bones_start_simulation(names)


func has_help_arm_free() -> bool:
	return simulator != null and not _bodies.has(HELP_ARM[0])


## JUG-048: tira de `body` hacia `target` como un resorte amortiguado (`stiffness` 1/s²,
## `damping` 1/s) que mueve todo el cuerpo (`total_mass`), con la velocidad del punto
## `target_velocity`. Solo en el paso físico.
func pull(body: PhysicalBone3D, target: Vector3, target_velocity: Vector3, stiffness: float, damping: float,
		delta: float) -> void:
	if body == null or not is_instance_valid(body):
		return
	var change := ((target - body.global_position) * stiffness + (target_velocity - body.linear_velocity) * damping) * delta
	change = change.limit_length(MAX_PULL_SPEED_STEP)
	body.apply_central_impulse(change * total_mass)


## JUG-049: dónde está `body` en la pose de reposo (en el espacio del esqueleto).
func _rest_body(body: PhysicalBone3D) -> Transform3D:
	return _skeleton.get_bone_global_rest(body.get_bone_id()) * body.body_offset


func _spec(bone: String) -> Dictionary:
	for spec in BODIES:
		if spec["bone"] == bone:
			return spec
	return {}


## JUG-049: el cuerpo de `spec`, a lo largo de su hueso (su eje Y local hacia el hijo).
func _add(spec: Dictionary) -> PhysicalBone3D:
	var id := _skeleton.find_bone(spec["bone"])
	if id < 0 or _missing.has(spec["bone"]):
		return null
	var rest := _skeleton.get_bone_global_rest(id)
	# Hasta dónde llega el miembro, en el espacio del hueso.
	var reach := Vector3(0, spec.get("length", 0.2), 0)
	if spec.has("to"):
		var child := _skeleton.find_bone(spec["to"])
		if child >= 0:
			reach = rest.affine_inverse() * _skeleton.get_bone_global_rest(child).origin
	var length := reach.length()
	var axis := reach / length if length > 0.001 else Vector3.UP
	var basis := Basis(Quaternion(Vector3.UP, axis)) if not axis.is_equal_approx(Vector3.UP) else Basis.IDENTITY
	var extend: float = spec.get("extend", 0.0)
	var along: float = spec.get("center", (length + extend) * 0.5)
	var shape: Shape3D
	match spec["shape"]:
		"box":
			var box := BoxShape3D.new()
			box.size = spec["size"]
			shape = box
		"ball":
			var ball := SphereShape3D.new()
			ball.radius = spec["radius"]
			shape = ball
			along = ball.radius * 0.8
		_:
			var capsule := CapsuleShape3D.new()
			capsule.radius = spec["radius"]
			capsule.height = maxf(length + extend, capsule.radius * 2.0 + 0.01)
			shape = capsule
	var body := PhysicalBone3D.new()
	body.name = "Physical_%s" % spec["bone"]
	body.bone_name = spec["bone"]
	body.mass = spec["mass"]
	body.friction = FRICTION
	body.bounce = 0.0
	body.linear_damp = LINEAR_DAMP
	body.angular_damp = ANGULAR_DAMP
	body.collision_layer = RAGDOLL_LAYER
	body.collision_mask = WORLD_LAYER | RAGDOLL_LAYER
	body.body_offset = Transform3D(basis, axis * along)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	simulator.add_child(body)
	_bodies[spec["bone"]] = body
	total_mass += body.mass
	return body


## JUG-049: la articulación de `body` con su padre, de seis ejes. Con el cuerpo en reposo, su
## marco va en el hueso: X, el eje en que se dobla (girar +X lo lleva hacia `toward`); Y, a lo
## largo del miembro; Z, el que abre de lado. `reference`: dónde está el esqueleto en reposo
## (el padre ya está ahí).
func _build_joint(body: PhysicalBone3D, reference: Transform3D) -> void:
	var spec := _spec(String(body.bone_name))
	if not spec.has("flex"):
		body.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		return
	var id := body.get_bone_id()
	var rest := _skeleton.get_bone_global_rest(id)
	var direction := (_rest_body(body).basis * Vector3.UP).normalized()
	var flex: Vector2 = spec["flex"]
	var toward: Vector3 = spec["toward"]
	if spec.get("bend_from", false):
		# Codo y rodilla: se doblan alejándose del miembro de arriba, que ya están algo doblados.
		var parent := _skeleton.get_bone_parent(id)
		var upper := (rest.origin - _skeleton.get_bone_global_rest(parent).origin).normalized()
		var bent := direction - upper * direction.dot(upper)
		var already := rad_to_deg(upper.angle_to(direction))
		if toward != Vector3.ZERO and bent.dot(toward) < 0.0:
			# Doblado al revés en reposo: la flexión sigue siendo hacia `toward`.
			already = -already
			bent = -bent
		if bent.length() < 0.02:
			bent = toward - upper * toward.dot(upper)
			already = 0.0
		toward = bent.normalized()
		flex -= Vector2(already, already)
	# Medido: con Jolt, girar +X lleva el miembro hacia `toward` con el eje así (al revés que la
	# regla de la mano derecha sobre direction × toward).
	var x := (toward - direction * toward.dot(direction)).cross(direction)
	if x.length() < 0.01:
		x = direction.cross(Vector3.RIGHT if absf(direction.x) < 0.9 else Vector3.BACK)
	x = x.normalized()
	var frame := Transform3D(Basis(x, direction, x.cross(direction)).orthonormalized(), rest.origin)
	body.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
	# (Sin tocar `joint_rotation` después: reescribe el giro del marco.)
	body.joint_offset = _rest_body(body).affine_inverse() * frame
	# Cambiar el marco lo vuelve a poner en la pose actual: otra vez en reposo antes de armarla.
	body.global_transform = reference * _rest_body(body)
	body.joint_type = PhysicalBone3D.JOINT_TYPE_6DOF
	var twist: float = spec["twist"]
	var side: float = spec["side"]
	_limit(body, "x", flex.x, flex.y)
	_limit(body, "y", -twist, twist)
	_limit(body, "z", -side, side)


func _limit(body: PhysicalBone3D, axis: String, lower: float, upper: float) -> void:
	body.set("joint_constraints/%s/angular_limit_enabled" % axis, true)
	body.set("joint_constraints/%s/angular_limit_lower" % axis, lower)
	body.set("joint_constraints/%s/angular_limit_upper" % axis, upper)


func _add_exceptions() -> void:
	for pair: Array in NO_COLLIDE:
		var a: PhysicalBone3D = _bodies.get(pair[0])
		var b: PhysicalBone3D = _bodies.get(pair[1])
		if a != null and b != null:
			a.add_collision_exception_with(b)
