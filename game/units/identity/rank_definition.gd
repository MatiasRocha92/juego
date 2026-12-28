class_name RankDefinition
extends Resource

## JUG-301 (D584): una jerarquía militar. Solo datos, compartidos. El distintivo (`mark`, `count`, `base_bar`) es del
## juego (`RankBadge` lo dibuja), no la insignia real de ese ejército.

enum Group { ENLISTED, SERGEANT, WARRANT, OFFICER, GENERAL }
enum Mark { BARS, CHEVRONS, STARS, BIG_STARS }

@export var rank_id: String = ""
## Como la ve el jugador, y como se dice en ese ejército.
@export var title: String = ""
@export var native_title: String = ""
@export var group: Group = Group.ENLISTED
@export var mark: Mark = Mark.BARS
@export_range(0, 6) var count: int = 0
@export var base_bar: bool = false
