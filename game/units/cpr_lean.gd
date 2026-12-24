class_name CprLean
extends SkeletonModifier3D

## JUG-050 (D234): postura de la RCP como se enseña: de rodillas junto al herido, la cadera
## levantada sobre las rodillas (la animación `cpr` lo sienta sobre los talones) y el tronco
## inclinado desde la cintura hasta tener los hombros encima del esternón, con los brazos rectos.
## Sube la cadera y la gira hacia delante (se dobla por la cadera, no por la espalda) lo que hace
## falta, hasta MAX_DEGREES; las piernas las vuelve a apoyar el IK de CprReach, que va después.
## Solo presentación: la simulación no lee la pose.

const MAX_DEGREES: float = 50.0
## Cuánto de la subida hasta tener la cadera sobre las rodillas (1: del todo).
const RISE: float = 0.9
const HIPS_BONE: StringName = &"Hips"
const SPINE_BONE: StringName = &"Spine"
const SHOULDER_BONES: Array[StringName] = [&"ArmUpper.L", &"ArmUpper.R"]
const THIGH_BONES: Array[StringName] = [&"LegUpper.L", &"LegUpper.R"]
const KNEE_BONES: Array[StringName] = [&"LegLower.L", &"LegLower.R"]
const ELBOW_BONES: Array[StringName] = [&"ArmLower.L", &"ArmLower.R"]
const WRIST_BONES: Array[StringName] = [&"Hand.L", &"Hand.R"]
## Los brazos llegan al pecho casi rectos: hasta esta fracción de su largo.
const REACH_SHARE: float = 0.97
## Paso con que se inclina más si los brazos no llegan (grados).
const REACH_STEP_DEGREES: float = 1.0

var _hips: int = -1
var _spine: int = -1
var _shoulders: Array[int] = []
var _thighs: Array[int] = []
var _knees: Array[int] = []
var _elbows: Array[int] = []
var _wrists: Array[int] = []
## Ángulo hacia delante (rad), el frente del cuerpo y la subida de la cadera (mundo).
var _angle: float = 0.0
var _facing: Vector3 = Vector3.FORWARD
var _rise: Vector3 = Vector3.ZERO
## JUG-051: lo que le falta al brazo que peor llega con la inclinación elegida (m; pruebas).
var _shortfall_left: float = 0.0


func configure(skeleton: Skeleton3D) -> void:
	_hips = skeleton.find_bone(HIPS_BONE)
	_spine = skeleton.find_bone(SPINE_BONE)
	_shoulders = _find(skeleton, SHOULDER_BONES)
	_thighs = _find(skeleton, THIGH_BONES)
	_knees = _find(skeleton, KNEE_BONES)
	_elbows = _find(skeleton, ELBOW_BONES)
	_wrists = _find(skeleton, WRIST_BONES)
	if _hips < 0 or _shoulders.size() < 2 or _thighs.size() < 2 or _knees.size() < 2 or _elbows.size() < 2 \
			or _wrists.size() < 2:
		_spine = -1


static func _find(skeleton: Skeleton3D, bones: Array[StringName]) -> Array[int]:
	var found: Array[int] = []
	for bone in bones:
		var index := skeleton.find_bone(bone)
		if index >= 0:
			found.append(index)
	return found


## Calcula, desde la pose animada (sin modificadores), la subida de la cadera y la inclinación
## para que el centro de los hombros quede sobre `target` (donde van las muñecas) a lo largo del
## frente `facing` (horizontal); si así los brazos no llegan, se inclina más. False sin esqueleto.
## JUG-051: `rise_share`, cuánto sube la cadera (RISE en la RCP; acomodando al herido, que está
## en el suelo junto a las rodillas, nada). `hand_targets` [izquierda, derecha]: si cada mano va a
## un sitio distinto, el alcance se mide contra el suyo. Se inclina lo menos que deja llegar a los
## dos brazos; si no hay ninguna, lo que más acerca al que peor llega (inclinarse más no siempre
## acerca: aleja lo que queda debajo del pecho).
func aim_over(target: Vector3, facing: Vector3, rise_share: float = RISE, hand_targets: Array[Vector3] = []) -> bool:
	var skeleton := get_skeleton()
	if skeleton == null or _spine < 0:
		return false
	var thighs := _middle(skeleton, _thighs)
	var knees := _middle(skeleton, _knees)
	var thigh_length := _point(skeleton, _thighs[0]).distance_to(_point(skeleton, _knees[0]))
	_rise = (knees + Vector3.UP * thigh_length - thighs) * rise_share
	var pivot := _point(skeleton, _hips) + _rise
	var arm := _middle(skeleton, _shoulders) + _rise - pivot
	var forward := arm.dot(facing)
	var radius := Vector2(forward, arm.y).length()
	if radius < 0.01:
		return false
	var wanted := clampf((target - pivot).dot(facing) / radius, -1.0, 1.0)
	# El ángulo desde la vertical, ahora y el que pone los hombros sobre el objetivo.
	_angle = clampf(asin(wanted) - atan2(forward, arm.y), 0.0, deg_to_rad(MAX_DEGREES))
	_facing = facing
	var axis := Vector3.UP.cross(facing).normalized()
	var shoulders: Array[Vector3] = []
	var reaches: Array[float] = []
	var goals: Array[Vector3] = []
	for side in _shoulders.size():
		shoulders.append(_point(skeleton, _shoulders[side]) + _rise - pivot)
		var elbow := _point(skeleton, _elbows[side])
		reaches.append((_point(skeleton, _shoulders[side]).distance_to(elbow) + elbow.distance_to(_point(skeleton, _wrists[side]))) \
			* REACH_SHARE)
		goals.append(hand_targets[side] if hand_targets.size() == _shoulders.size() else target)
	var step := deg_to_rad(REACH_STEP_DEGREES)
	var limit := deg_to_rad(MAX_DEGREES)
	var best := _angle
	var best_short := _shortfall(pivot, axis, _angle, shoulders, reaches, goals)
	var angle := _angle
	while best_short > 0.0 and angle < limit:
		angle = minf(angle + step, limit)
		var short := _shortfall(pivot, axis, angle, shoulders, reaches, goals)
		if short < best_short:
			best = angle
			best_short = short
	_angle = best
	_shortfall_left = best_short
	return true


## JUG-051: lo que le falta al brazo que peor llega a su objetivo con la inclinación `angle` (m;
## 0 o menos si los dos llegan).
static func _shortfall(pivot: Vector3, axis: Vector3, angle: float, shoulders: Array[Vector3], reaches: Array[float],
		goals: Array[Vector3]) -> float:
	var worst := -INF
	for side in shoulders.size():
		worst = maxf(worst, (pivot + Basis(axis, angle) * shoulders[side]).distance_to(goals[side]) - reaches[side])
	return worst


## Inclinación actual en grados y subida de la cadera en metros (pruebas).
func lean_degrees() -> float:
	return rad_to_deg(_angle)


func rise() -> Vector3:
	return _rise


func shortfall() -> float:
	return _shortfall_left


static func _point(skeleton: Skeleton3D, bone: int) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


static func _middle(skeleton: Skeleton3D, bones: Array[int]) -> Vector3:
	return (_point(skeleton, bones[0]) + _point(skeleton, bones[1])) * 0.5


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _spine < 0:
		return
	if _rise != Vector3.ZERO:
		var hips_parent := skeleton.get_bone_parent(_hips)
		var origin := skeleton.get_bone_global_pose(_hips).origin + skeleton.global_transform.affine_inverse().basis * _rise
		if hips_parent >= 0:
			origin = skeleton.get_bone_global_pose(hips_parent).affine_inverse() * origin
		skeleton.set_bone_pose_position(_hips, origin)
	if _angle <= 0.0:
		return
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse()
	# Girar sobre UP × frente lleva la cabeza hacia el frente (regla de la mano derecha).
	var axis := (to_skeleton * Vector3.UP.cross(_facing)).normalized()
	var root := skeleton.get_bone_parent(_hips)
	var parent_rotation := skeleton.get_bone_global_pose(root).basis.get_rotation_quaternion() if root >= 0 else Quaternion.IDENTITY
	BodyLean._turn(skeleton, _hips, parent_rotation, axis, _angle)
