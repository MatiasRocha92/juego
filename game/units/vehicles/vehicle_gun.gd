class_name VehicleGun
extends Node

## Arma principal de un vehículo (JUG-214, D452): cadencia, gatillo, disparo, retroceso y vainas.
## Es dueña del estado del arma; la ficha (VehicleWeaponDefinition) no cambia. Dispara en el paso de
## física del vehículo (reloj de 60 Hz): saca el proyectil por la boca a lo largo del caño (con la
## velocidad del vehículo y una dispersión chica), aplica al casco el impulso real del disparo en el
## muñón y expulsa la vaina por el mantelete. Lo que se ve y se oye (fogonazo, humo, sacudida,
## sonido) sale de la señal `fired`. Comandos: set_fire_mode, cycle_fire_mode, set_trigger.

signal fired(muzzle: Transform3D, direction: Vector3)

const GRAVITY: float = 9.8

var definition: VehicleWeaponDefinition
var vehicle: TrackedVehicle
## Proyectiles y vainas (los da el mapa; si faltan se crean al primer disparo).
var projectiles: VehicleProjectiles
var cases: CaseEjector
var fire_mode: int = 2
var trigger: bool = false
## JUG-291: boca en el sistema del cañón (INF: la punta del caño del rig).
var muzzle_offset: Vector3 = Vector3.INF
## JUG-295: montaje propio (lanzagranadas de la torreta): muñón respecto del aro (INF: tira por el sistema del cañón) y su
## elevación (rad). Tira en parábola: el montaje sube lo que haga falta para que la granada caiga en el punto.
var mount_pivot: Vector3 = Vector3.INF
var mount_pitch: float = 0.0
## JUG-291: cinta puesta, reserva y segundos que faltan de cambiarla (solo si la ficha da `belt_rounds`).
var belt_left: int = 0
var reserve_left: int = 0
var reload_left: float = 0.0
var reload_count: int = 0
## JUG-292: municiones que lleva (las demás, `second_feed` de cada ficha), la elegida y cuánto queda de la otra
## ([cinta, reserva] por munición). `definition` es siempre la elegida.
var feeds: Array[VehicleWeaponDefinition] = []
var feed: int = 0
var _feed_left: Array[Vector2i] = []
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
	feeds = weapon.all_feeds()
	refill()
	_rng.seed = rng_seed if rng_seed != 0 else hash(owner_vehicle.entity_id)


func set_fire_mode(mode: int) -> void:
	fire_mode = clampi(mode, 0, definition.fire_modes_rpm.size() - 1)


func cycle_fire_mode() -> void:
	set_fire_mode((fire_mode + 1) % definition.fire_modes_rpm.size())


func fire_mode_name() -> String:
	return definition.fire_mode_names[fire_mode] if fire_mode < definition.fire_mode_names.size() else str(fire_mode)


## JUG-292: elige la munición `index` (cambio inmediato, como en un cañón de doble alimentación).
func select_feed(index: int) -> void:
	index = clampi(index, 0, feeds.size() - 1)
	if index == feed:
		return
	_feed_left[feed] = Vector2i(belt_left, reserve_left)
	feed = index
	definition = feeds[feed]
	belt_left = _feed_left[feed].x
	reserve_left = _feed_left[feed].y
	reload_left = definition.reload_seconds if definition.belt_rounds > 0 and belt_left <= 0 and reserve_left > 0 else 0.0


## JUG-291: munición completa.
func refill() -> void:
	_feed_left.clear()
	for weapon in feeds:
		_feed_left.append(Vector2i(weapon.belt_rounds, weapon.reserve_rounds))
	belt_left = definition.belt_rounds
	reserve_left = definition.reserve_rounds
	reload_left = 0.0


## JUG-299: (cinta, reserva) de la munición `index`.
func feed_left(index: int) -> Vector2i:
	return Vector2i(belt_left, reserve_left) if index == feed else _feed_left[index]


func is_reloading() -> bool:
	return reload_left > 0.0


## Sin una sola bala (las fichas sin cinta no se agotan).
func is_empty() -> bool:
	return definition.belt_rounds > 0 and belt_left <= 0 and reserve_left <= 0


## «50 + 450», «cambiando cinta…» o "" si no lleva cuenta.
func ammo_text() -> String:
	if definition.belt_rounds <= 0:
		return ""
	if is_empty():
		return "sin munición"
	if is_reloading():
		return "cambiando cinta (%.0f s) · quedan %d" % [ceilf(reload_left), reserve_left]
	return "%d + %d" % [belt_left, reserve_left] if definition.reserve_rounds > 0 else str(belt_left)


## Gatillo apretado o suelto. Tiro a tiro: un disparo por cada apretada.
func set_trigger(on: bool) -> void:
	trigger = on
	if not on:
		_single_latch = false


## JUG-295: sistema del arma (mundo): el del cañón o el de su montaje; −Z a lo largo del tubo.
func frame() -> Transform3D:
	if not mount_pivot.is_finite():
		return vehicle.gun_frame()
	return _mount_base() * Transform3D(Basis(Vector3.RIGHT, mount_pitch), Vector3.ZERO)


func muzzle_offset_or_barrel() -> Vector3:
	return muzzle_offset if muzzle_offset.is_finite() else Vector3(0.0, 0.0, -vehicle.rig.gun_length)


## JUG-295: ángulo (grados) entre el tubo y hacia donde tiene que mirar para pegarle a `point`.
func aim_error_degrees(point: Vector3) -> float:
	var at := frame()
	if muzzle_offset.is_finite():
		# JUG-291: la coaxial está corrida del cañón: se mide desde su boca.
		at.origin = at * muzzle_offset
	var wanted := point - at.origin
	if wanted.length() < 0.01:
		return 0.0
	if mount_pivot.is_finite():
		var flat := Vector3(wanted.x, 0.0, wanted.z)
		wanted = flat.normalized() * cos(lob_angle(point)) + Vector3.UP * sin(lob_angle(point))
	return rad_to_deg((-at.basis.z).normalized().angle_to(wanted.normalized()))


## JUG-295: ángulo de tiro (rad sobre el horizonte) de la parábola tendida que pasa por `point`; fuera de alcance, 45°.
func lob_angle(point: Vector3) -> float:
	var rel := point - _mount_base().origin
	var d := maxf(Vector2(rel.x, rel.z).length(), 0.1)
	var v2 := definition.muzzle_velocity * definition.muzzle_velocity
	var root := v2 * v2 - GRAVITY * (GRAVITY * d * d + 2.0 * rel.y * v2)
	return atan((v2 - sqrt(root)) / (GRAVITY * d)) if root > 0.0 else PI * 0.25


func _mount_base() -> Transform3D:
	return vehicle.global_transform * Transform3D(Basis(Vector3.UP, vehicle.state.turret_yaw), vehicle.rig.turret_pivot + Basis(Vector3.UP, vehicle.state.turret_yaw) * mount_pivot)


## El montaje sigue el punto al que apunta la torreta si es el arma elegida; si no, vuelve a la horizontal.
func _step_mount(delta: float) -> void:
	var wanted := 0.0
	if vehicle.state.has_aim and vehicle.active_gun() == self:
		var lob := lob_angle(vehicle.state.aim_point)
		var flat := vehicle.state.aim_point - _mount_base().origin
		flat.y = 0.0
		var local := _mount_base().basis.inverse() * (flat.normalized() * cos(lob) + Vector3.UP * sin(lob))
		wanted = atan2(local.y, Vector2(local.x, local.z).length())
	wanted = clampf(wanted, deg_to_rad(definition.mount_elevation_deg.x), deg_to_rad(definition.mount_elevation_deg.y))
	mount_pitch = move_toward(mount_pitch, wanted, deg_to_rad(definition.mount_speed_deg) * delta)


func physics_step(delta: float) -> void:
	if mount_pivot.is_finite():
		_step_mount(delta)
	seconds_since_shot += delta
	if _cooldown > 0:
		_cooldown -= 1
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			reload_left = 0.0
			belt_left = mini(definition.belt_rounds, reserve_left)
			reserve_left -= belt_left
			reload_count += 1
	if definition.belt_rounds > 0 and belt_left <= 0:
		return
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
	var frame := frame()
	var muzzle := frame * Transform3D(Basis.IDENTITY, muzzle_offset_or_barrel())
	var axis := -frame.basis.z.normalized()
	# Dispersión: desvío normal en dos ejes perpendiculares al caño.
	var spread := definition.dispersion_mrad * 0.001 * vehicle.gun_spread_factor
	var direction := (axis + frame.basis.x.normalized() * _rng.randfn(0.0, spread)
		+ frame.basis.y.normalized() * _rng.randfn(0.0, spread)).normalized()
	var com := vehicle.global_transform * vehicle.rig.center_of_mass
	var carrier := vehicle.linear_velocity + vehicle.angular_velocity.cross(muzzle.origin - com)
	_ensure_services()
	if definition.belt_rounds > 0:
		belt_left -= 1
		if belt_left <= 0 and reserve_left > 0:
			reload_left = definition.reload_seconds
	projectiles.fire(definition, muzzle.origin, direction * definition.muzzle_velocity + carrier, vehicle.entity_id, vehicle.get_rid(),
		shots_fired % maxi(definition.tracer_every, 1) == 0)
	# Retroceso: el impulso del disparo (proyectil + gases) en el muñón, hacia atrás por el caño.
	last_impulse = -axis * definition.recoil_impulse()
	last_impulse_point = frame.origin
	vehicle.apply_impulse(last_impulse, frame.origin - vehicle.global_position)
	if definition.case_length > 0.0:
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
	if cases == null and definition.case_length > 0.0:
		cases = CaseEjector.new()
		cases.name = "%sCases" % vehicle.name
		parent.add_child(cases)
		cases.setup(definition, vehicle.rig.case_scene)
