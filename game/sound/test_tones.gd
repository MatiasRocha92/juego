class_name TestTones
extends RefCounted

## Sonidos de prueba generados por código (doc 20 §11, JUG-182). Mientras no haya grabaciones sirven
## para comprobar la demora, el lado izquierdo/derecho y los filtros, no para juzgar el realismo.
## Son siempre iguales (generador con semilla fija) y se crean una sola vez (caché).
## Formato: mono, 48 kHz, 16 bits, como pide el doc 20 para los sonidos 3D.

const MIX_RATE: int = 48000
## Pico de todos los sonidos de prueba: −1 dB (volumen igualado).
const PEAK_DB: float = -1.0
const RNG_SEED: int = 182

static var _cache: Dictionary = {}
## JUG-288: los sonidos de prueba se arman en otro hilo al empezar (ver SoundService._prepare_provisional).
static var _lock := Mutex.new()


static func _cached(key: String) -> AudioStreamWAV:
	_lock.lock()
	var stream: AudioStreamWAV = _cache.get(key)
	_lock.unlock()
	return stream


## Golpe de explosión de prueba: chasquido inicial, ruido que se apaga y un golpe grave que baja de
## tono. Dura 1,4 s. `variant` (0, 1, 2…) da grabaciones distintas: otro ruido, otra cola y otro
## golpe grave, para oír que el sistema no repite la misma (S-1b).
static func boom(variant: int = 0) -> AudioStreamWAV:
	var key := "boom" if variant == 0 else "boom_%d" % variant
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 31 * variant
	var count := roundi(1.4 * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var low := 0.0
	var phase := 0.0
	var rumble_decay := 0.28 * (1.0 + 0.18 * (variant % 3))
	var crack_gain := 0.8 - 0.2 * (variant % 2)
	var thump_top := 38.0 + 8.0 * (variant % 3)
	for i in count:
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		# Ruido con un filtro simple de un polo (más grave que el ruido blanco).
		low += (noise - low) * 0.18
		var crack := noise * exp(-t / 0.012)
		var rumble := low * 2.2 * exp(-t / rumble_decay)
		# Golpe grave: de unos 70 Hz a 32 Hz.
		var frequency := 32.0 + thump_top * exp(-t / 0.15)
		phase += TAU * frequency / MIX_RATE
		var thump := sin(phase) * exp(-t / 0.35) * (1.0 - exp(-t / 0.004))
		samples[i] = crack * crack_gain + rumble + thump * 0.9
	return _store(key, samples)


## Disparo de prueba de 0,4 s: chasquido seco, ruido medio que se apaga y una cola grave corta.
## `variant` cambia el ruido y la caída (S-1b: variantes que no se repiten).
static func shot(variant: int = 0) -> AudioStreamWAV:
	var key := "shot_%d" % variant
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 101 + 13 * variant
	var count := roundi(0.4 * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var mid := 0.0
	var low := 0.0
	var body_decay := 0.035 * (1.0 + 0.25 * (variant % 3))
	for i in count:
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		mid += (noise - mid) * 0.45
		low += (noise - low) * 0.06
		samples[i] = noise * exp(-t / 0.004) + mid * 1.6 * exp(-t / body_decay) + low * 3.0 * exp(-t / 0.12)
	return _store(key, samples)


## Crack supersónico de prueba (S-2): un latigazo muy corto (onda en N de 1 ms) y un siseo agudo de
## 25 ms. Seco y agudo, sin cuerpo grave.
static func crack(variant: int = 0) -> AudioStreamWAV:
	var key := "crack_%d" % variant
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 201 + 7 * variant
	var count := roundi(0.06 * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var n_wave := 0.0008 + 0.0002 * (variant % 3)
	var prev := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		var wave := 0.0
		if t < n_wave:
			wave = 1.0 - 2.0 * t / n_wave
		var noise := rng.randf_range(-1.0, 1.0)
		# Siseo: ruido con los graves quitados (diferencia entre muestras).
		var hiss := (noise - prev) * 0.5 * exp(-t / 0.008)
		prev = noise
		samples[i] = wave + hiss
	return _store(key, samples)


## Mecánica del arma de prueba (S-2): «clic-clac» metálico de 0,12 s (dos golpecitos con zumbido).
static func mech(variant: int = 0) -> AudioStreamWAV:
	var key := "mech_%d" % variant
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 301 + 5 * variant
	var count := roundi(0.12 * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var ring := 2400.0 + 300.0 * (variant % 3)
	for i in count:
		var t := float(i) / MIX_RATE
		var value := 0.0
		for hit_at in [0.0, 0.055]:
			var dt: float = t - hit_at
			if dt >= 0.0:
				value += (rng.randf_range(-0.6, 0.6) + sin(TAU * ring * dt)) * exp(-dt / 0.006)
		samples[i] = value
	return _store(key, samples)


## Impacto de bala de prueba según el material (S-2): tierra (golpe sordo), ladrillo y hormigón
## (chasquido con polvo), metal (golpe que zumba), madera (golpe hueco), cuerpo (golpe apagado).
static func impact(material: String, variant: int = 0) -> AudioStreamWAV:
	var key := "impact_%s_%d" % [material, variant]
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 401 + 11 * variant + material.hash() % 1000
	var seconds := 0.25
	var count := roundi(seconds * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	# Filtro de un polo: cuanto menor, más grave el ruido.
	var smooth := {"dirt": 0.08, "body": 0.05, "wood": 0.25, "brick": 0.5, "concrete": 0.7, "metal": 0.6}.get(material, 0.2) as float
	var decay := {"dirt": 0.05, "body": 0.03, "wood": 0.04, "brick": 0.035, "concrete": 0.03, "metal": 0.08}.get(material, 0.04) as float
	var tone_hz := {"metal": 1800.0 + 150.0 * variant, "wood": 320.0 + 30.0 * variant}.get(material, 0.0) as float
	var low := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * smooth
		var value := low * exp(-t / (decay * (1.0 + 0.2 * variant)))
		if tone_hz > 0.0:
			value += 0.6 * sin(TAU * tone_hz * t) * exp(-t / (decay * 2.0))
		# Polvo y cascotes que siguen cayendo en ladrillo y hormigón.
		if material == "brick" or material == "concrete":
			value += noise * 0.15 * exp(-t / 0.09)
		samples[i] = value
	return _store(key, samples)


## Fondo de tiroteo lejano en bucle (S-2): 4 s de estampidos apagados a ritmo irregular (unos 12 por
## segundo), para el «tiroteo de fondo». Empieza y termina en silencio: el bucle no hace clic.
static func firefight_bed() -> AudioStreamWAV:
	var ready := _cached("firefight_bed")
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 501
	var seconds := 4.0
	var count := roundi(seconds * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var at := 0.02
	while at < seconds - 0.3:
		var start := roundi(at * MIX_RATE)
		var low := 0.0
		var level := rng.randf_range(0.3, 1.0)
		var decay := rng.randf_range(0.05, 0.12)
		for i in roundi(0.3 * MIX_RATE):
			var t := float(i) / MIX_RATE
			low += (rng.randf_range(-1.0, 1.0) - low) * 0.06
			samples[start + i] += low * level * exp(-t / decay)
		at += rng.randf_range(0.02, 0.15)
	var stream := _store("firefight_bed", samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream


## Tierra y escombros que caen después de una explosión (S-3): 1,6 s de piedritas (chasquidos sueltos
## cada vez más espaciados) sobre un rumor grave. Empieza suave: no tapa el golpe de la explosión.
static func debris(variant: int = 0) -> AudioStreamWAV:
	var key := "debris_%d" % variant
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 601 + 13 * variant
	var seconds := 1.6
	var count := roundi(seconds * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var low := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.03
		samples[i] = low * 0.8 * minf(t / 0.08, 1.0) * exp(-t / 0.5)
	# Piedritas: más al principio, más pocas al final.
	var at := 0.05
	while at < seconds - 0.05:
		var start := roundi(at * MIX_RATE)
		var level := rng.randf_range(0.2, 0.7) * exp(-at / 0.8)
		for i in roundi(0.012 * MIX_RATE):
			var t := float(i) / MIX_RATE
			samples[start + i] += rng.randf_range(-1.0, 1.0) * level * exp(-t / 0.003)
		at += rng.randf_range(0.005, 0.03) * (1.0 + 4.0 * at)
	return _store(key, samples)


## Silbido de un proyectil que llega (S-3): 2,5 s de un tono que baja (de ~1300 a ~450 Hz, como el
## efecto Doppler) y crece a medida que se acerca. Termina justo cuando cae: la explosión lo tapa.
const WHISTLE_SECONDS: float = 2.5


static func whistle(variant: int = 0) -> AudioStreamWAV:
	var key := "whistle_%d" % variant
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 701 + 3 * variant
	var count := roundi(WHISTLE_SECONDS * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var start_hz := 1300.0 + 80.0 * variant
	var end_hz := 450.0 + 30.0 * variant
	var phase := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		var x := t / WHISTLE_SECONDS
		phase += TAU * lerpf(start_hz, end_hz, x * x) / MIX_RATE
		var level := 0.05 + 0.95 * pow(x, 3.0)
		var fade_out := minf((WHISTLE_SECONDS - t) / 0.02, 1.0)
		samples[i] = (sin(phase) + rng.randf_range(-0.15, 0.15)) * level * fade_out
	return _store(key, samples)


## Cohete que llega (S-3, Grad): 2,5 s de un soplido rasposo que crece, en vez del silbido.
static func rocket_incoming(variant: int = 0) -> AudioStreamWAV:
	var key := "rocket_incoming_%d" % variant
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 751 + 3 * variant
	var count := roundi(WHISTLE_SECONDS * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var low := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		var x := t / WHISTLE_SECONDS
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * lerpf(0.5, 0.15, x)
		var level := 0.05 + 0.95 * pow(x, 2.5)
		var fade_out := minf((WHISTLE_SECONDS - t) / 0.02, 1.0)
		samples[i] = low * level * fade_out * 1.5
	return _store(key, samples)


## Disparo de la pieza (S-3) según `ExplosiveDefinition.LaunchKind`: mortero (un «tunk» hueco y
## corto), cañón (un estampido grave y largo) o lanzacohetes (un rugido que sube y baja).
static func launch(kind: int, variant: int = 0) -> AudioStreamWAV:
	var key := "launch_%d_%d" % [kind, variant]
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 801 + 17 * kind + 5 * variant
	var seconds := {ExplosiveDefinition.LaunchKind.MORTAR: 0.8, ExplosiveDefinition.LaunchKind.ROCKET: 1.8}.get(kind, 2.2) as float
	var count := roundi(seconds * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var low := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var value := 0.0
		match kind:
			ExplosiveDefinition.LaunchKind.MORTAR:
				low += (noise - low) * 0.1
				value = (0.8 * sin(TAU * (110.0 + 10.0 * variant) * t) + low) * exp(-t / 0.09)
			ExplosiveDefinition.LaunchKind.ROCKET:
				low += (noise - low) * 0.25
				var swell := sin(PI * minf(t / seconds, 1.0))
				value = low * swell * (0.7 + 0.3 * sin(TAU * 13.0 * t))
			_:
				low += (noise - low) * 0.04
				value = low * 2.5 * minf(t / 0.004, 1.0) * exp(-t / 0.45)
		samples[i] = value
	return _store(key, samples)


## JUG-251: motor de prueba en bucle (2 s): zumbido grave de un diésel (encendidos a ~32 Hz con armónicos) y
## algo de ruido. El sistema le cambia el tono y el volumen con la marcha. Provisional: no es una grabación.
static func engine_loop() -> AudioStreamWAV:
	var ready := _cached("engine_loop")
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 1201
	var count := 2 * MIX_RATE
	var fade := roundi(0.1 * MIX_RATE)
	var raw := PackedFloat32Array()
	raw.resize(count + fade)
	var low := 0.0
	for i in raw.size():
		var t := float(i) / MIX_RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.05
		var firing := 32.0
		var value := 0.0
		for h in 6:
			value += sin(TAU * firing * (h + 1) * t + h * 0.7) / (h + 1.5)
		# Golpeteo de los cilindros: el volumen late a la frecuencia de encendido / 2.
		value *= 0.75 + 0.25 * sin(TAU * firing * 0.5 * t)
		raw[i] = value * 0.6 + low * 1.8
	return _store_loop("engine_loop", raw, count, fade)


## JUG-251: orugas de prueba en bucle (2 s): golpeteo metálico de los eslabones (14 golpes por segundo) y chirrido.
static func tracks_loop() -> AudioStreamWAV:
	var ready := _cached("tracks_loop")
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 1301
	var count := 2 * MIX_RATE
	var fade := roundi(0.05 * MIX_RATE)
	var raw := PackedFloat32Array()
	raw.resize(count + fade)
	var period := MIX_RATE / 14
	var mid := 0.0
	for i in raw.size():
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		mid += (noise - mid) * 0.4
		var since := float(i % period) / MIX_RATE
		var clank := (mid * 1.2 + 0.5 * sin(TAU * 1700.0 * t)) * exp(-since / 0.012)
		var squeal := 0.08 * sin(TAU * (2300.0 + 120.0 * sin(TAU * 0.7 * t)) * t)
		raw[i] = clank + squeal + noise * 0.05
	return _store_loop("tracks_loop", raw, count, fade)


## JUG-291: neumáticos de prueba en bucle (2 s): rodadura grave y zumbido suave de los tacos.
static func tires_loop() -> AudioStreamWAV:
	var ready := _cached("tires_loop")
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 1601
	var count := 2 * MIX_RATE
	var fade := roundi(0.05 * MIX_RATE)
	var raw := PackedFloat32Array()
	raw.resize(count + fade)
	var low := 0.0
	var mid := 0.0
	for i in raw.size():
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.05
		mid += (noise - mid) * 0.25
		raw[i] = low * 2.2 + mid * 0.18 * (0.6 + 0.4 * sin(TAU * 42.0 * t)) + 0.05 * sin(TAU * 84.0 * t)
	return _store_loop("tires_loop", raw, count, fade)


## JUG-293: goma suelta de prueba en bucle (2 s): golpes blandos contra el suelo y el guardabarros.
static func tire_flap_loop() -> AudioStreamWAV:
	var ready := _cached("tire_flap_loop")
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 1701
	var count := 2 * MIX_RATE
	var fade := roundi(0.05 * MIX_RATE)
	var raw := PackedFloat32Array()
	raw.resize(count + fade)
	var period := MIX_RATE / 5
	var low := 0.0
	for i in raw.size():
		var since := float(i % period) / MIX_RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.09
		var slap := (sin(TAU * 62.0 * since) * 0.7 + low * 2.4) * exp(-since / 0.045)
		raw[i] = slap + low * 0.3
	return _store_loop("tire_flap_loop", raw, count, fade)


## JUG-293: llanta de acero de prueba en bucle (2 s): raspado áspero con un zumbido metálico.
static func rim_loop() -> AudioStreamWAV:
	var ready := _cached("rim_loop")
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 1801
	var count := 2 * MIX_RATE
	var fade := roundi(0.05 * MIX_RATE)
	var raw := PackedFloat32Array()
	raw.resize(count + fade)
	var low := 0.0
	var mid := 0.0
	for i in raw.size():
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.12
		mid += (noise - mid) * 0.5
		raw[i] = (mid - low) * 0.55 * (0.7 + 0.3 * sin(TAU * 11.0 * t)) + 0.12 * sin(TAU * 640.0 * t) * (0.6 + 0.4 * sin(TAU * 3.0 * t)) + low * 0.8
	return _store_loop("rim_loop", raw, count, fade)


## JUG-293: goma que revienta (0,8 s): estallido seco y soplido.
static func tire_burst() -> AudioStreamWAV:
	var ready := _cached("tire_burst")
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 1901
	var samples := PackedFloat32Array()
	samples.resize(roundi(0.8 * MIX_RATE))
	var low := 0.0
	for i in samples.size():
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.2
		samples[i] = noise * 0.8 * exp(-t / 0.012) + (low * 1.6 + sin(TAU * 85.0 * t) * 0.6) * exp(-t / 0.07) + (noise - low) * 0.2 * exp(-t / 0.22)
	return _store("tire_burst", samples)


## JUG-293: aire que se escapa (1,4 s).
static func tire_hiss() -> AudioStreamWAV:
	var ready := _cached("tire_hiss")
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 2001
	var samples := PackedFloat32Array()
	samples.resize(roundi(1.4 * MIX_RATE))
	var low := 0.0
	for i in samples.size():
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.35
		samples[i] = (noise - low) * 0.45 * minf(t / 0.01, 1.0) * exp(-t / 0.5)
	return _store("tire_hiss", samples)


## JUG-251: rugido de prueba (3 s): la munición que se quema adentro de un vehículo (soplete grave que late).
static func roar(variant: int = 0) -> AudioStreamWAV:
	var key := "roar_%d" % variant
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 1401 + 7 * variant
	var count := 3 * MIX_RATE
	var samples := PackedFloat32Array()
	samples.resize(count)
	var low := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.12
		var swell := minf(t / 0.08, 1.0) * exp(-t / 1.6)
		samples[i] = low * swell * (0.7 + 0.3 * sin(TAU * (6.0 + variant) * t))
	return _store(key, samples)


## JUG-251: «pop» de prueba del lanzagranadas de humo (0,3 s): golpe hueco y corto.
static func smoke_pop(variant: int = 0) -> AudioStreamWAV:
	var key := "smoke_pop_%d" % variant
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 1501 + 3 * variant
	var count := roundi(0.3 * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var low := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.2
		samples[i] = (0.9 * sin(TAU * (180.0 + 15.0 * variant) * t) + low) * exp(-t / 0.05)
	return _store(key, samples)


## Chasquido de 30 ms (ruido blanco que se apaga): el disparo de prueba.
static func click() -> AudioStreamWAV:
	var ready := _cached("click")
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 1
	var count := roundi(0.03 * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		samples[i] = rng.randf_range(-1.0, 1.0) * exp(-float(i) / MIX_RATE / 0.006)
	return _store("click", samples)


## Ruido blanco parejo de `seconds` segundos (para medir agudos y lados en los experimentos).
static func noise(seconds: float = 1.0) -> AudioStreamWAV:
	var key := "noise_%d" % roundi(seconds * 1000.0)
	var ready := _cached(key)
	if ready != null:
		return ready
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 2
	var count := roundi(seconds * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		samples[i] = rng.randf_range(-1.0, 1.0)
	return _store(key, samples)


## Tono puro de `frequency` Hz.
static func tone(frequency: float = 440.0, seconds: float = 0.5) -> AudioStreamWAV:
	var key := "tone_%d_%d" % [roundi(frequency), roundi(seconds * 1000.0)]
	var ready := _cached(key)
	if ready != null:
		return ready
	var count := roundi(seconds * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		samples[i] = sin(TAU * frequency * i / MIX_RATE)
	return _store(key, samples)


## Arma el `AudioStreamWAV` (16 bits, mono) con el pico en PEAK_DB y un fundido de 5 ms en los bordes
## para que no haga clic.
static func _store(key: String, samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
	var scale := db_to_linear(PEAK_DB) / maxf(peak, 0.000001)
	var fade := roundi(0.005 * MIX_RATE)
	var count := samples.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var edge := minf(1.0, minf(float(i) / fade, float(count - 1 - i) / fade))
		data.encode_s16(i * 2, clampi(roundi(samples[i] * scale * edge * 32767.0), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	_lock.lock()
	_cache[key] = stream
	_lock.unlock()
	return stream


## JUG-251: como `_store`, pero para un bucle sin costura: `raw` trae `count + fade` muestras y el final se funde
## sobre el principio (sin fundido a cero en los bordes).
static func _store_loop(key: String, raw: PackedFloat32Array, count: int, fade: int) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		samples[i] = raw[i]
	for i in fade:
		var a := float(i) / fade
		samples[i] = raw[i] * a + raw[count + i] * (1.0 - a)
	var peak := 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
	var scale := db_to_linear(PEAK_DB) / maxf(peak, 0.000001)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, clampi(roundi(samples[i] * scale * 32767.0), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	_lock.lock()
	_cache[key] = stream
	_lock.unlock()
	return stream
