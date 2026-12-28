class_name SupportCallService
extends Node

## JUG-303: apoyos del comandante. Pide el fuego a IndirectFireService (viene de atrás del propio bando y tarda lo
## que tarda en volar) o levanta la cortina de humo con SmokeService, y lleva la espera de cada apoyo por bando en
## tiempo de simulación (en pausa no corre). No conoce el HUD.

signal requested(call: SupportCallDefinition, target: Vector3, faction_id: String)

const CALLS: Array[SupportCallDefinition] = [
	preload("res://content/definitions/support/artillery.tres"),
	preload("res://content/definitions/support/recon_drone.tres"),
	preload("res://content/definitions/support/strike_drone.tres"),
	preload("res://content/definitions/support/mortars.tres"),
	preload("res://content/definitions/support/smoke_screen.tres"),
]
const SOURCE_PREFIX: String = "support_"
const TEXT_SENT: String = "[APOYO] %s en camino: llega en %.0f s"

var _indirect: IndirectFireService
var _smoke: SmokeService
var _clock: SimulationClock
var _dispatcher: CommandDispatcher
## «bando:apoyo» → tick en que vuelve a estar listo.
var _ready_tick: Dictionary = {}
## Botes de humo por caer: [tick, punto, duración].
var _smoke_due: Array[Array] = []


func setup(indirect: IndirectFireService, smoke: SmokeService, clock: SimulationClock, dispatcher: CommandDispatcher) -> void:
	_indirect = indirect
	_smoke = smoke
	_clock = clock
	_dispatcher = dispatcher


static func call_by_id(call_id: String) -> SupportCallDefinition:
	for entry in CALLS:
		if entry.call_id == call_id:
			return entry
	return null


func seconds_left(call: SupportCallDefinition, faction_id: String) -> float:
	return maxf(0.0, float(int(_ready_tick.get(_key(call, faction_id), 0)) - _clock.tick) / SimulationClock.TICKS_PER_SECOND)


## De 0 (recién usado) a 1 (listo).
func readiness(call: SupportCallDefinition, faction_id: String) -> float:
	return 1.0 - clampf(seconds_left(call, faction_id) / maxf(call.cooldown_s, 0.01), 0.0, 1.0)


func refusal(call: SupportCallDefinition, faction_id: String) -> String:
	if call.kind == SupportCallDefinition.Kind.UNAVAILABLE:
		return "todavía no está en el juego"
	var left := seconds_left(call, faction_id)
	return "" if left <= 0.0 else "listo en %.0f s" % ceilf(left)


## Pide `call` sobre `target`. `front`: hacia dónde está el enemigo. Devuelve "" o por qué no.
func request(call: SupportCallDefinition, target: Vector3, faction_id: String, front: Vector3) -> String:
	var why := refusal(call, faction_id)
	if not why.is_empty():
		return why
	var arrives := call.delay_s
	if call.kind == SupportCallDefinition.Kind.SHELLS:
		var shell := call.explosive_for(faction_id)
		arrives = shell.flight_time_s
		_indirect.fire(shell, target, -front, SOURCE_PREFIX + faction_id, call.rounds, call.spread_m, call.interval_s)
	else:
		# La cortina corta la vista hacia el frente: va atravesada.
		var across := front.cross(Vector3.UP).normalized()
		for i in call.rounds:
			var along := lerpf(-call.spread_m, call.spread_m, 0.5 if call.rounds == 1 else float(i) / (call.rounds - 1))
			_smoke_due.append([_clock.tick + roundi((call.delay_s + i * call.interval_s) * SimulationClock.TICKS_PER_SECOND),
				target + across * along, call.lasts_s])
	_ready_tick[_key(call, faction_id)] = _clock.tick + roundi(call.cooldown_s * SimulationClock.TICKS_PER_SECOND)
	_dispatcher.notify(TEXT_SENT % [call.spoken(), arrives])
	requested.emit(call, target, faction_id)
	return ""


func _physics_process(_delta: float) -> void:
	for i in range(_smoke_due.size() - 1, -1, -1):
		if _clock.tick >= int(_smoke_due[i][0]):
			_smoke.add_cloud(_indirect.ground_at(_smoke_due[i][1]), _smoke_due[i][2])
			_smoke_due.remove_at(i)


func _key(call: SupportCallDefinition, faction_id: String) -> String:
	return "%s:%s" % [faction_id, call.call_id]
