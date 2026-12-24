class_name DoorBreaching
extends Node

## JUG-037 (F4-2, D220): las puertas cerradas se tumban de una patada. Cada paso físico mira la
## ruta que le queda a cada soldado en marcha (la del navmesh, que pasa por el marco porque la
## hoja no se hornea):
## - si a menos de KICK_REACH la corta una puerta cerrada, la reserva, se para (`door_hold`) y
##   a los KICK_SECONDS la tumba (`Building.break_door`): se oye hasta KICK_HEARING_RANGE;
## - si la puerta ya la reservó otro, espera desde WAIT_REACH hasta que caiga;
## - la reserva se libera si cambia de ruta, se para, deja de estar capaz o la puerta cae.
## Una patada basta. Quien espera conserva la orden y no cuenta como atascado.

signal door_breached(building: Building, portal_id: String, kicker_id: String)

## Distancia por la ruta hasta la puerta a la que se para y da la patada (m): el cuerpo (0,35 m)
## y la pierna.
const KICK_REACH: float = 0.8
## Desde dónde espera un compañero a que otro la tumbe (m).
const WAIT_REACH: float = 2.5
## Cuánto mira la ruta por delante (m).
const LOOKAHEAD: float = 3.0
const KICK_SECONDS: float = 0.8
const KICK_HEARING_RANGE: float = 40.0

var _units: Array[Soldier] = []
var _buildings: Array[Building] = []
var _clock: SimulationClock
var _hearing: HearingService
## Clave de la puerta ("building_id/portal_id") → entity_id de quien la patea.
var _reservations: Dictionary = {}
## entity_id → tick en que tumba la puerta que reservó.
var _kick_ticks: Dictionary = {}


func setup(units: Array[Soldier], buildings: Array[Building], clock: SimulationClock, hearing: HearingService) -> void:
	_units = units
	_buildings = buildings
	_clock = clock
	_hearing = hearing


## Quién patea esa puerta ahora ("" si nadie).
func kicker_of(building: Building, portal_id: String) -> String:
	return _reservations.get(_key(building, portal_id), "")


func is_kicking(soldier: Soldier) -> bool:
	return _kick_ticks.has(soldier.entity_id)


func _physics_process(_delta: float) -> void:
	if _clock == null:
		return
	for soldier in _units:
		if not is_instance_valid(soldier):
			continue
		var ahead := _door_ahead(soldier)
		var key := "" if ahead.is_empty() else _key(ahead["building"], ahead["portal_id"])
		_release_other_than(soldier, key)
		if ahead.is_empty() or ahead["distance"] > WAIT_REACH:
			soldier.door_hold = false
			continue
		var owner: String = _reservations.get(key, "")
		if owner.is_empty() and ahead["distance"] <= KICK_REACH:
			owner = soldier.entity_id
			_reservations[key] = owner
			_kick_ticks[owner] = _clock.tick + roundi(KICK_SECONDS * SimulationClock.TICKS_PER_SECOND)
		if owner.is_empty():
			# Nadie la patea aún y no ha llegado: sigue andando hasta ella.
			soldier.door_hold = false
			continue
		soldier.door_hold = true
		if owner == soldier.entity_id and _clock.tick >= _kick_ticks[owner]:
			var building: Building = ahead["building"]
			building.break_door(ahead["portal_id"], ahead["direction"])
			_hearing.hear_noise(soldier, building.portal_center(ahead["portal_id"]), KICK_HEARING_RANGE)
			_reservations.erase(key)
			_kick_ticks.erase(owner)
			soldier.door_hold = false
			door_breached.emit(building, ahead["portal_id"], soldier.entity_id)


## La primera puerta cerrada de la ruta que le queda, a menos de LOOKAHEAD: {building,
## portal_id, distance (por la ruta), direction (del tramo que la corta)}; {} si ninguna o si no
## puede andar.
func _door_ahead(soldier: Soldier) -> Dictionary:
	var locomotion := soldier.locomotion
	if not locomotion.is_moving or not soldier.is_capable():
		return {}
	var path := locomotion.agent.get_current_navigation_path()
	var index := locomotion.agent.get_current_navigation_path_index()
	var from := soldier.global_position
	var travelled := 0.0
	for i in range(index, path.size()):
		var to := path[i]
		var length := GroundMath.flat_distance(from, to)
		for building in _buildings:
			var hit := building.closed_door_on(from, to)
			if not hit.is_empty():
				return {"building": building, "portal_id": hit["portal_id"], "distance": travelled + length * hit["fraction"],
					"direction": GroundMath.flat(to - from).normalized()}
		travelled += length
		if travelled > LOOKAHEAD:
			break
		from = to
	return {}


## Suelta la puerta que tenía reservada si ya no es la que tiene delante.
func _release_other_than(soldier: Soldier, key: String) -> void:
	if not _kick_ticks.has(soldier.entity_id):
		return
	for reserved: String in _reservations.keys():
		if _reservations[reserved] == soldier.entity_id and reserved != key:
			_reservations.erase(reserved)
			_kick_ticks.erase(soldier.entity_id)


func _key(building: Building, portal_id: String) -> String:
	return building.building_id + "/" + portal_id
