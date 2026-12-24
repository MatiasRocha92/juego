class_name SoundPeaks
extends RefCounted

## JUG-204: resumen de la forma de onda para dibujarla rápido aunque el archivo dure minutos: el mínimo
## y el máximo de cada bloque de BLOCK cuadros, por canal. Con el zoom alejado cada píxel junta bloques;
## de cerca se leen las muestras. Se calcula una vez por cada cambio del sonido (en otro hilo si es largo).

const BLOCK: int = 256

var clip: SoundClip
## Por canal: mínimos y máximos de cada bloque.
var mins: Array[PackedFloat32Array] = []
var maxs: Array[PackedFloat32Array] = []


static func build(source: SoundClip) -> SoundPeaks:
	var peaks := SoundPeaks.new()
	peaks.clip = source
	var frames := source.frame_count()
	var blocks := ceili(float(frames) / float(BLOCK))
	for values in source.data:
		var low := PackedFloat32Array()
		var high := PackedFloat32Array()
		low.resize(blocks)
		high.resize(blocks)
		for b in blocks:
			var lo := values[b * BLOCK]
			var hi := lo
			var end := mini((b + 1) * BLOCK, frames)
			for i in range(b * BLOCK, end):
				var v := values[i]
				if v < lo:
					lo = v
				if v > hi:
					hi = v
			low[b] = lo
			high[b] = hi
		peaks.mins.append(low)
		peaks.maxs.append(high)
	return peaks


## Mínimo y máximo del canal `channel` entre los cuadros [from, to), como Vector2(mín, máx).
func range_of(channel: int, from: int, to: int) -> Vector2:
	var frames := clip.frame_count()
	var a := clampi(from, 0, frames)
	var b := clampi(to, a, frames)
	if b <= a:
		if a < frames:
			var v := clip.data[channel][a]
			return Vector2(v, v)
		return Vector2.ZERO
	var lo := INF
	var hi := -INF
	var values := clip.data[channel]
	if b - a < BLOCK / 2:
		for i in range(a, b):
			var v := values[i]
			lo = minf(lo, v)
			hi = maxf(hi, v)
		return Vector2(lo, hi)
	# Bloques enteros que tocan el tramo (los bordes se redondean a un bloque: no se nota al dibujar).
	var low := mins[channel]
	var high := maxs[channel]
	var first_block := a / BLOCK
	var last_block := maxi(ceili(float(b) / BLOCK), first_block + 1)
	for k in range(first_block, mini(last_block, low.size())):
		lo = minf(lo, low[k])
		hi = maxf(hi, high[k])
	return Vector2(lo, hi)


## Pico (valor absoluto más alto) entre [from, to) de todos los canales, con la precisión de los bloques.
func peak_of(from: int, to: int) -> float:
	var top := 0.0
	for c in clip.channel_count():
		var span := range_of(c, from, to)
		top = maxf(top, maxf(absf(span.x), absf(span.y)))
	return top
