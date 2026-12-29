class_name CoverFooting
extends RefCounted

## JUG-318 (D632): ¿cae en el suelo transitable cada sitio posible de las superficies de cobertura? Preguntarlo al
## navmesh cuesta 0,45 ms y buscar dónde cubrirse (o a dónde arrastrar a un herido) miraba cientos de sitios nuevos: hasta
## 300 ms en un paso. Aquí se responde de antemano, superficie por superficie, en un hilo de trabajo; lo que todavía no
## está se pregunta en el momento, con la misma cuenta. Tras cada horneado se vuelve a responder todo (no se sabe qué zona
## cambió: también vallas, árboles y escombros lo piden) y mientras tanto valen las respuestas anteriores. Lo usa solo
## CoverService, en el hilo principal.

## Pasos con el mapa de navegación quieto para darlo por sincronizado tras un horneado (cambia algo después de
## `bake_finished`), y lo más que se espera a que cambie.
const SETTLE_STEPS: int = 6
const SETTLE_MAX_STEPS: int = 60

var _map: RID
## surface_id → {posición en mm: bool}.
var _answers: Dictionary = {}
## Superficies que esperan su turno en el hilo: surface_id → cara.
var _queue: Dictionary = {}
var _task: int = -1
var _found: Dictionary = {}
## Superficies quitadas con el trabajo en marcha.
var _gone: Dictionary = {}
## Tras un horneado: iteración del mapa al avisar, la última vista, pasos quieta y pasos esperados (-1: no espera).
var _old_iteration: int = 0
var _iteration: int = 0
var _still: int = 0
var _waited: int = -1
## Preguntas hechas en el momento (pruebas y medidas).
var asked: int = 0


func set_map(map: RID) -> void:
	finish()
	_map = map
	_answers.clear()


## ¿Está `position` (un sitio o un puesto de asomo de `face`) a `CoverService.NAVMESH_TOLERANCE` del navmesh?
func holds(face: Dictionary, position: Vector3) -> bool:
	var known: Variant = _answers.get(face["surface_id"])
	if known != null:
		var answer: Variant = (known as Dictionary).get(_key(position))
		if answer != null:
			return answer
	asked += 1
	return check(_map, position)


static func check(map: RID, position: Vector3) -> bool:
	return map.is_valid() and GroundMath.reach_distance(NavigationServer3D.map_get_closest_point(map, position), position) \
		<= CoverService.NAVMESH_TOLERANCE


## Pone `faces` a responder en el hilo de trabajo.
func prepare(faces: Array[Dictionary]) -> void:
	for face in faces:
		_queue[face["surface_id"]] = face


## Terminó un horneado del navmesh: se vuelve a responder `faces` cuando el mapa lo tenga.
func navigation_changed(faces: Array[Dictionary]) -> void:
	prepare(faces)
	_old_iteration = NavigationServer3D.map_get_iteration_id(_map)
	_iteration = _old_iteration
	_still = 0
	_waited = 0


func remove(surface_id: String) -> void:
	_answers.erase(surface_id)
	_queue.erase(surface_id)
	if _task >= 0:
		_gone[surface_id] = true


## Llamar en cada paso: recoge lo que terminó y lanza lo que espera. Devuelve si hay respuestas nuevas.
func step() -> bool:
	var fresh := false
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return false
		_collect()
		fresh = true
	if not _queue.is_empty() and _map.is_valid() and _settled():
		_task = WorkerThreadPool.add_task(_answer.bind(_queue.values(), _map), false, "suelo de las coberturas")
		_queue = {}
	return fresh


func _settled() -> bool:
	if _waited < 0:
		return true
	_waited += 1
	var now := NavigationServer3D.map_get_iteration_id(_map)
	_still = _still + 1 if now == _iteration else 0
	_iteration = now
	if (now != _old_iteration and _still >= SETTLE_STEPS) or _waited >= SETTLE_MAX_STEPS:
		_waited = -1
		return true
	return false


## ¿Se sabe ya de `position` sin preguntarle al navmesh?
func knows(surface_id: String, position: Vector3) -> bool:
	var known: Variant = _answers.get(surface_id)
	return known != null and (known as Dictionary).has(_key(position))


func is_busy() -> bool:
	return _task >= 0 or not _queue.is_empty()


## Espera al hilo (al salir de la escena o cambiar de mapa).
func finish() -> void:
	if _task >= 0:
		_collect()


func _collect() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	for id: String in _found:
		if not _gone.has(id):
			_answers[id] = _found[id]
	_found = {}
	_gone.clear()


## Hilo de trabajo: todos los sitios de la rejilla de cada superficie (CoverService.SPOT_LATTICE) y sus asomos.
func _answer(faces: Array, map: RID) -> void:
	for face: Dictionary in faces:
		var answers: Dictionary = {}
		var offsets := _offsets(face)
		for depth: float in face["depths"]:
			for offset in offsets:
				_put(answers, map, face["center"] + face["normal"] * depth + face["along"] * offset)
				for peek in CoverVolume.peeks_for(face, offset, depth):
					_put(answers, map, peek)
		_found[face["surface_id"]] = answers


## Dónde puede haber un sitio en una fila (CoverService._row_offsets): la rejilla y, desde cada punta, cada `spacing`.
static func _offsets(face: Dictionary) -> PackedFloat64Array:
	var usable: float = face["usable"]
	var spacing: float = face["spacing"]
	var offsets := PackedFloat64Array()
	var count := floori(usable / CoverService.SPOT_LATTICE + 0.001)
	for n in range(-count, count + 1):
		offsets.append(n * CoverService.SPOT_LATTICE)
	for n in floori(2.0 * usable / spacing + 0.001) + 1:
		offsets.append(usable - n * spacing)
		offsets.append(n * spacing - usable)
	return offsets


static func _put(answers: Dictionary, map: RID, position: Vector3) -> void:
	var key := _key(position)
	if not answers.has(key):
		answers[key] = check(map, position)


static func _key(position: Vector3) -> Vector3i:
	return Vector3i((position * 1000.0).round())
