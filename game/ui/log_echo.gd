class_name LogEcho
extends RefCounted

## Copia del registro de eventos en la salida estándar, escrita desde un hilo propio
## (JUG-019): `print` en el hilo principal se queda a veces 20–80 ms esperando a la consola o
## al archivo de registro, y en combate se escriben varias líneas por segundo. Mismo orden que
## las líneas recibidas; al parar se escriben las pendientes. Solo presentación: nada lo lee.

var _thread := Thread.new()
var _mutex := Mutex.new()
var _semaphore := Semaphore.new()
var _pending: PackedStringArray = PackedStringArray()
var _stopping: bool = false


func start() -> void:
	if not _thread.is_started():
		_thread.start(_run)


func write(text: String) -> void:
	if not _thread.is_started():
		print(text)
		return
	_mutex.lock()
	_pending.append(text)
	_mutex.unlock()
	_semaphore.post()


## Escribe lo pendiente y espera al hilo.
func stop() -> void:
	if not _thread.is_started():
		return
	_mutex.lock()
	_stopping = true
	_mutex.unlock()
	_semaphore.post()
	_thread.wait_to_finish()


func _run() -> void:
	while true:
		_semaphore.wait()
		_mutex.lock()
		var lines := _pending
		_pending = PackedStringArray()
		var stopping := _stopping
		_mutex.unlock()
		for line in lines:
			print(line)
		if stopping:
			return
