class_name VehicleTires
extends RefCounted

## JUG-293 (D562): estado y física de cada neumático de un vehículo de ruedas. Lo crea y lo pasa cada paso
## VehicleDamageModel (dueño del daño); TrackedVehicle y WheeledGear solo leen lo que resulta (cuánto baja la rueda,
## agarre, roce y velocidad máxima) y TireVisuals lo dibuja.
##
## Etapas de una rueda, de mejor a peor:
## - OK: con aire. Pinchada pierde presión según el calibre y la cantidad de agujeros; el compresor del vehículo
##   (como el del BTR) repone algo mientras el motor funcione, así que un agujerito de fusil casi no se nota;
## - FLAT: sin aire, la goma se aplasta y la rueda apoya casi en la llanta. Andar así la gasta hasta romperla;
## - BURST: goma reventada: rasgada, a los golpes, pierde pedazos hasta que se sale;
## - RIM: sin goma, en llanta: agarra poco, se clava en lo blando y saca chispas en lo duro;
## - LOST: la rueda entera arrancada. Las otras cargan su parte.
##
## Ninguna etapa frena al vehículo del todo por sí sola: un 8×8 sigue con varias ruedas rotas, más lento e inclinado.

signal stage_changed(wheel: int, stage: int, previous: int, impulse: Vector3)
## Un agujero nuevo en la goma (mundo).
signal punctured(wheel: int, point: Vector3)
## La goma rota suelta un pedazo.
signal shred(wheel: int)

enum Stage { OK, FLAT, BURST, RIM, LOST }

const STAGE_TEXT: PackedStringArray = ["sana", "desinflada", "reventada", "en llanta", "arrancada"]

## Agujero de 7,62 mm: presión que pierde por segundo (de 1 a 0); crece con el calibre a la potencia LEAK_POWER.
const LEAK_762: float = 0.02
const LEAK_POWER: float = 2.5
## Presión por segundo que repone el compresor, repartida entre las ruedas que pierden.
const COMPRESSOR: float = 0.015
const FLAT_PRESSURE: float = 0.03
## Las balas de menos de este calibre (mm) agujerean pero casi no rompen la goma.
const SMALL_CALIBER: float = 10.0
const SMALL_RUBBER: float = 0.35
## La llanta es acero: las balas la dañan menos y solo desde este calibre (mm).
const RIM_CALIBER: float = 20.0
const RIM_BULLET: float = 0.25
## Aguante de la llanta (la goma usa el `road_wheel_health` del rig, dos veces: entera y ya rota).
const RIM_HEALTH: float = 55.0
## Una carga menor que esto (kg) no puede sacar la goma, y menor que LOST_CHARGE no arranca la rueda.
const RIM_CHARGE: float = 0.15
const LOST_CHARGE: float = 1.0
## Metros con carga que aguanta la goma desinflada y, después, la reventada; a más de WEAR_SPEED (m/s) se gasta antes.
const FLAT_LIFE_M: float = 260.0
const BURST_LIFE_M: float = 130.0
const WEAR_SPEED: float = 6.0
const SHREDS: int = 4

## Rigidez de la goma sin aire (N/m): con poca carga baja menos.
const FLAT_STIFFNESS: float = 30000.0
## Grosor de goma entre la llanta y el suelo (m), desinflada y reventada.
const FLAT_CUSHION: float = 0.10
const BURST_CUSHION: float = 0.045
## Con la llanta en suelo blando: cuánto más se entierra (m, suelo de blandura 1).
const RIM_DIG: float = 0.05
## La goma rota golpea una vez por vuelta (m).
const FLAT_SHAKE: float = 0.004
const BURST_SHAKE: float = 0.022
const RIM_SHAKE: float = 0.005
## Rapidez con la que la rueda cae al romperse y sube al cambiarla (m/s).
const FALL_SPEED: float = 2.5
const RISE_SPEED: float = 0.25

## Por etapa: agarre a lo largo y de costado (fracción), roce agregado (fracción de la carga) y velocidad máxima (km/h).
const GRIP: PackedFloat32Array = [1.0, 0.75, 0.55, 0.4, 0.3]
const LATERAL: PackedFloat32Array = [1.0, 0.6, 0.45, 0.35, 0.3]
const DRAG: PackedFloat32Array = [0.0, 0.05, 0.08, 0.05, 0.2]
const RIM_SOFT_DRAG: float = 0.12
const SPEED_KMH: PackedFloat32Array = [INF, 40.0, 28.0, 22.0, 18.0]
## Cada rueda rota de más baja la velocidad esta fracción.
const EXTRA_WHEEL_SPEED: float = 0.07
const MIN_SPEED_KMH: float = 8.0
## Curvatura (1/m) hacia el lado que roza más.
const PULL: float = 0.25


class Tire:
	var stage: int = Stage.OK
	var pressure: float = 1.0
	var leak: float = 0.0
	var holes: int = 0
	var rubber: float = 1.0
	var rim: float = RIM_HEALTH
	var shreds_left: int = SHREDS
	## Cuánto baja la rueda respecto de una sana (m) y cuánto bajaría.
	var drop: float = 0.0
	## Giro propio (rad) para los golpes, blandura del suelo donde apoya y si carga.
	var phase: float = 0.0
	var softness: float = 0.5
	var load: float = 0.0


var vehicle: TrackedVehicle
var tires: Array[Tire] = []
## Aguante de la goma (del rig).
var rubber_health: float = 45.0
## Blandura del suelo (0 a 1) en un punto; la pone quien conoce el suelo (VehicleTrackMarker). Sin ella, media.
var softness_at: Callable
## Hacia dónde tira (curvatura, + a la derecha) y velocidad máxima (m/s).
var pull: float = 0.0
var speed_limit: float = INF
var any_damaged: bool = false
var _slow: float = 0.0


func _init(owner: TrackedVehicle, health: float) -> void:
	vehicle = owner
	rubber_health = maxf(health, 1.0)
	for i in owner.road_wheels.size():
		var t := Tire.new()
		t.rubber = rubber_health
		tires.append(t)


# --- Consultas -----------------------------------------------------------------------------

func stage(i: int) -> int:
	return tires[i].stage


## Con aire de menos o peor.
func is_damaged(i: int) -> bool:
	var t := tires[i]
	return t.stage != Stage.OK or t.pressure < 0.995 or t.holes > 0


## Ruedas de `track` (0 izquierda, 1 derecha) en la etapa `at_least` o peor.
func count(track: int, at_least: int = Stage.FLAT) -> int:
	var n := 0
	for i in tires.size():
		if vehicle.road_track[i] == track and tires[i].stage >= at_least:
			n += 1
	return n


func damaged_count() -> int:
	var n := 0
	for i in tires.size():
		n += 1 if is_damaged(i) else 0
	return n


func rim_radius(i: int) -> float:
	return vehicle.road_wheels[i].rim_radius


## Radio con el que rueda ahora.
func rolling_radius(i: int) -> float:
	var t := tires[i]
	var radius := vehicle.road_wheels[i].radius
	return maxf(radius - t.drop, rim_radius(i)) if t.stage != Stage.LOST else rim_radius(i)


## Radio de lo que una bala todavía puede tocar.
func hit_radius(i: int) -> float:
	match tires[i].stage:
		Stage.RIM:
			return rim_radius(i)
		Stage.LOST:
			return 0.0
		Stage.BURST:
			return lerpf(rim_radius(i), vehicle.road_wheels[i].radius, 0.7)
	return vehicle.road_wheels[i].radius


## Ancho de la huella: la llanta sola marca más angosto.
func contact_width(i: int) -> float:
	return vehicle.rig.tire_width * (0.7 if tires[i].stage >= Stage.RIM else 1.0)


func grip(i: int) -> float:
	return GRIP[tires[i].stage]


func lateral(i: int) -> float:
	return LATERAL[tires[i].stage]


## Roce agregado de la rueda `i` (fracción de su carga).
func drag(i: int) -> float:
	var t := tires[i]
	match t.stage:
		Stage.OK:
			return DRAG[Stage.FLAT] * (1.0 - t.pressure)
		Stage.RIM:
			return DRAG[Stage.RIM] + RIM_SOFT_DRAG * t.softness
	return DRAG[t.stage]


## Una línea por rueda (panel y ayuda).
func describe(i: int) -> String:
	var t := tires[i]
	if t.stage != Stage.OK:
		return STAGE_TEXT[t.stage]
	if t.holes > 0:
		return "pinchada, %.0f %% de aire%s" % [t.pressure * 100.0, "" if _net_leak(t, _leaking()) > 0.0 else " (el compresor la mantiene)"]
	return "sana" if t.pressure > 0.995 else "inflándose, %.0f %%" % (t.pressure * 100.0)


## Resumen de un lado: «1 pinchada, 2 en llanta»; vacío si está sano.
func side_text(track: int) -> String:
	var counts := [0, 0, 0, 0, 0]
	var leaking := 0
	for i in tires.size():
		if vehicle.road_track[i] != track:
			continue
		counts[tires[i].stage] += 1
		if tires[i].stage == Stage.OK and tires[i].holes > 0:
			leaking += 1
	var bits := PackedStringArray()
	if leaking > 0:
		bits.append("%d pinchada%s" % [leaking, "" if leaking == 1 else "s"])
	for s in range(Stage.FLAT, Stage.LOST + 1):
		if counts[s] > 0:
			var word := STAGE_TEXT[s]
			if counts[s] > 1 and s != Stage.RIM:
				word += "s"
			bits.append("%d %s" % [counts[s], word])
	return ", ".join(bits)


# --- Daño ----------------------------------------------------------------------------------

## Impacto en la rueda `i`: `radial`, distancia del punto al eje (m). El calibre decide el agujero; el daño externo de la
## munición, cuánta goma arranca.
func hit(i: int, radial: float, caliber_mm: float, damage: float, point: Vector3, direction: Vector3 = Vector3.ZERO) -> void:
	var t := tires[i]
	if t.stage == Stage.LOST:
		return
	if t.stage == Stage.RIM or radial < rim_radius(i) * 0.9:
		if caliber_mm >= RIM_CALIBER:
			_hurt_rim(i, damage * RIM_BULLET, Stage.LOST, direction * 2.0)
		return
	if t.stage == Stage.OK:
		t.holes += 1
		t.leak += LEAK_762 * pow(caliber_mm / 7.62, LEAK_POWER)
		punctured.emit(i, point)
	_hurt(i, damage * (SMALL_RUBBER if caliber_mm < SMALL_CALIBER else 1.0), Stage.RIM, direction * 2.0)


## Onda de `charge_kg` kg en la rueda `i`; `away` (mundo), hacia dónde empuja. Una carga chica rompe la goma y no más.
func blast(i: int, damage: float, charge_kg: float, away: Vector3) -> void:
	var worst := Stage.LOST if charge_kg >= LOST_CHARGE else (Stage.RIM if charge_kg >= RIM_CHARGE else Stage.BURST)
	_hurt(i, damage, worst, away * clampf(2.5 * pow(maxf(charge_kg, 0.05), 1.0 / 3.0), 1.0, 7.0))


## Pone la rueda `i` en `to` (laboratorio, pruebas y las propias reglas). `impulse`: con qué velocidad sale lo que se suelta.
func set_stage(i: int, to: int, impulse: Vector3 = Vector3.ZERO) -> void:
	var t := tires[i]
	if to <= t.stage:
		return
	var previous := t.stage
	t.stage = to
	t.pressure = 0.0
	t.leak = 0.0
	t.rubber = rubber_health if to <= Stage.BURST else 0.0
	stage_changed.emit(i, to, previous, impulse)


## Agujero de `caliber_mm` (laboratorio y pruebas).
func puncture(i: int, caliber_mm: float = 7.62) -> void:
	hit(i, vehicle.road_wheels[i].radius, caliber_mm, 0.0, vehicle.global_transform * vehicle.road_wheel_center(i))


## Rueda nueva. `at_once`: ya en su altura (si no, se levanta de a poco, como con el gato).
func restore(i: int, at_once: bool = false) -> void:
	var t := tires[i]
	var previous := t.stage
	var fresh := Tire.new()
	fresh.rubber = rubber_health
	fresh.drop = 0.0 if at_once else t.drop
	tires[i] = fresh
	if previous != Stage.OK:
		stage_changed.emit(i, Stage.OK, previous, Vector3.ZERO)


func restore_all(at_once: bool = false) -> void:
	for i in tires.size():
		restore(i, at_once)


## La peor rueda dañada (-1: ninguna).
func worst() -> int:
	var best := -1
	for i in tires.size():
		if is_damaged(i) and (best < 0 or tires[i].stage > tires[best].stage):
			best = i
	return best


func _hurt(i: int, amount: float, cap: int, impulse: Vector3) -> void:
	var t := tires[i]
	var left := amount
	while left > 0.0 and t.stage < Stage.RIM and t.stage < cap:
		if t.rubber > left:
			t.rubber -= left
			return
		left -= t.rubber
		set_stage(i, Stage.BURST if t.stage < Stage.BURST else Stage.RIM, impulse)
	if left > 0.0 and t.stage == Stage.RIM:
		_hurt_rim(i, left, cap, impulse)


func _hurt_rim(i: int, amount: float, cap: int, impulse: Vector3) -> void:
	var t := tires[i]
	if cap < Stage.LOST:
		return
	t.rim -= amount
	if t.rim <= 0.0:
		set_stage(i, Stage.LOST, impulse)


# --- Paso ----------------------------------------------------------------------------------

func _leaking() -> int:
	var n := 0
	for t in tires:
		n += 1 if t.stage == Stage.OK and t.holes > 0 else 0
	return n


func _net_leak(t: Tire, leaking: int) -> float:
	return t.leak - (COMPRESSOR / maxi(leaking, 1) if vehicle.engine_factor > 0.0 else 0.0)


## Aire, desgaste y lo que resulta para el rodaje. `travelled`: metros andados en este paso.
func step(delta: float, travelled: float) -> void:
	any_damaged = false
	var leaking := _leaking()
	_slow += delta
	var sample := _slow >= 0.2
	if sample:
		_slow = 0.0
	var total := 0.0
	var side_drag := 0.0
	var broken := 0
	var top := INF
	for i in tires.size():
		var t := tires[i]
		if t.stage == Stage.OK and (t.holes > 0 or t.pressure < 1.0):
			t.pressure = clampf(t.pressure - _net_leak(t, leaking) * delta, 0.0, 1.0)
			if t.pressure <= FLAT_PRESSURE:
				set_stage(i, Stage.FLAT)
		if t.stage == Stage.OK and t.pressure >= 1.0 and t.drop <= 0.0:
			continue
		any_damaged = true
		t.load = vehicle.state.wheel_force[i]
		t.phase = wrapf(t.phase + travelled / rolling_radius(i), 0.0, TAU)
		if t.stage != Stage.OK:
			broken += 1
			top = minf(top, SPEED_KMH[t.stage] / 3.6)
		if t.load > 500.0:
			total += t.load
			side_drag += drag(i) * t.load * signf(vehicle.road_wheels[i].center.x)
			_wear(i, absf(travelled), delta)
		if sample and t.stage >= Stage.BURST and vehicle.state.wheel_contact[i]:
			var at: Vector3 = vehicle.state.wheel_ground[i]
			t.softness = 0.0 if vehicle.state.on_road else (clampf(float(softness_at.call(at)), 0.0, 1.0) if softness_at.is_valid() else 0.5)
	speed_limit = maxf(top * (1.0 - EXTRA_WHEEL_SPEED * maxi(broken - 1, 0)), MIN_SPEED_KMH / 3.6) if broken > 0 else INF
	pull = PULL * side_drag / maxf(vehicle.mass * 9.8, 1.0) if any_damaged else 0.0


func _wear(i: int, travelled: float, delta: float) -> void:
	var t := tires[i]
	if travelled <= 0.0 or t.stage != Stage.FLAT and t.stage != Stage.BURST:
		return
	var life := FLAT_LIFE_M if t.stage == Stage.FLAT else BURST_LIFE_M
	var hurry := maxf(1.0, travelled / maxf(delta, 0.0001) / WEAR_SPEED)
	t.rubber -= rubber_health * travelled * hurry / life
	if t.stage == Stage.BURST and t.rubber < rubber_health * t.shreds_left / (SHREDS + 1.0):
		t.shreds_left -= 1
		shred.emit(i)
	if t.rubber <= 0.0:
		set_stage(i, Stage.BURST if t.stage == Stage.FLAT else Stage.RIM)


## Compresión de la suspensión de la rueda `i` con su neumático como está. `raw`: la que tendría sana (m); `stiffness`: del
## resorte (N/m). Menor o igual a 0: no llega al suelo.
func compress(i: int, raw: float, stiffness: float, delta: float) -> float:
	var t := tires[i]
	if t.stage == Stage.OK and t.pressure >= 1.0 and t.drop <= 0.0:
		return raw
	if t.stage == Stage.LOST:
		t.drop = vehicle.road_wheels[i].radius
		return 0.0
	var side := vehicle.road_wheels[i].radius - rim_radius(i)
	var goal := 0.0
	var shake := 0.0
	match t.stage:
		Stage.OK, Stage.FLAT:
			# Resorte y goma sin aire en serie: comparten la carga hasta que la goma topa con la llanta.
			var soft := (1.0 - t.pressure) * (1.0 - t.pressure)
			goal = minf(maxf(raw, 0.0) * stiffness / (stiffness + FLAT_STIFFNESS), side - FLAT_CUSHION) * soft
			shake = FLAT_SHAKE * soft
		Stage.BURST:
			goal = side - BURST_CUSHION
			shake = BURST_SHAKE
		Stage.RIM:
			goal = side + RIM_DIG * t.softness
			shake = RIM_SHAKE * (1.0 - t.softness)
	t.drop = move_toward(t.drop, goal, (FALL_SPEED if goal > t.drop else RISE_SPEED) * delta)
	var bump := maxf(0.0, sin(t.phase))
	return raw - t.drop + shake * bump * bump * minf(absf(vehicle.forward_speed()), 1.0)
