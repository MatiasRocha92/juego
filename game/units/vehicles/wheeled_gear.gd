class_name WheeledGear
extends RefCounted

## JUG-291 (D553): rodaje de un vehículo de ruedas (BTR-82A, 8×8). Lo llama TrackedVehicle en su paso de física, con
## los apoyos y las cargas de la suspensión ya resueltos (la suspensión es la misma que la de las orugas). Calcula y
## aplica la dirección, la tracción y el agarre de cada rueda:
## - el giro pedido (−1…1) es una curvatura: a fondo, el radio mínimo de la ficha; rápido, la que deja la aceleración
##   lateral máxima. Cada rueda que dobla toma su ángulo de Ackermann alrededor del eje medio de las que no doblan. El
##   volante tarda en girar (`wheel_steer_rate_deg`). Quieto no puede girar;
## - una sola velocidad pedida para todas (motor y diferenciales), con la misma rampa, potencia y sacudida que la oruga;
## - cada rueda empuja y agarra a lo largo de su propio rumbo: el vehículo dobla porque las ruedas de adelante lo llevan.

## Velocidad (m/s) por debajo de la cual el sentido de marcha es el del acelerador.
const DIRECTION_SPEED: float = 0.4

var vehicle: TrackedVehicle
## Curvatura actual del volante (1/m, + a la derecha marchando adelante) y ángulo de cada rueda de rodaje (rad, + derecha).
var curvature: float = 0.0
var wheel_angles := PackedFloat32Array()
var _ramp_speed: float = 0.0
var _ramp_accel: float = 0.0
var _last_force: float = 0.0
## Eje (z del casco) alrededor del que gira y brazo del primer eje.
var _turn_z: float = 0.0
var _front_arm: float = 1.0


func _init(owner: TrackedVehicle) -> void:
	vehicle = owner
	wheel_angles.resize(owner.road_wheels.size())
	var fixed := 0
	var front := INF
	for wheel in owner.road_wheels:
		front = minf(front, wheel.center.z)
		if not wheel.steered:
			_turn_z += wheel.center.z
			fixed += 1
	_turn_z = _turn_z / fixed if fixed > 0 else owner.rig.road_wheel_mid_z()
	_front_arm = maxf(0.5, _turn_z - front)


func reset() -> void:
	curvature = 0.0
	wheel_angles.fill(0.0)
	_ramp_speed = 0.0
	_ramp_accel = 0.0
	_last_force = 0.0


## Ángulo (rad) de una rueda en (`x`, `z`) del casco para girar con curvatura `kappa`.
func wheel_angle(kappa: float, x: float, z: float) -> float:
	return atan(kappa * (_turn_z - z) / maxf(1.0 - kappa * x, 0.2))


func step(delta: float, points: PackedVector3Array, loads: PackedFloat32Array, total_load: float) -> void:
	var definition := vehicle.definition
	var state := vehicle.state
	var xf := vehicle.global_transform
	var up := xf.basis.y.normalized()
	var forward := -xf.basis.z.normalized()
	var com := xf * vehicle.rig.center_of_mass
	var lv := vehicle.linear_velocity
	var av := vehicle.angular_velocity
	var speed := vehicle.forward_speed()
	_step_steering(delta, speed)
	var target := _step_ramp(delta, speed)
	# Fuerza total del motor o el freno.
	var mass := vehicle.mass
	var grip := 0.0
	var tires := vehicle.tires if vehicle.tires != null and vehicle.tires.any_damaged else null
	for i in loads.size():
		grip += loads[i] * (tires.grip(i) if tires != null else 1.0)
	var limit := definition.track_grip * grip
	var force := 0.0
	var holding := absf(target) < TrackedVehicle.HOLD_SPEED and absf(speed) < TrackedVehicle.HOLD_ENGAGE_SPEED
	if holding:
		force = clampf(-speed * mass / delta * TrackedVehicle.STICK_FACTOR, -limit, limit)
	else:
		force = clampf(mass * (_ramp_accel + definition.track_speed_gain * (target - speed)), -limit, limit)
		if not (force * speed < 0.0 and absf(speed) > 0.1):
			var budget := definition.engine_power_kw * 1000.0 * vehicle.engine_factor
			force *= minf(1.0, budget / maxf(absf(force) * maxf(absf(speed), 1.5), 1.0))
		var drag := 0.0
		for i in loads.size():
			drag += loads[i] * definition.rolling_resistance
		force -= signf(speed) * drag * minf(1.0, absf(speed) / TrackedVehicle.ROLL_SMOOTH_SPEED)
		var jerk := definition.max_jerk * mass * delta
		force = clampf(force, _last_force - jerk, _last_force + jerk)
	_last_force = force
	for side in 2:
		var x := vehicle.rig.track_x(-1 if side == 0 else 1)
		state.track_speed[side] = speed + vehicle.yaw_rate() * x
		state.track_force[side] = force * 0.5
		state.track_phase[side] += state.track_speed[side] * delta
	if total_load <= 0.0:
		return
	for i in loads.size():
		if loads[i] <= 0.0:
			continue
		var share := loads[i] / total_load
		var push := force * share
		# JUG-293: la rueda rota empuja menos (las otras más) y roza en su lugar: el vehículo tira hacia ese lado.
		var side_grip := 1.0
		if tires != null:
			side_grip = tires.lateral(i)
			push = force * loads[i] * tires.grip(i) / maxf(grip, 1.0)
			if not holding:
				push -= signf(speed) * tires.drag(i) * loads[i] * minf(1.0, absf(speed) / TrackedVehicle.ROLL_SMOOTH_SPEED)
		var heading := forward.rotated(up, -wheel_angles[i])
		var across := heading.cross(up).normalized()
		var velocity := lv + av.cross(points[i] - com)
		var lateral_limit := definition.lateral_grip * loads[i] * side_grip
		var lateral := clampf(-velocity.dot(across) * mass * share / delta * TrackedVehicle.STICK_FACTOR,
			-lateral_limit, lateral_limit)
		var lift := (com - points[i]).dot(up)
		vehicle.apply_force(heading * push, points[i] + up * (lift * definition.anti_pitch) - vehicle.global_position)
		vehicle.apply_force(across * lateral, points[i] + up * (lift * definition.anti_roll_lateral) - vehicle.global_position)


func _step_steering(delta: float, speed: float) -> void:
	var definition := vehicle.definition
	var state := vehicle.state
	var direction := signf(speed) if absf(speed) > DIRECTION_SPEED else (signf(state.throttle) if absf(state.throttle) > 0.01 else 1.0)
	var top := definition.max_yaw_rate(speed) / maxf(absf(speed), 1.0)
	var wanted := 0.0 if vehicle.drive_locked else state.steer * top * direction * vehicle.steer_factor
	if vehicle.tires != null and absf(speed) > DIRECTION_SPEED:
		# Hacia el lado que roza más; en reversa, también hacia ese lado.
		wanted += vehicle.tires.pull * signf(speed)
	var rate := deg_to_rad(definition.wheel_steer_rate_deg) / _front_arm
	curvature = move_toward(curvature, wanted, rate * delta)
	for i in vehicle.road_wheels.size():
		var wheel := vehicle.road_wheels[i]
		wheel_angles[i] = wheel_angle(curvature, wheel.center.x, wheel.center.z) if wheel.steered else 0.0


## Velocidad pedida (m/s) con rampa: mismas reglas que la oruga (TrackedVehicle._track_targets).
func _step_ramp(delta: float, speed: float) -> float:
	var definition := vehicle.definition
	var state := vehicle.state
	var braking := state.brake or vehicle.drive_locked
	var goal := 0.0
	if not braking:
		goal = state.throttle * vehicle.top_speed(state.throttle < 0.0)
		goal *= 1.0 - definition.turn_speed_loss * absf(state.steer)
	var slowing := absf(goal) < absf(_ramp_speed) or signf(goal) != signf(_ramp_speed)
	var rate := definition.max_acceleration * vehicle.accel_factor
	if slowing:
		if braking or absf(state.throttle) > 0.05 and signf(state.throttle) != signf(_ramp_speed):
			rate = definition.max_braking
		else:
			rate = maxf(definition.coast_deceleration, definition.max_braking * state.brake_amount)
	var next := move_toward(_ramp_speed, goal, rate * delta)
	next = clampf(next, speed - TrackedVehicle.RAMP_LEAD, speed + TrackedVehicle.RAMP_LEAD)
	_ramp_accel = clampf((next - _ramp_speed) / delta, -definition.max_braking, definition.max_braking)
	_ramp_speed = next
	return next
