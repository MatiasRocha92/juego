class_name TrenchDigging
extends Node

## JUG-119 (D311, D313; doc 12 «Excavación durante la partida»): los soldados cavan las trincheras que traza
## el jugador. Es la obra (ConstructionJob del doc 12) de cada trinchera; TrenchService sigue siendo el único
## que escribe la trinchera (TrenchService.dig).
## - D313 (pedido del usuario): cava UNO solo, rápido: la obra dura job_seconds(largo), entre MIN_SECONDS
##   (hasta SHORT_LENGTH m) y MAX_SECONDS (desde LONG_LENGTH m). Los demás asignados montan guardia: toman
##   posiciones en la cobertura alrededor del medio de la trinchera (OCCUPY_COVER_LINE, como Ctrl + clic
##   derecho; quien no recibe puesto se agrupa a cubierto).
## - El que cava reserva la trinchera entera (una obra, un trabajador; la reserva siempre se libera al salir).
##   Estados: IDLE → GOING (va al borde de la trinchera de su lado, el punto más cercano; corriendo si está a
##   más de SPRINT_DISTANCE; orden autónoma de moverse) → DIGGING (agachado; cava todas las tiras a la vez,
##   cada una a su ritmo para acabar juntas). Empieza en cuanto está a ARRIVE_DISTANCE del borde, sin esperar a
##   frenar del todo (se le para). La geometría cambia por etapas (Trench.DIG_STEP), no a cada paso. El
##   tiempo de ir no cuenta.
## - Deja la obra (lo cavado se queda; con T otro la sigue desde ahí): si muere, queda herido o rendido, está
##   suprimido, recibe una orden del jugador o una tarea propia (CommandDispatcher.has_player_order: rescate,
##   cura, despeje...) o falla MAX_FAILS veces en llegar.
## - Una orden autónoma pasajera (apartarse para dejar paso, esquivar escombros) solo pausa (WAITING): cuando
##   acaba, vuelve.
## - Las explosiones dañan lo cavado a medias igual que lo terminado, y seguir cavando no quita la tierra
##   caída (Trench).
## - Cancelar la obra (TrenchService.cancel_planned) libera al que cava; lo planeado sin empezar desaparece
##   y lo cavado se queda.

signal job_finished(trench: Trench)
signal worker_released(entity_id: String, reason: String)

enum State { IDLE, GOING, DIGGING, WAITING }

const MIN_SECONDS: float = 3.0
const MAX_SECONDS: float = 5.0
const SHORT_LENGTH: float = 5.0
const LONG_LENGTH: float = 20.0
## A esta distancia (en planta) de su punto en el borde ya cava.
const ARRIVE_DISTANCE: float = 1.0
## Fuera del borde, a esta distancia de él se queda para cavar (m).
const EDGE_MARGIN: float = 0.4
## Más lejos que esto, va corriendo.
const SPRINT_DISTANCE: float = 6.0
## Si la orden de ir acaba más lejos que esto, no llega.
const GIVE_UP_DISTANCE: float = 2.5
const MAX_FAILS: int = 3
const TEXT_RELEASED: String = "[TRINCHERA] %s deja de cavar: %s"
const TEXT_DONE: String = "[TRINCHERA] %s terminada"

## Para pruebas: trabajo hecho en total (m de tira).
var work_done: float = 0.0
var _dispatcher: CommandDispatcher
var _clock: SimulationClock
var _service: TrenchService
var _map: MapData
## entity_id -> {soldier, trench, state, command_id, fails, spot}
var _workers: Dictionary = {}
## trench_id -> entity_id del que la cava
var _reserved: Dictionary = {}


func setup(dispatcher: CommandDispatcher, clock: SimulationClock, service: TrenchService, map: MapData) -> void:
	_dispatcher = dispatcher
	_clock = clock
	_service = service
	_map = map


## Segundos de obra de una trinchera de `length` m (D313).
static func job_seconds(length: float) -> float:
	var t := clampf((length - SHORT_LENGTH) / (LONG_LENGTH - SHORT_LENGTH), 0.0, 1.0)
	return lerpf(MIN_SECONDS, MAX_SECONDS, t)


## Uno de `soldiers` (el que ya la cavaba o, si no, el más cercano) cava `trench`; los demás montan
## guardia en la cobertura alrededor. Devuelve {"digger": entity_id o "", "guards": [entity_id...]}.
func assign(trench: Trench, soldiers: Array[Soldier]) -> Dictionary:
	var able: Array[Soldier] = []
	for soldier in soldiers:
		if is_instance_valid(soldier) and soldier.is_capable() and not soldier.surrendered:
			able.append(soldier)
	var guards: Array[String] = []
	var out := {"digger": "", "guards": guards}
	if able.is_empty():
		return out
	var current: String = _reserved.get(trench.trench_id, "")
	var digger: Soldier = null
	for soldier in able:
		if soldier.entity_id == current:
			digger = soldier
	if digger == null and current.is_empty():
		var best := INF
		for soldier in able:
			var distance := GroundMath.flat_distance(soldier.global_position, _nearest_point(trench, soldier.global_position))
			if distance < best:
				best = distance
				digger = soldier
	for soldier in able:
		if soldier != digger:
			release(soldier.entity_id, "")
			guards.append(soldier.entity_id)
	if digger != null and digger.entity_id != current:
		release(digger.entity_id, "")
		_workers[digger.entity_id] = {"soldier": digger, "trench": trench, "state": State.IDLE, "command_id": "",
			"fails": 0, "spot": Vector3.ZERO}
		_reserved[trench.trench_id] = digger.entity_id
	out["digger"] = digger.entity_id if digger != null else current
	_guard(trench, able, guards)
	return out


## Los guardias toman posiciones en la cobertura alrededor del medio de la trinchera (orden del jugador,
## como Ctrl + clic derecho); quien no recibe puesto se agrupa a cubierto.
func _guard(trench: Trench, able: Array[Soldier], guards: Array[String]) -> void:
	if guards.is_empty() or _dispatcher == null:
		return
	var faction := ""
	for soldier in able:
		if soldier.entity_id == guards[0]:
			faction = soldier.faction_id
	var point := _map.on_ground(trench.point_at(trench.length * 0.5))
	var command := _dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, CommandInput.ISSUER_ID, faction, guards, point)
	var result := _dispatcher.submit(command)
	if result.rejected_actor_ids.is_empty():
		return
	var rest := _dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, faction,
		result.rejected_actor_ids.duplicate(), point)
	rest.parameters = {Command.GATHER_PARAMETER: true}
	_dispatcher.submit(rest)


## Deja la obra (la trinchera queda libre). `reason` vacío: sin aviso.
func release(entity_id: String, reason: String) -> void:
	if not _workers.has(entity_id):
		return
	var worker: Dictionary = _workers[entity_id]
	_workers.erase(entity_id)
	var trench: Trench = worker["trench"]
	if _reserved.get(trench.trench_id, "") == entity_id:
		_reserved.erase(trench.trench_id)
	var soldier: Soldier = worker["soldier"]
	if worker["state"] == State.DIGGING and is_instance_valid(soldier) and soldier.is_capable() \
			and soldier.posture.target_stance == Posture.Stance.CROUCHED:
		soldier.posture.request(Posture.Stance.STANDING)
	if not reason.is_empty():
		worker_released.emit(entity_id, reason)
		if _dispatcher != null:
			_dispatcher.notify(TEXT_RELEASED % [entity_id, reason])


## Libera al que cava `trench`.
func cancel(trench: Trench) -> void:
	for entity_id: String in _workers.keys():
		if (_workers[entity_id] as Dictionary)["trench"] == trench:
			release(entity_id, "obra cancelada")


func is_working(entity_id: String) -> bool:
	return _workers.has(entity_id)


func is_digging(entity_id: String) -> bool:
	return _workers.has(entity_id) and (_workers[entity_id] as Dictionary)["state"] == State.DIGGING


func workers_of(trench: Trench) -> Array[String]:
	var out: Array[String] = []
	for entity_id: String in _workers:
		if (_workers[entity_id] as Dictionary)["trench"] == trench:
			out.append(entity_id)
	return out


## El que cava `trench` ("" si nadie).
func digger_of(trench: Trench) -> String:
	return _reserved.get(trench.trench_id, "")


func _physics_process(delta: float) -> void:
	if _service == null or _workers.is_empty():
		return
	for entity_id: String in _workers.keys():
		if not _workers.has(entity_id):
			continue
		var worker: Dictionary = _workers[entity_id]
		var soldier: Soldier = worker["soldier"]
		var trench: Trench = worker["trench"]
		if not is_instance_valid(soldier) or not soldier.is_capable() or soldier.surrendered:
			release(entity_id, "herido o fuera de combate")
			continue
		if not _service.trenches.has(trench):
			release(entity_id, "la trinchera ya no existe")
			continue
		if soldier.suppression.is_suppressed():
			release(entity_id, "suprimido")
			continue
		var current := _dispatcher.current_order(entity_id)
		var foreign: bool = not current.is_empty() and current != worker["command_id"]
		if foreign or (current.is_empty() and _dispatcher.has_player_order(entity_id)):
			if _dispatcher.has_player_order(entity_id):
				release(entity_id, _other_order(entity_id))
				continue
			if int(worker["state"]) != State.WAITING:
				worker["state"] = State.WAITING
				worker["command_id"] = ""
		match int(worker["state"]):
			State.WAITING:
				if current.is_empty():
					worker["state"] = State.IDLE
			State.IDLE:
				_start(entity_id, worker)
			State.GOING:
				_going(entity_id, worker)
			State.DIGGING:
				_digging(worker, delta)


func _start(entity_id: String, worker: Dictionary) -> void:
	var trench: Trench = worker["trench"]
	var soldier: Soldier = worker["soldier"]
	if trench.remaining_sections() == 0:
		_finish(trench)
		return
	var spot := _edge_point(trench, soldier.global_position)
	worker["spot"] = spot
	var distance := GroundMath.flat_distance(soldier.global_position, spot)
	if distance <= ARRIVE_DISTANCE:
		_begin_digging(entity_id, worker)
		return
	var command := _dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID, soldier.faction_id,
		[entity_id] as Array[String], spot)
	if distance > SPRINT_DISTANCE:
		command.parameters = {Command.SPRINT_PARAMETER: true}
	if _dispatcher.submit(command).accepted_actor_ids.is_empty():
		_failed(entity_id, worker)
		return
	worker["command_id"] = command.command_id
	worker["state"] = State.GOING


func _going(entity_id: String, worker: Dictionary) -> void:
	var soldier: Soldier = worker["soldier"]
	var current := _dispatcher.current_order(entity_id)
	var distance := GroundMath.flat_distance(soldier.global_position, worker["spot"])
	if distance <= ARRIVE_DISTANCE:
		_begin_digging(entity_id, worker)
	elif current.is_empty() and not soldier.locomotion.is_moving:
		if distance <= GIVE_UP_DISTANCE:
			_begin_digging(entity_id, worker)
		else:
			_failed(entity_id, worker)


## No llega (no hay camino o le cierran el paso): lo vuelve a intentar; tras MAX_FAILS, deja la obra.
func _failed(entity_id: String, worker: Dictionary) -> void:
	worker["fails"] = int(worker["fails"]) + 1
	worker["state"] = State.IDLE
	worker["command_id"] = ""
	if int(worker["fails"]) >= MAX_FAILS:
		release(entity_id, "no llega a la trinchera")


func _begin_digging(entity_id: String, worker: Dictionary) -> void:
	worker["state"] = State.DIGGING
	worker["fails"] = 0
	var soldier: Soldier = worker["soldier"]
	# Si aún va hacia su punto, se para ya (su propia orden: no cuenta como otra).
	var stop_id := ""
	if not _dispatcher.current_order(entity_id).is_empty() or soldier.locomotion.is_moving:
		var stop := _dispatcher.create_command(Command.Kind.STOP, Command.AUTONOMOUS_ISSUER_ID, soldier.faction_id,
			[entity_id] as Array[String], soldier.global_position)
		_dispatcher.submit(stop)
		stop_id = stop.command_id
	worker["command_id"] = stop_id
	soldier.posture.request(Posture.Stance.CROUCHED)


## Cava todas las tiras que quedan, cada una a su ritmo (su hondura / job_seconds): acaban juntas.
func _digging(worker: Dictionary, delta: float) -> void:
	# Agachado para cavar (si al llegar aún frenaba, la postura no cambió: se repite).
	var soldier: Soldier = worker["soldier"]
	if soldier.posture.target_stance == Posture.Stance.STANDING:
		soldier.posture.request(Posture.Stance.CROUCHED)
	var trench: Trench = worker["trench"]
	var seconds := job_seconds(trench.length)
	for k in trench.section_count():
		if not trench.is_section_done(k):
			work_done += _service.dig(trench, k, trench.max_depth(k) * delta / seconds)
	if trench.remaining_sections() == 0:
		_finish(trench)


func _finish(trench: Trench) -> void:
	_dispatcher.notify(TEXT_DONE % trench.trench_id)
	for entity_id: String in _workers.keys():
		if (_workers[entity_id] as Dictionary)["trench"] == trench:
			release(entity_id, "")
	job_finished.emit(trench)


## Punto de la trinchera más cercano a `from`, en el suelo (o en el fondo, si ya está cavado).
func _nearest_point(trench: Trench, from: Vector3) -> Vector3:
	var s := clampf(_along(trench, from), 0.0, trench.length)
	var point := _map.on_ground(trench.point_at(s))
	var k := clampi(floori(s / Trench.SECTION), 0, trench.section_count() - 1)
	if trench.is_section_open(k):
		point.y -= trench.dug[k] - (trench.fill_left[k] + trench.fill_right[k]) * 0.3
	return point


## Punto para cavar: fuera del borde de la trinchera, del lado de `from`, frente a su punto más cercano (si
## ya está dentro o encima, donde está).
func _edge_point(trench: Trench, from: Vector3) -> Vector3:
	var s := clampf(_along(trench, from), 0.0, trench.length)
	var center := trench.point_at(s)
	var left := Vector3.UP.cross(trench.direction_at(s))
	var offset := Vector3(from.x - center.x, 0.0, from.z - center.z).dot(left)
	var edge := trench.half_top() + EDGE_MARGIN
	if absf(offset) <= edge:
		return _nearest_point(trench, from)
	return _map.on_ground(center + left * signf(offset) * edge)


## Distancia a lo largo de la trinchera del punto de ella más cercano a `point`.
static func _along(trench: Trench, point: Vector3) -> float:
	var best := 0.0
	var best_distance := INF
	for i in trench.segment_count():
		var a := trench.points[i]
		var b := trench.points[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(point.x - a.x, point.z - a.z)
		var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var distance := (ap - ab * t).length()
		if distance < best_distance:
			best_distance = distance
			best = trench.distances[i] + ab.length() * t
	return best


func _other_order(entity_id: String) -> String:
	var kind := _dispatcher.order_kind(entity_id)
	if kind.is_empty():
		return "otra tarea"
	return "otra orden (%s)" % kind
