class_name OrderOutcome
extends RefCounted

## Cómo terminó la orden en curso de una unidad. Lo emiten Locomotion y FireControl.

enum Kind {
	ARRIVED,
	BLOCKED,
	CANCELLED,
	## Una orden nueva reemplazó a la anterior antes de terminar.
	SUPERSEDED,
	TARGET_DOWN,
	## El objetivo dejó de estar en línea de tiro; no se sigue su posición oculta.
	TARGET_LOST,
	OUT_OF_RANGE,
	OUT_OF_AMMO,
	## La propia unidad fue abatida.
	ACTOR_DOWN,
	## Una orden con duración (fuego de supresión) agotó su tiempo.
	FINISHED,
	## No se pudo completar la acción (p. ej., el herido murió antes de la RCP, D101).
	FAILED,
}

## Texto en plural para el resumen de una orden de grupo, en orden de presentación.
const SUMMARY_TEXT: Dictionary = {
	Kind.ARRIVED: "llegaron",
	Kind.FINISHED: "terminaron",
	Kind.TARGET_DOWN: "abatieron al objetivo",
	Kind.TARGET_LOST: "perdieron la línea de tiro",
	Kind.OUT_OF_RANGE: "objetivo fuera de alcance",
	Kind.OUT_OF_AMMO: "sin munición",
	Kind.BLOCKED: "bloqueadas",
	Kind.ACTOR_DOWN: "abatidas",
	Kind.FAILED: "fallaron",
	Kind.CANCELLED: "canceladas",
	Kind.SUPERSEDED: "reemplazadas por otra orden",
}


static func name_of(kind: Kind) -> String:
	return Kind.keys()[kind]
