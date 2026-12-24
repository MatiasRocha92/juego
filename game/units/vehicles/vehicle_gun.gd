class_name VehicleGun
extends Node

## Arma principal de un vehículo (JUG-214, D452): cadencia, gatillo, disparo, retroceso y vainas.
## Es dueña del estado del arma; la ficha (VehicleWeaponDefinition) no cambia. Dispara en el paso de
## física del vehículo (reloj de 60 Hz): saca el proyectil por la boca a lo largo del caño (con la
## velocidad del vehículo y una dispersión chica), aplica al casco el impulso real del disparo en el
## muñón y expulsa la vaina por el mantelete. Lo que se ve y se oye (fogonazo, humo, sacudida,
## sonido) sale de la señal `fired`. Comandos: set_fire_mode, cycle_fire_mode, set_trigger.

signal fired(muzzle: Transform3D, direction: Vector3)

var definition: VehicleWeaponDefinition
var vehicle: TrackedVehicle
## Proyectiles y vainas (los da el mapa; si faltan se crean al primer disparo).
var projectiles: VehicleProjectiles
var cases: CaseEjector
var fire_mode: int = 2
var trigger: bool = false
var shots_fired: int = 0
## Segundos desde el último disparo (retroceso); INF si todavía no disparó.
var seconds_since_shot: float = INF
## Último impulso aplicado al casco (N·s, mundo) y dónde (mundo).
var last_impulse: Vector3 = Vector3.ZERO
var last_impulse_point: Vector3 = Vector3.ZERO
## Última vaina: dónde nació y con qué velocidad (pruebas).
var last_case_origin: Vector3 = Vector3.ZERO
var last_case_velocity: Vector3 = Vector3.ZERO
var last_case: RigidBody3D
var _cooldown: int = 0
var _single_latch: bool = false
var _rng := RandomNumberGenerator.new()


func setup(weapon: VehicleWeaponDefinition, owner_vehicle: TrackedVehicle, rng_seed: int = 0) -> void:
	definition = weapon
	vehicle = owner_vehicle
	fire_mode = weapon.fire_modes_rpm.size() - 1
	_rng.seed = rng_seed if rng_seed != 0 else hash(owner_vehicle.entity_id)


func set_fire_mode(mode: int) -> void:
	fire_mode = clampi(mode, 0, definition.fire_modes_rpm.size() - 1)


func cycle_fire_mode() -> void:
	set_fire_mode((fire_mode + 1) % definition.fire_modes_rpm.size())


func fire_mode_name() -> String:
	return definition.fire_mode_names[fire_mode] if fire_mode < definition.fire_mode_names.size() else str(fire_mode)


## Gatillo apretado o suelto. Tiro a tiro: un disparo por cada apretada.
func set_trigger(on: bool) -> void:
	trigger = on
	if not on:
		_single_latch = false


func physics_step(delta: float) -> void:
	seconds_since_shot += delta
	if _cooldown > 0:
		_cooldown -= 1
	# JUG-226: sin artillero capaz (o el vehículo destruido) no dispara.
	if not trigger or _cooldown > 0 or vehicle.gun_locked:
		return
	var interval := definition.interval_ticks(fire_mode)
	if interval == 0:
		if _single_latch:
			return
		_single_latch = true
	_fire()
	_cooldown = interval


## Cuánto está el caño hacia atrás ahora (m): sube a `recoil_travel` en ~14 ms y vuelve
## amortiguado (crítico) en `recoil_return_seconds`.
func recoil_offset() -> float:
	if seconds_since_shot == INF:
		return 0.0
	var omega := 5.6 / maxf(definition.recoil_return_seconds, 0.01)
	var x := omega * seconds_since_shot
	if x > 12.0:
		return 0.0
	return definition.recoil_travel * x * exp(1.0 - x)


func _fire() -> void:
	var frame := vehicle.gun_frame()
	var muzzle := frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -vehicle.rig.gun_length))
	var axis := -frame.basis.z.normalized()
	# Dispersión: desvío normal en dos ejes perpendiculares al caño.
	var spread := definition.dispersion_mrad * 0.001 * vehicle.gun_spread_factor
	var direction := (axis + frame.basis.x.normalized() * _rng.randfn(0.0, spread)
		+ frame.basis.y.normalized() * _rng.randfn(0.0, spread)).normalized()
	var com := vehicle.global_transform * vehicle.rig.center_of_mass
	var carrier := vehicle.linear_velocity + vehicle.angular_velocity.cross(muzzle.origin - com)
	_ensure_services()
	projectiles.fire(definition, muzzle.origin, direction * definition.muzzle_velocity + carrier, vehicle.entity_id, vehicle.get_rid())
	# Retroceso: el impulso del disparo (proyectil + gases) en el muñón, hacia atrás por el caño.
	last_impulse = -axis * definition.recoil_impulse()
	last_impulse_point = frame.origin
	vehicle.apply_impulse(last_impulse, frame.origin - vehicle.global_position)
	_eject_case(frame, carrier)
	shots_fired += 1
	seconds_since_shot = 0.0
	fired.emit(muzzle, direction)


func _eject_case(frame: Transform3D, carrier: Vector3) -> void:
	var offset := vehicle.rig.case_eject_offset if vehicle.rig.has_case_eject else definition.case_eject_offset
	var local_direction := vehicle.rig.case_eject_direction if vehicle.rig.has_case_eject else definition.case_eject_direction
	var origin := frame * offset
	var direction := (frame.basis * local_direction).normalized()
	var speed := definition.case_eject_speed * _rng.randf_range(0.85, 1.15)
	last_case_origin = origin
	last_case_velocity = carrier + direction * speed
	var spin := frame.basis.x.normalized() * definition.case_spin * _rng.randf_range(0.7, 1.3) \
		+ frame.basis.y.normalized() * _rng.randf_range(-5.0, 5.0)
	# La vaina sale a lo largo del caño (su Z con la del cañón).
	last_case = cases.eject(Transform3D(frame.basis.orthonormalized(), origin), last_case_velocity, spin)


func _ensure_services() -> void:
	var parent := vehicle.debris_parent if vehicle.debris_parent != null else vehicle.get_parent() as Node3D
	if projectiles == null:
		projectiles = VehicleProjectiles.new()
		projectiles.name = "%sProjectiles" % vehicle.name
		parent.add_child(projectiles)
	if cases == null:
		cases = CaseEjector.new()
		cases.name = "%sCases" % vehicle.name
		parent.add_child(cases)
		cases.setup(definition, vehicle.rig.case_scene)
