class_name GrenadeOrders
extends Node

## JUG-302: lanzar una granada por orden del jugador (`Command.Kind.THROW`). Va un solo soldado: el más cercano al
## punto que tenga de esa clase, esté a tiro y al que nada le tape el vuelo. Se para, se gira, saca el brazo, la
## suelta y lo recoge (las mismas fases que en las entradas, JUG-062). Otra orden, o caer, lo corta.
## Escribe `Soldier.throw_hand` de quien lanza mientras dura (nadie más: quien despeja una casa y recibe la orden
## ya salió del despeje).

signal member_finished(command_id: String, entity_id: String, outcome: OrderOutcome.Kind)

const FRAG: String = "frag"
const SMOKE: String = "smoke"
## Hasta dónde llega un brazo (m).
const MAX_RANGE: float = 30.0
## Más cerca que esto, la de mano alcanzaría a quien la lanza.
const MIN_FRAG_RANGE: float = 8.0
const TURN_SECONDS: float = 0.35
const SINGLE_THROWER: String = "lanza %s (va una sola)"

enum Stage { TURN, REACH, RETURN }


class Job:
	extends RefCounted
	var command_id: String = ""
	var soldier: Soldier
	var target: Vector3 = Vector3.INF
	var kind: GrenadeService.Kind = GrenadeService.Kind.FRAG
	var stage: Stage = Stage.TURN
	var next_tick: int = 0


var grenades: GrenadeService
var _dispatcher: CommandDispatcher
var _clock: SimulationClock
## entity_id → Job.
var _jobs: Dictionary = {}


func setup(dispatcher: CommandDispatcher, clock: SimulationClock, grenade_service: GrenadeService) -> void:
	_dispatcher = dispatcher
	_clock = clock
	grenades = grenade_service
	dispatcher.command_resolved.connect(_on_command_resolved)


static func kind_of(which: String) -> GrenadeService.Kind:
	return GrenadeService.Kind.SMOKE if which == SMOKE else GrenadeService.Kind.FRAG


static func carried(soldier: Soldier, kind: GrenadeService.Kind) -> int:
	return soldier.smoke_grenades if kind == GrenadeService.Kind.SMOKE else soldier.grenades


func is_throwing(entity_id: String) -> bool:
	return _jobs.has(entity_id)


## Por qué `soldier` no puede lanzarla a `target` ("" si puede).
func blocker(soldier: Soldier, target: Vector3, kind: GrenadeService.Kind) -> String:
	if carried(soldier, kind) <= 0:
		return "no le quedan granadas de humo" if kind == GrenadeService.Kind.SMOKE else "no le quedan granadas"
	if _jobs.has(soldier.entity_id):
		return "ya está lanzando una"
	var distance := GroundMath.flat_distance(soldier.global_position, target)
	if distance > MAX_RANGE:
		return "lejos para lanzarla (%.0f m > %.0f m)" % [distance, MAX_RANGE]
	if kind == GrenadeService.Kind.FRAG and distance < MIN_FRAG_RANGE:
		return "demasiado cerca: le daría a él (mínimo %.0f m)" % MIN_FRAG_RANGE
	var space := soldier.get_world_3d().direct_space_state
	if not GrenadeService.trajectory_clear(space, GrenadeService.hand_point(soldier.global_position, target), target):
		return "algo tapa el lanzamiento"
	return ""


func begin(command_id: String, soldier: Soldier, target: Vector3, kind: GrenadeService.Kind) -> void:
	var job := Job.new()
	job.command_id = command_id
	job.soldier = soldier
	job.target = target
	job.kind = kind
	job.next_tick = _clock.tick + roundi(TURN_SECONDS * SimulationClock.TICKS_PER_SECOND)
	soldier.face(target - soldier.global_position)
	_jobs[soldier.entity_id] = job


func _physics_process(_delta: float) -> void:
	for job: Job in _jobs.values():
		if not is_instance_valid(job.soldier) or not job.soldier.is_capable():
			_finish(job, OrderOutcome.Kind.ACTOR_DOWN)
		elif _clock.tick >= job.next_tick:
			_advance(job)


func _advance(job: Job) -> void:
	var ticks := SimulationClock.TICKS_PER_SECOND
	match job.stage:
		Stage.TURN:
			job.soldier.throw_hand = GrenadeService.hand_point(job.soldier.global_position, job.target)
			job.stage = Stage.REACH
			job.next_tick = _clock.tick + roundi(CornerThrow.REACH_SECONDS * ticks)
		Stage.REACH:
			if grenades.throw(job.soldier, job.target, job.kind, job.soldier.throw_hand).is_empty():
				_finish(job, OrderOutcome.Kind.FAILED)
				return
			job.stage = Stage.RETURN
			job.next_tick = _clock.tick + roundi(CornerThrow.RETURN_SECONDS * ticks)
		Stage.RETURN:
			_finish(job, OrderOutcome.Kind.FINISHED)


func _finish(job: Job, outcome: OrderOutcome.Kind) -> void:
	for entity_id: String in _jobs.keys():
		if _jobs[entity_id] == job:
			_jobs.erase(entity_id)
			if is_instance_valid(job.soldier):
				job.soldier.throw_hand = Vector3.INF
			member_finished.emit(job.command_id, entity_id, outcome)


## Cualquier otra orden aceptada lo interrumpe, menos la postura de fuego.
func _on_command_resolved(result: CommandResult) -> void:
	if result.kind == Command.Kind.keys()[Command.Kind.SET_FIRE_STANCE]:
		return
	for entity_id in result.accepted_actor_ids:
		var job: Job = _jobs.get(entity_id)
		if job != null and job.command_id != result.command_id:
			_finish(job, OrderOutcome.Kind.SUPERSEDED)
