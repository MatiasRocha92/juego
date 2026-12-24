class_name CoverLinePlan
extends RefCounted

## Reparto de los puestos de una línea de cobertura entre las unidades de una orden
## (RTS-003, etapa 3) o de un elemento en un salto (RTS-004). Lo calcula SquadController;
## no mueve ni reserva nada.

## entity_id -> CoverEvaluation del puesto asignado (`position` es el punto navegable).
var assignments: Dictionary = {}
## entity_id -> motivo por el que no recibe puesto.
var rejections: Dictionary = {}
## Candidatos de la línea que se repartieron (libres o de algún miembro), por ID.
var candidate_ids: Array[String] = []
## En un salto de avance (RTS-004): la línea es la del destino, el último salto.
var is_final: bool = false
## JUG-077 (F6-7): defender un edificio: entity_id -> punto (global) de la entrada que vigila desde
## su puesto (hacia donde mira mientras no sabe de ningún enemigo).
var watch_points: Dictionary = {}


func post_of(entity_id: String) -> String:
	var evaluation: CoverEvaluation = assignments.get(entity_id)
	return evaluation.candidate_id if evaluation != null else ""
