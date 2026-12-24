class_name UiScale
extends Node

## JUG-183: escala de la interfaz que crece más despacio que la pantalla.
## El proyecto estira la interfaz (canvas_items + expand, base 1152×648, D415/D417). Con estirado
## proporcional, a 1080p todo se veía ×1,67 y a 1440p ×2,22: grande y apretado. Este nodo (autoload
## `UiScaler`) corrige el factor de la ventana (`Window.content_scale_factor`, que multiplica la escala
## del estirado) para que la escala final sea:
##   - igual a la proporcional en ventanas de 1152×648 o más chicas (todo entra, nada cambia en las
##     pruebas sin ventana, que corren a 1152×648);
##   - por encima, 1 + (proporcional − 1) × GAIN: ×1,2 a 1080p (área de 1600×900) y ×1,37 a 1440p
##     (área de unos 1873×1053). Más espacio y la letra base queda en 16 y 18 px reales.

## Cuánto de cada aumento de la pantalla pasa a la interfaz por encima de la base.
const GAIN: float = 0.3


## Escala final de la interfaz para una ventana de `window_size` píxeles con base `base`.
static func final_scale(window_size: Vector2, base: Vector2) -> float:
	if base.x <= 0.0 or base.y <= 0.0:
		return 1.0
	var proportional := minf(window_size.x / base.x, window_size.y / base.y)
	if proportional <= 1.0:
		return proportional
	return 1.0 + (proportional - 1.0) * GAIN


## Factor que hay que poner en `Window.content_scale_factor` para llegar a `final_scale`.
static func content_factor(window_size: Vector2, base: Vector2) -> float:
	var proportional := minf(window_size.x / base.x, window_size.y / base.y) if base.x > 0.0 and base.y > 0.0 else 1.0
	if proportional <= 0.0:
		return 1.0
	return final_scale(window_size, base) / proportional


## Engancha la corrección a la ventana principal y se retira del árbol: el autoload no queda como
## hijo de `root` (varias pruebas comprueban que el árbol queda vacío tras liberar una escena). La
## conexión es a una función estática, así que sigue viva al cambiar de escena.
func _ready() -> void:
	var root := get_tree().root
	var refresh := UiScale.apply_to.bind(root)
	if not root.size_changed.is_connected(refresh):
		root.size_changed.connect(refresh)
	apply_to(root)
	queue_free()


## Pone en `window` el factor que corresponde a su tamaño (solo con estirado canvas_items).
static func apply_to(window: Window) -> void:
	if window == null or window.content_scale_mode != Window.CONTENT_SCALE_MODE_CANVAS_ITEMS:
		return
	var factor := content_factor(Vector2(window.size), Vector2(window.content_scale_size))
	if not is_equal_approx(window.content_scale_factor, factor):
		window.content_scale_factor = factor
