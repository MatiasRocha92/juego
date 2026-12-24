class_name SoundBatchDialog
extends ConfirmationDialog

## JUG-207: «Aplicar a los elegidos…» de la Biblioteca. Elige qué hacerles a varios archivos de una vez:
## igualar volumen, quitar el silencio de los bordes, fundido de salida, pasar a mono y ecualizar. Dice
## cuántos archivos y de cuántas fichas, y que los originales van a la papelera con un solo «Deshacer».
## Solo arma controles: la Biblioteca hace el trabajo (`operations()` dice qué).

var _summary: Label
var _loudness: CheckBox
var _trim: CheckBox
var _fade: CheckBox
var _fade_ms: SpinBox
var _mono: CheckBox
var _eq_check: CheckBox
var _eq: SoundEqPanel


func _init() -> void:
	name = "BatchDialog"
	title = "Aplicar a los elegidos"
	ok_button_text = "Aplicar"
	cancel_button_text = "Cancelar"
	theme = DevTheme.shared()
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(620, 0)
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	_summary = SoundUi.hint("")
	_summary.name = "BatchSummary"
	_summary.custom_minimum_size = Vector2(600, 0)
	column.add_child(_summary)
	_loudness = SoundUi.check("Igualar volumen (todos al volumen del medio de los elegidos)", true,
		"Sube o baja cada archivo para que todos suenen igual de fuertes (la mediana de los elegidos). Sin saturar: si un pico pasa del máximo, se suaviza.")
	_loudness.name = "BatchLoudness"
	column.add_child(_loudness)
	_trim = SoundUi.check("Quitar el silencio de los bordes", false, "Corta lo que está por debajo de -45 dB al principio y al final de cada archivo.")
	_trim.name = "BatchTrim"
	column.add_child(_trim)
	var fade_row := HBoxContainer.new()
	fade_row.add_theme_constant_override("separation", 8)
	_fade = SoundUi.check("Fundido de salida de", false, "Cada archivo baja suave hasta el silencio al final (sin «clic» al terminar).")
	_fade.name = "BatchFade"
	fade_row.add_child(_fade)
	_fade_ms = SoundUi.spin(10.0, 3000.0, 10.0, 200.0, " ms")
	_fade_ms.name = "BatchFadeMs"
	fade_row.add_child(_fade_ms)
	column.add_child(fade_row)
	_mono = SoundUi.check("Pasar a mono", false, "Junta los dos canales en uno. Los sonidos del mundo deben ser mono (el juego los ubica).")
	_mono.name = "BatchMono"
	column.add_child(_mono)
	_eq_check = SoundUi.check("Ecualizar", false, "Cambia graves, medios y agudos (y corta graves o agudos) igual en todos.")
	_eq_check.name = "BatchEq"
	column.add_child(_eq_check)
	_eq = SoundEqPanel.new()
	_eq.name = "BatchEqPanel"
	_eq.hide_actions()
	column.add_child(_eq)
	var note := SoundUi.hint("Se hace en este orden: ecualizar, quitar silencio, mono, fundido y al final igualar volumen. Cada original queda en la papelera (_quitados) y «Deshacer lo último» de la Biblioteca los devuelve todos juntos.")
	note.custom_minimum_size = Vector2(600, 0)
	column.add_child(note)
	_eq_check.toggled.connect(func(on: bool) -> void: _eq.modulate.a = 1.0 if on else 0.45)
	_eq.modulate.a = 0.45
	for check: CheckBox in [_loudness, _trim, _fade, _mono, _eq_check]:
		check.toggled.connect(func(_on: bool) -> void: _refresh_ok())


## Abre el diálogo para `count` archivos de `fichas` fichas.
func ask(count: int, fichas: int) -> void:
	_summary.text = "Se van a cambiar %s%s. Elegí qué hacerles:" % ["1 archivo" if count == 1 else "%d archivos" % count,
		"" if fichas <= 1 else " de %d fichas" % fichas]
	_refresh_ok()
	popup_centered()


## Qué hacer: {loudness: bool, trim: bool, fade_s: float (0 = no), mono: bool, eq: {} o los params de SoundEqPanel}.
func operations() -> Dictionary:
	return {"loudness": _loudness.button_pressed, "trim": _trim.button_pressed,
		"fade_s": _fade_ms.value / 1000.0 if _fade.button_pressed else 0.0, "mono": _mono.button_pressed,
		"eq": _eq.params() if _eq_check.button_pressed else {}}


## Para las pruebas: marca las operaciones.
func set_operations(loudness: bool, trim: bool, fade_s: float, mono: bool, eq: Dictionary = {}) -> void:
	_loudness.button_pressed = loudness
	_trim.button_pressed = trim
	_fade.button_pressed = fade_s > 0.0
	if fade_s > 0.0:
		_fade_ms.value = fade_s * 1000.0
	_mono.button_pressed = mono
	_eq_check.button_pressed = not eq.is_empty()
	if not eq.is_empty():
		_eq.set_params(float(eq.get("low_db", 0.0)), float(eq.get("mid_db", 0.0)), float(eq.get("high_db", 0.0)),
			float(eq.get("highpass_hz", 0.0)), float(eq.get("lowpass_hz", 0.0)))
	_refresh_ok()


## Lo elegido en palabras, para el «Deshacer»: «igualar volumen, mono».
static func describe(ops: Dictionary) -> String:
	var parts := PackedStringArray()
	if not (ops.get("eq", {}) as Dictionary).is_empty():
		parts.append("ecualizar")
	if bool(ops.get("trim", false)):
		parts.append("quitar silencio")
	if bool(ops.get("mono", false)):
		parts.append("mono")
	if float(ops.get("fade_s", 0.0)) > 0.0:
		parts.append("fundido")
	if bool(ops.get("loudness", false)):
		parts.append("igualar volumen")
	return ", ".join(parts)


func eq_panel() -> SoundEqPanel:
	return _eq


func _refresh_ok() -> void:
	get_ok_button().disabled = describe(operations()).is_empty()
