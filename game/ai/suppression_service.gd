class_name SuppressionService
extends Node

## Único escritor de la supresión de los soldados de una batalla (doc 03 §4). Cada disparo
## es un segmento de la boca del arma a donde acabó la bala. A cada enemigo vivo del tirador
## cuyo pecho queda a menos de NEAR_MISS_RADIUS del segmento se le suma presión, más cuanto
## más cerca pase: a la víctima de un impacto le pasa a 0 m. Los disparos del propio bando
## no suprimen. La supresión decae tras DECAY_DELAY_SECONDS sin presión. El nivel usa
## umbrales de entrada y salida distintos para no parpadear. Nunca toca la salud.
## Con poca población basta recorrer la lista con un descarte por caja; con más hará falta
## un índice espacial (como en PerceptionService).

signal level_changed(soldier: Soldier, level: SuppressionState.Level)
## JUG-082 (D269): le pasó cerca (o le dio) un disparo o le llegó la onda de una explosión.
signal pressured(soldier: Soldier)

const NEAR_MISS_RADIUS: float = 2.0
## Presión de un disparo que pasa a 0 m; baja de forma lineal hasta 0 en NEAR_MISS_RADIUS.
const SHOT_PRESSURE: float = 0.12
const DECAY_DELAY_SECONDS: float = 1.0
const DECAY_PER_SECOND: float = 0.25
const SUPPRESSED_ENTER: float = 0.35
const SUPPRESSED_EXIT: float = 0.15
const PINNED_ENTER: float = 0.8
const PINNED_EXIT: float = 0.5

## Apagado para comparar el mismo combate sin supresión.
var enabled: bool = true
## Soldados comparados con un disparo después del descarte por caja (para medir el coste).
var distance_checks: int = 0
var _clock: SimulationClock
var _soldiers: Array[Soldier] = []


func setup(clock: SimulationClock) -> void:
	_clock = clock


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	soldier.shot_fired.connect(func(from: Vector3, to: Vector3) -> void: report_shot(soldier, from, to))
	soldier.tree_exiting.connect(func() -> void: _soldiers.erase(soldier))


## Aplica la presión de un disparo de `shooter` que fue de `from` a `to`.
func report_shot(shooter: Soldier, from: Vector3, to: Vector3) -> void:
	report_line(shooter.faction_id, from, to, shooter)


## JUG-291: igual, para un disparo que no es de un soldado (ametralladora de un vehículo) del bando `faction`.
func report_line(faction: String, from: Vector3, to: Vector3, shooter: Soldier = null) -> void:
	if not enabled:
		return
	var box := AABB(from, Vector3.ZERO).expand(to).grow(NEAR_MISS_RADIUS)
	for soldier in _soldiers:
		if soldier == shooter or soldier.faction_id == faction or not soldier.is_capable() or soldier.is_aboard():
			continue
		var chest := soldier.get_aim_point()
		if not box.has_point(chest):
			continue
		distance_checks += 1
		var distance := Geometry3D.get_closest_point_to_segment(chest, from, to).distance_to(chest)
		if distance < NEAR_MISS_RADIUS:
			add_pressure(soldier, SHOT_PRESSURE * (1.0 - distance / NEAR_MISS_RADIUS))


func add_pressure(soldier: Soldier, amount: float) -> void:
	var state := soldier.suppression
	state.value = clampf(state.value + amount, 0.0, 1.0)
	state.last_pressure_tick = _clock.tick
	_update_level(soldier)
	pressured.emit(soldier)


func _physics_process(_delta: float) -> void:
	if _clock == null:
		return
	var delay_ticks := int(DECAY_DELAY_SECONDS * SimulationClock.TICKS_PER_SECOND)
	var decay := DECAY_PER_SECOND / SimulationClock.TICKS_PER_SECOND
	for soldier in _soldiers:
		var state := soldier.suppression
		if state.value <= 0.0 or _clock.tick - state.last_pressure_tick < delay_ticks:
			continue
		state.value = maxf(state.value - decay, 0.0)
		_update_level(soldier)


## Al subir se entra en un nivel al cruzar su umbral de entrada; al bajar se sale al cruzar
## su umbral de salida. Entre los dos se mantiene el nivel que había.
func _update_level(soldier: Soldier) -> void:
	var state := soldier.suppression
	var level := state.level
	if state.value >= PINNED_ENTER:
		level = SuppressionState.Level.PINNED
	elif state.value >= SUPPRESSED_ENTER and level == SuppressionState.Level.NONE:
		level = SuppressionState.Level.SUPPRESSED
	if level == SuppressionState.Level.PINNED and state.value < PINNED_EXIT:
		level = SuppressionState.Level.SUPPRESSED
	if level == SuppressionState.Level.SUPPRESSED and state.value < SUPPRESSED_EXIT:
		level = SuppressionState.Level.NONE
	if level != state.level:
		state.level = level
		level_changed.emit(soldier, level)
