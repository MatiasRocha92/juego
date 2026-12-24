class_name MoraleService
extends Node

## F6-5 (D277): moral de cada soldado, de 0 a 1 (`Soldier.morale`; este servicio es su único
## escritor). Usa el reloj de simulación, cada TICK_SECONDS:
## - baja de golpe cuando cae un compañero cerca (ALLY_DOWN_NEAR a menos de NEAR m,
##   ALLY_DOWN_FAR a menos de FAR m);
## - sube algo cuando cae un enemigo cerca a manos de su bando (ENEMY_DOWN);
## - baja poco a poco bajo supresión sostenida (SUPPRESSED_PER_SECOND · nivel, la mitad a cubierto) y
##   aislado ante el enemigo (sin compañeros capaces a menos de ISOLATION_RADIUS y con alguna amenaza
##   recordada: ISOLATED_PER_SECOND). El aislamiento solo desgasta: no baja de ISOLATION_FLOOR;
## - se recupera tranquilo (sin supresión ni baja cercana en CALM_SECONDS): RECOVER_PER_SECOND, más
##   rápido con compañeros cerca (RECOVER_WITH_ALLIES_PER_SECOND, al menos ALLIES_FOR_COMFORT a
##   menos de COMFORT_RADIUS).
## Estados: firme (≥ SHAKEN_BELOW), afectado y quebrado (< BROKEN_BELOW). Afectado o quebrado, el
## miedo le alarga el tiempo de reacción y le abre la dispersión (`fear_factor`). Al quebrarse emite
## `broke` (F6-6: retirada o rendición) y al recuperarse, `rallied`.

signal broke(soldier: Soldier)
signal rallied(soldier: Soldier)

enum State { STEADY, SHAKEN, BROKEN }

const TICK_SECONDS: float = 0.5
const NEAR: float = 10.0
const FAR: float = 25.0
const ALLY_DOWN_NEAR: float = 0.3
const ALLY_DOWN_FAR: float = 0.15
const ENEMY_DOWN: float = 0.08
const ENEMY_DOWN_RADIUS: float = 40.0
const SUPPRESSED_PER_SECOND: float = 0.02
## A cubierto, la supresión pesa menos: la pared le protege (con supresión total, ~2 min hasta quebrarse).
const IN_COVER_SUPPRESSION_FACTOR: float = 0.5
const ISOLATION_RADIUS: float = 30.0
const ISOLATED_PER_SECOND: float = 0.015
const ISOLATION_FLOOR: float = 0.45
const CALM_SECONDS: float = 10.0
const RECOVER_PER_SECOND: float = 0.01
const RECOVER_WITH_ALLIES_PER_SECOND: float = 0.025
const COMFORT_RADIUS: float = 15.0
const ALLIES_FOR_COMFORT: int = 2
const SHAKEN_BELOW: float = 0.5
const BROKEN_BELOW: float = 0.2
## Al quebrarse, no vuelve a firme hasta pasar de esto (histéresis).
const RALLY_ABOVE: float = 0.35
const SHAKEN_FEAR: float = 1.3
const BROKEN_FEAR: float = 1.6
const TEXT_BROKE: String = "[MORAL] %s se quiebra (moral %d %%)"
const TEXT_RALLIED: String = "[MORAL] %s se rehace (moral %d %%)"

var enabled: bool = true
var _registry: EntityRegistry
var _clock: SimulationClock
var _dispatcher: CommandDispatcher
## Si está, la supresión pesa menos a quien está en su cobertura. Lo asigna Lab.
var cover: CoverService
## entity_id -> tick de la última baja cercana o supresión (para la calma).
var _shock_tick: Dictionary = {}
## entity_id -> State.
var _state: Dictionary = {}


func setup(registry: EntityRegistry, clock: SimulationClock, dispatcher: CommandDispatcher = null) -> void:
	_registry = registry
	_clock = clock
	_dispatcher = dispatcher


func register(soldier: Soldier) -> void:
	soldier.went_down.connect(_on_went_down.bind(soldier))


func state_of(soldier: Soldier) -> State:
	return _state.get(soldier.entity_id, State.STEADY)


static func state_name(state: State) -> String:
	return ["firme", "afectado", "quebrado"][state]


## Cuánto alarga el miedo la reacción y abre la dispersión (1 = nada).
static func fear_factor(soldier: Soldier) -> float:
	if soldier.morale < BROKEN_BELOW:
		return BROKEN_FEAR
	if soldier.morale < SHAKEN_BELOW:
		return SHAKEN_FEAR
	return 1.0


func _on_went_down(_entity_id: String, killer_id: String, fallen: Soldier) -> void:
	if not enabled or _clock == null:
		return
	var killer := _registry.get_entity(killer_id) as Soldier if not killer_id.is_empty() else null
	for other in _registry.soldiers():
		if other == fallen or not other.is_capable():
			continue
		var distance := other.global_position.distance_to(fallen.global_position)
		if other.faction_id == fallen.faction_id:
			if distance <= FAR:
				_change(other, -(ALLY_DOWN_NEAR if distance <= NEAR else ALLY_DOWN_FAR))
				_shock_tick[other.entity_id] = _clock.tick
		elif killer != null and killer.faction_id == other.faction_id and distance <= ENEMY_DOWN_RADIUS:
			_change(other, ENEMY_DOWN)


func _physics_process(_delta: float) -> void:
	if not enabled or _clock == null:
		return
	var interval := roundi(TICK_SECONDS * SimulationClock.TICKS_PER_SECOND)
	if _clock.tick % interval != 0:
		return
	var soldiers := _registry.soldiers()
	for soldier in soldiers:
		if not soldier.is_capable():
			continue
		var delta := 0.0
		if soldier.suppression.is_suppressed():
			var factor := IN_COVER_SUPPRESSION_FACTOR if cover != null and cover.is_in_cover(soldier) else 1.0
			delta -= SUPPRESSED_PER_SECOND * factor * soldier.suppression.value * TICK_SECONDS
			_shock_tick[soldier.entity_id] = _clock.tick
		var near_allies := 0
		var any_ally := false
		for other in soldiers:
			if other == soldier or other.faction_id != soldier.faction_id or not other.is_capable():
				continue
			var distance := other.global_position.distance_to(soldier.global_position)
			any_ally = any_ally or distance <= ISOLATION_RADIUS
			near_allies += 1 if distance <= COMFORT_RADIUS else 0
		if not any_ally and not soldier.memory.records().is_empty() and soldier.morale > ISOLATION_FLOOR:
			delta -= minf(ISOLATED_PER_SECOND * TICK_SECONDS, soldier.morale - ISOLATION_FLOOR)
		var calm := _clock.tick - int(_shock_tick.get(soldier.entity_id, -1000000)) \
			>= roundi(CALM_SECONDS * SimulationClock.TICKS_PER_SECOND)
		if calm and any_ally:
			delta += (RECOVER_WITH_ALLIES_PER_SECOND if near_allies >= ALLIES_FOR_COMFORT else RECOVER_PER_SECOND) * TICK_SECONDS
		if delta != 0.0:
			_change(soldier, delta)


func _change(soldier: Soldier, delta: float) -> void:
	soldier.morale = clampf(soldier.morale + delta, 0.0, 1.0)
	var before: State = _state.get(soldier.entity_id, State.STEADY)
	var after := before
	if soldier.morale < BROKEN_BELOW:
		after = State.BROKEN
	elif before == State.BROKEN and soldier.morale < RALLY_ABOVE:
		after = State.BROKEN
	elif soldier.morale < SHAKEN_BELOW:
		after = State.SHAKEN
	else:
		after = State.STEADY
	if after == before:
		return
	_state[soldier.entity_id] = after
	if after == State.BROKEN:
		_notify(TEXT_BROKE % [soldier.entity_id, roundi(soldier.morale * 100.0)])
		broke.emit(soldier)
	elif before == State.BROKEN:
		_notify(TEXT_RALLIED % [soldier.entity_id, roundi(soldier.morale * 100.0)])
		rallied.emit(soldier)


func _notify(text: String) -> void:
	if _dispatcher != null:
		_dispatcher.notify(text)
