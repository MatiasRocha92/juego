class_name SoldierPhysics
extends Node
## Física del soldado nuevo (JUG-351): sacudida al recibir un impacto, caída con peso, explosiones y cuerpo congelado al quedar quieto.
## Solo presentación: quién muere o cae abatido lo decide la salud, y llama acá. Los cuerpos físicos existen solo mientras se cae.

signal fell
## El cuerpo quedó quieto y ya no cuesta nada.
signal settled

enum State { STANDING, FALLING, RESTING }

const FLINCH_TIME: Vector2 = Vector2(0.12, 0.18)
const FLINCH_ANGLE: Vector2 = Vector2(7.0, 17.0)
## Impulsos (N·s) entre los que crece la sacudida.
const FLINCH_FORCE: Vector2 = Vector2(20.0, 140.0)
const BLAST_LIFT: float = 0.35
const SETTLE_SECONDS: float = 2.5
const SETTLE_SPEED: float = 0.12
## Pasado este tiempo se congela aunque algo tiemble todavía, si ya casi no se mueve.
const SETTLE_LIMIT: float = 9.0
const SPEED_RANGE: Vector2 = Vector2(0.94, 1.06)
const WEAPON_MASS: Dictionary = {&"rpg7": 7.0, &"rpg7v2": 7.0, &"carl_gustaf": 9.0}
## Largo de la correa: el arma suelta no se aleja más que esto del pecho.
const SLING: float = 0.75
## Pasado el golpe, los giros se frenan de a poco hasta este valor: el cuerpo se asienta en vez de temblar.
const REST_DAMP: float = 5.0
## El cuello es corto y firme: sin esto la cabeza se hamaca sobre la mochila.
const NECK_DAMP: float = 16.0
const MAX_SPEED: float = 22.0
## Segundos que la mano derecha todavía aprieta el arma al caer.
## Caídas que pueden empezar en el mismo paso físico; las demás esperan uno o dos más. Una explosión sobre un pelotón no traba el juego.
const STARTS_PER_STEP: int = 3
const GRIP: Vector2 = Vector2(0.2, 0.55)

var state: State = State.STANDING
## Velocidad con la que venía el soldado; la conserva al caer. La escribe quien lo mueve.
var velocity: Vector3 = Vector3.ZERO

static var _start_step: int = -1
static var _starts: int = 0

var _soldier: SoldierV2
var _simulator: PhysicalBoneSimulator3D
var _bodies: Dictionary = {}
var _weapon: RigidBody3D
var _reaction: Reaction
var _impulses: Array = []
var _still: float = 0.0
var _grip: float = 0.0
var _in_hand: Transform3D
var _time: float = 0.0
var _capsule: CharacterBody3D
var _capsule_layers: Vector2i


func _ready() -> void:
	set_physics_process(false)
	_soldier = get_parent() as SoldierV2
	_soldier.player.speed_scale = randf_range(SPEED_RANGE.x, SPEED_RANGE.y)
	_reaction = Reaction.new()
	_reaction.name = "HitReaction"
	_reaction.owner_physics = self
	_soldier.skeleton.add_child(_reaction)
	_soldier.skeleton.move_child(_reaction, _soldier.skeleton.get_node("PoseBridge").get_index() + 1)


func is_down() -> bool:
	return state != State.STANDING


## Impacto en un hueso (o el más cercano con cuerpo). force: impulso en N·s; una bala, 40 a 120.
func take_hit(hit_bone_name: String, impulse_dir: Vector3, force: float, is_lethal: bool) -> void:
	var push := impulse_dir.normalized() * force
	if is_lethal or is_down():
		_fall()
		_impulses.append([hit_bone_name, push])
		return
	var strength := clampf(inverse_lerp(FLINCH_FORCE.x, FLINCH_FORCE.y, force), 0.0, 1.0)
	var side := 1.0 if hit_bone_name.ends_with("_L") else (-1.0 if hit_bone_name.ends_with("_R") else 0.0)
	_reaction.hit(push.normalized(), side, deg_to_rad(lerpf(FLINCH_ANGLE.x, FLINCH_ANGLE.y, strength)), lerpf(FLINCH_TIME.x, FLINCH_TIME.y, strength))


## Onda expansiva: empuja desde `origin`, menos cuanto más lejos. Quien no cae (`is_lethal` falso) solo se sacude. Devuelve si lo alcanzó.
func apply_explosion(origin: Vector3, force: float, radius: float, is_lethal: bool = true) -> bool:
	var center := bone_position("chest")
	var reach := 1.0 - center.distance_to(origin) / radius
	if reach <= 0.0:
		return false
	if not is_lethal and not is_down():
		take_hit("chest", _blast_direction(origin, center), force * reach, false)
		return true
	_fall()
	for spec: Dictionary in PhysicalSkeleton.BODIES:                             # cada parte según su peso y su propia distancia: las piernas cercanas salen primero
		var bone: String = spec["bone"]
		var at := bone_position(bone)
		var near := maxf(0.0, 1.0 - at.distance_to(origin) / radius)
		_impulses.append([bone, _blast_direction(origin, at) * force * near * float(spec["mass"]) / PhysicalSkeleton.total_mass()])
	return true


static func _blast_direction(origin: Vector3, at: Vector3) -> Vector3:
	var away := at - origin
	away = away.normalized() if away.length() > 0.05 else Vector3.UP
	return (away + Vector3.UP * BLAST_LIFT).normalized()


## Deja el cuerpo como quedó y quita los cuerpos físicos. Otro golpe o explosión lo vuelve a despertar desde esa pose.
func freeze_ragdoll_after_settle(force_now: bool = false) -> void:
	if state != State.FALLING or not (force_now or _still >= SETTLE_SECONDS):
		return
	if _bodies.is_empty():
		_begin()
	var skeleton := _soldier.skeleton
	var to_skeleton := skeleton.global_transform.affine_inverse()
	var poses: Dictionary = {}
	for bone: String in _bodies:
		var body: PhysicalBone3D = _bodies[bone]
		poses[body.get_bone_id()] = to_skeleton * body.global_transform * body.body_offset.affine_inverse()
	poses[skeleton.find_bone("prop_weapon")] = to_skeleton * _weapon.global_transform
	for bone: int in poses:
		skeleton.set_bone_global_pose(bone, poses[bone])
	_clear()
	state = State.RESTING
	settled.emit()


## Vuelve a mandar la animación. Lo llama SoldierV2 al reproducir un clip.
func release() -> void:
	if state == State.STANDING:
		return
	_clear()
	state = State.STANDING
	if _capsule != null:
		_capsule.collision_layer = _capsule_layers.x
		_capsule.collision_mask = _capsule_layers.y
		_capsule = null


## Dónde está un hueso ahora, también mientras cae.
func bone_position(bone: String) -> Vector3:
	if _bodies.has(bone):
		var body: PhysicalBone3D = _bodies[bone]
		return body.global_position
	return _soldier.skeleton.global_transform * _soldier.skeleton.get_bone_global_pose(_soldier.skeleton.find_bone(bone)).origin


func _fall() -> void:
	if state == State.FALLING:
		_still = 0.0
		_time = 0.0
		return
	if state == State.STANDING:
		if velocity != Vector3.ZERO:
			for spec: Dictionary in PhysicalSkeleton.BODIES:
				_impulses.append([spec["bone"], velocity * float(spec["mass"])])
		var above: Node = _soldier.get_parent()
		if above is CharacterBody3D:
			_capsule = above
			_capsule_layers = Vector2i(_capsule.collision_layer, _capsule.collision_mask)
			_capsule.collision_layer = 0
			_capsule.collision_mask = 0
		fell.emit()
	state = State.FALLING
	_still = 0.0
	_time = 0.0
	set_physics_process(true)


## Arma los cuerpos con la pose de este momento.
func _begin() -> void:
	_soldier.halt()
	_reaction.stop()
	var skeleton := _soldier.skeleton
	_simulator = PhysicalSkeleton.build(skeleton, SoldierCatalog.roles()[_soldier.role]["pack"])
	skeleton.move_child(_simulator, skeleton.get_node("PoseBridge").get_index() + 1)
	for body: PhysicalBone3D in _simulator.get_children():
		_bodies[String(body.name).trim_prefix("Physical_")] = body
	_simulator.active = true
	_simulator.physical_bones_start_simulation()
	PhysicalSkeleton.steady_limbs(_simulator)
	_drop_weapon()


## El arma se suelta de las manos y cae con su propio peso, sujeta por la correa.
func _drop_weapon() -> void:
	var skeleton := _soldier.skeleton
	var box := SoldierCatalog.weapon_box(_soldier.weapon)
	var place: Transform3D = box[0]
	_weapon = RigidBody3D.new()
	_weapon.name = "LooseWeapon"
	_weapon.top_level = true
	_weapon.mass = WEAPON_MASS.get(_soldier.weapon, 4.0)
	_weapon.collision_layer = 0
	_weapon.collision_mask = PhysicalSkeleton.WORLD
	_weapon.angular_damp = 1.5
	_weapon.linear_damp = PhysicalSkeleton.LINEAR_DAMP
	_weapon.continuous_cd = true
	_weapon.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	_weapon.center_of_mass = place.origin
	var shape := BoxShape3D.new()
	shape.size = box[1]
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = place
	_weapon.add_child(collider)
	add_child(_weapon)
	_weapon.global_transform = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("prop_weapon"))).orthonormalized()
	_weapon.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_weapon.freeze = true
	_grip = randf_range(GRIP.x, GRIP.y)
	_in_hand = skeleton.get_bone_global_pose(skeleton.find_bone("forearm_R")).orthonormalized().affine_inverse() * skeleton.get_bone_global_pose(skeleton.find_bone("prop_weapon")).orthonormalized()


func _clear() -> void:
	set_physics_process(false)
	_bodies.clear()
	_impulses.clear()
	if _simulator != null:
		_simulator.physical_bones_stop_simulation()
		_soldier.skeleton.remove_child(_simulator)
		_simulator.queue_free()
		_simulator = null
	if _weapon != null:
		_weapon.queue_free()
		_weapon = null


func _physics_process(delta: float) -> void:
	if _bodies.is_empty():
		if _start_step != Engine.get_physics_frames():
			_start_step = Engine.get_physics_frames()
			_starts = 0
		if _starts >= STARTS_PER_STEP:
			return
		_starts += 1
		_begin()
	for item: Array in _impulses:
		(_bodies[_body_for(item[0])] as PhysicalBone3D).apply_central_impulse(item[1])
	var struck := not _impulses.is_empty()
	_impulses.clear()
	_time += delta
	if _weapon.freeze:
		var arm: PhysicalBone3D = _bodies["forearm_R"]
		_weapon.global_transform = (arm.global_transform * arm.body_offset.affine_inverse() * _in_hand).orthonormalized()
		if _time >= _grip:
			_weapon.freeze = false
			_weapon.linear_velocity = arm.linear_velocity
	else:
		_hold_sling()
	var fastest := 0.0
	for bone: String in _bodies:
		var body: PhysicalBone3D = _bodies[bone]
		var speed := body.linear_velocity.length()
		if speed > MAX_SPEED:
			body.linear_velocity *= MAX_SPEED / speed
		if body.has_meta(&"axis"):
			PhysicalSkeleton.hold_hinge(body)
		body.angular_damp = lerpf(PhysicalSkeleton.ANGULAR_DAMP, NECK_DAMP if bone == "head" else REST_DAMP, smoothstep(1.2, 3.0, _time))
		fastest = maxf(fastest, speed)
	fastest = maxf(fastest, _weapon.linear_velocity.length())
	_still = _still + delta if fastest < SETTLE_SPEED and not struck else 0.0
	freeze_ragdoll_after_settle(_time > SETTLE_LIMIT and fastest < 0.6)


func _hold_sling() -> void:
	var chest: PhysicalBone3D = _bodies["chest"]
	var center := _weapon.global_transform * _weapon.center_of_mass
	var line := center - chest.global_position
	line.y = 0.0                                                                 # tira de costado: nunca la deja colgada en el aire
	var far := line.length() - SLING
	if far <= 0.0:
		return
	var out := line.normalized()
	var leaving := (_weapon.linear_velocity - chest.linear_velocity).dot(out)
	var wanted := -minf(far * 8.0, 4.0)
	if leaving > wanted:
		_weapon.linear_velocity += out * (wanted - leaving)


func _body_for(bone: String) -> String:
	var skeleton := _soldier.skeleton
	var id := skeleton.find_bone(bone)
	while id >= 0:
		var name := String(skeleton.get_bone_name(id))
		if _bodies.has(name):
			return name
		id = skeleton.get_bone_parent(id)
	return "pelvis"


## Se suma a la animación: tuerce el torso un instante al recibir un impacto y, mientras cae, lleva el arma suelta.
class Reaction extends SkeletonModifier3D:
	var owner_physics: SoldierPhysics
	var _push: Vector3
	var _side: float
	var _angle: float
	var _length: float
	var _elapsed: float = INF

	func _ready() -> void:
		set_process(false)

	func hit(push: Vector3, side: float, angle: float, length: float) -> void:
		_push = push
		_side = side
		_angle = angle
		_length = length
		_elapsed = 0.0
		set_process(true)

	func stop() -> void:
		_elapsed = INF
		set_process(false)

	func amount() -> float:                                                      # sube rápido y vuelve más despacio
		var t := _elapsed / _length
		return smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.3, 1.0, t)) if t < 1.0 else 0.0

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _length:
			set_process(false)

	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		if owner_physics._weapon != null:
			skeleton.set_bone_global_pose(skeleton.find_bone("prop_weapon"), skeleton.global_transform.affine_inverse() * owner_physics._weapon.global_transform)
			return
		var now := amount()
		if now <= 0.0:
			return
		var push := skeleton.global_basis.inverse() * _push
		var axis := Vector3.UP.cross(push)
		if axis.length() < 0.05:
			axis = Vector3.RIGHT
		for part: Array in [["spine_01", 0.35], ["chest", 0.45], ["head", 0.4]]:
			var bone := skeleton.find_bone(part[0])
			var pose := skeleton.get_bone_global_pose(bone)
			var turn := Basis(axis.normalized(), _angle * now * float(part[1])) * Basis(Vector3.UP, -_side * signf(push.z) * _angle * now * 0.5 * float(part[1]))
			skeleton.set_bone_global_pose(bone, Transform3D(turn * pose.basis, pose.origin))
