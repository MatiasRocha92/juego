class_name SeverityProfile
extends Resource

## Cómo clasifica HealthComponent un daño que deja al soldado sin salud (doc 09, D100).
## `overkill` es el daño que sobra tras agotar la salud. Valores de juego, no médicos.

@export var profile_id: String = ""
@export var damage_type: String = ""
## Una incapacitación por un impacto en la cabeza es crítica.
@export var head_is_critical: bool = true
## JUG-053 (D237): un impacto en la cabeza mata en el acto (la bala; los perfiles de prueba no).
@export var head_is_fatal: bool = false
## Daño sobrante desde el que la incapacitación es crítica.
@export var critical_overkill: float = 25.0
## Daño sobrante desde el que es fatal; negativo: nunca (D100: solo perfiles explícitos).
@export var fatal_overkill: float = -1.0
@export var downed_bleed_seconds: float = 30.0
## Plazo para iniciar una RCP válida. Doc 09 fijaba 5 s; D109 (decisión del usuario) lo sube a 20 s.
@export var critical_window_seconds: float = 20.0
