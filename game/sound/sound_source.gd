class_name SoundSource
extends RefCounted

## JUG-251: una cosa del juego que hace (o debería hacer) un sonido: el disparo de un arma, una explosión,
## el motor de un vehículo, el disparo de un cohete… La arma SoundSourceRegistry leyendo las definiciones del
## juego; nadie las escribe a mano. Una ficha (`SoundEventDefinition`) se une a una fuente por su clave
## (`source_ids`, o los viejos `explosive_ids` / `weapon_ids` / `material_ids`).
##
## Claves: `<tipo>:<id>` o `<tipo>:<id>:<parte>`, por ejemplo `explosive:rgd5`, `weapon:m242_25mm`,
## `vehicle:bradley_m3a3:engine`, `rocket:rpg7_pg7v`, `armor_hit:25_apds`.

## Tipos conocidos (un addon puede usar otros).
const KIND_EXPLOSIVE: StringName = &"explosive"
const KIND_WEAPON: StringName = &"weapon"
const KIND_VEHICLE: StringName = &"vehicle"
const KIND_ROCKET: StringName = &"rocket"
const KIND_SMOKE_LAUNCHER: StringName = &"smoke_launcher"
const KIND_ARMOR_HIT: StringName = &"armor_hit"
const KIND_MATERIAL: StringName = &"material"

## Clave única.
var key: String = ""
var kind: StringName = &""
## Id de la definición dueña (`bradley_m3a3`) y su nombre visible («M3A3 Bradley»).
var owner_id: String = ""
var owner_name: String = ""
## Parte («engine») y su nombre («motor»). Vacía si la fuente es la definición entera.
var part: String = ""
var part_name: String = ""
var category: SoundEventDefinition.Category = SoundEventDefinition.Category.EXPLOSIONS
## Subcarpeta de `assets/sound/` donde va su ficha nueva (`vehicles`, `explosions`, `weapons`, `impacts`).
var group: String = "explosions"
## Sonido provisional mientras no tenga grabación (ver SoundService.provisional_definition):
## boom, shot, impact_metal, launch_mortar, launch_cannon, launch_rocket, engine, tracks, roar, smoke_pop.
var provisional: StringName = &"boom"
## Si suena en bucle mientras dura (motor, orugas).
var loop: bool = false
## Cuándo suena, en palabras (para el laboratorio y el validador).
var trigger: String = ""
## Si el juego ya la hace sonar (false: solo listada, todavía sin evento que la dispare).
var wired: bool = true
## Definición del juego de donde sale (ExplosiveDefinition, WeaponDefinition, VehicleDefinition…).
var definition: Resource
## Ruta del `.tres` donde se encontró.
var found_in: String = ""


## Nombre para mostrar: «M3A3 Bradley — motor» o solo el dueño.
func display_name() -> String:
	if part_name.is_empty():
		return owner_name
	return "%s — %s" % [owner_name, part_name]


## Id para la ficha nueva (carpeta y archivo): la clave sin `:`.
func definition_id() -> String:
	var parts := key.split(":", false)
	if parts.size() <= 1:
		return key.validate_filename()
	parts.remove_at(0)
	return "_".join(parts).validate_filename()


## Clave de una explosión, un arma o un material (las uniones viejas de las fichas).
static func explosive_key(explosive_id: String) -> String:
	return "%s:%s" % [KIND_EXPLOSIVE, explosive_id]


static func weapon_key(weapon_id: String) -> String:
	return "%s:%s" % [KIND_WEAPON, weapon_id]


static func material_key(material_id: String) -> String:
	return "%s:%s" % [KIND_MATERIAL, material_id]


static func vehicle_key(vehicle_id: String, vehicle_part: String) -> String:
	return "%s:%s:%s" % [KIND_VEHICLE, vehicle_id, vehicle_part]
