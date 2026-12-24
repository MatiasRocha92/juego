class_name ThreatMemory
extends RefCounted

## Memoria de amenazas de un soldado. La escriben PerceptionService (lo visto, con el ID del
## enemigo), HearingService (zonas oídas, D093) y SignalService (zonas señaladas por un
## compañero, D094). Las zonas no tienen identidad. La leen la IA y la interfaz.
## Nunca contiene la posición actual de un enemigo que no se ve.
## Último contacto (D099): dónde fue lo último visto, oído o señalado. Dura más que los
## registros; lo usa ContactSearch, que es también quien lo borra al revisar el punto.

const FORGET_SECONDS: float = 10.0
## Confianza de una zona al recibirse (lo visto empieza en 1).
const HEARD_CONFIDENCE: float = 0.5
const SIGNALED_CONFIDENCE: float = 0.6
const ZONE_KEY_PREFIX: String = "zona-"
const CONTACT_SECONDS: float = 90.0

var _records: Dictionary = {}
var _zone_serial: int = 0
var last_contact_position: Vector3 = Vector3.ZERO
## -1 sin contacto.
var last_contact_tick: int = -1


func observe(entity_id: String, position: Vector3, tick: int) -> void:
	var record: ThreatRecord = _records.get(entity_id)
	if record == null:
		record = ThreatRecord.new()
		record.entity_id = entity_id
		record.key = entity_id
		_records[entity_id] = record
	record.last_position = position
	record.observed_tick = tick
	record.confidence = 1.0
	record.is_visible = true
	_drop_zones_near(position)
	_touch_contact(position, tick)


## Zona oída (D093): el tirador puede estar a `uncertainty` metros de `position`.
func hear(position: Vector3, uncertainty: float, tick: int) -> void:
	add_zone("sound", position, uncertainty, HEARD_CONFIDENCE, tick)


## Zona sin identidad (`source` "sound" o "signal"). Si otra zona la cubre, la refresca con
## esta; si cubre a un enemigo recordado, no añade nada (ya se sabe de él). Nunca es visible.
func add_zone(source: String, position: Vector3, uncertainty: float, confidence: float, tick: int) -> void:
	_touch_contact(position, tick)
	for record: ThreatRecord in _records.values():
		if GroundMath.reach_distance(record.last_position, position) > maxf(uncertainty, record.uncertainty):
			continue
		if record.source != "vision":
			record.source = source
			record.last_position = position
			record.uncertainty = uncertainty
			record.observed_tick = tick
			record.base_confidence = confidence
			record.confidence = confidence
		return
	_zone_serial += 1
	var record := ThreatRecord.new()
	record.key = "%s%d" % [ZONE_KEY_PREFIX, _zone_serial]
	record.source = source
	record.last_position = position
	record.uncertainty = uncertainty
	record.observed_tick = tick
	record.base_confidence = confidence
	record.confidence = confidence
	_records[record.key] = record


## Al ver a un enemigo, la zona que lo contenía ya no es otra amenaza.
func _drop_zones_near(position: Vector3) -> void:
	for key: String in _records.keys():
		var record: ThreatRecord = _records[key]
		if record.source != "vision" and GroundMath.reach_distance(record.last_position, position) <= record.uncertainty:
			_records.erase(key)


func forget(entity_id: String) -> void:
	_records.erase(entity_id)


## Cierra un barrido: lo que no se vio deja de estar visible y su confianza decae con el
## tiempo desde la última observación hasta olvidarse.
func end_scan(seen_ids: Dictionary, tick: int) -> void:
	var forget_ticks := FORGET_SECONDS * SimulationClock.TICKS_PER_SECOND
	for entity_id: String in _records.keys():
		if seen_ids.has(entity_id):
			continue
		var record: ThreatRecord = _records[entity_id]
		record.is_visible = false
		record.confidence = record.base_confidence * (1.0 - (tick - record.observed_tick) / forget_ticks)
		if record.confidence <= 0.0:
			_records.erase(entity_id)


func get_record(entity_id: String) -> ThreatRecord:
	return _records.get(entity_id)


func has(entity_id: String) -> bool:
	return _records.has(entity_id)


func records() -> Array[ThreatRecord]:
	var all: Array[ThreatRecord] = []
	all.assign(_records.values())
	return all


## Las `count` amenazas más fiables, la primera la de más confianza.
func strongest(count: int) -> Array[ThreatRecord]:
	var all := records()
	all.sort_custom(func(a: ThreatRecord, b: ThreatRecord) -> bool: return a.confidence > b.confidence)
	return all.slice(0, count)


func visible_records() -> Array[ThreatRecord]:
	var seen: Array[ThreatRecord] = []
	for record: ThreatRecord in _records.values():
		if record.is_visible:
			seen.append(record)
	return seen


## Hay un contacto que no ha caducado en `tick`.
func has_contact(tick: int) -> bool:
	return last_contact_tick >= 0 and tick - last_contact_tick <= CONTACT_SECONDS * SimulationClock.TICKS_PER_SECOND


func clear_contact() -> void:
	last_contact_tick = -1


func _touch_contact(position: Vector3, tick: int) -> void:
	last_contact_position = position
	last_contact_tick = tick
