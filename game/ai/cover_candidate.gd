class_name CoverCandidate
extends RefCounted

## Contrato CoverCandidate del doc 02: candidate_id, owner_id, revision, position, normal,
## stance_options, peek_positions[] y reserva. Lo crea y lo guarda CoverService; las
## reservas solo cambian por sus métodos.

var candidate_id: String = ""
## Objeto que da la cobertura (nombre del nodo). Destruirlo invalidará el candidato.
var owner_id: String = ""
## Cara de la que sale un candidato generado por un CoverVolume («Pared:2»); "" en los de
## autor. La elección limita cuántos se evalúan de cada superficie (D082).
var surface_id: String = ""
## Sube cada vez que cambia la geometría del candidato; una reserva hecha con otra
## revisión deja de valer.
var revision: int = 0
var position: Vector3 = Vector3.ZERO
## Normal hacia fuera del objeto que cubre (desde la cobertura hacia el soldado).
var normal: Vector3 = Vector3.ZERO
## En M3 solo de pie: los cuerpos son cápsulas de 1,8 m sin posturas.
var stance_options: Array[String] = ["standing"]
var peek_positions: Array[Vector3] = []
## Reserva: soldado dueño, revisión con la que reservó y último tick en que la renovó.
var reserved_by: String = ""
var reserved_revision: int = -1
var renewed_tick: int = 0
