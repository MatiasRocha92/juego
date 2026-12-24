class_name Posture
extends Node

## Postura del cuerpo (D087): de pie, agachado (rodilla en tierra) o tendido (D117). Es un eje
## propio, como la salud o la supresión, y este nodo es el único que lo escribe. `request`
## empieza una transición que dura TRANSITION_SECONDS (PRONE_TRANSITION_SECONDS si va o viene
## del suelo) en ticks del reloj de simulación; las alturas cambian al terminarla.
## Mientras dura, el soldado no dispara (FireControl). Moverse pasa a de pie: primero se
## levanta (TRANSITION_SECONDS desde agachado, D118; PRONE_TRANSITION_SECONDS tendido) y
## Soldier retiene la marcha mientras tanto (`is_rising_to_move`): no se desliza mientras se
## incorpora. Moverse agachado o tendido no existe. Las
## alturas las leen los `get_*_point()` del soldado, por los que pasan la percepción, la
## línea de tiro y la supresión. Más bajo, más estable: la dispersión del arma se multiplica
## por SPREAD_FACTORS. D134: asomado por un canto (Lean) la postura no cambia; para moverse,
## primero vuelve a cubierto y después se levanta.

signal stance_changed(stance: Stance)

enum Stance { STANDING, CROUCHED, PRONE }

const TRANSITION_SECONDS: float = 0.4
## Tenderse o levantarse del suelo (D117; la animación `prone_transition`, 29 fotogramas).
const PRONE_TRANSITION_SECONDS: float = 1.2
## D174: lanzamiento desde carrera; la traslación la sigue resolviendo Locomotion.
const DIVE_SECONDS: float = 0.6
const DIVE_MIN_SPEED: float = 2.4
const DIVE_RECOVERY_SECONDS: float = 1.0
const DIVE_SPREAD_FACTOR: float = 2.0
const RISE_WAIT_SECONDS: float = 3.0
## JUG-074: sin sitio para el fusil al levantarse, prueba a girar en pasos de 45° (0, ±45, ±90,
## ±135 y 180 respecto a donde va).
const RISE_TURN_STEPS: int = 5
const RIFLE_ROOM_TEXT: String = "sin espacio para el recorrido del fusil"
const BODY_ROOM_TEXT: String = "sin espacio para el cuerpo al cambiar apoyo"
## JUG-074 (D263): tumbado sin sitio para el cuerpo de pie (el salto al suelo lo dejó pegado a una
## pared o bajo algo), se arrastra hasta donde quepa: busca a estas distancias (m), en
## SHIFT_DIRECTIONS direcciones, y se arrastra a SHIFT_SPEED (m/s).
const SHIFT_DISTANCES: Array[float] = [0.1, 0.2, 0.3, 0.45, 0.6]
const SHIFT_DIRECTIONS: int = 12
const SHIFT_SPEED: float = 0.6
## El sitio al que se arrastra tiene suelo a como mucho esto de la altura de sus pies (m).
const SHIFT_FLOOR_STEP: float = 0.15
const STANCE_TEXT: Dictionary = {Stance.STANDING: "de pie", Stance.CROUCHED: "agachado", Stance.PRONE: "tendido"}
## Alturas sobre el suelo, en metros, por postura.
const EYE_HEIGHTS: Dictionary = {Stance.STANDING: 1.6, Stance.CROUCHED: 1.15, Stance.PRONE: 0.5}
const AIM_HEIGHTS: Dictionary = {Stance.STANDING: 1.1, Stance.CROUCHED: 0.8, Stance.PRONE: 0.35}
const HEAD_HEIGHTS: Dictionary = {Stance.STANDING: 1.7, Stance.CROUCHED: 1.2, Stance.PRONE: 0.55}
const MUZZLE_HEIGHTS: Dictionary = {Stance.STANDING: 1.5, Stance.CROUCHED: 1.1, Stance.PRONE: 0.45}
## La cápsula tendida no baja de 0,7 m (dos radios).
const BODY_HEIGHTS: Dictionary = {Stance.STANDING: 1.8, Stance.CROUCHED: 1.3, Stance.PRONE: 0.7}
## JUG-024: en una pendiente de hasta esto (grados) la sonda del cuerpo se levanta lo que el suelo
## inclinado se mete bajo su base redonda (con el techo donde estaba).
const MAX_ROOM_SLOPE_DEGREES: float = 35.0
## Profundidad de la zona de la cabeza bajo la cabeza (FireControl.hit_zone_of): tendido, la
## cápsula es baja y casi todo quedaría a 0,2 m de la cabeza.
const HEAD_ZONE_DEPTHS: Dictionary = {Stance.STANDING: 0.2, Stance.CROUCHED: 0.2, Stance.PRONE: 0.1}
## D117: dispersión relativa a la de pie (doc de tiro: rodilla y tendido apoyan el arma).
const SPREAD_FACTORS: Dictionary = {Stance.STANDING: 1.0, Stance.CROUCHED: 0.85, Stance.PRONE: 0.7}

var stance: Stance = Stance.STANDING
## Postura de destino; puede coincidir con `stance` durante el retorno físico al origen.
var target_stance: Stance = Stance.STANDING
## Transiciones terminadas (pruebas y medidas).
var change_count: int = 0
var _clock: SimulationClock
var _done_tick: int = 0
var _started_tick: int = 0
## Volver a la postura lógica original también ocupa tiempo físico, aunque target == stance.
var _returning: bool = false
var _ground_transition: bool = false
var _diving: bool = false
var _prone_committed: bool = false
## JUG-067 (D251): derribado por una explosión, se queda en el suelo hasta una orden de moverse
## (tampoco lo mueve la IA de cobertura). Lo pone `knocked_prone` y lo quita levantarse.
var _stays_down: bool = false
## JUG-029: «al suelo» andando; se tiende en cuanto termina de frenar.
var _prone_pending: bool = false
var _dive_recovery_until: int = 0
var blocked_reason: String = ""
var _rise_blocked_since: int = -1
var _transition_clip: StringName = &"crouch_transition"
var _pose_from: float = 0.0
var _pose_to: float = 1.0
var _body_probe := CapsuleShape3D.new()
## JUG-074 (D263): adónde se arrastra para tener sitio para levantarse (INF: a ningún sitio).
var _shift_target: Vector3 = Vector3.INF

@onready var _soldier: Soldier = get_parent()


func setup(clock: SimulationClock) -> void:
	_clock = clock


func is_transitioning() -> bool:
	return target_stance != stance or _returning


func is_ground_transition() -> bool:
	return is_transitioning() and _ground_transition


func is_diving() -> bool:
	return _diving


## No levantarse solo tras una orden explícita; otra acción de postura/marcha lo libera.
func is_prone_committed() -> bool:
	return _prone_committed


func dive_blocker() -> String:
	var problem := ground_blocker()
	if problem.is_empty() and GroundMath.flat(_soldier.velocity).length() < DIVE_MIN_SPEED:
		return "necesita correr (velocidad real mínima %.1f m/s)" % DIVE_MIN_SPEED
	return problem


## JUG-029 (D210): «al suelo» (orden DIVE) a cualquier velocidad: corriendo se lanza
## (`dive_blocker`); andando frena y se tiende; quieto, se tiende.
func ground_blocker() -> String:
	if not _soldier.is_capable() or _clock == null:
		return "unidad no disponible"
	if stance != Stance.STANDING or is_transitioning() or _soldier.lean.is_active() or _prone_pending:
		return "necesita estar de pie sin cambiar de postura ni asomarse"
	if _soldier.is_tending() or _soldier.is_recovering() \
			or _soldier.is_readying_weapon() or _soldier.locomotion.is_holding():
		return "cuerpo ocupado en otra acción"
	return ""


## Invocado por Soldier tras `ground_blocker` y con la marcha ya parada: se tiende ahora o, si
## aún frena, al pararse. "" o el motivo por el que no puede tenderse.
func get_down() -> String:
	_prone_committed = true
	if _soldier.locomotion.is_moving or _soldier.locomotion.is_braking():
		_prone_pending = true
		return ""
	request(Stance.PRONE)
	if target_stance != Stance.PRONE:
		_prone_committed = false
		return blocked_reason if not blocked_reason.is_empty() else "no puede tenderse"
	return ""


func is_prone_pending() -> bool:
	return _prone_pending


## Invocado por Soldier tras validar; no escribe velocidad ni salud.
func begin_dive() -> void:
	_diving = true
	_prone_committed = true
	_returning = false
	_ground_transition = true
	target_stance = Stance.PRONE
	_started_tick = _clock.tick
	_done_tick = _clock.tick + roundi(DIVE_SECONDS * SimulationClock.TICKS_PER_SECOND)
	_dive_recovery_until = 0


func cancel_dive() -> void:
	_prone_pending = false
	if _diving:
		target_stance = stance
		_returning = false
		_ground_transition = false
	_diving = false
	_prone_committed = false
	_dive_recovery_until = 0


func dive_spread_factor() -> float:
	if _clock == null or _dive_recovery_until <= _clock.tick:
		return 1.0
	var remaining := float(_dive_recovery_until - _clock.tick) / (DIVE_RECOVERY_SECONDS * SimulationClock.TICKS_PER_SECOND)
	return lerpf(1.0, DIVE_SPREAD_FACTOR, minf(remaining, 1.0))


func is_crouched() -> bool:
	return stance == Stance.CROUCHED


func is_prone() -> bool:
	return stance == Stance.PRONE


## Agachado o tendido y levantándose porque tiene que moverse: la marcha espera (Soldier).
func is_rising_to_move() -> bool:
	return (stance != Stance.STANDING or is_transitioning()) and _soldier.locomotion.is_moving


func transition_clip() -> StringName:
	return _transition_clip


func is_lowering_support() -> bool:
	return _pose_to > _pose_from


## JUG-029: parte recorrida del lanzamiento (0–1; `prone_dive`).
func dive_progress() -> float:
	if not _diving or _clock == null:
		return 0.0
	return clampf(float(_clock.tick - _started_tick) / float(maxi(1, _done_tick - _started_tick)), 0.0, 1.0)


## Dónde está la rodilla en el clip de la transición en curso (0–1).
func knee_progress() -> float:
	return _knee(_transition_clip)


func pose_progress() -> float:
	var elapsed := clampf(float(_clock.tick - _started_tick) / float(maxi(1, _done_tick - _started_tick)), 0.0, 1.0)
	return lerpf(_pose_from, _pose_to, elapsed)


func _knee(clip: StringName) -> float:
	return 33.0 / 113.0 if clip == &"prone_transition_compressed" else 9.0 / 29.0


func _coordinate(value: Stance, ground: bool, clip: StringName = &"prone_transition") -> float:
	if value == Stance.PRONE:
		return 1.0
	return (_knee(clip) if ground else 1.0) if value == Stance.CROUCHED else 0.0


func _motion_span(new_stance: Stance, clip: StringName, ground: bool, continuing: bool) -> Vector2:
	var from := pose_progress() if continuing else _coordinate(stance, ground, clip)
	if continuing and ground:
		if not _ground_transition:
			from *= _knee(clip)
		elif _transition_clip != clip:
			var old_knee := _knee(_transition_clip)
			from = from / old_knee * _knee(clip) if from <= old_knee else \
				lerpf(_knee(clip), 1.0, (from - old_knee) / (1.0 - old_knee))
	return Vector2(from, _coordinate(new_stance, ground, clip))


## Misma cápsula corporal; se eleva 5 mm para no confundir apoyo del suelo con techo.
func _body_has_room(height: float, origin: Vector3 = Vector3.INF) -> bool:
	var at := origin if origin.is_finite() else _soldier.global_position
	if _body_room(height, 0.0, at):
		return true
	# JUG-024: en una rampa, la base redonda de la sonda toca el propio suelo inclinado (con 12° y
	# 0,3 m de radio se mete unos 7 mm). Se mide la pendiente bajo el soldado y se repite con la
	# base levantada R·(1/cos θ − 1) y el techo donde estaba.
	var space := _soldier.get_world_3d().direct_space_state
	var from := at + Vector3.UP * 0.3
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.6, 1, [_soldier.get_rid()])
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return false
	var slope := (hit["normal"] as Vector3).angle_to(Vector3.UP)
	if slope < deg_to_rad(1.0) or slope > deg_to_rad(MAX_ROOM_SLOPE_DEGREES):
		return false
	var lift := Soldier.BODY_RADIUS * (1.0 / cos(slope) - 1.0) + .005
	return _body_room(height - lift, lift, at)


## La cápsula del cuerpo de `height` m, con la base `lift` m sobre `at`, no toca el mundo.
func _body_room(height: float, lift: float, at: Vector3) -> bool:
	_body_probe.radius = Soldier.BODY_RADIUS
	_body_probe.height = maxf(height, Soldier.BODY_RADIUS * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _body_probe
	query.collision_mask = 1
	query.margin = .001
	query.exclude = [_soldier.get_rid()]
	query.transform.origin = at + Vector3.UP * (lift + _body_probe.height * .5 + .005)
	return _soldier.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _prepare_motion(new_stance: Stance) -> bool:
	var continuing := is_transitioning() and not _diving
	var ground := _ground_transition if continuing else false
	ground = ground or stance == Stance.PRONE or new_stance == Stance.PRONE
	var clip: StringName = &"prone_transition" if ground else &"crouch_transition"
	if not ground and _soldier.weapon.carry_target() == WeaponComponent.Carry.AIM:
		clip = &"crouch_transition_aim"
	var compressed: StringName = &"prone_transition_compressed" if ground else &"crouch_transition_compressed"
	if continuing and ground == _ground_transition:
		clip = _transition_clip
	if not _body_has_room(maxf(BODY_HEIGHTS[stance], BODY_HEIGHTS[new_stance])):
		blocked_reason = BODY_ROOM_TEXT
		return false
	if not continuing and _soldier.weapon.carry_target() == WeaponComponent.Carry.COMPRESSED:
		clip = compressed
	var span := _motion_span(new_stance, clip, ground, continuing)
	var fits := _soldier.weapon.has_pose_room(clip, span.x, span.y)
	if not fits and clip != compressed:
		clip = compressed
		span = _motion_span(new_stance, clip, ground, continuing)
		fits = _soldier.weapon.has_pose_room(clip, span.x, span.y)
	if not fits:
		blocked_reason = RIFLE_ROOM_TEXT
		return false
	_transition_clip = clip
	_pose_from = span.x
	_pose_to = span.y
	blocked_reason = ""
	return true


static func transition_seconds(from: Stance, to: Stance) -> float:
	return PRONE_TRANSITION_SECONDS if from == Stance.PRONE or to == Stance.PRONE else TRANSITION_SECONDS


## Empieza a cambiar a `new_stance`. Volver a la postura actual requiere deshacer el tiempo
## ya invertido; repetir el destino no reinicia el plazo. Agacharse o tenderse en marcha no se
## acepta (tampoco frenando, D171).
func request(new_stance: Stance) -> void:
	if new_stance == target_stance or not _soldier.is_capable() or _clock == null or _soldier.lean.is_active():
		return
	# JUG-067: derribado por una explosión, la postura no cambia hasta que puede disparar.
	if _soldier.concussion.holds():
		return
	# JUG-065: saltando un obstáculo tampoco (el salto termina aunque se pare la orden).
	if new_stance != Stance.STANDING and (_soldier.locomotion.is_moving or _soldier.locomotion.is_braking()
			or _soldier.locomotion.is_traversing()):
		return
	var returning := new_stance == stance and is_transitioning()
	var ticks := mini(_clock.tick - _started_tick, _done_tick - _started_tick) if returning \
		else roundi(transition_seconds(stance, new_stance) * SimulationClock.TICKS_PER_SECOND)
	if not _diving and not _prepare_motion(new_stance):
		return
	if _diving:
		_transition_clip = &"prone_transition"
		_pose_from = clampf(float(_clock.tick - _started_tick) / float(maxi(1, _done_tick - _started_tick)), 0.0, 1.0)
		_pose_to = _coordinate(new_stance, true)
		# El clip bajaba a doble velocidad; volver al origen se hace al ritmo normal.
		if returning:
			ticks = roundi(ticks * PRONE_TRANSITION_SECONDS / DIVE_SECONDS)
		_dive_recovery_until = _clock.tick + ticks + roundi(DIVE_RECOVERY_SECONDS * SimulationClock.TICKS_PER_SECOND)
		_diving = false
	if new_stance != Stance.PRONE:
		_prone_committed = false
		_stays_down = false
	if not returning:
		_ground_transition = String(_transition_clip).begins_with("prone_")
	target_stance = new_stance
	_returning = returning and ticks > 0
	_started_tick = _clock.tick
	_done_tick = _clock.tick + ticks


## Para la ficha: "" de pie (lo normal), «agachado», «tendido» o la transición en curso.
func describe() -> String:
	if not blocked_reason.is_empty():
		return blocked_reason
	if _prone_pending:
		return "frenando para tenderse"
	if is_transitioning():
		if target_stance == Stance.PRONE:
			return "tendiéndose"
		if stance == Stance.PRONE:
			return "levantándose del suelo"
		return "agachándose" if target_stance == Stance.CROUCHED else "incorporándose"
	var text: String = "" if stance == Stance.STANDING else STANCE_TEXT[stance]
	if dive_spread_factor() > 1.0:
		text += (", " if not text.is_empty() else "") + "recuperando puntería"
	return text


func eye_height() -> float:
	return EYE_HEIGHTS[stance]


func aim_height() -> float:
	return AIM_HEIGHTS[stance]


func head_height() -> float:
	return HEAD_HEIGHTS[stance]


func muzzle_height() -> float:
	return MUZZLE_HEIGHTS[stance]


func head_zone_depth() -> float:
	return HEAD_ZONE_DEPTHS[stance]


func spread_factor() -> float:
	return SPREAD_FACTORS[stance] * dive_spread_factor()


## De pie al empezar a moverse (Soldier.move_to): agachado o tendido, empieza a levantarse
## (D117, D118); a medio agacharse/tenderse, deshace la parte ya recorrida antes de salir.
func stand_for_move() -> void:
	if not _soldier.is_capable() or _soldier.lean.is_active():
		return
	_prone_pending = false
	if stance != Stance.STANDING or is_transitioning():
		_rise_for_move()
		return
	target_stance = Stance.STANDING
	_apply(Stance.STANDING)


## JUG-067 (D251): derribado por una explosión, ya está en el suelo: tendido de inmediato y «a
## propósito» como con «al suelo» (la IA de posturas no lo levanta; sólo una orden de moverse).
func knocked_prone() -> void:
	_prone_pending = false
	_diving = false
	_returning = false
	_ground_transition = false
	_prone_committed = true
	_stays_down = true
	blocked_reason = ""
	target_stance = Stance.PRONE
	_apply(Stance.PRONE)


## JUG-067: derribado, sigue en el suelo esperando una orden de moverse.
func stays_down() -> bool:
	return _stays_down and stance == Stance.PRONE


func body_height() -> float:
	return BODY_HEIGHTS[stance]


func _physics_process(_delta: float) -> void:
	if _clock == null:
		return
	if not _soldier.is_capable():
		target_stance = stance
		_returning = false
		_ground_transition = false
		_rise_blocked_since = -1
		blocked_reason = ""
		return
	if _soldier.lean.is_active():
		return
	if not _soldier.locomotion.is_moving:
		_rise_blocked_since = -1
	if _prone_pending:
		if _soldier.locomotion.is_moving:
			_prone_pending = false
			_prone_committed = false
		elif not _soldier.locomotion.is_braking():
			_prone_pending = false
			get_down()
	if _soldier.locomotion.is_moving and (stance != Stance.STANDING or is_transitioning()):
		_rise_for_move()
	if is_transitioning() and _clock.tick >= _done_tick:
		_apply(target_stance)


## Agachado o tendido y con orden de moverse: se levanta (si no lo estaba haciendo ya).
func _rise_for_move() -> void:
	if target_stance == Stance.STANDING or _soldier.concussion.holds():
		return
	request(Stance.STANDING)
	if target_stance != Stance.STANDING and blocked_reason == RIFLE_ROOM_TEXT:
		_turn_to_rise()
	if target_stance != Stance.STANDING and blocked_reason == BODY_ROOM_TEXT and _shift_to_rise():
		# Arrastrándose hacia donde cabe: no cuenta como bloqueado.
		_rise_blocked_since = -1
		return
	_shift_target = Vector3.INF
	if target_stance == Stance.STANDING:
		_rise_blocked_since = -1
	elif not blocked_reason.is_empty():
		if _rise_blocked_since < 0:
			_rise_blocked_since = _clock.tick
		elif _clock.tick - _rise_blocked_since >= roundi(RISE_WAIT_SECONDS * SimulationClock.TICKS_PER_SECOND):
			_soldier.locomotion.stop(OrderOutcome.Kind.BLOCKED)
			_rise_blocked_since = -1


## JUG-074 (D262): tumbado o agachado de cara a una pared o a una barandilla, el fusil no cabe en
## el gesto de levantarse (se quedaba en el suelo para siempre, cada orden «bloqueada»). Gira
## sobre sí mismo hacia el lado más cercano a donde va en el que sí cabe, y se levanta. Sin
## ninguno, se queda como estaba (y RISE_WAIT_SECONDS lo da por bloqueado, como antes).
func _turn_to_rise() -> void:
	var original := _soldier.rotation.y
	var toward := _soldier.locomotion.travel_direction()
	var base := GroundMath.yaw_toward(toward) if toward.length() > 0.5 else original
	for step in RISE_TURN_STEPS:
		for sign_value: float in ([1.0] if step == 0 or step == RISE_TURN_STEPS - 1 else [1.0, -1.0]):
			var yaw := base + sign_value * step * TAU / (2.0 * (RISE_TURN_STEPS - 1))
			if is_equal_approx(yaw, original):
				continue
			_soldier.rotation.y = yaw
			request(Stance.STANDING)
			if target_stance == Stance.STANDING:
				return
	_soldier.rotation.y = original


## JUG-074 (D263): tumbado o agachado sin sitio para el cuerpo de pie (el salto al suelo lo dejó a
## menos de un radio de una pared, o bajo una escalera), se quedaba en el suelo para siempre. Se
## arrastra a SHIFT_SPEED hacia el sitio más cercano (de SHIFT_DISTANCES, primero hacia donde va)
## con sitio para el cuerpo de pie y suelo a su altura. false si no hay ninguno.
func _shift_to_rise() -> bool:
	if not _shift_target.is_finite():
		_shift_target = _rise_spot()
		if not _shift_target.is_finite():
			return false
	var here := _soldier.global_position
	var step := SHIFT_SPEED / SimulationClock.TICKS_PER_SECOND
	var offset := GroundMath.flat(_shift_target - here)
	if offset.length() <= step:
		_soldier.global_position = Vector3(_shift_target.x, here.y, _shift_target.z)
		_shift_target = Vector3.INF
	else:
		_soldier.global_position = here + offset.normalized() * step
	return true


## El sitio más cercano con sitio para el cuerpo de pie y suelo a la altura de los pies; INF si no.
func _rise_spot() -> Vector3:
	var here := _soldier.global_position
	var toward := _soldier.locomotion.travel_direction()
	var base := GroundMath.yaw_toward(toward) if toward.length() > 0.5 else _soldier.rotation.y
	var space := _soldier.get_world_3d().direct_space_state
	for distance in SHIFT_DISTANCES:
		for i in SHIFT_DIRECTIONS:
			# 0, +30, −30, +60… respecto a donde va.
			var turn := ceili(i / 2.0) * (1.0 if i % 2 == 1 else -1.0) * TAU / SHIFT_DIRECTIONS
			var direction := Vector3.FORWARD.rotated(Vector3.UP, base + turn)
			var spot := here + direction * distance
			var from := spot + Vector3.UP * SHIFT_FLOOR_STEP * 2.0
			var ray := PhysicsRayQueryParameters3D.create(from, spot + Vector3.DOWN * SHIFT_FLOOR_STEP, 1, [_soldier.get_rid()])
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or absf((hit["position"] as Vector3).y - here.y) > SHIFT_FLOOR_STEP:
				continue
			spot.y = (hit["position"] as Vector3).y
			if _body_has_room(BODY_HEIGHTS[Stance.STANDING], spot) and _path_clear(here, spot, space):
				return spot
	return Vector3.INF


## Nada a la altura del cuerpo tumbado entre `from` y `to` (no se arrastra a través de una pared).
func _path_clear(from: Vector3, to: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var lift := Vector3.UP * BODY_HEIGHTS[Stance.PRONE] * 0.5
	var ray := PhysicsRayQueryParameters3D.create(from + lift, to + lift, 1, [_soldier.get_rid()])
	return space.intersect_ray(ray).is_empty()


func _apply(new_stance: Stance) -> void:
	blocked_reason = ""
	if _diving:
		_diving = false
		_dive_recovery_until = _clock.tick + roundi(DIVE_RECOVERY_SECONDS * SimulationClock.TICKS_PER_SECOND)
	_returning = false
	_ground_transition = false
	if new_stance == stance:
		return
	stance = new_stance
	change_count += 1
	stance_changed.emit(stance)
