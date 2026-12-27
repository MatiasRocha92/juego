class_name VehicleManualControl
extends Node

## JUG-299 (D579): el jugador maneja un vehículo a mano desde la vista del artillero. Traduce los mandos (W/S, A/D, el
## movimiento del ratón y el gatillo) a los comandos de siempre de TrackedVehicle, su artillero y su lanzamisiles: la
## torreta gira a su velocidad real, las armas gastan su munición y valen los mismos bloqueos (conductor o artillero
## muertos, aro trabado, motor roto).
##
## La mira está en la torreta y mira hacia donde apunta el cañón. El ratón mueve la dirección pedida (`yaw`, `pitch`,
## mundo: queda quieta aunque el casco gire o cabecee) y la vista la sigue al ritmo de la torreta. El telémetro mide lo
## que hay en el centro y el cañón apunta a ese punto con la caída del proyectil corregida.
##
## La marcha ordenada en el mapa sigue hasta que el jugador toca W, A, S o D. Corre antes que el vehículo en cada paso.

signal ended(reason: String)
signal message(text: String)
signal took_wheel
signal weapon_changed

const LASER_RANGE: float = 3000.0
const GRAVITY: float = 9.8
## Sin nada en el centro, el cañón converge a esta distancia (m).
const OPEN_RANGE: float = 800.0
const RANGE_SPEED: float = 14.0
## Hacia atrás frena primero; por debajo de esta velocidad (m/s) ya cambia de marcha.
const GEAR_SPEED: float = 0.8
const IDLE_BRAKE: float = 0.55
const STILL_SPEED: float = 0.3


## Un arma o munición que se puede elegir.
class Slot extends RefCounted:
	var gun: VehicleGun
	var feed: int = 0
	var missile: VehicleMissileLauncher

	func label() -> String:
		if missile != null:
			return missile.definition.sight_label if not missile.definition.sight_label.is_empty() else missile.definition.short_name.to_upper()
		var definition := gun.feeds[feed]
		return definition.sight_label if not definition.sight_label.is_empty() else definition.short_name.to_upper()

	## Los que quedan listos (cinta puesta o misiles cargados); −1: no lleva cuenta.
	func ready() -> int:
		if missile != null:
			return missile.ready_count()
		if gun.feeds[feed].belt_rounds <= 0:
			return -1
		return gun.feed_left(feed).x

	func reserve() -> int:
		if missile != null:
			return missile.reserve
		return gun.feed_left(feed).y

	func capacity() -> int:
		return missile.loaded.size() if missile != null else gun.feeds[feed].belt_rounds

	func reloading() -> bool:
		if missile != null:
			return missile.state == VehicleMissileLauncher.State.RELOADING
		return gun.feed == feed and gun.is_reloading()


var vehicle: TrackedVehicle
var driver: VehicleDriver
var gunner: VehicleGunner
var slots: Array[Slot] = []
var slot: int = 0
## Mandos: adelante (+) o atrás (−), giro a la derecha (+) y gatillo.
var throttle: float = 0.0
var steer: float = 0.0
var trigger: bool = false
## Dirección pedida (mundo, rad): giro (0 = −Z, + a la izquierda) y elevación.
var yaw: float = 0.0
var pitch: float = 0.0
## Hacia dónde mira de verdad la mira en este paso y en el anterior.
var view_yaw: float = 0.0
var view_pitch: float = 0.0
## Cuánto puede adelantarse lo pedido a la vista (rad): lo pone la pantalla según el aumento.
var max_lead: float = 0.4
## Telémetro: metros hasta lo que hay en el centro (−1: nada) y qué es (vehículo, soldado o null).
var range_m: float = -1.0
var hit_point: Vector3 = Vector3.ZERO
var target: Node3D
## El jugador ya tomó la conducción.
var driving: bool = false
var _last_view := Vector2.ZERO
var _hull := Transform3D.IDENTITY
var _last_hull := Transform3D.IDENTITY
var _converge: float = OPEN_RANGE
var _own: Array[RID] = []
var _pull: bool = false


static func attach(target_vehicle: TrackedVehicle, its_driver: VehicleDriver, its_gunner: VehicleGunner) -> VehicleManualControl:
	var control := VehicleManualControl.new()
	control.name = "ManualControl"
	control.vehicle = target_vehicle
	control.driver = its_driver
	control.gunner = its_gunner
	target_vehicle.add_child(control)
	return control


func _ready() -> void:
	process_physics_priority = -1
	_build_slots()
	if gunner != null:
		gunner.hand_over()
	var launcher := vehicle.missile_launcher
	slot = 0
	for i in slots.size():
		if slots[i].gun == vehicle.active_gun() and slots[i].feed == vehicle.active_gun().feed:
			slot = i
	if launcher != null:
		launcher.reload_allowed = false
		if launcher.state != VehicleMissileLauncher.State.STOWED:
			slot = slots.size() - 1
			launcher.reload_allowed = true
	_own = MissileProjectiles.own_bodies(vehicle)
	_face_gun()
	_last_view = Vector2(view_yaw, view_pitch)
	_hull = vehicle.global_transform
	_last_hull = _hull
	_measure()


## Suelta el vehículo: gatillo suelto, mandos en cero, la torreta queda donde está.
func release() -> void:
	set_physics_process(false)
	if is_instance_valid(vehicle):
		vehicle.set_trigger(false)
		if driving:
			vehicle.set_drive(0.0, 0.0)
			vehicle.set_brake_amount(IDLE_BRAKE)
		vehicle.clear_aim()
		if vehicle.missile_launcher != null:
			vehicle.missile_launcher.reload_allowed = true
			if not vehicle.missile_launcher.is_busy():
				vehicle.missile_launcher.stow()
	queue_free()


## La razón por la que ya no se puede ver por esta mira; "" si se puede.
static func refusal_for(v: TrackedVehicle) -> String:
	if not is_instance_valid(v) or v.gun == null:
		return "el vehículo no tiene torreta con mira"
	if v.damage_model != null and v.damage_model.is_destroyed():
		return "el vehículo está destruido"
	if v.crew != null and v.crew.manned and v.crew.count() == 0:
		return "no hay nadie adentro"
	return ""


func can_drive() -> bool:
	return not vehicle.drive_locked


func can_fire() -> bool:
	return not vehicle.gun_locked


# --- Mandos --------------------------------------------------------------------------------

## Mueve la dirección pedida (rad): + a la derecha y + hacia arriba.
func turn(right: float, up: float) -> void:
	yaw = wrapf(yaw - right, -PI, PI)
	pitch = clampf(pitch + up, -PI * 0.45, PI * 0.45)
	_limit_lead()


func set_trigger(on: bool) -> void:
	if on and not trigger:
		_pull = true
	trigger = on


## Elige el arma `index`. false si no se puede ahora (misil en vuelo).
func select(index: int) -> bool:
	if index < 0 or index >= slots.size() or index == slot:
		return false
	var launcher := vehicle.missile_launcher
	if launcher != null and launcher.missile != null:
		message.emit("misil en vuelo: espera al impacto")
		return false
	trigger = false
	_pull = false
	vehicle.set_trigger(false)
	var chosen := slots[index]
	if launcher != null:
		launcher.reload_allowed = chosen.missile != null
		if chosen.missile == null:
			launcher.stow()
	if chosen.gun != null:
		vehicle.select_gun(null if chosen.gun == vehicle.gun else chosen.gun)
		chosen.gun.select_feed(chosen.feed)
	slot = index
	weapon_changed.emit()
	return true


func current() -> Slot:
	return slots[slot] if slot < slots.size() else null


func uses_missile() -> bool:
	return current() != null and current().missile != null


## Cadencia del arma elegida (en ronda).
func cycle_rate() -> void:
	if not uses_missile() and vehicle.active_gun() != null:
		vehicle.active_gun().cycle_fire_mode()


## El lanzamisiles manda la torreta (apunta, dispara o sigue al blanco).
func launcher_busy() -> bool:
	return vehicle.missile_launcher != null and vehicle.missile_launcher.is_busy()


# --- Mira ----------------------------------------------------------------------------------

static func direction_of(a_yaw: float, a_pitch: float) -> Vector3:
	return Vector3(-sin(a_yaw) * cos(a_pitch), sin(a_pitch), -cos(a_yaw) * cos(a_pitch))


## Dónde está la mira (mundo) con el casco en `hull`.
func sight_position(hull: Transform3D) -> Vector3:
	var turret := Transform3D(Basis(Vector3.UP, vehicle.state.turret_yaw), vehicle.rig.turret_pivot)
	return hull * turret * (vehicle.rig.gun_pivot + vehicle.definition.sight_offset)


## El casco entre los dos últimos pasos de física (`fraction` 0–1): la vista va suave a cualquier cantidad de cuadros.
func shown_hull(fraction: float) -> Transform3D:
	return _last_hull.interpolate_with(_hull, fraction)


## Hacia dónde mira la vista (giro y elevación, rad) en la parte `fraction` del paso de física.
func shown_view(fraction: float) -> Vector2:
	return Vector2(lerp_angle(_last_view.x, view_yaw, fraction), lerpf(_last_view.y, view_pitch, fraction))


## Cámara de la mira en la parte `fraction` del paso de física.
func sight_frame(fraction: float) -> Transform3D:
	var view := shown_view(fraction)
	return Transform3D(Basis(Vector3.UP, view.x) * Basis(Vector3.RIGHT, view.y), sight_position(shown_hull(fraction)))


## Giro de la torreta respecto del casco (rad, + a la derecha) y elevación del cañón (rad).
func turret_bearing() -> float:
	return -vehicle.state.turret_yaw


# --- Paso ----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var reason := refusal_for(vehicle)
	if not reason.is_empty():
		set_physics_process(false)
		ended.emit(reason)
		return
	_drive()
	_last_hull = _hull
	_hull = vehicle.global_transform
	_last_view = Vector2(view_yaw, view_pitch)
	if launcher_busy() or not can_fire():
		_face_gun()
	else:
		_follow_turret()
	_measure()
	_converge = lerpf(_converge, range_m if range_m > 0.0 else OPEN_RANGE, minf(RANGE_SPEED * delta, 1.0))
	if not can_fire():
		vehicle.clear_aim()
	elif not launcher_busy():
		vehicle.aim_at(_aim_point())
	_fire()
	_pull = false


## La vista va adonde llegó la torreta: lo pedido más lo que le falta girar.
func _follow_turret() -> void:
	var state := vehicle.state
	var behind := wrapf(state.turret_yaw - state.turret_yaw_target, -PI, PI)
	# Más allá de lo que suben o bajan los límites del cañón, lo pedido vuelve.
	pitch -= state.gun_pitch_wanted - state.gun_pitch_target
	view_yaw = wrapf(yaw + behind, -PI, PI)
	view_pitch = pitch + state.gun_pitch - state.gun_pitch_target
	_limit_lead()


func _limit_lead() -> void:
	yaw = wrapf(view_yaw + clampf(wrapf(yaw - view_yaw, -PI, PI), -max_lead, max_lead), -PI, PI)
	pitch = view_pitch + clampf(pitch - view_pitch, -max_lead, max_lead)


## La vista y lo pedido, sobre el caño.
func _face_gun() -> void:
	var axis := -vehicle.gun_frame().basis.z.normalized()
	view_yaw = atan2(-axis.x, -axis.z)
	view_pitch = asin(clampf(axis.y, -1.0, 1.0))
	yaw = view_yaw
	pitch = view_pitch


func _measure() -> void:
	var from := sight_position(vehicle.global_transform)
	var axis := direction_of(view_yaw, view_pitch)
	var query := PhysicsRayQueryParameters3D.create(from, from + axis * LASER_RANGE, VehicleProjectiles.HIT_MASK, _own)
	var hit := vehicle.get_world_3d().direct_space_state.intersect_ray(query)
	target = null
	if hit.is_empty():
		range_m = -1.0
		hit_point = from + axis * OPEN_RANGE
		return
	hit_point = hit["position"]
	range_m = from.distance_to(hit_point)
	var node := hit["collider"] as Node
	while node != null and not (node is TrackedVehicle or node is Soldier):
		node = node.get_parent()
	target = node as Node3D


## A dónde tiene que ir el cañón para que el tiro caiga donde está lo pedido.
func _aim_point() -> Vector3:
	var point := sight_position(vehicle.global_transform) + direction_of(yaw, pitch) * _converge
	var gun := vehicle.active_gun()
	if gun != null and not gun.mount_pivot.is_finite():
		var time := _converge / maxf(gun.definition.muzzle_velocity, 1.0)
		point.y += 0.5 * GRAVITY * time * time
	return point


func _fire() -> void:
	var launcher := vehicle.missile_launcher
	if not uses_missile():
		vehicle.set_trigger(trigger and can_fire())
		if _pull:
			if not can_fire():
				message.emit("sin artillero: no dispara")
			elif vehicle.active_gun().is_empty():
				message.emit("sin munición")
		return
	# Terminado el tiro, la torreta vuelve a la mano del jugador.
	if launcher.is_following() and not launcher.is_busy():
		launcher.release_target()
	if launcher.state == VehicleMissileLauncher.State.STOWED and can_fire() and launcher.ready_count() > 0 \
			and vehicle.linear_velocity.length() < STILL_SPEED:
		launcher.raise()
	if not _pull:
		return
	if launcher.state == VehicleMissileLauncher.State.AIMING:
		launcher.release_target()
		message.emit("tiro cancelado")
	elif not launcher.is_busy():
		var marked := target as TrackedVehicle
		if range_m < 0.0:
			message.emit("no hay blanco en el centro")
			return
		var reason := launcher.refusal_for(hit_point, marked)
		if reason.is_empty() and vehicle.linear_velocity.length() > VehicleMissileLauncher.MOVING_SPEED:
			reason = "para el vehículo antes de tirar el misil"
		if not reason.is_empty():
			message.emit(reason)
			return
		gunner.fire_missile(hit_point, marked)


func _drive() -> void:
	var wants := absf(throttle) > 0.05 or absf(steer) > 0.05
	if not driving:
		if not wants:
			return
		driving = true
		if driver != null:
			driver.hand_over()
		took_wheel.emit()
	var speed := vehicle.forward_speed()
	if throttle > 0.05 and speed > -GEAR_SPEED or throttle < -0.05 and speed < GEAR_SPEED:
		vehicle.set_brake_amount(0.0)
		vehicle.set_drive(throttle, steer)
	else:
		# Pide lo contrario de lo que anda: frena a fondo. Sin acelerador, se va parando solo.
		vehicle.set_brake_amount(1.0 if absf(throttle) > 0.05 else IDLE_BRAKE)
		vehicle.set_drive(0.0, steer)


func _build_slots() -> void:
	slots.clear()
	var guns: Array[VehicleGun] = [vehicle.gun]
	guns.append_array(vehicle.extra_guns())
	for gun in guns:
		for i in gun.feeds.size():
			var entry := Slot.new()
			entry.gun = gun
			entry.feed = i
			slots.append(entry)
	if vehicle.missile_launcher != null:
		var entry := Slot.new()
		entry.missile = vehicle.missile_launcher
		slots.append(entry)
