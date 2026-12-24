class_name SoundMixer
extends RefCounted

## Buses de sonido, creados por código sin duplicar (no hay default_bus_layout.tres ni se toca
## project.godot).
##
##   Master  compresor (une la mezcla) → limitador (techo −1 dB): impacta sin saturar
##   ├─ World  compresor con sidechain «Voices»: baja el combate cuando hablan los soldados (S-6)
##   │  ├─ Weapons     ← Weapons_B0 … Weapons_B4 (bandas de lejanía, S-1c)
##   │  ├─ Explosions  ← Explosions_B0 … Explosions_B4
##   │  ├─ Impacts     ← Impacts_B0 … Impacts_B4
##   │  └─ Echo        ← Echo_Field, Echo_Town, Echo_Forest (solo el eco, sin el sonido directo)
##   ├─ Ambience
##   ├─ Voices
##   └─ UI
##
## Bandas (S-1c): cada sonido elige al empezar la banda de su distancia de tono. B0 sin filtro; B1–B4
## cortan los agudos cada vez más (el aire se come los agudos); B2–B4 además aplastan el golpe
## inicial con un compresor rápido (de lejos no hay chasquido).
## Apagado (S-4, JUG-197): Weapons_Muffled, Explosions_Muffled e Impacts_Muffled, hijos de su
## categoría, cortan los agudos por encima de `muffled_cutoff_hz` (800 Hz) con pendiente fuerte: lo que
## sale de un edificio a través de paredes.

## Entorno del lugar del disparo (D416): decide el eco.
enum EchoSpace { FIELD, TOWN, FOREST }

const ENVIRONMENT_TEXT: PackedStringArray = ["campo abierto", "pueblo", "bosque"]
const ECHO: StringName = &"Echo"
const ECHO_BUSES: Array[StringName] = [&"Echo_Field", &"Echo_Town", &"Echo_Forest"]
const BAND_COUNT: int = 5
static var _band_names: Array = []
const MUFFLED_SUFFIX: String = "_Muffled"
static var _muffled_names: Array = []
## Categorías con lejanía (bandas).
const BANDED: Array[StringName] = [&"Weapons", &"Explosions", &"Impacts"]

const MASTER: StringName = &"Master"
const WORLD: StringName = &"World"
const VOICES: StringName = &"Voices"
const LIMITER_CEILING_DB: float = -1.0
## Bus de cada categoría (SoundEventDefinition.Category) y a qué bus manda su sonido.
const CATEGORY_BUS: Dictionary = {
	SoundEventDefinition.Category.WEAPONS: &"Weapons",
	SoundEventDefinition.Category.EXPLOSIONS: &"Explosions",
	SoundEventDefinition.Category.IMPACTS: &"Impacts",
	SoundEventDefinition.Category.VOICES: &"Voices",
	SoundEventDefinition.Category.AMBIENCE: &"Ambience",
	SoundEventDefinition.Category.UI: &"UI",
}
const BUS_PARENT: Dictionary = {
	&"World": &"Master",
	&"Weapons": &"World",
	&"Explosions": &"World",
	&"Impacts": &"World",
	&"Echo": &"World",
	&"Echo_Field": &"Echo",
	&"Echo_Town": &"Echo",
	&"Echo_Forest": &"Echo",
	&"Ambience": &"Master",
	&"Voices": &"Master",
	&"UI": &"Master",
}
## Orden de creación (cada padre antes que sus hijos).
const BUS_ORDER: Array[StringName] = [&"World", &"Weapons", &"Explosions", &"Impacts", &"Echo", &"Echo_Field",
	&"Echo_Town", &"Echo_Forest", &"Ambience", &"Voices", &"UI"]
## Lo que se silencia con la cámara lenta en modo «silenciar»: todo lo que suena en el mundo, no la
## interfaz.
const WORLD_SOUND_BUSES: Array[StringName] = [&"World", &"Ambience", &"Voices"]
## Volumen de un bus silenciado (dB).
const MUTED_DB: float = -80.0


## Crea lo que falte y aplica los valores de `settings` a los efectos. Llamarla varias veces no
## duplica nada.
static func setup(settings: SoundMixSettings = null) -> void:
	if settings == null:
		settings = SoundMixSettings.new()
	for bus_name in BUS_ORDER:
		var index := AudioServer.get_bus_index(bus_name)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, BUS_PARENT[bus_name])
	for parent in BANDED:
		for band in BAND_COUNT:
			_ensure_band(parent, band, settings)
		_ensure_muffled(parent, settings)
	_ensure_echo(EchoSpace.FIELD)
	_ensure_echo(EchoSpace.TOWN)
	_ensure_echo(EchoSpace.FOREST)
	var limiter := _ensure_master_limiter()
	limiter.ceiling_db = settings.limiter_ceiling_db
	var glue := _ensure_master_compressor()
	glue.threshold = settings.master_threshold_db
	glue.ratio = settings.master_ratio
	var duck := _ensure_world_ducker()
	duck.threshold = settings.duck_threshold_db
	duck.ratio = settings.duck_ratio


static func bus_for(category: SoundEventDefinition.Category) -> StringName:
	return CATEGORY_BUS[category]


## Bus de una categoría en una banda de lejanía. Las categorías sin lejanía (voces, ambiente,
## interfaz) devuelven su bus de siempre.
static func band_bus(category: SoundEventDefinition.Category, band: int) -> StringName:
	if _band_names.is_empty():
		# Nombres armados una sola vez: armar el texto en cada sonido costaba varios µs.
		for c in SoundEventDefinition.Category.size():
			var parent: StringName = CATEGORY_BUS[c]
			var names: Array[StringName] = []
			for b in BAND_COUNT:
				names.append(StringName("%s_B%d" % [parent, b]) if BANDED.has(parent) else parent)
			_band_names.append(names)
	return _band_names[category][clampi(band, 0, BAND_COUNT - 1)]


## Bus apagado de una categoría con lejanía (S-4): lo que sale de un edificio a través de paredes. Las
## demás categorías devuelven su bus de siempre.
static func muffled_bus(category: SoundEventDefinition.Category) -> StringName:
	if _muffled_names.is_empty():
		for c in SoundEventDefinition.Category.size():
			var parent: StringName = CATEGORY_BUS[c]
			_muffled_names.append(StringName("%s%s" % [parent, MUFFLED_SUFFIX]) if BANDED.has(parent) else parent)
	return _muffled_names[category]


## Si la categoría tiene lejanía (bandas y eco): armas, explosiones e impactos.
static func is_banded(category: SoundEventDefinition.Category) -> bool:
	return category <= SoundEventDefinition.Category.IMPACTS


static func echo_bus(environment: EchoSpace) -> StringName:
	return ECHO_BUSES[environment]


static func _ensure_bus(bus_name: StringName, parent: StringName) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, parent)
	return index


## Bus de banda con su filtro de agudos y, en las lejanas, el compresor que aplasta el golpe.
static func _ensure_band(parent: StringName, band: int, settings: SoundMixSettings) -> void:
	var bus_name := StringName("%s_B%d" % [parent, band])
	var index := _ensure_bus(bus_name, parent)
	# Sin efectos todavía: recién creado (o creado antes sin efectos).
	var created := AudioServer.get_bus_effect_count(index) == 0
	var cutoff: float = settings.band_cutoff_hz[band] if band < settings.band_cutoff_hz.size() else 0.0
	if created:
		if band > 0:
			AudioServer.add_bus_effect(index, AudioEffectLowPassFilter.new())
		if band >= 2:
			var squash := AudioEffectCompressor.new()
			# B2 suave; B3 y B4 con ataque muy rápido: pierden el chasquido inicial.
			squash.attack_us = 2000.0 if band == 2 else 20.0
			squash.threshold = -18.0 if band == 2 else -26.0
			squash.ratio = 2.0 if band == 2 else 4.0
			squash.release_ms = 150.0
			AudioServer.add_bus_effect(index, squash)
	for i in AudioServer.get_bus_effect_count(index):
		var filter := AudioServer.get_bus_effect(index, i) as AudioEffectLowPassFilter
		if filter != null:
			filter.cutoff_hz = cutoff if cutoff > 0.0 else 20000.0
			AudioServer.set_bus_effect_enabled(index, i, cutoff > 0.0)


## Bus apagado de una categoría: filtro de agudos de 24 dB por octava (pendiente fuerte, como una pared
## de ladrillo) en `muffled_cutoff_hz`.
static func _ensure_muffled(parent: StringName, settings: SoundMixSettings) -> void:
	var index := _ensure_bus(StringName("%s%s" % [parent, MUFFLED_SUFFIX]), parent)
	if AudioServer.get_bus_effect_count(index) == 0:
		var filter := AudioEffectLowPassFilter.new()
		filter.db = AudioEffectFilter.FILTER_24DB
		AudioServer.add_bus_effect(index, filter)
	var effect := AudioServer.get_bus_effect(index, 0) as AudioEffectLowPassFilter
	if effect != null:
		effect.cutoff_hz = settings.muffled_cutoff_hz


## Bus de eco de un entorno: solo la reverberación (sin el sonido directo). El pueblo suma rebotes
## en las paredes (dos ecos cortos); el bosque es más apagado.
static func _ensure_echo(environment: EchoSpace) -> void:
	var bus_name := ECHO_BUSES[environment]
	var index := _ensure_bus(bus_name, ECHO)
	if AudioServer.get_bus_effect_count(index) > 0:
		return
	if environment == EchoSpace.TOWN:
		var slap := AudioEffectDelay.new()
		slap.dry = 1.0
		slap.tap1_active = true
		slap.tap1_delay_ms = 180.0
		slap.tap1_level_db = -8.0
		slap.tap1_pan = -0.4
		slap.tap2_active = true
		slap.tap2_delay_ms = 330.0
		slap.tap2_level_db = -12.0
		slap.tap2_pan = 0.4
		slap.feedback_active = false
		AudioServer.add_bus_effect(index, slap)
	var reverb := AudioEffectReverb.new()
	reverb.dry = 0.0
	reverb.wet = 0.7
	reverb.spread = 1.0
	match environment:
		EchoSpace.FIELD:
			# Campo: cola larga y lejana (rebota en el horizonte y el suelo).
			reverb.room_size = 0.9
			reverb.damping = 0.6
			reverb.predelay_msec = 120.0
			reverb.hipass = 0.1
		EchoSpace.TOWN:
			# Pueblo: paredes duras, más brillante y cercano.
			reverb.room_size = 0.6
			reverb.damping = 0.3
			reverb.predelay_msec = 40.0
			reverb.hipass = 0.15
		EchoSpace.FOREST:
			# Bosque: los árboles se comen los agudos; cola difusa.
			reverb.room_size = 0.8
			reverb.damping = 0.85
			reverb.predelay_msec = 60.0
			reverb.hipass = 0.05
	AudioServer.add_bus_effect(index, reverb)


## El limitador del Master (para comprobarlo en las pruebas); null si no está.
static func master_limiter() -> AudioEffectHardLimiter:
	return _find_effect(MASTER, "AudioEffectHardLimiter") as AudioEffectHardLimiter


## El compresor del Master; null si no está.
static func master_compressor() -> AudioEffectCompressor:
	return _find_effect(MASTER, "AudioEffectCompressor") as AudioEffectCompressor


## El compresor del bus World que escucha a «Voices»; null si no está.
static func world_ducker() -> AudioEffectCompressor:
	return _find_effect(WORLD, "AudioEffectCompressor") as AudioEffectCompressor


## Lista de efectos de un bus por nombre de clase, en orden (pruebas).
static func effect_classes(bus_name: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return out
	for i in AudioServer.get_bus_effect_count(index):
		out.append(AudioServer.get_bus_effect(index, i).get_class())
	return out


static func _find_effect(bus_name: StringName, class_id: String) -> AudioEffect:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return null
	for i in AudioServer.get_bus_effect_count(index):
		var effect := AudioServer.get_bus_effect(index, i)
		if effect.get_class() == class_id:
			return effect
	return null


static func _ensure_master_limiter() -> AudioEffectHardLimiter:
	var limiter := master_limiter()
	if limiter != null:
		return limiter
	limiter = AudioEffectHardLimiter.new()
	limiter.ceiling_db = LIMITER_CEILING_DB
	# Al final de la cadena: lo último antes de los parlantes.
	AudioServer.add_bus_effect(AudioServer.get_bus_index(MASTER), limiter, -1)
	return limiter


## Compresor «pegamento» del Master: justo antes del limitador, para que el limitador trabaje poco.
static func _ensure_master_compressor() -> AudioEffectCompressor:
	var glue := master_compressor()
	if glue != null:
		return glue
	glue = AudioEffectCompressor.new()
	glue.attack_us = 5000.0
	glue.release_ms = 250.0
	glue.gain = 0.0
	var master := AudioServer.get_bus_index(MASTER)
	var at := AudioServer.get_bus_effect_count(master)
	for i in at:
		if AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter:
			at = i
			break
	AudioServer.add_bus_effect(master, glue, at)
	return glue


## Compresor del mundo con sidechain: se dispara con lo que suena en «Voices» y baja el combate.
static func _ensure_world_ducker() -> AudioEffectCompressor:
	var duck := world_ducker()
	if duck != null:
		return duck
	duck = AudioEffectCompressor.new()
	duck.sidechain = VOICES
	duck.attack_us = 10000.0
	duck.release_ms = 400.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(WORLD), duck, -1)
	return duck
