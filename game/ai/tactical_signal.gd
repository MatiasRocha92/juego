class_name TacticalSignal
extends RefCounted

## Señal táctica (doc 09 §«Supresión, señales y asomos», D094). La crea SignalService al
## emitirla y no cambia después. Lleva lo que el emisor sabe, no la posición real.

enum Kind { POINT_ENEMY }

const KIND_TEXT: Dictionary = {Kind.POINT_ENEMY: "señalar enemigo"}

var signal_id: String = ""
var emitter_id: String = ""
var kind: Kind = Kind.POINT_ENEMY
## Posición recordada por el emisor y su radio de incertidumbre (0 si la vio).
var position: Vector3 = Vector3.ZERO
var uncertainty: float = 0.0
var confidence: float = 0.0
## Tick de la observación del emisor que se señala.
var observed_tick: int = 0
var emitted_tick: int = 0
## Hasta cuándo dura el gesto.
var expires_tick: int = 0
## Clave del registro del emisor y tick de su observación: la misma no se señala dos veces.
var source_observation: String = ""
