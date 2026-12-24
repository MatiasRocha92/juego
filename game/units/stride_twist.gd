class_name StrideTwist
extends SkeletonModifier3D

## JUG-021 (F2-3): cuando el cuerpo no mira hacia donde camina (disparando en marcha mira al
## blanco, D116; la evitación o un giro lo desvían), después de la animación gira la cadera, y
## con ella las piernas, hacia la marcha real, y la columna y el pecho deshacen ese giro: el
## pecho, los brazos, la cabeza y el fusil siguen mirando adonde mira el cuerpo. Así el pie
## apoyado no patina de lado. Solo presentación: la simulación no lee la pose.

## JUG-031: con los clips de paso lateral y hacia atrás (SoldierVisual.STEP_ANGLES), el giro se
## mide desde hacia donde da los pasos el clip, no desde el frente del cuerpo.

## Hasta cuánto se giran las piernas respecto a la dirección de paso del clip. Al trote normal el
## fuego en marcha admite el blanco a 70° de la marcha (FireControl.WALK_FIRE_ARC_DEGREES).
const MAX_TWIST_DEGREES: float = 75.0
## Menos desviado que esto no se gira: el pie patina como mucho sin(10°) ≈ 17 % de la marcha y
## así el modificador no trabaja por los desvíos pequeños de la evitación o de los giros.
const MIN_TWIST_DEGREES: float = 10.0
const COS_MIN_TWIST: float = 0.98481 # cos(MIN_TWIST_DEGREES)
## Más desviado que esto (andando hacia atrás con un clip hacia delante) no se gira nada.
const MAX_OFF_DEGREES: float = 110.0
const COS_MAX_OFF: float = -0.34202 # cos(MAX_OFF_DEGREES)
const MAX_TWIST: float = MAX_TWIST_DEGREES * PI / 180.0
## Por debajo de esta velocidad medida (m/s) no hay dirección de marcha que seguir.
const MIN_SPEED: float = 0.3
## Rapidez (1/s) con que el giro sigue al que toca, para que no salte al cambiar de rumbo.
const FOLLOW_RATE: float = 10.0
## Parte del giro que deshace cada hueso del torso; suman 1.
const COUNTER_SHARES: Dictionary = {&"Spine": 0.4, &"Chest": 0.6}
const HIPS_BONE: StringName = &"Hips"

## Apagado, no gira nada (comparar en pruebas).
static var enabled: bool = true

var _visual: SoldierVisual
var _hips: int = -1
## Huesos del contragiro en cadena desde la cadera (Spine, Chest) y su parte.
var _counter: Array[int] = []
var _shares: Array[float] = []
## Giro actual de las piernas respecto al cuerpo, en radianes (positivo: hacia la izquierda,
## alrededor de la vertical).
var _yaw: float = 0.0


func configure(skeleton: Skeleton3D, visual: SoldierVisual) -> void:
	_visual = visual
	_hips = skeleton.find_bone(HIPS_BONE)
	_counter.clear()
	_shares.clear()
	# Cada uno cuelga del anterior: las rotaciones globales se encadenan sin pedirlas al
	# esqueleto (pedirlas tras cambiar un hueso le hace recalcular toda la pose).
	var parent := _hips
	for bone_name: StringName in COUNTER_SHARES:
		var bone := skeleton.find_bone(bone_name)
		if bone < 0 or skeleton.get_bone_parent(bone) != parent:
			_hips = -1
			return
		_counter.append(bone)
		_shares.append(COUNTER_SHARES[bone_name])
		parent = bone


## Giro aplicado ahora a las piernas, en grados (pruebas).
func yaw_degrees() -> float:
	return rad_to_deg(_yaw)


## Giro que toca: de la dirección del paso del clip (SoldierVisual.step_angle) a la de la
## velocidad, si el clip es un ciclo de pasos y va lo bastante rápido. Se llama
## por cada soldado en cada cuadro: lo habitual (cuerpo alineado con la marcha, o quieto) sale
## con un producto escalar, sin mirar el clip.
func wanted_yaw() -> float:
	if not enabled or _visual == null:
		return 0.0
	var velocity := _visual.measured_velocity()
	var speed := velocity.length()
	if speed < MIN_SPEED:
		return 0.0
	var direction := velocity / speed
	var facing := _visual.body_facing()
	if facing.dot(direction) > COS_MIN_TWIST or not _visual.is_stepping_clip():
		return 0.0
	var step := _visual.step_angle()
	if step != 0.0:
		facing = facing.rotated(Vector3.UP, step)
		if facing.dot(direction) > COS_MIN_TWIST:
			return 0.0
	if facing.dot(direction) < COS_MAX_OFF:
		return 0.0
	return clampf(facing.signed_angle_to(direction, Vector3.UP), -MAX_TWIST, MAX_TWIST)


## Una vez por cuadro (desde SoldierVisual): el giro sigue al que toca. Sin giro, el
## modificador queda inactivo y el esqueleto no lo llama (≈ 0,3 ms con 100 soldados).
func follow(delta: float) -> void:
	var wanted := wanted_yaw()
	if wanted == 0.0 and _yaw == 0.0:
		if active:
			active = false
		return
	_yaw = lerpf(_yaw, wanted, 1.0 - exp(-FOLLOW_RATE * delta))
	if wanted == 0.0 and absf(_yaw) < 0.0005:
		_yaw = 0.0
	active = _yaw != 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _hips < 0 or _yaw == 0.0:
		return
	# La vertical del mundo, en el espacio del esqueleto (como ScanTwist).
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse()
	var up := (to_skeleton * Vector3.UP).normalized()
	var root := skeleton.get_bone_parent(_hips)
	var parent_rotation := skeleton.get_bone_global_pose(root).basis.get_rotation_quaternion() if root >= 0 else Quaternion.IDENTITY
	parent_rotation = _twist(skeleton, _hips, parent_rotation, up, _yaw)
	# Todos los giros son sobre el mismo eje: el pecho acaba como estaba.
	for i in _counter.size():
		parent_rotation = _twist(skeleton, _counter[i], parent_rotation, up, -_yaw * _shares[i])


## Gira `bone` `angle` rad alrededor de `up` (espacio del esqueleto) con su padre en
## `parent_rotation` (global); devuelve la rotación global nueva del hueso.
static func _twist(skeleton: Skeleton3D, bone: int, parent_rotation: Quaternion, up: Vector3, angle: float) -> Quaternion:
	var local := skeleton.get_bone_pose_rotation(bone)
	var turned := (parent_rotation.inverse() * Quaternion(up, angle) * parent_rotation * local).normalized()
	skeleton.set_bone_pose_rotation(bone, turned)
	return parent_rotation * turned
