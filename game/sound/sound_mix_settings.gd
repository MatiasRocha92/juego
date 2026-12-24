class_name SoundMixSettings
extends Resource

## Ficha única de la mezcla (doc 20 §7, JUG-182 S-1b). Vive en `assets/sound/mix_settings.tres` y se
## edita en el inspector de Godot sin tocar código. Si el archivo no existe se usan estos valores.
## Datos inmutables: el estado de la mezcla (voces, marca HDR) vive en SoundService y VoicePool.

## Qué hace el sonido con la cámara lenta (D416).
enum SlowMotionAudio {
	## El sonido del mundo se vuelve grave y lento, al mismo ritmo que la imagen.
	FOLLOW,
	## El sonido del mundo se silencia mientras dure la cámara lenta (para que no moleste).
	MUTE,
}

const DEFAULT_PATH: String = "res://assets/sound/mix_settings.tres"

## Cámara lenta: «seguir» (grave y lento) o «silenciar».
@export var slow_motion_audio: SlowMotionAudio = SlowMotionAudio.FOLLOW
## Sonidos a la vez como máximo, en total.
@export_range(4, 128) var max_voices: int = 40

@export_group("Voces por categoría")
@export_range(0, 64) var weapons_voices: int = 16
@export_range(0, 64) var explosions_voices: int = 8
@export_range(0, 64) var impacts_voices: int = 10
## Voces de soldados (S-6).
@export_range(0, 64) var speech_voices: int = 6
@export_range(0, 64) var ambience_voices: int = 6
@export_range(0, 64) var ui_voices: int = 4
## Colas de eco sonando a la vez (cada sonido usa una voz más para su eco).
@export_range(0, 64) var echo_voices: int = 8

@export_group("Lejanía")
## Cuánto pesa el alto de la cámara en la distancia «de tono» (D409): al alejar el zoom todo suena
## más lejano. 0 = el zoom no cambia el sonido.
@export_range(0.0, 3.0, 0.05) var zoom_factor: float = 1.0
## Bordes de las bandas de lejanía (m de distancia de tono): B0 hasta el primero, B4 más allá del último.
@export var band_edges_m := PackedFloat32Array([25.0, 100.0, 300.0, 800.0])
## Corte de agudos de cada banda (Hz). B0 no tiene filtro (0).
@export var band_cutoff_hz := PackedFloat32Array([0.0, 9000.0, 4500.0, 2000.0, 800.0])
## Parte del sonido que va al eco de cerca (a 20 m) y de lejos (en `far_tail_m`).
@export_range(0.0, 1.0, 0.05) var near_tail_share: float = 0.1
@export_range(0.0, 1.0, 0.05) var far_tail_share: float = 0.8
@export var far_tail_m: float = 600.0
## Volumen extra de las colas de eco (dB): sube o baja todo el eco.
@export var echo_volume_db: float = 0.0

@export_group("Tiroteo de fondo")
## Los disparos más lejanos que esto (m de distancia de tono) no suenan sueltos: se suman al tiroteo de
## fondo, un sonido continuo por sector cuyo volumen sigue la cantidad de disparos.
@export var background_from_m: float = 300.0

@export_group("Edificios")
## Un sonido que sale de dentro de un edificio a través de paredes suena apagado: se cortan los agudos
## por encima de esta frecuencia (Hz). Más bajo = más apagado.
@export_range(200.0, 4000.0, 50.0) var muffled_cutoff_hz: float = 800.0

@export_group("Avanzado")
## Un sonido nuevo le quita la voz al menos importante solo si lo supera por este puntaje.
@export var steal_margin: float = 5.0
## Mezcla HDR: un sonido que llega más de esto por debajo del más fuerte reciente no se reproduce (dB).
@export var hdr_window_db: float = 35.0
## Cuánto se recuerda el sonido más fuerte antes de empezar a olvidarlo (s).
@export var hdr_hold_s: float = 1.0
## Cuánto baja por segundo la marca del más fuerte, pasado `hdr_hold_s` (dB/s).
@export var hdr_release_db_per_s: float = 10.0
## Techo del limitador del Master (dB): nada pasa de aquí.
@export var limiter_ceiling_db: float = -1.0
## Compresor del Master: une la mezcla y baja los picos antes del limitador.
@export var master_threshold_db: float = -12.0
@export var master_ratio: float = 3.0
## Compresor del mundo que baja el combate cuando hablan las voces (sidechain, S-6).
@export var duck_threshold_db: float = -30.0
@export var duck_ratio: float = 3.0
## Fundido del silencio de la cámara lenta (s de tiempo real).
@export var slow_motion_fade_s: float = 0.25


## Límite de voces de una categoría (SoundEventDefinition.Category, o VoicePool.ECHO_CATEGORY).
func category_limit(category: int) -> int:
	match category:
		VoicePool.ECHO_CATEGORY:
			return echo_voices
		SoundEventDefinition.Category.WEAPONS:
			return weapons_voices
		SoundEventDefinition.Category.EXPLOSIONS:
			return explosions_voices
		SoundEventDefinition.Category.IMPACTS:
			return impacts_voices
		SoundEventDefinition.Category.VOICES:
			return speech_voices
		SoundEventDefinition.Category.AMBIENCE:
			return ambience_voices
	return ui_voices


## La ficha de `DEFAULT_PATH`, o una con los valores por defecto si no existe.
static func load_default() -> SoundMixSettings:
	if ResourceLoader.exists(DEFAULT_PATH):
		var settings := load(DEFAULT_PATH) as SoundMixSettings
		if settings != null:
			return settings
		push_warning("Sonido: %s no es una ficha de mezcla; se usan los valores por defecto." % DEFAULT_PATH)
	return SoundMixSettings.new()
