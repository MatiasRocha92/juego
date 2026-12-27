class_name TreeSounds
extends RefCounted

## JUG-280 (D542): hace sonar lo que le pasa a los árboles (TreeBreaker): quiebre de ramas y troncos, caída y aplastado. Solo lee.
## De cada quiebre suena una vez el tronco o la rama más gruesa, no cada ramita.

## Volumen (dB) según el tamaño: rama de THIN m de radio o más fina, y de THICK o más gruesa.
const THIN: float = 0.02
const THICK: float = 0.12
const QUIET_DB: float = -9.0
## Peso (kg) desde el que una caída suena entera.
const HEAVY: float = 300.0

var service: SoundService
var played: Dictionary = {}


func setup(sound: SoundService, breaker: TreeBreaker) -> void:
	service = sound
	breaker.cracked.connect(_on_cracked)
	breaker.landed.connect(_on_landed)
	breaker.crushed.connect(func(point: Vector3) -> void: _play(TreeSoundSources.CRUSH, point, 0.0))


func _on_cracked(point: Vector3, radius: float, trunk: bool) -> void:
	var share := clampf(inverse_lerp(THIN, THICK, radius), 0.0, 1.0)
	_play(TreeSoundSources.TRUNK if trunk else TreeSoundSources.BRANCH, point, lerpf(QUIET_DB, 0.0, share))


func _on_landed(point: Vector3, mass: float) -> void:
	_play(TreeSoundSources.FALL, point, lerpf(-14.0, 0.0, clampf(sqrt(mass / HEAVY), 0.0, 1.0)))


func _play(key: String, point: Vector3, volume: float) -> void:
	played[key] = int(played.get(key, 0)) + 1
	service.play_source(key, point, {"volume_offset_db": volume})
