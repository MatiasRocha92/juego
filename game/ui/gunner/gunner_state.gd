class_name GunnerState
extends RefCounted

## JUG-299: estado de la vista del artillero, sin nada de dibujo: qué señal muestra, con qué aumento, qué cámara
## (normal, térmica o nocturna) y con qué polaridad.

signal changed

enum Vision { DAY, THERMAL, NIGHT }

const ZOOMS: Array[int] = [1, 4, 8, 12]
const VISION_NAMES: PackedStringArray = ["DÍA", "TÉRMICA", "NOCHE"]
## Alto que abarca la pantalla sin aumento (grados).
const WIDE_FOV: float = 50.0
const DRIVER_FOV: float = 62.0

var source: BmisState.Source = BmisState.Source.GUNNER
var zoom_index: int = 0
var vision: Vision = Vision.THERMAL
var black_hot: bool = false


func zoom() -> int:
	return ZOOMS[zoom_index]


func step_zoom(steps: int) -> void:
	var next := clampi(zoom_index + steps, 0, ZOOMS.size() - 1)
	if next != zoom_index:
		zoom_index = next
		changed.emit()


func cycle_zoom() -> void:
	zoom_index = (zoom_index + 1) % ZOOMS.size()
	changed.emit()


func cycle_vision() -> void:
	vision = ((vision + 1) % Vision.size()) as Vision
	changed.emit()


func toggle_polarity() -> void:
	black_hot = not black_hot
	changed.emit()


func select_source(which: BmisState.Source) -> void:
	if source != which:
		source = which
		changed.emit()


## La cámara del conductor es una cámara común.
func active_vision() -> Vision:
	return vision if source == BmisState.Source.GUNNER else Vision.DAY


## Alto que abarca la pantalla ahora (grados).
func field_of_view() -> float:
	if source == BmisState.Source.POV:
		return DRIVER_FOV
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(WIDE_FOV) * 0.5) / zoom()))
