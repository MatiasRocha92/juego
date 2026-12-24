class_name CoverEvaluation
extends RefCounted

## Puntuación de una posición frente a las amenazas que recuerda un soldado, con cada
## término por separado para poder mostrarlo (doc 03 §2). Los términos van en [0, 1];
## `total` ya aplica los pesos. Sin candidato (`candidate_id` vacío) es la posición actual.

var candidate_id: String = ""
var position: Vector3 = Vector3.ZERO
var protection: float = 0.0
var opportunity: float = 0.0
## La oportunidad de tiro viene de asomarse: desde el punto no hay línea de tiro.
var opportunity_from_peek: bool = false
var route_cost: float = 0.0
var route_exposure: float = 0.0
var congestion: float = 0.0
var total: float = 0.0
## Ruta hasta el candidato (vacía para la posición actual). El reparto de una línea la usa
## para saber qué puestos cruza cada miembro.
var route: PackedVector3Array = PackedVector3Array()


func compute_total(weights: CoverWeights) -> void:
	total = weights.protection * protection + weights.opportunity * opportunity \
		- weights.route_cost * route_cost - weights.route_exposure * route_exposure \
		- weights.congestion * congestion


## F6-1 (D273): contribución ponderada de cada término a `total`, para UtilityDecision.
func terms(weights: CoverWeights) -> Dictionary:
	return {"protección": weights.protection * protection, "tiro": weights.opportunity * opportunity,
		"ruta": -weights.route_cost * route_cost, "exposición": -weights.route_exposure * route_exposure,
		"congestión": -weights.congestion * congestion}


func describe() -> String:
	var place := candidate_id if not candidate_id.is_empty() else "aquí"
	return "%s %.2f = prot %.2f · tiro %.2f%s · ruta %.2f · exp %.2f · cong %.2f" % [
		place, total, protection, opportunity, " asomado" if opportunity_from_peek else "",
		route_cost, route_exposure, congestion]
