class_name SoundReviewPanel
extends VBoxContainer

## JUG-207: pestaña «Revisión» del Editor de audio:
## - volumen comparado: cuánto más fuerte o más bajo está el sonido respecto de la mediana de su capa (con
##   aviso si se aparta más de 3 dB) y «Igualar al resto de la capa»;
## - avisos de calidad (SoundQuality.analyze, otro módulo): clic en uno lleva el cursor a ese punto.
## Solo muestra: el Editor mide (en otro hilo) y hace los cambios.

signal warning_chosen(at_s: float)
signal match_requested

const SEVERITY_NAMES: PackedStringArray = ["Dato", "Aviso", "Problema"]

var _loudness_chip: Label
var _loudness_text: Label
var _match_button: Button
var _status: Label
var _list: ItemList
var _warnings: Array[Dictionary] = []


func _init() -> void:
	name = "ReviewPanel"
	add_theme_constant_override("separation", 6)
	var loud_row := HBoxContainer.new()
	loud_row.add_theme_constant_override("separation", 8)
	add_child(loud_row)
	loud_row.add_child(SoundUi.label("Volumen comparado con su capa", "Cuánto más fuerte o más bajo suena este sonido que el resto de los archivos de su capa (la mediana). Si se aparta más de 3 dB, en el juego se va a notar que una versión salta."))
	_loudness_chip = DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	_loudness_chip.name = "LoudnessChip"
	_loudness_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_loudness_chip.mouse_filter = Control.MOUSE_FILTER_PASS
	loud_row.add_child(_loudness_chip)
	_match_button = SoundUi.button("Igualar al resto de la capa", func() -> void: match_requested.emit(), "Sube o baja todo el sonido para que quede con el mismo volumen que la mediana de su capa (se deshace con Ctrl+Z).")
	_match_button.name = "MatchLayerButton"
	loud_row.add_child(_match_button)
	_loudness_text = SoundUi.hint("")
	_loudness_text.name = "LoudnessText"
	add_child(_loudness_text)
	add_child(HSeparator.new())
	var title_row := HBoxContainer.new()
	title_row.add_child(SoundUi.label("Avisos de calidad", "Lo que el juego encontró al revisar el sonido (saturación, silencio de más, clics, sonido corrido a un costado…). Clic en un aviso: el cursor va a ese punto."))
	_status = SoundUi.hint("")
	_status.name = "QualityStatus"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title_row.add_child(_status)
	add_child(title_row)
	_list = ItemList.new()
	_list.name = "QualityList"
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.custom_minimum_size = Vector2(0, 70)
	_list.focus_mode = Control.FOCUS_NONE
	_list.item_selected.connect(choose_warning)
	add_child(_list)
	set_loudness(NAN, 0, "")
	set_warnings([], "")


## `difference_db`: este sonido menos la mediana de la capa (NAN: no se sabe); `others`: archivos comparados.
func set_loudness(difference_db: float, others: int, text: String) -> void:
	_loudness_text.text = text
	if is_nan(difference_db):
		_loudness_chip.text = "sin comparar"
		DevTheme.chip(_loudness_chip, DevTheme.TEXT_DIM)
		_loudness_chip.tooltip_text = text
		_match_button.disabled = true
		return
	var far := absf(difference_db) > SoundFileAnalysis.LOUDNESS_WARN_DB
	if absf(difference_db) < 0.5:
		_loudness_chip.text = "igual que el resto (%s)" % SoundFileAnalysis.db_text(difference_db)
	else:
		_loudness_chip.text = "%s %s" % [SoundFileAnalysis.db_text(difference_db), "más fuerte" if difference_db > 0.0 else "más bajo"]
	DevTheme.chip(_loudness_chip, DevTheme.DANGER if far else DevTheme.ACCENT if absf(difference_db) >= 1.0 else DevTheme.TEXT_DIM)
	_loudness_chip.tooltip_text = "Comparado con la mediana de %d archivo%s de la capa." % [others, "" if others == 1 else "s"]
	_match_button.disabled = absf(difference_db) < 0.1


func set_match_enabled(on: bool) -> void:
	if not on:
		_match_button.disabled = true


## Lista de avisos [{code, text, severity, at_s}] y un estado en palabras («Revisando…»).
func set_warnings(list: Array[Dictionary], status: String) -> void:
	_warnings = list.duplicate()
	_list.clear()
	for warning in _warnings:
		var severity := clampi(int(warning.get("severity", 0)), 0, 2)
		var at := float(warning.get("at_s", -1.0))
		var where := (" · %s" % SoundEditorSession.seconds_text(at)) if at >= 0.0 else ""
		var index := _list.add_item("%s%s · %s" % [SEVERITY_NAMES[severity], where, str(warning.get("text", ""))])
		_list.set_item_custom_fg_color(index, [DevTheme.TEXT_DIM, DevTheme.ACCENT, DevTheme.DANGER][severity])
		_list.set_item_tooltip(index, "%s\nClic: llevar el cursor a ese punto." % str(warning.get("text", "")) if at >= 0.0 else str(warning.get("text", "")))
	_status.text = status


func warnings() -> Array[Dictionary]:
	return _warnings


func warning_list() -> ItemList:
	return _list


func choose_warning(index: int) -> void:
	if index < 0 or index >= _warnings.size():
		return
	var at := float(_warnings[index].get("at_s", -1.0))
	if at >= 0.0:
		warning_chosen.emit(at)
