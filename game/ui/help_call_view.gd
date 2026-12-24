class_name HelpCallView
extends Node3D

## Aviso de la petición de ayuda (D115): mientras un abatido agita el brazo
## (`Soldier.help_gesture`, que escribe HelpCalls), un rótulo «¡AYUDA!» flota sobre él, para
## que se note desde la cámara cenital, donde el brazo se ve en escorzo. Solo lee; no crea ni
## cambia información (quién se entera lo decide CasualtyCare).

const TEXT: String = "¡AYUDA!"
const HEIGHT: float = 1.6
const COLOR: Color = Color(1.0, 0.85, 0.2)
const OUTLINE_COLOR: Color = Color(0.15, 0.05, 0.0)
const FONT_SIZE: int = 48
const PIXEL_SIZE: float = 0.01

## entity_id → [Soldier, Label3D].
var _labels: Dictionary = {}


func register(soldier: Soldier) -> void:
	var label := Label3D.new()
	label.text = TEXT
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = FONT_SIZE
	label.outline_size = 12
	label.pixel_size = PIXEL_SIZE
	label.modulate = COLOR
	label.outline_modulate = OUTLINE_COLOR
	label.visible = false
	add_child(label)
	var entity_id := soldier.entity_id
	_labels[entity_id] = [soldier, label]
	soldier.tree_exiting.connect(func() -> void:
		_labels.erase(entity_id)
		label.queue_free())


func _process(_delta: float) -> void:
	for entry: Array in _labels.values():
		var soldier: Soldier = entry[0]
		var label: Label3D = entry[1]
		label.visible = soldier.help_gesture
		if label.visible:
			label.global_position = soldier.global_position + Vector3.UP * HEIGHT


## Se ve el rótulo de este soldado (pruebas).
func is_shown(entity_id: String) -> bool:
	var entry: Array = _labels.get(entity_id, [])
	return not entry.is_empty() and (entry[1] as Label3D).visible
