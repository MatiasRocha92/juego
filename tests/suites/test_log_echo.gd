extends TestSuite

## JUG-019: el eco del registro de eventos sale por su hilo, en el mismo orden y sin perder las
## líneas pendientes al parar.

const LINES: int = 200


## Guarda las líneas que llegan a la salida estándar con el prefijo de la prueba.
class EchoCatcher extends Logger:
	var lines: PackedStringArray = PackedStringArray()
	var _mutex := Mutex.new()

	func _log_message(message: String, error: bool) -> void:
		if error or not message.begins_with("[ECO-PRUEBA]"):
			return
		_mutex.lock()
		lines.append(message.strip_edges())
		_mutex.unlock()

	func taken() -> PackedStringArray:
		_mutex.lock()
		var copy := lines.duplicate()
		_mutex.unlock()
		return copy


func run() -> void:
	var catcher := EchoCatcher.new()
	OS.add_logger(catcher)
	var echo := LogEcho.new()
	echo.start()
	var expected := PackedStringArray()
	var slowest := 0
	for i in LINES:
		var line := "[ECO-PRUEBA] línea %d" % i
		expected.append(line)
		var started := Time.get_ticks_usec()
		echo.write(line)
		slowest = maxi(slowest, Time.get_ticks_usec() - started)
	echo.stop()
	OS.remove_logger(catcher)
	var got := catcher.taken()
	check(got == expected, "LOG-01: las %d líneas salen todas y en orden (%d recibidas)" % [LINES, got.size()])
	# Escribir solo encola: lo lento (la consola) queda en el otro hilo.
	check(slowest < 2000, "LOG-01: encolar una línea tarda poco (máx. %d µs)" % slowest)
	var unstarted := LogEcho.new()
	unstarted.stop()
	check(true, "LOG-02: parar un eco sin arrancar no falla")
