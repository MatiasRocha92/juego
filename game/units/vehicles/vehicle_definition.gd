class_name VehicleDefinition
extends Resource

## Ficha inmutable de un vehículo con oruga (JUG-211, D449). Solo datos: el estado de cada vehículo
## vive en VehicleState. Unidades SI; los ángulos que pidió el usuario van en grados.
## El tren de rodaje provisional (medidas) se usa mientras no haya `rig.json` ni modelo con nodos
## nombrados (VehicleRig). Ejes del vehículo: +X derecha, +Y arriba, −Z adelante; el origen está en
## el plano del piso del casco, en el centro.

@export var vehicle_id: String = ""
@export var display_name: String = ""

@export_group("Masa y motor")
@export var mass_kg: float = 30000.0
@export var engine_power_kw: float = 447.0
## Velocidad máxima por ruta y por campo (km/h). `VehicleState.on_road` elige cuál.
@export var max_speed_road_kmh: float = 61.0
@export var max_speed_field_kmh: float = 45.0
@export var max_speed_reverse_kmh: float = 15.0
## Velocidad de cada oruga (en sentidos opuestos) al girar en el lugar (km/h).
@export var pivot_track_speed_kmh: float = 9.0
## Adherencia longitudinal de la oruga (fuerza máxima = coef × carga) y lateral (resiste el derrape).
@export var track_grip: float = 0.8
@export var lateral_grip: float = 0.55
## Resistencia a la rodadura (fracción del peso) y la de una rueda sin cinta (oruga cortada).
@export var rolling_resistance: float = 0.03
@export var bare_wheel_resistance: float = 0.12
## JUG-256: con la oruga cortada las ruedas de ese lado se clavan en el suelo (sin cinta, con los eslabones debajo):
## frenan hasta `broken_track_anchor` × carga, así el vehículo gira sobre ese lado en vez de avanzar; y ese lado baja
## el grosor de la cinta más `broken_track_sink` (m), así queda un poco inclinado.
@export var broken_track_anchor: float = 0.75
@export var broken_track_sink: float = 0.05
## Ganancia del control de velocidad de cada oruga (1/s): cuánto empuja para llegar a la velocidad pedida.
@export var track_speed_gain: float = 2.5
## Aceleración máxima pedida (m/s²; el Bradley hace 0–48 km/h en unos 9–10 s), frenado a fondo
## (~0,5 g) y desaceleración al soltar el acelerador (freno motor y rodadura).
@export var max_acceleration: float = 1.5
@export var max_braking: float = 5.0
@export var coast_deceleration: float = 1.2
## Cuánto puede cambiar la aceleración por segundo (m/s³): la fuerza sube de a poco.
@export var max_jerk: float = 6.0
@export_group("Árboles")
## JUG-280: árboles que voltea y aplasta: radio del tronco al pie y alto máximos (m). Radio 0: ninguno (vehículos sin blindaje).
@export var push_tree_radius: float = 0.0
@export var push_tree_height: float = 10.5
@export_group("Giro en marcha")
## JUG-215: andando, el giro (steer) pide una velocidad de giro del casco, no una diferencia fija de
## orugas: a baja velocidad hasta `max_turn_rate_deg`; más rápido, la que da `max_lateral_accel_g`
## (ω = a / v: el radio crece con la velocidad). Parado sigue girando en el lugar (pivot_track_speed_kmh).
@export var max_turn_rate_deg: float = 30.0
@export var max_lateral_accel_g: float = 0.4
## JUG-291: vehículo de ruedas (rig con `wheeled`): radio de giro mínimo (m; 0: oruga, gira en el lugar) y lo que tarda el
## volante (grados por segundo de la primera rueda).
@export var min_turn_radius: float = 0.0
@export var wheel_steer_rate_deg: float = 30.0
## Velocidad que se pierde con el giro a fondo (fracción): la potencia que consume el giro.
@export_range(0.0, 0.6) var turn_speed_loss: float = 0.15
## Fracción de la potencia que frena la oruga interna que la transmisión pasa a la externa
## (dirección regenerativa de la HMPT-500); 0: cada oruga con la mitad del motor.
@export_range(0.0, 1.0) var steer_regen_efficiency: float = 0.85
## Centro de masa en el sistema del casco (m).
@export var center_of_mass: Vector3 = Vector3(0.0, 0.55, 0.0)
## Inercia (kg·m²) alrededor de X (cabeceo), Y (giro) y Z (balanceo); cero: la calcula Jolt con las
## cajas de choque. Para el Bradley, caja sólida de 6,5 × 3,4 × 2,5 m y 30 t.
@export var inertia: Vector3 = Vector3.ZERO

@export_group("Torreta y cañón")
@export var turret_yaw_speed_deg: float = 45.0
## Límites de elevación del cañón (grados). El Bradley real va de unos −9 a +59; el usuario pidió −20…+65.
@export var gun_min_elevation_deg: float = -20.0
@export var gun_max_elevation_deg: float = 65.0
@export var gun_elevation_speed_deg: float = 30.0
## Con estabilización, el cañón sigue apuntando al mismo punto del mundo aunque el casco se mueva.
@export var stabilized: bool = true

## JUG-299: la mira del artillero, respecto del muñón del cañón (gira con la torreta), e idioma de sus rótulos.
@export var sight_offset: Vector3 = Vector3(0.0, 0.45, 0.0)
@export_enum("en", "ru") var sight_language: String = "en"

## Arma principal (JUG-214); null: sin arma.
@export var main_gun: VehicleWeaponDefinition
## JUG-291: ametralladora coaxial (el rig trae `coax_muzzle_local`); null: no tiene.
@export var coax_gun: VehicleWeaponDefinition
## JUG-295: lanzagranadas automático de la torreta (el rig trae `grenade_launcher`); null: no tiene.
@export var grenade_launcher: VehicleWeaponDefinition
## JUG-216: lanzagranadas de humo y humo de motor; null: no tiene.
@export var smoke_launcher: VehicleSmokeLauncherDefinition
## JUG-286: misiles (TOW); null: no tiene.
@export var missile: MissileDefinition

@export_group("Rampa y tropas")
## JUG-225: pasajeros que lleva (asientos del compartimento en el rig). Solo dato: los soldados todavía no
## suben.
@export var passenger_capacity: int = 0
## JUG-298: sirve para la evacuación médica (VehicleMedevac) y cuántas curas lleva su botiquín.
@export var medical_evacuation: bool = false
@export var medical_kits: int = 0
## Segundos de la rampa trasera hidráulica para bajar (cerrada → apoyada) y para subir (sin dato
## publicado: estimación, ver JUG-225).
@export var ramp_lower_seconds: float = 6.0
@export var ramp_raise_seconds: float = 8.0
## Velocidad máxima con la rampa sin cerrar (km/h): al pedir marcha la rampa sube sola y mientras
## tanto el vehículo va al paso.
@export var ramp_max_speed_kmh: float = 5.0

@export_group("Daño y reparación")
## JUG-226: segundos sin nadie capaz en el puesto de conductor o artillero hasta que otro lo toma.
@export var crew_swap_seconds: float = 8.0
## JUG-226: reparar en el campo una oruga cortada (s). Manual de campo: 2 soldados, ~25 min para volver a
## montar una oruga salida. Decisión del usuario (D476): los minutos reales pasan a segundos de juego.
@export var track_repair_seconds: float = 25.0
## JUG-226: oruga dañada sin cortar: esto por la parte de integridad que falta (cambiar zapatas dañadas).
@export var track_patch_seconds: float = 10.0
## JUG-226: el aro de la torreta solo en un taller (s; ~30 min estimados pasados a segundos, D476).
@export var ring_repair_seconds: float = 30.0
## JUG-226: explosión de la munición explosiva si estalla durante la deflagración (null: no estalla).
@export var cookoff_explosive: ExplosiveDefinition

@export_group("Suspensión")
## Por rueda de rodaje: rigidez (N/m), amortiguación (N·s/m) y recorrido hacia arriba desde la caída máxima (m).
@export var spring_stiffness: float = 205000.0
@export var spring_damping: float = 17000.0
@export var suspension_travel: float = 0.30
## Compresión con el vehículo quieto en llano (m): define dónde está la rueda en reposo.
@export var static_compression: float = 0.12
## Tope de fin de recorrido: rigidez multiplicada por esto pasado el recorrido.
@export var bump_stop_factor: float = 8.0
## Barra antibalanceo entre cada rueda y su par del otro lado (N/m de diferencia de compresión).
@export var anti_roll_stiffness: float = 60000.0
## Parte del momento de tracción y frenado que toman la oruga y los brazos de la suspensión (no los
## resortes): la fuerza entra al casco a esa fracción de la altura del centro de masa (0: en el suelo).
@export_range(0.0, 1.0) var anti_pitch: float = 0.55
## Igual para el agarre lateral (balanceo en las curvas).
@export_range(0.0, 1.0) var anti_roll_lateral: float = 0.3

@export_group("Oruga")
@export var track_pitch: float = 0.152
@export var track_width: float = 0.53
@export var track_thickness: float = 0.06
@export var link_mass_kg: float = 30.0
## Caída de la cinta entre rodillos de retorno, como fracción del largo del tramo.
@export var track_sag_ratio: float = 0.035
@export var track_integrity: float = 100.0
## Daño por onda: distancia escalada Z = R / W^(1/3) (m/kg^(1/3)) con daño completo y sin daño.
@export var track_full_damage_scaled: float = 0.5
@export var track_no_damage_scaled: float = 1.6
@export var track_blast_damage: float = 150.0
## Si el casco tapa la línea entre la explosión y la oruga, el daño se multiplica por esto.
@export var hull_shadow_factor: float = 0.35

@export_group("Tren de rodaje provisional")
## Medidas aproximadas (m), usadas si no hay `rig.json` ni modelo con nodos nombrados.
@export var hull_length: float = 6.55
@export var hull_width: float = 3.6
@export var hull_height: float = 1.55
@export var ground_clearance: float = 0.46
## Ancho del casco bajo entre las orugas.
@export var lower_hull_width: float = 2.3
## Altura del techo de la oruga sobre el piso del casco (el casco alto empieza encima).
@export var upper_hull_floor: float = 0.62
@export var turret_size: Vector3 = Vector3(2.0, 0.75, 2.6)
@export var turret_offset_z: float = 0.25
## Muñón del cañón respecto del aro de la torreta y largo del caño.
@export var gun_pivot: Vector3 = Vector3(0.0, 0.42, -1.05)
@export var gun_length: float = 2.6
@export var road_wheel_count: int = 6
@export var road_wheel_radius: float = 0.305
@export var road_wheel_first_z: float = -1.95
@export var road_wheel_spacing: float = 0.78
@export var sprocket_radius: float = 0.33
## Piñón adelante y rueda tensora atrás: (z, y) del centro.
@export var sprocket_center: Vector2 = Vector2(-2.85, 0.15)
@export var idler_radius: float = 0.30
@export var idler_center: Vector2 = Vector2(2.8, -0.02)
@export var return_roller_radius: float = 0.11
@export var return_roller_y: float = 0.33
@export var return_roller_z: PackedFloat32Array = PackedFloat32Array([-1.3, 0.0, 1.3])

@export_group("Modelo")
## Escena del modelo (glb) y su `rig.json`; vacío: geometría provisional.
@export_file("*.glb", "*.tscn") var model_path: String = ""
@export_file("*.json") var rig_path: String = ""
@export_file("*.glb", "*.tscn") var link_model_path: String = ""
## JUG-336: blindaje añadido que se cuelga del modelo (VehicleArmorKit); vacío: sin él.
@export_file("*.glb", "*.tscn") var armor_kit_path: String = ""


func max_speed_mps(on_road: bool) -> float:
	return (max_speed_road_kmh if on_road else max_speed_field_kmh) / 3.6


## Velocidad de giro máxima del casco andando a `speed` m/s (rad/s): la menor entre la tasa máxima y la
## que deja la aceleración lateral en `max_lateral_accel_g`.
func max_yaw_rate(speed: float) -> float:
	var rate := deg_to_rad(max_turn_rate_deg)
	var speed_abs := absf(speed)
	# JUG-291: con ruedas el giro sale de la marcha (quieto no gira): la tasa que da el radio mínimo.
	if min_turn_radius > 0.0:
		speed_abs = maxf(speed_abs, 1.0)
		return minf(speed_abs / min_turn_radius, max_lateral_accel_g * 9.81 / speed_abs)
	if speed_abs < 0.01:
		return rate
	return minf(rate, max_lateral_accel_g * 9.81 / speed_abs)


func track_center_x() -> float:
	return hull_width * 0.5 - track_width * 0.5


## Radio con el que la rueda de rodaje apoya: el suyo más el grosor de la cinta.
func contact_radius() -> float:
	return road_wheel_radius + track_thickness
