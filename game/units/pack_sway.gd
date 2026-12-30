class_name PackSway
extends SkeletonModifier3D
## Mochila suelta sobre la espalda (JUG-344). Mueve los huesos `pack` y `pack_low` con física propia:
## dos masas en el mundo (arriba y abajo de la mochila) sujetas por correas elásticas y un giro lateral.
## No mira qué animación suena: responde a lo que hace el pecho, así vale para correr, saltar, tirarse,
## arrastrarse, un empujón o el muñeco de trapo. Va después de los demás modificadores del esqueleto.

## Cuánto pesa la carga: más peso, más lenta y más amplia.
@export_range(0.5, 2.0) var load_factor: float = 1.0
## Cuánto puede separarse de la espalda la parte de abajo (m). Con cohetes conviene poco: la punta va hacia el casco.
@export var swing_out: float = 0.085

const STEP: float = 1.0 / 120.0
const MAX_STEPS: int = 8
const TELEPORT: float = 1.5
const TOP: Vector3 = Vector3(0.0, 1.38, -0.25)     # masa de arriba y de abajo, en el modelo en reposo (frente +Z)
const LOW: Vector3 = Vector3(0.0, 1.13, -0.27)
const PIVOT: Vector3 = Vector3(0.0, 1.44, -0.19)
const GRAVITY: Vector3 = Vector3(0.0, -9.8, 0.0)

var _chest: int = -1
var _pack: int = -1
var _low: int = -1
var _rest_chest_inv: Transform3D
var _rest_pack: Transform3D
var _rest_low: Transform3D
var _ready_state: bool = false
var _frame_prev: Transform3D
var _p_top: Vector3
var _v_top: Vector3
var _p_low: Vector3
var _v_low: Vector3
var _yaw: float = 0.0
var _yaw_speed: float = 0.0


func _skeleton_changed(_old: Skeleton3D, _new: Skeleton3D) -> void:
	_ready_state = false
	_chest = -1


## Al teletransportar o reutilizar al soldado: la mochila vuelve a su lugar sin latigazo.
func reset() -> void:
	_ready_state = false


## Desvío actual (m, en ejes del modelo) de la masa de arriba y de la de abajo; para pruebas.
func offsets() -> PackedVector3Array:
	var inv: Basis = _frame_prev.basis.inverse()
	return PackedVector3Array([inv * (_p_top - _frame_prev * TOP), inv * (_p_low - _frame_prev * LOW)])


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	if _chest < 0:
		_chest = skeleton.find_bone(&"chest")
		_pack = skeleton.find_bone(&"pack")
		_low = skeleton.find_bone(&"pack_low")
		if _chest < 0 or _pack < 0 or _low < 0:
			_chest = -1
			active = false
			return
		_rest_chest_inv = skeleton.get_bone_global_rest(_chest).affine_inverse()
		_rest_pack = skeleton.get_bone_global_rest(_pack)
		_rest_low = skeleton.get_bone_global_rest(_low)
	# cuánto se movió el pecho respecto del reposo, en el esqueleto y en el mundo
	var moved: Transform3D = skeleton.get_bone_global_pose(_chest) * _rest_chest_inv
	var frame: Transform3D = (skeleton.global_transform * moved).orthonormalized()
	if not _ready_state or frame.origin.distance_to(_frame_prev.origin) > TELEPORT:
		_settle(frame)
	_simulate(frame, delta)
	var inv: Basis = frame.basis.inverse()
	var top: Vector3 = inv * (_p_top - frame * TOP)
	var low: Vector3 = inv * (_p_low - frame * LOW)
	# de desvíos a movimiento de huesos: traslada con la de arriba, bascula y rola con la diferencia
	var arm: float = TOP.y - LOW.y
	var lag: Vector3 = low - top
	var turn: Basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -lag.z / arm) * Basis(Vector3.BACK, lag.x / arm)
	var bend: Basis = Basis.IDENTITY.slerp(turn, 0.65)
	var rest: Basis = bend.inverse() * turn
	var pack_move: Transform3D = Transform3D(bend, PIVOT + top - bend * PIVOT)
	skeleton.set_bone_global_pose(_pack, moved * pack_move * _rest_pack)
	var joint: Vector3 = _rest_low.origin
	skeleton.set_bone_global_pose(_low, moved * pack_move * Transform3D(rest, joint - rest * joint) * _rest_low)


func _settle(frame: Transform3D) -> void:
	_ready_state = true
	_frame_prev = frame
	_p_top = frame * TOP
	_p_low = frame * LOW
	_v_top = Vector3.ZERO
	_v_low = Vector3.ZERO
	_yaw = 0.0
	_yaw_speed = 0.0


func _simulate(frame: Transform3D, delta: float) -> void:
	if delta <= 0.0:
		return
	var steps: int = clampi(ceili(delta / STEP), 1, MAX_STEPS)
	var dt: float = minf(delta, STEP * MAX_STEPS) / steps
	var stiff: float = 1.0 / sqrt(load_factor)
	var w_top: float = 32.0 * stiff
	var w_low: float = 20.0 * stiff
	var start: Transform3D = _frame_prev
	var q0: Quaternion = start.basis.get_rotation_quaternion()
	var q1: Quaternion = frame.basis.get_rotation_quaternion()
	# giro del pecho sobre su propio eje vertical: la mochila se queda atrás y después lo pasa
	var spin: Quaternion = q0.inverse() * q1
	if spin.w < 0.0:
		spin = -spin
	var yaw_in: float = clampf(2.0 * spin.y, -0.6, 0.6) / steps
	for i: int in steps:
		var t: float = float(i + 1) / steps
		var at: Transform3D = Transform3D(Basis(q0.slerp(q1, t)), start.origin.lerp(frame.origin, t))
		var before: float = float(i) / steps
		var last: Transform3D = Transform3D(Basis(q0.slerp(q1, before)), start.origin.lerp(frame.origin, before))
		# el peso con el cuerpo derecho ya está en el modelo: solo cuenta lo que cambia al inclinarse
		var weight: Vector3 = GRAVITY - at.basis * GRAVITY
		var goal_top: Vector3 = at * TOP
		var goal_low: Vector3 = at * LOW
		var vel_top: Vector3 = (goal_top - last * TOP) / dt
		var vel_low: Vector3 = (goal_low - last * LOW) / dt
		var side: Vector3 = at.basis.x                          # de costado las dos correas trabajan juntas: más firme
		_v_top += (weight - side * side.dot(_p_top - goal_top) * w_top * w_top * 1.2 + (goal_top - _p_top) * w_top * w_top + (vel_top - _v_top) * 2.0 * 0.42 * w_top) * dt
		_p_top += _v_top * dt
		_v_low += (weight - side * side.dot(_p_low - goal_low) * w_low * w_low * 2.0 + (goal_low + (_p_top - goal_top) * 0.7 - _p_low) * w_low * w_low + (vel_low - _v_low) * 2.0 * 0.36 * w_low) * dt
		_p_low += _v_low * dt
		var held: Array[Vector3] = _hold(at.basis, _p_top - goal_top, _v_top - vel_top, Vector3(-0.022, -0.024, -0.035), Vector3(0.022, 0.042, 0.004))
		_p_top = goal_top + held[0]
		_v_top = vel_top + held[1]
		held = _hold(at.basis, _p_low - goal_low, _v_low - vel_low, Vector3(-0.05, -0.035, -swing_out), Vector3(0.05, 0.05, 0.003))
		_p_low = goal_low + held[0]
		_v_low = vel_low + held[1]
		_yaw -= yaw_in
		_yaw_speed += (-_yaw * 169.0 * stiff * stiff - _yaw_speed * 2.0 * 0.34 * 13.0 * stiff) * dt
		_yaw = clampf(_yaw + _yaw_speed * dt, -0.16, 0.16)
	_frame_prev = frame


## Correas y espalda: no pasa de los topes, y al tocarlos rebota apenas.
func _hold(basis: Basis, offset: Vector3, speed: Vector3, low: Vector3, high: Vector3) -> Array[Vector3]:
	var inv: Basis = basis.inverse()
	var o: Vector3 = inv * offset
	var v: Vector3 = inv * speed
	for axis: int in 3:
		if o[axis] < low[axis]:
			o[axis] = low[axis]
			v[axis] = maxf(v[axis], -v[axis] * 0.2)
		elif o[axis] > high[axis]:
			o[axis] = high[axis]
			v[axis] = minf(v[axis], -v[axis] * 0.2)
	return [basis * o, basis * v]
