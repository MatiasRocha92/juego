class_name ReactionTime
extends RefCounted

## F6-4 (D276): tiempo de reacción humano al ver a un enemigo. Nadie dispara en el mismo instante en
## que aparece alguien: tarda en darse cuenta, identificarlo y encararse.
## - Sorprendido (no veía a ningún enemigo, no estaba alertado por disparos ni atacando):
##   SURPRISED_SECONDS. Además, su primer disparo va con prisa (FireControl.hurried_shots).
## - Alerta (ya en combate, alertado, o vigilando su puesto de defensa): ALERT_SECONDS.
## - La supresión lo alarga: + SUPPRESSED_SECONDS · nivel de supresión.
## - Variación de ±VARIATION, determinista por pareja (observador, blanco): las pruebas se repiten.
## Solo calcula: AutonomousFire espera ese tiempo antes de su ATTACK. Una orden del jugador no espera
## (la decide el jugador, que ya ha visto al enemigo).

const SURPRISED_SECONDS: float = 0.7
const ALERT_SECONDS: float = 0.25
const SUPPRESSED_SECONDS: float = 0.5
const VARIATION: float = 0.2


## Segundos que tarda `observer` en reaccionar ante `target_id`. `surprised`: ver arriba.
static func seconds(observer: Soldier, target_id: String, surprised: bool) -> float:
	var base := SURPRISED_SECONDS if surprised else ALERT_SECONDS
	base += SUPPRESSED_SECONDS * observer.suppression.value
	# F6-5 (D277): el miedo (moral baja) también lo frena.
	base *= MoraleService.fear_factor(observer)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(observer.entity_id + "|" + target_id)
	return base * (1.0 + rng.randf_range(-VARIATION, VARIATION))
