class_name WeaponComponent
extends Node

## Estado del arma de un soldado: cargador, reserva, cadencia y recarga, medidos en ticks
## del reloj de simulación. Nunca modifica la definición compartida. Con reserva infinita (D106),
## la recarga llena el cargador sin restar de la reserva.

signal reloaded

## D175: guardia real, independiente de postura, acción y presentación.
enum Carry { LOW, HIGH, AIM, SLUNG, UNAVAILABLE, COMPRESSED }
const CARRY_SECONDS: float = 10.0 / 24.0
const LOWER_DELAY_SECONDS: float = 1.0
const COVER_CHECK_TICKS: int = 15
const AIM_SPEED_TOLERANCE: float = 0.05
## D193: cuánto del retroceso por disparo se lleva según la postura (o la del asomo).
const RECOIL_POSTURE_FACTORS: Dictionary = {Posture.Stance.STANDING: 1.0, Posture.Stance.CROUCHED: 0.6,
	Posture.Stance.PRONE: 0.3}
const CARRY_TEXT: Dictionary = {
	Carry.LOW: "arma baja", Carry.HIGH: "guardia alta", Carry.AIM: "arma encarada",
	Carry.SLUNG: "arma colgada", Carry.UNAVAILABLE: "arma no disponible",
	Carry.COMPRESSED: "arma recogida: falta espacio",
}

@export var definition: WeaponDefinition

var rounds_in_magazine: int = 0
var reserve_rounds: int = 0
var _clock: SimulationClock
var _next_shot_tick: int = 0
var _reload_done_tick: int = -1
var _reload_waiting: bool = false
var _raise_from_compressed: bool = false
var cover: CoverService
var raise_count: int = 0
var _carry: Carry = Carry.LOW
var _carry_target: Carry = Carry.LOW
var _carry_done_tick: int = -1
var _shouldered_until_tick: int = -1
var _in_cover: bool = false
var _cover_check_tick: int = -1
## D176: velocidad equivalente de balanceo; no modifica el cuerpo ni depende del clip.
var _motion_speed: float = 0.0
var _motion_tick: int = 0
## D193: exceso de dispersión por retroceso justo tras el último disparo, y su tick.
var _recoil: float = 0.0
var _recoil_tick: int = 0
## La base de escenarios lo habilita para todas sus unidades. El flag permite ensayos puros.
var clearance_enabled: bool = false
var barrel_blocked: bool = false
var _barrel_shape: BoxShape3D
var _barrel_query: PhysicsShapeQueryParameters3D
## Forma asignada ahora a `_barrel_query` (JUG-019).
var _query_shape: Shape3D
var _sample_frame: int = -1
var _sample_key: String = ""
var _sample_transform: Transform3D
var _sample_extra: float = -1.0
var _sample_result: bool = false
var _profiles: Dictionary = {}


func sample_barrel(direction: Vector3 = Vector3.ZERO, extra_reach: float = 0.0) -> bool:
	if not clearance_enabled or not _in_hands():
		return false
	return _sample_parts(_space_clip(), _space_progress(), direction, extra_reach)


func _space_progress() -> float:
	if _soldier.posture.is_transitioning() and not _soldier.posture.is_diving():
		return _soldier.posture.pose_progress()
	var progress := _soldier.lean.phase_progress()
	if _soldier.lean.phase == Lean.Phase.LEAN_IN or _soldier.lean.phase == Lean.Phase.SWAP_BACK:
		progress = 1.0 - progress
	if not _soldier.lean.is_active() and is_raising() and _raise_from_compressed:
		progress = 1.0 - float(_carry_done_tick - _clock.tick) / float(int(CARRY_SECONDS * SimulationClock.TICKS_PER_SECOND))
	return progress


func _space_clip() -> StringName:
	if _soldier.posture.is_transitioning() and not _soldier.posture.is_diving():
		return _soldier.posture.transition_clip()
	var lean := _soldier.lean
	if lean.is_active():
		var prefix := "crouch_" if _soldier.posture.is_crouched() else ""
		if lean.phase == Lean.Phase.SWAP_OUT or lean.phase == Lean.Phase.SWAP_BACK:
			return StringName(prefix + "swap_left")
		var side := "right" if lean.side > 0 else "left"
		return StringName(prefix + "lean_" + side + ("_aim" if lean.is_leaned() else ""))
	if is_reloading() or _reload_waiting:
		return _reload_clip()
	if _soldier.posture.is_prone():
		return &"prone_raise_compressed" if is_raising() and _raise_from_compressed else &"prone_aim"
	if _soldier.locomotion.is_moving and not _soldier.posture.is_crouched() and _carry_target != Carry.COMPRESSED:
		return &"walk_aim"
	if is_raising() and _raise_from_compressed:
		return &"crouch_raise_compressed" if _soldier.posture.is_crouched() else &"raise_compressed"
	if _passive_cover():
		return &"crouch_high" if _soldier.posture.is_crouched() else &"high"
	return &"crouch_aim" if _soldier.posture.is_crouched() else &"aim"


func _passive_cover() -> bool:
	return _in_cover and not _soldier.fire_control.is_busy() and not _reload_waiting and not is_reloading() \
		and _clock.tick >= _shouldered_until_tick and not _soldier.lean.is_active() \
		and _carry_target != Carry.AIM and not _soldier.locomotion.is_moving \
		and not _soldier.locomotion.is_braking() and not _soldier.posture.is_prone()


func clearance_boxes() -> Array[AABB]:
	var samples: Array = _profiles[_space_clip()]
	var index := clampi(floori(clampf(_space_progress(), 0.0, 1.0) * float(samples.size() - 1)), 0, samples.size() - 1)
	return samples[index]["boxes"]


func _reload_clip() -> StringName:
	if _soldier.posture.is_prone():
		return &"prone_reload"
	return &"crouch_reload" if _soldier.posture.is_crouched() else &"reload"


func _sample_parts(clip: StringName, progress: float = 0.0, direction: Vector3 = Vector3.ZERO,
		extra_reach: float = 0.0) -> bool:
	var samples: Array = _profiles[clip]
	var profile: Dictionary = samples[clampi(floori(clampf(progress, 0.0, 1.0) * float(samples.size() - 1)), 0, samples.size() - 1)]
	var forward := GroundMath.flat(direction).normalized() if not direction.is_zero_approx() else _soldier.get_facing()
	if forward.is_zero_approx():
		forward = _soldier.get_facing()
	var transform := Transform3D(Basis(Vector3.UP, atan2(-forward.x, -forward.z)), _soldier.global_position)
	var frame := Engine.get_physics_frames()
	var key: String = profile["key"]
	if _sample_frame == frame and _sample_key == key and _sample_transform == transform and _sample_extra == extra_reach:
		return _sample_result
	_sample_frame = frame
	_sample_key = key
	_sample_transform = transform
	_sample_extra = extra_reach
	_sample_result = false
	if _barrel_shape == null:
		_barrel_shape = BoxShape3D.new()
		_barrel_query = PhysicsShapeQueryParameters3D.new()
		_barrel_query.shape = _barrel_shape
		_query_shape = _barrel_shape
		_barrel_query.motion = Vector3.ZERO
		_barrel_query.collision_mask = 1
		_barrel_query.exclude = [_soldier.get_rid()]
		_barrel_query.margin = 0.002
	# Prefiltro convexo. Con movimiento contiene el barrido; solo las piezas finales
	# deciden colisión y conservan anticipación exacta, sin menor frecuencia.
	if extra_reach > 0:
		var sweep := RifleEnvelope.swept_filter(profile, extra_reach)
		if not _intersects(sweep["bounds"], sweep["shape"], transform, 0.0):
			return false
	elif not _intersects(profile["bounds"], profile["convex_shape"], transform, 0.0):
		return false
	var boxes: Array[AABB] = profile["boxes"]
	var shapes: Array[BoxShape3D] = profile["shapes"]
	for index in boxes.size():
		if _intersects(boxes[index], shapes[index], transform, extra_reach):
			_sample_result = true
			break
	return _sample_result


## Preflight de todo el intervalo, incluyendo sus extremos; datos horneados, no huesos.
func has_pose_room(clip: StringName, from: float, to: float) -> bool:
	if not clearance_enabled or not _in_hands():
		return true
	var samples: Array = _profiles[clip]
	var first := clampi(floori(minf(from, to) * float(samples.size() - 1)), 0, samples.size() - 1)
	var last := clampi(ceili(maxf(from, to) * float(samples.size() - 1)), 0, samples.size() - 1)
	# Consultar una fase prepara también los parámetros reutilizables de la instancia.
	if _sample_parts(clip, from):
		return false
	var broad := RifleEnvelope.path_filter(samples, first, last)
	var transform := Transform3D(Basis(Vector3.UP, _soldier.rotation.y), _soldier.global_position)
	if not _intersects(broad["bounds"], broad["shape"], transform, 0.0):
		return true
	for index in range(first, last + 1):
		# Sesgo mínimo dentro del intervalo: i/n*n puede redondear a i−epsilon
		# y repetir la fase anterior, dejando alguna fase sin comprobar.
		if _sample_parts(clip, (float(index) + .000001) / float(samples.size() - 1)):
			return false
	return true


## JUG-019: solo se reasigna la forma de la consulta si cambia (la caja propia cambia de tamaño
## sobre el mismo recurso) y el movimiento queda en cero desde que se crea la consulta.
func _intersects(box: AABB, shape: Shape3D, transform: Transform3D, extra_reach: float) -> bool:
	if extra_reach > 0.0:
		box.position.z -= extra_reach
		box.size.z += extra_reach
		if _barrel_shape.size != box.size:
			_barrel_shape.size = box.size
		shape = _barrel_shape
	if _query_shape != shape:
		_barrel_query.shape = shape
		_query_shape = shape
	_barrel_query.transform = transform * Transform3D(Basis.IDENTITY, box.get_center())
	var space := _soldier.get_world_3d().direct_space_state
	return not space.intersect_shape(_barrel_query, 1).is_empty()


func barrel_bounds(compressed: bool = false) -> AABB:
	return RifleEnvelope.bounds(_soldier.faction_id, _soldier.posture.stance, compressed)

@onready var _soldier: Soldier = get_parent()


func _ready() -> void:
	rounds_in_magazine = definition.magazine_size
	reserve_rounds = definition.starting_reserve


func setup(clock: SimulationClock) -> void:
	RifleEnvelope.bind_tree(get_tree())
	_profiles = RifleEnvelope.model(_soldier.faction_id)
	_clock = clock
	_motion_tick = clock.tick
	_motion_speed = 0.0


## Factor físico común a ataque, supresión y fuego en marcha; sin penalización por orden.
func motion_spread_factor() -> float:
	var speed := maxf(GroundMath.flat(_soldier.velocity).length(), _motion_speed)
	return 1.0 + maxf(0.0, definition.motion_spread_gain) * speed / maxf(0.01, definition.motion_reference_speed)


func _update_motion_stability() -> void:
	if _clock == null:
		return
	var elapsed := _clock.tick - _motion_tick
	if elapsed <= 0:
		return
	_motion_tick = _clock.tick
	var recovery := maxf(0.01, definition.motion_reference_speed) / maxf(0.01, definition.motion_settle_seconds)
	_motion_speed = maxf(GroundMath.flat(_soldier.velocity).length(),
		move_toward(_motion_speed, 0.0, recovery * float(elapsed) / SimulationClock.TICKS_PER_SECOND))


func carry_state() -> Carry:
	return _carry


func carry_target() -> Carry:
	return _carry_target


## D177: en transición conserva el menor tope; bajar no libera carrera por adelantado.
## JUG-032: recargando, como mucho al paso (`reload_carry_speed`).
func movement_speed_limit() -> float:
	var limit := _carry_speed(_carry) if _carry == _carry_target \
		else minf(_carry_speed(_carry), _carry_speed(_carry_target))
	if is_reloading():
		limit = minf(limit, maxf(0.01, definition.reload_carry_speed))
	return limit


func _carry_speed(value: Carry) -> float:
	match value:
		Carry.COMPRESSED:
			return maxf(0.01, definition.compressed_carry_speed)
		Carry.AIM:
			return maxf(0.01, definition.aim_carry_speed)
		Carry.HIGH:
			return maxf(0.01, definition.high_carry_speed)
		Carry.SLUNG:
			return maxf(0.01, definition.slung_carry_speed)
	return maxf(0.01, definition.low_carry_speed)


## Una orden nueva de traslado libera la retención anterior, no el coste físico de bajar.
func begin_march() -> void:
	if _soldier.locomotion.gait in [Locomotion.Gait.RUN, Locomotion.Gait.SPRINT]:
		_shouldered_until_tick = -1
	refresh_readiness()


func is_carry_transitioning() -> bool:
	return _clock != null and _clock.tick < _carry_done_tick


func is_raising() -> bool:
	return _carry_target == Carry.AIM and is_carry_transitioning()


func is_lowering() -> bool:
	return _carry_target != Carry.AIM and is_carry_transitioning()


## Compatibilidad de D119: incluye subir al hombro; listo para disparar es is_aim_ready.
func is_shouldered() -> bool:
	if clearance_enabled and (barrel_blocked or _carry_target == Carry.COMPRESSED):
		return false
	if not _in_hands():
		return false
	var firing := _soldier.fire_control.is_busy() or _soldier.fire_control.is_firing_on_move()
	if not firing and (_masked() or _low_march()):
		return false
	return _carry_target == Carry.AIM


func is_aim_ready() -> bool:
	return not barrel_blocked and _in_hands() and _carry == Carry.AIM and _carry_target == Carry.AIM and not is_carry_transitioning() \
		and not _soldier.posture.is_transitioning() and not _soldier.lean.is_transitioning() \
		and GroundMath.flat(_soldier.velocity).length() <= _carry_speed(Carry.AIM) + AIM_SPEED_TOLERANCE


func start_raise() -> void:
	if _clock == null or not _in_hands() or barrel_blocked:
		return
	_raise_from_compressed = _carry_target == Carry.COMPRESSED or _carry == Carry.COMPRESSED
	_carry_target = Carry.AIM
	_carry_done_tick = _clock.tick + int(CARRY_SECONDS * SimulationClock.TICKS_PER_SECOND)
	raise_count += 1


func defer_raise() -> void:
	if is_raising():
		_carry_done_tick = _clock.tick + int(CARRY_SECONDS * SimulationClock.TICKS_PER_SECOND)


func hold_aim(until_tick: int) -> void:
	_shouldered_until_tick = maxi(_shouldered_until_tick, until_tick)
	if _carry_target != Carry.AIM and _in_hands() and not _masked() and not _low_march():
		start_raise()


func lower_aim() -> void:
	_shouldered_until_tick = -1
	_request_carry(Carry.HIGH)


## El retorno del asomo ya pagó el coste físico; ese clip termina en guardia.
func release_aim() -> void:
	_shouldered_until_tick = -1
	_set_carry_now(_guard_carry())
	refresh_readiness()


func clear_readiness() -> void:
	barrel_blocked = false
	_shouldered_until_tick = -1
	_set_carry_now(Carry.SLUNG if _soldier.weapon_slung else Carry.UNAVAILABLE)


func _in_hands() -> bool:
	return _clock != null and _soldier.is_capable() and not _soldier.is_recovering() \
		and not _soldier.weapon_slung and not _soldier.is_readying_weapon()


func _masked() -> bool:
	return _soldier.scan != null and _soldier.scan.masked


func _low_march() -> bool:
	var locomotion := _soldier.locomotion
	return _soldier.posture.is_diving() or locomotion.is_braking() or (locomotion.is_moving and (
		locomotion.is_sprinting() or locomotion.face_backward \
		or _soldier.health.state == HealthComponent.State.WOUNDED_MOBILE))


func _guard_carry() -> Carry:
	if _soldier.posture.is_prone():
		return Carry.LOW
	# JUG-030 (D211): en marcha, un compañero delante no sube el fusil a guardia alta (la mirada
	# lo rodea por su costado libre); quieto, sí (D134).
	return Carry.HIGH if _in_cover or _masked() and not _soldier.locomotion.is_moving else Carry.LOW


func _set_carry_now(value: Carry) -> void:
	_carry = value
	_carry_target = value
	_carry_done_tick = -1


func _request_carry(value: Carry) -> void:
	if _carry_target == value:
		return
	if value == Carry.AIM:
		start_raise()
	else:
		_carry_target = value
		_carry_done_tick = _clock.tick + int(CARRY_SECONDS * SimulationClock.TICKS_PER_SECOND)


## Solo esta autoridad decide guardia/temporizadores; FireControl aporta intención vía su acción.
func refresh_readiness() -> void:
	if _clock == null:
		return
	if not _in_hands():
		clear_readiness()
		return
	if _clock.tick >= _cover_check_tick:
		_in_cover = cover != null and cover.is_in_cover(_soldier)
		_cover_check_tick = _clock.tick + COVER_CHECK_TICKS
	# Anticipar el recorrido durante la recogida; entrar tarde dejaría al modelo
	# atravesar el muro mientras los brazos todavía están recogiendo el fusil.
	var approach := maxf(0.0, _soldier.velocity.dot(_soldier.get_facing())) * CARRY_SECONDS if clearance_enabled else 0.0
	var extra := maxf(approach, 0.10 if _carry_target == Carry.COMPRESSED else 0.0)
	if _reload_waiting or is_reloading():
		extra = 0.0
	# `sample_barrel` sin repetir `_in_hands()`, ya comprobado arriba en este paso (JUG-019).
	barrel_blocked = clearance_enabled and _sample_parts(_space_clip(), _space_progress(), Vector3.ZERO,
		extra)
	if barrel_blocked:
		_shouldered_until_tick = -1
		_request_carry(Carry.COMPRESSED)
		if _soldier.lean.is_leaned():
			_soldier.lean.stop()
		return
	if _soldier.posture.is_transitioning() and not _soldier.posture.is_diving() \
		and String(_soldier.posture.transition_clip()).ends_with("compressed"):
		_shouldered_until_tick = -1
		_request_carry(Carry.COMPRESSED)
		return
	# El clip de suelo recoloca el fusil en guardia; no conserva encare gratis al terminar.
	if _soldier.posture.is_ground_transition():
		_shouldered_until_tick = -1
		_request_carry(Carry.LOW)
		return
	var firing := _soldier.fire_control.is_busy() or _soldier.fire_control.is_firing_on_move()
	if not firing and _low_march():
		_shouldered_until_tick = -1
		_request_carry(Carry.LOW)
		return
	if not firing and _masked() and not _soldier.locomotion.is_moving:
		_shouldered_until_tick = -1
		_request_carry(_guard_carry())
		return
	var locomotion := _soldier.locomotion
	var walking := locomotion.is_moving and locomotion.gait == Locomotion.Gait.TACTICAL \
		and not locomotion.is_holding() and not locomotion.is_sprinting() \
		and not locomotion.face_backward and _soldier.health.state != HealthComponent.State.WOUNDED_MOBILE
	if firing or walking:
		_shouldered_until_tick = maxi(_shouldered_until_tick,
			_clock.tick + int(LOWER_DELAY_SECONDS * SimulationClock.TICKS_PER_SECOND))
	_request_carry(Carry.AIM if _clock.tick < _shouldered_until_tick else _guard_carry())


func describe_carry() -> String:
	if is_carry_transitioning():
		return "encarando arma" if _carry_target == Carry.AIM else "cambiando a %s" % CARRY_TEXT[_carry_target]
	return CARRY_TEXT[_carry]


func is_reloading() -> bool:
	return _reload_done_tick >= 0


func is_waiting_to_reload() -> bool:
	return _reload_waiting


func is_out_of_ammo() -> bool:
	return rounds_in_magazine == 0 and reserve_rounds == 0 and not is_reloading()


## Cargador/cadencia. FireControl combina esto con is_aim_ready y las restricciones del cuerpo.
func can_fire() -> bool:
	return not is_reloading() and not _reload_waiting and rounds_in_magazine > 0 and _clock.tick >= _next_shot_tick


func consume_shot() -> void:
	rounds_in_magazine -= 1
	_next_shot_tick = _clock.tick + definition.shot_interval_ticks()
	var stance: Posture.Stance = _soldier.lean.stance if _soldier.lean.is_active() else _soldier.posture.stance
	_recoil = minf(recoil() + definition.recoil_per_shot * RECOIL_POSTURE_FACTORS[stance], definition.recoil_max)
	_recoil_tick = _clock.tick


## D193: exceso de dispersión por retroceso ahora (0 sin disparar), recuperado con el reloj de
## simulación desde el último disparo.
func recoil() -> float:
	if _clock == null or _recoil <= 0.0:
		return 0.0
	var seconds := float(_clock.tick - _recoil_tick) / SimulationClock.TICKS_PER_SECOND
	return maxf(_recoil - definition.recoil_recovery_per_second * seconds, 0.0)


func recoil_spread_factor() -> float:
	return 1.0 + recoil()


## JUG-053 (D237): ticks de una recarga; con un brazo herido, más (`HealthComponent.reload_factor`).
func reload_ticks() -> int:
	return roundi(definition.reload_ticks() * _soldier.health.reload_factor())


## Segundos de una recarga (la presentación ajusta la animación).
func reload_seconds() -> float:
	return float(reload_ticks()) / SimulationClock.TICKS_PER_SECOND


## Empieza a recargar si tiene sentido. Devuelve si empezó.
func start_reload() -> bool:
	if is_reloading() or _reload_waiting or reserve_rounds == 0 or rounds_in_magazine == definition.magazine_size or not _in_hands():
		return false
	_reload_waiting = true
	return _try_start_reload()


func _reload_room() -> bool:
	return not clearance_enabled or not _sample_parts(_reload_clip())


## Solo geometría local; FireControl conserva autoridad del giro cuando está quieto.
func reload_direction() -> Vector3:
	if not _reload_waiting or _soldier.lean.is_active() or _soldier.posture.is_transitioning():
		return Vector3.ZERO
	var forward := _soldier.get_facing()
	for angle in [0.0, PI * 0.5, -PI * 0.5, PI]:
		var direction := forward.rotated(Vector3.UP, angle)
		if not _sample_parts(_reload_clip(), 0.0, direction):
			return direction
	return Vector3.ZERO


func _try_start_reload() -> bool:
	if _soldier.lean.is_active():
		_soldier.lean.stop()
		return false
	# JUG-032: esprintando no se recarga; empieza al aflojar.
	if _soldier.posture.is_transitioning() or _soldier.locomotion.is_sprinting() or not _reload_room():
		return false
	_reload_waiting = false
	_reload_done_tick = _clock.tick + reload_ticks()
	return true


## Parte hecha de la recarga en curso, de 0 a 1 (0 sin recargar). Solo la lee la
## presentación (ART-011: la animación de recarga va al mismo punto).
func reload_progress() -> float:
	if not is_reloading():
		return 0.0
	var total := reload_ticks()
	return clampf(1.0 - float(_reload_done_tick - _clock.tick) / float(total), 0.0, 1.0)


func cancel_reload() -> void:
	_reload_done_tick = -1
	_reload_waiting = false


func _physics_process(_delta: float) -> void:
	_update_motion_stability()
	if _reload_waiting or is_reloading():
		if not _in_hands():
			cancel_reload()
		elif is_reloading() and (not _reload_room() or _soldier.posture.is_transitioning() or _soldier.lean.is_active() \
				or _soldier.locomotion.is_sprinting()):
			_reload_done_tick = -1
			_reload_waiting = true
		elif _reload_waiting:
			_try_start_reload()
	if _clock != null and not is_carry_transitioning():
		_carry = _carry_target
	if is_reloading() and _clock.tick >= _reload_done_tick:
		var moved := mini(definition.magazine_size - rounds_in_magazine, reserve_rounds)
		rounds_in_magazine += moved
		if not definition.infinite_reserve:
			reserve_rounds -= moved
		_reload_done_tick = -1
		reloaded.emit()
