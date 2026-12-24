class_name WeaponDefinition
extends Resource

## Definición inmutable de un arma; la comparten todos los soldados que la usan.
## El estado por soldado (munición, recarga) vive en WeaponComponent.
## Valores de juego provisionales, no datos de un arma real.

@export var weapon_id: String = ""
@export var damage: float = 34.0
## JUG-053 (D237): daño de cada bala en el tronco, al azar entre estos valores: con 100 de salud,
## de 2 a 4 balas lo dejan abatido.
@export var torso_damage_min: float = 26.0
@export var torso_damage_max: float = 60.0
@export var max_range: float = 60.0
@export var rounds_per_minute: float = 300.0
@export var magazine_size: int = 30
@export var starting_reserve: int = 90
## Reserva infinita (D106, decisión del usuario por ahora): recargar no gasta reserva; el
## cargador y las recargas siguen igual.
@export var infinite_reserve: bool = true
@export var reload_seconds: float = 2.5
## Semiángulo del cono de dispersión, en grados.
@export var spread_degrees: float = 1.5
## D176: balanceo por desplazamiento horizontal real. A 1,6 m/s conserva el ×2,5
## histórico de D116. La memoria baja a reference_speed / settle_seconds por segundo.
@export var motion_reference_speed: float = 1.6
@export var motion_spread_gain: float = 1.5
@export var motion_settle_seconds: float = 0.5
## D177: topes físicos por guardia. La orden puede pedir un paso menor.
@export var low_carry_speed: float = 6.0
@export var high_carry_speed: float = 1.6
## D211 (JUG-030): encarado se trota apuntando (Locomotion.TACTICAL_SPEED); disparar en marcha
## sigue bajando a FireControl.WALK_FIRE_SPEED.
@export var aim_carry_speed: float = 2.5
@export var slung_carry_speed: float = 6.0
## Envolventes por modelo/postura en RifleEnvelope; este tope sigue siendo de gameplay.
@export var compressed_carry_speed: float = 1.4
## JUG-032 (F2-4): recargando en marcha se anda (las dos manos en el cargador); esprintando
## no se recarga (WeaponComponent espera a que afloje).
@export var reload_carry_speed: float = 1.6
## JUG-018 (D193): retroceso. Cada disparo suma recoil_per_shot (por el factor de postura) al
## exceso de dispersión, hasta recoil_max; se recupera recoil_recovery_per_second. La dispersión
## se multiplica por 1 + exceso.
@export var recoil_per_shot: float = 0.25
@export var recoil_max: float = 0.6
@export var recoil_recovery_per_second: float = 1.0
## JUG-068 (D252): gran calibre: una bala en un miembro lo arranca con esta probabilidad
## (LimbLoss.bullet_zone). Fusil: 0; 12,7–14,5 mm: 0,25; cañón de 20–30 mm: 0,5.
@export var limb_amputation_chance: float = 0.0


func shot_interval_ticks() -> int:
	return maxi(1, roundi(60.0 * SimulationClock.TICKS_PER_SECOND / rounds_per_minute))


func reload_ticks() -> int:
	return roundi(reload_seconds * SimulationClock.TICKS_PER_SECOND)
