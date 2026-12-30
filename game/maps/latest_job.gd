class_name LatestJob
extends RefCounted

## JUG-325 (D639): un cálculo en otro hilo del que solo importa el último pedido (vistas previas que siguen al
## ratón). Mientras uno corre, los pedidos nuevos se pisan entre sí; al terminar arranca el más nuevo. El trabajo
## no puede tocar escenas ni datos que el hilo principal cambie: se le dan copias.

var _task: int = -1
var _box: Array = []
var _next := Callable()
var _dropped: bool = false


## `work`: sin argumentos; devuelve el resultado (no null).
func request(work: Callable) -> void:
	_next = work
	_start()


## El resultado si hay uno listo sin entregar; si no, null. Arranca el pedido que esperaba.
func collect() -> Variant:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return null
	return _take()


## Olvida lo pedido (lo que está corriendo termina, pero no se entrega).
func cancel() -> void:
	_next = Callable()
	_dropped = true


## Espera a que no quede nada y devuelve el último resultado (pruebas, capturas); null si no había.
func finish() -> Variant:
	var last: Variant = null
	while _task >= 0:
		var result: Variant = _take()
		if result != null:
			last = result
	return last


func is_busy() -> bool:
	return _task >= 0


func _start() -> void:
	if _task >= 0 or not _next.is_valid():
		return
	var work := _next
	var box: Array = []
	_next = Callable()
	_box = box
	_dropped = false
	_task = WorkerThreadPool.add_task(func() -> void: box.append(work.call()), false, "LatestJob")


func _take() -> Variant:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var result: Variant = _box[0] if not _dropped and not _box.is_empty() else null
	_box = []
	_start()
	return result
