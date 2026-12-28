class_name RankLadder
extends Resource

## JUG-301 (D584): las jerarquías de un ejército, de la más baja a la más alta. `start_rank_id` es con la que empieza
## la batalla quien no se ganó otra.

@export var ladder_id: String = ""
@export var ranks: Array[RankDefinition] = []
@export var start_rank_id: String = ""


func index_of(rank_id: String) -> int:
	for i in ranks.size():
		if ranks[i].rank_id == rank_id:
			return i
	return -1


func start_index() -> int:
	return maxi(index_of(start_rank_id), 0)
