class_name RocketDefinition
extends Resource

## JUG-230: ficha inmutable de un cohete de lanzador portátil (RPG-7 y sus granadas PG-7). El estado de cada cohete en
## vuelo vive en RocketProjectiles. Valores de fuentes abiertas, aproximados (docs/tareas/JUG-230.md):
## - expulsión por la carga de salida a ~115 m/s; el motor sostenedor enciende a ~11 m de la boca y lleva el cohete a
##   ~295 m/s; vuela con aletas: con viento cruzado gira la nariz hacia el viento (veleta) y, mientras empuja el motor,
##   se curva HACIA el viento (al revés que una bala);
## - autodestrucción a ~4,5 s (≈ 920 m);
## - espoleta piezoeléctrica de nariz: impacto rasante → no inicia (patina);
## - contrachorro: zona de peligro de ~30 m en un cono de ~70° detrás del tubo; muy grave en los primeros metros.

@export var rocket_id: String = ""
@export var display_name: String = ""
## Lo que hace contra blindaje (ArmorPenetration con kind HEAT) y la explosión de la cabeza (ExplosiveDefinition con
## shaped_charge).
@export var armor: ArmorPenetration
@export var warhead: ExplosiveDefinition
@export_group("Vuelo")
## Velocidad de salida (m/s) y distancia recorrida (m) a la que enciende el motor sostenedor.
@export var muzzle_velocity: float = 115.0
@export var ignition_distance_m: float = 11.0
## Empuje del sostenedor (aceleración, m/s²) y cuánto dura (s). Con `drag_k` dan ~295 m/s al apagarse (~1 s).
@export var thrust_accel: float = 245.0
@export var burn_seconds: float = 0.88
## Resistencia del aire: aceleración = drag_k × |v aire|² (1/m). Con ~9e-4 el cohete llega a ~920 m a los 4,5 s.
@export var drag_k: float = 0.0009
## Cuán rápido la nariz se alinea con el aire relativo (1/s): efecto veleta de las aletas.
@export var weathervane_rate: float = 12.0
## Autodestrucción (s de vuelo).
@export var self_destruct_s: float = 4.5
## Dispersión al salir (semiángulo del cono, grados; reparto uniforme en el disco).
@export var spread_deg: float = 0.3
@export_group("Contrachorro")
## Alcance del contrachorro detrás del tubo (m) y semiángulo del cono (grados).
@export var backblast_range_m: float = 30.0
@export var backblast_half_angle_deg: float = 35.0
## Hasta aquí (m) hiere (perfil «blast», de `backblast_damage` en la boca a 0 en este borde); hasta
## `backblast_knockdown_m` derriba; hasta el alcance, aturde.
@export var backblast_lethal_m: float = 6.0
@export var backblast_damage: float = 140.0
@export var backblast_knockdown_m: float = 12.0
## Una pared más cerca que esto (m) detrás del tirador le devuelve el contrachorro (hay que dejar 2 m).
@export var backblast_wall_m: float = 2.0
