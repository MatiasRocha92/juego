class_name VehicleState
extends RefCounted

## Estado de un vehículo con oruga (JUG-211). Lo escribe solo su TrackedVehicle; la ficha
## (VehicleDefinition) no cambia. Índice de oruga: 0 izquierda, 1 derecha.

const LEFT: int = 0
const RIGHT: int = 1

## Mandos (comandos explícitos de TrackedVehicle): acelerador y giro en −1…1 (giro + a la derecha).
var throttle: float = 0.0
var steer: float = 0.0
var brake: bool = false
## Freno de servicio 0…1 (JUG-215, conductor): ritmo al que baja la velocidad pedida al levantar el pie.
var brake_amount: float = 0.0
var on_road: bool = false

## Punto del mundo al que apunta la torreta (`has_aim` false: se queda donde está).
var has_aim: bool = false
var aim_point: Vector3 = Vector3.ZERO
## Ángulos actuales (rad): giro de la torreta respecto del casco (+ a la izquierda) y elevación del cañón.
var turret_yaw: float = 0.0
var gun_pitch: float = 0.0
## Ángulos pedidos (rad), ya recortados a los límites.
var turret_yaw_target: float = 0.0
var gun_pitch_target: float = 0.0
## JUG-299: la elevación que haría falta para el punto, sin recortar (rad).
var gun_pitch_wanted: float = 0.0

## Integridad de cada oruga (0 = cortada) y si está cortada.
var track_integrity: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var track_broken: Array[bool] = [false, false]
## Velocidad de la cinta respecto del casco (m/s; + cuando el vehículo avanza) y fase de los eslabones (m).
var track_speed: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var track_phase: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
## Fuerza de tracción aplicada por oruga en el último paso (N).
var track_force: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
## Carga sobre el suelo de cada oruga en el último paso (N).
var track_load: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])

## Por rueda de rodaje (orden de TrackedVehicle.road_wheels): compresión (m), si apoya, y giro (rad).
var wheel_compression: PackedFloat32Array = PackedFloat32Array()
var wheel_contact: Array[bool] = []
## JUG-266: dónde apoya cada rueda de rodaje (mundo), del último paso; vale solo con wheel_contact.
var wheel_ground: PackedVector3Array = PackedVector3Array()
var wheel_force: PackedFloat32Array = PackedFloat32Array()
## Giro de cada rueda del rig (rad), para el dibujo.
var wheel_spin: PackedFloat32Array = PackedFloat32Array()


func setup(definition: VehicleDefinition, road_wheels: int, all_wheels: int) -> void:
	track_integrity = PackedFloat32Array([definition.track_integrity, definition.track_integrity])
	track_broken = [false, false]
	wheel_compression.resize(road_wheels)
	wheel_compression.fill(definition.static_compression)
	wheel_force.resize(road_wheels)
	wheel_force.fill(0.0)
	wheel_contact.resize(road_wheels)
	wheel_contact.fill(false)
	wheel_spin.resize(all_wheels)
	wheel_spin.fill(0.0)


## Lleva `current` hacia `target` a no más de `max_rate` rad/s (ángulos sin vuelta: elevación).
static func step_linear(current: float, target: float, max_rate: float, delta: float) -> float:
	return move_toward(current, target, max_rate * delta)


## Igual, por el camino más corto en la vuelta (giro de la torreta, 360°).
static func step_wrapped(current: float, target: float, max_rate: float, delta: float) -> float:
	var difference := angle_difference(current, target)
	var step := clampf(difference, -max_rate * delta, max_rate * delta)
	return wrapf(current + step, -PI, PI)
