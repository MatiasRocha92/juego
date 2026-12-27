class_name VehicleWeaponDefinition
extends Resource

## Ficha inmutable del arma principal de un vehículo (JUG-214, D452). Para el M242 Bushmaster de
## 25 mm: cadencias seleccionables (tiro a tiro, 100 y 200 por minuto), proyectil HEI-T de ~0,18 kg a
## ~1100 m/s con trazador, retroceso corto sobre amortiguadores y vainas de latón de 137 mm que salen
## hacia adelante por el mantelete. Unidades SI.

@export var weapon_id: String = ""
@export var display_name: String = ""
## JUG-298: lo que dice la tecla de arma del HUD (vacío: `display_name`).
@export var short_name: String = ""
## JUG-299: rótulo en la mira y en las teclas del monitor (HE, ОФ, ПКТ…; vacío: `short_name`).
@export var sight_label: String = ""

@export_group("Fuego")
## Cadencias seleccionables (disparos por minuto); 0 = tiro a tiro.
@export var fire_modes_rpm: PackedFloat32Array = PackedFloat32Array([0.0, 100.0, 200.0])
@export var fire_mode_names: PackedStringArray = PackedStringArray(["tiro a tiro", "baja (100/min)", "alta (200/min)"])
## Dispersión (mrad, desvío típico).
@export var dispersion_mrad: float = 0.6
## JUG-291: disparos de una ráfaga del artillero en cada cadencia (vacío: los de VehicleGunner).
@export var burst_shots: PackedInt32Array = PackedInt32Array()
## Tamaño del fogonazo (1: cañón de 25 mm).
@export var flash_scale: float = 1.0
## JUG-291: munición por cinta y de reserva (sin contar la cinta puesta), y segundos de cambiarla. Cinta 0: sin límite.
@export var belt_rounds: int = 0
@export var reserve_rounds: int = 0
@export var reload_seconds: float = 8.0

## JUG-292: otra munición del mismo cañón. Se cuenta aparte; null: no hay más. JUG-300: encadenadas, las que haga falta.
@export var second_feed: VehicleWeaponDefinition

@export_group("Montaje propio")
## JUG-295: arma con su propia elevación (lanzagranadas de la torreta): límites (grados) y velocidad (grados/s).
@export var mount_elevation_deg: Vector2 = Vector2(-5.0, 45.0)
@export var mount_speed_deg: float = 30.0

@export_group("Daño a soldados sin explosivo")
## JUG-291: bala maciza (sin `impact_explosive`): daño a quien toca, a quien toca tras una pared fina (fracción) y
## probabilidad de arrancar el miembro. 0: no hace daño directo.
@export var person_damage: float = 0.0
@export_range(0.0, 1.0) var limb_loss_chance: float = 0.0
## Humo volumétrico en la boca con cada disparo (cañón; no en ametralladoras, que tiran 10 por segundo).
@export var muzzle_smoke: bool = true
## Balas entre trazadoras (1: todas se ven).
@export var tracer_every: int = 1

@export_group("Proyectil")
@export var muzzle_velocity: float = 1100.0
@export var projectile_mass_kg: float = 0.18
## Los gases suman impulso al del proyectil (factor sobre masa × velocidad).
@export var gas_impulse_factor: float = 1.35
## Explosivo del impacto (alto explosivo pequeño); null: sin explosión.
@export var impact_explosive: ExplosiveDefinition
## Vuelo máximo (s) y tiempo que se ve el trazador (s).
@export var max_flight_seconds: float = 6.0
@export var tracer_seconds: float = 3.5
## Ficha de arma que usa el sonido de disparo (ShotSounds busca por `weapon_id`).
@export var sound_weapon: WeaponDefinition
## JUG-226: ficha contra blindaje del proyectil (null: la de su weapon_id en ArmorPenetration.for_weapon).
@export var armor_profile: ArmorPenetration

@export_group("Retroceso")
## Recorrido del caño hacia atrás (m) y tiempo en que vuelve (~95 %, s).
@export var recoil_travel: float = 0.025
@export var recoil_return_seconds: float = 0.08
## Sacudida de cámara por disparo (m).
@export var camera_shake: float = 0.03
## JUG-300: cuánto altera la imagen de la mira cada disparo (1: cañón de 25–30 mm; 0: nada).
@export_range(0.0, 1.5) var sight_shock: float = 1.0

@export_group("Vainas")
@export var case_mass_kg: float = 0.25
@export var case_length: float = 0.137
@export var case_diameter: float = 0.037
## Punto de expulsión y dirección en el sistema del cañón (−Z adelante), si el rig no los trae:
## por arriba del muñón, a la izquierda del caño, en el frente del mantelete.
@export var case_eject_offset: Vector3 = Vector3(-0.08, 0.05, -0.22)
@export var case_eject_direction: Vector3 = Vector3(-0.45, 0.45, -0.77)
@export var case_eject_speed: float = 4.0
## Giro inicial de la vaina (rad/s).
@export var case_spin: float = 25.0
@export_file("*.glb", "*.tscn") var case_model_path: String = ""


## JUG-300: esta munición y las que siguen encadenadas en `second_feed`.
func all_feeds() -> Array[VehicleWeaponDefinition]:
	var list: Array[VehicleWeaponDefinition] = []
	var next := self
	while next != null and not list.has(next):
		list.append(next)
		next = next.second_feed
	return list


## JUG-291: disparos de una ráfaga en la cadencia `mode` (`fallback` si la ficha no dice).
func burst_for(mode: int, fallback: int) -> int:
	return burst_shots[mode] if mode >= 0 and mode < burst_shots.size() else fallback


## Cuadros de física entre dos disparos en el modo `mode` (0: tiro a tiro).
func interval_ticks(mode: int) -> int:
	var rpm := fire_modes_rpm[clampi(mode, 0, fire_modes_rpm.size() - 1)]
	return 0 if rpm <= 0.0 else maxi(1, roundi(60.0 * 60.0 / rpm))


## Impulso de retroceso de un disparo (N·s).
func recoil_impulse() -> float:
	return projectile_mass_kg * muzzle_velocity * gas_impulse_factor
