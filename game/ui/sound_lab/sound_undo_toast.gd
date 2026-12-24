class_name SoundUndoToast
extends PanelContainer

## JUG-252: aviso «Borrado … [Deshacer]» del laboratorio de sonido. Cada «Borrar» (archivos de una ficha,
## trozos del analizador, el sonido de una fuente) deja aquí cómo deshacerse: el aviso queda unos segundos
## con su botón y Ctrl+Z deshace el último borrado aunque el aviso ya se haya ido. No borra nada: solo
## guarda los pasos que le dan las páginas (lo borrado ya está en la Papelera).

## Se deshizo un borrado (las páginas se ponen al día).
signal undone(text: String)

## Segundos que queda el aviso a la vista.
const SHOW_S: float = 8.0
## Borrados que se recuerdan para Ctrl+Z.
const MAX_STEPS: int = 30

var _label: Label
var _undo_button: Button
var _left: float = 0.0
## [{text, undo: Callable que devuelve el texto de lo deshecho («» si no pudo)}], del más viejo al más nuevo.
var _steps: Array[Dictionary] = []


func _init() -> void:
	name = "UndoToast"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := DevTheme.box(DevTheme.PANEL, DevTheme.ACCENT, 1, 4)
	style.content_margin_left = 14
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 6
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_label = Label.new()
	_label.name = "UndoToastText"
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label.clip_text = true
	_label.custom_minimum_size = Vector2(260, 0)
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_label)
	_undo_button = SoundUi.button("Deshacer · Ctrl+Z", func() -> void: undo_last(), "Vuelve a poner lo que se acaba de borrar (sale de la Papelera).")
	_undo_button.name = "UndoToastButton"
	DevTheme.accent_button(_undo_button)
	row.add_child(_undo_button)
	var close := SoundUi.button("×", hide_toast, "Cerrar el aviso (Ctrl+Z sigue deshaciendo).")
	close.name = "UndoToastClose"
	close.flat = true
	row.add_child(close)


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	if _left <= 0.0:
		hide_toast()


## Anota un borrado: muestra `text` con «Deshacer». `undo` se llama al deshacer y devuelve qué deshizo.
func push(text: String, undo: Callable) -> void:
	_steps.append({"text": text, "undo": undo})
	while _steps.size() > MAX_STEPS:
		_steps.pop_front()
	_show(text, true)


## Muestra un mensaje sin «Deshacer» (por ejemplo, por qué no se pudo borrar).
func say(text: String) -> void:
	_show(text, false)


## Deshace el último borrado. Devuelve el texto de lo deshecho («» si no había o no se pudo).
func undo_last() -> String:
	if _steps.is_empty():
		_show("No hay nada borrado para deshacer.", false)
		return ""
	var step: Dictionary = _steps.pop_back()
	var undo: Callable = step["undo"]
	var result := str(undo.call()) if undo.is_valid() else ""
	if result.is_empty():
		_show("No se pudo deshacer «%s»: mirá en la Papelera." % str(step["text"]), false)
		return ""
	_show("Deshecho: %s" % result, false)
	undone.emit(result)
	return result


func can_undo() -> bool:
	return not _steps.is_empty()


func steps_count() -> int:
	return _steps.size()


func text() -> String:
	return _label.text


func hide_toast() -> void:
	visible = false
	_left = 0.0


func _show(message: String, with_undo: bool) -> void:
	_label.text = message
	_label.tooltip_text = message
	_undo_button.visible = with_undo
	_left = SHOW_S
	visible = true
	reset_size()
