class_name HelpCalls
extends Node

## Petición de ayuda del abatido (D110; doc 09 §«Tratamiento y petición de ayuda», SIG-04).
## Uno por batalla. Un abatido consciente (DOWNED) que no está siendo arrastrado ni tratado
## levanta un brazo y lo agita GESTURE_SECONDS: la primera vez FIRST_CALL_SECONDS (más hasta
## FIRST_CALL_JITTER_SECONDS) después de caer, al acabar la caída, y después cada
## CALL_INTERVAL_MIN–MAX segundos desde el final del gesto anterior, sorteados con la semilla
## de la batalla, el soldado y el episodio (dos abatidos no llaman a la vez y una repetición
## da los mismos ticks). Al empezar cada gesto emite `help_called` una vez; quien lo oye o lo
## ve lo decide CasualtyCare. Si deja de poder llamar (crítico, estabilizado, arrastrado o en
## tratamiento), el gesto se corta: como mucho un tick después, porque CasualtyCare, que
## arranca el arrastre y el tratamiento, corre después. Único que escribe `Soldier.help_gesture`.

signal help_called(victim: Soldier)

## D115: antes 1,5 + 1 s, gesto de 1,5 s y pausas de 3–6 s; casi no se veía. No antes de que
## acabe la caída (`down`, 30 fotogramas: 1,25 s).
const FIRST_CALL_SECONDS: float = 1.3
## Hasta este margen más, sorteado: dos que caen a la vez no llaman a la vez.
const FIRST_CALL_JITTER_SECONDS: float = 0.5
const GESTURE_SECONDS: float = 3.0
const CALL_INTERVAL_MIN: float = 1.0
const CALL_INTERVAL_MAX: float = 2.5
const PHYSICS_PRIORITY: int = 9

var enabled: bool = true
## Gestos empezados (pruebas y medidas).
var call_count: int = 0
var _clock: SimulationClock
var _battle_seed: int = 0
var _soldiers: Array[Soldier] = []
## entity_id → {"episode", "rng", "next_tick", "end_tick"}: la llamada del episodio en curso.
var _calls: Dictionary = {}


func setup(clock: SimulationClock) -> void:
	_clock = clock
	process_physics_priority = PHYSICS_PRIORITY


## Siembra los intervalos (Lab.reseed, D086).
func reseed(rng_seed: int) -> void:
	_battle_seed = rng_seed
	_calls.clear()


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	soldier.tree_exiting.connect(func() -> void:
		_soldiers.erase(soldier)
		_calls.erase(soldier.entity_id))


## Consciente, en el suelo y sin nadie arrastrándolo ni tratándolo.
static func can_call(soldier: Soldier) -> bool:
	return soldier.health.state == HealthComponent.State.DOWNED \
		and soldier.care_activity == Soldier.CareActivity.NONE and not soldier.health.is_treatment_active()


func _physics_process(_delta: float) -> void:
	for soldier in _soldiers:
		if soldier.is_aboard():
			continue
		_update(soldier)


func _update(soldier: Soldier) -> void:
	var episode := soldier.health.episode_id
	if not enabled or not can_call(soldier):
		soldier.help_gesture = false
		var call: Dictionary = _calls.get(soldier.entity_id, {})
		# Al cortarse un gesto, la siguiente llamada cuenta desde ahora.
		if not call.is_empty() and call["end_tick"] > _clock.tick:
			call["end_tick"] = _clock.tick
			call["next_tick"] = _clock.tick + _interval_ticks(call["rng"])
		if episode.is_empty():
			_calls.erase(soldier.entity_id)
		return
	var call: Dictionary = _calls.get(soldier.entity_id, {})
	if call.get("episode", "") != episode:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_battle_seed, soldier.entity_id, episode])
		var first := FIRST_CALL_SECONDS + rng.randf() * FIRST_CALL_JITTER_SECONDS
		call = {"episode": episode, "rng": rng, "end_tick": -1,
			"next_tick": _clock.tick + roundi(first * SimulationClock.TICKS_PER_SECOND)}
		_calls[soldier.entity_id] = call
	if soldier.help_gesture and _clock.tick >= call["end_tick"]:
		soldier.help_gesture = false
		call["next_tick"] = _clock.tick + _interval_ticks(call["rng"])
	if not soldier.help_gesture and _clock.tick >= call["next_tick"]:
		soldier.help_gesture = true
		call["end_tick"] = _clock.tick + roundi(GESTURE_SECONDS * SimulationClock.TICKS_PER_SECOND)
		call_count += 1
		help_called.emit(soldier)


func _interval_ticks(rng: RandomNumberGenerator) -> int:
	return roundi(rng.randf_range(CALL_INTERVAL_MIN, CALL_INTERVAL_MAX) * SimulationClock.TICKS_PER_SECOND)
