class_name Squad
extends RefCounted

## Escuadrón (D121): hasta SquadRoster.SQUAD_SIZE soldados de un bando con un nombre y una
## política de rescate. Solo datos: lo escribe únicamente SquadRoster.

## Quién va por un compañero caído del escuadrón (CasualtyCare):
## - PRUDENT: un compañero del mismo escuadrón, no suprimido, y si una amenaza conocida ve al
##   herido, solo si alguien puede cubrirlo con fuego.
## - MANUAL: nadie por su cuenta; lo decide el jugador.
## - IMMEDIATE: la conducta anterior a D121 (cualquiera del bando, también suprimido). No se
##   ofrece en el panel; la usan las pruebas de la mecánica del rescate.
## Otros niveles de autonomía (fuego, cobertura) se añadirían como políticas propias.
enum RescuePolicy { PRUDENT, MANUAL, IMMEDIATE }
## Saltos del avance táctico (D129, doc 14 §2): en sucesivos la pareja de vanguardia va siempre
## delante y las demás suben hasta ella sin pasarla; en alternos la más retrasada adelanta a
## las demás.
enum BoundMode { SUCCESSIVE, ALTERNATE }

const BOUND_MODE_TEXT: Dictionary = {
	BoundMode.SUCCESSIVE: "sucesivos",
	BoundMode.ALTERNATE: "alternos",
}

const RESCUE_POLICY_TEXT: Dictionary = {
	RescuePolicy.PRUDENT: "automático (prudente)",
	RescuePolicy.MANUAL: "manual",
	RescuePolicy.IMMEDIATE: "inmediato",
}

const MARCH_NORMAL: String = ""
const MARCH_RUN: String = "run"
const MARCHES: Array[String] = [MARCH_NORMAL, MARCH_RUN, Command.GAIT_TACTICAL, Command.GAIT_STEALTH]

const SUPPORT_SUPPRESS: String = "suppress"
const SUPPORT_FRAG: String = "frag"
const SUPPORT_SMOKE: String = "smoke"
const SUPPORT_MODES: Array[String] = [SUPPORT_SUPPRESS, SUPPORT_FRAG, SUPPORT_SMOKE]

## «A-ESC-1»: persistente, no se reutiliza en la batalla.
var squad_id: String = ""
var faction_id: String = ""
## Número que ve el jugador («Escuadrón 1»).
var number: int = 0
## Miembros vivos en su orden de llegada; el jefe es el primer capaz.
var member_ids: Array[String] = []
var rescue_policy: RescuePolicy = RescuePolicy.PRUDENT
## Avance (D126): con `tactical_advance`, un clic derecho en el suelo es un avance por saltos
## cubriéndose (BoundingAdvance); sin él, un movimiento directo (MOVE).
var tactical_advance: bool = false
var bound_mode: BoundMode = BoundMode.SUCCESSIVE
## JUG-302: cómo va con un clic derecho simple: MARCH_NORMAL, MARCH_RUN, Command.GAIT_TACTICAL o Command.GAIT_STEALTH.
## Las teclas (doble clic, Mayús, Ctrl + Mayús) mandan sobre esto.
var march: String = MARCH_NORMAL
## JUG-040 (D224): entra en las habitaciones despejándolas (RoomClearing); sin ello, las cruza
## como un campo abierto.
var clear_rooms: bool = true
## JUG-061 (D245): qué hace desde fuera quien no entra en una entrada (EntrySupport): granadas por
## las ventanas, humo o fuego de supresión. Sin granadas de esa clase, supresión.
var entry_support: String = SUPPORT_SUPPRESS


func display_name() -> String:
	return "Escuadrón %d" % number


func has_member(entity_id: String) -> bool:
	return member_ids.has(entity_id)
