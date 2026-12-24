class_name FireControl
extends Node

## Acciones de fuego de un soldado, excluyentes entre sí (empezar una cierra la otra):
## - Atacar: dispara al objetivo mientras lo tenga en línea de tiro, en alcance y con
##   munición. Si el escenario le tapa al objetivo termina la orden: nunca apunta a la
##   posición actual de un enemigo oculto. Si lo que se cruza es otra unidad, espera.
## - Suprimir una zona: dispara hacia un punto fijo (la altura de la cabeza sobre él, que
##   es por donde asoma quien está tras una pared baja: D079) hasta
##   un tick límite, mientras la línea llegue a la zona (ver `zone_blocker`). Es fuego a
##   lo que se recuerda o se supone, no a un enemigo concreto: las balas suprimen por
##   proximidad (SuppressionService) y dañan si dan a alguien.
## En las dos recarga cuando vacía el cargador.
## Aparte, sin ser una orden (D116): fuego en marcha. Mientras se mueve con una orden de
## moverse, MovingFire le da un blanco; aquí se le dispara caminando: el paso baja a
## WALK_FIRE_SPEED, el cuerpo mira al blanco y la dispersión crece. Se deja (y se vuelve a
## trotar) al parar, al perder el blanco o salir este del arco de delante. Trotando apuntando
## (JUG-031) no hay arco: de lado o hacia atrás, más despacio (`move_fire_pace`). No cierra ni abre
## órdenes: la de moverse sigue su curso.
## El fusil al hombro (D119/D177): lo está mientras dispara o anda en TACTICAL, y hasta
## LOWER_DELAY_SECONDS después; RUN es traslado bajo. PeekController lo mantiene mientras se
## asoma (`hold_aim`). Quien empieza a disparar sin tenerlo al hombro tarda RAISE_SECONDS
## en llevárselo (lo que dura la animación de subirlo) antes del primer disparo.
## Disciplina de cañón al disparar (D134): no se dispara si un compañero queda a menos de
## ALLY_CLEARANCE de la línea de tiro (aunque la bala no le diera): se espera, como cuando se
## cruza. Y con un compañero delante sin disparar (ScanSweep.masked), el fusil no está al
## hombro sino en guardia alta: para disparar, primero lo sube.

signal attack_finished(outcome: OrderOutcome.Kind)
signal shot_fired(from: Vector3, to: Vector3)

## Con supresión 1 la dispersión es (1 + esto) veces la del arma (doc 03 §4).
const SUPPRESSION_SPREAD_FACTOR: float = 2.0
## A un blanco que corre (SPRINT_SPEED) la dispersión es (1 + esto) veces mayor; al paso,
## en proporción a su velocidad. Seguir con el arma a quien se mueve cuesta (D078).
const MOVING_TARGET_SPREAD_FACTOR: float = 1.0
## D193: fuego controlado. Atacando a un blanco a más de CONTROLLED_FIRE_DISTANCE no dispara
## con el retroceso por encima de CONTROLLED_FIRE_RECOIL: espera a recuperarse y tira más
## preciso, algo más despacio. Más cerca, y suprimiendo, tira a la cadencia del arma.
const CONTROLLED_FIRE_DISTANCE: float = 25.0
const CONTROLLED_FIRE_RECOIL: float = 0.15
## La línea llega a la zona si el primer obstáculo del escenario está a esta distancia
## del punto apuntado o menos: una pared baja delante del enemigo es parte de la zona.
const ZONE_RADIUS: float = 2.5
## JUG-083 (D270): una bala disparada a propósito a través de una pared fina atraviesa como mucho
## MAX_PENETRATIONS y llega con THROUGH_WALL_DAMAGE de su daño.
const MAX_PENETRATIONS: int = 1
const THROUGH_WALL_DAMAGE: float = 0.6
## Motivo de `attack_blocker` cuando el escenario tapa la línea.
const NO_LINE: String = "sin línea de tiro"
## Fuego en marcha (D116): paso al que camina mientras tira y arco
## a cada lado de la dirección de la marcha en el que puede estar el blanco.
const WALK_FIRE_SPEED: float = 1.6
const WALK_FIRE_ARC_DEGREES: float = 70.0
## JUG-031 (F2-3): trotando apuntando (Gait.TACTICAL) el blanco puede estar en cualquier
## dirección: anda de lado o hacia atrás mirándolo. El paso baja con el desvío entre la marcha y
## el blanco: WALK_FIRE_SPEED hasta WALK_FIRE_FRONT_DEGREES, WALK_FIRE_SIDE_SPEED de lado (90°)
## y WALK_FIRE_BACK_SPEED hacia atrás (180°), en línea recta entre ellos.
const WALK_FIRE_FRONT_DEGREES: float = 45.0
const WALK_FIRE_SIDE_SPEED: float = 1.3
const WALK_FIRE_BACK_SPEED: float = 1.0
## D119: subir el fusil al hombro (lo que dura `raise_*` en Godot: 10 cuadros a 24 por
## segundo, con el primero quieto) y cuánto sigue al hombro tras dejar de disparar o de caminar.
const RAISE_SECONDS: float = WeaponComponent.CARRY_SECONDS
const LOWER_DELAY_SECONDS: float = WeaponComponent.LOWER_DELAY_SECONDS
## D134: distancia mínima entre la línea de tiro y el cuerpo de un compañero (m).
const ALLY_CLEARANCE: float = 0.15
## JUG-077 (D264): semiángulo máximo (grados) del cono de dispersión que se aparta de los compañeros.
const ALLY_CONE_MAX_DEGREES: float = 45.0
const UNITS_LAYER: int = 2

@export var weapon: WeaponComponent

var is_attacking: bool = false
var target: Soldier
var is_suppressing: bool = false
## Punto apuntado al suprimir (la cabeza de alguien de pie en el punto de la orden).
var suppress_point: Vector3 = Vector3.ZERO
var suppress_until_tick: int = 0
## Blanco del fuego en marcha (D116), o null. Lo da MovingFire y lo quita este nodo.
var move_target: Soldier = null
## Disparos en marcha (pruebas y medidas).
var move_shot_count: int = 0
## Veces que tuvo que subir el fusil antes de disparar (pruebas y medidas, D119).
var raise_count: int:
	get:
		return weapon.raise_count
var _clock: SimulationClock
var _damage: DamageService
var _rng := RandomNumberGenerator.new()
## JUG-053 (D237): zonas del cuerpo lógico (`hit_zone_of`). Por debajo de esta altura sobre el
## suelo (m), una pierna; a más de ARM_SIDE (m) del eje del cuerpo, un brazo; tendido, a más de
## PRONE_LEGS_BACK (m) del nodo hacia los pies, una pierna.
const LEG_HEIGHTS: Dictionary = {Posture.Stance.STANDING: 0.85, Posture.Stance.CROUCHED: 0.45}
const ARM_SIDE: float = 0.2
const PRONE_LEGS_BACK: float = 0.1
## Con la dirección del tiro, un brazo solo si llega de frente o de espaldas: el coseno con el
## frente de la víctima, al menos esto. Desde el flanco el brazo tapa el tronco y la bala lo
## atraviesa hasta el pecho («body»); sin esta regla, la superficie lateral de la cápsula daba
## siempre «brazo» y, como los brazos no bajan de LIMB_MIN_HEALTH, nunca caía (CQB-03).
const ARM_FRONTAL_MIN: float = 0.5
## Consulta reutilizable por instancia, sin guardar resultados ni redondear longitud.
var _ally_shape: BoxShape3D
var _ally_query: PhysicsShapeQueryParameters3D
## JUG-019: rayo de tiro reutilizable (excluye al propio soldado), como el que crea LineOfFire.cast.
var _shot_query: PhysicsRayQueryParameters3D
## JUG-083 (D270): la supresión en curso atraviesa paredes finas (SUPPRESS con THROUGH_WALL_PARAMETER).
## Solo entonces: una bala perdida de otro fuego todavía se para en la pared.
var through_walls: bool = false
## F6-4 (D276): disparos que aún salen con prisa (sorprendido al ver al enemigo): HURRIED_SPREAD veces
## más dispersos. Lo pone AutonomousFire; cada disparo a un blanco gasta uno.
var hurried_shots: int = 0
const HURRIED_SPREAD: float = 2.5
var _wall_query: PhysicsRayQueryParameters3D
## JUG-019: punto al que se apuntaría según el último `line_blocker` (pecho, o la cabeza si solo
## ella está libre): lo mismo que daría `aim_point_for` en ese instante, sin repetir los rayos.
var _line_aim: Vector3 = Vector3.ZERO

@onready var _soldier: Soldier = get_parent()


func setup(clock: SimulationClock, damage: DamageService, rng_seed: int) -> void:
	_clock = clock
	_damage = damage
	_rng.seed = rng_seed


## Vuelve a sembrar la dispersión (Lab.reseed, D086).
func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed


## Hay una acción de fuego en curso (atacar o suprimir).
func is_busy() -> bool:
	return is_attacking or is_suppressing


## D119: el fusil va al hombro (apuntando o subiéndolo), no en guardia baja o alta.
## D175: consultas/delegados de compatibilidad; los estados y tiempos son de WeaponComponent.
func is_shouldered() -> bool:
	return weapon.is_shouldered()


func is_raising() -> bool:
	return weapon.is_raising()


func hold_aim(until_tick: int) -> void:
	weapon.hold_aim(until_tick)


func lower_aim() -> void:
	if _clock != null and not is_busy() and not is_firing_on_move():
		weapon.lower_aim()


func is_lowering() -> bool:
	return weapon.is_lowering()


func release_aim() -> void:
	weapon.release_aim()


## La orden cambia, pero repetirla con el encare pendiente no vuelve a iniciar el coste.
func _begin_fire_action() -> void:
	if not is_shouldered():
		_start_raise()
	cancel(OrderOutcome.Kind.SUPERSEDED)
	through_walls = false


func _start_raise() -> void:
	weapon.start_raise()


func attack(new_target: Soldier) -> void:
	_begin_fire_action()
	target = new_target
	is_attacking = true
	if not _soldier.locomotion.is_braking():
		_soldier.face(target.global_position - _soldier.global_position)


## Suprime la zona de `ground_point` hasta `until_tick`.
func suppress(ground_point: Vector3, until_tick: int, through: bool = false) -> void:
	_begin_fire_action()
	through_walls = through
	suppress_point = zone_aim_point(ground_point)
	suppress_until_tick = until_tick
	is_suppressing = true
	if not _soldier.locomotion.is_braking():
		_soldier.face(suppress_point - _soldier.global_position)


func suppress_seconds_left() -> float:
	if not is_suppressing:
		return 0.0
	return maxf(suppress_until_tick - _clock.tick, 0) / float(SimulationClock.TICKS_PER_SECOND)


func cancel(outcome: OrderOutcome.Kind) -> void:
	if is_busy():
		_finish(outcome)


## Empieza a disparar en marcha a `new_target` (D116; lo decide MovingFire).
func fire_on_move(new_target: Soldier) -> void:
	move_target = new_target
	_aim_on_move()


## Deja de disparar en marcha: vuelve al paso de la orden y a mirar hacia donde va.
func stop_fire_on_move() -> void:
	move_target = null
	_soldier.locomotion.pace_limit = INF
	_soldier.locomotion.heading = Vector3.INF


func is_firing_on_move() -> bool:
	return move_target != null


## `candidate` cae en el arco de delante de la marcha (D116): a quien queda detrás o al
## costado no se le dispara caminando, salvo trotando apuntando (JUG-031), que lo admite todo.
func in_move_arc(candidate: Soldier) -> bool:
	var off := _move_off_degrees(candidate)
	if off < 0.0:
		return false
	return off <= WALK_FIRE_ARC_DEGREES or _soldier.locomotion.gait == Locomotion.Gait.TACTICAL


## Ángulo (grados) entre la marcha y la dirección hacia `candidate`, o -1 sin una de las dos.
func _move_off_degrees(candidate: Soldier) -> float:
	var travel := _soldier.locomotion.travel_direction()
	var toward := GroundMath.flat(candidate.global_position - _soldier.global_position).normalized()
	if travel.is_zero_approx() or toward.is_zero_approx():
		return -1.0
	return rad_to_deg(travel.angle_to(toward))


## JUG-031: paso al que camina disparando a `candidate`, según el desvío entre marcha y blanco.
func move_fire_pace(candidate: Soldier) -> float:
	var off := maxf(_move_off_degrees(candidate), 0.0)
	if off <= WALK_FIRE_FRONT_DEGREES:
		return WALK_FIRE_SPEED
	if off <= 90.0:
		return lerpf(WALK_FIRE_SPEED, WALK_FIRE_SIDE_SPEED, (off - WALK_FIRE_FRONT_DEGREES) / (90.0 - WALK_FIRE_FRONT_DEGREES))
	return lerpf(WALK_FIRE_SIDE_SPEED, WALK_FIRE_BACK_SPEED, (off - 90.0) / 90.0)


## Motivo por el que no podría atacar ahora a `candidate`, o "" si puede.
func attack_blocker(candidate: Soldier) -> String:
	if weapon.is_out_of_ammo():
		return "sin munición"
	var distance := _soldier.get_muzzle_point().distance_to(candidate.get_aim_point())
	if distance > weapon.definition.max_range:
		return "objetivo fuera de alcance (%.0f m > %.0f m)" % [distance, weapon.definition.max_range]
	match line_blocker(candidate):
		LineOfFire.Blocker.WORLD:
			return NO_LINE
		LineOfFire.Blocker.UNIT:
			return "otra unidad en la línea de tiro"
	return ""


## Motivo por el que no podría suprimir ahora la zona de `ground_point`, o "" si puede.
## Un aliado en medio no lo impide: solo hace esperar.
func suppress_blocker(ground_point: Vector3, through: bool = false) -> String:
	if weapon.is_out_of_ammo():
		return "sin munición"
	var aim := zone_aim_point(ground_point)
	var distance := _soldier.get_muzzle_point().distance_to(aim)
	if distance > weapon.definition.max_range:
		return "zona fuera de alcance (%.0f m > %.0f m)" % [distance, weapon.definition.max_range]
	var kept := through_walls
	through_walls = through
	var blocked := zone_blocker(aim) == LineOfFire.Blocker.WORLD
	through_walls = kept
	if blocked:
		return "sin línea de tiro hacia la zona"
	return ""


## JUG-083 (D270): paredes finas que cruzaría una ráfaga a la zona de `ground_point` si se dispara a
## través de ellas (la línea, por lo demás, llega y no tiene compañeros cerca); -1 si no se puede.
func through_wall_count(ground_point: Vector3) -> int:
	var aim := zone_aim_point(ground_point)
	var kept := through_walls
	through_walls = true
	var blocker := zone_blocker(aim)
	var walls := int(_cast_through(_soldier.get_muzzle_point(), aim)["walls"])
	through_walls = kept
	return walls if blocker == LineOfFire.Blocker.NONE else -1


## JUG-083 (D270): lo primero que toca la línea de `from` a `to`, atravesando (con `through_walls`)
## hasta MAX_PENETRATIONS paredes finas: {hit, walls}.
func _cast_through(from: Vector3, to: Vector3) -> Dictionary:
	var hit := LineOfFire.cast_with(_space(), _ray(), from, to)
	var walls := 0
	if not through_walls:
		return {"hit": hit, "walls": 0}
	if _wall_query == null:
		_wall_query = LineOfFire.shot_query([_soldier.get_rid()] as Array[RID])
	var exclude: Array[RID] = [_soldier.get_rid()]
	while not hit.is_empty() and walls < MAX_PENETRATIONS and LineOfFire.is_penetrable(hit["collider"]):
		walls += 1
		exclude.append(hit["rid"])
		_wall_query.exclude = exclude
		hit = LineOfFire.cast_with(_space(), _wall_query, from, to)
	return {"hit": hit, "walls": walls}


static func zone_aim_point(ground_point: Vector3) -> Vector3:
	return ground_point + Vector3.UP * Soldier.HEAD_HEIGHT


## Qué tapa la línea hacia el punto apuntado de una zona: WORLD si el escenario la corta a
## más de ZONE_RADIUS del punto, UNIT si lo primero es un aliado, NONE si llega (también si
## lo primero es un enemigo: se le dispara).
func zone_blocker(aim: Vector3) -> LineOfFire.Blocker:
	var muzzle := _soldier.get_muzzle_point()
	# JUG-083 (D270): con `through_walls`, a través de una pared fina.
	var hit: Dictionary = _cast_through(muzzle, aim)["hit"]
	# JUG-080 (D267): sin nada hasta el punto, la bala sigue de largo (`fire_shot`, hasta su alcance):
	# un compañero detrás del punto también tapa. Antes solo se miraba hasta el punto, y en la ráfaga
	# de reconocimiento de la agresiva le dio en la cabeza a uno que cruzaba más allá.
	var reach: Vector3 = hit["position"] if not hit.is_empty() else _shot_end(muzzle, aim)
	if ally_near_line(muzzle, reach):
		return LineOfFire.Blocker.UNIT
	if hit.is_empty():
		return LineOfFire.Blocker.NONE
	var unit := hit["collider"] as Soldier
	if unit != null:
		return LineOfFire.Blocker.UNIT if unit.faction_id == _soldier.faction_id else LineOfFire.Blocker.NONE
	var position: Vector3 = hit["position"]
	return LineOfFire.Blocker.NONE if position.distance_to(aim) <= ZONE_RADIUS else LineOfFire.Blocker.WORLD


## Hasta dónde llegaría una bala disparada de `muzzle` hacia `aim` sin dispersión: lo primero que
## toque en la línea prolongada hasta el alcance del arma, o el final del alcance.
func _shot_end(muzzle: Vector3, aim: Vector3) -> Vector3:
	var end := muzzle + (aim - muzzle).normalized() * weapon.definition.max_range
	var hit: Dictionary = _cast_through(muzzle, end)["hit"]
	return hit["position"] if not hit.is_empty() else end


## Qué tapa la línea de tiro al punto al que se apuntaría (ver `aim_point_for`).
func line_blocker(candidate: Soldier) -> LineOfFire.Blocker:
	var chest_point := candidate.get_aim_point()
	var chest := _blocker_to(candidate, chest_point)
	_line_aim = chest_point
	if chest == LineOfFire.Blocker.NONE:
		return chest
	var head_point := candidate.get_head_point()
	var head := _blocker_to(candidate, head_point)
	if head == LineOfFire.Blocker.NONE:
		_line_aim = head_point
	# JUG-077 (D264): el pecho tras una pared y la cabeza solo tapada por un compañero (o su cono de
	# dispersión): lo que impide el tiro es el compañero, así que se espera, como al cruzarse.
	if head == LineOfFire.Blocker.UNIT and chest == LineOfFire.Blocker.WORLD:
		return head
	return head if head == LineOfFire.Blocker.NONE else chest


## Se apunta al pecho; si el pecho está tapado y la cabeza no (tras una pared baja), a la
## cabeza, que es lo que asoma. Así una cobertura parcial reduce los impactos sin anularlos.
func aim_point_for(candidate: Soldier) -> Vector3:
	if _blocker_to(candidate, candidate.get_aim_point()) == LineOfFire.Blocker.NONE:
		return candidate.get_aim_point()
	if _blocker_to(candidate, candidate.get_head_point()) == LineOfFire.Blocker.NONE:
		return candidate.get_head_point()
	return candidate.get_aim_point()


## Si la acción de fuego en curso tendría línea con la boca del arma a `muzzle_height` sobre
## los pies: al blanco (pecho o cabeza) o a la zona. Para elegir postura sin cambiarla
## (PostureController, D089). Sin acción de fuego, false.
func line_clear_at(muzzle_height: float) -> bool:
	var origin := _soldier.global_position + Vector3.UP * muzzle_height
	if is_attacking and is_instance_valid(target):
		return _blocker_to(target, target.get_aim_point(), origin) == LineOfFire.Blocker.NONE \
			or _blocker_to(target, target.get_head_point(), origin) == LineOfFire.Blocker.NONE
	if is_suppressing:
		var hit := LineOfFire.cast_with(_space(), _ray(), origin, suppress_point)
		return hit.is_empty() or hit["collider"] is Soldier \
			or (hit["position"] as Vector3).distance_to(suppress_point) <= ZONE_RADIUS
	return false


## Si con la boca a `muzzle_height` sobre los pies habría línea a `candidate` (pecho o cabeza).
func line_clear_from(candidate: Soldier, muzzle_height: float) -> bool:
	var origin := _soldier.global_position + Vector3.UP * muzzle_height
	return _blocker_to(candidate, candidate.get_aim_point(), origin) == LineOfFire.Blocker.NONE \
		or _blocker_to(candidate, candidate.get_head_point(), origin) == LineOfFire.Blocker.NONE


func _blocker_to(candidate: Soldier, point: Vector3, origin: Vector3 = Vector3.INF) -> LineOfFire.Blocker:
	var from := origin if origin.is_finite() else _soldier.get_muzzle_point()
	var blocker := LineOfFire.blocker_with(_space(), _ray(), from, point, candidate)
	if blocker == LineOfFire.Blocker.NONE and ally_near_line(from, point, candidate, spread_degrees(candidate)):
		return LineOfFire.Blocker.UNIT
	return blocker


## D134: algún compañero capaz queda a menos de ALLY_CLEARANCE de la línea de `from` a `to`
## (contra los cuerpos de la capa 2).
## JUG-077 (D264): y del cono de la dispersión: a `spread` grados (semiángulo; < 0, el de ahora sin
## blanco), el margen crece con la distancia a lo largo de la línea. Antes era un prisma de medio
## ancho fijo: en la escalera, el de detrás disparó a un defensor de arriba con la cabeza del de
## delante a unos centímetros de la línea, y la bala desviada le dio. Con dispersión 0, lo de antes:
## el eje del cuerpo a menos de BODY_RADIUS + ALLY_CLEARANCE de la línea.
func ally_near_line(from: Vector3, to: Vector3, ignore: Soldier = null, spread: float = -1.0) -> bool:
	var line := to - from
	var length := line.length()
	if length < 0.01:
		return false
	# Con mucha dispersión (suprimido, en marcha, con retroceso) el ángulo pasa de 90° y la tangente
	# sale negativa: se limita a ALLY_CONE_MAX_DEGREES.
	var cone := tan(deg_to_rad(clampf(spread if spread >= 0.0 else spread_degrees(), 0.0, ALLY_CONE_MAX_DEGREES)))
	if _ally_query == null:
		_ally_shape = BoxShape3D.new()
		_ally_query = PhysicsShapeQueryParameters3D.new()
		_ally_query.shape = _ally_shape
		_ally_query.collision_mask = UNITS_LAYER
		_ally_query.exclude = [_soldier.get_rid()]
	var half := ALLY_CLEARANCE + length * cone
	var size := Vector3(half * 2.0, half * 2.0, length)
	if _ally_shape.size != size:
		_ally_shape.size = size
	var up := Vector3.UP if absf(line.normalized().dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	_ally_query.transform = Transform3D(Basis.looking_at(line, up), from + line * 0.5)
	for hit in _space().intersect_shape(_ally_query, 16):
		var other := hit["collider"] as Soldier
		if other == null or other == ignore or other.faction_id != _soldier.faction_id or not other.is_capable():
			continue
		if cone <= 0.0:
			return true
		# El eje del cuerpo (de la base a lo alto de la cápsula) y su punto más cercano a la línea.
		var base := other.global_position + Vector3.UP * Soldier.BODY_RADIUS
		var top := other.global_position + Vector3.UP * maxf(other.posture.body_height() - Soldier.BODY_RADIUS, Soldier.BODY_RADIUS)
		var closest := Geometry3D.get_closest_points_between_segments(from, to, base, top)
		var along := from.distance_to(closest[0])
		if closest[0].distance_to(closest[1]) < Soldier.BODY_RADIUS + ALLY_CLEARANCE + along * cone:
			return true
	return false


## Semiángulo de dispersión actual: el del arma, ampliado por la supresión y, si se
## dispara a `target`, por lo deprisa que se mueve (D078).
func spread_degrees(target: Soldier = null) -> float:
	var spread := weapon.definition.spread_degrees * (1.0 + SUPPRESSION_SPREAD_FACTOR * _soldier.suppression.value)
	# D117: de rodillas o tendido, el arma va más firme.
	spread *= _soldier.posture.spread_factor()
	# D134: inclinado por un canto, algo menos firme.
	spread *= _soldier.lean.spread_factor()
	if target != null:
		var speed := GroundMath.flat(target.velocity).length()
		spread *= 1.0 + MOVING_TARGET_SPREAD_FACTOR * clampf(speed / Locomotion.SPRINT_SPEED, 0.0, 1.0)
	# D176: velocidad real y asentamiento, también al frenar/cambiar de orden.
	spread *= weapon.motion_spread_factor()
	# D193: el retroceso del fuego sostenido.
	spread *= weapon.recoil_spread_factor()
	# JUG-053 (D237): con un brazo herido sin vendar.
	spread *= _soldier.health.aim_factor()
	# JUG-066 (D250): aturdido por una explosión.
	spread *= _soldier.concussion.aim_factor()
	# F6-5 (D277): con miedo, apunta peor.
	spread *= MoraleService.fear_factor(_soldier)
	return spread


## Dispara una vez hacia `aim_point` (el de `target`, si se le ataca), con dispersión.
## Devuelve el ID de la entidad dañada o "". Comprueba munición y cadencia quien llama.
func fire_shot(aim_point: Vector3, target: Soldier = null) -> String:
	var origin := _soldier.get_muzzle_point()
	# Última comprobación tras orientar, también para llamadas directas de laboratorio.
	if weapon.clearance_enabled and (not weapon.is_aim_ready() or weapon.is_reloading() \
		or weapon.is_waiting_to_reload() or weapon.sample_barrel(aim_point - origin)):
		return ""
	var spread := spread_degrees(target)
	if hurried_shots > 0 and target != null:
		spread *= HURRIED_SPREAD
		hurried_shots -= 1
	var direction := LineOfFire.spread_direction((aim_point - origin).normalized(), spread, _rng)
	var end := origin + direction * weapon.definition.max_range
	weapon.consume_shot()

	# JUG-083 (D270): disparando a través de una pared fina, la atraviesa y llega con menos daño.
	var through := _cast_through(origin, end)
	var hit: Dictionary = through["hit"]
	var damage_factor := pow(THROUGH_WALL_DAMAGE, int(through["walls"]))
	var hit_id := ""
	if not hit.is_empty():
		end = hit["position"]
		var victim := hit["collider"] as Soldier
		if victim != null and victim.is_capable():
			var zone := hit_zone_of(victim, end, direction)
			var event := _damage.new_event(_soldier.entity_id, victim.entity_id, end, "bullet",
				bullet_damage(zone) * damage_factor, _clock.tick)
			event.hit_zone = zone
			event.direction = direction
			if _damage.apply(event):
				hit_id = victim.entity_id
				# JUG-068 (D252): una bala de gran calibre puede arrancar el miembro.
				var lost := LimbLoss.bullet_zone(weapon.definition.limb_amputation_chance, zone,
					end.y - victim.global_position.y, victim.posture.is_prone(), _rng)
				if not lost.is_empty():
					victim.health.amputate(lost, end - direction * 0.5)
		elif victim == null:
			# JUG-226: la bala pega en un vehículo: su modelo de daño la resuelve en ese punto.
			var vehicle := TrackedVehicle.of_collider(hit["collider"])
			if vehicle != null and vehicle.damage_model != null:
				var profile := ArmorPenetration.for_weapon(weapon.definition.weapon_id)
				if profile != null:
					vehicle.damage_model.resolve_ray_hit(hit, direction, profile, origin.distance_to(end), _soldier.entity_id)
	shot_fired.emit(origin, end)
	return hit_id


## JUG-053 (D237): daño de una bala según la zona: en el tronco, al azar entre
## `torso_damage_min` y `torso_damage_max`; en otra zona, el del arma (la cabeza mata igual y los
## miembros los limita HealthComponent).
func bullet_damage(zone: String) -> float:
	if zone != "body":
		return weapon.definition.damage
	return _rng.randf_range(weapon.definition.torso_damage_min, weapon.definition.torso_damage_max)


## «head» si el impacto queda a menos de la profundidad de la zona de la cabeza de su postura
## (Posture.HEAD_ZONE_DEPTHS) bajo la cabeza de la víctima (D100, D117). Si no, JUG-053 (D237),
## según dónde cae respecto a su cuerpo lógico (no lee la pose):
## - de pie o agachado: una pierna por debajo de LEG_HEIGHTS; un brazo, a más de ARM_SIDE del eje
##   del cuerpo a su derecha o izquierda; si no, «body»;
## - tendido (la cápsula es baja): una pierna por detrás de PRONE_LEGS_BACK desde el nodo hacia los
##   pies; un brazo, por delante y a más de ARM_SIDE; si no, «body».
## Con `direction` (la del tiro), de pie o agachado la distancia al eje se mide sobre la silueta
## que ve el tirador (perpendicular al tiro) y el brazo pide un tiro de frente o de espaldas
## (ARM_FRONTAL_MIN); tendido, a lo largo del cuerpo, a un lado de la silueta, brazos de frente y
## piernas desde los pies, y desde el flanco solo pierna o tronco. Sin ella, como antes, sobre el
## costado de la víctima. Así ningún ángulo da siempre un miembro (que no baja de LIMB_MIN_HEALTH).
static func hit_zone_of(victim: Soldier, impact: Vector3, direction: Vector3 = Vector3.ZERO) -> String:
	if impact.y >= victim.get_head_point().y - victim.posture.head_zone_depth():
		return "head"
	var facing := victim.get_facing()
	var right := facing.cross(Vector3.UP).normalized()
	var axis := victim.get_center()
	var local := GroundMath.flat(impact - axis)
	var side := local.dot(right)
	var ahead := local.dot(facing)
	var side_name := "right" if side >= 0.0 else "left"
	var shot := GroundMath.flat(direction)
	shot = shot.normalized() if not shot.is_zero_approx() else Vector3.ZERO
	if victim.posture.stance == Posture.Stance.PRONE and shot != Vector3.ZERO:
		# A lo largo del cuerpo: de frente, a un lado de la silueta, los brazos (adelante con el
		# fusil); desde los pies, las piernas abiertas; en el centro, el tronco. Desde el flanco,
		# por la posición a lo largo (sin brazos: la superficie lateral no dice nada).
		var along := shot.dot(facing)
		if absf(along) >= ARM_FRONTAL_MIN:
			if (local - shot * local.dot(shot)).length() >= ARM_SIDE:
				return ("arm_" if along < 0.0 else "leg_") + side_name
			return "body"
		return "leg_" + side_name if ahead <= -PRONE_LEGS_BACK else "body"
	if victim.posture.stance == Posture.Stance.PRONE:
		if ahead <= -PRONE_LEGS_BACK:
			return "leg_" + side_name
		if ahead > 0.0 and absf(side) >= ARM_SIDE:
			return "arm_" + side_name
		return "body"
	if impact.y - victim.global_position.y < LEG_HEIGHTS.get(victim.posture.stance, 0.85):
		return "leg_" + side_name
	var across := side
	if shot != Vector3.ZERO:
		if absf(shot.dot(facing)) < ARM_FRONTAL_MIN:
			return "body"
		across = (local - shot * local.dot(shot)).length()
	if absf(across) >= ARM_SIDE:
		return "arm_" + side_name
	return "body"


func _physics_process(_delta: float) -> void:
	if is_busy() and is_firing_on_move():
		stop_fire_on_move()
	_update_shouldered()
	if is_attacking:
		_process_attack()
	elif is_suppressing:
		_process_suppression()
	elif is_firing_on_move():
		_process_move_fire()
	if weapon.is_waiting_to_reload() and not _soldier.locomotion.is_moving and not _soldier.locomotion.is_braking():
		var direction := weapon.reload_direction()
		if not direction.is_zero_approx():
			_soldier.rotation.y = rotate_toward(_soldier.rotation.y, GroundMath.yaw_toward(direction),
				Locomotion.turn_rate(0.0) * get_physics_process_delta_time())


## D119: sin el fusil en las manos (caído, recogiéndolo, a la espalda) no está al hombro;
## disparando o andando en TACTICAL, sigue al hombro LOWER_DELAY_SECONDS más.
func _update_shouldered() -> void:
	weapon.refresh_readiness()


func _process_move_fire() -> void:
	if not _move_fire_allowed():
		stop_fire_on_move()
		return
	_aim_on_move()
	if weapon.rounds_in_magazine == 0 and not weapon.is_out_of_ammo():
		weapon.start_reload()
		return
	# D119: echó a andar desde la guardia y aún sube el fusil.
	if _soldier.locomotion.is_holding() or not weapon.is_aim_ready() or not weapon.can_fire():
		return
	match line_blocker(move_target):
		LineOfFire.Blocker.WORLD:
			stop_fire_on_move()
		LineOfFire.Blocker.NONE:
			var rounds_before := weapon.rounds_in_magazine
			# `_line_aim` es `aim_point_for(move_target)` de este mismo instante (JUG-019).
			fire_shot(_line_aim, move_target)
			if weapon.rounds_in_magazine < rounds_before:
				move_shot_count += 1


func _move_fire_allowed() -> bool:
	return is_instance_valid(move_target) and move_target.is_capable() and _soldier.is_capable() \
		and _soldier.locomotion.is_moving and not _soldier.locomotion.is_sprinting() \
		and not weapon.is_out_of_ammo() and not _soldier.weapon_slung and not _soldier.is_readying_weapon() \
		and not _soldier.is_recovering() and not _soldier.is_tending() \
		and _soldier.get_muzzle_point().distance_to(move_target.get_aim_point()) <= weapon.definition.max_range \
		and in_move_arc(move_target)


func _aim_on_move() -> void:
	if is_instance_valid(move_target):
		_soldier.locomotion.heading = GroundMath.flat(move_target.global_position - _soldier.global_position)
		_soldier.locomotion.pace_limit = move_fire_pace(move_target)


func _process_attack() -> void:
	if not is_instance_valid(target) or not target.is_capable():
		_finish(OrderOutcome.Kind.TARGET_DOWN)
		return
	if not _ready_to_fire():
		return
	if _soldier.get_muzzle_point().distance_to(target.get_aim_point()) > weapon.definition.max_range:
		_finish(OrderOutcome.Kind.OUT_OF_RANGE)
		return
	# Se gira antes de mirar la línea: inclinado por un canto, la boca del arma depende del
	# rumbo del cuerpo y el giro podría dejarla tras la esquina.
	var yaw := _soldier.rotation.y
	_soldier.face(target.global_position - _soldier.global_position)
	match line_blocker(target):
		LineOfFire.Blocker.WORLD:
			_soldier.rotation.y = yaw
			_finish(OrderOutcome.Kind.TARGET_LOST)
		LineOfFire.Blocker.UNIT:
			_soldier.rotation.y = yaw  # Alguien se cruza: se espera sin disparar; sigue a la vista.
		LineOfFire.Blocker.NONE:
			if is_controlling_fire():
				return
			# `_line_aim` es `aim_point_for(target)` de este mismo instante (JUG-019).
			fire_shot(_line_aim, target)


## D193: atacando a un blanco lejano, espera a que baje el retroceso antes del siguiente disparo.
func is_controlling_fire() -> bool:
	return is_attacking and is_instance_valid(target) and weapon.recoil() > CONTROLLED_FIRE_RECOIL \
		and GroundMath.flat_distance(_soldier.global_position, target.global_position) > CONTROLLED_FIRE_DISTANCE


func _process_suppression() -> void:
	if _clock.tick >= suppress_until_tick:
		_finish(OrderOutcome.Kind.FINISHED)
		return
	if not _ready_to_fire():
		return
	# Como en el ataque: girado antes de mirar la línea.
	var yaw := _soldier.rotation.y
	_soldier.face(suppress_point - _soldier.global_position)
	match zone_blocker(suppress_point):
		LineOfFire.Blocker.WORLD:
			_soldier.rotation.y = yaw
			_finish(OrderOutcome.Kind.TARGET_LOST)
		LineOfFire.Blocker.UNIT:
			_soldier.rotation.y = yaw
		LineOfFire.Blocker.NONE:
			fire_shot(suppress_point)


## Munición y cadencia; recarga si el cargador está vacío. Termina sin munición. Mientras
## cambia de postura espera sin disparar ni comprobar la línea (D087): quien se incorpora
## todavía no ve por encima de la pared y no debe dar el blanco por perdido.
func _ready_to_fire() -> bool:
	# D171: terminar la frenada antes del giro de ataque; todavía no hay pasos laterales.
	if _soldier.locomotion.is_braking():
		return false
	if weapon.is_out_of_ammo():
		_finish(OrderOutcome.Kind.OUT_OF_AMMO)
		return false
	if weapon.rounds_in_magazine == 0:
		weapon.start_reload()
		return false
	if _soldier.posture.is_transitioning():
		# D119: si aún tenía que subir el fusil, lo sube al terminar el cambio (como se ve).
		if is_raising():
			weapon.defer_raise()
		return false
	# D134: cambiando de hombro, inclinándose o volviendo del canto. JUG-039: asomando solo la
	# cabeza, mira, no dispara.
	if _soldier.lean.is_transitioning() or _soldier.lean.is_head_only():
		return false
	# Recién tratado: se levanta y recoge el fusil antes de disparar (D111).
	if _soldier.is_recovering():
		return false
	# Con el fusil a la espalda o mientras lo descuelga (D114).
	if _soldier.weapon_slung or _soldier.is_readying_weapon():
		return false
	# D119: llevándose el fusil al hombro.
	if not weapon.is_aim_ready():
		return false
	return weapon.can_fire()


func _finish(outcome: OrderOutcome.Kind) -> void:
	is_attacking = false
	is_suppressing = false
	target = null
	attack_finished.emit(outcome)


func _ray() -> PhysicsRayQueryParameters3D:
	if _shot_query == null:
		var exclude: Array[RID] = [_soldier.get_rid()]
		_shot_query = LineOfFire.shot_query(exclude)
	return _shot_query


func _space() -> PhysicsDirectSpaceState3D:
	return _soldier.get_world_3d().direct_space_state
