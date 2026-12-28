class_name SupportCallDefinition
extends Resource

## JUG-303: un apoyo del panel de comandante (artillería, morteros, humo, drones). Solo datos: agregar uno es
## agregar un .tres a `SupportCallService.CALLS`.

enum Kind { SHELLS, SMOKE_SCREEN, UNAVAILABLE }

@export var call_id: String = ""
@export var title: String = ""
@export var icon: String = ""
@export_multiline var help: String = ""
## Tecla (F1–F5).
@export var hotkey: Key = KEY_F1
@export var kind: Kind = Kind.SHELLS
## Proyectil; `by_faction` lo cambia para un bando (faction_id → ExplosiveDefinition).
@export var explosive: ExplosiveDefinition
@export var by_faction: Dictionary = {}
@export_range(1, 40) var rounds: int = 1
## Los proyectiles caen dentro de este radio; en la cortina, su largo es el doble.
@export var spread_m: float = 10.0
@export var interval_s: float = 1.0
@export var cooldown_s: float = 60.0
## Solo la cortina: lo que tarda en llegar y lo que dura.
@export var delay_s: float = 0.0
@export var lasts_s: float = 60.0


## Para el registro: «Cortina de humo».
func spoken() -> String:
	return title.left(1) + title.substr(1).to_lower()


func explosive_for(faction_id: String) -> ExplosiveDefinition:
	return by_faction.get(faction_id, explosive)


## Hasta dónde es peligroso estar (m, desde el punto marcado). 0: no hace daño.
func danger_radius(faction_id: String) -> float:
	var shell := explosive_for(faction_id)
	return spread_m + shell.lethal_radius if kind == Kind.SHELLS and shell != null else 0.0
