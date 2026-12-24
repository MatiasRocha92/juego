class_name CoverWeights
extends Resource

## Pesos de la puntuación de cobertura (doc 03 §2), compartidos e inmutables:
## score = protección + oportunidad de tiro − coste de ruta − exposición del recorrido
##         − congestión. Cada término va normalizado a [0, 1] antes de multiplicarlo.

@export var protection: float = 1.0
## Con 0,5 una pared baja desde la que se dispara (protección 2/3) gana a una alta desde
## la que no se puede ni asomar (protección 1): esconderse del todo no es el objetivo.
@export var opportunity: float = 0.5
## Fracción de la oportunidad de tiro que vale disparar asomándose (solo se dispara a
## ratos). Con 0,5, una pared alta con asomo (1 + 0,5 × 0,5) gana por poco a una baja
## (2/3 + 0,5): protege del todo mientras no dispara.
@export var peek_opportunity: float = 0.5
@export var route_cost: float = 0.4
@export var route_exposure: float = 0.4
@export var congestion: float = 0.3
## Solo se cambia de cobertura si la nueva supera a la actual por este margen.
@export var hysteresis: float = 0.15
## Tiempo mínimo en una cobertura antes de cambiar, salvo que deje de proteger.
@export var min_hold_seconds: float = 3.0
## Por debajo de esta protección, la posición actual se considera expuesta.
@export var protected_threshold: float = 0.5
## Radio de búsqueda alrededor del ancla del soldado; también normaliza la ruta (2 × radio).
@export var search_radius: float = 12.0
@export var max_candidates: int = 8
## De cada superficie generada (una cara de un CoverVolume) se evalúan como mucho estos
## candidatos, los más cercanos: si no, los 8 más cercanos serían todos de la misma pared
## (D082). Los de autor cuentan cada uno como superficie propia.
@export var max_per_surface: int = 2
