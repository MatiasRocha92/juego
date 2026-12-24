class_name AimPose
extends SkeletonModifier3D

## JUG-023 (F2-2, primer paso): al apuntar, los clips bajan la cabeza 40–70° para llevar el ojo
## a la altura de la mira (`calibrate_cheek` de tools/build_soldiers.py solo iguala alturas, y
## el fusil solo sube 10 cm), con la culata en la articulación del hombro, unos 17 cm a la
## derecha del ojo. Parece que mira al suelo. Después de la animación, este modificador:
## 1. levanta cuello y cabeza hasta que la cara quede como mucho MAX_BOW_DEGREES por debajo del
##    cañón, y la inclina hacia la culata (mejilla en la culata, hasta MAX_ROLL_DEGREES);
## 2. desplaza el fusil, sin girarlo, para que la línea de mira pase por el ojo: hacia arriba
##    (hasta MAX_RAISE) y hacia dentro, al hueco del hombro (hasta MAX_INWARD);
## 3. lleva las dos manos con el fusil (IK de dos huesos del brazo; el giro de la mano no cambia).
## Solo presentación: la simulación no lee la pose; el cañón apunta igual.

## Lo más que la cara mira por debajo del cañón (grados): mejilla en la culata, la cabeza algo
## inclinada sobre la mira.
const MAX_BOW_DEGREES: float = 20.0
## Lo más que la cabeza se inclina hacia la culata (grados). JUG-030 (D211): 30, para que sea la
## cabeza la que va a la culata y no el fusil al centro del pecho.
const MAX_ROLL_DEGREES: float = 30.0
## Parte del giro que hace el cuello; el resto, la cabeza.
const NECK_SHARE: float = 0.5
## JUG-030 (D211): la inclinación lateral del cuello gira sobre su base, esto por debajo de la
## articulación `Neck` del modelo (que está casi a la altura del ojo: girar ahí no lo movía de lado).
const NECK_PIVOT_DROP: float = 0.12
## JUG-030 (D211): lo más que la cabeza gira hacia la culata (grados) para llevar el ojo, que va
## delante del cuello, sobre la mira.
const MAX_TURN_DEGREES: float = 30.0
## Con la culata al hombro el ojo queda a unos 17 cm de la línea de mira (al lado de la culata).
## A menos de WELD_NEAR (m) es apuntar; a WELD_FAR o más (guardia baja, subiendo), nada.
const WELD_NEAR: float = 0.20
const WELD_FAR: float = 0.32
## Lo más que sube el fusil y que entra hacia el centro del pecho (m).
## JUG-030 (D211): hacia dentro como mucho 4 cm: la culata se queda en el hueco del hombro
## derecho (con 15 cm el fusil acababa en el lado derecho del pecho).
const MAX_RAISE: float = 0.25
const MAX_INWARD: float = 0.04
## JUG-028: tendido la culata va en el hueco del hombro derecho y la cabeza se inclina hacia
## ella (en el clip); el fusil apenas entra hacia el centro.
const PRONE_MAX_INWARD: float = 0.03
## Rapidez (1/s) con que entra y sale.
const FADE_RATE: float = 10.0
## El ojo derecho respecto a la articulación de la cabeza, en la pose de apuntar (como
## EYE_FROM_HEAD de tools/build_soldiers.py: delante y a la derecha; la altura sale de la mira).
const EYE_FORWARD: float = 0.09
const EYE_RIGHT: float = 0.032
const ARM_BONES: Array = [[&"ArmUpper.L", &"ArmLower.L", &"Hand.L"], [&"ArmUpper.R", &"ArmLower.R", &"Hand.R"]]

## Apagado, no corrige nada (comparar en pruebas).
static var enabled: bool = true
## Lo más que entra ahora el fusil hacia el centro del pecho (m; SoldierVisual lo pone).
var max_inward: float = MAX_INWARD

var _neck: int = -1
var _head: int = -1
var _weapon: int = -1
var _arms: Array[PackedInt32Array] = []
## Frente de la cara en el espacio local de la cabeza, y el cañón en el del hueso del fusil.
var _face_local: Vector3 = Vector3.BACK
var _barrel_local: Vector3 = Vector3.BACK
## Un punto de la línea de mira en el espacio local del hueso del fusil.
var _sight_local: Vector3 = Vector3.ZERO
## El ojo en el espacio local de la cabeza (calibrado en la pose `aim`).
var _eye_local: Vector3 = Vector3.ZERO
## Peso que toca (lo pone `follow`) y el actual.
var _wanted: float = 0.0
var _weight: float = 0.0
## Diagnóstico (pruebas): lo que se enderezó la cabeza (grados) y subió el fusil (m).
var last_raise_degrees: float = 0.0
var last_lift: float = 0.0
## Diagnóstico: distancia del ojo a la línea de mira (m) y cara bajo el cañón (grados), antes.
var last_eye_off: float = 0.0
var last_bow_degrees: float = 0.0
## Diagnóstico: distancia del ojo a la línea de mira (m), después, y de ella lo que queda hacia
## arriba (+: el ojo por encima) y hacia la derecha del soldado (+: el ojo a la derecha).
var last_eye_gap: float = 0.0
var last_gap_up: float = 0.0
var last_gap_right: float = 0.0
## Diagnóstico: lo que se inclinó la cabeza hacia la culata (grados) y la altura del ojo sobre el cuello (m).
var last_roll_degrees: float = 0.0
var last_eye_height: float = 0.0
## Diagnóstico: lo que giró la cabeza hacia la culata (grados).
var last_turn_degrees: float = 0.0


## `mount`: el fusil (su origen en el centro del arma, +Z hacia la boca) en el espacio del hueso
## del fusil; `muzzle`: la boca en ese espacio del fusil; `sight_height`: la mira sobre el ánima.
## Hay que llamarlo con el esqueleto en la pose `aim` (para calibrar el ojo).
func configure(skeleton: Skeleton3D, mount: Transform3D, muzzle: Vector3, sight_height: float) -> void:
	_neck = skeleton.find_bone(&"Neck")
	_head = skeleton.find_bone(&"Head")
	_weapon = skeleton.find_bone(&"Weapon")
	_arms.clear()
	for names: Array in ARM_BONES:
		var bones := PackedInt32Array()
		for bone_name: StringName in names:
			bones.append(skeleton.find_bone(bone_name))
		_arms.append(bones)
	if _neck < 0 or _head < 0 or _weapon < 0 or skeleton.get_bone_parent(_head) != _neck \
			or _arms.any(func(bones: PackedInt32Array) -> bool: return bones.has(-1) \
				or skeleton.get_bone_parent(bones[1]) != bones[0] or skeleton.get_bone_parent(bones[2]) != bones[1]):
		_head = -1
		return
	# El modelo mira hacia +Z en reposo.
	_face_local = skeleton.get_bone_global_rest(_head).basis.get_rotation_quaternion().inverse() * Vector3.BACK
	_barrel_local = (mount.basis.orthonormalized() * Vector3.BACK).normalized()
	_sight_local = mount * Vector3(muzzle.x, muzzle.y + sight_height, 0.0)
	# El ojo: delante y a la derecha de la cabeza, a la altura de la línea de mira (así lo dejan
	# los clips al hornearlos).
	var head := skeleton.get_bone_global_pose(_head)
	var weapon := skeleton.get_bone_global_pose(_weapon)
	var face := (head.basis.get_rotation_quaternion() * _face_local).normalized()
	var flat_face := Vector3(face.x, 0.0, face.z).normalized()
	var eye := head.origin + flat_face * EYE_FORWARD + Vector3.UP.cross(flat_face).normalized() * -EYE_RIGHT
	var sight := weapon * _sight_local
	var barrel := (weapon.basis.get_rotation_quaternion() * _barrel_local).normalized()
	var on_line := sight + barrel * (eye - sight).dot(barrel)
	eye.y = on_line.y
	_eye_local = head.affine_inverse() * eye


## Una vez por cuadro (desde SoldierVisual): `aiming` si el clip lleva el fusil a la cara.
func follow(aiming: bool, delta: float) -> void:
	_wanted = 1.0 if aiming and enabled and _head >= 0 else 0.0
	_weight = move_toward(_weight, _wanted, FADE_RATE * delta)
	var on := _weight > 0.0
	if active != on:
		active = on
	if not on:
		last_raise_degrees = 0.0
		last_lift = 0.0


func weight() -> float:
	return _weight


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _head < 0:
		return
	var head := skeleton.get_bone_global_pose(_head)
	var weapon := skeleton.get_bone_global_pose(_weapon)
	var eye := head * _eye_local
	var sight := weapon * _sight_local
	var barrel := (weapon.basis.get_rotation_quaternion() * _barrel_local).normalized()
	var eye_off := _across(eye - sight, barrel)
	var weld := clampf((WELD_FAR - eye_off.length()) / (WELD_FAR - WELD_NEAR), 0.0, 1.0) * _weight
	var head_rotation := head.basis.get_rotation_quaternion()
	var face := (head_rotation * _face_local).normalized()
	var bow := asin(clampf(barrel.y, -1.0, 1.0)) - asin(clampf(face.y, -1.0, 1.0))
	var raise := maxf(bow - deg_to_rad(MAX_BOW_DEGREES), 0.0) * weld
	last_eye_off = eye_off.length()
	last_bow_degrees = rad_to_deg(bow)
	last_raise_degrees = rad_to_deg(raise)
	last_lift = 0.0
	last_eye_gap = last_eye_off
	if weld <= 0.0:
		return
	var flat_face := Vector3(face.x, 0.0, face.z)
	if flat_face.length_squared() < 1e-6:
		return
	flat_face = flat_face.normalized()
	var axis := flat_face.cross(Vector3.UP).normalized()
	# La cabeza se inclina hacia la culata: girar sobre el frente (positivo) lleva la coronilla,
	# y el ojo, hacia `axis` (la derecha).
	var neck := skeleton.get_bone_global_pose(_neck)
	# JUG-030 (D211): la inclinación se calcula con el ojo ya enderezado (los clips bajan la
	# cabeza y dejan el ojo casi a la altura del cuello: inclinarla así apenas lo movía de lado).
	var raised_eye := neck.origin + Quaternion(axis, raise) * (eye - neck.origin)
	var toward := (sight - raised_eye).dot(axis)
	var pivot := neck.origin - Vector3.UP * NECK_PIVOT_DROP
	var eye_height := maxf((raised_eye - pivot).dot(Vector3.UP), 0.05)
	var roll := clampf(asin(clampf(toward / eye_height, -1.0, 1.0)), -deg_to_rad(MAX_ROLL_DEGREES),
		deg_to_rad(MAX_ROLL_DEGREES)) * weld
	last_roll_degrees = rad_to_deg(roll)
	last_eye_height = eye_height
	# Lo que le falta al ojo inclinado, la cabeza lo gira hacia la culata (el ojo va delante del
	# cuello: girar sobre la vertical lo lleva de lado).
	var rolled_eye := pivot + Quaternion(flat_face, roll) * (raised_eye - pivot)
	var ahead := Vector3(rolled_eye.x - neck.origin.x, 0.0, rolled_eye.z - neck.origin.z).length()
	var turn := 0.0
	if ahead > 0.02:
		turn = clampf(asin(clampf((sight - rolled_eye).dot(axis) / ahead, -1.0, 1.0)),
			-deg_to_rad(MAX_TURN_DEGREES), deg_to_rad(MAX_TURN_DEGREES)) * weld
	last_turn_degrees = rad_to_deg(turn)
	# Cuello y cabeza giran sobre su articulación: la cabeza (y el ojo) suben y se enderezan.
	# Girar sobre la vertical -turn lleva el frente hacia `axis`.
	var neck_turn := Quaternion(Vector3.UP, -turn * NECK_SHARE) * Quaternion(flat_face, roll * NECK_SHARE) 		* Quaternion(axis, raise * NECK_SHARE)
	var head_turn := Quaternion(Vector3.UP, -turn * (1.0 - NECK_SHARE)) * Quaternion(flat_face, roll * (1.0 - NECK_SHARE)) 		* Quaternion(axis, raise * (1.0 - NECK_SHARE))
	var neck_rotation := (neck_turn * neck.basis.get_rotation_quaternion()).normalized()
	# El cuello se inclina sobre su base: su articulación se desplaza de lado con él.
	var neck_origin := pivot + Quaternion(flat_face, roll * NECK_SHARE) * (neck.origin - pivot)
	var new_head := Transform3D(Basis((head_turn * neck_turn * head_rotation).normalized()),
		neck_origin + neck_turn * (head.origin - neck.origin))
	var neck_parent := skeleton.get_bone_parent(_neck)
	var neck_parent_rotation := skeleton.get_bone_global_pose(neck_parent).basis.get_rotation_quaternion() if neck_parent >= 0 else Quaternion.IDENTITY
	# El fusil se desplaza de través al cañón hasta que la mira pase por el ojo: hacia arriba y
	# hacia dentro (al hueco del hombro), cada parte con su tope.
	var gap := _across(new_head * _eye_local - sight, barrel)
	var lateral := _across(axis, barrel).normalized()
	var sideways := clampf(gap.dot(lateral), -max_inward, max_inward)
	var upward := gap - lateral * gap.dot(lateral)
	if upward.length() > MAX_RAISE:
		upward = upward.normalized() * MAX_RAISE
	var lift := (upward + lateral * sideways) * weld
	last_lift = lift.length()
	last_eye_gap = (gap - lift).length()
	last_gap_up = (gap - lift).dot(Vector3.UP)
	last_gap_right = (gap - lift).dot(axis)
	var weapon_parent := skeleton.get_bone_parent(_weapon)
	var weapon_parent_pose := skeleton.get_bone_global_pose(weapon_parent) if weapon_parent >= 0 else Transform3D.IDENTITY
	# Los brazos: cada mano va con el fusil (se leen antes de cambiar nada).
	var arm_poses: Array[Transform3D] = []
	var arm_parents: Array[Quaternion] = []
	for bones in _arms:
		for bone in bones:
			arm_poses.append(skeleton.get_bone_global_pose(bone))
		var parent := skeleton.get_bone_parent(bones[0])
		arm_parents.append(skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY)
	skeleton.set_bone_pose_rotation(_neck, (neck_parent_rotation.inverse() * neck_rotation).normalized())
	if neck_parent >= 0:
		skeleton.set_bone_pose_position(_neck, skeleton.get_bone_global_pose(neck_parent).affine_inverse() * neck_origin)
	skeleton.set_bone_pose_rotation(_head, (neck_rotation.inverse() * new_head.basis.get_rotation_quaternion()).normalized())
	skeleton.set_bone_pose_position(_weapon, weapon_parent_pose.affine_inverse() * (weapon.origin + lift))
	for side in 2:
		_reach(skeleton, _arms[side], arm_parents[side], arm_poses, side * 3, arm_poses[side * 3 + 2].origin + lift)


## La parte de `offset` de través a `direction` (unitario).
static func _across(offset: Vector3, direction: Vector3) -> Vector3:
	return offset - direction * offset.dot(direction)


## IK de dos huesos del brazo: dobla el codo en su plano para que la muñeca quede a la distancia
## de `target` y gira el brazo hacia él; la mano conserva su giro en el mundo.
static func _reach(skeleton: Skeleton3D, bones: PackedInt32Array, parent_rotation: Quaternion,
		poses: Array[Transform3D], first: int, target: Vector3) -> void:
	var shoulder := poses[first].origin
	var elbow := poses[first + 1].origin
	var wrist := poses[first + 2].origin
	var upper := elbow - shoulder
	var lower := wrist - elbow
	var upper_length := upper.length()
	var lower_length := lower.length()
	var axis := upper.cross(lower)
	if axis.length_squared() < 1e-8:
		return
	axis = axis.normalized()
	var reach := clampf(shoulder.distance_to(target), absf(upper_length - lower_length) + 0.001, upper_length + lower_length - 0.001)
	var current := (-upper).angle_to(lower)
	var wanted := acos(clampf((upper_length * upper_length + lower_length * lower_length - reach * reach) / (2.0 * upper_length * lower_length), -1.0, 1.0))
	# El codo, ya doblado al apuntar, conserva su lado. Girar el antebrazo sobre `axis` (de
	# brazo a antebrazo) lo dobla más: la flexión cambia en `current − wanted`.
	var bend := Quaternion(axis, current - wanted)
	var from := elbow + bend * lower - shoulder
	var to := target - shoulder
	var swing := Quaternion.IDENTITY
	if from.length_squared() > 1e-8 and to.length_squared() > 1e-8 and not from.normalized().is_equal_approx(to.normalized()):
		swing = Quaternion(from.normalized(), to.normalized())
	var arm := (swing * poses[first].basis.get_rotation_quaternion()).normalized()
	var forearm := (swing * bend * poses[first + 1].basis.get_rotation_quaternion()).normalized()
	var hand := poses[first + 2].basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bones[0], (parent_rotation.inverse() * arm).normalized())
	skeleton.set_bone_pose_rotation(bones[1], (arm.inverse() * forearm).normalized())
	skeleton.set_bone_pose_rotation(bones[2], (forearm.inverse() * hand).normalized())
