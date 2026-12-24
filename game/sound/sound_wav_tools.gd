class_name SoundWavTools
extends RefCounted

## JUG-199 (doc 20 §9): ajustes simples de un archivo WAV para grabaciones recortadas de videos:
## recortar el silencio del principio y del final, suavizar los bordes (sin «clic»), igualar el volumen,
## fundido de salida y pasar a mono. Trabaja sobre `AudioStreamWAV` PCM de 8 o 16 bits (lo que da
## `AudioStreamWAV.load_from_file`); devuelve un sonido nuevo de 16 bits y nunca cambia el original.
## JUG-201: Ogg Vorbis y MP3 vienen comprimidos; `decode` los pasa a un WAV de 16 bits con el propio
## decodificador de Godot (`AudioStreamPlayback.mix_audio`), y desde ahí se ajustan como cualquier WAV.

## Lo que cuenta como silencio al recortar (dB respecto del máximo posible).
const SILENCE_DB: float = -45.0
## Margen que queda antes y después del sonido al recortar (s).
const TRIM_PAD_S: float = 0.01
## Bordes suavizados: fundido de entrada y de salida muy corto (s).
const EDGE_FADE_S: float = 0.008
## Igualar volumen: el pico queda en este nivel (dB).
const NORMALIZE_PEAK_DB: float = -1.0
## Fundido de salida por defecto (s).
const FADE_OUT_S: float = 0.5
## Cuadros que se piden por vez al decodificar un Ogg o MP3.
const DECODE_CHUNK: int = 4096

## Ajustes que entiende `apply` (id → nombre en palabras y ayuda).
const OPERATIONS: Dictionary = {
	"trim": ["Recortar silencio", "Quita el silencio del principio y del final (lo que está por debajo de -45 dB)."],
	"edges": ["Suavizar bordes", "Fundido muy corto al principio y al final: evita el «clic» al empezar o cortar."],
	"normalize": ["Igualar volumen", "Sube o baja todo para que el pico quede en -1 dB: así las versiones suenan parecido."],
	"fade_out": ["Fundido de salida", "El último medio segundo baja suave hasta el silencio."],
	"mono": ["Pasar a mono", "Junta los dos canales en uno: los sonidos del mundo deben ser mono."],
}


## Si `stream` se puede editar acá (WAV sin comprimir de 8 o 16 bits).
static func editable(stream: AudioStream) -> bool:
	var wav := stream as AudioStreamWAV
	return wav != null and wav.format in [AudioStreamWAV.FORMAT_8_BITS, AudioStreamWAV.FORMAT_16_BITS]


## Por qué no se puede editar, en palabras («» si se puede).
static func why_not_editable(stream: AudioStream) -> String:
	if editable(stream):
		return ""
	if stream is AudioStreamOggVorbis:
		return "Los archivos Ogg vienen comprimidos: para ajustarlo, primero «Convertir a WAV» (hace una copia WAV y guarda el original)."
	if stream is AudioStreamMP3:
		return "Los archivos MP3 vienen comprimidos: para ajustarlo, primero «Convertir a WAV» (hace una copia WAV y guarda el original)."
	if stream is AudioStreamWAV:
		return "Este WAV está comprimido (ADPCM o QOA): para ajustarlo, primero «Convertir a WAV» (hace una copia de 16 bits y guarda el original)."
	return "Este archivo no se puede editar acá."


## Si `stream` se puede pasar a un WAV editable con `decode` (Ogg, MP3 o WAV comprimido).
static func convertible(stream: AudioStream) -> bool:
	return stream != null and not editable(stream) and (stream is AudioStreamOggVorbis or stream is AudioStreamMP3 or stream is AudioStreamWAV)


## JUG-201: decodifica cualquier sonido que Godot sepa reproducir (Ogg, MP3, WAV comprimido) a un WAV
## de 16 bits sin comprimir. Usa el reproductor del propio sonido (`instantiate_playback` + `mix_audio`)
## sin pasar por la salida de audio: funciona igual con el controlador Dummy. Las muestras salen a la
## frecuencia de mezcla del motor (`AudioServer.get_mix_rate()`), remuestreadas por Godot. Queda mono si
## los dos canales son iguales. Devuelve null si no se pudo leer.
static func decode(stream: AudioStream) -> AudioStreamWAV:
	if stream == null or stream.get_length() <= 0.0:
		return null
	var source := stream.duplicate() as AudioStream
	# Sin bucle: si no, el reproductor no termina nunca.
	if "loop" in source:
		source.set("loop", false)
	if source is AudioStreamWAV:
		(source as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	var playback := source.instantiate_playback()
	if playback == null:
		return null
	var rate := roundi(AudioServer.get_mix_rate())
	var total := ceili(source.get_length() * rate)
	var frames := PackedVector2Array()
	playback.start(0.0)
	# Tope de seguridad: el largo declarado y un poco más.
	var limit := total + DECODE_CHUNK * 4
	while playback.is_playing() and frames.size() < limit:
		frames.append_array(playback.mix_audio(1.0, DECODE_CHUNK))
	playback.stop()
	if frames.size() > total:
		frames.resize(total)
	if frames.is_empty():
		return null
	var stereo := false
	for frame in frames:
		if absf(frame.x - frame.y) > 0.0001:
			stereo = true
			break
	var values := PackedFloat32Array()
	values.resize(frames.size() * (2 if stereo else 1))
	for i in frames.size():
		if stereo:
			values[i * 2] = frames[i].x
			values[i * 2 + 1] = frames[i].y
		else:
			values[i] = frames[i].x
	var like := AudioStreamWAV.new()
	like.mix_rate = rate
	return from_samples(values, like, stereo)


## Aplica el ajuste `operation` (una clave de OPERATIONS). Devuelve null si no se puede.
static func apply(stream: AudioStream, operation: String) -> AudioStreamWAV:
	if not editable(stream):
		return null
	var wav := stream as AudioStreamWAV
	match operation:
		"trim":
			return trim_silence(wav)
		"edges":
			return smooth_edges(wav)
		"normalize":
			return normalize(wav)
		"fade_out":
			return fade_out(wav)
		"mono":
			return to_mono(wav)
	return null


## Una línea con el formato: «WAV · 1,4 s · mono · 48 000 Hz».
static func describe(stream: AudioStream, path: String = "") -> String:
	if stream == null:
		return "no se pudo leer"
	var kind := path.get_extension().to_upper() if not path.is_empty() else stream.get_class().trim_prefix("AudioStream")
	var parts := PackedStringArray([kind, ("%.1f s" % stream.get_length()).replace(".", ",")])
	var wav := stream as AudioStreamWAV
	if wav != null:
		parts.append("estéreo" if wav.stereo else "mono")
		parts.append("%s Hz" % _thousands(wav.mix_rate))
	return " · ".join(parts)


## Muestras de -1 a 1, intercaladas si es estéreo.
static func samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var data := wav.data
	var out := PackedFloat32Array()
	if wav.format == AudioStreamWAV.FORMAT_16_BITS:
		var count := data.size() / 2
		out.resize(count)
		for i in count:
			out[i] = data.decode_s16(i * 2) / 32768.0
	else:
		out.resize(data.size())
		for i in data.size():
			out[i] = data.decode_s8(i) / 128.0
	return out


## Sonido nuevo de 16 bits con las muestras dadas y el formato de `like`.
static func from_samples(values: PackedFloat32Array, like: AudioStreamWAV, stereo: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(values.size() * 2)
	for i in values.size():
		data.encode_s16(i * 2, clampi(roundi(values[i] * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = like.mix_rate
	wav.stereo = stereo
	wav.data = data
	# Los puntos de bucle de antes ya no valen después de recortar.
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


static func channels(wav: AudioStreamWAV) -> int:
	return 2 if wav.stereo else 1


## Pico (0 a 1) de todas las muestras.
static func peak(wav: AudioStreamWAV) -> float:
	var top := 0.0
	for value in samples(wav):
		top = maxf(top, absf(value))
	return top


static func trim_silence(wav: AudioStreamWAV, silence_db: float = SILENCE_DB) -> AudioStreamWAV:
	var values := samples(wav)
	var ch := channels(wav)
	var frames := values.size() / ch
	var threshold := db_to_linear(silence_db)
	var first := -1
	var last := -1
	for frame in frames:
		for c in ch:
			if absf(values[frame * ch + c]) > threshold:
				if first < 0:
					first = frame
				last = frame
	if first < 0:
		# Todo es silencio: se deja como está (recortarlo dejaría un archivo vacío).
		return from_samples(values, wav, wav.stereo)
	var pad := roundi(TRIM_PAD_S * wav.mix_rate)
	first = maxi(first - pad, 0)
	last = mini(last + pad, frames - 1)
	var trimmed := values.slice(first * ch, (last + 1) * ch)
	_fade(trimmed, ch, wav.mix_rate, EDGE_FADE_S, true)
	_fade(trimmed, ch, wav.mix_rate, EDGE_FADE_S, false)
	return from_samples(trimmed, wav, wav.stereo)


static func smooth_edges(wav: AudioStreamWAV) -> AudioStreamWAV:
	var values := samples(wav)
	_fade(values, channels(wav), wav.mix_rate, EDGE_FADE_S, true)
	_fade(values, channels(wav), wav.mix_rate, EDGE_FADE_S, false)
	return from_samples(values, wav, wav.stereo)


static func normalize(wav: AudioStreamWAV, peak_db: float = NORMALIZE_PEAK_DB) -> AudioStreamWAV:
	var values := samples(wav)
	var top := 0.0
	for value in values:
		top = maxf(top, absf(value))
	if top > 0.0:
		var gain := db_to_linear(peak_db) / top
		for i in values.size():
			values[i] *= gain
	return from_samples(values, wav, wav.stereo)


static func fade_out(wav: AudioStreamWAV, seconds: float = FADE_OUT_S) -> AudioStreamWAV:
	var values := samples(wav)
	_fade(values, channels(wav), wav.mix_rate, seconds, false)
	return from_samples(values, wav, wav.stereo)


static func to_mono(wav: AudioStreamWAV) -> AudioStreamWAV:
	var values := samples(wav)
	if not wav.stereo:
		return from_samples(values, wav, false)
	var mono := PackedFloat32Array()
	mono.resize(values.size() / 2)
	for i in mono.size():
		mono[i] = (values[i * 2] + values[i * 2 + 1]) * 0.5
	return from_samples(mono, wav, false)


## Fundido de entrada (`at_start`) o de salida de `seconds`, con curva de coseno (suena natural).
static func _fade(values: PackedFloat32Array, ch: int, rate: int, seconds: float, at_start: bool) -> void:
	var frames := values.size() / ch
	var length := mini(roundi(seconds * rate), frames)
	if length <= 1:
		return
	for i in length:
		var gain := 0.5 - 0.5 * cos(PI * float(i) / float(length - 1))
		var frame := i if at_start else frames - 1 - i
		for c in ch:
			values[frame * ch + c] *= gain


static func _thousands(value: int) -> String:
	var text := str(value)
	if text.length() > 3:
		text = text.substr(0, text.length() - 3) + " " + text.substr(text.length() - 3)
	return text


# --- JUG-204: editor de audio (SoundClip) -----------------------------------------------------------------

## Profundidades que sabe escribir `wav_bytes` / `write_wav` (bits → nombre en palabras).
const EXPORT_BITS: Dictionary = {
	16: "WAV 16 bits (el normal; el que usa el juego)",
	24: "WAV 24 bits (más fino, para seguir editando)",
	32: "WAV 32 bits coma flotante (sin pérdida, pesa el doble)",
}


## Cualquier sonido que Godot sepa leer (WAV de 8/16 bits, o Ogg, MP3 y WAV comprimido decodificados)
## como SoundClip para el editor, o null.
static func to_clip(stream: AudioStream) -> SoundClip:
	if stream == null:
		return null
	var wav := stream as AudioStreamWAV
	if not editable(stream):
		wav = decode(stream)
	if wav == null:
		return null
	return SoundClip.from_interleaved(samples(wav), channels(wav), wav.mix_rate)


## El sonido del editor como AudioStreamWAV de 16 bits (lo que pasa de ±1 se recorta).
static func clip_to_wav(clip: SoundClip) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = clip.rate
	wav.stereo = clip.is_stereo()
	wav.data = pcm_bytes(clip, 16)
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


## Muestras intercaladas en bytes: 16 o 24 bits enteros (redondeados y recortados a ±1) o 32 bits
## coma flotante (tal cual).
static func pcm_bytes(clip: SoundClip, bits: int) -> PackedByteArray:
	var ch := clip.channel_count()
	var frames := clip.frame_count()
	var width := bits / 8
	var out := PackedByteArray()
	out.resize(frames * ch * width)
	for c in ch:
		var values := clip.data[c]
		var offset := c * width
		var stride := ch * width
		match bits:
			16:
				for i in frames:
					out.encode_s16(i * stride + offset, clampi(roundi(values[i] * 32768.0), -32768, 32767))
			24:
				for i in frames:
					var v := clampi(roundi(values[i] * 8388608.0), -8388608, 8388607)
					var at := i * stride + offset
					out.encode_u16(at, v & 0xFFFF)
					out.encode_s8(at + 2, v >> 16)
			_:
				for i in frames:
					out.encode_float(i * stride + offset, values[i])
	return out


## Archivo WAV entero (cabecera RIFF y datos) con 16, 24 o 32 bits (este último en coma flotante).
static func wav_bytes(clip: SoundClip, bits: int) -> PackedByteArray:
	var depth := bits if EXPORT_BITS.has(bits) else 16
	var data := pcm_bytes(clip, depth)
	var ch := clip.channel_count()
	var header := PackedByteArray()
	header.resize(44)
	header.encode_u32(0, 0x46464952) # «RIFF»
	header.encode_u32(4, 36 + data.size())
	header.encode_u32(8, 0x45564157) # «WAVE»
	header.encode_u32(12, 0x20746D66) # «fmt »
	header.encode_u32(16, 16)
	header.encode_u16(20, 3 if depth == 32 else 1)
	header.encode_u16(22, ch)
	header.encode_u32(24, clip.rate)
	header.encode_u32(28, clip.rate * ch * depth / 8)
	header.encode_u16(32, ch * depth / 8)
	header.encode_u16(34, depth)
	header.encode_u32(36, 0x61746164) # «data»
	header.encode_u32(40, data.size())
	header.append_array(data)
	return header


## Escribe el sonido como WAV de `bits` en `path`. Devuelve el error.
static func write_wav(clip: SoundClip, path: String, bits: int = 16) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(wav_bytes(clip, bits))
	file.close()
	return OK


## Lee un WAV PCM de 8, 16, 24 o 32 bits (entero o coma flotante) con precisión completa. Otros
## formatos (ADPCM, QOA) los decodifica Godot. Devuelve null si no se pudo.
static func read_wav(path: String) -> SoundClip:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var at := 12
	var format := 0
	var ch := 0
	var rate := 0
	var bits := 0
	var data_at := -1
	var data_size := 0
	while at + 8 <= bytes.size():
		var id := bytes.slice(at, at + 4).get_string_from_ascii()
		var size := bytes.decode_u32(at + 4)
		if id == "fmt " and at + 24 <= bytes.size():
			format = bytes.decode_u16(at + 8)
			ch = bytes.decode_u16(at + 10)
			rate = bytes.decode_u32(at + 12)
			bits = bytes.decode_u16(at + 22)
			# WAVE_FORMAT_EXTENSIBLE: el formato real está en el subformato.
			if format == 0xFFFE and size >= 40 and at + 8 + 26 <= bytes.size():
				format = bytes.decode_u16(at + 8 + 24)
		elif id == "data":
			data_at = at + 8
			data_size = mini(size, bytes.size() - data_at)
			break
		at += 8 + size + (size & 1)
	var known := (format == 1 and bits in [8, 16, 24, 32]) or (format == 3 and bits == 32)
	if data_at < 0 or ch < 1 or ch > 2 or rate <= 0 or not known:
		var stream := AudioStreamWAV.load_from_file(path)
		return to_clip(stream) if stream != null and stream.get_length() > 0.0 else null
	var width := bits / 8
	var frames := data_size / (width * ch)
	var clip := SoundClip.create(ch, frames, rate)
	for c in ch:
		var values := clip.data[c]
		var stride := width * ch
		var offset := data_at + c * width
		match bits:
			8:
				for i in frames:
					values[i] = (bytes[i * stride + offset] - 128) / 128.0
			16:
				for i in frames:
					values[i] = bytes.decode_s16(i * stride + offset) / 32768.0
			24:
				for i in frames:
					var p := i * stride + offset
					values[i] = ((bytes.decode_s8(p + 2) << 16) | bytes.decode_u16(p)) / 8388608.0
			32:
				if format == 3:
					for i in frames:
						values[i] = bytes.decode_float(i * stride + offset)
				else:
					for i in frames:
						values[i] = bytes.decode_s32(i * stride + offset) / 2147483648.0
		clip.data[c] = values
	return clip


## Abre cualquier archivo de sonido del disco (WAV, Ogg, MP3) para el editor, o null.
static func read_clip(path: String) -> SoundClip:
	match path.get_extension().to_lower():
		"wav":
			return read_wav(path)
		"ogg":
			return to_clip(AudioStreamOggVorbis.load_from_file(path))
		"mp3":
			return to_clip(AudioStreamMP3.load_from_file(path))
	return null
