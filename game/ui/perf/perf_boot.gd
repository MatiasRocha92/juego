class_name PerfBoot
extends Node

## JUG-327: engancha la ventana de rendimiento a la ventana principal y se retira del árbol (autoload `PerfLoader`, como
## `UiScale`: el árbol queda vacío para las pruebas). La ventana solo existe mientras se ve: cerrada no mide ni cuesta nada.

const KEY: Key = KEY_QUOTELEFT


func _ready() -> void:
	var root := get_tree().root
	root.window_input.connect(PerfBoot.on_input.bind(root))
	HudSettings.shared().changed.connect(PerfBoot.refresh.bind(root))
	# Las pruebas y herramientas (con su propio SceneTree) no la abren solas aunque el usuario la haya dejado puesta.
	if get_tree().get_script() == null and DisplayServer.get_name() != "headless":
		refresh(root)
	queue_free()


## La tecla a la izquierda del 1 la muestra y la oculta en cualquier pantalla, menos mientras se escribe un texto.
static func on_input(event: InputEvent, root: Window) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.physical_keycode != KEY:
		return
	var focus := root.gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	HudSettings.shared().set_show_performance(not HudSettings.shared().show_performance)


static func window_in(root: Window) -> PerfWindow:
	for child in root.get_children():
		if child is PerfWindow and not child.is_queued_for_deletion():
			return child
	return null


static func refresh(root: Window) -> void:
	var window := window_in(root)
	var wanted := HudSettings.shared().show_performance
	if wanted and window == null:
		root.add_child.call_deferred(PerfWindow.new())
	elif not wanted and window != null:
		window.queue_free()
