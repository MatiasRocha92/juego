class_name SoundSpectrumImage
extends RefCounted

## JUG-207: convierte los datos de SoundSpectrum.compute (columnas × bandas, valores 0..1, columna mayor;
## bandas en escala logarítmica de frecuencia, la 0 la más grave) en una imagen para la vista «Espectro»
## del Editor: tiempo a lo ancho, lo grave abajo y lo agudo arriba. Colores del tema DEV: del fondo de la
## onda (silencio) a violeta, rojo ladrillo, naranja y ámbar claro (lo más fuerte).

const STOPS: Array[Color] = [Color("#141513"), Color("#2E2440"), Color("#6E2F4A"), Color("#C2563A"), Color("#F4BC64"), Color("#FFF1C8")]

static var _palette := PackedByteArray()


## Imagen RGB8 de `columns` × `bins` (o null si los datos no alcanzan).
static func build(values: PackedFloat32Array, columns: int, bins: int) -> Image:
	if columns <= 0 or bins <= 0 or values.size() < columns * bins:
		return null
	var palette := _get_palette()
	var bytes := PackedByteArray()
	bytes.resize(columns * bins * 3)
	for b in bins:
		var row := (bins - 1 - b) * columns * 3
		for c in columns:
			var level := clampi(int(values[c * bins + b] * 255.0), 0, 255) * 3
			var at := row + c * 3
			bytes[at] = palette[level]
			bytes[at + 1] = palette[level + 1]
			bytes[at + 2] = palette[level + 2]
	return Image.create_from_data(columns, bins, false, Image.FORMAT_RGB8, bytes)


## Color para un valor 0..1.
static func color_at(value: float) -> Color:
	var t := clampf(value, 0.0, 1.0) * (STOPS.size() - 1)
	var i := mini(floori(t), STOPS.size() - 2)
	return STOPS[i].lerp(STOPS[i + 1], t - i)


## Prepara los colores (llamar en el hilo principal antes de usar `build` en otro hilo).
static func prepare() -> void:
	_get_palette()


static func _get_palette() -> PackedByteArray:
	if _palette.is_empty():
		_palette.resize(256 * 3)
		for i in 256:
			var color := color_at(i / 255.0)
			_palette[i * 3] = color.r8
			_palette[i * 3 + 1] = color.g8
			_palette[i * 3 + 2] = color.b8
	return _palette
