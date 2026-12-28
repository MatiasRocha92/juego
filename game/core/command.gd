class_name Command
extends RefCounted

## Intención de un emisor (jugador o IA) sobre unidades. Subconjunto de M2 del contrato
## del documento 02. Se crea con `CommandDispatcher.create_command()`. En TAKE_COVER,
## `target_entity_id` es el ID del candidato de cobertura. En SET_FIRE_STANCE,
## `parameters[STANCE_PARAMETER]` es un `Soldier.FireStance`. En OCCUPY_COVER_LINE,
## `target_position` es el punto del suelo alrededor del cual la escuadra reparte puestos.
## En SUPPRESS, `target_position` es el punto del suelo de la zona y
## `parameters[SECONDS_PARAMETER]`, opcional, la duración en segundos. En ADVANCE_BY_BOUNDS,
## `target_position` es el destino del avance. En CPR, `target_entity_id` es el compañero crítico
## al que reanimar (D101); en TREAT, el compañero abatido al que tratar (D102).
## EVACUATE (JUG-298) lleva al abatido `target_entity_id` hasta la rampa del vehículo que lo evacua.
## THROW (JUG-302) lanza una granada a `target_position`: `parameters[GRENADE_PARAMETER]` = GrenadeOrders.FRAG o SMOKE.
## DIVE no lleva destino: solicita lanzarse al suelo desde la velocidad real de carrera.

enum Kind { MOVE, STOP, ATTACK, TAKE_COVER, SET_FIRE_STANCE, OCCUPY_COVER_LINE, SUPPRESS, ADVANCE_BY_BOUNDS, CPR, TREAT, DIVE, EVACUATE, THROW }

const STANCE_PARAMETER: String = "stance"
## JUG-302: en MOVE, `parameters[URGENT_PARAMETER] = true` (repliegue): salen todos ya, sin columna ni turnos.
const URGENT_PARAMETER: String = "urgent"
const GRENADE_PARAMETER: String = "grenade"
const SECONDS_PARAMETER: String = "seconds"
## En TAKE_COVER (D077), MOVE y OCCUPY_COVER_LINE (D133), `parameters[SPRINT_PARAMETER] = true`
## hace ir corriendo.
const SPRINT_PARAMETER: String = "sprint"
## D170, D211: en esas mismas órdenes, `parameters[GAIT_PARAMETER]` = GAIT_TACTICAL (trote apuntando).
## Sin él, el trote de siempre (low ready); `sprint` manda sobre él.
const GAIT_PARAMETER: String = "gait"
const GAIT_TACTICAL: String = "tactical"
## JUG-082 (D269): paso sigiloso (Locomotion.STEALTH_SPEED): no se oyen los pasos (HearingService).
const GAIT_STEALTH: String = "stealth"
## F6-3 (D275): en MOVE, `parameters[FLANK_PARAMETER] = true`: cada uno rodea las zonas batidas que
## conoce (FlankRouter). La marcha sigilosa (GAIT_STEALTH) también lo hace.
const FLANK_PARAMETER: String = "flank"
## En MOVE (D134), `parameters[PRECISE_PARAMETER] = true`: llega a PRECISE_ARRIVE_DISTANCE (asomarse por un canto).
const PRECISE_PARAMETER: String = "precise"
## JUG-038 (D221): en MOVE, `parameters[GATHER_PARAMETER] = true`: agruparse a cubierto sin tomar
## posiciones (`GatherPlanner`), junto a la cobertura o apartados de la vista dentro de una casa.
const GATHER_PARAMETER: String = "gather"
## JUG-042 (D226): en MOVE, `parameters[CLEAR_PARAMETER]` = cómo entra en el edificio del destino
## (menú de la casa): CLEAR_NONE sin despejar; CLEAR_TACTICAL o CLEAR_AGGRESSIVE despejan todas sus
## habitaciones (`RoomClearing`), la agresiva con granada y más deprisa. Sin él, lo que diga el
## botón «Despejar» del escuadrón para las habitaciones del camino (D224).
const CLEAR_PARAMETER: String = "clear"
const CLEAR_NONE: String = "none"
const CLEAR_TACTICAL: String = "tactical"
const CLEAR_AGGRESSIVE: String = "aggressive"
## JUG-077 (F6-7): en OCCUPY_COVER_LINE, `parameters[DEFEND_PARAMETER] = true`: defender el edificio
## del destino (menú de la casa, «Defender la casa»): se reparten por sus habitaciones
## (`SquadController.plan_defense`), sin despejar.
const DEFEND_PARAMETER: String = "defend"
## JUG-081 (D268): con DEFEND_PARAMETER, defender solo esta habitación (room_id) vigilando estas
## entradas (claves de `SquadController._entry_threats`, Array[String]): el repliegue de un defensor.
const DEFEND_ROOM_PARAMETER: String = "defend_room"
## JUG-083 (D270): en SUPPRESS, `parameters[THROUGH_WALL_PARAMETER] = true`: se dispara a través de
## una pared fina (BlindFire, al oír a alguien detrás).
const THROUGH_WALL_PARAMETER: String = "through_wall"
const WATCH_KEYS_PARAMETER: String = "watch_keys"

## Emisor de las órdenes que los soldados se dan a sí mismos (fuego y cobertura autónomos).
const AUTONOMOUS_ISSUER_ID: String = "auto"
## Emisor de los pasos de una orden de escuadrón en curso (saltos y supresión de un avance).
## Son parte de la orden del jugador: no van al registro, pero tampoco son iniciativa propia.
const SQUAD_ISSUER_ID: String = "squad"

var command_id: String = ""
var issuer_id: String = ""
var faction_id: String = ""
var issued_tick: int = 0
var actor_ids: Array[String] = []
var kind: Kind = Kind.MOVE
var target_entity_id: String = ""
var target_position: Vector3 = Vector3.ZERO
var parameters: Dictionary = {}


func kind_name() -> String:
	return Kind.keys()[kind]


func is_autonomous() -> bool:
	return issuer_id == AUTONOMOUS_ISSUER_ID


## No va al registro del jugador: órdenes autónomas y pasos de una orden de escuadrón.
func is_quiet() -> bool:
	return issuer_id == AUTONOMOUS_ISSUER_ID or issuer_id == SQUAD_ISSUER_ID
