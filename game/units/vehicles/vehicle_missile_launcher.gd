class_name VehicleMissileLauncher
extends Node

## JUG-286: lanzador de misiles de un vehículo (caja TOW del Bradley). Se levanta al pedir un tiro, apunta con la torreta,
## espera el retardo del gatillo, dispara y atiende el misil hasta el impacto. Reglas del manual: quieto, casco con menos
## de 10° de inclinación, blanco entre 65 y 3750 m y a la vista. Se niega si hay soldados propios en el rebufo cercano.
## Moverse baja la caja; con un misil en vuelo, lo pierde. Vacío y quieto, recarga solo desde la reserva.
## JUG-290 (D552): con un vehículo de blanco, la torreta lo sigue antes, durante y después del tiro, también en marcha. Si lo tapan
## o el propio vehículo se mueve, el tiro espera y sale en cuanto se puede. Lo suelta al destruirlo, al cancelar o con otra orden.

signal fired(muzzle: Transform3D, definition: MissileDefinition)
signal refused(reason: String)
signal impacted(result: Dictionary)

enum State { STOWED, READY, AIMING, TRIGGERED, ATTENDING, RELOADING }

const STATE_NAMES: PackedStringArray = ["guardado", "levantado", "apuntando", "disparando", "guiando", "recargando"]
const AIM_TIMEOUT: float = 12.0
const AIM_TOLERANCE_DEG: float = 0.8
const STILL_SPEED: float = 0.3
const MOVING_SPEED: float = 1.2
const RELOAD_WAIT: float = 3.0
const SIGHT_MASK: int = 1 | (1 << 6)
## JUG-296: otro vehículo en el camino recibiría el misil.
const VEHICLES_MASK: int = TrackedVehicle.VEHICLE_LAYER | TrackedVehicle.TURRET_LAYER
## Lo que el rayo puede quedarse corto del blanco y contar como a la vista (m).
const SIGHT_SLACK: float = 3.0
## Cada cuánto vuelve a mirar si el blanco que sigue está a tiro (s).
const CHECK_EVERY: float = 0.25

var definition: MissileDefinition
var vehicle: TrackedVehicle
var projectiles: MissileProjectiles
var registry: EntityRegistry
var faction_id: String = ""
var state: State = State.STOWED
## Por tubo del rig.
var loaded: Array[bool] = []
var reserve: int = 0
## 0 guardada, 1 levantada; elevación en rad.
var raised: float = 0.0
var elevation: float = 0.0
var last_refusal: String = ""
## JUG-299: falso mientras el jugador usa el cañón a mano: no gira la torreta para recargar.
var reload_allowed: bool = true
var missile: MissileProjectiles.Missile
var _want_up: bool = false
var _target: TrackedVehicle
## Lo pidieron ya destruido: se le tira igual, pero no se lo sigue.
var _wreck: bool = false
## Por qué espera el tiro ("" si nada lo frena) y cuánto falta para volver a mirar.
var _hold: String = ""
var _check: float = 0.0
var _point: Vector3
var _timer: float = 0.0
var _node: Node3D
var _rest: Transform3D
var _pivot: Vector3
var _raised_angle: float = -PI * 0.5
var _tubes: PackedVector3Array = []
var _inside: Array[Node3D] = []
## JUG-295: tapas de los tubos sellados («caps» del rig): se van con el misil y vuelven al cargar.
var _caps: Array[Node3D] = []


## false si el vehículo no tiene la caja en su rig o en su modelo.
func setup(missile_definition: MissileDefinition, owner_vehicle: TrackedVehicle, node: Node3D, rig_data: Dictionary) -> bool:
	if node == null or not rig_data.has("tubes"):
		return false
	definition = missile_definition
	vehicle = owner_vehicle
	reserve = definition.reserve
	_node = node
	_rest = node.transform
	_pivot = _vector(rig_data["pivot"]) - vehicle.rig.turret_pivot
	_raised_angle = deg_to_rad(float(rig_data.get("raised_rotation_z_deg", -90.0)))
	for tube: Array in rig_data["tubes"]:
		_tubes.append(_vector(tube))
	for tube in _tubes:
		var body := (load(definition.model_path) as PackedScene).instantiate() as Node3D
		# Guardado en el tubo: sin alas ni sonda a la vista.
		for part in body.find_children("*", "Node3D", true, false):
			if part.name.begins_with("Wing") or part.name.begins_with("Fin") or part.name == "Probe":
				(part as Node3D).visible = false
		body.position = tube
		body.scale = Vector3.ONE * 0.92
		node.add_child(body)
		_inside.append(body)
		loaded.append(true)
	for cap: Variant in rig_data.get("caps", []):
		_caps.append(TrackedVehicle._model_node(node, String(cap)))
	return true


static func _vector(value: Variant) -> Vector3:
	var a := value as Array
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func ready_count() -> int:
	return loaded.count(true)


func is_busy() -> bool:
	return state == State.AIMING or state == State.TRIGGERED or state == State.ATTENDING


func status_text() -> String:
	var text := "%d listos · %d de reserva · %s" % [ready_count(), reserve, STATE_NAMES[state]]
	if state == State.RELOADING:
		text += " (%.0f s)" % maxf(definition.reload_seconds - _timer, 0.0)
	elif state == State.AIMING and raised < 1.0:
		text += " (levantando)"
	if state == State.AIMING and not _hold.is_empty():
		text += " (espera: %s)" % _hold
	if is_following():
		text += " · sigue a %s" % _target.entity_id
	return text


## JUG-290: la torreta sigue a un vehículo.
func is_following() -> bool:
	return is_instance_valid(_target) and not _wreck


## La torreta sigue a `target` sin tirar (el tiro se negó, pero ya lo tiene marcado).
func follow(target: TrackedVehicle) -> void:
	if not is_busy() and target != null and target != vehicle and not _is_destroyed(target):
		_target = target
		_wreck = false


## Suelta el blanco (y el tiro que esperaba). Con un misil en vuelo no hace nada.
func release_target() -> void:
	if state == State.TRIGGERED or state == State.ATTENDING:
		return
	if state == State.AIMING:
		state = State.READY
	_target = null
	_hold = ""
	_timer = 0.0


static func _is_destroyed(target: TrackedVehicle) -> bool:
	return target.damage_model != null and target.damage_model.is_destroyed()


## Levanta la caja sin disparar.
func raise() -> void:
	if state == State.STOWED:
		state = State.READY
	_want_up = true


## Baja la caja; cancela el tiro (y pierde el misil en vuelo) o la recarga.
func stow(keep_target: bool = false) -> void:
	var followed := _target if keep_target and is_following() else null
	_abandon()
	_target = followed
	state = State.STOWED
	_want_up = false


## Por qué no se puede tirar a `point` ahora; "" si se puede. No mira lo que se arregla solo (caja abajo, torreta).
func refusal_for(point: Vector3, target: TrackedVehicle = null) -> String:
	# Mientras espera se puede cambiar de blanco.
	if is_busy() and not (state == State.AIMING and target != _target):
		return "ya está disparando"
	if vehicle.gun_locked or vehicle.turret_locked:
		return "sin artillero o con la torreta trabada"
	if ready_count() == 0:
		return "recargando" if reserve > 0 else "sin misiles"
	return _blocked(point, target)


## Lo que puede arreglarse solo si el blanco o el vehículo se mueven.
func _blocked(point: Vector3, target: TrackedVehicle) -> String:
	var distance := vehicle.global_position.distance_to(point)
	if distance < definition.min_range_m:
		return "blanco muy cerca (%.0f m; mínimo %.0f)" % [distance, definition.min_range_m]
	if distance > definition.max_range_m:
		return "blanco fuera de alcance"
	if rad_to_deg(vehicle.global_transform.basis.y.angle_to(Vector3.UP)) > definition.max_slope_deg:
		return "terreno muy inclinado (máximo %.0f°)" % definition.max_slope_deg
	if not _in_sight(point, target):
		return "algo tapa el blanco"
	if not _in_sight(point, target, VEHICLES_MASK):
		return "otro vehículo está en el medio"
	return ""


## Pide un misil contra `target` (o el punto). false y `refused` si no se puede.
func engage(point: Vector3, target: TrackedVehicle = null) -> bool:
	var reason := refusal_for(point, target)
	if not reason.is_empty():
		_refuse(reason)
		return false
	_point = point
	_target = target
	_wreck = target != null and _is_destroyed(target)
	_hold = ""
	_check = 0.0
	state = State.AIMING
	_want_up = true
	_timer = 0.0
	vehicle.aim_at(point)
	return true


func physics_step(delta: float) -> void:
	_timer += delta
	var speed := vehicle.linear_velocity.length()
	if speed > MOVING_SPEED and _want_up and state != State.AIMING:
		if state == State.ATTENDING:
			refused.emit("el vehículo se movió: se perdió el misil")
		stow(true)
	if state == State.AIMING and is_following():
		_want_up = speed <= MOVING_SPEED
	if vehicle.gun_locked and state != State.STOWED:
		stow()
	raised = move_toward(raised, 1.0 if _want_up else 0.0, delta / definition.raise_seconds)
	var wanted := 0.0
	match state:
		State.STOWED, State.READY:
			if ready_count() == 0 and reserve > 0 and speed < STILL_SPEED and reload_allowed:
				if _timer > RELOAD_WAIT:
					state = State.RELOADING
					_want_up = true
					_timer = 0.0
					vehicle.aim_angles(definition.load_yaw_deg, 0.0)
			elif ready_count() == 0:
				_timer = 0.0
			if is_following() and state != State.RELOADING:
				if _is_destroyed(_target):
					release_target()
					vehicle.aim_angles(0.0, 0.0)
				else:
					vehicle.aim_at(_aim_point())
					wanted = _wanted_elevation(_point)
			elif _target != null:
				release_target()
		State.AIMING, State.TRIGGERED, State.ATTENDING:
			var point := _aim_point()
			vehicle.aim_at(point)
			wanted = _wanted_elevation(point)
			_step_shot(point, wanted, speed, delta)
		State.RELOADING:
			wanted = deg_to_rad(definition.load_elevation_deg)
			if _timer >= definition.reload_seconds:
				_timer = 0.0
				reserve -= 1
				loaded[loaded.find(false)] = true
				if ready_count() == loaded.size() or reserve == 0:
					state = State.READY
					vehicle.aim_angles(0.0, 0.0)
	if raised < 0.98:
		wanted = 0.0
	elevation = move_toward(elevation, clampf(wanted, deg_to_rad(definition.min_elevation_deg), deg_to_rad(definition.max_elevation_deg)),
		deg_to_rad(definition.elevation_speed_deg) * delta)


## Elevación de la caja para mirar a `point` (rad).
func _wanted_elevation(point: Vector3) -> float:
	var local := launcher_frame().affine_inverse() * point
	return atan2(local.y, Vector2(local.x, local.z).length()) + elevation


## Caja levantada (mundo): origen en su bisagra, −Z a lo largo de los tubos. Sigue el estado, no el dibujo.
func launcher_frame() -> Transform3D:
	return vehicle.global_transform * Transform3D(Basis(Vector3.UP, vehicle.state.turret_yaw), vehicle.rig.turret_pivot) \
		* Transform3D(Basis(Vector3.RIGHT, elevation), _pivot)


## Tubo `i` (mundo): origen en el centro del misil guardado.
func tube_frame(i: int) -> Transform3D:
	return launcher_frame() * Transform3D(Basis.IDENTITY, Basis(Vector3.BACK, _raised_angle) * _tubes[i])


func update_visual() -> void:
	if not is_instance_valid(_node):
		return
	var t := smoothstep(0.0, 1.0, raised)
	_node.transform = _rest * Transform3D(Basis(Vector3.RIGHT, elevation) * Basis(Vector3.BACK, _raised_angle * t), Vector3.ZERO)
	for i in _inside.size():
		_inside[i].visible = loaded[i] and _caps.is_empty()
	for i in _caps.size():
		if _caps[i] != null:
			_caps[i].visible = loaded[i]


func _aim_point() -> Vector3:
	if is_instance_valid(_target):
		_point = _target.global_position + _target.global_transform.basis.y * MissileProjectiles.TARGET_HEIGHT
	return _point


func _step_shot(point: Vector3, wanted: float, speed: float, delta: float) -> void:
	if state == State.AIMING:
		if is_following():
			if _is_destroyed(_target):
				state = State.READY
				_refuse("el blanco ya está destruido")
				return
			_check -= delta
			if _check <= 0.0:
				_check = CHECK_EVERY
				_hold = "el vehículo tiene que parar" if speed > STILL_SPEED else _blocked(point, _target)
			# El que se sigue no vence: espera lo que haga falta.
			if not _hold.is_empty():
				_timer = 0.0
				return
		var turret := launcher_frame()
		var flat := (turret.affine_inverse() * point)
		var off := absf(rad_to_deg(atan2(-flat.x, -flat.z)))
		if speed > STILL_SPEED or raised < 1.0 or off > AIM_TOLERANCE_DEG + rad_to_deg(1.0 / maxf(flat.length(), 1.0)) \
				or absf(wanted - elevation) > deg_to_rad(AIM_TOLERANCE_DEG):
			if _timer > AIM_TIMEOUT:
				state = State.READY
				_refuse("no pudo apuntar")
			return
		if _friend_behind():
			state = State.READY
			_refuse("hay soldados propios detrás: el rebufo los hiere")
			return
		state = State.TRIGGERED
		_timer = 0.0
	elif state == State.TRIGGERED and _timer >= definition.trigger_delay_s:
		if is_following() and not _blocked(point, _target).is_empty():
			# Lo taparon justo antes de salir: no gasta el misil.
			state = State.AIMING
			_check = 0.0
			return
		var tube := loaded.find(true)
		loaded[tube] = false
		var frame := tube_frame(tube)
		_ensure_projectiles()
		missile = projectiles.fire(definition, frame, point, _target, vehicle)
		state = State.ATTENDING
		_timer = 0.0
		fired.emit(frame, definition)


func _on_finished(done: MissileProjectiles.Missile, result: Dictionary) -> void:
	if done != missile:
		return
	missile = null
	impacted.emit(result)
	if state == State.ATTENDING:
		state = State.READY
		_timer = 0.0


func _abandon() -> void:
	if missile != null and projectiles != null:
		projectiles.release(missile)
	missile = null
	_target = null
	_hold = ""
	_timer = 0.0


func _refuse(reason: String) -> void:
	last_refusal = reason
	refused.emit(reason)


func _ensure_projectiles() -> void:
	if projectiles == null:
		projectiles = MissileProjectiles.new()
		(vehicle.debris_parent if vehicle.debris_parent != null else vehicle.get_parent()).add_child(projectiles)
	if not projectiles.finished.is_connected(_on_finished):
		projectiles.finished.connect(_on_finished)


## Nada de `mask` entre la caja levantada y el blanco.
func _in_sight(point: Vector3, target: TrackedVehicle, mask: int = SIGHT_MASK) -> bool:
	var from := vehicle.global_position + vehicle.global_transform.basis.y * (vehicle.rig.turret_pivot.y + _pivot.y + 0.3)
	var ray := PhysicsRayQueryParameters3D.create(from, point, mask, MissileProjectiles.own_bodies(vehicle) + MissileProjectiles.own_bodies(target))
	var hit := vehicle.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(point) < SIGHT_SLACK


func _friend_behind() -> bool:
	if registry == null:
		return false
	var frame := launcher_frame()
	var back := frame.basis.z.normalized()
	var cos_half := cos(deg_to_rad(definition.backblast_half_angle_deg))
	for soldier in registry.soldiers():
		if not is_instance_valid(soldier) or soldier.is_dead() or soldier.collision_layer == 0 or soldier.faction_id != faction_id:
			continue
		var rel := soldier.global_position + Vector3.UP * 0.9 - frame.origin
		if rel.length() < definition.backblast_knockdown_m and rel.normalized().dot(back) > cos_half:
			return true
	return false
