class_name ThreatRecord
extends RefCounted

## Lo que un soldado sabe de una amenaza (doc 03 §1): la última posición observada, no la real.

## Vacío si no se sabe quién es: una zona oída (D093) no identifica al tirador.
var entity_id: String = ""
## Clave en la memoria: el ID de la entidad, o «zona-N» para una zona oída o señalada.
var key: String = ""
var last_position: Vector3 = Vector3.ZERO
## "vision", "sound" (zona oída, D093) o "signal" (zona señalada por un compañero, D094).
var source: String = "vision"
var observed_tick: int = 0
## Desde `base_confidence` mientras se ve o al oírse; decae hasta 0 y entonces se olvida.
var confidence: float = 1.0
## 1 para lo visto; menos para lo oído.
var base_confidence: float = 1.0
## Radio en metros en el que puede estar de verdad (0 para lo visto).
var uncertainty: float = 0.0
## Visto en el último barrido de percepción.
var is_visible: bool = false
