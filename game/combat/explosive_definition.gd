class_name ExplosiveDefinition
extends Resource

## Lo que hace una carga al explotar (RTS-025, D128). Inmutable y compartida: el estado de cada
## explosión vive en ExplosionReport. Valores de juego, no balísticos.

@export var explosive_id: String = ""
## Con línea directa al pecho, dentro de este radio la onda hace `blast_damage` (perfil «blast»).
@export var lethal_radius: float = 2.0
@export var blast_damage: float = 150.0
## Rayos de metralla, repartidos por igual en todas direcciones.
@export var fragment_count: int = 400
@export var fragment_range: float = 25.0
@export var fragment_damage: float = 30.0
## Presión de supresión en el centro; baja hasta 0 en `suppression_radius`.
@export var suppression_radius: float = 20.0
@export var suppression_pressure: float = 0.6

## JUG-066 (D250, M4-H): derribo y aturdimiento por la onda. Con línea directa al pecho cuenta la
## distancia real; detrás de algo que la tapa, ExplosionService.COVERED_BLAST_FACTOR veces; tumbado,
## el derribo llega a ExplosionService.PRONE_KNOCKDOWN_FACTOR del radio. Fuera del radio letal:
## - hasta `knockdown_radius`: lo derriba, lo empuja de `push_near` (en el radio letal) a `push_far`
##   (en el borde), suelta el fusil con `drop_weapon_chance` y, una vez de pie con el fusil, sigue
##   aturdido de `knockdown_seconds.x` a `.y` segundos;
## - hasta `stagger_radius`: no cae; aturdido de `stagger_seconds.x` a `.y` segundos.
@export var knockdown_radius: float = 0.0
@export var stagger_radius: float = 0.0
@export var push_near: float = 1.0
@export var push_far: float = 0.5
@export var knockdown_seconds: Vector2 = Vector2(8.0, 4.0)
@export var stagger_seconds: Vector2 = Vector2(4.0, 2.0)
@export var drop_weapon_chance: float = 0.7
## JUG-066: amputación, solo a quien alcanza la onda (dentro del radio letal). A menos de
## `contact_radius`, `contact_amputation_chance` de perder el miembro más cercano (la parte grande,
## media pierna o antebrazo, con `contact_major_share`); más lejos, `near_distal_chance` de perder
## el pie o la mano y `near_major_chance` la parte grande.
@export var contact_radius: float = 1.0
@export var contact_amputation_chance: float = 0.6
@export var contact_major_share: float = 0.7
@export var near_distal_chance: float = 0.15
@export var near_major_chance: float = 0.05
## JUG-068 (D252): destrozo (mortero, artillería). A quien alcanza la onda a menos de
## `devastation_radius` le arranca de `devastation_limbs.x` a `.y` miembros a la vez (los más
## cercanos primero), de cada uno la parte pequeña, grande o entera (desde el muslo o el hombro)
## con `devastation_part_shares`, y le destroza la cara y el tronco con sus probabilidades
## (LimbLoss.devastation_zones). Fuera de ese radio y dentro del letal, la amputación de siempre.
## 0: sin destrozo (granadas).
@export var devastation_radius: float = 0.0
@export var devastation_limbs: Vector2i = Vector2i(2, 4)
@export var devastation_part_shares: Vector3 = Vector3(0.15, 0.35, 0.5)
@export var devastation_face_chance: float = 0.5
@export var devastation_torso_chance: float = 0.6

## JUG-315 (D629): hongo de fuego y humo negro que queda tras el destello, como parte del tamaño que le toca por su carga
## visual (1: artillería). 0: solo destello.
@export var fire_mushroom: float = 0.0

## JUG-105 (D295, F8-7): cráter que deja en el terreno de un mapa (CraterService, TerrainCrater):
## cuenco de `crater_radius` m que baja `crater_depth` m en el centro, con borde levantado. 0: sin
## cráter. Valores de juego aproximados a los reales (suelo blando), a ajustar en el laboratorio.
@export var crater_radius: float = 0.0
@export var crater_depth: float = 0.0
## F8-1 (D296, doc 17 §3.4): carga en kilos de TNT equivalente, para romper estructuras con la
## distancia escalada Z = R / W^(1/3) (StructureMaterial.blast_z). 0: no rompe estructuras.
@export var charge_kg: float = 0.0
## JUG-126 (D320): solo aspecto (nada de daño ni cráter). Kilos con que se dibuja la explosión (tamaño de
## la bola, los chorros, el humo y el polvo); 0: los de `charge_kg`.
@export var visual_charge_kg: float = 0.0
## JUG-126: cuánto más ancha que alta se dibuja (1: normal). Abre los chorros hacia los lados sin
## lanzarlos más alto, y ensancha la bola y el anillo de polvo.
@export var visual_spread: float = 1.0
## JUG-107: si rompe edificios. Las granadas no (solo dejan la marca de quemado).
@export var breaks_structures: bool = true

## JUG-230: carga hueca (cabeza de RPG). Su chorro lo resuelve VehicleDamageModel en el punto del impacto; la onda de
## la explosión no abre además un agujero por contacto en el vehículo (sí rompe piezas externas y hiere afuera).
@export var shaped_charge: bool = false

## JUG-287: solo aspecto. Explosión de misil (MissileBurst): fuego, chispas y humo oscuro en vez de tierra lanzada; lo que
## sale sigue la inercia del misil.
@export var missile_blast: bool = false
## JUG-313: proyectil HE de cañón automático o lanzagranadas de vehículo: en vez de la explosión de tierra se ven el
## fogonazo y las chispas (HeBurstFx, los pone quien dispara), tierra que salta y un humo chico.
@export var shell_burst: bool = false

## JUG-262: espoleta de proximidad (estallido en el aire): a cuántos metros sobre el suelo revienta. 0: al tocar.
## En el aire no hay cráter (CraterService deja una marca de esquirlas en el suelo) y la metralla sale sobre todo
## hacia abajo (AIRBURST_DOWN_SHARE): la trinchera sin techo no protege.
@export var airburst_height_m: float = 0.0

## JUG-260: solo dibujo. Ángulo de caída (grados bajo el horizonte) y rapidez de llegada (m/s) del proyectil de fuego
## indirecto, para verlo caer en las últimas décimas (IncomingShellView) y orientar la explosión. 0: según el tipo.
@export var descent_degrees: float = 0.0
@export var arrival_speed_mps: float = 0.0
## Largo (m) del proyectil que se ve caer.
@export var shell_length_m: float = 0.0

## JUG-195 (D416): fuego indirecto (mortero, artillería, lanzacohetes). Es simulación: con tiempo de
## vuelo la explosión ocurre `flight_time_s` s de simulación después del disparo (IndirectFireService).
enum LaunchKind {
	## Sin lanzador: granadas y minas, explotan donde y cuando se las pide.
	NONE,
	MORTAR,
	GUN,
	ROCKET,
}
@export_group("Fuego indirecto")
@export var launch_kind: LaunchKind = LaunchKind.NONE
## Segundos de simulación entre el disparo y la explosión. 0: explota al instante.
@export var flight_time_s: float = 0.0
## A qué distancia del blanco está la pieza que dispara (m). Solo para el disparo lejano que se oye.
@export var battery_distance_m: float = 0.0
## Cuántos proyectiles por disparo (una andanada de Grad), cada cuánto salen (s) y cuánto se
## dispersan alrededor del blanco (m).
@export_range(1, 40) var salvo_count: int = 1
@export var salvo_interval_s: float = 0.0
@export var salvo_spread_m: float = 0.0


## JUG-126: kilos para el aspecto de la explosión.
func visual_kg() -> float:
	return visual_charge_kg if visual_charge_kg > 0.0 else charge_kg


## JUG-260: ángulo de caída (grados): el exportado, o el típico del lanzador (mortero empinado, cohete más tendido).
func descent_deg() -> float:
	if descent_degrees > 0.0:
		return descent_degrees
	match launch_kind:
		LaunchKind.MORTAR:
			return 70.0
		LaunchKind.ROCKET:
			return 40.0
		_:
			return 55.0


## JUG-260: rapidez de llegada (m/s): la exportada, o la típica del lanzador.
func arrival_speed() -> float:
	if arrival_speed_mps > 0.0:
		return arrival_speed_mps
	match launch_kind:
		LaunchKind.MORTAR:
			return 220.0
		LaunchKind.ROCKET:
			return 300.0
		_:
			return 320.0


## JUG-260: largo del proyectil que se ve caer (m): el exportado, o uno según la carga.
func shell_length() -> float:
	if shell_length_m > 0.0:
		return shell_length_m
	return clampf(0.35 + 0.08 * charge_kg, 0.4, 2.8)


## JUG-262: revienta en el aire (espoleta de proximidad).
func is_airburst() -> bool:
	return airburst_height_m > 0.0
