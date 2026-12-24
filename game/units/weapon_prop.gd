class_name WeaponProp
extends RigidBody3D

## Fusil del soldado como objeto propio (D111). Solo presentación: el arma de la simulación
## es WeaponComponent; este cuerpo no tapa vistas, balas ni rutas (capa 0) y choca solo con
## el mundo (máscara 1). Lo maneja únicamente su SoldierVisual.
## - HELD: en la mano, siguiendo un nodo de montaje (el hueso `Weapon`) con RemoteTransform3D.
## - LOOSE: suelto, con la física de Jolt (cae, rebota y queda en reposo).
## - CARRIED: colgado en la espalda de otro soldado; sigue cada frame la transformación que
##   da quien lo lleva.
## - GRABBED (D112): la mano lo tomó donde estaba; sigue al montaje con la diferencia que
##   había al tomarlo, que se reduce a cero en `_slide_seconds` (lo lleva a la posición de la
##   mano). Antes de que la mano llegue, sigue LOOSE y quieto en el suelo.

enum State { HELD, LOOSE, CARRIED, GRABBED }

const MASS_KG: float = 3.5
const WORLD_LAYER_MASK: int = 1
## Altura desde la que se deja caer al apoyarlo en el suelo.
const SET_DOWN_HEIGHT: float = 0.25
## Por debajo de esta velocidad (m/s) se considera en reposo.
const REST_SPEED: float = 0.05
## Al tomarlo (GRABBED), lo más deprisa que gira hacia la mano (°/s). Si cayó del otro lado,
## tiene que dar casi media vuelta: el traspaso dura lo necesario para no pasar de esto.
## La mano también gira en la animación: el total no debe pasar de ~10° por fotograma.
const MAX_GRAB_DEGREES_PER_SECOND: float = 200.0
## Forma de colisión (m): radio del cuerpo del fusil; cargador y empuñadura, bajo el cajón
## de mecanismos, a MAGAZINE_Z del centro (hacia la culata).
const BODY_RADIUS: float = 0.05
const MAGAZINE_SIZE: Vector3 = Vector3(0.07, 0.15, 0.2)
const MAGAZINE_Z: float = -0.1
## Pieza del modelo exportado por `tools/build_soldiers.py` que hace de boca del cañón.
const MUZZLE_MESH: String = "Muzzle"
## ART-011: pieza del cargador, que sale del arma en la recarga (sigue al hueso `Magazine`).
const MAGAZINE_MESH: String = "Magazine"

var state: State = State.LOOSE
## Centro de la caja del fusil en las coordenadas del modelo en reposo: el origen del cuerpo.
var rest_center: Vector3 = Vector3.ZERO
var _remote: RemoteTransform3D
## Quien lo lleva colgado (CARRIED): devuelve la transformación global del fusil.
var _carrier: Callable
var _slide_target: Node3D
var _slide_from: Transform3D
var _slide_seconds: float = 0.0
var _slide_time: float = 0.0
## GRABBED: dónde estaba respecto al montaje cuando la mano lo tomó.
var grab_offset: Transform3D = Transform3D.IDENTITY
## JUG-067: tomado sin seguir el giro de la mano (`grab(..., false)`): dónde estaba (en el mundo) y
## dónde estaba el montaje entonces; sólo sigue lo que la mano se desplaza.
var _grab_follows_turn: bool = true
var _grab_world: Transform3D = Transform3D.IDENTITY
var _grab_mount_origin: Vector3 = Vector3.ZERO
## Boca del cañón respecto al origen del cuerpo.
var muzzle_local: Vector3 = Vector3.ZERO
## ART-011: el cargador, su transformación en su sitio y la de su padre respecto al cuerpo.
var _magazine: Node3D
var _magazine_rest: Transform3D = Transform3D.IDENTITY
var _magazine_parent: Transform3D = Transform3D.IDENTITY
## Revisión de presentación: permite invalidar el cache al soltar/recolocar el cargador.
var magazine_revision: int = 0
var _magazine_offset: Transform3D = Transform3D.IDENTITY
var _magazine_offset_valid: bool = false


## Instancia el modelo con su centro en el origen del cuerpo y una caja de colisión que lo
## envuelve. Llamar antes de añadirlo al árbol.
func setup(model_scene: PackedScene) -> void:
	name = "WeaponProp"
	top_level = true
	collision_layer = 0
	collision_mask = WORLD_LAYER_MASK
	mass = MASS_KG
	continuous_cd = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	var model := model_scene.instantiate() as Node3D
	var box := _model_aabb(model)
	rest_center = box.get_center()
	model.position = -rest_center
	# La boca: el extremo delantero (+Z) de la pieza «Muzzle»; sin ella, el del fusil.
	var muzzle := model.find_child(MUZZLE_MESH, true, false) as MeshInstance3D
	var tip := _mesh_box(model, muzzle) if muzzle != null else box
	muzzle_local = Vector3(tip.get_center().x, tip.get_center().y, tip.end.z) - rest_center
	add_child(model)
	_magazine = model.find_child(MAGAZINE_MESH, true, false) as Node3D
	if _magazine != null:
		_magazine_rest = _magazine.transform
		_magazine_parent = model.transform * _to_root(model, _magazine.get_parent())
	# Una cápsula a lo largo del cañón (los extremos redondeados no lo dejan de pie) y una
	# caja para el cargador y la empuñadura, que sobresalen por debajo.
	var body := CapsuleShape3D.new()
	body.radius = BODY_RADIUS
	body.height = box.size.z
	var body_collision := CollisionShape3D.new()
	body_collision.name = "BodyShape"
	body_collision.shape = body
	body_collision.rotation.x = PI * 0.5
	add_child(body_collision)
	var magazine := BoxShape3D.new()
	magazine.size = MAGAZINE_SIZE
	var magazine_collision := CollisionShape3D.new()
	magazine_collision.name = "MagazineShape"
	magazine_collision.shape = magazine
	magazine_collision.position = Vector3(0.0, box.position.y - rest_center.y + MAGAZINE_SIZE.y * 0.5, MAGAZINE_Z)
	add_child(magazine_collision)


## En la mano: sigue a `mount` (su transformación es la del fusil).
func hold(mount: Node3D) -> void:
	_release()
	freeze = true
	state = State.HELD
	_remote = RemoteTransform3D.new()
	_remote.name = "WeaponPropRemote"
	mount.add_child(_remote)
	_remote.remote_path = _remote.get_path_to(self)
	_remote.force_update_cache()
	global_transform = mount.global_transform.orthonormalized()


## Se suelta donde está y cae con física, con la velocidad dada.
func drop(linear: Vector3 = Vector3.ZERO, angular: Vector3 = Vector3.ZERO) -> void:
	_release()
	global_transform = _proper(global_transform)
	state = State.LOOSE
	freeze = false
	linear_velocity = linear
	angular_velocity = angular
	sleeping = false


## Colgado de otro soldado: `carrier` devuelve cada frame la transformación global del fusil.
## Llega deslizándose desde donde está.
func carry(carrier: Callable, seconds: float = 0.4) -> void:
	_release()
	freeze = true
	_carrier = carrier
	_slide_from = global_transform
	_slide_seconds = seconds
	_slide_time = 0.0
	state = State.CARRIED


## Lo deja en el suelo en `point`, tumbado de lado con el cañón hacia `forward`.
func set_down(point: Vector3, forward: Vector3) -> void:
	var z := GroundMath.flat(forward).normalized()
	if z.length() < 0.5:
		z = Vector3.FORWARD
	var y := Vector3.UP.cross(z).normalized()
	global_transform = Transform3D(Basis(y.cross(z), y, z), point + Vector3.UP * SET_DOWN_HEIGHT)
	drop()


## La mano lo toma donde está (D112): desde ahora va con ella, y en `seconds` pasa de la
## posición en que estaba a la de la mano en la animación; más, si tiene que girar mucho
## (MAX_GRAB_DEGREES_PER_SECOND; el paso más rápido del suavizado es 1,5 veces el medio).
## JUG-067: `follows_turn` false (tomado lejos del montaje, tumbado): mientras pasa no gira con el
## montaje (lejos de él, giraría como una palanca y subiría por el aire); sólo se desplaza con él.
func grab(mount: Node3D, seconds: float, follows_turn: bool = true) -> void:
	_release()
	freeze = true
	_slide_target = mount
	grab_offset = mount.global_transform.orthonormalized().affine_inverse() * global_transform
	_grab_follows_turn = follows_turn
	_grab_world = global_transform.orthonormalized()
	_grab_mount_origin = mount.global_position
	# El giro más corto (la interpolación va por él): de 0 a 180°.
	var turn := rad_to_deg(grab_offset.basis.get_rotation_quaternion().get_angle())
	turn = minf(turn, 360.0 - turn)
	_slide_seconds = maxf(seconds, 1.5 * turn / MAX_GRAB_DEGREES_PER_SECOND)
	_slide_time = 0.0
	state = State.GRABBED


## ART-011: el cargador movido `offset` (en las coordenadas del cuerpo) desde su sitio; lo
## pone SoldierVisual cada fotograma mientras está en la mano (la recarga lo saca).
func set_magazine_offset(offset: Transform3D) -> void:
	if _magazine != null:
		if _magazine_offset_valid and offset == _magazine_offset:
			return
		_magazine.transform = _magazine_parent.affine_inverse() * offset * _magazine_parent * _magazine_rest
		_magazine_offset = offset
		_magazine_offset_valid = true
		magazine_revision += 1


## Dónde está ahora el centro del cargador (pruebas).
func magazine_position() -> Vector3:
	if _magazine is MeshInstance3D:
		return _magazine.global_transform * (_magazine as MeshInstance3D).get_aabb().get_center()
	return _magazine.global_position if _magazine != null else global_position


func has_magazine() -> bool:
	return _magazine != null


## Boca del cañón tal como se ve (de ahí sale la trazadora del disparo).
func muzzle_point() -> Vector3:
	return global_transform * muzzle_local


func is_held() -> bool:
	return state == State.HELD


func is_loose() -> bool:
	return state == State.LOOSE


func is_carried() -> bool:
	return state == State.CARRIED


## Suelto y quieto (o dormido).
func is_resting() -> bool:
	return state == State.LOOSE and (sleeping or linear_velocity.length() < REST_SPEED)


func _process(delta: float) -> void:
	match state:
		State.HELD:
			# Si el montaje desapareció (el modelo se liberó), queda suelto.
			if not is_instance_valid(_remote) or not _remote.is_inside_tree():
				drop()
		State.CARRIED:
			if not _carrier.is_valid():
				drop()
				return
			var target: Transform3D = _carrier.call()
			_slide_time += delta
			global_transform = _blend(target, _slide_time)
		State.GRABBED:
			if not is_instance_valid(_slide_target) or not _slide_target.is_inside_tree():
				drop()
				return
			_slide_time += delta
			if _slide_time >= _slide_seconds:
				hold(_slide_target)
				return
			var weight := smoothstep(0.0, 1.0, _slide_time / _slide_seconds)
			global_transform = _grab_blend(_slide_target.global_transform.orthonormalized(), weight)


## JUG-067: de donde lo tomó la mano (`grab_offset`, que va con ella) a su sitio en el montaje.
## El giro va primero de plano (el cañón gira alrededor de la vertical) y el resto, a la vez: un
## fusil tumbado del revés no pasa por la vertical, de punta en el aire.
func _grab_blend(mount: Transform3D, weight: float) -> Transform3D:
	var start := mount * grab_offset
	var origin := mount * grab_offset.origin.lerp(Vector3.ZERO, weight)
	if not _grab_follows_turn:
		start = Transform3D(_grab_world.basis, _grab_world.origin + mount.origin - _grab_mount_origin)
		origin = start.origin.lerp(mount.origin, weight)
	var from := start.basis.get_rotation_quaternion()
	var to := mount.basis.get_rotation_quaternion()
	var barrel_from := GroundMath.flat(start.basis * muzzle_local)
	var barrel_to := GroundMath.flat(mount.basis * muzzle_local)
	var yaw := 0.0
	if barrel_from.length() > 0.05 and barrel_to.length() > 0.05:
		yaw = barrel_from.signed_angle_to(barrel_to, Vector3.UP)
	var turned := Quaternion(Vector3.UP, yaw) * from
	# El resto, en las coordenadas del fusil (sobre todo, girar sobre el cañón): no lo levanta.
	var rest := turned.inverse() * to
	var rotation := Quaternion(Vector3.UP, yaw * weight) * from * Quaternion.IDENTITY.slerp(rest, weight)
	return Transform3D(Basis(rotation.normalized()), origin)


func _blend(target: Transform3D, time: float) -> Transform3D:
	if _slide_seconds <= 0.0 or time >= _slide_seconds:
		return target
	var weight := smoothstep(0.0, 1.0, time / _slide_seconds)
	return _slide_from.interpolate_with(target, weight)


func _release() -> void:
	# Fuera de la mano el cargador está siempre puesto.
	set_magazine_offset(Transform3D.IDENTITY)
	if is_instance_valid(_remote):
		_remote.remote_path = NodePath()
		_remote.queue_free()
	_remote = null
	_carrier = Callable()
	_slide_target = null


## Sin escala ni reflejo (el modelo tendido puede ir espejado): un cuerpo físico no los admite.
static func _proper(transform: Transform3D) -> Transform3D:
	var basis := transform.basis.orthonormalized()
	if basis.determinant() < 0.0:
		basis.x = -basis.x
	return Transform3D(basis, transform.origin)


## Caja de todas las mallas del modelo, en las coordenadas de su raíz (sin estar en el árbol).
static func _model_aabb(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := _mesh_box(model, node as MeshInstance3D)
		box = part if first else box.merge(part)
		first = false
	return box


## Caja de una malla en las coordenadas de la raíz del modelo.
static func _mesh_box(model: Node3D, mesh: MeshInstance3D) -> AABB:
	return _to_root(model, mesh) * mesh.get_aabb()


## Transformación de `node` a la raíz del modelo (identidad para la raíz).
static func _to_root(model: Node3D, node: Node) -> Transform3D:
	var to_root := Transform3D.IDENTITY
	var current: Node = node
	while current != model and current is Node3D:
		to_root = (current as Node3D).transform * to_root
		current = current.get_parent()
	return to_root
