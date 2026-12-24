class_name SelfAid
extends Node

## JUG-054 (D238): el herido en una pierna se venda solo. Se tiende, se pone de costado con la
## rodilla herida arriba y se pasa la venda alrededor de la pantorrilla (presentación:
## `stand_to_bandage_*`, `prone_to_bandage_*` y `prone_bandage_*`, JUG-056). Al acabar, la herida queda vendada
## (`HealthComponent.bandage`): anda algo lento hasta que lo trate un compañero (JUG-055).
##
## Cuándo, con la regla del usuario: «Si lo estan suprimiendo y no esta a cubierto o tiene una
## orden de movimiento, espera; cuando esta tranquilo o a cubierto (en este caso no importa que
## este suprimido ya que esta a cubierto) se venda. Una orden del jugador lo interrumpe.»
## - Espera mientras se mueve, frena, se recupera, atiende a otro, se asoma, recarga, se lanza al
##   suelo o cumple una orden del jugador.
## - A cubierto se venda aunque esté suprimido o vea enemigos. Al descubierto, solo tranquilo: sin
##   supresión y sin enemigos a la vista. Con «solo sin supresión», en el combate largo dejaban de
##   disparar en pleno tiroteo al descubierto y 18 de 36 caían vendándose.
## - Un ataque que se dio él mismo (fuego autónomo) no lo retiene donde puede vendarse: lo deja.
## - Una orden del jugador para él (que no sea cambiar la postura de fuego) lo interrumpe: la
##   herida sigue abierta y, cuando se pueda, vuelve a empezar.
## Un brazo herido no se lo puede vendar él solo (lo hace un compañero, JUG-055).
##
## Escribe `Soldier.bandaging_zone` (nadie más) y pide la postura tendida; CasualtyCare pone
## `care_activity` en BANDAGE para la presentación. El tiempo es el del reloj de simulación.
##
## JUG-056 (D240): ya tendido, SETTLE_SECONDS para ponerse de costado, subir la rodilla y dejar el
## fusil antes de la venda. Para la presentación escribe también `Soldier.bandage_stage`,
## `bandage_progress` y `bandage_from_prone` (la lógica no los lee).

signal bandage_finished(entity_id: String, zone: String)

## Lo que tarda en pasarse la venda, ya de costado.
const BANDAGE_SECONDS: float = 8.0
## JUG-056: ya tendido, lo que tarda en ponerse de costado con la rodilla arriba.
const SETTLE_SECONDS: float = 1.2
## Cada cuánto mira si alguien puede empezar a vendarse (s).
const RECHECK_SECONDS: float = 0.25
const STARTED_TEXT: String = "[MED] %s se venda la %s"
const FINISHED_TEXT: String = "[MED] %s se vendó la %s"
const INTERRUPTED_TEXT: String = "[MED] %s deja de vendarse la %s: %s"

enum Phase { LYING_DOWN, SETTLING, WRAPPING }

## Un vendaje en curso.
class Job:
	extends RefCounted
	var zone: String = ""
	var phase: Phase = Phase.LYING_DOWN
	var started_tick: int = -1
	var done_tick: int = -1


var enabled: bool = true
## Vendajes terminados e interrumpidos (pruebas y medidas).
var finished_count: int = 0
var interrupted_count: int = 0
var _dispatcher: CommandDispatcher
var _cover: CoverService
var _clock: SimulationClock
var _peek: PeekController
var _soldiers: Array[Soldier] = []
var _jobs: Dictionary = {}
var _next_check_tick: int = 0


func setup(dispatcher: CommandDispatcher, cover: CoverService, clock: SimulationClock, peek: PeekController = null) -> void:
	_dispatcher = dispatcher
	_cover = cover
	_clock = clock
	_peek = peek
	dispatcher.command_resolved.connect(_on_command_resolved)


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	# Al caer suelta el vendaje en ese momento (no al tick siguiente): un caído no tiene nada en
	# curso (`has_active_order`, invariante del combate largo).
	soldier.health.incapacitated.connect(func(_event: DamageEvent) -> void:
		if _jobs.has(soldier.entity_id):
			_stop(soldier.entity_id, soldier, "fuera de combate"))
	soldier.tree_exiting.connect(func() -> void:
		_soldiers.erase(soldier)
		_jobs.erase(soldier.entity_id))


func is_bandaging(entity_id: String) -> bool:
	return _jobs.has(entity_id)


## Segundos que le faltan (con la venda ya en marcha), o -1.
func seconds_left(entity_id: String) -> float:
	var job: Job = _jobs.get(entity_id)
	if job == null or job.phase != Phase.WRAPPING:
		return -1.0
	return maxf(job.done_tick - _clock.tick, 0) / float(SimulationClock.TICKS_PER_SECOND)


## Lo que hace, para el HUD, o "".
func describe(entity_id: String) -> String:
	var job: Job = _jobs.get(entity_id)
	if job == null:
		return ""
	var zone: String = HealthComponent.ZONE_TEXT.get(job.zone, job.zone)
	if job.phase == Phase.LYING_DOWN:
		return "tendiéndose para vendarse la %s" % zone
	if job.phase == Phase.SETTLING:
		return "poniéndose de costado para vendarse la %s" % zone
	return "vendándose la %s (%.1f s)" % [zone, seconds_left(entity_id)]


## Si `soldier` empezaría a vendarse ahora (sin contar el intervalo); "" o lo que lo retiene.
func blocker(soldier: Soldier) -> String:
	if not soldier.is_capable():
		return "fuera de combate"
	if soldier.is_aboard():
		return "dentro de un vehículo"
	if soldier.health.open_leg_wound().is_empty():
		return "sin herida abierta en una pierna"
	if soldier.locomotion.is_moving or soldier.locomotion.is_braking():
		return "en marcha"
	if soldier.is_recovering() or soldier.is_readying_weapon() or not soldier.care_victim_id.is_empty():
		return "ocupado en otra acción"
	if soldier.posture.is_diving() or soldier.lean.is_active() or (_peek != null and _peek.is_peeking(soldier.entity_id)):
		return "cambiando de postura o asomado"
	if soldier.weapon.is_reloading():
		return "recargando"
	if _dispatcher.has_player_order(soldier.entity_id):
		return "con una orden del jugador"
	if _cover != null and _cover.is_in_cover(soldier):
		return ""
	if soldier.suppression.is_suppressed():
		return "suprimido y sin cobertura"
	if not soldier.memory.visible_records().is_empty():
		return "enemigos a la vista y sin cobertura"
	return ""


func _physics_process(_delta: float) -> void:
	if _clock == null:
		return
	for entity_id: String in _jobs.keys():
		_advance(entity_id)
	if not enabled or _clock.tick < _next_check_tick:
		return
	_next_check_tick = _clock.tick + roundi(RECHECK_SECONDS * SimulationClock.TICKS_PER_SECOND)
	for soldier in _soldiers:
		if not _jobs.has(soldier.entity_id) and blocker(soldier).is_empty():
			_start(soldier)


func _start(soldier: Soldier) -> void:
	var job := Job.new()
	job.zone = soldier.health.open_leg_wound()
	_jobs[soldier.entity_id] = job
	soldier.bandaging_zone = job.zone
	soldier.bandage_from_prone = soldier.posture.is_prone() and not soldier.posture.is_transitioning()
	soldier.bandage_stage = Soldier.BandageStage.DOWN
	soldier.bandage_progress = 0.0
	# El ataque que se dio él mismo queda; el fusil va al suelo.
	soldier.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	soldier.fire_control.stop_fire_on_move()
	soldier.posture.request(Posture.Stance.PRONE)
	_dispatcher.notify(STARTED_TEXT % [soldier.entity_id, HealthComponent.ZONE_TEXT.get(job.zone, job.zone)])


func _advance(entity_id: String) -> void:
	var job: Job = _jobs[entity_id]
	var soldier := _soldier(entity_id)
	if soldier == null or not soldier.is_capable():
		_stop(entity_id, soldier, "fuera de combate")
		return
	if job.phase == Phase.LYING_DOWN:
		if not soldier.posture.is_prone() or soldier.posture.is_transitioning():
			if soldier.posture.stance != Posture.Stance.PRONE:
				soldier.posture.request(Posture.Stance.PRONE)
			return
		_enter(job, soldier, Phase.SETTLING, SETTLE_SECONDS)
		return
	soldier.bandage_progress = clampf(float(_clock.tick - job.started_tick) / float(maxi(1, job.done_tick - job.started_tick)), 0.0, 1.0)
	if _clock.tick < job.done_tick:
		return
	if job.phase == Phase.SETTLING:
		_enter(job, soldier, Phase.WRAPPING, BANDAGE_SECONDS)
		return
	soldier.health.bandage(job.zone)
	_jobs.erase(entity_id)
	_clear(soldier)
	finished_count += 1
	_dispatcher.notify(FINISHED_TEXT % [entity_id, HealthComponent.ZONE_TEXT.get(job.zone, job.zone)])
	bandage_finished.emit(entity_id, job.zone)


func _stop(entity_id: String, soldier: Soldier, reason: String) -> void:
	var job: Job = _jobs.get(entity_id)
	_jobs.erase(entity_id)
	if soldier != null:
		_clear(soldier)
	interrupted_count += 1
	if job != null:
		_dispatcher.notify(INTERRUPTED_TEXT % [entity_id, HealthComponent.ZONE_TEXT.get(job.zone, job.zone), reason])


func _enter(job: Job, soldier: Soldier, phase: Phase, seconds: float) -> void:
	job.phase = phase
	job.started_tick = _clock.tick
	job.done_tick = _clock.tick + roundi(seconds * SimulationClock.TICKS_PER_SECOND)
	soldier.bandage_stage = Soldier.BandageStage.SETTLE if phase == Phase.SETTLING else Soldier.BandageStage.WRAP
	soldier.bandage_progress = 0.0


func _clear(soldier: Soldier) -> void:
	soldier.bandaging_zone = ""
	soldier.bandage_stage = Soldier.BandageStage.NONE
	soldier.bandage_progress = 0.0


## Una orden del jugador (o de otro que no sea él mismo ni la IA) lo interrumpe, salvo cambiar la
## postura de fuego, que no mueve el cuerpo.
func _on_command_resolved(result: CommandResult) -> void:
	if result.issuer_id == Command.AUTONOMOUS_ISSUER_ID or result.kind == "SET_FIRE_STANCE":
		return
	for actor_id in result.accepted_actor_ids:
		if _jobs.has(actor_id):
			_stop(actor_id, _soldier(actor_id), "orden del jugador")


func _soldier(entity_id: String) -> Soldier:
	for soldier in _soldiers:
		if soldier.entity_id == entity_id:
			return soldier
	return null
