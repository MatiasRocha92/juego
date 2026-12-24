class_name SoundScheduler
extends RefCounted

## Cola de sonidos en camino, ordenada por la hora de llegada (montículo binario). Dos sonidos con la
## misma hora salen en el orden en que entraron. Con la cola llena sale el de menor prioridad.

const DEFAULT_CAPACITY: int = 512
const MAX_PRIORITY: int = 100


class PendingCue:
	extends RefCounted
	var arrival: float = 0.0
	var sequence: int = 0
	var priority: int = 0
	var definition: SoundEventDefinition
	var report: SoundCueReport


var capacity: int = DEFAULT_CAPACITY
## Mayor tamaño alcanzado (medidas).
var peak_size: int = 0
var _heap: Array[PendingCue] = []
var _sequence: int = 0
## Cuántos pendientes hay de cada prioridad (0–100): con la cola llena, rechazar al nuevo de prioridad
## baja cuesta 101 lecturas y no recorrer toda la cola.
var _priority_counts := PackedInt32Array()


func _init() -> void:
	_priority_counts.resize(MAX_PRIORITY + 1)


func size() -> int:
	return _heap.size()


## Encola `cue`. Devuelve el que quedó fuera si la cola estaba llena (puede ser el mismo `cue`), o null.
func push(cue: PendingCue) -> PendingCue:
	_sequence += 1
	cue.sequence = _sequence
	cue.priority = clampi(cue.priority, 0, MAX_PRIORITY)
	if _heap.size() >= capacity:
		if _lowest_priority() >= cue.priority:
			return cue
		var weakest := _weakest_index()
		var dropped := _heap[weakest]
		_remove_at(weakest)
		_insert(cue)
		return dropped
	_insert(cue)
	return null


## Saca y devuelve, en orden, los que ya llegaron a la hora `now`.
func pop_due(now: float) -> Array[PendingCue]:
	var due: Array[PendingCue] = []
	while not _heap.is_empty() and _heap[0].arrival <= now:
		due.append(_heap[0])
		_remove_at(0)
	return due


## Vacía la cola y devuelve lo que había.
func clear() -> Array[PendingCue]:
	var all := _heap.duplicate()
	_heap.clear()
	_priority_counts.fill(0)
	return all


func next_arrival() -> float:
	return _heap[0].arrival if not _heap.is_empty() else INF


func _insert(cue: PendingCue) -> void:
	_priority_counts[cue.priority] += 1
	_heap.append(cue)
	_sift_up(_heap.size() - 1)
	peak_size = maxi(peak_size, _heap.size())


func _remove_at(index: int) -> void:
	_priority_counts[_heap[index].priority] -= 1
	var last := _heap.size() - 1
	_heap[index] = _heap[last]
	_heap.resize(last)
	if index < last:
		_sift_down(index)
		_sift_up(index)


func _lowest_priority() -> int:
	for priority in _priority_counts.size():
		if _priority_counts[priority] > 0:
			return priority
	return MAX_PRIORITY + 1


func _weakest_index() -> int:
	var weakest := 0
	for i in range(1, _heap.size()):
		var a := _heap[i]
		var b := _heap[weakest]
		# Menor prioridad; a igualdad, el que llega más tarde.
		if a.priority < b.priority or (a.priority == b.priority and a.arrival > b.arrival):
			weakest = i
	return weakest


static func _before(a: PendingCue, b: PendingCue) -> bool:
	return a.arrival < b.arrival or (a.arrival == b.arrival and a.sequence < b.sequence)


func _sift_up(index: int) -> void:
	var i := index
	while i > 0:
		var parent := (i - 1) >> 1
		if not _before(_heap[i], _heap[parent]):
			return
		var swap := _heap[i]
		_heap[i] = _heap[parent]
		_heap[parent] = swap
		i = parent


func _sift_down(index: int) -> void:
	var i := index
	var count := _heap.size()
	while true:
		var left := 2 * i + 1
		var smallest := i
		if left < count and _before(_heap[left], _heap[smallest]):
			smallest = left
		if left + 1 < count and _before(_heap[left + 1], _heap[smallest]):
			smallest = left + 1
		if smallest == i:
			return
		var swap := _heap[i]
		_heap[i] = _heap[smallest]
		_heap[smallest] = swap
		i = smallest
