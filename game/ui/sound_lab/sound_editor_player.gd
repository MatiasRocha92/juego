class_name SoundEditorPlayer
extends Node

## JUG-204: reproduce el sonido del editor de audio tal cual está en la memoria (sin guardarlo ni
## pasarlo a WAV): un AudioStreamGenerator a la frecuencia del sonido al que se le dan las muestras cuadro
## a cuadro. Así se oye al instante después de cada cambio, se puede repetir la selección en bucle y se
## sabe qué cuadro se está oyendo (para el cursor de reproducción). Va al bus de la interfaz.

const BUFFER_S: float = 0.25

var volume_db: float = 0.0:
	set(value):
		volume_db = value
		if _player != null:
			_player.volume_db = value
var looping: bool = false

var _player: AudioStreamPlayer
var _generator: AudioStreamGenerator
var _playback: AudioStreamGeneratorPlayback
var _clip: SoundClip
var _from: int = 0
var _to: int = 0
## Cuadros ya entregados al generador (contando las vueltas del bucle).
var _pushed: int = 0
var _capacity: int = 0
var _playing: bool = false


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "EditorPlayback"
	_player.bus = SoundMixer.bus_for(SoundEventDefinition.Category.UI)
	_player.volume_db = volume_db
	add_child(_player)


## Empieza a oír [from, to) de `clip` (con `loop`, repite ese tramo hasta parar).
func play(clip: SoundClip, from: int, to: int, loop: bool = false) -> void:
	stop()
	if clip == null or to <= from:
		return
	_clip = clip
	_from = from
	_to = to
	looping = loop
	_generator = AudioStreamGenerator.new()
	_generator.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
	_generator.mix_rate = clip.rate
	_generator.buffer_length = BUFFER_S
	_player.stream = _generator
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	_capacity = _playback.get_frames_available() if _playback != null else 0
	_pushed = 0
	_playing = _playback != null
	_fill()


func stop() -> void:
	_playing = false
	if _player != null:
		_player.stop()
	_playback = null


func is_playing() -> bool:
	return _playing


## Cuadro del sonido que se está oyendo ahora (-1 si no suena).
func position() -> int:
	if not _playing or _playback == null:
		return -1
	var heard := maxi(_pushed - (_capacity - _playback.get_frames_available()), 0)
	var length := _to - _from
	if looping:
		return _from + heard % length
	return mini(_from + heard, _to)


func _process(_delta: float) -> void:
	if not _playing:
		return
	_fill()
	if not looping and _pushed >= _to - _from and _playback.get_frames_available() >= _capacity - 1:
		stop()


## Llena el lugar libre del generador con las muestras que siguen.
func _fill() -> void:
	if _playback == null:
		return
	var free := _playback.get_frames_available()
	var length := _to - _from
	if not looping:
		free = mini(free, length - _pushed)
	if free <= 0:
		return
	var frames := PackedVector2Array()
	frames.resize(free)
	var left := _clip.data[0]
	var right := _clip.data[1] if _clip.is_stereo() else left
	var position_in := _pushed % length if looping else _pushed
	for i in free:
		var at := _from + position_in
		frames[i] = Vector2(left[at], right[at])
		position_in += 1
		if position_in >= length:
			position_in = 0
	_playback.push_buffer(frames)
	_pushed += free


## JUG-205: el sonido que se está oyendo (null si nada): «Comparar A/B» sabe si suena el original.
func current_clip() -> SoundClip:
	return _clip if _playing else null
