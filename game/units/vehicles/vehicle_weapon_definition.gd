class_name VehicleWeaponDefinition
extends Resource

## Ficha inmutable del arma principal de un vehículo (JUG-214, D452). Para el M242 Bushmaster de
## 25 mm: cadencias seleccionables (tiro a tiro, 100 y 200 por minuto), proyectil HEI-T de ~0,18 kg a
## ~1100 m/s con trazador, retroceso corto sobre amortiguadores y vainas de latón de 137 mm que salen
## hacia adelante por el mantelete. Unidades SI.

@export var weapon_id: String = ""
@export var display_name: String = ""

@export_group("Fuego")
## Cadencias seleccionables (disparos por minuto); 0 = tiro a tiro.
@export var fire_modes_rpm: PackedFloat32Array = PackedFloat32Array([0.0, 100.0, 200.0])
@export var fire_mode_names: PackedStringArray = PackedStringArray(["tiro a tiro", "baja (100/min)", "alta (200/min)"])
## Dispersión (mrad, desvío típico).
@export var dispersion_mrad: float = 0.6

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


## Cuadros de física entre dos disparos en el modo `mode` (0: tiro a tiro).
func interval_ticks(mode: int) -> int:
	var rpm := fire_modes_rpm[clampi(mode, 0, fire_modes_rpm.size() - 1)]
	return 0 if rpm <= 0.0 else maxi(1, roundi(60.0 * 60.0 / rpm))


## Impulso de retroceso de un disparo (N·s).
func recoil_impulse() -> float:
	return projectile_mass_kg * muzzle_velocity * gas_impulse_factor
