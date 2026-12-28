class_name Veterancy
extends RefCounted

## JUG-301 (D584): la jerarquía de un soldado o de un vehículo. Todos empiezan en la de su bando; subirla será cosa del
## sistema de veteranía (pendiente), el único que debe llamar a `set_rank`. No cambia nada del combate.

signal changed

var ladder: RankLadder
var index: int = 0


static func starting(from: RankLadder) -> Veterancy:
	var out := Veterancy.new()
	out.ladder = from
	out.index = from.start_index()
	return out


func rank() -> RankDefinition:
	return ladder.ranks[index]


func set_rank(to: int) -> void:
	to = clampi(to, 0, ladder.ranks.size() - 1)
	if to != index:
		index = to
		changed.emit()
