class_name MarchDiscipline
extends Node

## Marcha en grupo (D137, D140; doc 14 §4, §5 y T11). Uno por batalla. Cada CHECK_TICKS mira a
## los que caminan al paso con la misma orden MOVE (del jugador o el tramo directo de un
## avance, D126): con dos o más, son un grupo. Van en doble columna (FormationPlanner).
## - Columnas: a lo largo de la marcha (la media de hacia dónde va cada uno), los de la
##   izquierda del centro del grupo son la columna izquierda y los de la derecha, la derecha.
##   Con menos de COLUMN_WIDTH de ancho, una sola fila.
## - Sectores: el primero de cada columna barre poco a los lados del frente (FRONT_HALF); los
##   demás, el flanco de su columna (SIDE_CENTER ± SIDE_HALF): izquierda a la izquierda,
##   derecha a la derecha. En una sola fila el primero mira al frente y los demás se alternan.
##   Lo aplica ScanSweep (`set_sector`).
## - Intervalo: D211 (JUG-030) solo al salir: durante DEPARTURE_SECONDS desde que echa a andar
##   con el grupo, quien va a menos de MIN_INTERVAL del de delante de su columna afloja el paso
##   (Locomotion.interval_pace = INTERVAL_PACE) hasta abrirlo. Después, en plena marcha, nadie
##   afloja por llevar a alguien delante (el usuario: «no tiene que bajar la velocidad»).
## - Columnas separadas: quien va a menos de COLUMN_GAP - LANE_SLACK de lado de alguien de la
##   otra columna a su altura se aparta hacia su lado (Locomotion.lane_offset), si hay suelo.
## - Reagruparse: quien va más de CATCH_UP_BEHIND por detrás de su sitio (INTERVAL detrás del
##   de delante de su columna; el primero, a la altura del primero de la otra) corre
##   (Locomotion.catch_up) hasta quedar a CATCH_UP_RELEASE.
## Solo lee lo que hace cada uno (posición, ruta, orden): no concede conocimiento ni emite
## órdenes. Único escritor de `Locomotion.catch_up`, `interval_pace` y `lane_offset`.

const GROUP_KINDS: Array[String] = ["MOVE"]
const CHECK_TICKS: int = 15
## Barrida de los de delante: medio ancho alrededor del frente (unos 11°).
const FRONT_HALF: float = 0.2
## Barrida de los costados: centro (unos 37°) y medio ancho (unos 20°): de 17° a 57°.
const SIDE_CENTER: float = 0.65
const SIDE_HALF: float = 0.35
## Separación lateral por debajo de la cual el grupo va en una sola fila.
const COLUMN_WIDTH: float = 1.5
## Intervalo entre uno y el de delante de su columna (FormationPlanner.INTERVAL).
const INTERVAL: float = FormationPlanner.INTERVAL
## D211: al salir, por debajo de este intervalo se afloja el paso a INTERVAL_PACE, y solo durante
## DEPARTURE_SECONDS desde que echa a andar con el grupo.
const MIN_INTERVAL: float = 3.5
const INTERVAL_PACE: float = 0.5
const DEPARTURE_SECONDS: float = 4.0
## Separación entre columnas (FormationPlanner.COLUMN_GAP) y holgura antes de apartarse.
const COLUMN_GAP: float = FormationPlanner.COLUMN_GAP
const LANE_SLACK: float = 0.5
## Dos a menos de esto a lo largo de la marcha van a la misma altura (misma fila).
const SAME_ROW: float = 1.0
const CATCH_UP_BEHIND: float = 4.0
const CATCH_UP_RELEASE: float = 2.0
## Con menos ruta que esto no se corre para alcanzar (ya llega).
const MIN_PATH_TO_RUN: float = 4.0
## Con menos ruta que esto cada uno va derecho a su hueco: ni afloja ni se aparta.
const FINAL_APPROACH: float = 6.0

enum Sector { FRONT, LEFT, RIGHT }

var enabled: bool = true
## Veces que alguien empezó a correr para alcanzar a su grupo (pruebas y medidas).
var catch_up_count: int = 0
var _dispatcher: CommandDispatcher
var _clock: SimulationClock
var _units_root: Node
## entity_id -> Sector de la última asignación (pruebas y HUD).
var _sectors: Dictionary = {}
## entity_id -> [id de la orden, tick en que echó a andar con ella] (D211: la salida).
var _departures: Dictionary = {}


func setup(dispatcher: CommandDispatcher, clock: SimulationClock, units_root: Node) -> void:
	_dispatcher = dispatcher
	_clock = clock
	_units_root = units_root


## Sector asignado en la última comprobación, o -1 si no va en un grupo.
func sector_of(entity_id: String) -> int:
	return _sectors.get(entity_id, -1)


func _physics_process(_delta: float) -> void:
	if _clock == null or _clock.tick % CHECK_TICKS != 0:
		return
	var groups: Dictionary = {}
	# Solo quedan las salidas de quien sigue en marcha (los que caen o se borran, fuera).
	var departures := _departures
	_departures = {}
	for node in _units_root.get_children():
		var soldier := node as Soldier
		if soldier == null:
			continue
		if not enabled or not _marching(soldier):
			soldier.locomotion.catch_up = false
			soldier.locomotion.interval_pace = 1.0
			soldier.locomotion.lane_offset = Vector3.ZERO
			continue
		var order := _dispatcher.order_id(soldier.entity_id)
		var departure: Array = departures.get(soldier.entity_id, [""])
		_departures[soldier.entity_id] = departure if departure[0] == order else [order, _clock.tick]
		if not groups.has(order):
			groups[order] = []
		groups[order].append(soldier)
	_sectors.clear()
	for order: String in groups:
		var members: Array = groups[order]
		if members.size() < 2:
			(members[0] as Soldier).locomotion.catch_up = false
			(members[0] as Soldier).locomotion.interval_pace = 1.0
			(members[0] as Soldier).locomotion.lane_offset = Vector3.ZERO
			continue
		_assign_sectors(members)


## Camina al paso (o corre para alcanzar) con una orden de moverse de grupo. Quien espera su
## turno para salir (D142) aún no va en el grupo.
func _marching(soldier: Soldier) -> bool:
	var locomotion := soldier.locomotion
	return soldier.is_capable() and locomotion.is_moving and not locomotion.wait_turn and not locomotion.face_backward \
		and locomotion.ordered_speed() <= Locomotion.MOVE_SPEED \
		and _dispatcher.order_kind(soldier.entity_id) in GROUP_KINDS


func _assign_sectors(members: Array) -> void:
	var front := Vector3.ZERO
	var center := Vector3.ZERO
	for soldier: Soldier in members:
		front += soldier.locomotion.travel_direction()
		center += soldier.global_position
	center /= members.size()
	front = GroundMath.flat(front)
	if front.length() < 0.01:
		return
	front = front.normalized()
	var left := front.rotated(Vector3.UP, PI * 0.5)
	var depth := func(soldier: Soldier) -> float: return (soldier.global_position - center).dot(front)
	var lateral := func(soldier: Soldier) -> float: return (soldier.global_position - center).dot(left)
	var width := 0.0
	for soldier: Soldier in members:
		width = maxf(width, absf(lateral.call(soldier)) * 2.0)
	var columns: Array = [members.duplicate()]
	if width >= COLUMN_WIDTH:
		columns = [[], []]
		for soldier: Soldier in members:
			(columns[0 if lateral.call(soldier) > 0.0 else 1] as Array).append(soldier)
	var heads: Array[Soldier] = []
	for column: Array in columns:
		# Por delante primero (a la misma altura, el de más adentro); a igualdad, por ID.
		column.sort_custom(func(a: Soldier, b: Soldier) -> bool:
			var da: float = depth.call(a)
			var db: float = depth.call(b)
			if absf(da - db) >= SAME_ROW:
				return da > db
			var la := absf(lateral.call(a))
			var lb := absf(lateral.call(b))
			return la < lb if not is_equal_approx(la, lb) else a.entity_id < b.entity_id)
		if not column.is_empty():
			heads.append(column[0])
	var sectors: Dictionary = {}
	for c in columns.size():
		var column: Array = columns[c]
		for i in column.size():
			var soldier: Soldier = column[i]
			if i == 0:
				sectors[soldier] = Sector.FRONT
			elif columns.size() == 1:
				sectors[soldier] = Sector.LEFT if i % 2 == 1 else Sector.RIGHT
			else:
				sectors[soldier] = Sector.LEFT if c == 0 else Sector.RIGHT
			_keep_interval(soldier, column[i - 1] if i > 0 else null, heads, depth)
			var arriving := soldier.locomotion.remaining_path_length() < FINAL_APPROACH
			soldier.locomotion.lane_offset = Vector3.ZERO if columns.size() == 1 or arriving \
					else _lane_offset(soldier, columns[1 - c], left if c == 0 else -left, depth, lateral)
	for soldier: Soldier in sectors:
		var sector: int = sectors[soldier]
		_sectors[soldier.entity_id] = sector
		match sector:
			Sector.FRONT:
				soldier.scan.set_sector(0.0, FRONT_HALF)
			Sector.LEFT:
				soldier.scan.set_sector(SIDE_CENTER, SIDE_HALF)
			Sector.RIGHT:
				soldier.scan.set_sector(-SIDE_CENTER, SIDE_HALF)


## D140: lo que le falta a `soldier` hacia `side` (el lado de su columna) para quedar a
## COLUMN_GAP del más cercano de la otra columna a su altura; cero si ya está bastante lejos.
func _lane_offset(soldier: Soldier, others: Array, side: Vector3, depth: Callable, lateral: Callable) -> Vector3:
	var closest := INF
	for other: Soldier in others:
		if absf(depth.call(other) - depth.call(soldier)) < INTERVAL:
			closest = minf(closest, absf(lateral.call(other) - lateral.call(soldier)))
	if closest >= COLUMN_GAP - LANE_SLACK:
		return Vector3.ZERO
	return side * (COLUMN_GAP - closest)


## Intervalo y reagrupamiento de `soldier`: `ahead` es el de delante de su columna (null si es
## el primero, que va a la altura del primero de la otra columna, en `heads`).
func _keep_interval(soldier: Soldier, ahead: Soldier, heads: Array[Soldier], depth: Callable) -> void:
	var locomotion := soldier.locomotion
	var behind := 0.0
	if ahead != null:
		behind = depth.call(ahead) - depth.call(soldier) - INTERVAL
	else:
		for head in heads:
			if head != soldier:
				behind = maxf(behind, depth.call(head) - depth.call(soldier))
	var pace := 1.0
	var started: int = _departures.get(soldier.entity_id, ["", _clock.tick])[1]
	var departing := _clock.tick - started < int(DEPARTURE_SECONDS * SimulationClock.TICKS_PER_SECOND)
	if departing and ahead != null and depth.call(ahead) - depth.call(soldier) < MIN_INTERVAL \
			and not locomotion.catch_up and locomotion.remaining_path_length() >= FINAL_APPROACH:
		pace = INTERVAL_PACE
	locomotion.interval_pace = pace
	# El reagrupamiento no autoriza esprintar con una orden explícita de trote apuntando.
	if locomotion.gait == Locomotion.Gait.TACTICAL \
			or locomotion.remaining_path_length() < MIN_PATH_TO_RUN:
		locomotion.catch_up = false
	elif not locomotion.catch_up and behind > CATCH_UP_BEHIND:
		locomotion.catch_up = true
		catch_up_count += 1
	elif locomotion.catch_up and behind < CATCH_UP_RELEASE:
		locomotion.catch_up = false
