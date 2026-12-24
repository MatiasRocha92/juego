class_name SoundEqPanel
extends VBoxContainer

## JUG-207: pestaña «Ecualizador» del Editor de audio. Tres perillas (Graves, Medios, Agudos, ±12 dB) y dos
## cortes apagados de fábrica («Cortar graves por debajo de» y «Cortar agudos por encima de»). «Escuchar
## antes» y «Aplicar» avisan con señales: el Editor llama a SoundDsp.equalize (otro módulo) en otro hilo.
## Solo arma controles.

signal preview_requested
signal apply_requested

const MAX_DB: float = 12.0
const HIGHPASS_DEFAULT_HZ: float = 80.0
const LOWPASS_DEFAULT_HZ: float = 12000.0

var _sliders: Dictionary = {}
var _values: Dictionary = {}
var _highpass_check: CheckBox
var _highpass_hz: SpinBox
var _lowpass_check: CheckBox
var _lowpass_hz: SpinBox
var _preview_button: Button
var _apply_button: Button
var _note: Label


func _init() -> void:
	name = "EqPanel"
	add_theme_constant_override("separation", 4)
	add_child(SoundUi.hint("Cambia el color del sonido en la selección (o en todo). Más graves: más golpe; más agudos: más chasquido. Probá con «Escuchar antes» y, si te gusta, «Aplicar» (se deshace con Ctrl+Z)."))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	add_child(grid)
	for info: Array in [[&"low", "Graves", "Lo grave: el golpe y el retumbe (por debajo de unos 200 Hz)."],
			[&"mid", "Medios", "El cuerpo del sonido (alrededor de 1 000 Hz)."],
			[&"high", "Agudos", "El chasquido y el brillo (por encima de unos 5 000 Hz)."]]:
		var row := SoundUi.slider_row(str(info[1]), -MAX_DB, MAX_DB, 0.5, 0.0, str(info[2]))
		var slider: HSlider = row[0]
		var value: Label = row[1]
		var box: Control = row[2]
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.name = "Eq_" + str(info[0])
		value.text = "0 dB"
		slider.value_changed.connect(func(v: float) -> void: value.text = SoundUi.db(v))
		_sliders[info[0]] = slider
		_values[info[0]] = value
		grid.add_child(box)
	var cuts := HBoxContainer.new()
	cuts.add_theme_constant_override("separation", 8)
	add_child(cuts)
	_highpass_check = SoundUi.check("Cortar graves por debajo de", false, "Quita todo lo que está más grave que esto (el zumbido del viento, el retumbe del micrófono). Apagado: no corta nada.")
	_highpass_check.name = "EqHighpassCheck"
	cuts.add_child(_highpass_check)
	_highpass_hz = SoundUi.spin(20.0, 2000.0, 10.0, HIGHPASS_DEFAULT_HZ, " Hz")
	_highpass_hz.name = "EqHighpassHz"
	_highpass_hz.tooltip_text = _highpass_check.tooltip_text
	cuts.add_child(_highpass_hz)
	cuts.add_child(VSeparator.new())
	_lowpass_check = SoundUi.check("Cortar agudos por encima de", false, "Quita todo lo que está más agudo que esto (el siseo, el ruido de la grabación). Apagado: no corta nada.")
	_lowpass_check.name = "EqLowpassCheck"
	cuts.add_child(_lowpass_check)
	_lowpass_hz = SoundUi.spin(500.0, 22000.0, 100.0, LOWPASS_DEFAULT_HZ, " Hz")
	_lowpass_hz.name = "EqLowpassHz"
	_lowpass_hz.tooltip_text = _lowpass_check.tooltip_text
	cuts.add_child(_lowpass_hz)
	_highpass_check.toggled.connect(func(_on: bool) -> void: _refresh())
	_lowpass_check.toggled.connect(func(_on: bool) -> void: _refresh())
	var actions := HBoxContainer.new()
	actions.name = "EqActions"
	actions.add_theme_constant_override("separation", 8)
	add_child(actions)
	_preview_button = SoundUi.button("Escuchar antes", func() -> void: preview_requested.emit(), "Oye la selección (o todo) con este ecualizador, sin cambiar nada.")
	_preview_button.name = "EqPreview"
	actions.add_child(_preview_button)
	_apply_button = SoundUi.button("Aplicar", func() -> void: apply_requested.emit(), "Cambia el sonido con este ecualizador (se deshace con Ctrl+Z).")
	_apply_button.name = "EqApply"
	DevTheme.accent_button(_apply_button)
	actions.add_child(_apply_button)
	actions.add_child(SoundUi.button("Poner todo en cero", reset, "Vuelve las perillas a 0 dB y apaga los cortes."))
	_note = SoundUi.hint("")
	_note.name = "EqNote"
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_child(_note)
	_refresh()


## {low_db, mid_db, high_db, highpass_hz, lowpass_hz} (0 Hz = corte apagado).
func params() -> Dictionary:
	return {"low_db": (_sliders[&"low"] as HSlider).value, "mid_db": (_sliders[&"mid"] as HSlider).value,
		"high_db": (_sliders[&"high"] as HSlider).value,
		"highpass_hz": _highpass_hz.value if _highpass_check.button_pressed else 0.0,
		"lowpass_hz": _lowpass_hz.value if _lowpass_check.button_pressed else 0.0}


func set_params(low_db: float, mid_db: float, high_db: float, highpass_hz: float = 0.0, lowpass_hz: float = 0.0) -> void:
	(_sliders[&"low"] as HSlider).value = low_db
	(_sliders[&"mid"] as HSlider).value = mid_db
	(_sliders[&"high"] as HSlider).value = high_db
	_highpass_check.button_pressed = highpass_hz > 0.0
	if highpass_hz > 0.0:
		_highpass_hz.value = highpass_hz
	_lowpass_check.button_pressed = lowpass_hz > 0.0
	if lowpass_hz > 0.0:
		_lowpass_hz.value = lowpass_hz
	_refresh()


## Si con estos valores no cambia nada.
func is_flat() -> bool:
	var p := params()
	return absf(float(p["low_db"])) < 0.05 and absf(float(p["mid_db"])) < 0.05 and absf(float(p["high_db"])) < 0.05 \
		and float(p["highpass_hz"]) <= 0.0 and float(p["lowpass_hz"]) <= 0.0


## Lo elegido en palabras: «Graves +3,0 dB, cortar por debajo de 80 Hz».
func summary() -> String:
	var p := params()
	var parts := PackedStringArray()
	for info: Array in [["low_db", "Graves"], ["mid_db", "Medios"], ["high_db", "Agudos"]]:
		if absf(float(p[info[0]])) >= 0.05:
			parts.append("%s %s" % [info[1], SoundUi.db(float(p[info[0]]))])
	if float(p["highpass_hz"]) > 0.0:
		parts.append("sin graves por debajo de %s" % SoundUi.hz(float(p["highpass_hz"])))
	if float(p["lowpass_hz"]) > 0.0:
		parts.append("sin agudos por encima de %s" % SoundUi.hz(float(p["lowpass_hz"])))
	return ", ".join(parts) if not parts.is_empty() else "sin cambios"


func reset() -> void:
	set_params(0.0, 0.0, 0.0)
	_highpass_hz.value = HIGHPASS_DEFAULT_HZ
	_lowpass_hz.value = LOWPASS_DEFAULT_HZ


## Sin «Escuchar antes» ni «Aplicar» (dentro de «Aplicar a los elegidos…» de la Biblioteca) y sin la ayuda.
func hide_actions() -> void:
	(find_child("EqActions", false, false) as Control).visible = false
	(get_child(0) as Control).visible = false


## Habilita los botones (sin sonido abierto, o mientras se trabaja, no se puede).
func set_enabled(on: bool, why: String = "") -> void:
	_preview_button.disabled = not on
	_apply_button.disabled = not on
	_note.text = why


func _refresh() -> void:
	_highpass_hz.editable = _highpass_check.button_pressed
	_lowpass_hz.editable = _lowpass_check.button_pressed
