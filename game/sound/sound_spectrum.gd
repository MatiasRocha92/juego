class_name SoundSpectrum
extends RefCounted

## JUG-208: el espectro de un sonido (qué frecuencias suenan en cada momento) para dibujarlo en el
## editor: una grilla de `columns` momentos por `bins` franjas de frecuencia, con valores de 0 a 1.
## - Las franjas van en escala logarítmica de 20 Hz a la mitad de la frecuencia de muestreo (cada
##   octava ocupa lo mismo, como lo oye el oído).
## - Cada columna es una FFT (transformada rápida de Fourier: separa el sonido en frecuencias) de un
##   trozo con ventana Hann (bordes suaves), centrado en ese momento. Estéreo se mezcla a mono.
## - 1 = lo más fuerte de todo el sonido; 0 = RANGE_DB por debajo o menos.
## Solo datos: se puede calcular en WorkerThreadPool.

const MIN_HZ: float = 20.0
const RANGE_DB: float = 90.0
## Tamaño de la FFT: 1024 muestras (21 ms a 48 kHz: resolución de 47 Hz); 512 por debajo de 32 kHz.
const FFT_SIZE: int = 1024
const FFT_SIZE_LOW_RATE: int = 512


## `columns × bins` valores de 0 a 1, columna por columna: primero las `bins` franjas de la columna 0
## (de la más grave a la más aguda), después las de la columna 1, etc.
static func compute(clip: SoundClip, columns: int, bins: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if columns <= 0 or bins <= 0:
		return out
	out.resize(columns * bins)
	if clip == null or clip.is_empty():
		return out
	var samples := clip.mono().data[0] if clip.is_stereo() else clip.data[0]
	var n := samples.size()
	var size := FFT_SIZE if clip.rate >= 32000 else FFT_SIZE_LOW_RATE
	var half := size / 2
	var hann := PackedFloat32Array()
	hann.resize(size)
	for k in size:
		hann[k] = 0.5 - 0.5 * cos(TAU * float(k) / float(size))
	# Tablas de la FFT compleja de `half` puntos (la real de `size` se arma con ella).
	var levels := 0
	while (1 << levels) < half:
		levels += 1
	var reverse := PackedInt32Array()
	reverse.resize(half)
	for i in half:
		var r := 0
		for b in levels:
			if i & (1 << b):
				r |= 1 << (levels - 1 - b)
		reverse[i] = r
	var cos_table := PackedFloat64Array()
	var sin_table := PackedFloat64Array()
	cos_table.resize(half)
	sin_table.resize(half)
	for k in half:
		cos_table[k] = cos(TAU * float(k) / float(half))
		sin_table[k] = sin(TAU * float(k) / float(half))
	var unpack_cos := PackedFloat64Array()
	var unpack_sin := PackedFloat64Array()
	unpack_cos.resize(half + 1)
	unpack_sin.resize(half + 1)
	for k in half + 1:
		unpack_cos[k] = cos(TAU * float(k) / float(size))
		unpack_sin[k] = sin(TAU * float(k) / float(size))
	# Qué renglones de la FFT caen en cada franja. Las franjas graves son más angostas que la
	# resolución (47 Hz) y tienen uno o ningún renglón: ahí el nivel se interpola en dB entre los dos
	# renglones vecinos y, si uno de ellos es un máximo (un tono), con la parábola por ese máximo y sus
	# vecinos (con ventana Hann su cima cae en la frecuencia real del tono).
	var spacing := float(clip.rate) / float(size)
	var first := PackedInt32Array()
	var last := PackedInt32Array()
	var center := PackedFloat32Array()
	first.resize(bins)
	last.resize(bins)
	center.resize(bins)
	var narrow_top := 0
	for b in bins:
		var lo := _edge(b, bins, clip.rate) / spacing
		var hi := _edge(b + 1, bins, clip.rate) / spacing
		first[b] = clampi(ceili(lo), 0, half)
		last[b] = clampi(ceili(hi) - 1, -1, half)
		center[b] = clampf(bin_frequency(b, bins, clip.rate) / spacing, 0.0, float(half))
		if last[b] <= first[b]:
			narrow_top = maxi(narrow_top, mini(roundi(center[b]) + 2, half))
	var re := PackedFloat64Array()
	var im := PackedFloat64Array()
	re.resize(half)
	im.resize(half)
	var power := PackedFloat64Array()
	power.resize(half + 1)
	var level := PackedFloat64Array()
	level.resize(narrow_top + 1)
	var to_db := 10.0 / log(10.0)
	var top := -INF
	for column in columns:
		var middle := roundi((float(column) + 0.5) * float(n) / float(columns))
		var start := middle - half
		if start >= 0 and start + size <= n:
			for m in half:
				var i0 := start + m * 2
				var j := reverse[m]
				re[j] = samples[i0] * hann[m * 2]
				im[j] = samples[i0 + 1] * hann[m * 2 + 1]
		else:
			for m in half:
				var i0 := start + m * 2
				var j := reverse[m]
				re[j] = samples[i0] * hann[m * 2] if i0 >= 0 and i0 < n else 0.0
				im[j] = samples[i0 + 1] * hann[m * 2 + 1] if i0 + 1 >= 0 and i0 + 1 < n else 0.0
		_fft_in_place(re, im, cos_table, sin_table)
		# De la FFT compleja de `half` puntos a la real de `size`.
		power[0] = (re[0] + im[0]) * (re[0] + im[0])
		power[half] = (re[0] - im[0]) * (re[0] - im[0])
		for k in range(1, half):
			var zr := re[k]
			var zi := im[k]
			var cr := re[half - k]
			var ci := -im[half - k]
			var odd_r := 0.5 * (zi - ci)
			var odd_i := -0.5 * (zr - cr)
			var wr := unpack_cos[k]
			var wi := -unpack_sin[k]
			var xr := 0.5 * (zr + cr) + wr * odd_r - wi * odd_i
			var xi := 0.5 * (zi + ci) + wr * odd_i + wi * odd_r
			power[k] = xr * xr + xi * xi
		for k in narrow_top + 1:
			level[k] = to_db * log(power[k] + 1e-20)
		var base := column * bins
		for b in bins:
			var db := 0.0
			if last[b] > first[b]:
				var p := 0.0
				for k in range(first[b], last[b] + 1):
					p = maxf(p, power[k])
				db = to_db * log(p + 1e-20)
			else:
				var at := center[b]
				var k_lo := clampi(floori(at), 0, half - 1)
				db = level[k_lo] + (level[k_lo + 1] - level[k_lo]) * (at - float(k_lo))
				for side in 2:
					var kc := k_lo + side
					if kc < 1 or kc > half - 1:
						continue
					var ym := level[kc - 1]
					var y0 := level[kc]
					var yp := level[kc + 1]
					var curve := ym - 2.0 * y0 + yp
					if y0 < ym or y0 < yp or curve >= 0.0:
						continue
					var x := at - float(kc)
					var vertex_x := 0.5 * (ym - yp) / curve
					var vertex_y := y0 - 0.25 * (ym - yp) * vertex_x
					db = maxf(db, minf(y0 + 0.5 * x * (yp - ym) + 0.5 * x * x * curve, vertex_y))
			out[base + b] = db
			top = maxf(top, db)
	var floor_db := top - RANGE_DB
	for i in out.size():
		out[i] = clampf((out[i] - floor_db) / RANGE_DB, 0.0, 1.0)
	return out


## Frecuencia central (Hz) de la franja `bin` de `bins` (escala logarítmica de 20 Hz a la mitad de
## `sample_rate`).
static func bin_frequency(bin: int, bins: int, sample_rate: int) -> float:
	var nyquist := 0.5 * float(sample_rate)
	return MIN_HZ * pow(nyquist / MIN_HZ, (float(bin) + 0.5) / float(maxi(bins, 1)))


## Borde inferior (Hz) de la franja `bin` (el superior es el inferior de la siguiente).
static func _edge(bin: int, bins: int, sample_rate: int) -> float:
	var nyquist := 0.5 * float(sample_rate)
	return MIN_HZ * pow(nyquist / MIN_HZ, float(bin) / float(maxi(bins, 1)))


## FFT compleja sobre datos ya ordenados por bit invertido: una etapa de a 2 (sin multiplicar) y
## después etapas de a 4 (dos etapas de a 2 juntas: la mitad de lecturas y escrituras y 3
## multiplicaciones en vez de 4); si sobra una etapa, va de a 2. `cos_table`/`sin_table`: el círculo
## entero en `re.size()` pasos.
static func _fft_in_place(re: PackedFloat64Array, im: PackedFloat64Array, cos_table: PackedFloat64Array, sin_table: PackedFloat64Array) -> void:
	var n := re.size()
	var a := 0
	while a < n:
		var ar := re[a]
		var ai := im[a]
		var br := re[a + 1]
		var bi := im[a + 1]
		re[a] = ar + br
		im[a] = ai + bi
		re[a + 1] = ar - br
		im[a + 1] = ai - bi
		a += 2
	var current := 2
	while current * 4 <= n:
		var group := current * 4
		var step := n / group
		for j in current:
			var k1 := j * step * 2
			var k2 := j * step
			var k3 := j * step * 3
			var w1r := cos_table[k1]
			var w1i := -sin_table[k1]
			var w2r := cos_table[k2]
			var w2i := -sin_table[k2]
			var w3r := cos_table[k3]
			var w3i := -sin_table[k3]
			var i0 := j
			while i0 < n:
				var i1 := i0 + current
				var i2 := i1 + current
				var i3 := i2 + current
				var xr := re[i1]
				var xi := im[i1]
				var br := w1r * xr - w1i * xi
				var bi := w1r * xi + w1i * xr
				xr = re[i2]
				xi = im[i2]
				var cr := w2r * xr - w2i * xi
				var ci := w2r * xi + w2i * xr
				xr = re[i3]
				xi = im[i3]
				var dr := w3r * xr - w3i * xi
				var di := w3r * xi + w3i * xr
				var ar := re[i0]
				var ai := im[i0]
				var a1r := ar + br
				var a1i := ai + bi
				var b1r := ar - br
				var b1i := ai - bi
				var t1r := cr + dr
				var t1i := ci + di
				var t2r := cr - dr
				var t2i := ci - di
				re[i0] = a1r + t1r
				im[i0] = a1i + t1i
				re[i2] = a1r - t1r
				im[i2] = a1i - t1i
				re[i1] = b1r + t2i
				im[i1] = b1i - t2r
				re[i3] = b1r - t2i
				im[i3] = b1i + t2r
				i0 += group
		current = group
	if current < n:
		var half := current
		for j in half:
			var wr := cos_table[j]
			var wi := -sin_table[j]
			var b := j + half
			var br := re[b]
			var bi := im[b]
			var tr := wr * br - wi * bi
			var ti := wr * bi + wi * br
			var ar := re[j]
			var ai := im[j]
			re[b] = ar - tr
			im[b] = ai - ti
			re[j] = ar + tr
			im[j] = ai + ti
