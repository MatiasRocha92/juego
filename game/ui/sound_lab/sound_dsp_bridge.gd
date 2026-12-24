class_name SoundDspBridge
extends RefCounted

## JUG-207: llega a las funciones de audio que escribe otro módulo (JUG-208) sin depender de ellas al
## compilar: `SoundDsp` (ecualizar, cambiar velocidad sin cambiar el tono y tono sin cambiar el largo),
## `SoundSpectrum` (espectrograma) y `SoundQuality` (avisos de calidad). Busca cada clase por su ruta y
## comprueba que tenga la función; si falta, quien llama avisa en español y no hay errores del motor.
## `resolve()` se llama en el hilo principal; `invoke()` puede correr en otro hilo (son solo datos).

const DSP_PATH: String = "res://game/sound/sound_dsp.gd"
const SPECTRUM_PATH: String = "res://game/sound/sound_spectrum.gd"
const QUALITY_PATH: String = "res://game/sound/sound_quality.gd"
## Función → archivo donde vive.
const FUNCTIONS: Dictionary = {
	&"equalize": DSP_PATH,
	&"time_stretch": DSP_PATH,
	&"pitch_shift": DSP_PATH,
	&"compute": SPECTRUM_PATH,
	&"bin_frequency": SPECTRUM_PATH,
	&"analyze": QUALITY_PATH,
}
## Qué hace cada función, para el aviso si falta.
const FEATURE_NAMES: Dictionary = {
	&"equalize": "el ecualizador",
	&"time_stretch": "«Cambiar velocidad sin cambiar el tono»",
	&"pitch_shift": "«Cambiar tono sin cambiar el largo»",
	&"compute": "la vista de espectro",
	&"bin_frequency": "la vista de espectro",
	&"analyze": "los avisos de calidad",
}

## Pruebas: otra ruta para una función (`&"equalize"` → "user://…/falso.gd"). Vacío en el juego.
static var overrides: Dictionary = {}


## La clase que tiene `function` (cargada y válida), o null si todavía no está.
static func resolve(function: StringName) -> Script:
	var path := str(overrides.get(function, FUNCTIONS.get(function, "")))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var script := load(path) as Script
	if script == null or not script.can_instantiate():
		return null
	for method in script.get_script_method_list():
		if StringName(method["name"]) == function:
			return script
	return null


static func available(function: StringName) -> bool:
	return resolve(function) != null


## Llama `function` de `script` con `args` (estática o, si no, en una instancia que se libera).
static func invoke(script: Script, function: StringName, args: Array) -> Variant:
	if script == null:
		return null
	var is_static := false
	for method in script.get_script_method_list():
		if StringName(method["name"]) == function:
			is_static = (int(method["flags"]) & METHOD_FLAG_STATIC) != 0
			break
	if is_static:
		return script.callv(function, args)
	var instance: Object = script.new()
	var result: Variant = instance.callv(function, args)
	if not instance is RefCounted:
		instance.free()
	return result


## Aviso en palabras si falta una función.
static func missing_text(function: StringName) -> String:
	return "Todavía no está %s en el juego (lo hace otra parte del proyecto): no se cambió nada. Probá de nuevo más tarde." % FEATURE_NAMES.get(function, "esa herramienta")


# --- Atajos con la firma de cada función (devuelven null o vacío si falta) ------------------------------

static func equalize(script: Script, clip: SoundClip, low_db: float, mid_db: float, high_db: float, highpass_hz: float, lowpass_hz: float) -> SoundClip:
	return invoke(script, &"equalize", [clip, low_db, mid_db, high_db, highpass_hz, lowpass_hz]) as SoundClip


static func time_stretch(script: Script, clip: SoundClip, factor: float) -> SoundClip:
	return invoke(script, &"time_stretch", [clip, factor]) as SoundClip


static func pitch_shift(script: Script, clip: SoundClip, semitones: float) -> SoundClip:
	return invoke(script, &"pitch_shift", [clip, semitones]) as SoundClip


static func spectrum(script: Script, clip: SoundClip, columns: int, bins: int) -> PackedFloat32Array:
	var result: Variant = invoke(script, &"compute", [clip, columns, bins])
	return result if result is PackedFloat32Array else PackedFloat32Array()


static func bin_frequency(script: Script, bin: int, bins: int, sample_rate: int) -> float:
	var result: Variant = invoke(script, &"bin_frequency", [bin, bins, sample_rate])
	return float(result) if result != null else 0.0


## Avisos de calidad: [{code, text, severity, at_s}] (vacío si falta la función o no hay avisos).
static func quality(script: Script, clip: SoundClip) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var result: Variant = invoke(script, &"analyze", [clip])
	if result is Array:
		for one: Variant in result:
			if one is Dictionary:
				out.append(one)
	return out
