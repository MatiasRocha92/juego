class_name SoundClip
extends RefCounted

## JUG-204: un sonido abierto en el editor de audio del laboratorio: las muestras en coma flotante
## (-1 a 1; pueden pasarse de 1 después de subir la ganancia, se recortan recién al guardar), un arreglo
## por canal (1 mono, 2 estéreo) y su frecuencia. Todas las operaciones devuelven un sonido nuevo y
## nunca cambian este: así el historial de «Deshacer» guarda cada paso tal cual y un trabajo en otro
## hilo nunca toca lo que dibuja la interfaz. Los tramos van en cuadros (una muestra por canal):
## `from` incluido, `to` excluido.

## Efectos que entiende `apply_effect` (id → nombre en palabras y ayuda).
const EFFECTS: Dictionary = {
	"gain": ["Ganancia", "Sube o baja el volumen del tramo elegido (o de todo) en dB. +6 dB es el doble; -6 dB, la mitad."],
	"normalize": ["Normalizar", "Sube o baja el tramo para que su pico quede justo en el nivel elegido (-1 dB: lo más fuerte sin saturar)."],
	"fade_in": ["Fundido de entrada", "El tramo elegido sube suave desde el silencio. Sin tramo elegido: el primer medio segundo."],
	"fade_out": ["Fundido de salida", "El tramo elegido baja suave hasta el silencio. Sin tramo elegido: el último medio segundo."],
	"silence": ["Silenciar", "Deja el tramo elegido en silencio (no cambia el largo)."],
	"reverse": ["Al revés", "Da vuelta el tramo elegido: suena de atrás para adelante."],
	"trim": ["Quitar silencio del principio y del final", "Corta lo que está por debajo de -45 dB al principio y al final de todo el archivo."],
	"mono": ["Pasar a mono", "Junta los dos canales en uno (todo el archivo). Los sonidos del mundo deben ser mono."],
	"insert_silence": ["Insertar silencio", "Agrega silencio en el cursor (o reemplaza el tramo elegido) con el largo elegido."],
	"speed": ["Velocidad", "Más rápido o más lento, como una cinta: más rápido también suena más agudo y dura menos."],
}
## Fundido por defecto sin tramo elegido (s).
const DEFAULT_FADE_S: float = 0.5
## Límite de velocidad (0,25× a 4×).
const MIN_SPEED: float = 0.25
const MAX_SPEED: float = 4.0

var rate: int = 48000
var data: Array[PackedFloat32Array] = []


static func create(channels: int, frames: int, mix_rate: int) -> SoundClip:
	var clip := SoundClip.new()
	clip.rate = mix_rate
	for c in clampi(channels, 1, 2):
		var values := PackedFloat32Array()
		values.resize(maxi(frames, 0))
		clip.data.append(values)
	return clip


## Sonido con estos canales (cada arreglo se usa tal cual: no se copia).
static func from_channels(channels: Array[PackedFloat32Array], mix_rate: int) -> SoundClip:
	var clip := SoundClip.new()
	clip.rate = mix_rate
	clip.data = channels
	return clip


## Sonido a partir de muestras intercaladas (L R L R… si es estéreo).
static func from_interleaved(values: PackedFloat32Array, channels: int, mix_rate: int) -> SoundClip:
	if channels <= 1:
		return from_channels([values], mix_rate)
	var frames := values.size() / 2
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	left.resize(frames)
	right.resize(frames)
	for i in frames:
		left[i] = values[i * 2]
		right[i] = values[i * 2 + 1]
	return from_channels([left, right], mix_rate)


func channel_count() -> int:
	return data.size()


func frame_count() -> int:
	return data[0].size() if not data.is_empty() else 0


func duration() -> float:
	return float(frame_count()) / float(maxi(rate, 1))


func is_stereo() -> bool:
	return data.size() > 1


func is_empty() -> bool:
	return frame_count() == 0


## Cantidad de muestras (cuadros × canales): mide cuánto trabajo cuesta una operación.
func sample_count() -> int:
	return frame_count() * channel_count()


func seconds_to_frame(seconds: float) -> int:
	return clampi(roundi(seconds * rate), 0, frame_count())


func frame_to_seconds(frame: int) -> float:
	return float(frame) / float(maxi(rate, 1))


## Copia independiente.
func copy() -> SoundClip:
	var channels: Array[PackedFloat32Array] = []
	for values in data:
		channels.append(values.duplicate())
	return from_channels(channels, rate)


## Muestras intercaladas (L R L R…).
func interleaved() -> PackedFloat32Array:
	if data.size() == 1:
		return data[0].duplicate()
	var frames := frame_count()
	var out := PackedFloat32Array()
	out.resize(frames * 2)
	var left := data[0]
	var right := data[1]
	for i in frames:
		out[i * 2] = left[i]
		out[i * 2 + 1] = right[i]
	return out


# --- Cortar, copiar, pegar -------------------------------------------------------------------------------

## El tramo [from, to) como sonido nuevo.
func slice(from: int, to: int) -> SoundClip:
	var a := clampi(from, 0, frame_count())
	var b := clampi(to, a, frame_count())
	var channels: Array[PackedFloat32Array] = []
	for values in data:
		channels.append(values.slice(a, b))
	return from_channels(channels, rate)


## Este sonido sin el tramo [from, to).
func removed(from: int, to: int) -> SoundClip:
	var a := clampi(from, 0, frame_count())
	var b := clampi(to, a, frame_count())
	var channels: Array[PackedFloat32Array] = []
	for values in data:
		var out := values.slice(0, a)
		out.append_array(values.slice(b))
		channels.append(out)
	return from_channels(channels, rate)


## Este sonido con `other` metido en el cuadro `at` (pasado antes a los mismos canales y frecuencia).
func inserted(at: int, other: SoundClip) -> SoundClip:
	return replaced(at, at, other)


## Este sonido con el tramo [from, to) reemplazado por `other`.
func replaced(from: int, to: int, other: SoundClip) -> SoundClip:
	var a := clampi(from, 0, frame_count())
	var b := clampi(to, a, frame_count())
	var piece := other.conformed(channel_count(), rate)
	var channels: Array[PackedFloat32Array] = []
	for c in data.size():
		var out := data[c].slice(0, a)
		out.append_array(piece.data[c])
		out.append_array(data[c].slice(b))
		channels.append(out)
	return from_channels(channels, rate)


## Este sonido con `channels` canales y frecuencia `mix_rate` (mono→estéreo duplica; estéreo→mono
## promedia; otra frecuencia se remuestrea con interpolación lineal).
func conformed(channels: int, mix_rate: int) -> SoundClip:
	var out := self
	if mix_rate != rate and not is_empty():
		out = out._resampled(float(rate) / float(mix_rate), 0, frame_count())
		out.rate = mix_rate
	if channels == out.channel_count():
		return out
	if channels == 1:
		return out.mono()
	var both: Array[PackedFloat32Array] = [out.data[0], out.data[0].duplicate()]
	return from_channels(both, out.rate)


# --- Medir ------------------------------------------------------------------------------------------------

## Pico (valor absoluto más alto) del tramo; `to` < 0 = hasta el final.
func peak(from: int = 0, to: int = -1) -> float:
	var b := frame_count() if to < 0 else clampi(to, 0, frame_count())
	var a := clampi(from, 0, b)
	var top := 0.0
	for values in data:
		for i in range(a, b):
			var v := absf(values[i])
			if v > top:
				top = v
	return top


## Cuántas muestras llegan o pasan el máximo (saturan al guardar).
func clipped_count(from: int = 0, to: int = -1) -> int:
	var b := frame_count() if to < 0 else clampi(to, 0, frame_count())
	var a := clampi(from, 0, b)
	var count := 0
	for values in data:
		for i in range(a, b):
			if absf(values[i]) >= 0.9999:
				count += 1
	return count


# --- Efectos ----------------------------------------------------------------------------------------------

## Aplica un efecto de EFFECTS. `from`/`to`: el tramo (si `to` <= `from`, todo el archivo; los fundidos
## usan medio segundo). `value`: dB de la ganancia o de normalizar, segundos del silencio, factor de
## velocidad. Devuelve el sonido nuevo, o null si el efecto no existe.
func apply_effect(effect: String, from: int, to: int, value: float = 0.0) -> SoundClip:
	var whole := to <= from
	var a := 0 if whole else clampi(from, 0, frame_count())
	var b := frame_count() if whole else clampi(to, a, frame_count())
	match effect:
		"gain":
			return with_gain(value, a, b)
		"normalize":
			return normalized(value, a, b)
		"fade_in":
			if whole:
				b = mini(roundi(DEFAULT_FADE_S * rate), frame_count())
			return faded(a, b, true)
		"fade_out":
			if whole:
				a = maxi(frame_count() - roundi(DEFAULT_FADE_S * rate), 0)
			return faded(a, b, false)
		"silence":
			return silenced(a, b)
		"reverse":
			return reversed_range(a, b)
		"trim":
			return trimmed_silence()
		"mono":
			return mono()
		"insert_silence":
			var silence := SoundClip.create(channel_count(), roundi(maxf(value, 0.0) * rate), rate)
			return replaced(from, maxi(to, from), silence)
		"speed":
			return with_speed(value, a, b)
	return null


func with_gain(db: float, from: int, to: int) -> SoundClip:
	var gain := db_to_linear(db)
	return _mapped(from, to, func(values: PackedFloat32Array) -> void:
		for i in values.size():
			values[i] *= gain)


## El tramo con su pico en `peak_db`. Si el tramo es silencio, queda igual.
func normalized(peak_db: float, from: int, to: int) -> SoundClip:
	var top := peak(from, to)
	if top <= 0.0:
		return slice(0, frame_count())
	return with_gain(linear_to_db(db_to_linear(peak_db) / top), from, to)


## Fundido con curva de coseno (suena natural) a lo largo del tramo.
func faded(from: int, to: int, fade_in: bool) -> SoundClip:
	return _mapped(from, to, func(values: PackedFloat32Array) -> void:
		var length := values.size()
		if length <= 1:
			if length == 1:
				values[0] = 0.0
			return
		for i in length:
			var t := float(i) / float(length - 1)
			var gain := 0.5 - 0.5 * cos(PI * (t if fade_in else 1.0 - t))
			values[i] *= gain)


func silenced(from: int, to: int) -> SoundClip:
	return _mapped(from, to, func(values: PackedFloat32Array) -> void: values.fill(0.0))


func reversed_range(from: int, to: int) -> SoundClip:
	return _mapped(from, to, func(values: PackedFloat32Array) -> void: values.reverse())


## Todo el archivo sin el silencio (por debajo de `silence_db`) del principio y del final, con 10 ms de
## margen y bordes suavizados (lo mismo que «Recortar silencio» de la página Ajustar).
func trimmed_silence(silence_db: float = SoundWavTools.SILENCE_DB) -> SoundClip:
	var span := sound_range(silence_db)
	if span.y <= span.x:
		return slice(0, frame_count())
	var pad := roundi(SoundWavTools.TRIM_PAD_S * rate)
	var a := maxi(span.x - pad, 0)
	var b := mini(span.y + pad, frame_count())
	var out := slice(a, b)
	var edge := mini(roundi(SoundWavTools.EDGE_FADE_S * rate), out.frame_count() / 2)
	out = out.faded(0, edge, true)
	return out.faded(out.frame_count() - edge, out.frame_count(), false)


## Primer y último cuadro (más uno) por encima de `silence_db`; (0, 0) si todo es silencio.
func sound_range(silence_db: float = SoundWavTools.SILENCE_DB) -> Vector2i:
	var threshold := db_to_linear(silence_db)
	var first := -1
	var last := -1
	for values in data:
		for i in values.size():
			if absf(values[i]) > threshold:
				if first < 0 or i < first:
					first = i
				break
		var j := values.size() - 1
		while j >= 0:
			if absf(values[j]) > threshold:
				last = maxi(last, j)
				break
			j -= 1
	if first < 0:
		return Vector2i.ZERO
	return Vector2i(first, last + 1)


func mono() -> SoundClip:
	if data.size() == 1:
		return slice(0, frame_count())
	var left := data[0]
	var right := data[1]
	var out := PackedFloat32Array()
	out.resize(left.size())
	for i in left.size():
		out[i] = (left[i] + right[i]) * 0.5
	return from_channels([out], rate)


## El tramo a `factor` de velocidad (2 = el doble de rápido, una octava más agudo, la mitad de largo).
func with_speed(factor: float, from: int, to: int) -> SoundClip:
	var speed := clampf(factor, MIN_SPEED, MAX_SPEED)
	if is_equal_approx(speed, 1.0):
		return slice(0, frame_count())
	var piece := _resampled(speed, from, to)
	return replaced(from, to, piece)


# --- Internos ---------------------------------------------------------------------------------------------

## Sonido nuevo con `work(valores)` aplicado al tramo de cada canal (sobre una copia).
func _mapped(from: int, to: int, work: Callable) -> SoundClip:
	var a := clampi(from, 0, frame_count())
	var b := clampi(to, a, frame_count())
	var channels: Array[PackedFloat32Array] = []
	for values in data:
		var piece := values.slice(a, b)
		work.call(piece)
		var out := values.slice(0, a)
		out.append_array(piece)
		out.append_array(values.slice(b))
		channels.append(out)
	return from_channels(channels, rate)


## El tramo leído a `step` cuadros por cuadro nuevo (interpolación lineal), con la misma frecuencia.
func _resampled(step: float, from: int, to: int) -> SoundClip:
	var a := clampi(from, 0, frame_count())
	var b := clampi(to, a, frame_count())
	var length := b - a
	var count := maxi(floori(float(length) / step), 1 if length > 0 else 0)
	var channels: Array[PackedFloat32Array] = []
	for values in data:
		var out := PackedFloat32Array()
		out.resize(count)
		for i in count:
			var position := a + float(i) * step
			var k := floori(position)
			var t := position - float(k)
			var v0 := values[mini(k, b - 1)]
			var v1 := values[mini(k + 1, b - 1)]
			out[i] = v0 + (v1 - v0) * t
		channels.append(out)
	return from_channels(channels, rate)
