class_name MissileDefinition
extends RocketDefinition

## JUG-286: ficha inmutable de un misil de vehículo (TOW del Bradley). El vuelo es una animación de juego (MissileProjectiles):
## el misil va hacia el blanco marcado con una curva de velocidad y un meneo chico al salir. De RocketDefinition usa la
## munición contra blindaje, la cabeza, el contrachorro y el sonido (`rocket:<rocket_id>`).

@export_group("Misil de vehículo")
@export_file("*.glb") var model_path: String = ""
## JUG-295: nombre corto para los botones y avisos.
@export var short_name: String = "TOW"
## JUG-299: rótulo en la mira y en las teclas del monitor (vacío: `short_name`).
@export var sight_label: String = ""
## JUG-295: deja cables y lleva baliza (TOW). Los que no: sin nada atrás.
@export var trails_wire: bool = true
## Alcance de tiro (m). Más cerca que el mínimo la cabeza no está armada: no se dispara.
@export var min_range_m: float = 65.0
@export var max_range_m: float = 3750.0
## Desde el gatillo hasta que sale (s).
@export var trigger_delay_s: float = 1.5
## Velocidad (m/s): al salir, la mayor (al apagarse el motor) y cuánto pierde después por segundo (fracción).
@export var top_speed: float = 300.0
@export var coast_loss: float = 0.05
## Motor visible: desde y hasta (s de vuelo).
@export var motor_on_s: float = 0.14
@export var motor_off_s: float = 1.6
## Meneo del dibujo al salir (m) y en cuánto se apaga (s).
@export var wobble_m: float = 0.45
@export var wobble_fade_s: float = 1.1
@export_group("Lanzador")
@export var raise_seconds: float = 3.5
@export var min_elevation_deg: float = -20.0
@export var max_elevation_deg: float = 30.0
@export var elevation_speed_deg: float = 20.0
@export var max_slope_deg: float = 10.0
@export var reserve: int = 10
## JUG-295: giro de la torreta y elevación de la caja para cargar (grados).
@export var load_yaw_deg: float = 25.3
@export var load_elevation_deg: float = 28.1
## Segundos por misil al recargar. En el manual, 4 minutos los dos; pasan a segundos de juego (D476).
@export var reload_seconds: float = 12.0


## Velocidad (m/s) a los `age` segundos de vuelo.
func speed_at(age: float) -> float:
	if age < motor_on_s:
		return muzzle_velocity
	if age < motor_off_s:
		return lerpf(muzzle_velocity, top_speed, sqrt((age - motor_on_s) / (motor_off_s - motor_on_s)))
	return maxf(top_speed * exp(-coast_loss * (age - motor_off_s)), 100.0)
