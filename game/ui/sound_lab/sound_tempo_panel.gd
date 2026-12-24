class_name SoundTempoPanel
extends VBoxContainer

## JUG-207: pestaña «Velocidad y tono» del Editor de audio:
## - «Cambiar velocidad sin cambiar el tono» (50 % a 200 %): SoundDsp.time_stretch con factor = 100 / %;
## - «Cambiar tono sin cambiar el largo» (±12 semitonos): SoundDsp.pitch_shift.
## Cada una con «Escuchar antes» y «Aplicar» (avisan con señales; el Editor lo hace en otro hilo).

## kind: &"stretch" o &"pitch".
signal preview_requested(kind: StringName)
signal apply_requested(kind: StringName)

const MIN_SPEED_PERCENT: float = 50.0
const MAX_SPEED_PERCENT: float = 200.0
const MAX_SEMITONES: float = 12.0

var _speed: HSlider
var _speed_value: Label
var _pitch: HSlider
var _pitch_value: Label
var _buttons: Array[Button] = []
var _note: Label


func _init() -> void:
	name = "TempoPanel"
	add_theme_constant_override("separation", 6)
	add_child(SoundUi.hint("A diferencia de «Velocidad» (como una cinta), acá se cambia una cosa sin la otra. Tarda un poco (se hace en otro hilo, la pantalla no se congela). Se aplica a la selección (o a todo)."))
	var speed_row := SoundUi.slider_row("Cambiar velocidad sin cambiar el tono", MIN_SPEED_PERCENT, MAX_SPEED_PERCENT, 5.0, 100.0,
		"Más de 100 %: más rápido (dura menos). Menos de 100 %: más lento (dura más). El tono queda igual.")
	_speed = speed_row[0]
	_speed.name = "StretchSpeed"
	_speed_value = speed_row[1]
	add_child(speed_row[2])
	add_child(_actions(&"stretch"))
	add_child(HSeparator.new())
	var pitch_row := SoundUi.slider_row("Cambiar tono sin cambiar el largo", -MAX_SEMITONES, MAX_SEMITONES, 0.5, 0.0,
		"Más agudo (+) o más grave (−), en semitonos (12 = una octava). Dura lo mismo.")
	_pitch = pitch_row[0]
	_pitch.name = "PitchSemitones"
	_pitch_value = pitch_row[1]
	add_child(pitch_row[2])
	add_child(_actions(&"pitch"))
	_note = SoundUi.hint("")
	_note.name = "TempoNote"
	add_child(_note)
	_speed.value_changed.connect(func(_v: float) -> void: _refresh())
	_pitch.value_changed.connect(func(_v: float) -> void: _refresh())
	_refresh()


## Factor de largo para SoundDsp.time_stretch (largo × factor): 100 / porcentaje de velocidad.
func stretch_factor() -> float:
	return 100.0 / maxf(_speed.value, 1.0)


func semitones() -> float:
	return _pitch.value


func set_speed_percent(percent: float) -> void:
	_speed.value = percent


func set_semitones(value: float) -> void:
	_pitch.value = value


## «Más rápido: 125 % (dura 80 %)» / «+3 semitonos (más agudo)».
func describe(kind: StringName) -> String:
	if kind == &"stretch":
		return "velocidad %d %% sin cambiar el tono" % roundi(_speed.value)
	return "tono %s sin cambiar el largo" % _semitones_text(_pitch.value)


func set_enabled(on: bool, why: String = "") -> void:
	for button in _buttons:
		button.disabled = not on
	_note.text = why


func _actions(kind: StringName) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var preview := SoundUi.button("Escuchar antes", func() -> void: preview_requested.emit(kind), "Oye cómo queda, sin cambiar nada.")
	preview.name = "Preview_" + str(kind)
	row.add_child(preview)
	var apply := SoundUi.button("Aplicar", func() -> void: apply_requested.emit(kind), "Cambia el sonido (se deshace con Ctrl+Z).")
	apply.name = "Apply_" + str(kind)
	DevTheme.accent_button(apply)
	row.add_child(apply)
	_buttons.append(preview)
	_buttons.append(apply)
	return row


func _refresh() -> void:
	var percent := roundi(_speed.value)
	_speed_value.text = "%d %%" % percent if percent == 100 else "%d %% (dura %d %%)" % [percent, roundi(10000.0 / percent)]
	_pitch_value.text = _semitones_text(_pitch.value)


static func _semitones_text(value: float) -> String:
	if absf(value) < 0.05:
		return "igual"
	var text := ("%+.1f" % value).replace(".", ",").replace(",0", "")
	return "%s semitonos (%s)" % [text, "más agudo" if value > 0.0 else "más grave"]
