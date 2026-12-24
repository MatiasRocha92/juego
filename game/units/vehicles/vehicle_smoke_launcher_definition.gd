class_name VehicleSmokeLauncherDefinition
extends Resource

## JUG-216: ficha inmutable de los lanzagranadas de humo de un vehículo y de su humo de motor. Solo
## datos; el estado (tubos cargados, reserva, recarga, humo de motor) vive en VehicleSmokeLauncher.
## Para el Bradley: dos M257 de 4 tubos de 66 mm al frente de la torreta y el generador de humo del motor
## (gasóleo inyectado en el escape). Fuentes en docs/tareas/JUG-216.md.
## JUG-219: la granada del Bradley del juego es de fósforo blanco (pedido del usuario; antes decía M76, de
## carga infrarroja): estalla en el aire a unos 30 m y reparte pedazos de fósforo encendido que caen en
## arco dejando estelas blancas y siguen ardiendo y humeando en el suelo. Fuentes en docs/tareas/JUG-219.md.
## Si el rig no trae los tubos, se arman `provisional_tubes` en abanico.

@export var launcher_id: String = ""
@export var display_name: String = ""

@export_group("Granadas")
## Granadas de reserva dentro del vehículo para volver a cargar los tubos.
@export var reserve_grenades: int = 8
## Segundos que tarda la tripulación en volver a cargar todos los tubos (se cargan por fuera).
@export var reload_seconds: float = 45.0
## Separación entre tubos dentro de la salva (s): salen en ondas, de los del centro a los de afuera.
@export var ripple_seconds: float = 0.06
## Velocidad de salida (m/s), elevación del tubo sobre el plano del casco (grados) y espoleta de tiempo (s):
## con 21,6 m/s, 25° y 1,53 s estalla a ~30 m de la torreta y a ~5 m del suelo.
@export var launch_speed: float = 21.6
@export var launch_elevation_deg: float = 25.0
@export var fuse_seconds: float = 1.53
## Sin tubos en el rig: tantos tubos por lado, abiertos de `provisional_inner_deg` a `provisional_outer_deg`.
@export var provisional_tubes_per_side: int = 4
@export var provisional_inner_deg: float = 6.43
@export var provisional_outer_deg: float = 45.0

@export_group("Nube de cada granada")
## Caja de humo espeso de cada granada (SmokeService): ancho a lo largo de la cortina, alto (desde el suelo)
## y espesor hacia afuera (m). Con 8 granadas en 90° (cada 12,9°) a 30 m, 6,7 m entre estallidos: la
## cortina queda pareja (cajas solapadas) de unos 45 m.
@export var cloud_size: Vector3 = Vector3(10.0, 8.0, 7.0)
## Tiempo hasta cubrir (las fuentes dicen 2–6 s), cuánto dura espesa (M76: ~45 s) y cuánto tarda en aclararse.
@export var cloud_grow_seconds: float = 3.0
@export var cloud_seconds: float = 45.0
@export var cloud_fade_seconds: float = 10.0
## Radio de la bocanada del estallido en el humo volumétrico (m).
@export var burst_radius_m: float = 2.6

@export_group("Fósforo blanco")
## JUG-219: la carga es fósforo blanco: pedazos encendidos que salen del estallido, caen y arden en el suelo.
@export var white_phosphorus: bool = false
## Pedazos por granada, rapidez de salida (m/s, sumada a un tercio de la de la granada) y frenado del aire.
@export var wp_pieces: int = 10
@export var wp_speed_min: float = 5.0
@export var wp_speed_max: float = 11.0
@export var wp_drag: float = 0.6
## Segundos que arde un pedazo en el suelo (al azar entre los dos). JUG-221: la ficha del Bradley usa 6–18 s
## (pedazos de pocos gramos de una granada de 66 mm; la cortina de una granada de vehículo dura ~20–40 s).
@export var wp_burn_min_seconds: float = 30.0
@export var wp_burn_max_seconds: float = 80.0
## Pedazos que caen a menos de esto (m) de un foco que ya humea se suman a él (una sola nube de SmokeService
## por foco) y caja de humo espeso de cada foco sin viento (m).
@export var wp_cluster_m: float = 5.0
@export var wp_cloud_size: Vector3 = Vector3(6.0, 4.0, 6.0)

@export_group("Humo de motor")
## Tiene generador de humo del motor (gasóleo inyectado en el escape).
@export var engine_smoke: bool = true
## Tope de uso continuo (s): sin modelo de combustible, el manual de otros vehículos con el mismo sistema
## pide no pasar de 15 minutos seguidos.
@export var engine_smoke_max_seconds: float = 900.0
## Cada cuánto suelta una nube por el escape (s) y la caja de cada una (m) y su duración (s).
@export var engine_smoke_interval: float = 1.0
## Cada cuánto suelta humo al dibujo volumétrico (s): más seguido que las nubes, para una estela continua.
@export var engine_smoke_draw_interval: float = 0.2
@export var engine_smoke_cloud_size: Vector3 = Vector3(7.0, 3.5, 7.0)
@export var engine_smoke_cloud_seconds: float = 40.0
