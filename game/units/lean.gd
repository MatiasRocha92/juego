class_name Lean
extends Node

## Asomarse inclinado por el canto de una cobertura (D134). Es un eje propio, como la postura
## o la supresión, y este nodo es el único que lo escribe; lo piden PeekController (`start`,
## `stop`) y Soldier (al moverse o caer). Con los pies quietos detrás del canto, el tronco se
## inclina hacia un lado (de pie o de rodillas, según la postura al empezar): solo asoman la
## cabeza, un hombro y el fusil. Por la izquierda primero pasa el fusil al hombro izquierdo
## (SWAP_OUT, lo que dura `swap_left`), después se inclina (LEAN_OUT, `lean_*`); para volver,
## lo mismo al revés. Todo en ticks del reloj de simulación.
## Lo que mueve la inclinación es lo medido en el modelo (`tools/measure_lean.py`): los ojos,
## la cabeza, el pecho, la cadera y la boca del fusil se desplazan hacia ese lado (y bajan un
## poco) en proporción a `amount()`. Los `get_*_point()` de Soldier lo suman, así que la
## percepción, la línea de tiro, el disparo y la zona de impacto lo usan; y Soldier ajusta su
## cuerpo físico: la cápsula queda en las piernas (más estrecha) y una cápsula del tronco se
## inclina con él (`torso_segment`). Quien se asoma, por tanto, solo puede recibir balas en lo
## que asoma. Mientras se inclina o vuelve no dispara (FireControl) ni anda (Soldier retiene
## la marcha); la postura no cambia (Posture).
## JUG-039 (D222): asomo de solo la cabeza (`start(side, true)`): se inclina HEAD_DEPTH de lo
## normal, sin pasar el fusil de hombro ni subirlo; mira pero no dispara (FireControl).

enum Phase { NONE, SWAP_OUT, LEAN_OUT, LEANED, LEAN_IN, SWAP_BACK }

## Lo que duran `swap_left` (14 cuadros a 24 por segundo) y `lean_*` (9).
const SWAP_SECONDS: float = 14.0 / 24.0
## JUG-039: fracción de la inclinación completa que asoma solo la cabeza (los ojos, 0,18 m de
## pie): con los pies junto al canto (PeekController.corner_spot), pasan unos 10 cm de él.
const HEAD_DEPTH: float = 0.65
const LEAN_SECONDS: float = 9.0 / 24.0
const PHASE_TEXT: Dictionary = {
	Phase.SWAP_OUT: "pasando el fusil al hombro izquierdo", Phase.LEAN_OUT: "inclinándose",
	Phase.LEANED: "inclinado", Phase.LEAN_IN: "volviendo a cubierto",
	Phase.SWAP_BACK: "pasando el fusil al hombro derecho",
}
## A inclinación completa: desplazamiento hacia el lado (x, m) y cambio de altura (y, m) de cada
## punto del cuerpo (`tools/measure_lean.py`, media de los dos lados). `muzzle` es la boca del
## fusil desde el eje del cuerpo: va en el hombro del lado al que se asoma. `top`, la coronilla.
## ART-010: medidas de nuevo con los modelos importados, media también de los dos bandos.
## D149: otra vez, con la postura perfilada (el fusil al hombro izquierdo queda más afuera).
const OFFSETS: Dictionary = {
	Posture.Stance.STANDING: {
		&"eye": Vector2(0.27, -0.014), &"head": Vector2(0.31, -0.003), &"top": Vector2(0.35, 0.010),
		&"aim": Vector2(0.09, -0.005), &"hips": Vector2(0.08, -0.004), &"muzzle": Vector2(0.42, 0.072),
	},
	Posture.Stance.CROUCHED: {
		&"eye": Vector2(0.25, -0.011), &"head": Vector2(0.29, 0.001), &"top": Vector2(0.34, 0.014),
		&"aim": Vector2(0.07, -0.003), &"hips": Vector2(0.06, -0.002), &"muzzle": Vector2(0.41, 0.074),
	},
}
## Altura de la cadera (de donde sale el tronco que se inclina), por postura.
const HIPS_HEIGHTS: Dictionary = {Posture.Stance.STANDING: 0.95, Posture.Stance.CROUCHED: 0.6}
## Radios del cuerpo inclinado: el tronco (hombros de unos 0,4 m) y las piernas.
const TORSO_RADIUS: float = 0.2
const LEGS_RADIUS: float = 0.2
## D134: inclinado, el arma va algo menos firme que derecho.
const SPREAD_FACTOR: float = 1.15
const WORLD_LAYER: int = 1

var phase: Phase = Phase.NONE
## +1 a la derecha, -1 a la izquierda; 0 sin inclinarse.
var side: int = 0
## Postura con la que se inclinó (la postura no cambia mientras dura).
var stance: Posture.Stance = Posture.Stance.STANDING
## JUG-039: fracción de la inclinación completa (1, o HEAD_DEPTH asomando solo la cabeza).
var depth: float = 1.0
## Inclinaciones completas (pruebas y medidas).
var leaned_count: int = 0
var _clock: SimulationClock
var _phase_start_tick: int = 0
var _phase_end_tick: int = 0
## Pidió volver mientras salía: al terminar de salir, vuelve.
var _stop_requested: bool = false

@onready var _soldier: Soldier = get_parent()


func setup(clock: SimulationClock) -> void:
	_clock = clock


func is_active() -> bool:
	return phase != Phase.NONE


func is_leaned() -> bool:
	return phase == Phase.LEANED


## Cambiando de hombro, inclinándose o volviendo: no dispara.
func is_transitioning() -> bool:
	return is_active() and phase != Phase.LEANED


## El fusil está (o va) en el hombro izquierdo.
func on_left_shoulder() -> bool:
	return side < 0 and is_active() and depth >= 1.0


## «inclinado a la izquierda», o "" sin inclinarse.
func describe() -> String:
	if not is_active():
		return ""
	var text: String = PHASE_TEXT[phase]
	if phase == Phase.LEANED or phase == Phase.LEAN_OUT:
		text += " a la %s" % ("derecha" if side > 0 else "izquierda")
	return text


## Si puede inclinarse hacia `toward_side` desde donde está: de pie o de rodillas, quieto, sin
## cambiar de postura, con el fusil en las manos, y con sitio para el tronco (nada del
## escenario donde quedaría).
func can_lean(toward_side: int) -> bool:
	if is_active() or toward_side == 0 or _clock == null or not _soldier.is_capable():
		return false
	var posture := _soldier.posture
	if posture.is_transitioning() or posture.is_prone() or _soldier.locomotion.is_moving or _soldier.locomotion.is_braking() \
			or _soldier.locomotion.is_traversing():
		return false
	if _soldier.weapon_slung or _soldier.is_readying_weapon() or _soldier.is_recovering():
		return false
	return _torso_room(toward_side, posture.stance)


## Empieza a inclinarse hacia `toward_side` (+1 derecha, -1 izquierda); con `head_only`, solo la
## cabeza (JUG-039). Devuelve si empezó.
func start(toward_side: int, head_only: bool = false) -> bool:
	if not can_lean(toward_side):
		return false
	side = signi(toward_side)
	stance = _soldier.posture.stance
	depth = head_depth(stance) if head_only else 1.0
	_stop_requested = false
	_enter(Phase.SWAP_OUT if side < 0 and not head_only else Phase.LEAN_OUT)
	return true


## JUG-046 (D230): fracción de la inclinación que asoma solo la cabeza en `at_stance`: HEAD_DEPTH
## de pie y, de rodillas, la que saca los ojos tanto como de pie (el tronco agachado se inclina
## algo menos y se quedaba 1 cm más atrás del canto, lo justo para no ver).
static func head_depth(at_stance: Posture.Stance) -> float:
	var standing: Vector2 = OFFSETS[Posture.Stance.STANDING][&"eye"]
	var eye: Vector2 = OFFSETS[at_stance][&"eye"]
	return HEAD_DEPTH * standing.x / eye.x


## JUG-039: asomando solo la cabeza (no dispara).
func is_head_only() -> bool:
	return is_active() and depth < 1.0


## Vuelve a cubierto: deshace la inclinación desde donde vaya y, por la izquierda, devuelve el
## fusil al hombro derecho.
func stop() -> void:
	match phase:
		Phase.LEANED:
			_enter(Phase.LEAN_IN)
		Phase.LEAN_OUT:
			# Vuelve desde donde va: lo que ya se inclinó es lo que deshace.
			var done := _progress()
			_enter(Phase.LEAN_IN)
			_shift_progress(1.0 - done)
		Phase.SWAP_OUT:
			var done := _progress()
			_enter(Phase.SWAP_BACK)
			_shift_progress(1.0 - done)


## Fuera de combate: queda derecho en el acto (el cuerpo cae).
func cancel_now() -> void:
	phase = Phase.NONE
	side = 0


## Parte hecha de la fase en curso (0 a 1; presentación).
func phase_progress() -> float:
	return _progress() if is_active() else 0.0


## Cuánto está inclinado: 0 derecho, 1 del todo (solo la cabeza, como mucho HEAD_DEPTH).
func amount() -> float:
	match phase:
		Phase.LEAN_OUT:
			return _progress() * depth
		Phase.LEANED:
			return depth
		Phase.LEAN_IN:
			return (1.0 - _progress()) * depth
	return 0.0


## Desplazamiento en el mundo de un punto del cuerpo (`point`: eye, head, top, aim, hips o
## muzzle) por la inclinación de ahora.
func displacement(point: StringName) -> Vector3:
	var lean := amount()
	if lean <= 0.0:
		return Vector3.ZERO
	var offset: Vector2 = OFFSETS[stance][point]
	return (_right() * side * offset.x + Vector3.UP * offset.y) * lean


## El tronco inclinado, en coordenadas del soldado: de la cadera a la coronilla.
func torso_segment() -> PackedVector3Array:
	var segment := _torso_segment(amount(), stance)
	for i in segment.size():
		segment[i].x *= side
	return segment


func spread_factor() -> float:
	return SPREAD_FACTOR if is_active() else 1.0


func _physics_process(_delta: float) -> void:
	if _clock == null or not is_active():
		return
	if not _soldier.is_capable():
		cancel_now()
		return
	if _clock.tick < _phase_end_tick:
		return
	match phase:
		Phase.SWAP_OUT:
			_enter(Phase.LEAN_OUT)
		Phase.LEAN_OUT:
			_enter(Phase.LEANED)
			leaned_count += 1
		Phase.LEAN_IN:
			if side < 0 and depth >= 1.0:
				_enter(Phase.SWAP_BACK)
			else:
				phase = Phase.NONE
				side = 0
		Phase.SWAP_BACK:
			phase = Phase.NONE
			side = 0


func _enter(new_phase: Phase) -> void:
	phase = new_phase
	var seconds := SWAP_SECONDS if new_phase == Phase.SWAP_OUT or new_phase == Phase.SWAP_BACK else LEAN_SECONDS
	_phase_start_tick = _clock.tick
	_phase_end_tick = _clock.tick + roundi(seconds * SimulationClock.TICKS_PER_SECOND)


## Parte hecha de la fase en curso (0 a 1).
func _progress() -> float:
	var length := _phase_end_tick - _phase_start_tick
	if length <= 0:
		return 1.0
	return clampf(float(_clock.tick - _phase_start_tick) / length, 0.0, 1.0)


## Empieza la fase recién puesta como si llevara `done` de ella.
func _shift_progress(done: float) -> void:
	var length := _phase_end_tick - _phase_start_tick
	var shift := roundi(length * done)
	_phase_start_tick -= shift
	_phase_end_tick -= shift


func _right() -> Vector3:
	return GroundMath.flat(_soldier.global_basis.x).normalized()


static func _torso_segment(lean: float, at_stance: Posture.Stance) -> PackedVector3Array:
	var offsets: Dictionary = OFFSETS[at_stance]
	var hips: Vector2 = offsets[&"hips"]
	var top: Vector2 = offsets[&"top"]
	var hips_height: float = HIPS_HEIGHTS[at_stance]
	var top_height: float = Posture.BODY_HEIGHTS[at_stance]
	return PackedVector3Array([Vector3(hips.x * lean, hips_height + hips.y * lean, 0.0),
		Vector3(top.x * lean, top_height + top.y * lean, 0.0)])


## D134: el tronco inclinado del todo hacia `toward_side` no toca el escenario.
func _torso_room(toward_side: int, at_stance: Posture.Stance) -> bool:
	var segment := _torso_segment(1.0, at_stance)
	var shape := CapsuleShape3D.new()
	shape.radius = TORSO_RADIUS
	var local := capsule_transform(segment[0] * Vector3(toward_side, 1, 1), segment[1] * Vector3(toward_side, 1, 1), shape)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = _soldier.global_transform * local
	query.collision_mask = WORLD_LAYER
	return _soldier.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Transformación local y altura de una cápsula que va de `from` a `to` (pone `shape.height`).
static func capsule_transform(from: Vector3, to: Vector3, shape: CapsuleShape3D) -> Transform3D:
	var axis := to - from
	shape.height = maxf(axis.length(), shape.radius * 2.0)
	var basis := Basis(Vector3.BACK, atan2(-axis.x, axis.y))
	return Transform3D(basis, (from + to) * 0.5)
