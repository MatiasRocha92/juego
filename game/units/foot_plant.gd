class_name FootPlant
extends SkeletonModifier3D

## JUG-022 (F2-5): los clips están hechos sobre suelo llano a la altura del nodo del soldado. En
## una rampa o un desnivel, después de la animación cada pie se sube o se baja lo que el suelo
## real sube o baja bajo él (conservando lo que el clip lo levanta), la cadera baja para que
## llegue el pie más bajo, la rodilla se dobla (IK de dos huesos) y el pie apoyado se inclina con
## el suelo. Solo presentación: la simulación no lee la pose. En suelo llano queda inactivo.
## JUG-025: en los clips que hunden la suela en su propio suelo (medidos fuera de línea en
## SOLES_DATA), además sube el pie lo que se mete, también en llano (`sole_guard`).

## Cuánto puede bajar (o subir) la cadera para que lleguen los pies (m).
const MAX_HIPS_DROP: float = 0.30
const MAX_HIPS_RAISE: float = 0.10
## Más inclinado que esto el pie no se inclina más (grados) ni se tiene por suelo.
const MAX_FOOT_TILT_DEGREES: float = 35.0
## Un pie levantado del suelo del clip más que esto (m, sobre su altura de reposo) ya no se
## inclina con el suelo ni hace bajar la cadera para llegar.
const FOOT_LIFT_BLEND: float = 0.12
## Lo que deja de pedir a la cadera un pie del todo levantado (m): un pie en el aire no la
## hace bajar.
const LIFTED_SLACK: float = 0.3
## Rapidez (1/s) con que la corrección sigue a la que toca, para que no salte en un canto.
const FOLLOW_RATE: float = 18.0
## Suelo desigual: inclinado más que esto (grados) o, bajo el nodo, más alto o más bajo que él
## más que UNEVEN_HEIGHT (m). El nodo, en suelo llano, queda a la altura del suelo.
const UNEVEN_TILT_DEGREES: float = 2.0
const UNEVEN_HEIGHT: float = 0.02
## Bajo el nodo se mira el suelo cada CHECK_TICKS pasos (y solo si se movió); sobre suelo
## desigual, bajo cada pie, cada FOOT_TICKS pasos.
const CHECK_TICKS: int = 6
const FOOT_TICKS: int = 2
const CHECK_MOVE: float = 0.05
## Cambio de altura del nodo entre dos miradas en llano (m) que hace mirar bajo los pies.
const STEP_HEIGHT: float = 0.01
## En desigual, el nodo quieto en altura entre dos miradas (m): solo entonces vuelve a llano.
const SETTLED_HEIGHT: float = 0.002
## En llano y en marcha, además, el suelo delante (m, más lo andado desde la última vez, hasta
## LOOK_AHEAD_MOVE): un bordillo se nota antes de que el pie de delante lo pise (JUG-025).
const LOOK_AHEAD: float = 0.4
const LOOK_AHEAD_MOVE: float = 0.6
const PROBE_UP: float = 0.7
const PROBE_DOWN: float = 0.7
const WORLD_LAYER_MASK: int = 1
const LEG_BONES: Array = [[&"LegUpper.L", &"LegLower.L", &"Foot.L"], [&"LegUpper.R", &"LegLower.R", &"Foot.R"]]
const HIPS_BONE: StringName = &"Hips"
## Por modelo (bando): talón y punta de la suela en el espacio de cada hueso del pie y los clips
## que la hunden (tools/measure_clip_soles.gd --write).
const SOLES_DATA: Dictionary = preload("res://content/definitions/characters/foot_soles.json").data
## Rapidez (1/s) con que entra y sale la corrección de la suela al cambiar de clip (fundidos).
const SOLE_FADE_RATE: float = 8.0

## Apagado, no corrige nada (comparar en pruebas).
static var enabled: bool = true
## Apagado, no sube la suela en los clips que la hunden (comparar en pruebas y medidor).
static var soles_enabled: bool = true

var _visual: Node3D
var _exclude: Array[RID] = []
var _hips: int = -1
## Por pierna: muslo, pierna y pie.
var _legs: Array[PackedInt32Array] = []
## Altura del tobillo en reposo sobre el suelo del clip (espacio del esqueleto).
var _rest_ankle: float = 0.0
## Bisagra de cada rodilla en el espacio local del muslo: el eje lateral del cuerpo en reposo.
## La rodilla solo se dobla alrededor de él (hacia delante), nunca hacia el costado.
var _knee_hinges: Array[Vector3] = [Vector3.RIGHT, Vector3.RIGHT]
## Suelo desigual bajo el soldado (lo pone `sense`; solo lectura fuera).
var uneven: bool = false
var _phase: int = 0
var _checked_at: Vector3 = Vector3.INF
## Dónde estaba el nodo en la última mirada en desigual (mundo).
var _sensed_at: Vector3 = Vector3.ZERO
## Suelo bajo cada pie, bajo el talón (pie × 2) y bajo la punta (pie × 2 + 1): un punto y su
## normal (mundo). En un canto, talón y punta pueden pisar suelos distintos.
var _ground_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _ground_normals: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
## Dónde estaba cada talón (el tobillo, sin datos de suela) y cada punta en la última pose
## corregida (mundo): ahí se mira el suelo.
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _toes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Corrección vertical actual de cada pie (m, mundo) y si hubo pose desde que se activó.
var _offsets: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _has_feet: bool = false
## Altura del suelo que sigue cada pie (mundo), suavizada: bajo el pie apoyado no cambia aunque
## el nodo suba la rampa, así la corrección no se retrasa.
var _grounds: PackedFloat64Array = PackedFloat64Array([0.0, 0.0])
var _has_grounds: bool = false
var _shift: float = 0.0
## Talón y punta de cada suela (espacio del hueso del pie) y los clips que la hunden.
var _soles: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _sinking: Dictionary = {}
## El clip actual hunde la suela (lo pone SoldierVisual con `sinks`), y el peso de la corrección.
var sole_guard: bool = false
var _guard: float = 0.0
## Lo que se subió cada suela en la última pose (m; pruebas).
var _sole_lifts: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])


func configure(skeleton: Skeleton3D, visual: Node3D, exclude: RID, phase: int, model: String = "") -> void:
	_visual = visual
	_exclude = [exclude]
	_phase = phase
	_hips = skeleton.find_bone(HIPS_BONE)
	_legs.clear()
	for names: Array in LEG_BONES:
		var bones := PackedInt32Array()
		var parent := _hips
		for bone_name: StringName in names:
			var bone := skeleton.find_bone(bone_name)
			if bone < 0 or skeleton.get_bone_parent(bone) != parent:
				_hips = -1
				return
			bones.append(bone)
			parent = bone
		_legs.append(bones)
	_rest_ankle = skeleton.get_bone_global_rest(_legs[0][2]).origin.y
	for side in 2:
		var thigh_rest := skeleton.get_bone_global_rest(_legs[side][0]).basis.get_rotation_quaternion()
		_knee_hinges[side] = (thigh_rest.inverse() * Vector3.RIGHT).normalized()
	var soles: Dictionary = SOLES_DATA.get(model, {})
	_sinking = soles.get("sinking", {})
	for side in 2:
		_soles[side] = PackedVector3Array()
		for point: Array in (soles.get("soles", {}) as Dictionary).get(String(LEG_BONES[side][2]), []):
			_soles[side].append(Vector3(point[0], point[1], point[2]))


## El clip hunde la suela en su suelo (más de lo que se nota).
func sinks(clip: StringName) -> bool:
	return _sinking.has(String(clip))


## Lo que se subió la suela de un pie en la última pose (m; pruebas).
func sole_lift(side: int) -> float:
	return _sole_lifts[side] if active else 0.0


## Talón y punta de la suela de un pie en el mundo, en la pose animada (vacío sin datos de suela). JUG-271: pisadas.
func sole_points(side: int) -> PackedVector3Array:
	var skeleton := get_skeleton()
	if skeleton == null or _hips < 0 or _soles[side].size() < 2:
		return PackedVector3Array()
	return skeleton.global_transform * skeleton.get_bone_global_pose(_legs[side][2]) * _soles[side]


## Corrección vertical actual de un pie (m; pruebas).
func offset(side: int) -> float:
	return _offsets[side]


## Cuánto se desplazó la cadera en la última pose (m, negativo hacia abajo; pruebas).
func hips_shift() -> float:
	return _shift if active else 0.0


## En el paso físico: mira el suelo. En llano, bajo el nodo (y delante, en marcha) y de vez en
## cuando; en desigual, bajo el talón y la punta de cada pie. Se llama por cada soldado en
## cada paso: lo habitual sale sin pedir el espacio físico.
func sense() -> void:
	if not enabled or _hips < 0:
		uneven = false
		return
	var tick := Engine.get_physics_frames() + _phase
	if tick % (FOOT_TICKS if uneven else CHECK_TICKS) != 0:
		return
	var root := _visual.global_position
	if uneven:
		# Vuelve a llano solo con el suelo de los pies, y el de delante en marcha, a la altura del
		# nodo, y el nodo sin subir ni bajar: al bajar un bordillo, el de arriba queda «a la altura
		# del nodo» antes de que el nodo baje y el pie de atrás sigue en él (FP-10).
		var space := _visual.get_world_3d().direct_space_state
		var moved := root - _sensed_at
		_sensed_at = root
		if not _probe_feet(space, root) or absf(moved.y) > SETTLED_HEIGHT:
			return
		moved.y = 0.0
		if moved.length_squared() > 0.0001:
			var ahead := _probe(space, root + moved.normalized() * (LOOK_AHEAD + minf(moved.length(), LOOK_AHEAD_MOVE)))
			if not ahead.is_empty() and not _is_level(ahead, root.y):
				return
		uneven = false
		_checked_at = root
		return
	if _checked_at.is_finite() and root.distance_squared_to(_checked_at) < CHECK_MOVE * CHECK_MOVE:
		return
	var step := root - _checked_at if _checked_at.is_finite() else Vector3.ZERO
	# El nodo cambió de altura (bajó o subió un bordillo): un pie puede seguir en el otro suelo,
	# detrás, donde no se mira en llano (FP-10).
	var stepped := absf(step.y) > STEP_HEIGHT
	step.y = 0.0
	_checked_at = root
	var space := _visual.get_world_3d().direct_space_state
	var hit := _probe(space, root)
	if hit.is_empty():
		return
	if _is_level(hit, root.y) and not stepped:
		if step.length_squared() < CHECK_MOVE * CHECK_MOVE:
			return
		var ahead := _probe(space, root + step.normalized() * (LOOK_AHEAD + minf(step.length(), LOOK_AHEAD_MOVE)))
		if ahead.is_empty() or _is_level(ahead, root.y):
			return
	uneven = true
	_sensed_at = root
	for sample in 4:
		_ground_points[sample] = hit["position"]
		_ground_normals[sample] = hit["normal"]
	# Bajo cada talón y punta ya ahora, no dentro de FOOT_TICKS: al bajar de un bordillo el nodo
	# ya está abajo y el pie de atrás sigue apoyado arriba (FP-10).
	_has_feet = _read_feet()
	if _has_feet:
		_probe_feet(space, root)


## Mira el suelo bajo el talón y la punta de cada pie (o bajo el nodo, sin pose de los pies);
## devuelve si todo ese suelo es llano y a la altura del nodo.
func _probe_feet(space: PhysicsDirectSpaceState3D, root: Vector3) -> bool:
	var level := true
	for sample in 4:
		var side := sample >> 1
		var toe := sample & 1 == 1
		if toe and (not _has_feet or _soles[side].size() < 2):
			_ground_points[sample] = _ground_points[sample - 1]
			_ground_normals[sample] = _ground_normals[sample - 1]
			continue
		var at := (_toes[side] if toe else _feet[side]) if _has_feet else root
		var hit := _probe(space, Vector3(at.x, root.y, at.z))
		if hit.is_empty():
			continue
		_ground_points[sample] = hit["position"]
		_ground_normals[sample] = hit["normal"]
		level = level and _is_level(hit, root.y)
	return level


## Talones y puntas de la pose actual del esqueleto (mundo), para mirar el suelo al pasar a
## desigual: la última pose corregida puede ser de hace mucho (el modificador estaba inactivo).
func _read_feet() -> bool:
	var skeleton := get_skeleton()
	if skeleton == null:
		return false
	for side in 2:
		var pose := skeleton.global_transform * skeleton.get_bone_global_pose(_legs[side][2])
		if _soles[side].size() >= 2:
			_feet[side] = pose * _soles[side][0]
			_toes[side] = pose * _soles[side][1]
		else:
			_feet[side] = pose.origin
	return true


func _probe(space: PhysicsDirectSpaceState3D, at: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * PROBE_UP, at + Vector3.DOWN * PROBE_DOWN, WORLD_LAYER_MASK, _exclude)
	var hit := space.intersect_ray(query)
	if hit.is_empty() or (hit["normal"] as Vector3).angle_to(Vector3.UP) > deg_to_rad(MAX_FOOT_TILT_DEGREES):
		return {}
	return hit


static func _is_level(hit: Dictionary, height: float) -> bool:
	return (hit["normal"] as Vector3).angle_to(Vector3.UP) <= deg_to_rad(UNEVEN_TILT_DEGREES) \
		and absf((hit["position"] as Vector3).y - height) <= UNEVEN_HEIGHT


## Una vez por cuadro (desde SoldierVisual): activo en suelo desigual o mientras la corrección
## vuelve a cero; `allowed` es falso tendido, levantándose, muerto o fuera de la vista.
func follow(allowed: bool) -> void:
	var wanted := allowed and enabled and _hips >= 0 \
		and (uneven or (sole_guard and soles_enabled) or _guard > 0.0 or absf(_offsets[0]) > 0.001 or absf(_offsets[1]) > 0.001)
	if not wanted:
		if not allowed or not enabled:
			_offsets[0] = 0.0
			_offsets[1] = 0.0
			_has_feet = false
			_has_grounds = false
			_guard = 0.0
		if active:
			active = false
		return
	if not active:
		active = true


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _hips < 0:
		return
	var to_world := skeleton.global_transform
	var to_skeleton := to_world.affine_inverse()
	var floor_y := _visual.global_position.y
	var follow := 1.0 - exp(-FOLLOW_RATE * delta)
	_guard = move_toward(_guard, 1.0 if sole_guard and soles_enabled and not _soles[0].is_empty() else 0.0, SOLE_FADE_RATE * delta)
	# Las poses de la animación (y de los modificadores anteriores), una vez.
	var hips_pose := skeleton.get_bone_global_pose(_hips)
	var poses: Array[Transform3D] = []
	var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for side in 2:
		for bone in _legs[side]:
			poses.append(skeleton.get_bone_global_pose(bone))
		ankles[side] = to_world * poses[side * 3 + 2].origin
		if not _has_grounds:
			_grounds[side] = floor_y
		var ground := _ground_height(side * 2, ankles[side]) if uneven else floor_y
		# Si el suelo sube (un canto, la rampa), al momento: si no, el pie se metería en él.
		_grounds[side] = ground if ground > _grounds[side] else lerpf(_grounds[side], ground, follow)
		_offsets[side] = _grounds[side] - floor_y
	_has_grounds = true
	# La cadera baja lo que pide el pie apoyado más bajo; sube solo si los dos pies quedan por
	# encima del suelo del clip (el nodo, bajo el suelo).
	var scale_y := to_world.basis.get_scale().y
	var lifts: Array[float] = [0.0, 0.0]
	var wanted_shift := INF
	for side in 2:
		lifts[side] = clampf((poses[side * 3 + 2].origin.y - _rest_ankle) * scale_y / FOOT_LIFT_BLEND, 0.0, 1.0)
		wanted_shift = minf(wanted_shift, _offsets[side] + lifts[side] * LIFTED_SLACK)
	var highest_raise := minf(MAX_HIPS_RAISE, maxf(0.0, minf(_offsets[0], _offsets[1])))
	var shift := clampf(wanted_shift, -MAX_HIPS_DROP, highest_raise)
	_shift = shift
	var shift_skeleton := to_skeleton.basis * Vector3(0.0, shift, 0.0)
	var up := (to_skeleton.basis * Vector3.UP).normalized()
	# Cadera: solo se desplaza (su giro no cambia: los muslos conservan su posición local).
	var hips_parent := skeleton.get_bone_parent(_hips)
	var parent_pose := skeleton.get_bone_global_pose(hips_parent) if hips_parent >= 0 else Transform3D.IDENTITY
	skeleton.set_bone_pose_position(_hips, parent_pose.affine_inverse() * (hips_pose.origin + shift_skeleton))
	var hips_rotation := hips_pose.basis.get_rotation_quaternion()
	# Suela bajo el suelo: en desigual siempre (talón y punta quedan a distinta altura en la
	# pendiente); en llano, solo con los clips que la hunden en su propio suelo.
	var sole_weight := 1.0 if uneven and soles_enabled else _guard
	for side in 2:
		var target := to_skeleton * (ankles[side] + Vector3(0.0, _offsets[side], 0.0))
		var lift := lifts[side]
		var ground_up := (to_skeleton.basis * _ground_normals[side * 2]).normalized() if uneven else up
		var tilt := Quaternion(up, ground_up).slerp(Quaternion.IDENTITY, lift) if not up.is_equal_approx(ground_up) else Quaternion.IDENTITY
		# Talón y punta con el pie ya inclinado: si alguno queda bajo el suelo, el pie sube eso
		# (la cadera no cambia: la rodilla se dobla un poco más).
		var sole := 0.0
		var foot_basis := Basis(tilt) * poses[side * 3 + 2].basis
		if sole_weight > 0.0:
			for point in _soles[side].size():
				var at := to_world * (target + foot_basis * _soles[side][point])
				sole = maxf(sole, (_ground_height(side * 2 + mini(point, 1), at) if uneven else floor_y) - at.y)
			sole *= sole_weight
			target += to_skeleton.basis * Vector3(0.0, sole, 0.0)
		_sole_lifts[side] = sole
		if _soles[side].size() >= 2:
			_toes[side] = to_world * (target + foot_basis * _soles[side][1])
			_feet[side] = to_world * (target + foot_basis * _soles[side][0])
		else:
			_feet[side] = to_world * target
		_solve_leg(skeleton, side, poses, shift_skeleton, target, hips_rotation, tilt)
	_has_feet = true


## Altura del suelo (mundo) bajo `at`, en el plano de la muestra `sample` (pie × 2: talón;
## pie × 2 + 1: punta).
func _ground_height(sample: int, at: Vector3) -> float:
	var point := _ground_points[sample]
	var normal := _ground_normals[sample]
	return point.y - (normal.x * (at.x - point.x) + normal.z * (at.z - point.z)) / normal.y


## IK de dos huesos en el espacio del esqueleto: dobla la rodilla en su plano para que el
## tobillo quede a la distancia del blanco y gira el muslo hacia él; el pie conserva su giro
## de la animación, inclinado `foot_tilt`.
func _solve_leg(skeleton: Skeleton3D, side: int, poses: Array[Transform3D], shift: Vector3, target: Vector3,
		hips_rotation: Quaternion, foot_tilt: Quaternion) -> void:
	var bones := _legs[side]
	var hip := poses[side * 3].origin + shift
	var knee := poses[side * 3 + 1].origin + shift
	var ankle := poses[side * 3 + 2].origin + shift
	var thigh_rotation := poses[side * 3].basis.get_rotation_quaternion()
	var shin_rotation := poses[side * 3 + 1].basis.get_rotation_quaternion()
	var foot_rotation := poses[side * 3 + 2].basis.get_rotation_quaternion()
	var upper := knee - hip
	var lower := ankle - knee
	var upper_length := upper.length()
	var lower_length := lower.length()
	var reach := clampf(hip.distance_to(target), absf(upper_length - lower_length) + 0.001, upper_length + lower_length - 0.001)
	# La bisagra sigue al muslo de la animación. Girar la pierna sobre +X (lateral) lleva el
	# tobillo hacia atrás: la rodilla se dobla hacia delante.
	var hinge := (thigh_rotation * _knee_hinges[side]).normalized()
	# Ángulo exacto de giro sobre la bisagra para que el tobillo quede a `reach` de la cadera:
	# en el plano perpendicular a la bisagra, |l − u|² = |l|² + |u|² − 2 (u∥·l∥ + |u⊥||l⊥| cos θ),
	# con u = cadera − rodilla, l = tobillo − rodilla y θ el ángulo de u⊥ a l⊥ sobre la bisagra.
	var to_hip := -upper
	var hip_flat := to_hip - hinge * to_hip.dot(hinge)
	var shin_flat := lower - hinge * lower.dot(hinge)
	var bend := Quaternion.IDENTITY
	if hip_flat.length_squared() > 1e-8 and shin_flat.length_squared() > 1e-8:
		var along := to_hip.dot(hinge) * lower.dot(hinge)
		var cosine := (upper_length * upper_length + lower_length * lower_length - reach * reach - 2.0 * along) \
			/ (2.0 * hip_flat.length() * shin_flat.length())
		var current := hip_flat.signed_angle_to(shin_flat, hinge)
		# Con la rodilla hacia delante θ es negativo: θ = −(180° − flexión). Con la pierna casi
		# recta el signo del clip no vale (±180°), así que se fija: nunca se dobla hacia atrás.
		var wanted := -acos(clampf(cosine, -1.0, 1.0))
		bend = Quaternion(hinge, wanted - current)
	var bent_ankle := knee + bend * lower
	var swing := Quaternion.IDENTITY
	var from := bent_ankle - hip
	var to := target - hip
	if from.length_squared() > 1e-8 and to.length_squared() > 1e-8 and not from.normalized().is_equal_approx(to.normalized()):
		swing = Quaternion(from.normalized(), to.normalized())
	var new_thigh := (swing * thigh_rotation).normalized()
	var new_shin := (swing * bend * shin_rotation).normalized()
	var new_foot := (foot_tilt * foot_rotation).normalized()
	skeleton.set_bone_pose_rotation(bones[0], (hips_rotation.inverse() * new_thigh).normalized())
	skeleton.set_bone_pose_rotation(bones[1], (new_thigh.inverse() * new_shin).normalized())
	skeleton.set_bone_pose_rotation(bones[2], (new_shin.inverse() * new_foot).normalized())
