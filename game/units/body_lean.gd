class_name BodyLean
extends SkeletonModifier3D

## JUG-034 (F2-6, plan §4.3): inclinación del cuerpo con la aceleración real. Al arrancar se
## echa hacia delante, al frenar (la frenada de la inercia, D169/D171) hacia atrás y en las
## curvas hacia dentro: después de la animación, la columna y el pecho se inclinan hacia donde
## acelera, DEGREES_PER_ACCEL grados por m/s², hasta MAX_PITCH_DEGREES de frente y
## MAX_ROLL_DEGREES de lado. Las piernas no se tocan (FootPlant va después).
## Apuntando, el pecho deshace la inclinación de la columna: el pecho, los brazos y el fusil no
## giran y el cañón sigue sobre la línea de tiro (AimPose va después y no gira el fusil).
## Solo presentación: la simulación no lee la pose.

const DEGREES_PER_ACCEL: float = 1.2
const MAX_PITCH_DEGREES: float = 12.0
const MAX_ROLL_DEGREES: float = 8.0
const MAX_PITCH: float = MAX_PITCH_DEGREES * PI / 180.0
const MAX_ROLL: float = MAX_ROLL_DEGREES * PI / 180.0
const RADIANS_PER_ACCEL: float = DEGREES_PER_ACCEL * PI / 180.0
## Suavizado (1/s) de la aceleración medida: la evitación da tirones de un paso físico.
const ACCEL_SMOOTHING: float = 15.0
## Rapidez (1/s) con que la inclinación sigue a la que toca.
const FOLLOW_RATE: float = 12.0
## Rapidez (1/s) con que cambia el reparto al apuntar o dejar de apuntar: rápido, para que el pecho
## deje de inclinarse en cuanto el fusil va al hombro, sin saltar de golpe.
const AIM_RATE: float = 20.0
## Por debajo de esto (rad) no se inclina: el modificador queda inactivo.
const MIN_TILT: float = 0.002
const SPINE_BONE: StringName = &"Spine"
const CHEST_BONE: StringName = &"Chest"

## Apagado, no inclina nada (comparar en pruebas).
static var enabled: bool = true

var _visual: SoldierVisual
var _spine: int = -1
var _chest: int = -1
## Aceleración horizontal medida (m/s², mundo) y la velocidad medida del paso anterior.
var _accel: Vector3 = Vector3.ZERO
var _last_velocity: Vector3 = Vector3.INF
## Inclinación actual, en radianes: x hacia delante (positivo, la cabeza hacia el frente del
## cuerpo), y hacia la derecha del cuerpo.
var _tilt: Vector2 = Vector2.ZERO
## 0: columna y pecho se reparten la inclinación; 1: apuntando, el pecho la deshace.
var _aim: float = 0.0


func configure(skeleton: Skeleton3D, visual: SoldierVisual) -> void:
	_visual = visual
	_spine = skeleton.find_bone(SPINE_BONE)
	_chest = skeleton.find_bone(CHEST_BONE)
	if _spine < 0 or _chest < 0 or skeleton.get_bone_parent(_chest) != _spine:
		_spine = -1


## Inclinación actual en grados: x de frente (positivo, hacia delante), y de lado (pruebas).
func tilt_degrees() -> Vector2:
	return _tilt * (180.0 / PI)


## Reparto actual: 0 sin apuntar, 1 apuntando (pruebas).
func aim_share() -> float:
	return _aim


## Aceleración horizontal medida (pruebas).
func acceleration() -> Vector3:
	return _accel


## En cada paso físico, con la velocidad medida de SoldierVisual (suavizada).
func measure(velocity: Vector3, delta: float) -> void:
	if delta <= 0.0:
		return
	if _last_velocity.is_finite():
		var raw := (velocity - _last_velocity) / delta
		_accel = _accel.lerp(raw, 1.0 - exp(-ACCEL_SMOOTHING * delta))
	_last_velocity = velocity


## Una vez por cuadro (desde SoldierVisual): la inclinación sigue a la de la aceleración si
## `allowed` (de pie, dando pasos y en pantalla); si no, vuelve a cero. `aiming`: con el fusil
## al hombro apuntando.
func follow(allowed: bool, aiming: bool, delta: float) -> void:
	var wanted := Vector2.ZERO
	if enabled and allowed and _spine >= 0:
		var facing := _visual.body_facing()
		var right := facing.cross(Vector3.UP).normalized()
		wanted = Vector2(clampf(_accel.dot(facing) * RADIANS_PER_ACCEL, -MAX_PITCH, MAX_PITCH),
			clampf(_accel.dot(right) * RADIANS_PER_ACCEL, -MAX_ROLL, MAX_ROLL))
	if wanted == Vector2.ZERO and _tilt == Vector2.ZERO:
		if active:
			active = false
		return
	var follow_weight := 1.0 - exp(-FOLLOW_RATE * delta)
	_tilt = _tilt.lerp(wanted, follow_weight)
	_aim = lerpf(_aim, 1.0 if aiming else 0.0, 1.0 - exp(-AIM_RATE * delta))
	if wanted == Vector2.ZERO and _tilt.length() < MIN_TILT:
		_tilt = Vector2.ZERO
	active = _tilt != Vector2.ZERO


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _spine < 0 or _tilt == Vector2.ZERO:
		return
	# El frente y la derecha del cuerpo y la vertical, en el espacio del esqueleto.
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse()
	var facing := _visual.body_facing()
	var right := facing.cross(Vector3.UP).normalized()
	var lean := facing * _tilt.x + right * _tilt.y
	var angle := lean.length()
	if angle <= 0.0:
		return
	# Girar sobre UP × lean lleva la cabeza hacia `lean` (regla de la mano derecha).
	var axis := (to_skeleton * Vector3.UP.cross(lean / angle)).normalized()
	var root := skeleton.get_bone_parent(_spine)
	var parent_rotation := skeleton.get_bone_global_pose(root).basis.get_rotation_quaternion() if root >= 0 else Quaternion.IDENTITY
	# Sin apuntar, mitad cada uno; apuntando, la columna todo y el pecho lo deshace.
	parent_rotation = _turn(skeleton, _spine, parent_rotation, axis, angle * lerpf(0.5, 1.0, _aim))
	_turn(skeleton, _chest, parent_rotation, axis, angle * lerpf(0.5, -1.0, _aim))


## Gira `bone` `angle` rad alrededor de `axis` (espacio del esqueleto) con su padre en
## `parent_rotation` (global); devuelve la rotación global nueva del hueso.
static func _turn(skeleton: Skeleton3D, bone: int, parent_rotation: Quaternion, axis: Vector3, angle: float) -> Quaternion:
	var local := skeleton.get_bone_pose_rotation(bone)
	var turned := (parent_rotation.inverse() * Quaternion(axis, angle) * parent_rotation * local).normalized()
	skeleton.set_bone_pose_rotation(bone, turned)
	return parent_rotation * turned
