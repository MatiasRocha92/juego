class_name AutonomousFire
extends Node

## Fuego a discreción (doc 03 §3, arbitraje): tras cada barrido de percepción, un soldado
## vivo y sin orden en curso ataca al enemigo visible más cercano al que puede disparar.
## Solo usa su propia memoria (`is_visible`), nunca la posición real de un oculto, y
## emite un ATTACK normal por el dispatcher, igual que el jugador. Una orden del jugador
## en curso tiene prioridad: quien se mueve por orden no se para a disparar.
## Con alto el fuego no dispara por su cuenta. Al descubierto, la supresión no lo impide:
## le quita precisión (FireControl) y ganas de asomarse (PeekController), pero sin posturas
## no puede agacharse, y dejar de disparar con la cabeza a la vista solo empeora (D057).
## Inmovilizado en su cobertura, en cambio, baja la cabeza: no empieza a disparar y deja el
## ataque que se había dado a sí mismo (D073). Así la supresión de un compañero protege a
## quien avanza; el ataque ordenado por el jugador lo sigue cumpliendo.

## Apagado en las pruebas que necesitan que nadie dispare por su cuenta.
var enabled: bool = true
## Veces que alguien dejó de disparar por estar inmovilizado a cubierto (pruebas y medidas).
var ducked_count: int = 0
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _cover: CoverService
## JUG-081 (D268): si está, quien va camino de la habitación a la que se repliega no se para a atacar
## (la orden de atacar le cancelaba el repliegue). Lo asigna Lab.
var retreat: DefenderRetreat
## F6-4 (D276): tiempo de reacción humano (ReactionTime) antes de atacar a un enemigo recién visto.
## Lo asigna Lab; sin reloj (o con `reaction_enabled` apagado) se ataca en el acto, como antes.
var clock: SimulationClock
var reaction_enabled: bool = true
const SIGHT_GRACE_SECONDS: float = 5.0
## observer_id -> {target_id: {ready: tick desde el que puede atacarle, last: último tick en que lo vio}}.
## Se borra tras SIGHT_GRACE_SECONDS sin verlo.
var _spotted: Dictionary = {}
## observer_id -> {target_id: true} si lo vio sorprendido (primer disparo con prisa).
var _surprised: Dictionary = {}
## Para pruebas: (observer_id, target_id) -> segundos de reacción calculados la última vez.
var last_reaction: Dictionary = {}


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, perception: PerceptionService,
		cover: CoverService = null) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_cover = cover
	perception.scanned.connect(_on_scanned)


## Si puede disparar por su cuenta ahora (sin contar a quién).
static func may_fire_on_own(soldier: Soldier) -> bool:
	return soldier.is_capable() and soldier.fire_stance == Soldier.FireStance.FIRE_AT_WILL


## Inmovilizado y en su cobertura reservada: no dispara por su cuenta.
func is_ducking(soldier: Soldier) -> bool:
	return _cover != null and soldier.suppression.is_pinned() and _cover.is_in_cover(soldier)


func _on_scanned(observer: Soldier) -> void:
	if not enabled:
		return
	_track_sightings(observer)
	if not may_fire_on_own(observer):
		return
	if is_ducking(observer):
		if observer.fire_control.is_attacking \
				and _dispatcher.order_issuer(observer.entity_id) == Command.AUTONOMOUS_ISSUER_ID:
			observer.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
			ducked_count += 1
		return
	# JUG-078 (D265): un defensor (con entrada que vigilar) dispara aunque vaya a su puesto por su
	# cuenta (volver tras apartarse, cambiar de sitio): ver a un enemigo dentro de casa y no disparar
	# por estar de camino era morir sin responder (HD-03).
	if retreat != null and retreat.is_retreating(observer.entity_id):
		return
	if observer.has_active_order() and not (observer.watch_point.is_finite() \
			and _dispatcher.order_issuer(observer.entity_id) == Command.AUTONOMOUS_ISSUER_ID \
			and not observer.fire_control.is_attacking):
		return
	var best: Soldier = null
	var best_distance := INF
	for record in observer.memory.visible_records():
		var target := _registry.get_entity(record.entity_id) as Soldier
		if target == null or not target.is_capable() or target.surrendered:
			continue
		var distance := observer.global_position.distance_to(target.global_position)
		if distance >= best_distance or not observer.fire_control.attack_blocker(target).is_empty():
			continue
		if not is_ready(observer.entity_id, target.entity_id):
			continue
		best = target
		best_distance = distance
	if best == null:
		return
	var actor_ids: Array[String] = [observer.entity_id]
	var command := _dispatcher.create_command(Command.Kind.ATTACK, Command.AUTONOMOUS_ISSUER_ID,
		observer.faction_id, actor_ids, best.global_position, best.entity_id)
	var result := _dispatcher.submit(command)
	# F6-4: sorprendido, el primer disparo sale con prisa (más disperso).
	if not result.accepted_actor_ids.is_empty() and (_surprised.get(observer.entity_id, {}) as Dictionary).erase(best.entity_id):
		observer.fire_control.hurried_shots = 1


## F6-4 (D276): si ya pasó su tiempo de reacción ante `target_id` (o no se aplica).
func is_ready(observer_id: String, target_id: String) -> bool:
	if clock == null or not reaction_enabled:
		return true
	var seen: Dictionary = _spotted.get(observer_id, {})
	return not seen.has(target_id) or clock.tick >= int(seen[target_id]["ready"])


## Apunta cuándo empezó a ver a cada enemigo (y si le pilló por sorpresa); olvida a los que ya no ve.
func _track_sightings(observer: Soldier) -> void:
	if clock == null or not reaction_enabled:
		return
	var seen: Dictionary = _spotted.get(observer.entity_id, {})
	var visible: Dictionary = {}
	for record in observer.memory.visible_records():
		if not record.entity_id.is_empty():
			visible[record.entity_id] = true
	# Perderlo de vista un momento (agacharse tras asomarse, un compañero en medio) no hace volver a
	# reaccionar: ya sabe que está ahí. Solo tras SIGHT_GRACE_SECONDS sin verlo.
	var grace := roundi(SIGHT_GRACE_SECONDS * SimulationClock.TICKS_PER_SECOND)
	for target_id: String in seen.keys():
		if visible.has(target_id):
			seen[target_id]["last"] = clock.tick
		elif clock.tick - int(seen[target_id]["last"]) > grace:
			seen.erase(target_id)
			(_surprised.get(observer.entity_id, {}) as Dictionary).erase(target_id)
	# Sorprendido: no veía a nadie, ni estaba alertado, disparando o vigilando un puesto.
	var surprised := seen.is_empty() and not observer.is_alerted() and not observer.fire_control.is_busy() \
		and not observer.watch_point.is_finite()
	for target_id: String in visible:
		if seen.has(target_id):
			continue
		var delay := ReactionTime.seconds(observer, target_id, surprised)
		last_reaction[observer.entity_id + "|" + target_id] = delay
		seen[target_id] = {"ready": clock.tick + roundi(delay * SimulationClock.TICKS_PER_SECOND), "last": clock.tick}
		if surprised:
			(_surprised.get_or_add(observer.entity_id, {}) as Dictionary)[target_id] = true
	_spotted[observer.entity_id] = seen
