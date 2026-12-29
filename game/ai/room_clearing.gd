class_name RoomClearing
extends Node

## JUG-040 (D224): entrar despejando. Una orden del jugador (MOVE, también agrupándose, u
## OCCUPY_COVER_LINE) cuyo camino entra en las habitaciones de un edificio no las cruza como un
## campo abierto: el escuadrón despeja cada habitación del camino antes de pasar a la siguiente
## (docs/16-cqb-interiores.md, P-9, en versión jugable):
## - FILA: se forman junto a la pared, a un lado del portal (no delante de él). JUG-041: se forma
##   encadenada: el primer sitio, junto al marco, es del más cercano; los demás esperan un paso
##   apartados de la pared y el más cercano al siguiente sitio libre se pone detrás del último que
##   llegó. Nadie tiene que meterse entre dos compañeros ya parados;
## - ENTRADA: entran de uno en uno al trote apuntando, sin pararse en el umbral (el siguiente
##   sale cuando el anterior ya está dentro), cada uno a su punto de dominio: los dos primeros a
##   los lados, a un tercio del fondo; el tercero y el cuarto, cerca de la pared de entrada. Como
##   mucho entran MAX_ENTRANTS (2 en habitaciones pequeñas); el resto espera en la fila;
## - BARRIDO: en su punto, cada uno mira sus puntos de control (la esquina que no se ve desde la
##   puerta, la del fondo de su lado y el centro) con el fusil al hombro;
## - DESPEJADA: todos barrieron (o pasaron CLEAR_TIMEOUT desde que entró el primero) y nadie ve
##   a un enemigo capaz dentro desde hace QUIET_SECONDS. Si ven uno, no entra nadie más hasta
##   que cae o deja de verse (el fuego es el de siempre, AutonomousFire).
## JUG-043 (D227), para que no pierdan tiempo ni apunten a cualquier lado:
## - en la fila miran hacia la puerta, a lo largo de la pared (no contra ella); el último de una
##   fila de tres o más cubre la retaguardia;
## - entran en flujo: el siguiente sale cuando el anterior ya dejó su sitio (FLOW_GAP), no cuando
##   ya está dentro;
## - ya dentro, apuntan a su primer punto de control mientras andan (`Locomotion.heading`), no al
##   llegar;
## - al terminar su barrido, cada puerta o hueco de la habitación que no es la entrada lo cubre el
##   que tiene más cerca; los demás, la esquina del fondo de su lado;
## - al llegar al destino final miran hacia la abertura más cercana de su habitación.
## Después, la fila del portal siguiente (dentro de la habitación ya despejada) o, en la última,
## la orden original (con emisor `squad`), y la del jugador se cierra cuando cada uno la
## termina. Una habitación despejada por el bando no se repite durante MEMORY_SECONDS.
## No despeja: corriendo (doble clic: el jugador decide entrar a la carrera), con el escuadrón en
## «Despejar: no» (`Squad.clear_rooms`), o si el camino no entra en ninguna habitación.
## Una orden nueva del jugador saca al soldado del despeje; una baja en la entrada lo detiene
## (los demás aguantan donde están: decide el jugador).
## JUG-042 (D226), menú de la casa (`Command.CLEAR_PARAMETER`): «Entrar» no despeja; «Entrada
## táctica» y «Entrada agresiva» despejan todas las habitaciones del edificio (las del camino al
## destino y después las demás, cada una desde una ya despejada), aunque el escuadrón tenga
## «Despejar: no» o se hayan despejado hace poco. La agresiva, como se despeja hoy en Ucrania:
## - GRANADA: con la fila formada, el primero que tenga una se pone ante el hueco, la lanza a un
##   punto de la habitación al que llega sin tocar marco ni pared (el vuelo se comprueba desde la
##   mano, al planearlo y otra vez al soltarla) y cuya explosión no alcance a nadie del bando
##   (simulada antes), y vuelve a su sitio; entran en cuanto explota. Sin granadas o sin punto
##   seguro, no la lanza y entran sin ella. Con la puerta cerrada, primero la tumba de una
##   patada (DoorBreaching, al ir a cruzarla) y después la lanza;
## - ENTRADA más seguida (el siguiente no espera a que el anterior esté dentro) y, en su punto,
##   cada uno dispara una ráfaga corta a cada punto de control en vez de solo mirarlo
##   (reconocimiento por fuego; SUPPRESS, que espera si un compañero cruza la línea). Con el
##   fusil al hombro el paso es el mismo trote apuntando: lo rápido es el ritmo.

## JUG-061 (D245): no entran todos. Entran tantos como caben en la habitación más grande del
## camino; el resto apoya desde fuera (EntrySupport): granadas o humo por las ventanas, o fuego de
## supresión, según el botón del escuadrón, y entran al final con los demás.

## JUG-073 (D258): el usuario: «se estorban demasiado porque todos los soldados van a despejar un
## solo cuarto a la vez [...] deberia pasar es que se dividan a ir limpiando los demas cuartos» y
## «quiero que las posiciones se renueven al ingresar a la casa o edificio y vayan siendo dinamicas
## segun la conveniencia». Las habitaciones de una orden son un plan común (`Plan`) y el despeje va
## por equipos (`Clearing`, cada uno con su clave):
## - REPARTO: ya dentro, al despejar una habitación, si hay varias que ya se pueden despejar (desde
##   una despejada) y gente para dos equipos de MIN_TEAM o más, se reparten: cada equipo a una de
##   las más cercanas, con los que tiene más cerca de su entrada. Cada equipo coge después la
##   siguiente libre más cercana (por la entrada más corta desde lo ya despejado); sin ninguna
##   libre, cubre desde donde está (HOLD). Cuando ya no queda nada que despejar, se juntan y dan la
##   orden original. Una entrada abandonada o detenida por una baja no la repite otro equipo.
## - PUESTOS AL MOMENTO: dentro, la fila de cada puerta se decide al llegar a ella: solo los que van
##   a entrar (los puntos de dominio de la habitación), los más cercanos, del lado del marco por el
##   que llegan (si tiene pared) y sin pisar a los otros equipos; los demás no se mueven salvo que
##   tapen la entrada (`_make_way`). Se entra en cuanto los que entran están en su sitio.

signal room_cleared(command_id: String, building: Building, room_id: String)
signal member_finished(command_id: String, entity_id: String, outcome: OrderOutcome.Kind)

enum Phase { STACK, GRENADE, ENTER, FINAL, HOLD }
## JUG-042: la granada: tumbar la puerta si está cerrada, ir ante el hueco, quitar la anilla y,
## lanzada, esperar a que explote.
## JUG-062 (D246): REACH: el brazo asoma por el canto y la suelta (CornerThrow).
enum GrenadeStage { BREACH, APPROACH, WINDUP, WAIT, REACH }

## Fila: a esta distancia de la línea media de la pared, del lado de donde vienen (m), desde
## STACK_GAP más allá del marco y cada STACK_SPACING a lo largo de la pared. JUG-044: 0,6 (antes
## 0,45): con el radio del cuerpo (0,35) el borde quedaba a 0,1 m del hueco, a la vista de casi
## cualquier punto de la habitación.
const STACK_DEPTH: float = 0.7
const STACK_GAP: float = 0.6
const STACK_SPACING: float = 0.9
const MAX_STACK_SLOTS: int = 8
const STACK_ARRIVED: float = 0.6
const STACK_TIMEOUT_SECONDS: float = 10.0
## JUG-041: quien aún no tiene su sitio espera a esto más de la pared que él (m).
const STACK_WAIT_OFFSET: float = 1.3
## JUG-063 (D247): quien no cabe en la fila (la pared se acaba o la corta alguien del apoyo en
## su ventana) se pone a un costado: a estas distancias de la línea media de la pared (m), junto a
## los primeros sitios de la fila, fuera del embudo del hueco (al menos FLANK_MIN_DEGREES de su
## normal) y con línea hasta la puerta. Un sitio de la fila a menos de FLANK_BLOCKED de un sitio
## del apoyo está ocupado: la fila acaba ahí.
const FLANK_DEPTHS: Array[float] = [1.6, 2.1, 1.2, 2.6]
const FLANK_MIN_DEGREES: float = 50.0
const FLANK_BLOCKED: float = 0.9
const FLANK_EYE: float = 1.4
## JUG-044 (D228): un sitio de la fila está a cubierto si la pared está a esto de él (m), hacia
## la habitación, a la altura del pecho.
const STACK_WALL_REACH: float = 1.1
const STACK_WALL_HEIGHT: float = 1.2
## Puntos de dominio: a esto de las paredes (m, desde su línea media), y los cercanos a esta
## profundidad desde la pared de entrada.
const DOMINION_MARGIN: float = 0.9
const NEAR_DEPTH: float = 1.0
const NEAR_REACH: float = 1.5
const MAX_ENTRANTS: int = 4
## Habitación pequeña: entran solo dos.
const SMALL_AREA: float = 9.0
const SMALL_WIDTH: float = 3.0
const MIN_DOMINION_SPACING: float = 0.75
## Entre la salida de uno y la del siguiente, como poco (s); si el anterior no ha entrado a los
## ENTRY_TIMEOUT_SECONDS, sale igual (no se atasca la fila).
const ENTRY_INTERVAL_SECONDS: float = 0.4
const ENTRY_TIMEOUT_SECONDS: float = 3.0
## JUG-043: el siguiente sale cuando el anterior se ha alejado esto de su sitio (m).
const FLOW_GAP: float = 1.0
## En la fila miran a esto de la puerta, del lado de fuera (m).
const STACK_LOOK_OUT: float = 0.6
## Desde cuántos en la fila el último cubre la retaguardia.
const REAR_GUARD_MIN: int = 3
## Si a esto nadie ha entrado, el despeje se abandona (s).
const ENTER_ABORT_SECONDS: float = 15.0
## Cada punto de control se mira esto, con el fusil alineado (s; desvío ≤ CHECK_ALIGNED).
const CHECK_SECONDS: float = 0.4
const CHECK_ALIGNED: float = 0.26
const CLEAR_TIMEOUT_SECONDS: float = 6.0
const QUIET_SECONDS: float = 1.0
const MEMORY_SECONDS: float = 60.0
## Una baja a menos de esto del portal mientras entran detiene el despeje (m).
const THRESHOLD_DOWN_DISTANCE: float = 2.0
## El fusil al hombro mientras despeja (ticks, se renueva).
const HOLD_TICKS: int = 20
const ARRIVED_DISTANCE: float = 1.0
const PATH_STEP: float = 0.25
## JUG-042: entrada agresiva. JUG-062 (D246): ya no se lanza a 0,8 m delante del hueco
## (THROW_STANDOFF) sino junto al marco (CornerThrow).
const THROW_ARRIVED: float = 0.25
## Ir al hueco (como mucho), quitar la anilla y, tras la explosión, esto antes de entrar (s).
const THROW_APPROACH_SECONDS: float = 4.0
## JUG-062: quitar la anilla tapado por la pared (antes 0,6 s ante el hueco).
const WINDUP_SECONDS: float = 0.3
const AFTER_BLAST_SECONDS: float = 0.3
const GRENADE_TIMEOUT_SECONDS: float = 30.0
## JUG-045 (D229): cuánto espera, ya listo para lanzar, a que los que se cubren lleguen (s), y
## cuántas veces rehace el plan si al soltarla el vuelo ya no sale limpio.
## JUG-047 (D231): con alguno yendo a una cobertura lejana, lo que tarde en llegar al paso táctico
## más COVER_WAIT_MARGIN, hasta COVER_WAIT_MAX_SECONDS.
const COVER_WAIT_SECONDS: float = 6.0
const COVER_WAIT_MARGIN: float = 2.0
const COVER_WAIT_MAX_SECONDS: float = 12.0
## JUG-047 (D231): si en la pared de la entrada no hay un sitio que lo tape de la explosión, busca
## una cobertura (CoverService) a esto como mucho en línea recta y por el camino (m).
const SHELTER_SEARCH_RADIUS: float = 15.0
const SHELTER_MAX_PATH: float = 20.0
const MAX_GRENADE_REPLANS: int = 2
## JUG-075 (D259): con otro equipo de la orden al alcance de la explosión (llegó después de
## planearla), no la suelta; si sigue ahí a los tantos segundos de empezar a prepararla, entran
## sin granada.
const SIBLING_WAIT_SECONDS: float = 8.0
const SIBLING_TEXT: String = "otro equipo está al alcance de la explosión en %s"
## JUG-074 (D263): con alguno del propio equipo aún al alcance pasada la espera a cubierto, esto
## más antes de entrar sin granada (s).
const TEAM_WAIT_SECONDS: float = 4.0
const TEAM_TEXT: String = "uno del equipo sigue al alcance de la explosión en %s"
## JUG-074 (D263): cuánto camino por delante de cada uno se mira (lo que anda mientras se asoma y
## arde la mecha, con margen) y cada cuánto (m).
const ROUTE_CHECK_DISTANCE: float = 10.0
const ROUTE_CHECK_STEP: float = 0.5
## JUG-074 (D263): con la granada de otro equipo ardiendo, cuánto camino por delante se mira para
## pararse antes de salir al descubierto (m; se mira cada tick).
const HOLD_LOOKAHEAD: float = 1.5
## Para tumbar la puerta va a esto del marco, al otro lado (m).
const BREACH_REACH: float = 0.6
## JUG-075 (D259): si se queda parado sin llegar a la puerta (lo frenó un compañero en un pasillo
## estrecho y la marcha se rindió), lo intenta otra vez a los tantos segundos.
const BREACH_RETRY_SECONDS: float = 1.0
## JUG-074 (D262): igual con su sitio de la fila de dentro (y de la escalera): parado sin llegar,
## vuelve a ir cada tantos segundos.
const STACK_RETRY_SECONDS: float = 1.5
## JUG-044: partes de cada uno, en su sitio de la fila, que la pared tiene que tapar: los bordes
## del cuerpo a esto del centro a lo largo de la pared (m, el radio de su cápsula) y la cabeza a
## esta altura.
const BLAST_SHOULDER: float = 0.35
## JUG-078: margen de dónde puede acabar la granada respecto a lo simulado (m) y en cuántas
## direcciones se mira.
const BLAST_SCATTER: float = 0.9
## JUG-079: un sitio a cubierto al que se llega pasando a menos de esto (m) de donde se pone el que
## la lanza, solo si no hay otro.
const THROWER_CLEARANCE: float = 0.6
## JUG-080 (D267): veces que reaccionan a una escalera defendida (por escalera) y cuántos suben
## juntos al reintentarlo sin granada.
const MAX_STAIRS_REACTIONS: int = 2
const STAIRS_PAIR: int = 2
## JUG-080 (D267): granada por la escalera. Desde dónde se lanza: hacia atrás del arranque y a un
## costado del tramo (m); de dónde sale la mano (m hacia el tramo y de alto); a dónde va: más allá de
## la salida (m, en orden de preferencia) y a un costado; dónde se cubren: anillos alrededor del
## arranque (m).
const STAIRS_THROW_BACKS: Array[float] = [0.5, 0.9, 0.2]
const STAIRS_THROW_ASIDE: float = 0.35
const STAIRS_HAND_REACH: float = 0.5
const STAIRS_HAND_HEIGHT: float = 1.7
const STAIRS_GRENADE_DEPTHS: Array[float] = [1.5, 2.2, 1.0, 3.0]
const STAIRS_GRENADE_ASIDE: float = 0.8
const STAIRS_SHELTER_RINGS: Array[float] = [1.2, 1.8, 2.5, 3.2]
## JUG-079: atascado camino de su sitio a cubierto más de esto (s), se queda donde está si ya está tapado.
const BLOCKED_SHELTER_SECONDS: float = 1.0
## Por debajo de esto (m/s), con orden de andar, no avanza.
const BLOCKED_SPEED: float = 0.15
const BLAST_SCATTER_DIRECTIONS: int = 4
const BLAST_HEAD_HEIGHT: float = 1.6
## Puntos de caída: a esta parte del fondo, entre los límites (m), y a lo largo del marco.
const GRENADE_DEPTH_FACTOR: float = 0.55
const GRENADE_MIN_DEPTH: float = 1.5
const GRENADE_ALONG: float = 1.2
## JUG-044: si en el centro no es segura, a las esquinas de la pared de entrada, a esta distancia
## de ella (m): no se ven desde los lados del marco.
const GRENADE_CORNER_DEPTH: float = 1.2
## En la agresiva sale uno cada esto, sin esperar a que el anterior esté dentro (s).
const AGGRESSIVE_ENTRY_INTERVAL_SECONDS: float = 0.5
const BURST_SECONDS: float = 0.4
const AGGRESSIVE_QUIET_SECONDS: float = 0.5
## JUG-073 (D258): equipos de al menos MIN_TEAM; la fila de dentro espera esto como mucho (s);
## quien no entra y está a menos de MAKE_WAY_DISTANCE del centro del hueco se aparta.
const MIN_TEAM: int = 2
const INTERIOR_STACK_TIMEOUT_SECONDS: float = 6.0
const MAKE_WAY_DISTANCE: float = 1.5
## Al ir hacia una entrada, este punto queda a esto del marco, del lado de donde se viene (m).
const APPROACH_OFFSET: float = 0.8
## Altura libre que necesita un sitio (m, de HEADROOM_FROM a HEADROOM sobre el suelo).
const HEADROOM_FROM: float = 0.4
const HEADROOM: float = 1.85
## Hasta cuánto queda el navmesh por encima del suelo (m), con holgura.
const NAVMESH_FLOAT: float = 0.6
## Los puntos de dominio cerca de la entrada quedan al menos a esto del borde del hueco, a lo largo
## de la pared (m): parado ante el hueco tapa la entrada a los demás.
const FUNNEL_MARGIN: float = 0.45
const SPLIT_TEXT: String = "[CQB] %s: se reparten: %s"
## JUG-075 (D259): la escalera. Suben (o bajan) de dos en dos; la rejilla con la que se buscan sitios
## en la habitación de arriba, lo que se apartan de la boca de la escalera y de las otras puertas,
## y la separación entre ellos (m).
const STAIRS_ENTRANTS: int = 2
const STAIRS_GRID: float = 0.5
const STAIRS_CLEAR: float = 1.2
const STAIRS_DOOR_CLEAR: float = 1.0
const STAIRS_SPACING: float = 0.85
## Diferencia de altura con el suelo de la planta que aún es esa planta (el navmesh va algo por
## encima del suelo) (m).
const STAIRS_FLOOR_TOLERANCE: float = 0.6
## JUG-078 (D265): la salida de una escalera (`blocks_stairs_exit`): hasta esto (m) más allá de su
## extremo, y este margen a cada lado del tramo.
const STAIRS_EXIT_DEPTH: float = 1.1
const STAIRS_EXIT_MARGIN: float = 0.25
## Dónde se busca sitio para salir de la escalera (`off_stairs_spot`): radios (m) y direcciones.
const OFF_STAIRS_RINGS: Array[float] = [1.0, 1.5, 2.0, 2.6]
const OFF_STAIRS_DIRECTIONS: int = 12
## Hasta esta altura sobre el pie de la escalera (con el navmesh, algo por encima del suelo) un
## puesto puede caer en los primeros peldaños (m).
const STAIRS_LOW_STEP: float = 0.7
## El segundo punto de dominio, cerca de la boca: como mucho a esto andando (m).
const STAIRS_NEAR_LENGTH: float = 3.0
## Sitios de la fila al pie: cuánto se apartan de la boca y a los lados (m).
const STAIRS_STACK_DEPTHS: Array[float] = [0.7, 1.4, 0.0, -0.7, -1.4, 2.1]
const STAIRS_STACK_LATERALS: Array[float] = [0.0, -0.9, 0.9, -1.8, 1.8]
## El segundo, a la espera cerca del pie (m), sin estorbar el camino del primero; se sube en
## cuanto el primero está en el pie y el segundo a menos de STAIRS_SECOND_READY de él.
const STAIRS_SECOND_REACH: float = 3.0
const STAIRS_SECOND_READY: float = 2.5
## Cada cuánto se mira si el segundo llega antes al pie que el primero (se cambian) (ticks).
const STAIRS_SWAP_TICKS: int = 10
const STAIRS_SWAP_MARGIN: float = 0.5
## JUG-075 (D259): dentro, sin sitio pegado a la pared junto al marco, se espera cerca de la
## puerta: a un costado a menos de esto de ella (m)…
const INTERIOR_FLANK_REACH: float = 2.3
## …o detrás de la entrada, a estas distancias del marco hacia atrás y a los lados (m). Antes
## podía tocarle un costado lejano (al fondo de un rellano estrecho) y se cruzaba con otro equipo.
const INTERIOR_BACK_DEPTHS: Array[float] = [1.4, 2.3, 3.2]
const INTERIOR_BACK_LATERALS: Array[float] = [0.0, -0.8, 0.8]
const STAIRS_TEXT: String = "[CQB] %s: todos juntos a la escalera; %s a %s"
const CLEARED_TEXT: String = "[CQB] %s: %s despejada"
const GRENADE_TEXT: String = "[CQB] %s: %s lanza una granada en %s"
const NO_GRENADE_TEXT: String = "[CQB] %s: %s; entran sin granada"
const HALTED_TEXT: String = "[CQB] %s: baja en la entrada de %s; aguantan donde están"
const STAIRS_DEFENDED_TEXT: String = "[CQB] %s: defienden la escalera de %s; se repliegan al pie"
const ABANDONED_TEXT: String = "[CQB] %s: no consiguen entrar en %s; despeje abandonado"

var enabled: bool = true
## Habitaciones despejadas que se han anunciado (para las pruebas).
var cleared_count: int = 0
## Filas que terminaron por STACK_TIMEOUT_SECONDS sin formarse, y lo que tardó la última (s).
var stack_timeouts: int = 0
var last_stack_seconds: float = 0.0
## JUG-073: lo que más tardó en formarse una fila dentro del edificio (s).
var max_interior_stack_seconds: float = 0.0
## JUG-075: lo que más tardó en formarse la fila de cada habitación de dentro (id → s).
var interior_stack_by_room: Dictionary = {}
## JUG-075: lo mismo al pie (o en lo alto) de una escalera, donde se junta todo el escuadrón (s).
var max_stairs_stack_seconds: float = 0.0

var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
## JUG-085 (D272): habitaciones en las que la agresiva decidió lanzar granada por sospecha (pruebas).
var suspected_rooms: Array[String] = []
var _clock: SimulationClock
var _squads: SquadRoster
var _buildings: Array[Building] = []
var _map: RID
var _grenades: GrenadeService
var _cover: CoverService
## Para simular dónde no alcanza la granada a los propios (no gasta la semilla de la batalla).
var _grenade_rng := RandomNumberGenerator.new()
## JUG-074 (D263): entity_id → true de los parados por la granada de otro equipo (`blast_hold`).
var _blast_held: Dictionary = {}
var _support := EntrySupport.new(self)
## Clave del equipo (JUG-073: la de la orden o «orden#n») -> Clearing.
var _clearings: Dictionary = {}
## "faction|building_id|room_id" -> tick en que se despejó.
var _cleared_at: Dictionary = {}


class Step:
	extends RefCounted
	var building: Building
	var portal_id: String
	## La habitación en la que se entra y la de la que se viene.
	var room_id: String
	var from_room: String
	## JUG-074 (D262): habitación a la que solo se llega desde la calle (o desde una de esas): se
	## despeja al final y no cuenta para acabar su planta antes de la escalera.
	var annex: bool = false


## JUG-073 (D258): lo que comparten los equipos de una orden: las habitaciones por despejar (en el
## orden del plan) y cuáles están despejadas, cogidas por un equipo o abandonadas
## ("edificio|habitación").
class Plan:
	extends RefCounted
	var steps: Array[Step] = []
	var done: Dictionary = {}
	## -> clave del equipo que la despeja.
	var claimed: Dictionary = {}
	var failed: Dictionary = {}
	var forks: int = 0


class Clearing:
	extends RefCounted
	var command_id: String
	## JUG-073 (D258): clave del equipo (la de la orden; los demás, «orden#n»), el plan que comparte
	## con los otros equipos y la habitación que despeja (o la última que despejó).
	var key: String
	var plan: Plan
	var active: Step
	## La fila es dentro del edificio, y cuántos tienen que estar en ella para entrar.
	var interior: bool = false
	var stack_need: int = 0
	## JUG-075: ya mandó arriba a los que no entraban por la escalera.
	var followers_sent: bool = false
	var faction_id: String
	## Command.CLEAR_TACTICAL o CLEAR_AGGRESSIVE.
	var mode: String = Command.CLEAR_TACTICAL
	## JUG-078 (D265): del menú de la casa (toda la casa): al acabar, la defienden.
	var secure: bool = false
	var kind: Command.Kind
	var parameters: Dictionary
	var target: Vector3
	var members: Array[String] = []
	## Las del plan (JUG-073: las mismas para todos los equipos); `step_index`, cuántas lleva.
	var steps: Array[Step] = []
	var step_index: int = 0
	var phase: Phase = Phase.STACK
	var phase_tick: int = 0
	## entity_id -> a dónde va en la fila (su sitio o donde espera).
	var stack: Dictionary = {}
	## JUG-074: entity_id -> tick de su último reintento de llegar a su sitio de la fila.
	var stack_retry: Dictionary = {}
	## JUG-041: sitios de la fila desde el marco, dónde se espera cada uno, quiénes ya están en su
	## sitio (en orden) y quién va al siguiente.
	var stack_slots: Array[Vector3] = []
	var stack_waits: Array[Vector3] = []
	var stack_order: Array[String] = []
	var stack_head: String = ""
	## JUG-063 (D247): desde qué sitio de `stack_slots` ya no es la fila junto a la pared sino un
	## puesto a un costado de ella (`_flank_spots`), apuntando a la puerta.
	var stack_flank_from: int = 0
	## Los que entran, en orden, con su punto de dominio y sus puntos de control.
	var entrants: Array[String] = []
	var dominion: Dictionary = {}
	var checks: Dictionary = {}
	## entity_id -> índice del punto de control que mira y tick desde el que lo mira alineado.
	var check_index: Dictionary = {}
	var check_since: Dictionary = {}
	var launched: int = 0
	var last_launch_tick: int = 0
	## JUG-043: de dónde salió el último que entró; a dónde mira cada uno al terminar su barrido.
	var launch_from: Vector3 = Vector3.INF
	var rest: Dictionary = {}
	var first_inside_tick: int = -1
	var last_enemy_tick: int = -1
	## JUG-080 (D267): asalto a una escalera defendida: cuántas veces reaccionaron en este paso, si hay
	## que reaccionar (alguien cayó subiendo), salud de cada uno al empezar a subir y si suben de dos
	## en dos.
	var stairs_reactions: int = 0
	var stairs_contact: bool = false
	var climb_health: Dictionary = {}
	## JUG-085 (D272): en la agresiva, ráfaga a cada punto del barrido (reconocimiento por fuego):
	## solo si se sospecha que hay alguien en la habitación o es una escalera (se decide al entrar).
	var recon_by_fire: bool = false
	var stairs_pair: bool = false
	## JUG-042: la granada (quién, desde dónde, a dónde, cuál y en qué paso) y las ráfagas
	## ("entity_id|índice" -> si se tiró).
	var thrower_id: String = ""
	var grenade_replans: int = 0
	## JUG-047: cuánto espera a que estén a cubierto (ticks; COVER_WAIT_SECONDS o más si van lejos).
	var cover_wait_ticks: int = 0
	var throw_spot: Vector3
	var throw_target: Vector3
	## JUG-062: de dónde sale la granada (la mano por el canto) y el lado del marco.
	var throw_hand: Vector3 = Vector3.INF
	var throw_tick: int = 0
	## JUG-074 (D263): de dónde sale la explosión de la granada lanzada (donde cae y donde queda
	## tras rodar); vacío sin granada en el aire.
	var blast_origins: Array[Vector3] = []
	var grenade_id: String = ""
	var grenade_stage: GrenadeStage = GrenadeStage.APPROACH
	var stage_tick: int = 0
	var bursts: Dictionary = {}
	## entity_id -> command_id de la orden final, y destino.
	var final_orders: Dictionary = {}
	var final_targets: Dictionary = {}
	## JUG-061: el apoyo exterior (EntrySupport): quiénes, qué hacen en esta habitación y cómo va.
	var supporters: Array[String] = []
	var support_action: int = 0
	var support_stage: int = 0
	var support_tick: int = 0
	var support_actor: String = ""
	var support_grenade: String = ""
	var support_target: Vector3 = Vector3.INF
	var support_window: String = ""
	## entity_id -> sitio del apoyo; quienes ya recibieron la orden de suprimir.
	var support_spots: Dictionary = {}
	var support_ordered: Dictionary = {}
	## JUG-064: entity_id -> {side, retry} de los que suprimen asomados por el canto.
	var support_peek: Dictionary = {}
	var support_fire_tick: int = -1
	var support_wait_tick: int = -1
	## La fila ya está formada y espera al apoyo.
	var support_wanted: bool = false
	## JUG-062: cuándo soltó el apoyo su granada (para recoger el brazo).
	var support_thrown_tick: int = 0
	## JUG-063: a dónde mira el apoyo quieto (fuera de la ventana que cubre); INF sin ventana.
	var support_look: Vector3 = Vector3.INF

	## La habitación que despeja (sin `active`, como antes de JUG-073, la de `step_index`).
	func current() -> Step:
		return active if active != null else steps[step_index]


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, clock: SimulationClock, squads: SquadRoster,
		buildings: Array[Building], map: RID, grenades: GrenadeService = null, cover: CoverService = null) -> void:
	_grenades = grenades
	_cover = cover
	_dispatcher = dispatcher
	_registry = registry
	_clock = clock
	_squads = squads
	_buildings = buildings
	_map = map
	dispatcher.command_resolved.connect(_on_command_resolved)


func is_clearing(entity_id: String) -> bool:
	return not clearing_of(entity_id).is_empty()


## ID de la orden que despeja `entity_id`, o "".
func clearing_of(entity_id: String) -> String:
	var team := _team_of(entity_id)
	return team.command_id if team != null else ""


## JUG-073: el equipo de `entity_id`, o null.
func _team_of(entity_id: String) -> Clearing:
	for clearing: Clearing in _clearings.values():
		if clearing.members.has(entity_id):
			return clearing
	return null


## JUG-073: los equipos de la orden `command_id` que están despejando una habitación:
## [{room, size}].
func active_teams(command_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for clearing: Clearing in _clearings.values():
		if clearing.command_id == command_id and clearing.phase in [Phase.STACK, Phase.GRENADE, Phase.ENTER]:
			result.append({"room": clearing.current().room_id, "size": _alive(clearing).size()})
	return result


## JUG-073: las habitaciones del plan que nadie ha despejado, cogido ni abandonado, en su orden.
func upcoming_steps(clearing: Clearing) -> Array[Step]:
	var steps: Array[Step] = []
	for step in clearing.plan.steps:
		var key := _plan_key(step)
		if not clearing.plan.done.has(key) and not clearing.plan.claimed.has(key) and not clearing.plan.failed.has(key):
			steps.append(step)
	return steps


## JUG-073: los soldados de los otros equipos de la misma orden (sin el apoyo exterior).
func sibling_units(clearing: Clearing) -> Array[Soldier]:
	var units: Array[Soldier] = []
	if clearing.plan == null:
		return units
	for team in _teams(clearing.plan):
		if team != clearing:
			units.append_array(_alive(team))
	return units


func _teams(plan: Plan) -> Array[Clearing]:
	var teams: Array[Clearing] = []
	for clearing: Clearing in _clearings.values():
		if clearing.plan == plan:
			teams.append(clearing)
	return teams


static func _plan_key(step: Step) -> String:
	return _room_plan_key(step.building, step.room_id)


static func _room_plan_key(building: Building, room_id: String) -> String:
	return "%s|%s" % [building.building_id, room_id]


## JUG-061: `entity_id` apoya desde fuera una entrada.
func is_supporting(entity_id: String) -> bool:
	var team := _team_of(entity_id)
	return team != null and team.supporters.has(entity_id)


## «despejando la habitación oeste: entra», o "".
func describe(entity_id: String) -> String:
	var clearing := _team_of(entity_id)
	if clearing == null or clearing.phase == Phase.FINAL:
		return ""
	if clearing.supporters.has(entity_id):
		return _support.describe(clearing, entity_id)
	if clearing.phase == Phase.HOLD:
		return "despejando: cubre lo despejado mientras otros entran"
	var room_name := clearing.current().building.display_name_of(clearing.current().room_id)
	if clearing.phase == Phase.STACK:
		return "despejando %s: en fila junto a la entrada" % room_name
	if clearing.phase == Phase.GRENADE:
		return "despejando %s: %s" % [room_name, "lanza una granada" if entity_id == clearing.thrower_id \
			else "espera la granada en la fila"]
	if not clearing.entrants.has(entity_id):
		return "despejando %s: espera en la fila" % room_name
	return "despejando %s: entra y barre su sector" % room_name


## Habitaciones del camino de `actors` a `target` que hay que despejar (vacío: no se despeja).
func plan_steps(command: Command, actors: Array[Soldier]) -> Array[Step]:
	var steps: Array[Step] = []
	if not enabled or actors.is_empty() or _buildings.is_empty():
		return steps
	if command.issuer_id == Command.AUTONOMOUS_ISSUER_ID or command.issuer_id == Command.SQUAD_ISSUER_ID:
		return steps
	var mode: String = command.parameters.get(Command.CLEAR_PARAMETER, "")
	if mode == Command.CLEAR_NONE:
		return steps
	var leader := actors[0]
	for unit in actors:
		if unit.entity_id < leader.entity_id:
			leader = unit
	# JUG-042: desde el menú de la casa, toda la casa, diga lo que diga el botón del escuadrón.
	if mode == Command.CLEAR_TACTICAL or mode == Command.CLEAR_AGGRESSIVE:
		return building_steps(leader.global_position, command.target_position)
	if command.parameters.get(Command.SPRINT_PARAMETER, false) == true \
			or command.parameters.get(Command.PRECISE_PARAMETER, false) == true:
		return steps
	for unit in actors:
		var squad := _squads.squad_of(unit.entity_id) if _squads != null else null
		if squad != null and not squad.clear_rooms:
			return steps
	for step in _route_steps(leader.global_position, command.target_position):
		if step.building.home_faction != command.faction_id and not _recently_cleared(command.faction_id, step.building, step.room_id):
			steps.append(step)
	return steps


## Empieza a despejar para la orden `command` (ya validada por el dispatcher).
func start(command: Command, actors: Array[Soldier], steps: Array[Step]) -> void:
	for unit in actors:
		_remove(unit.entity_id, OrderOutcome.Kind.SUPERSEDED)
	var clearing := Clearing.new()
	clearing.command_id = command.command_id
	clearing.faction_id = command.faction_id
	var mode: String = command.parameters.get(Command.CLEAR_PARAMETER, Command.CLEAR_TACTICAL)
	clearing.mode = Command.CLEAR_AGGRESSIVE if mode == Command.CLEAR_AGGRESSIVE else Command.CLEAR_TACTICAL
	clearing.secure = command.parameters.get(Command.CLEAR_PARAMETER, "") in [Command.CLEAR_TACTICAL, Command.CLEAR_AGGRESSIVE]
	clearing.kind = command.kind
	clearing.parameters = command.parameters.duplicate()
	clearing.parameters.erase(Command.CLEAR_PARAMETER)
	clearing.target = command.target_position
	for unit in actors:
		clearing.members.append(unit.entity_id)
	clearing.members.sort()
	clearing.steps = steps
	# JUG-073 (D258): el plan común; este primer equipo lleva la clave de la orden.
	clearing.plan = Plan.new()
	clearing.plan.steps = steps
	clearing.key = clearing.command_id
	_clearings[clearing.key] = clearing
	_support.split(clearing)
	# JUG-075 (D259): empezando junto a una escalera (bajando desde arriba), antes la planta en la
	# que están: no dejan habitaciones sin despejar detrás.
	if _is_stairs(steps[0]):
		var rooms := {}
		for step in steps:
			rooms[_plan_key(step)] = true
		if not _reachable(clearing.plan, rooms, 0):
			_advance(clearing)
			return
	_claim(clearing, steps[0])
	_begin_stack(clearing)


func _physics_process(_delta: float) -> void:
	if _clock == null:
		return
	for clearing: Clearing in _clearings.values():
		for entity_id in clearing.members.duplicate():
			var unit := _registry.get_entity(entity_id) as Soldier
			if unit == null or not unit.is_capable():
				_on_down(entity_id)
		if _clearings.get(clearing.key) != clearing:
			continue
		if clearing.phase != Phase.FINAL:
			_support.tick(clearing)
		match clearing.phase:
			Phase.STACK:
				_step_stack(clearing)
			Phase.GRENADE:
				_step_grenade(clearing)
			Phase.ENTER:
				_step_enter(clearing)
			Phase.FINAL:
				_step_final(clearing)
			Phase.HOLD:
				_step_hold(clearing)
	_update_blast_holds()


# --- Camino -----------------------------------------------------------------------------------

## Portales que cruza el camino del navmesh de `from` a `to`, con la habitación en la que se
## entra; solo los que llevan a una habitación (no los de salida). JUG-075 (D259): también la
## escalera (lo de arriba se despeja como lo demás); sobre los peldaños no se cambia de habitación.
func _route_steps(from: Vector3, to: Vector3) -> Array[Step]:
	var steps: Array[Step] = []
	var path := NavigationServer3D.map_get_path(_map, from, NavigationServer3D.map_get_closest_point(_map, to), true)
	if path.size() < 2:
		return steps
	for building in _buildings:
		var previous := building.room_at(path[0])
		for i in range(1, path.size()):
			var length := GroundMath.flat_distance(path[i - 1], path[i])
			var samples := maxi(1, ceili(maxf(length, absf(path[i].y - path[i - 1].y)) / PATH_STEP))
			for k in range(1, samples + 1):
				var point := path[i - 1].lerp(path[i], float(k) / samples)
				var room_id := building.room_at(point)
				if room_id == previous or _on_stairs(building, point):
					continue
				var portal_id := _portal_between(building, previous, room_id)
				if room_id != Building.OUTSIDE and not portal_id.is_empty():
					var step := Step.new()
					step.building = building
					step.portal_id = portal_id
					step.room_id = room_id
					step.from_room = previous
					steps.append(step)
				previous = room_id
	return steps


## JUG-042: todas las habitaciones del edificio de `target`: primero las del camino desde `from`;
## después las demás, a lo ancho, cada una desde una ya despejada (de la que se entra). La
## habitación en la que ya está `from` no se despeja. JUG-075 (D259): todas las plantas (por la
## escalera); `_reachable` hace que se acabe una planta antes de subir o bajar.
## JUG-074 (D262): las habitaciones a las que solo se entra desde la calle (sin puerta desde
## dentro), al final, desde fuera, por su puerta exterior; y desde ellas, las que cuelgan.
func building_steps(from: Vector3, target: Vector3) -> Array[Step]:
	var steps: Array[Step] = []
	var building: Building = null
	for candidate in _buildings:
		if candidate.contains(target):
			building = candidate
	if building == null:
		return steps
	var visited: Array[String] = []
	var start_room := building.room_at(from)
	if start_room != Building.OUTSIDE:
		visited.append(start_room)
	for step in _route_steps(from, target):
		if step.building == building and not visited.has(step.room_id):
			steps.append(step)
			visited.append(step.room_id)
	var queue := visited.duplicate()
	var annex := false
	while true:
		while not queue.is_empty():
			var room_id: String = queue.pop_front()
			for portal_id in building.portals_of(room_id):
				var beyond := building.other_side(portal_id, room_id)
				if beyond == Building.OUTSIDE or visited.has(beyond):
					continue
				steps.append(_step_into(building, portal_id, beyond, room_id))
				steps.back().annex = annex
				visited.append(beyond)
				queue.append(beyond)
		var outer := _outside_entry(building, visited)
		if outer.is_empty():
			break
		steps.append(_step_into(building, outer, building.other_side(outer, Building.OUTSIDE), Building.OUTSIDE))
		steps.back().annex = true
		annex = true
		visited.append(steps.back().room_id)
		queue.append(steps.back().room_id)
	return steps


static func _step_into(building: Building, portal_id: String, room_id: String, from_room: String) -> Step:
	var step := Step.new()
	step.building = building
	step.portal_id = portal_id
	step.room_id = room_id
	step.from_room = from_room
	return step


## JUG-074: la primera puerta a la calle (no escalera) de una habitación aún sin visitar; "" si no
## hay.
static func _outside_entry(building: Building, visited: Array[String]) -> String:
	for room_id in building.room_ids():
		if visited.has(room_id):
			continue
		for portal_id in building.portals_of(room_id):
			if building.portal(portal_id).kind != Building.PortalKind.STAIRS \
					and building.other_side(portal_id, room_id) == Building.OUTSIDE:
				return portal_id
	return ""


## JUG-075: `point` (global) está sobre los peldaños de una escalera de `building` (entre el
## techo de abajo y el suelo de arriba no es de ninguna habitación).
static func _on_stairs(building: Building, point: Vector3) -> bool:
	var local := building.to_local(point)
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		if portal.kind != Building.PortalKind.STAIRS:
			continue
		var offset := local - portal.center
		var run := Vector3(portal.top.x - portal.center.x, 0.0, portal.top.z - portal.center.z).length()
		var forward := offset.dot(portal.normal)
		if forward >= 0.0 and forward <= run and absf(offset.dot(portal.along())) <= portal.width * 0.5 \
				and local.y >= portal.center.y - 0.1 and local.y <= portal.top.y + 0.1:
			return true
	return false


## JUG-078 (D265): `point` (global) tapa la salida de arriba de una escalera: en la planta de arriba,
## a menos de STAIRS_EXIT_DEPTH más allá del último peldaño (siguiendo el tramo) y a lo ancho del
## tramo más STAIRS_EXIT_MARGIN a cada lado. Ahí parado no deja subir a nadie (medido: semilla 7, uno
## en su sitio de la fila en lo alto de la escalera y dos atascados en los peldaños). Con
## `bottom`, también el pie (lo mismo antes del primer peldaño): para quien se queda (defendiendo,
## cubriendo), que tapaba a los que bajaban (PRC-02, semilla 7). Las filas de las puertas de abajo
## sí pueden usar el pie (quitárselo alargaba esas filas, SC-04).
static func blocks_stairs_exit(building: Building, point: Vector3, bottom: bool = false) -> bool:
	var local := building.to_local(point)
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		if portal.kind != Building.PortalKind.STAIRS:
			continue
		var run := Vector3(portal.top.x - portal.center.x, 0.0, portal.top.z - portal.center.z).length()
		var offset := local - portal.center
		var forward := offset.dot(portal.normal)
		if absf(offset.dot(portal.along())) > portal.width * 0.5 + STAIRS_EXIT_MARGIN:
			continue
		if absf(local.y - portal.top.y) <= STAIRS_FLOOR_TOLERANCE and forward - run >= -0.05 \
				and forward - run <= STAIRS_EXIT_DEPTH:
			return true
		if bottom and absf(local.y - portal.center.y) <= STAIRS_FLOOR_TOLERANCE and -forward >= -0.05 \
				and -forward <= STAIRS_EXIT_DEPTH:
			return true
	return false


## JUG-078 (D265): el sitio más cercano a `unit` (en anillos de OFF_STAIRS_RINGS) en la misma planta
## y en una habitación, fuera de la escalera y de su salida, de pie y a STAIRS_SPACING de los demás
## soldados y de `avoid`. INF si no hay.
func off_stairs_spot(building: Building, unit: Soldier, avoid: Array[Vector3] = []) -> Vector3:
	var space := building.get_world_3d().direct_space_state
	var used: Array[Vector3] = avoid.duplicate()
	for other in _registry.soldiers():
		if other != unit and other.is_capable():
			used.append(other.global_position)
	# JUG-083: a media escalera, la altura de la planta del extremo más cercano. Antes se comparaba con
	# la del soldado, y en la mitad de arriba del tramo ningún suelo quedaba a STAIRS_FLOOR_TOLERANCE:
	# se quedaba cubriendo en la escalera y tapaba el paso (PRC-02 y SA-02, casa 7).
	var floor_y := _stairs_floor_y(building, unit.global_position)
	for ring in OFF_STAIRS_RINGS:
		for i in OFF_STAIRS_DIRECTIONS:
			var wanted := unit.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / OFF_STAIRS_DIRECTIONS) * ring
			var snapped := NavigationServer3D.map_get_closest_point(_map, Vector3(wanted.x, floor_y, wanted.z))
			if GroundMath.flat_distance(snapped, wanted) > 0.3 or absf(snapped.y - floor_y) > STAIRS_FLOOR_TOLERANCE \
					or building.room_at(snapped) == Building.OUTSIDE or _on_stairs(building, snapped) \
					or blocks_stairs_exit(building, snapped, true) or _near_any(snapped, used, STAIRS_SPACING) \
					or not _standable(space, snapped) or not _connected(unit.global_position, snapped):
				continue
			return snapped
	return Vector3.INF


## JUG-083: altura (global) del suelo del extremo más cercano de la escalera en la que está `point`
## (su pie o lo alto); fuera de una escalera, la de `point`.
static func _stairs_floor_y(building: Building, point: Vector3) -> float:
	if not _on_stairs(building, point):
		return point.y
	var local := building.to_local(point)
	var best := INF
	var best_y := local.y
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		if portal.kind != Building.PortalKind.STAIRS or local.y < portal.center.y - 0.1 or local.y > portal.top.y + 0.1:
			continue
		for end_y: float in [portal.center.y, portal.top.y]:
			if absf(local.y - end_y) < best:
				best = absf(local.y - end_y)
				best_y = end_y
	return building.to_global(Vector3(local.x, best_y, local.z)).y


## JUG-075: `point` está en la escalera por encima de sus primeros peldaños (STAIRS_LOW_STEP): ahí
## un puesto tapa la escalera (en lo alto, a los que suben detrás); en los primeros, no.
static func _on_upper_steps(building: Building, point: Vector3) -> bool:
	if not _on_stairs(building, point):
		return false
	var local := building.to_local(point)
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS and local.y > portal.center.y + STAIRS_LOW_STEP:
			return true
	return false


## JUG-075: el portal de `step` es una escalera (se sube de su pie a su último peldaño, o se baja).
static func _is_stairs(step: Step) -> bool:
	return step.building.portal(step.portal_id).kind == Building.PortalKind.STAIRS


## Por dónde se entra en el portal de `step` desde `from_room` (global): el centro del hueco; en
## la escalera, su pie al subir y su último peldaño al bajar.
static func _mouth(step: Step) -> Vector3:
	var portal := step.building.portal(step.portal_id)
	if portal.kind == Building.PortalKind.STAIRS and portal.sides[0] != step.from_room:
		return step.building.to_global(portal.top)
	return step.building.to_global(portal.center)


## JUG-075: por dónde se sale de la escalera de `step` en la habitación a la que se entra.
static func _far_end(step: Step) -> Vector3:
	var portal := step.building.portal(step.portal_id)
	return step.building.to_global(portal.top if portal.sides[0] == step.from_room else portal.center)


static func _portal_between(building: Building, from_room: String, to_room: String) -> String:
	for portal_id in building.portals_of(to_room):
		if building.other_side(portal_id, to_room) == from_room:
			return portal_id
	return ""


func _recently_cleared(faction_id: String, building: Building, room_id: String) -> bool:
	var tick: int = _cleared_at.get(_room_key(faction_id, building, room_id), -1)
	return tick >= 0 and _clock.tick - tick <= roundi(MEMORY_SECONDS * SimulationClock.TICKS_PER_SECOND)


static func _room_key(faction_id: String, building: Building, room_id: String) -> String:
	return "%s|%s|%s" % [faction_id, building.building_id, room_id]


# --- Fila -------------------------------------------------------------------------------------

func _begin_stack(clearing: Clearing) -> void:
	clearing.phase = Phase.STACK
	clearing.phase_tick = _clock.tick
	clearing.stack.clear()
	clearing.stack_slots.clear()
	clearing.stack_waits.clear()
	clearing.stack_order.clear()
	clearing.stack_head = ""
	clearing.entrants.clear()
	clearing.dominion.clear()
	clearing.checks.clear()
	clearing.check_index.clear()
	clearing.check_since.clear()
	clearing.rest.clear()
	clearing.launch_from = Vector3.INF
	clearing.launched = 0
	clearing.first_inside_tick = -1
	clearing.last_enemy_tick = -1
	clearing.thrower_id = ""
	clearing.grenade_replans = 0
	clearing.grenade_id = ""
	clearing.bursts.clear()
	clearing.support_wanted = false
	clearing.stairs_reactions = 0
	clearing.stairs_contact = false
	clearing.climb_health.clear()
	clearing.stairs_pair = false
	var units := _alive(clearing)
	if units.is_empty():
		_drop(clearing)
		return
	var step := clearing.current()
	var center := step.building.portal_center(step.portal_id)
	# Por cercanía al portal: el primero de la fila es el que más cerca está.
	units.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var da := GroundMath.flat_distance(a.global_position, center)
		var db := GroundMath.flat_distance(b.global_position, center)
		return da < db if not is_equal_approx(da, db) else a.entity_id < b.entity_id)
	# JUG-063 (D247): primero el apoyo (sus sitios junto a las ventanas); la fila acaba en el
	# primero de sus sitios que esté ocupado, y quien no cabe va a un costado (antes daba vueltas
	# intentando meterse entre el de la ventana y el último de la fila).
	_support.begin_step(clearing)
	# JUG-073 (D258): dentro del edificio, la fila es solo de los que van a entrar (los demás no se
	# mueven si no tapan la entrada), del lado por el que llegan y sin pisar a los otros equipos.
	clearing.interior = step.from_room != Building.OUTSIDE
	clearing.followers_sent = false
	var slots := units.size()
	if _is_stairs(step):
		slots = mini(units.size(), maxi(1, _stairs_dominion(step).size()))
	elif clearing.interior:
		slots = mini(units.size(), maxi(1, dominion_points(step.building, step.portal_id, step.room_id, 1.0).size()))
	clearing.stack_need = slots
	var blocked: Array[Vector3] = []
	for spot: Vector3 in clearing.support_spots.values():
		blocked.append(spot)
	for team in _teams(clearing.plan):
		if team == clearing:
			continue
		for unit in _alive(team):
			if step.building.room_at(unit.global_position) == step.from_room:
				blocked.append(unit.global_position)
		if team.phase == Phase.STACK or team.phase == Phase.GRENADE:
			for spot: Vector3 in team.stack.values():
				blocked.append(spot)
	if _is_stairs(step):
		_begin_stairs_stack(clearing, units, blocked)
		return
	if clearing.interior:
		_begin_interior_stack(clearing, units, blocked)
		return
	var line := stack_spots(step.building, step.portal_id, step.from_room, units[0].global_position, slots)
	for i in line.size():
		if _near_any(line[i], blocked, FLANK_BLOCKED):
			line = line.slice(0, i)
			break
	clearing.stack_flank_from = line.size()
	var side := 1.0
	if not line.is_empty():
		side = 1.0 if (step.building.to_local(line[0]) - step.building.portal(step.portal_id).center).dot(
			step.building.portal(step.portal_id).along()) >= 0.0 else -1.0
	var flank := _flank_spots(step, side, line, blocked, slots - line.size())
	for i in slots:
		var spot: Vector3
		if i < line.size():
			spot = line[i]
		elif i - line.size() < flank.size():
			spot = flank[i - line.size()]
		else:
			spot = center - _inward(step) * (STACK_DEPTH + 1.0 + i * STACK_SPACING)
		clearing.stack_slots.append(spot)
		if i >= line.size():
			# El del costado espera en su sitio (ya está apartado de la pared).
			clearing.stack_waits.append(spot)
			continue
		var wanted := spot - _inward(step) * STACK_WAIT_OFFSET
		var wait := NavigationServer3D.map_get_closest_point(_map, wanted)
		var usable := GroundMath.flat_distance(wait, wanted) <= 0.3 and step.building.room_at(wait) == step.from_room
		clearing.stack_waits.append(wait if usable else spot)
	_assign_stack(clearing)


## JUG-073 (D258): la fila de dentro. Entran los `stack_need` que tienen la entrada más cerca; cada
## uno espera en el lado del marco en el que ya está (nadie cruza ante el hueco ni tiene que pasar
## junto a un compañero por un pasillo estrecho; si vienen de los dos lados, entran cruzados), el
## más cercano junto al marco. Si en su lado no queda sitio, en el otro; si tampoco, donde está.
func _begin_interior_stack(clearing: Clearing, units: Array[Soldier], blocked: Array[Vector3]) -> void:
	var step := clearing.current()
	var lengths := {}
	for unit in units:
		lengths[unit.entity_id] = _approach_length(unit, step)
	var ranked := units.duplicate()
	ranked.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var la: float = lengths[a.entity_id]
		var lb: float = lengths[b.entity_id]
		return la < lb if not is_equal_approx(la, lb) else a.entity_id < b.entity_id)
	var spots := {1.0: _free_side(step, 1.0, blocked), -1.0: _free_side(step, -1.0, blocked)}
	var used := {1.0: 0, -1.0: 0}
	for i in mini(clearing.stack_need, ranked.size()):
		var unit: Soldier = ranked[i]
		var side := _side_of(step, unit.global_position)
		if int(used[side]) >= (spots[side] as Array[Vector3]).size():
			side = -side
		var spot := unit.global_position
		var at_frame := false
		if int(used[side]) < (spots[side] as Array[Vector3]).size():
			spot = (spots[side] as Array[Vector3])[int(used[side])]
			at_frame = int(used[side]) == 0
			used[side] = int(used[side]) + 1
		else:
			# Sin pared junto al marco: a un costado de la puerta, fuera del embudo del hueco, o
			# detrás de la entrada (JUG-075: cerca de la puerta, no al fondo del pasillo).
			spot = _interior_wait_spot(step, unit, clearing.stack_slots, blocked)
		clearing.stack_slots.append(spot)
		clearing.stack_waits.append(spot)
		clearing.stack[unit.entity_id] = spot
		# JUG-044: el del marco, justo (parado antes asomaría al hueco).
		_submit(clearing, Command.Kind.MOVE, [unit.entity_id] as Array[String],
			{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: at_frame}, spot)
	clearing.stack_flank_from = clearing.stack_slots.size()


## JUG-075 (D259): la fila al pie de la escalera (o en lo alto, para bajar): los `stack_need` que
## la tienen más cerca, el primero en la boca y el segundo junto a él; los demás se quedan donde
## están (salvo que tapen la boca) y suben detrás cuando los primeros están arriba.
func _begin_stairs_stack(clearing: Clearing, units: Array[Soldier], blocked: Array[Vector3]) -> void:
	var step := clearing.current()
	var lengths := {}
	for unit in units:
		lengths[unit.entity_id] = _approach_length(unit, step)
	var ranked := units.duplicate()
	ranked.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var la: float = lengths[a.entity_id]
		var lb: float = lengths[b.entity_id]
		return la < lb if not is_equal_approx(la, lb) else a.entity_id < b.entity_id)
	var spots := stairs_stack_spots(step, blocked)
	if spots.size() > 1 and ranked.size() > 1:
		# El segundo, donde no estorbe al primero (se cruzaban en el pasillo junto a la escalera).
		var path := NavigationServer3D.map_get_path(_map, (ranked[0] as Soldier).global_position, spots[0], true)
		var best := 1
		var best_gap := -1.0
		for k in range(1, spots.size()):
			if GroundMath.flat_distance(spots[k], spots[0]) > STAIRS_SECOND_REACH:
				continue
			var gap := _gap_to_path(spots[k], path)
			if gap > best_gap:
				best = k
				best_gap = gap
		var second := spots[best]
		spots.remove_at(best)
		spots.insert(1, second)
	for i in mini(clearing.stack_need, ranked.size()):
		var unit: Soldier = ranked[i]
		var spot := spots[i] if i < spots.size() else unit.global_position
		clearing.stack_slots.append(spot)
		clearing.stack_waits.append(spot)
		clearing.stack[unit.entity_id] = spot
		_submit(clearing, Command.Kind.MOVE, [unit.entity_id] as Array[String],
			{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: i == 0}, spot)
	clearing.stack_flank_from = clearing.stack_slots.size()


## Lo que se aparta `point` (en planta) del camino `path`.
static func _gap_to_path(point: Vector3, path: PackedVector3Array) -> float:
	if path.size() < 2:
		return INF
	var best := INF
	var p := Vector2(point.x, point.z)
	for i in range(1, path.size()):
		var closest := Geometry2D.get_closest_point_to_segment(p, Vector2(path[i - 1].x, path[i - 1].z), Vector2(path[i].x, path[i].z))
		best = minf(best, p.distance_to(closest))
	return best


## JUG-075: en la fila de la escalera, el pie es de quien antes llega a él: si el segundo ya lo
## tiene más cerca (andando) que el primero, se cambian los sitios.
func _swap_stairs_lead(clearing: Clearing) -> void:
	if clearing.stack_slots.size() < 2 or (_clock.tick - clearing.phase_tick) % STAIRS_SWAP_TICKS != 0:
		return
	var lead_id := ""
	var second_id := ""
	for entity_id: String in clearing.stack:
		var spot: Vector3 = clearing.stack[entity_id]
		if GroundMath.flat_distance(spot, clearing.stack_slots[0]) <= 0.05:
			lead_id = entity_id
		elif GroundMath.flat_distance(spot, clearing.stack_slots[1]) <= 0.05:
			second_id = entity_id
	if lead_id.is_empty() or second_id.is_empty() or clearing.stack_order.has(lead_id):
		return
	var lead := _registry.get_entity(lead_id) as Soldier
	var second := _registry.get_entity(second_id) as Soldier
	if lead == null or second == null or not second.is_capable():
		return
	var lead_length := _path_length(lead.global_position, clearing.stack_slots[0]) if lead.is_capable() else INF
	if _path_length(second.global_position, clearing.stack_slots[0]) + STAIRS_SWAP_MARGIN >= lead_length:
		return
	clearing.stack_order.erase(second_id)
	clearing.stack[second_id] = clearing.stack_slots[0]
	clearing.stack[lead_id] = clearing.stack_slots[1]
	_submit(clearing, Command.Kind.MOVE, [second_id] as Array[String],
		{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true}, clearing.stack_slots[0])
	_submit(clearing, Command.Kind.MOVE, [lead_id] as Array[String],
		{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL}, clearing.stack_slots[1])


## JUG-075: la fila de la escalera está lista: el primero en el pie y el segundo en su sitio o ya
## cerca (no hace falta que se pare: sube detrás).
func _stairs_stack_ready(clearing: Clearing, units: Array[Soldier]) -> bool:
	if clearing.stack_slots.is_empty():
		return true
	for unit in units:
		var spot: Vector3 = clearing.stack.get(unit.entity_id, Vector3.INF)
		if not spot.is_finite():
			continue
		if GroundMath.flat_distance(spot, clearing.stack_slots[0]) <= 0.05:
			if not clearing.stack_order.has(unit.entity_id):
				return false
		elif not clearing.stack_order.has(unit.entity_id) and (GroundMath.flat_distance(unit.global_position,
				clearing.stack_slots[0]) > STAIRS_SECOND_READY
				or absf(unit.global_position.y - clearing.stack_slots[0].y) > STAIRS_FLOOR_TOLERANCE):
			return false
	return true


## JUG-075: sitios junto a la boca de la escalera de `step`, en la planta de la que se sale, del
## más cercano a la boca al más lejano: en el suelo de esa planta, con altura libre, con camino y
## sin pisar a nadie (`blocked`).
func stairs_stack_spots(step: Step, blocked: Array[Vector3]) -> Array[Vector3]:
	var building := step.building
	var portal := building.portal(step.portal_id)
	var mouth := _mouth(step)
	var outward := building.global_basis * (-portal.normal if portal.sides[0] == step.from_room else portal.normal)
	var along := building.global_basis * portal.along()
	var space := building.get_world_3d().direct_space_state
	var approach := NavigationServer3D.map_get_closest_point(_map, mouth + outward * APPROACH_OFFSET)
	var spots: Array[Vector3] = []
	var used: Array[Vector3] = blocked.duplicate()
	for depth in STAIRS_STACK_DEPTHS:
		for lateral in STAIRS_STACK_LATERALS:
			var wanted: Vector3 = mouth + outward * depth + along * lateral
			var snapped := NavigationServer3D.map_get_closest_point(_map, wanted)
			if GroundMath.flat_distance(snapped, wanted) > 0.3 or absf(snapped.y - mouth.y) > STAIRS_FLOOR_TOLERANCE \
					or _on_stairs(building, snapped) or building.room_at(snapped) != step.from_room or _near_any(snapped, used, STAIRS_SPACING) \
					or not _standable(space, snapped) or not _connected(approach, snapped):
				continue
			spots.append(snapped)
			used.append(snapped)
	var origin := mouth
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return GroundMath.flat_distance(a, origin) < GroundMath.flat_distance(b, origin))
	return spots


## JUG-075: sitios de pie en la habitación a la que lleva la escalera de `step` (rejilla de
## STAIRS_GRID), con lo que se anda hasta ellos desde la salida de la escalera: [{point, length}].
## Ni junto a la salida (no la tapan) ni delante de otra puerta (la de una habitación sin despejar).
func _stairs_room_spots(step: Step) -> Array[Dictionary]:
	var building := step.building
	var bounds := building.room(step.room_id).bounds
	var space := building.get_world_3d().direct_space_state
	var arrival := NavigationServer3D.map_get_closest_point(_map, _far_end(step))
	var doors: Array[Vector3] = []
	for portal_id in building.portals_of(step.room_id):
		if portal_id != step.portal_id:
			doors.append(building.portal_center(portal_id))
	var spots: Array[Dictionary] = []
	var x := bounds.position.x + STAIRS_GRID * 0.5
	while x < bounds.end.x:
		var z := bounds.position.z + STAIRS_GRID * 0.5
		while z < bounds.end.z:
			var wanted := building.to_global(Vector3(x, bounds.position.y, z))
			z += STAIRS_GRID
			var snapped := NavigationServer3D.map_get_closest_point(_map, wanted)
			if GroundMath.flat_distance(snapped, wanted) > 0.2 or absf(snapped.y - wanted.y) > STAIRS_FLOOR_TOLERANCE \
					or _on_stairs(building, snapped) or building.room_at(snapped) != step.room_id or GroundMath.flat_distance(snapped, arrival) < STAIRS_CLEAR \
					or _near_any(snapped, doors, STAIRS_DOOR_CLEAR) or not _standable(space, snapped):
				continue
			var length := _path_length(arrival, snapped)
			if is_finite(length):
				spots.append({"point": snapped, "length": length})
		x += STAIRS_GRID
	return spots


## JUG-075 (D259): puntos de dominio al salir de la escalera de `step`: el primero, lo más lejos que
## se llega andando (domina la habitación de punta a punta); el segundo, cerca de la salida y lo
## más apartado del primero. Puntos de control: las otras puertas de la habitación, de la más
## cercana a la más lejana (dos), y su centro. [{point, checks}] como `dominion_points`.
func _stairs_dominion(step: Step) -> Array[Dictionary]:
	var spots := _stairs_room_spots(step)
	var result: Array[Dictionary] = []
	if spots.is_empty():
		return result
	var far: Dictionary = spots[0]
	for spot: Dictionary in spots:
		if float(spot["length"]) > float(far["length"]):
			far = spot
	var points: Array[Vector3] = [far["point"]]
	var near: Dictionary = {}
	for spot: Dictionary in spots:
		var point: Vector3 = spot["point"]
		if float(spot["length"]) > STAIRS_NEAR_LENGTH or GroundMath.flat_distance(point, points[0]) < STAIRS_SPACING * 2.0:
			continue
		if near.is_empty() or GroundMath.flat_distance(point, points[0]) > GroundMath.flat_distance(near["point"], points[0]):
			near = spot
	if not near.is_empty():
		points.append(near["point"])
	var building := step.building
	var bounds := building.room(step.room_id).bounds
	var center := building.to_global(Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z))
	for point in points.slice(0, STAIRS_ENTRANTS):
		var doors: Array[Vector3] = []
		for portal_id in building.portals_of(step.room_id):
			if portal_id != step.portal_id:
				doors.append(building.portal_center(portal_id))
		var here: Vector3 = point
		doors.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return GroundMath.flat_distance(a, here) < GroundMath.flat_distance(b, here))
		var checks: Array[Vector3] = doors.slice(0, 2)
		checks.append(center)
		result.append({"point": point, "checks": checks})
	return result


## JUG-075: quienes no subieron primero, detrás: a los sitios libres más cercanos a la salida de
## la escalera (sin taparla ni pisar los puntos de dominio).
func _send_followers(clearing: Clearing) -> void:
	clearing.followers_sent = true
	var step := clearing.current()
	var used: Array[Vector3] = []
	for point: Vector3 in clearing.dominion.values():
		used.append(point)
	var spots := _stairs_room_spots(step)
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["length"]) < float(b["length"]))
	var arrival := _far_end(step)
	for unit in _alive(clearing):
		if clearing.entrants.has(unit.entity_id):
			continue
		var spot := Vector3.INF
		for candidate: Dictionary in spots:
			var point: Vector3 = candidate["point"]
			if not _near_any(point, used, STAIRS_SPACING):
				spot = point
				break
		if not spot.is_finite():
			continue
		used.append(spot)
		# Al llegar, de espaldas a la escalera (hacia la habitación).
		clearing.rest[unit.entity_id] = spot + (spot - arrival)
		_send(clearing, unit, spot, true)


## JUG-075 (D259): dónde espera dentro `unit` sin sitio junto al marco: a un costado de la puerta
## a menos de INTERIOR_FLANK_REACH (primero de su lado); si no, donde está, si ya está cerca (en la
## misma planta, aunque sea fuera); si no, detrás de la entrada, y sin eso, ante ella.
func _interior_wait_spot(step: Step, unit: Soldier, taken: Array[Vector3], blocked: Array[Vector3]) -> Vector3:
	var center := step.building.portal_center(step.portal_id)
	var side := _side_of(step, unit.global_position)
	for flank_side: float in [side, -side]:
		for spot in _flank_spots(step, flank_side, taken, blocked, 3):
			if GroundMath.flat_distance(spot, center) <= INTERIOR_FLANK_REACH:
				return spot
	var building := step.building
	# Cerca de la puerta (en la misma planta, aunque sea fuera): donde está; entra desde ahí.
	if GroundMath.reach_distance(unit.global_position, center) <= INTERIOR_FLANK_REACH * 2.0 \
			and not _on_stairs(step.building, unit.global_position) and not blocks_stairs_exit(step.building, unit.global_position):
		return unit.global_position
	var inward := _inward(step)
	var along := building.global_basis * building.portal(step.portal_id).along()
	var space := building.get_world_3d().direct_space_state
	var used: Array[Vector3] = taken.duplicate()
	used.append_array(blocked)
	for depth in INTERIOR_BACK_DEPTHS:
		for lateral in INTERIOR_BACK_LATERALS:
			var wanted: Vector3 = center - inward * depth + along * lateral
			var snapped := NavigationServer3D.map_get_closest_point(_map, wanted)
			if GroundMath.flat_distance(snapped, wanted) > 0.3 or building.room_at(snapped) != step.from_room \
					or _on_stairs(building, snapped) or blocks_stairs_exit(building, snapped) or _near_any(snapped, used, STAIRS_SPACING) \
					or not _standable(space, snapped) or not _connected(center - inward * APPROACH_OFFSET, snapped):
				continue
			return snapped
	return NavigationServer3D.map_get_closest_point(_map, center - inward * APPROACH_OFFSET)


## Sitios de la fila a un lado del marco (pegados a la pared o, si no hay pared, los de siempre),
## hasta el primero que pisa a otro (`blocked`).
func _free_side(step: Step, side: float, blocked: Array[Vector3]) -> Array[Vector3]:
	var spots := _side_spots(step.building, step.portal_id, step.from_room, side, true)
	if spots.is_empty():
		spots = _side_spots(step.building, step.portal_id, step.from_room, side, false)
	for i in spots.size():
		if _near_any(spots[i], blocked, FLANK_BLOCKED):
			return spots.slice(0, i)
	return spots


## JUG-073 (D258): hay camino por el navmesh de `from` a `point` (bajo la escalera hay un trozo de
## navmesh suelto: el sitio parecía bueno pero la orden de ir se rechazaba).
func _connected(from: Vector3, point: Vector3) -> bool:
	var start := NavigationServer3D.map_get_closest_point(_map, from)
	var path := NavigationServer3D.map_get_path(_map, start, point, true)
	return not path.is_empty() and GroundMath.reach_distance(path[-1], point) <= 0.3


## JUG-073 (D258): se puede estar de pie en `point` (nada encima en la altura de un hombre: bajo la
## escalera no).
func _standable(space: PhysicsDirectSpaceState3D, point: Vector3) -> bool:
	# JUG-308: desde el suelo de verdad: el navmesh queda hasta NAVMESH_FLOAT por encima, y con un techo de 2,2 m «no cabía».
	var from := point + Vector3.UP * HEADROOM_FROM
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, point + Vector3.DOWN * NAVMESH_FLOAT,
		GrenadeService.WORLD_LAYER_MASK))
	var ground: Vector3 = below["position"] if not below.is_empty() else point
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, ground + Vector3.UP * HEADROOM,
		GrenadeService.WORLD_LAYER_MASK)).is_empty()


static func _near_any(spot: Vector3, others: Array[Vector3], distance: float) -> bool:
	for other in others:
		if GroundMath.flat_distance(spot, other) < distance:
			return true
	return false


## JUG-063 (D247): `count` puestos a un costado de la fila (lado `side` del marco), para quien no
## cabe en ella: algo apartados de la pared (FLANK_DEPTHS), a la altura de los primeros sitios de
## la fila, fuera del embudo del hueco, con línea hasta la puerta y sin pisar la fila (`taken`) ni
## al apoyo (`blocked`). Desde ahí cubre la puerta (y al que lanza la granada).
func _flank_spots(step: Step, side: float, taken: Array[Vector3], blocked: Array[Vector3], count: int) -> Array[Vector3]:
	var found: Array[Vector3] = []
	if count <= 0:
		return found
	var building := step.building
	var portal := building.portal(step.portal_id)
	var inward := portal.normal if portal.sides[1] != step.from_room else -portal.normal
	var along := portal.along()
	var space := building.get_world_3d().direct_space_state
	var door := building.to_global(portal.center - inward * STACK_LOOK_OUT + Vector3.UP * FLANK_EYE)
	var outward_global := building.global_basis * -inward
	var used: Array[Vector3] = taken.duplicate()
	used.append_array(blocked)
	for slot in [1, 2, 0, 3, 4]:
		for depth in FLANK_DEPTHS:
			if found.size() >= count:
				return found
			var offset: float = side * (portal.width * 0.5 + STACK_GAP + slot * STACK_SPACING)
			var wanted := building.to_global(portal.center - inward * depth + along * offset)
			var snapped := NavigationServer3D.map_get_closest_point(_map, wanted)
			if GroundMath.flat_distance(snapped, wanted) > 0.3 or building.room_at(snapped) != step.from_room \
					or _on_upper_steps(building, snapped) or blocks_stairs_exit(building, snapped) or not _standable(space, snapped) \
					or not _connected(door, snapped):
				continue
			if _near_any(snapped, used, STACK_SPACING):
				continue
			var from_door := GroundMath.flat(snapped - building.portal_center(step.portal_id))
			if rad_to_deg(from_door.angle_to(outward_global)) < FLANK_MIN_DEGREES:
				continue
			var ray := PhysicsRayQueryParameters3D.create(snapped + Vector3.UP * FLANK_EYE, door, GrenadeService.WORLD_LAYER_MASK)
			if not space.intersect_ray(ray).is_empty():
				continue
			found.append(snapped)
			used.append(snapped)
	return found


## JUG-041: el siguiente sitio libre de la fila, para el más cercano de los que no tienen sitio;
## los demás, a esperar apartados de la pared (cada uno al más cercano de los que quedan). Solo
## da una orden nueva a quien cambia de destino.
func _assign_stack(clearing: Clearing) -> void:
	var waiting: Array[Soldier] = []
	for unit in _alive(clearing):
		if not clearing.stack_order.has(unit.entity_id):
			waiting.append(unit)
	clearing.stack_head = ""
	var next := clearing.stack_order.size()
	for k in range(next, mini(next + waiting.size(), clearing.stack_slots.size())):
		var spot: Vector3 = clearing.stack_slots[k] if k == next else clearing.stack_waits[k]
		var best := waiting[0]
		for unit in waiting:
			if GroundMath.flat_distance(unit.global_position, spot) < GroundMath.flat_distance(best.global_position, spot):
				best = unit
		# JUG-063 (D247): un sitio del costado se lo queda quien ya va a él (antes se lo cambiaban
		# a medio camino, se cruzaban y uno quedaba dando vueltas detrás del otro).
		if k >= clearing.stack_flank_from:
			for unit in waiting:
				var going: Vector3 = clearing.stack.get(unit.entity_id, Vector3.INF)
				if going.is_finite() and GroundMath.flat_distance(going, clearing.stack_slots[k]) <= 0.1:
					best = unit
		waiting.erase(best)
		if k == next:
			clearing.stack_head = best.entity_id
		var current: Vector3 = clearing.stack.get(best.entity_id, Vector3.INF)
		if not current.is_finite() or GroundMath.flat_distance(current, spot) > 0.1:
			clearing.stack[best.entity_id] = spot
			# JUG-044: a su sitio de la fila, justo: parado antes, junto al marco asomaba al hueco.
			var parameters := {Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: k == next}
			_submit(clearing, Command.Kind.MOVE, [best.entity_id] as Array[String], parameters, spot)


## Sitios de la fila junto a `portal_id`, en `from_room` (el lado de donde vienen), en el orden
## en que se llenan. JUG-044 (D228), según cuántos son:
## - la fila va del lado del marco con más sitios pegados a la pared (a cubierto); a igualdad, del
##   lado de `near`;
## - si son dos o más, al otro lado cabe uno a cubierto y JUG-045 una puerta cerrada tapa el hueco
##   (cruzar un hueco abierto es ponerse a la vista), el segundo sitio es ese, junto al marco:
##   entran cruzados;
## - los demás, detrás del primero; si no caben, con la puerta cerrada al otro lado, y si aún
##   sobran, siguen la fila del lado principal aunque se acabe la pared.
func stack_spots(building: Building, portal_id: String, from_room: String, near: Vector3, count: int) -> Array[Vector3]:
	var portal := building.portal(portal_id)
	var local_near := building.to_local(near) - portal.center
	var near_side := 1.0 if local_near.dot(portal.along()) >= 0.0 else -1.0
	var covered := {1.0: _side_spots(building, portal_id, from_room, 1.0, true),
		-1.0: _side_spots(building, portal_id, from_room, -1.0, true)}
	var main := near_side if covered[near_side].size() >= covered[-near_side].size() else -near_side
	var main_spots: Array[Vector3] = covered[main]
	var cross_spots: Array[Vector3] = covered[-main]
	if main_spots.is_empty():
		# Sin pared a ningún lado: la fila de siempre, del lado de `near`.
		main = near_side
		main_spots = _side_spots(building, portal_id, from_room, main, false)
		cross_spots = _side_spots(building, portal_id, from_room, -main, false)
	var closed := building.door_state(portal_id) == Building.DoorState.CLOSED
	var spots: Array[Vector3] = []
	var cross_used := 0
	if not main_spots.is_empty():
		spots.append(main_spots[0])
	if count >= 2 and closed and not cross_spots.is_empty():
		spots.append(cross_spots[0])
		cross_used = 1
	for i in range(1, main_spots.size()):
		spots.append(main_spots[i])
	if closed:
		for i in range(cross_used, cross_spots.size()):
			spots.append(cross_spots[i])
	if spots.size() < count:
		var open := _side_spots(building, portal_id, from_room, main, false)
		for i in range(main_spots.size(), open.size()):
			spots.append(open[i])
	if spots.size() < count and not closed:
		# Sin sitio en la fila de ningún modo: el otro lado, aunque haya que cruzar el hueco.
		spots.append_array(cross_spots)
	return spots.slice(0, count)


## Sitios seguidos de la fila a un lado (`side`, +1 o −1 a lo largo del marco), desde el marco
## hacia fuera, hasta el primero que no está en `from_room` o, con `covered`, que no tiene la
## pared al lado.
func _side_spots(building: Building, portal_id: String, from_room: String, side: float, covered: bool) -> Array[Vector3]:
	var portal := building.portal(portal_id)
	var inward := portal.normal if portal.sides[1] != from_room else -portal.normal
	var along := portal.along()
	var space := building.get_world_3d().direct_space_state
	var spots: Array[Vector3] = []
	var approach := building.to_global(portal.center - inward * APPROACH_OFFSET)
	for i in MAX_STACK_SLOTS:
		var offset: float = side * (portal.width * 0.5 + STACK_GAP + i * STACK_SPACING)
		var local := portal.center - inward * STACK_DEPTH + along * offset
		var wanted := building.to_global(local)
		var snapped := NavigationServer3D.map_get_closest_point(_map, wanted)
		if GroundMath.flat_distance(snapped, wanted) > 0.3 or building.room_at(snapped) != from_room \
				or _on_upper_steps(building, snapped) or blocks_stairs_exit(building, snapped) or not _standable(space, snapped) \
				or not _connected(approach, snapped):
			break
		if covered:
			var chest := building.to_global(local + Vector3.UP * STACK_WALL_HEIGHT)
			var wall := building.to_global(local + Vector3.UP * STACK_WALL_HEIGHT + inward * STACK_WALL_REACH)
			var ray := PhysicsRayQueryParameters3D.create(chest, wall, GrenadeService.WORLD_LAYER_MASK)
			if space.intersect_ray(ray).is_empty():
				break
		spots.append(snapped)
	return spots


func _step_stack(clearing: Clearing) -> void:
	var head := _registry.get_entity(clearing.stack_head) as Soldier if not clearing.stack_head.is_empty() else null
	if clearing.interior:
		if not _is_stairs(clearing.current()):
			_clear_stairs(clearing, clearing.current(), clearing.stack_slots.duplicate())
		# JUG-073: cada uno va a su sitio a la vez; está en la fila al llegar.
		for unit in _alive(clearing):
			var spot: Vector3 = clearing.stack.get(unit.entity_id, Vector3.INF)
			if spot.is_finite() and not clearing.stack_order.has(unit.entity_id) \
					and GroundMath.reach_distance(unit.global_position, spot) <= STACK_ARRIVED:
				clearing.stack_order.append(unit.entity_id)
			elif spot.is_finite() and not clearing.stack_order.has(unit.entity_id) and not unit.locomotion.is_moving \
					and not unit.locomotion.is_braking() and unit.is_capable() \
					and _clock.tick - int(clearing.stack_retry.get(unit.entity_id, clearing.phase_tick)) \
						>= roundi(STACK_RETRY_SECONDS * SimulationClock.TICKS_PER_SECOND):
				# JUG-074: parado sin llegar (la marcha se rindió tras un tapón), vuelve a ir.
				clearing.stack_retry[unit.entity_id] = _clock.tick
				_send(clearing, unit, spot, true)
	elif head == null or not head.is_capable():
		_assign_stack(clearing)
	elif GroundMath.flat_distance(head.global_position, clearing.stack_slots[clearing.stack_order.size()]) <= STACK_ARRIVED:
		# Ya en su sitio (aunque aún frene): el siguiente puede ir detrás, más lejos del marco.
		clearing.stack_order.append(head.entity_id)
		_assign_stack(clearing)
	var in_line := 0
	var units := _alive(clearing)
	for unit in units:
		if clearing.stack_order.has(unit.entity_id):
			in_line += 1
		if not unit.locomotion.is_moving and not unit.locomotion.is_braking():
			# En la fila (o esperando su sitio), con el fusil al hombro: entra ya apuntando.
			_hold_aim(unit)
			_face_stack(clearing, unit, units)
	# JUG-073 (D258): dentro basta con los que entran.
	var ready := in_line >= mini(clearing.stack_need, units.size()) if clearing.interior else in_line == units.size()
	if _is_stairs(clearing.current()):
		_swap_stairs_lead(clearing)
		ready = _stairs_stack_ready(clearing, units)
	var limit := INTERIOR_STACK_TIMEOUT_SECONDS if clearing.interior else STACK_TIMEOUT_SECONDS
	var timeout := _clock.tick - clearing.phase_tick >= roundi(limit * SimulationClock.TICKS_PER_SECOND)
	if ready or timeout:
		_make_way(clearing)
		# JUG-061: con la fila formada, el apoyo lanza su granada o su humo; se entra cuando ha
		# hecho lo suyo.
		clearing.support_wanted = true
		if not _support.ready_to_enter(clearing):
			return
		stack_timeouts += 1 if not ready else 0
		last_stack_seconds = (_clock.tick - clearing.phase_tick) / float(SimulationClock.TICKS_PER_SECOND)
		if _is_stairs(clearing.current()):
			max_stairs_stack_seconds = maxf(max_stairs_stack_seconds, last_stack_seconds)
		elif clearing.interior:
			max_interior_stack_seconds = maxf(max_interior_stack_seconds, last_stack_seconds)
			var room_id := clearing.current().room_id
			interior_stack_by_room[room_id] = maxf(interior_stack_by_room.get(room_id, 0.0), last_stack_seconds)
		# JUG-080 (D267): en la agresiva, también por la escalera (antes se subía sin granada).
		# JUG-085 (D272): en una habitación, solo si el equipo sospecha que hay alguien.
		if clearing.mode == Command.CLEAR_AGGRESSIVE and not _support.fragged(clearing) \
				and (_is_stairs(clearing.current()) or suspects_room(clearing, clearing.current())):
			if not _is_stairs(clearing.current()):
				suspected_rooms.append(clearing.current().room_id)
			_begin_grenade(clearing)
		else:
			_begin_enter(clearing)


## JUG-085 (D272): el equipo sospecha que hay alguien en la habitación de `step`: algún miembro
## recuerda (ThreatMemory: visto, oído o señalado, sin olvidar) una amenaza cuya última posición
## cae en ella, o a menos de su incertidumbre de ella. Un enemigo identificado que ya está fuera de
## combate no cuenta (se le vio caer). Sin sospecha, la agresiva entra sin granada (con su ráfaga):
## antes lanzaba una en cada habitación y el asalto se hacía lento.
func suspects_room(clearing: Clearing, step: Step) -> bool:
	var building := step.building
	var room := building.room(step.room_id)
	if room == null:
		return false
	for unit in _alive(clearing):
		for record in unit.memory.records():
			if not record.entity_id.is_empty():
				var enemy := _registry.get_entity(record.entity_id) as Soldier
				if enemy != null and not enemy.is_capable():
					continue
			if building.room_at(record.last_position) == step.room_id:
				return true
			var local := building.to_local(record.last_position)
			if record.uncertainty > 0.0 and local.y >= room.bounds.position.y - 0.5 and local.y < room.bounds.end.y \
					and _room_distance(building, step.room_id, record.last_position) <= record.uncertainty:
				return true
	return false


## Distancia en planta de `point` (global) al rectángulo de la habitación (0 dentro).
static func _room_distance(building: Building, room_id: String, point: Vector3) -> float:
	var bounds := building.room(room_id).bounds
	var local := building.to_local(point)
	var dx := maxf(maxf(bounds.position.x - local.x, local.x - bounds.end.x), 0.0)
	var dz := maxf(maxf(bounds.position.z - local.z, local.z - bounds.end.z), 0.0)
	return Vector2(dx, dz).length()


## JUG-073 (D258): dentro, quien no va a entrar y está a menos de MAKE_WAY_DISTANCE del centro del
## hueco se aparta a un costado (o un paso atrás) para no tapar la entrada; los demás, donde están.
func _make_way(clearing: Clearing) -> void:
	if not clearing.interior:
		return
	var step := clearing.current()
	var center := _mouth(step)
	var used: Array[Vector3] = clearing.stack_slots.duplicate()
	for unit in _alive(clearing):
		if clearing.stack.has(unit.entity_id) or GroundMath.flat_distance(unit.global_position, center) > MAKE_WAY_DISTANCE \
				or absf(unit.global_position.y - center.y) > GroundMath.SAME_FLOOR_HEIGHT:
			continue
		var spots: Array[Vector3] = []
		if _is_stairs(step):
			for spot in stairs_stack_spots(step, used):
				if GroundMath.flat_distance(spot, center) > MAKE_WAY_DISTANCE:
					spots.append(spot)
					break
		else:
			spots = _flank_spots(step, _stack_side(clearing), used, [] as Array[Vector3], 1)
		var spot := spots[0] if not spots.is_empty() \
			else NavigationServer3D.map_get_closest_point(_map, center - _inward(step) * (MAKE_WAY_DISTANCE + 0.5))
		clearing.stack[unit.entity_id] = spot
		used.append(spot)
		_send(clearing, unit, spot, true)


## JUG-078 (D265): en la fila de una puerta (no de una escalera), nadie se queda parado en los
## peldaños de arriba ni en la salida de una escalera (`blocks_stairs_exit`): quien subió el último
## se quedaba en lo alto (su sitio de la escalera) y los que venían detrás no podían salir. Va a
## esperar junto a la puerta (`_interior_wait_spot`); si era su sitio de la fila, la fila lo cambia.
func _clear_stairs(clearing: Clearing, step: Step, used: Array[Vector3]) -> void:
	var building := step.building
	for unit in _alive(clearing):
		if unit.locomotion.is_moving or unit.locomotion.is_braking() \
				or not (_on_upper_steps(building, unit.global_position) or blocks_stairs_exit(building, unit.global_position)):
			continue
		var spot := _interior_wait_spot(step, unit, used, [] as Array[Vector3])
		if _on_upper_steps(building, spot) or blocks_stairs_exit(building, spot):
			spot = off_stairs_spot(building, unit, used)
		if not spot.is_finite():
			continue
		var old: Vector3 = clearing.stack.get(unit.entity_id, Vector3.INF)
		for i in clearing.stack_slots.size():
			if old.is_finite() and GroundMath.flat_distance(clearing.stack_slots[i], old) <= 0.1:
				clearing.stack_slots[i] = spot
				clearing.stack_waits[i] = spot
		clearing.stack[unit.entity_id] = spot
		used.append(spot)
		_send(clearing, unit, spot, true)


## JUG-043: en la fila, hacia la puerta; el último de una fila completa de REAR_GUARD_MIN o
## más, hacia atrás.
## JUG-063 (D247): los del costado (`stack_flank_from`) miran siempre a la puerta; la retaguardia
## es el último de la fila junto a la pared.
func _face_stack(clearing: Clearing, unit: Soldier, units: Array[Soldier]) -> void:
	var step := clearing.current()
	if _is_stairs(step):
		# JUG-075: al pie de la escalera, hacia arriba (por donde puede asomar alguien).
		_turn_to(unit, _far_end(step))
		return
	var door := step.building.portal_center(step.portal_id) - _inward(step) * STACK_LOOK_OUT
	var line := mini(clearing.stack_flank_from, units.size())
	var rear: bool = units.size() >= REAR_GUARD_MIN and clearing.stack_order.size() == units.size() and line >= 2 \
		and clearing.stack_order[line - 1] == unit.entity_id
	_turn_to(unit, unit.global_position * 2.0 - door if rear else door)


# --- Granada (entrada agresiva, JUG-042) -----------------------------------------------------

func _begin_grenade(clearing: Clearing) -> void:
	clearing.phase = Phase.GRENADE
	clearing.phase_tick = _clock.tick
	var step := clearing.current()
	var room_name := step.building.display_name_of(step.room_id)
	# El primero de la fila que tenga una.
	var order := clearing.stack_order.duplicate()
	for unit in _alive(clearing):
		if not order.has(unit.entity_id):
			order.append(unit.entity_id)
	var thrower: Soldier = null
	for entity_id: String in order:
		var unit := _registry.get_entity(entity_id) as Soldier
		if thrower == null and unit != null and unit.is_capable() and unit.grenades > 0:
			thrower = unit
	if _grenades == null or thrower == null:
		_dispatcher.notify(NO_GRENADE_TEXT % [clearing.command_id, "no les quedan granadas"])
		_begin_enter(clearing)
		return
	clearing.throw_spot = _stairs_throw_spot(step) if _is_stairs(step) 		else throw_spot(step.building, step.portal_id, step.room_id, _stack_side(clearing))
	clearing.thrower_id = thrower.entity_id
	clearing.stage_tick = _clock.tick
	# La granada no pasa por una puerta cerrada: primero, la patada.
	if step.building.door_state(step.portal_id) == Building.DoorState.CLOSED:
		clearing.grenade_stage = GrenadeStage.BREACH
		_send(clearing, thrower, step.building.portal_center(step.portal_id) + _inward(step) * BREACH_REACH, true)
		return
	_aim_grenade(clearing, thrower)


## JUG-045 (D229): elige dónde caerá y dónde se cubre cada uno de la explosión; manda a cubierto
## a quien no lo está y al que la lanza ante el hueco. Solo sin ningún vuelo limpio, o si alguien
## no tiene dónde cubrirse, entran sin ella.
func _aim_grenade(clearing: Clearing, thrower: Soldier) -> void:
	var step := clearing.current()
	var plan := _grenade_plan(clearing, thrower, _door_hand(clearing, thrower))
	if plan.is_empty():
		_dispatcher.notify(NO_GRENADE_TEXT % [clearing.command_id, "no hay dónde lanzarla ni cubrirse en %s"
			% step.building.display_name_of(step.room_id)])
		_send(clearing, thrower, clearing.stack.get(thrower.entity_id, thrower.global_position), true)
		_begin_enter(clearing)
		return
	_take_cover(clearing, thrower, plan["shelters"])
	clearing.throw_target = plan["target"]
	clearing.grenade_stage = GrenadeStage.APPROACH
	clearing.stage_tick = _clock.tick
	# JUG-062: llegada precisa (Locomotion.PRECISE_ARRIVE_DISTANCE): con la normal (0,3 m) se quedaba
	# más lejos de la pared y del canto, y se le veía en oblicuo desde dentro.
	_submit(clearing, Command.Kind.MOVE, [thrower.entity_id] as Array[String],
		{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true}, clearing.throw_spot)


## Cada uno a su sitio a cubierto (`shelters`: entity_id → sitio), justo; el que la lanza vuelve
## ahí después de soltarla.
func _take_cover(clearing: Clearing, thrower: Soldier, shelters: Dictionary) -> void:
	var wait := COVER_WAIT_SECONDS
	for entity_id: String in shelters:
		var spot: Vector3 = shelters[entity_id]
		var current: Vector3 = clearing.stack.get(entity_id, Vector3.INF)
		if current.is_finite() and GroundMath.flat_distance(current, spot) <= 0.1:
			continue
		clearing.stack[entity_id] = spot
		if entity_id == thrower.entity_id:
			continue
		var unit := _registry.get_entity(entity_id) as Soldier
		if unit != null:
			var distance := GroundMath.flat_distance(unit.global_position, spot)
			wait = maxf(wait, minf(distance / Locomotion.TACTICAL_SPEED + COVER_WAIT_MARGIN, COVER_WAIT_MAX_SECONDS))
		_submit(clearing, Command.Kind.MOVE, [entity_id] as Array[String],
			{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true}, spot)
		# JUG-063 (D247): va a cubierto mirando a la puerta, sin darse la vuelta.
		if unit != null:
			var look := GroundMath.flat(_door_look(clearing) - spot)
			unit.locomotion.heading = look.normalized() if look.length() > 0.3 else Vector3.INF
	clearing.cover_wait_ticks = roundi(wait * SimulationClock.TICKS_PER_SECOND)


## Hacia dónde mira la fila: justo fuera del hueco de la entrada.
func _door_look(clearing: Clearing) -> Vector3:
	var step := clearing.current()
	return step.building.portal_center(step.portal_id) - _inward(step) * STACK_LOOK_OUT


## JUG-079: el que la iba a lanzar no llega a su sitio y otro del equipo, con granadas, está ya en
## él (en un pasillo estrecho, cada uno le tapaba al otro el camino: PRC-02, semilla 7): la lanza
## ese, y el primero va al sitio a cubierto del otro. Devuelve si se cambiaron.
func _swap_thrower(clearing: Clearing, thrower: Soldier) -> bool:
	for unit in _alive(clearing):
		if unit == thrower or not unit.is_capable() or unit.grenades <= 0 \
				or GroundMath.flat_distance(unit.global_position, clearing.throw_spot) > THROW_ARRIVED:
			continue
		var shelter: Vector3 = clearing.stack.get(unit.entity_id, thrower.global_position)
		clearing.stack[unit.entity_id] = clearing.stack.get(thrower.entity_id, unit.global_position)
		clearing.stack[thrower.entity_id] = shelter
		clearing.thrower_id = unit.entity_id
		clearing.stage_tick = _clock.tick
		_submit(clearing, Command.Kind.MOVE, [thrower.entity_id] as Array[String],
			{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true}, shelter)
		_submit(clearing, Command.Kind.MOVE, [unit.entity_id] as Array[String],
			{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true}, clearing.throw_spot)
		return true
	return false


## JUG-079: ticks seguidos que cada uno lleva sin avanzar hacia su sitio a cubierto.
var _blocked_ticks: Dictionary = {}


## JUG-079: quien no llega a su sitio a cubierto (atascado más de BLOCKED_SHELTER_SECONDS: en un
## pasillo estrecho, el que la lanza le tapa el paso) y donde está ya queda tapado de la explosión,
## se queda ahí: su sitio pasa a ser ese. Antes se esperaban el uno al otro hasta agotar la espera
## (PRC-02, semilla 7: 5 s). Devuelve si alguno sigue atascado al descubierto sin ningún sitio al
## que ir.
func _settle_blocked(clearing: Clearing, thrower: Soldier) -> bool:
	var origins: Array[Vector3] = []
	var stuck := false
	for unit in _alive(clearing):
		if unit == thrower:
			continue
		var spot: Vector3 = clearing.stack.get(unit.entity_id, unit.global_position)
		var blocked := unit.locomotion.is_moving and not unit.locomotion.is_holding() \
			and GroundMath.flat(unit.velocity).length() < BLOCKED_SPEED \
			and GroundMath.flat_distance(unit.global_position, spot) > STACK_ARRIVED
		var ticks: int = int(_blocked_ticks.get(unit.entity_id, 0)) + 1 if blocked else 0
		_blocked_ticks[unit.entity_id] = ticks
		if ticks < roundi(BLOCKED_SHELTER_SECONDS * SimulationClock.TICKS_PER_SECOND):
			continue
		_blocked_ticks.erase(unit.entity_id)
		if origins.is_empty():
			origins = _blast_origins(clearing, clearing.throw_target)
		var space := unit.get_world_3d().direct_space_state
		if _shielded(clearing, origins, unit.global_position, space):
			clearing.stack[unit.entity_id] = unit.global_position
			_send(clearing, unit, unit.global_position, true)
			continue
		# Al descubierto (p. ej. parado en el sitio del que la lanza): otro sitio a cubierto al que
		# llegue sin pasar junto al que la lanza.
		var other := _shelter_avoiding(clearing, unit, thrower, origins, space)
		if other.is_finite():
			clearing.stack[unit.entity_id] = other
			_submit(clearing, Command.Kind.MOVE, [unit.entity_id] as Array[String],
				{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true}, other)
		else:
			stuck = true
	return stuck


## JUG-079: el sitio a cubierto (pegado a la pared de la entrada) más cercano a `unit`, libre, tapado
## de `origins` y al que llega sin pasar a menos de THROWER_CLEARANCE de `thrower`. INF si no hay.
func _shelter_avoiding(clearing: Clearing, unit: Soldier, thrower: Soldier, origins: Array[Vector3],
		space: PhysicsDirectSpaceState3D) -> Vector3:
	var step := clearing.current()
	var crossing := step.building.door_state(step.portal_id) == Building.DoorState.CLOSED
	var from := unit.global_position
	var taken: Array[Vector3] = []
	for other in _alive(clearing):
		if other != unit:
			taken.append(clearing.stack.get(other.entity_id, other.global_position))
			taken.append(other.global_position)
	var best := Vector3.INF
	for side in [1.0, -1.0]:
		for spot in _side_spots(step.building, step.portal_id, step.from_room, side, true):
			if not crossing and _side_of(step, spot) != _side_of(step, from):
				continue
			if _near_any(spot, taken, STACK_SPACING * 0.9) or not _shelter_level(step, from, spot) \
					or _segment_distance(thrower.global_position, from, spot) < THROWER_CLEARANCE \
					or not _shielded(clearing, origins, spot, space):
				continue
			if not best.is_finite() or GroundMath.flat_distance(spot, from) < GroundMath.flat_distance(best, from):
				best = spot
	return best


## Todos menos el que la lanza, quietos en su sitio a cubierto.
func _sheltered(clearing: Clearing, thrower: Soldier) -> bool:
	for unit in _alive(clearing):
		if unit == thrower:
			continue
		var spot: Vector3 = clearing.stack.get(unit.entity_id, unit.global_position)
		if unit.locomotion.is_moving or GroundMath.flat_distance(unit.global_position, spot) > STACK_ARRIVED:
			return false
	return true


## Desde dónde se lanza al entrar por `portal_id` en `room_id`. JUG-062 (D246): pegado a la
## pared, junto al marco del lado de la fila (`stack_side`), sin ponerse ante el hueco (antes, a
## 0,8 m delante de él): solo asoma el brazo por el canto (CornerThrow).
func throw_spot(building: Building, portal_id: String, room_id: String, stack_side: float) -> Vector3:
	var portal := building.portal(portal_id)
	var inward := portal.normal if portal.sides[1] == room_id else -portal.normal
	var local := CornerThrow.local_spot(portal.center, portal.along(), -inward, portal.width, stack_side)
	return NavigationServer3D.map_get_closest_point(_map, building.to_global(local))


## JUG-062: dónde asoma la mano de `thrower` al lanzarla por el canto del marco del lado de la fila.
func _door_hand(clearing: Clearing, thrower: Soldier) -> Vector3:
	var step := clearing.current()
	if _is_stairs(step):
		return _stairs_hand(step, clearing.throw_spot if clearing.throw_spot.is_finite() else thrower.global_position)
	return CornerThrow.portal_hand(step.building, step.portal_id, step.from_room, _stack_side(clearing), thrower.posture.stance)


# --- Granada por la escalera (JUG-080, D267) --------------------------------------------------

## Hacia dónde va la escalera de `step` (en planta): de por donde se entra a por donde se sale.
static func _stairs_heading(step: Step) -> Vector3:
	return GroundMath.flat(_far_end(step) - _mouth(step)).normalized()


## JUG-080 (D267): desde dónde se lanza por la escalera: junto a su arranque, a un costado del
## tramo (fuera de la línea de quien está arriba), en la habitación de este lado.
func _stairs_throw_spot(step: Step) -> Vector3:
	var building := step.building
	var portal := building.portal(step.portal_id)
	var mouth := _mouth(step)
	var heading := _stairs_heading(step)
	var across := heading.cross(Vector3.UP).normalized()
	var space := building.get_world_3d().direct_space_state
	for back: float in STAIRS_THROW_BACKS:
		for side: float in [1.0, -1.0]:
			var wanted := mouth - heading * back + across * side * (portal.width * 0.5 + STAIRS_THROW_ASIDE)
			var point := NavigationServer3D.map_get_closest_point(_map, wanted)
			if GroundMath.flat_distance(point, wanted) <= 0.3 and building.room_at(point) == step.from_room \
					and not _on_stairs(building, point) and _standable(space, point):
				return point
	return NavigationServer3D.map_get_closest_point(_map, mouth - heading * STAIRS_THROW_BACKS[0])


## De dónde sale la granada lanzada por la escalera desde `spot` (su sitio para lanzarla, como en las
## puertas la mano sale del marco, esté donde esté aún el que la lanza): por encima de la cabeza,
## hacia el tramo.
func _stairs_hand(step: Step, spot: Vector3) -> Vector3:
	var mouth := _mouth(step)
	var toward := GroundMath.flat(mouth - spot)
	var reach := toward.normalized() * minf(toward.length(), STAIRS_HAND_REACH) if toward.length() > 0.01 else Vector3.ZERO
	return spot + reach + Vector3.UP * STAIRS_HAND_HEIGHT


## JUG-080 (D267): a dónde se lanza por la escalera (más allá de su salida, en la habitación a la que
## se entra, con vuelo limpio desde la mano) y dónde se cubre cada uno. {} si no hay.
func _stairs_grenade_plan(clearing: Clearing, hand: Vector3) -> Dictionary:
	var step := clearing.current()
	var building := step.building
	var far := _far_end(step)
	var heading := _stairs_heading(step)
	var across := heading.cross(Vector3.UP).normalized()
	var space := building.get_world_3d().direct_space_state
	for depth: float in STAIRS_GRENADE_DEPTHS:
		for side: float in [0.0, 1.0, -1.0]:
			var wanted := far + heading * depth + across * side * STAIRS_GRENADE_ASIDE
			var point := NavigationServer3D.map_get_closest_point(_map, wanted)
			if GroundMath.flat_distance(point, wanted) > 0.4 or building.room_at(point) != step.room_id \
					or _on_stairs(building, point) or not GrenadeService.trajectory_clear(space, hand, point):
				continue
			var shelters := _shelters(clearing, point, space)
			if not shelters.is_empty():
				return {"target": point, "shelters": shelters, "moves": 0}
	return {}


## Dónde puede esperar a cubierto la explosión de una granada lanzada por la escalera: alrededor de
## su arranque, en la habitación de este lado, fuera de la escalera.
func _stairs_shelter_spots(step: Step) -> Array[Vector3]:
	var building := step.building
	var mouth := _mouth(step)
	var space := building.get_world_3d().direct_space_state
	var spots: Array[Vector3] = []
	for radius: float in STAIRS_SHELTER_RINGS:
		for i in OFF_STAIRS_DIRECTIONS:
			var wanted := mouth + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / OFF_STAIRS_DIRECTIONS) * radius
			var point := NavigationServer3D.map_get_closest_point(_map, wanted)
			if GroundMath.flat_distance(point, wanted) > 0.3 or building.room_at(point) != step.from_room \
					or _on_stairs(building, point) or blocks_stairs_exit(building, point, true) or not _standable(space, point):
				continue
			spots.append(point)
	return spots


## Punto de caída de la granada lanzada con los pies en `feet` y dónde se cubre cada uno:
## {target, shelters (entity_id → sitio), moves}; {} si no hay ninguno. Candidatos: hacia el lado
## de la fila, el centro y el otro lado; después (JUG-044) las esquinas de la pared de entrada. De
## los que tienen vuelo limpio y sitio tapado para todos, el que obliga a moverse a menos.
## JUG-062: `hand`, de dónde sale (la mano por el canto).
func _grenade_plan(clearing: Clearing, thrower: Soldier, hand: Vector3) -> Dictionary:
	var step := clearing.current()
	if _is_stairs(step):
		return _stairs_grenade_plan(clearing, hand)
	var building := step.building
	var portal := building.portal(step.portal_id)
	var inward := portal.normal if portal.sides[1] == step.room_id else -portal.normal
	var bounds := building.room(step.room_id).bounds
	var depth := 0.0
	var extent := {1.0: 0.0, -1.0: 0.0}
	for corner in [Vector3(bounds.position.x, 0, bounds.position.z), Vector3(bounds.end.x, 0, bounds.position.z),
			Vector3(bounds.position.x, 0, bounds.end.z), Vector3(bounds.end.x, 0, bounds.end.z)]:
		var offset: Vector3 = corner - Vector3(portal.center.x, 0, portal.center.z)
		depth = maxf(depth, offset.dot(inward))
		var a := offset.dot(portal.along())
		var key := signf(a) if absf(a) > 0.01 else 1.0
		extent[key] = maxf(extent[key], absf(a))
	var side := _stack_side(clearing)
	var n := clampf(depth * GRENADE_DEPTH_FACTOR, minf(GRENADE_MIN_DEPTH, depth - DOMINION_MARGIN), depth - DOMINION_MARGIN)
	var space := thrower.get_world_3d().direct_space_state
	var corner_depth := minf(GRENADE_CORNER_DEPTH, depth - DOMINION_MARGIN)
	var candidates: Array[Vector2] = [Vector2(side * minf(GRENADE_ALONG, extent[side] - DOMINION_MARGIN), n), Vector2(0.0, n),
		Vector2(-side * minf(GRENADE_ALONG, extent[-side] - DOMINION_MARGIN), n),
		Vector2(side * (extent[side] - DOMINION_MARGIN), corner_depth),
		Vector2(-side * (extent[-side] - DOMINION_MARGIN), corner_depth)]
	var best := {}
	for candidate in candidates:
		var wanted := building.to_global(portal.center + inward * candidate.y + portal.along() * candidate.x)
		var point := NavigationServer3D.map_get_closest_point(_map, wanted)
		if building.room_at(point) != step.room_id:
			continue
		if not GrenadeService.trajectory_clear(space, hand, point):
			continue
		var shelters := _shelters(clearing, point, space)
		if shelters.is_empty():
			continue
		var moves := 0
		for entity_id: String in shelters:
			var current: Vector3 = clearing.stack.get(entity_id, Vector3.INF)
			moves += 0 if current.is_finite() and GroundMath.flat_distance(current, shelters[entity_id]) <= 0.1 else 1
		if best.is_empty() or moves < best["moves"]:
			best = {"target": point, "shelters": shelters, "moves": moves}
		if moves == 0:
			break
	return best


## JUG-045: dónde espera cada uno a que explote la granada en `point`: su sitio de la fila si la
## pared lo tapa entero; si no, el sitio a cubierto pegado a la pared más cercano a él, sin cruzar
## el hueco si está abierto. {} si alguno no tiene dónde.
func _shelters(clearing: Clearing, point: Vector3, space: PhysicsDirectSpaceState3D) -> Dictionary:
	var step := clearing.current()
	# Donde cae, donde queda tras rebotar y rodar, y alrededor (`_blast_origins`).
	var origins := _blast_origins(clearing, point)
	# JUG-073 (D258): tampoco puede alcanzar a los otros equipos de la orden.
	if _siblings_exposed(clearing, origins, space):
		return {}
	# JUG-080 (D267): por la escalera no hay lados del marco: alrededor de su arranque.
	var crossing := _is_stairs(step) or step.building.door_state(step.portal_id) == Building.DoorState.CLOSED
	var candidates: Array[Vector3] = []
	if _is_stairs(step):
		candidates = _stairs_shelter_spots(step)
	else:
		candidates.append_array(_side_spots(step.building, step.portal_id, step.from_room, 1.0, true))
		candidates.append_array(_side_spots(step.building, step.portal_id, step.from_room, -1.0, true))
	var result := {}
	var taken: Array[Vector3] = []
	var pending: Array[Soldier] = []
	for unit in _alive(clearing):
		var spot: Vector3 = clearing.stack.get(unit.entity_id, unit.global_position)
		if _shielded(clearing, origins, spot, space):
			result[unit.entity_id] = spot
			taken.append(spot)
		else:
			pending.append(unit)
	var thrower_spot := clearing.throw_spot
	for unit in pending:
		var from: Vector3 = clearing.stack.get(unit.entity_id, unit.global_position)
		var best := Vector3.INF
		# JUG-079: mejor uno al que no se llegue pasando por donde se pone el que la lanza: en un pasillo
		# estrecho se tapaban el uno al otro hasta agotar la espera (PRC-02, semilla 7: 5 s).
		var past_thrower := true
		for spot in candidates:
			if not crossing and _side_of(step, spot) != _side_of(step, from):
				continue
			var free := true
			for other in taken:
				free = free and GroundMath.flat_distance(other, spot) >= STACK_SPACING * 0.9
			if not free or not _shelter_level(step, from, spot) or not _shielded(clearing, origins, spot, space):
				continue
			var crosses := unit.entity_id != clearing.thrower_id and thrower_spot.is_finite() \
				and _segment_distance(thrower_spot, from, spot) < THROWER_CLEARANCE
			var closer := not best.is_finite() or GroundMath.flat_distance(spot, from) < GroundMath.flat_distance(best, from)
			if (past_thrower and not crosses) or (crosses == past_thrower and closer):
				best = spot
				past_thrower = crosses
		if not best.is_finite():
			best = _far_shelter(clearing, origins, from, taken, crossing, space)
		if not best.is_finite():
			return {}
		result[unit.entity_id] = best
		taken.append(best)
	return result


## Distancia en planta de `point` al tramo de `from` a `to`.
static func _segment_distance(point: Vector3, from: Vector3, to: Vector3) -> float:
	var a := GroundMath.flat(from)
	var b := GroundMath.flat(to)
	var p := GroundMath.flat(point)
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0) if ab.length_squared() > 0.0001 else 0.0
	return p.distance_to(a + ab * t)


## JUG-073/075: algún soldado de otro equipo de la orden (donde está o, si anda, a donde va) queda
## al alcance de una explosión en `origins` sin pared que lo tape.
func _siblings_exposed(clearing: Clearing, origins: Array[Vector3], space: PhysicsDirectSpaceState3D) -> bool:
	for unit in sibling_units(clearing):
		for spot in _route_spots(unit):
			if spot.distance_to(origins[0]) <= EntrySupport.BLAST_CHECK_RANGE \
					and not _shielded(clearing, origins, spot, space):
				return true
	return false


## JUG-074 (D263): alguno del equipo, menos el que la lanza (donde está o, si anda, a donde va),
## queda al alcance de la granada en `target` (donde cae y donde queda tras rodar) sin pared que
## lo tape.
func _team_exposed(clearing: Clearing, thrower: Soldier, target: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var origins := _blast_origins(clearing, target)
	for unit in _alive(clearing):
		if unit == thrower:
			continue
		for spot in _route_spots(unit):
			if spot.distance_to(origins[0]) <= EntrySupport.BLAST_CHECK_RANGE \
					and not _shielded(clearing, origins, spot, space):
				return true
	return false


## JUG-074 (D263): por dónde pasa `unit` mientras la granada vuela: donde está y, si anda, su
## camino en los próximos ROUTE_CHECK_DISTANCE m (cada ROUTE_CHECK_STEP m) y su destino. Antes solo
## donde estaba y su destino: uno de otro equipo que subía la escalera estaba tapado por el forjado
## y su destino también, pero pasó por el rellano al descubierto justo al explotar.
static func _route_spots(unit: Soldier, distance: float = ROUTE_CHECK_DISTANCE) -> Array[Vector3]:
	var spots: Array[Vector3] = [unit.global_position]
	if not unit.locomotion.is_moving:
		return spots
	var agent := unit.locomotion.agent
	var path := agent.get_current_navigation_path()
	var previous := unit.global_position
	var walked := 0.0
	for i in range(agent.get_current_navigation_path_index(), path.size()):
		var point := path[i]
		var length := previous.distance_to(point)
		var along := ROUTE_CHECK_STEP
		while along < length and walked + along <= distance:
			spots.append(previous.lerp(point, along / length))
			along += ROUTE_CHECK_STEP
		walked += length
		if walked > distance:
			break
		spots.append(point)
		previous = point
	spots.append(unit.locomotion.target)
	return spots


## JUG-074 (D263): de dónde sale la explosión de la granada lanzada a `target`: donde cae y
## donde queda tras rebotar y rodar (la misma simulación que `_shelters`).
func _blast_origins(clearing: Clearing, target: Vector3) -> Array[Vector3]:
	var origins: Array[Vector3] = [target + Vector3.UP * ExplosionService.ORIGIN_LIFT]
	_grenade_rng.seed = hash(clearing.key) + clearing.step_index
	var report := _grenades.simulate(target, _grenade_rng, clearing.faction_id)
	if report != null:
		origins.append(report.origin)
	# JUG-078 (D265): la granada real rueda distinto que la simulada (HD-04, semilla 23: 0,85 m más
	# allá, y alcanzó al que la lanzó, ya casi en su refugio): también desde BLAST_SCATTER alrededor,
	# dentro de la misma habitación.
	var building := clearing.current().building
	var room_id := building.room_at(target)
	for origin in origins.duplicate():
		for i in BLAST_SCATTER_DIRECTIONS:
			var around: Vector3 = origin + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / BLAST_SCATTER_DIRECTIONS) * BLAST_SCATTER
			if building.room_at(around - Vector3.UP * ExplosionService.ORIGIN_LIFT) == room_id:
				origins.append(around)
	return origins


## JUG-074 (D263): mientras arde la granada de un equipo, quien de otro equipo de la orden está a
## cubierto (o fuera de alcance) pero en los próximos HOLD_LOOKAHEAD m de su camino pasaría al
## descubierto a su alcance, se para sin perder la orden (`Soldier.blast_hold`) hasta que explota.
## El que ya está al descubierto sigue andando (puede salir). Se recalcula cada tick y se suelta
## siempre: al explotar, al acabar el despeje o al salir de la orden.
func _update_blast_holds() -> void:
	var held := {}
	if _grenades != null:
		for clearing: Clearing in _clearings.values():
			if clearing.phase != Phase.GRENADE or clearing.grenade_stage != GrenadeStage.WAIT \
					or clearing.blast_origins.is_empty() or not _grenades.is_live(clearing.grenade_id):
				continue
			var origins := clearing.blast_origins.duplicate()
			origins.append(_grenades.position_of(clearing.grenade_id) + Vector3.UP * ExplosionService.ORIGIN_LIFT)
			# JUG-078: también los del propio equipo, menos el que la lanzó: vuelve a su sitio, que
			# es a cubierto; pararlo lo dejaba al descubierto junto al marco (PRC-02, semilla 7).
			var exposed := sibling_units(clearing)
			exposed.append_array(_alive(clearing))
			for unit in exposed:
				if held.has(unit.entity_id) or not unit.locomotion.is_moving or unit.entity_id == clearing.thrower_id:
					continue
				var space := unit.get_world_3d().direct_space_state
				var spots := _route_spots(unit, HOLD_LOOKAHEAD)
				if _exposed_at(clearing, origins, spots[0], space):
					# JUG-078: ya al alcance, sigue solo si se aleja; acercándose, espera (PRC-02,
					# semilla 7: el que iba a lanzar la suya entró andando en la de otro equipo).
					# Si va a un sitio tapado, sigue.
					if spots.size() > 1 and spots[-1].distance_to(origins[0]) < spots[0].distance_to(origins[0]) \
							and _exposed_at(clearing, origins, spots[-1], space):
						held[unit.entity_id] = true
					continue
				for i in range(1, spots.size()):
					if _exposed_at(clearing, origins, spots[i], space):
						held[unit.entity_id] = true
						break
	for entity_id: String in _blast_held:
		if not held.has(entity_id):
			var unit := _registry.get_entity(entity_id) as Soldier
			if unit != null:
				unit.blast_hold = false
	for entity_id: String in held:
		(_registry.get_entity(entity_id) as Soldier).blast_hold = true
	_blast_held = held


## Al alcance de una explosión en `origins` y sin pared que lo tape entero.
func _exposed_at(clearing: Clearing, origins: Array[Vector3], spot: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	return spot.distance_to(origins[0]) <= EntrySupport.BLAST_CHECK_RANGE and not _shielded(clearing, origins, spot, space)


## JUG-047 (D231): la cobertura más cercana a `from` (CoverService, cualquier objeto) que lo tapa
## de la explosión, en la misma habitación (o fuera) que la fila, libre, de su lado del marco si
## no hay puerta cerrada, y a como mucho SHELTER_MAX_PATH por el camino; INF si no hay.
func _far_shelter(clearing: Clearing, origins: Array[Vector3], from: Vector3, taken: Array[Vector3],
		crossing: bool, space: PhysicsDirectSpaceState3D) -> Vector3:
	if _cover == null:
		return Vector3.INF
	var step := clearing.current()
	var spots: Array[Vector3] = []
	for candidate in _cover.candidates_near(from, SHELTER_SEARCH_RADIUS, from):
		var spot := NavigationServer3D.map_get_closest_point(_map, candidate.position)
		if GroundMath.flat_distance(spot, candidate.position) > 0.3 or step.building.room_at(spot) != step.from_room:
			continue
		if not crossing and _side_of(step, spot) != _side_of(step, from):
			continue
		if not _shelter_level(step, from, spot):
			continue
		spots.append(spot)
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return GroundMath.flat_distance(a, from) < GroundMath.flat_distance(b, from))
	for spot in spots:
		var free := true
		for other in taken:
			free = free and GroundMath.flat_distance(other, spot) >= STACK_SPACING * 0.9
		if not free or not _shielded(clearing, origins, spot, space):
			continue
		if _path_length(from, spot) <= SHELTER_MAX_PATH:
			return spot
	return Vector3.INF


## JUG-074 (D262): un refugio de la granada, en la planta de la fila y fuera de los peldaños (se
## cubría en la escalera o bajaba a la planta de abajo, y en un tramo de 1 m se cruzaba de frente
## con los que bajaban).
static func _shelter_level(step: Step, from: Vector3, spot: Vector3) -> bool:
	return absf(spot.y - from.y) < GroundMath.SAME_FLOOR_HEIGHT * 0.5 and not _on_stairs(step.building, spot)


## Largo del camino del navmesh de `from` a `to` (INF sin camino).
func _path_length(from: Vector3, to: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(_map, from, to, true)
	if path.size() < 2 or GroundMath.flat_distance(path[-1], to) > 0.3:
		return INF
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## La pared tapa entero (JUG-044: el pecho, los bordes y la cabeza) a quien está en `spot` de las
## explosiones en `origins`.
func _shielded(clearing: Clearing, origins: Array[Vector3], spot: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var step := clearing.current()
	var wall_along := step.building.global_basis * step.building.portal(step.portal_id).along()
	for origin in origins:
		# JUG-047: los bordes, de través a la explosión (lejos de la pared ya no van a lo largo).
		var across := GroundMath.flat(spot - origin).cross(Vector3.UP).normalized()
		if across.is_zero_approx():
			across = wall_along
		for height in [Soldier.AIM_HEIGHT, BLAST_HEAD_HEIGHT]:
			for side in [0.0, -BLAST_SHOULDER, BLAST_SHOULDER]:
				var part: Vector3 = spot + Vector3.UP * height + across * side
				var line := PhysicsRayQueryParameters3D.create(origin, part, GrenadeService.WORLD_LAYER_MASK)
				if space.intersect_ray(line).is_empty():
					return false
	return true


## Lado del marco (+1 o −1, a lo largo) en el que está `point`.
static func _side_of(step: Step, point: Vector3) -> float:
	var portal := step.building.portal(step.portal_id)
	return 1.0 if (step.building.to_local(point) - portal.center).dot(portal.along()) >= 0.0 else -1.0


func _step_grenade(clearing: Clearing) -> void:
	var ticks := SimulationClock.TICKS_PER_SECOND
	var units := _alive(clearing)
	for unit in units:
		var still := not unit.locomotion.is_moving and not unit.locomotion.is_braking()
		# El que la lanza: pegado a la pared junto al marco, mira a lo largo de ella, al marco.
		var throwing: bool = unit.entity_id == clearing.thrower_id and clearing.grenade_stage != GrenadeStage.WAIT
		if throwing:
			if still and clearing.grenade_stage == GrenadeStage.APPROACH:
				_release_heading(unit)
				_turn_to(unit, clearing.current().building.portal_center(clearing.current().portal_id))
			continue
		if not still:
			continue
		_release_heading(unit)
		if clearing.grenade_stage == GrenadeStage.WAIT and _grenades.is_live(clearing.grenade_id):
			# JUG-063 (D247): con la granada dentro siguen mirando a la puerta (cubren al que la
			# lanzó), con el fusil abajo; antes (JUG-044) se ponían de espaldas al hueco.
			_face_stack(clearing, unit, units)
		else:
			_hold_aim(unit)
			_face_stack(clearing, unit, units)
	if _clock.tick - clearing.phase_tick >= roundi(GRENADE_TIMEOUT_SECONDS * ticks):
		_begin_enter(clearing)
		return
	var thrower := _registry.get_entity(clearing.thrower_id) as Soldier
	var thrower_up := thrower != null and thrower.is_capable() and clearing.members.has(clearing.thrower_id)
	match clearing.grenade_stage:
		GrenadeStage.BREACH:
			if not thrower_up:
				_begin_enter(clearing)
				return
			var step := clearing.current()
			if step.building.door_state(step.portal_id) != Building.DoorState.CLOSED:
				# JUG-062: tumbada la puerta, vuelve junto al marco y la lanza desde ahí (antes, desde
				# donde lo dejaba la patada, ante el hueco).
				_aim_grenade(clearing, thrower)
			elif not thrower.locomotion.is_moving and not thrower.locomotion.held \
					and _clock.tick - clearing.stage_tick >= roundi(BREACH_RETRY_SECONDS * ticks):
				clearing.stage_tick = _clock.tick
				_send(clearing, thrower, step.building.portal_center(step.portal_id) + _inward(step) * BREACH_REACH, true)
		GrenadeStage.APPROACH:
			if not thrower_up:
				_begin_enter(clearing)
				return
			var there := GroundMath.flat_distance(thrower.global_position, clearing.throw_spot) <= THROW_ARRIVED \
				and not thrower.locomotion.is_moving
			if there or _clock.tick - clearing.stage_tick >= roundi(THROW_APPROACH_SECONDS * ticks):
				clearing.grenade_stage = GrenadeStage.WINDUP
				clearing.stage_tick = _clock.tick
				# JUG-062: mira a lo largo de la pared, hacia el marco; no se gira hacia dentro. JUG-080:
				# por la escalera, hacia el tramo.
				var frame := _mouth(clearing.current()) if _is_stairs(clearing.current()) \
					else clearing.current().building.portal_center(clearing.current().portal_id)
				thrower.face(GroundMath.flat(frame - thrower.global_position))
		GrenadeStage.WINDUP:
			if not thrower_up:
				_begin_enter(clearing)
				return
			if _clock.tick - clearing.stage_tick < roundi(WINDUP_SECONDS * ticks):
				return
			# JUG-045: no la suelta hasta que los demás están a cubierto.
			if not _sheltered(clearing, thrower) and _clock.tick - clearing.stage_tick < maxi(clearing.cover_wait_ticks, roundi(COVER_WAIT_SECONDS * ticks)):
				if GroundMath.flat_distance(thrower.global_position, clearing.throw_spot) > THROW_ARRIVED \
						and _swap_thrower(clearing, thrower):
					clearing.grenade_stage = GrenadeStage.APPROACH
					return
				# Uno atascado al descubierto, sin ningún sitio a cubierto al que llegar: esperar no
				# sirve (no se suelta con él al alcance); entran sin granada, como al agotar la espera.
				if _settle_blocked(clearing, thrower):
					var blocked_step := clearing.current()
					_dispatcher.notify(NO_GRENADE_TEXT % [clearing.command_id, TEAM_TEXT % blocked_step.building.display_name_of(blocked_step.room_id)])
					_send(clearing, thrower, clearing.stack.get(thrower.entity_id, thrower.global_position), true)
					_begin_enter(clearing)
				return
			var step := clearing.current()
			# Desde donde está de verdad: si el vuelo ya no sale limpio, otro punto (y, si cambia
			# dónde hay que cubrirse, a cubrirse otra vez).
			var space := thrower.get_world_3d().direct_space_state
			var target := clearing.throw_target
			var hand := _door_hand(clearing, thrower)
			if not GrenadeService.trajectory_clear(space, hand, target):
				var plan := _grenade_plan(clearing, thrower, hand)
				target = plan.get("target", Vector3.INF)
				if not plan.is_empty() and plan["moves"] > 0:
					if clearing.grenade_replans >= MAX_GRENADE_REPLANS:
						target = Vector3.INF
					else:
						clearing.grenade_replans += 1
						clearing.throw_target = target
						_take_cover(clearing, thrower, plan["shelters"])
						clearing.stage_tick = _clock.tick
						return
			if not target.is_finite():
				_dispatcher.notify(NO_GRENADE_TEXT % [clearing.command_id, "%s no tiene tiro limpio a %s"
					% [thrower.entity_id, step.building.display_name_of(step.room_id)]])
				_send(clearing, thrower, clearing.stack.get(thrower.entity_id, thrower.global_position), true)
				_begin_enter(clearing)
				return
			# JUG-075 (D259): otro equipo pudo llegar al alcance después de planearla: espera a que
			# se vaya o, pasado SIBLING_WAIT_SECONDS, entran sin granada. JUG-077: desde donde cae y
			# donde queda tras rodar, como con el propio equipo (D263); solo desde donde caía, una
			# esquirla de la que rodó alcanzó a uno de otro equipo que esperaba en el pasillo.
			var origins := _blast_origins(clearing, target)
			if _siblings_exposed(clearing, origins, space):
				if _clock.tick - clearing.stage_tick < roundi(SIBLING_WAIT_SECONDS * ticks):
					return
				_dispatcher.notify(NO_GRENADE_TEXT % [clearing.command_id,
					SIBLING_TEXT % step.building.display_name_of(step.room_id)])
				_send(clearing, thrower, clearing.stack.get(thrower.entity_id, thrower.global_position), true)
				_begin_enter(clearing)
				return
			# JUG-074 (D263): pasada la espera a cubierto la soltaba aunque alguno del equipo no hubiera
			# llegado (atascado o desviado). Con alguien al alcance sin pared, espera TEAM_WAIT_SECONDS
			# más y, si sigue, entran sin granada.
			if _team_exposed(clearing, thrower, target, space):
				var cover_ticks := maxi(clearing.cover_wait_ticks, roundi(COVER_WAIT_SECONDS * ticks))
				if _clock.tick - clearing.stage_tick < cover_ticks + roundi(TEAM_WAIT_SECONDS * ticks):
					return
				_dispatcher.notify(NO_GRENADE_TEXT % [clearing.command_id, TEAM_TEXT % step.building.display_name_of(step.room_id)])
				_send(clearing, thrower, clearing.stack.get(thrower.entity_id, thrower.global_position), true)
				_begin_enter(clearing)
				return
			# JUG-062: asoma el brazo por el canto; la suelta a los REACH_SECONDS (REACH).
			clearing.throw_target = target
			clearing.throw_hand = hand
			thrower.throw_hand = hand
			clearing.grenade_stage = GrenadeStage.REACH
			clearing.stage_tick = _clock.tick
		GrenadeStage.REACH:
			if not thrower_up:
				# JUG-062: si cae con el brazo fuera, ya no lo tiene fuera.
				if thrower != null:
					thrower.throw_hand = Vector3.INF
				_begin_enter(clearing)
				return
			if _clock.tick - clearing.stage_tick < roundi(CornerThrow.REACH_SECONDS * ticks):
				return
			var step := clearing.current()
			clearing.grenade_id = _grenades.throw(thrower, clearing.throw_target, GrenadeService.Kind.FRAG, clearing.throw_hand)
			if clearing.grenade_id.is_empty():
				thrower.throw_hand = Vector3.INF
				_dispatcher.notify(NO_GRENADE_TEXT % [clearing.command_id, "%s no tiene tiro limpio a %s"
					% [thrower.entity_id, step.building.display_name_of(step.room_id)]])
				_send(clearing, thrower, clearing.stack.get(thrower.entity_id, thrower.global_position), true)
				_begin_enter(clearing)
				return
			_dispatcher.notify(GRENADE_TEXT % [clearing.command_id, thrower.entity_id,
				step.building.display_name_of(step.room_id)])
			clearing.grenade_stage = GrenadeStage.WAIT
			clearing.stage_tick = _clock.tick
			clearing.throw_tick = _clock.tick
			clearing.blast_origins = _blast_origins(clearing, clearing.throw_target)
			# JUG-078 (D265): si donde la soltó (pegado a la pared) ya está tapado de donde puede
			# acabar la granada, se queda: volviendo a su sitio, una esquirla lo alcanzó a medio camino
			# (PRC-02, semilla 7).
			if _shielded(clearing, clearing.blast_origins, thrower.global_position, thrower.get_world_3d().direct_space_state):
				return
			# De vuelta a su sitio, detrás de la pared, antes de que explote: justo a él (con la
			# llegada de siempre, el hombro aún asomaba al hueco).
			_submit(clearing, Command.Kind.MOVE, [thrower.entity_id] as Array[String],
				{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true},
				clearing.stack.get(thrower.entity_id, thrower.global_position))
		GrenadeStage.WAIT:
			# JUG-062: recoge el brazo.
			if thrower != null and thrower.throw_hand.is_finite() and _clock.tick - clearing.throw_tick >= roundi(CornerThrow.RETURN_SECONDS * ticks):
				thrower.throw_hand = Vector3.INF
			if _grenades.is_live(clearing.grenade_id):
				clearing.stage_tick = _clock.tick
			elif _clock.tick - clearing.stage_tick >= roundi(AFTER_BLAST_SECONDS * ticks):
				_begin_enter(clearing)


# --- Entrada y barrido ------------------------------------------------------------------------

func _begin_enter(clearing: Clearing) -> void:
	clearing.phase = Phase.ENTER
	clearing.phase_tick = _clock.tick
	var step := clearing.current()
	var units := _alive(clearing)
	clearing.stairs_contact = false
	clearing.climb_health.clear()
	for unit in units:
		clearing.climb_health[unit.entity_id] = unit.health.current
	clearing.recon_by_fire = clearing.mode == Command.CLEAR_AGGRESSIVE and (_is_stairs(step) or suspects_room(clearing, step))
	# JUG-044: en el orden de la fila (el primero, junto al marco; el segundo, el del otro lado,
	# así entran cruzados); quien no llegó a la fila, por cercanía, detrás.
	var center := step.building.portal_center(step.portal_id)
	var rank := func(unit: Soldier) -> int:
		var index := clearing.stack_order.find(unit.entity_id)
		return index if index >= 0 else clearing.stack_order.size()
	units.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		if rank.call(a) != rank.call(b):
			return rank.call(a) < rank.call(b)
		return GroundMath.flat_distance(a.global_position, center) < GroundMath.flat_distance(b.global_position, center))
	# JUG-075 (D259): dentro (y en la escalera) entra antes quien tiene la entrada más cerca
	# andando: en un pasillo, el que sale no tiene que pasar junto a uno que espera su turno.
	if clearing.interior:
		var lengths := {}
		for unit in units:
			lengths[unit.entity_id] = _approach_length(unit, step)
		units.sort_custom(func(a: Soldier, b: Soldier) -> bool:
			var la: float = lengths[a.entity_id]
			var lb: float = lengths[b.entity_id]
			return la < lb if not is_equal_approx(la, lb) else a.entity_id < b.entity_id)
	var stack_side := _stack_side(clearing)
	var points := _stairs_dominion(step) if _is_stairs(step) \
		else dominion_points(step.building, step.portal_id, step.room_id, stack_side)
	var count := mini(units.size(), points.size())
	for i in count:
		var entity_id := units[i].entity_id
		clearing.entrants.append(entity_id)
		clearing.dominion[entity_id] = points[i]["point"]
		clearing.checks[entity_id] = points[i]["checks"]
	# Los que no entran esperan en la fila mirando hacia atrás (seguridad de la retaguardia).
	# JUG-075: en la escalera, hacia arriba (suben detrás en cuanto los primeros están arriba).
	for i in range(count, units.size()):
		units[i].face(_inward(step) if _is_stairs(step) else -_inward(step))
	# JUG-043: al terminar su barrido, cada abertura de la habitación que no es la entrada la
	# cubre el que tiene el punto más cerca; los demás, la esquina del fondo de su lado.
	var free := clearing.entrants.duplicate()
	for portal_id in step.building.portals_of(step.room_id):
		if portal_id == step.portal_id or free.is_empty():
			continue
		var other := step.building.portal_center(portal_id)
		var best: String = free[0]
		for entity_id: String in free:
			if GroundMath.flat_distance(clearing.dominion[entity_id], other) \
					< GroundMath.flat_distance(clearing.dominion[best], other):
				best = entity_id
		clearing.rest[best] = other
		free.erase(best)
	for entity_id: String in free:
		var checks: Array[Vector3] = clearing.checks[entity_id]
		clearing.rest[entity_id] = checks[1] if checks.size() > 2 else checks[0]


## Lado de la fila a lo largo del marco (+1 o −1).
func _stack_side(clearing: Clearing) -> float:
	var step := clearing.current()
	var portal := step.building.portal(step.portal_id)
	if clearing.stack_slots.is_empty():
		return 1.0
	var first := (step.building.to_local(clearing.stack_slots[0]) - portal.center).dot(portal.along())
	return 1.0 if first >= 0.0 else -1.0


## Puntos de dominio al entrar por `portal_id` en `room_id` (globales, ajustados al navmesh), con
## sus puntos de control: [{point, checks}], en el orden en que entran. El primero va al lado
## contrario de la fila (`stack_side`), el segundo al de la fila; el tercero y el cuarto, cerca
## de la pared de entrada, cada uno a su lado. En habitaciones pequeñas, solo dos.
func dominion_points(building: Building, portal_id: String, room_id: String, stack_side: float) -> Array[Dictionary]:
	var portal := building.portal(portal_id)
	var inward := portal.normal if portal.sides[1] == room_id else -portal.normal
	var along := portal.along()
	var bounds := building.room(room_id).bounds
	var extent := {1.0: 0.0, -1.0: 0.0}
	var depth := 0.0
	for corner in [Vector3(bounds.position.x, 0, bounds.position.z), Vector3(bounds.end.x, 0, bounds.position.z),
			Vector3(bounds.position.x, 0, bounds.end.z), Vector3(bounds.end.x, 0, bounds.end.z)]:
		var offset: Vector3 = corner - Vector3(portal.center.x, 0, portal.center.z)
		var a := offset.dot(along)
		extent[signf(a) if absf(a) > 0.01 else 1.0] = maxf(extent[signf(a) if absf(a) > 0.01 else 1.0], absf(a))
		depth = maxf(depth, offset.dot(inward))
	var width: float = extent[1.0] + extent[-1.0]
	var limit := 2 if width * depth < SMALL_AREA or width < SMALL_WIDTH else MAX_ENTRANTS
	var far_depth := clampf(depth / 3.0, NEAR_DEPTH, depth - DOMINION_MARGIN)
	var layout := [
		{"side": -stack_side, "a": extent[-stack_side] - DOMINION_MARGIN, "n": far_depth, "deep": true},
		{"side": stack_side, "a": extent[stack_side] - DOMINION_MARGIN, "n": far_depth, "deep": true},
		{"side": -stack_side, "a": minf(NEAR_REACH, extent[-stack_side] - DOMINION_MARGIN), "n": NEAR_DEPTH, "deep": false},
		{"side": stack_side, "a": minf(NEAR_REACH, extent[stack_side] - DOMINION_MARGIN), "n": NEAR_DEPTH, "deep": false},
	]
	var result: Array[Dictionary] = []
	for entry: Dictionary in layout:
		if result.size() == limit:
			break
		var side: float = entry["side"]
		var a := maxf(entry["a"], 0.0)
		# JUG-073 (D258): uno parado junto a la pared de entrada, ante el hueco, tapa a los demás.
		if not entry["deep"] and a < portal.width * 0.5 + FUNNEL_MARGIN:
			continue
		var local: Vector3 = portal.center + inward * entry["n"] + along * side * a
		var wanted := building.to_global(local)
		var snapped := NavigationServer3D.map_get_closest_point(_map, wanted)
		if GroundMath.flat_distance(snapped, wanted) > 0.3 or building.room_at(snapped) != room_id \
				or _on_upper_steps(building, snapped) or not _standable(building.get_world_3d().direct_space_state, snapped) \
				or not _connected(building.to_global(portal.center + inward * APPROACH_OFFSET), snapped):
			continue
		var too_close := false
		for other: Dictionary in result:
			too_close = too_close or GroundMath.flat_distance(other["point"], snapped) < MIN_DOMINION_SPACING
		if too_close:
			continue
		var side_extent: float = extent[side]
		var checks: Array[Vector3] = []
		if entry["deep"]:
			# La esquina de la pared de entrada que no se ve desde la puerta, la del fondo y el centro.
			checks.append(building.to_global(portal.center + inward * 0.3 + along * side * side_extent))
			checks.append(building.to_global(portal.center + inward * depth + along * side * side_extent))
		else:
			checks.append(building.to_global(portal.center + inward * depth + along * side * side_extent * 0.5))
		checks.append(building.to_global(portal.center + inward * depth * 0.5))
		result.append({"point": snapped, "checks": checks})
	return result


func _step_enter(clearing: Clearing) -> void:
	var step := clearing.current()
	if _is_stairs(step) and _stairs_hit(clearing) and clearing.stairs_reactions < MAX_STAIRS_REACTIONS:
		_react_on_stairs(clearing)
		return
	var enemy := _enemy_inside(clearing)
	if enemy:
		clearing.last_enemy_tick = _clock.tick
	var ticks := SimulationClock.TICKS_PER_SECOND
	# De uno en uno: el siguiente sale cuando el anterior ya está dentro (o no lo consigue).
	# JUG-042: en la agresiva, más seguido.
	var aggressive := clearing.mode == Command.CLEAR_AGGRESSIVE
	var interval := AGGRESSIVE_ENTRY_INTERVAL_SECONDS if aggressive else ENTRY_INTERVAL_SECONDS
	if clearing.launched < clearing.entrants.size() and not enemy:
		# JUG-043: en flujo: basta con que el anterior haya dejado su sitio.
		var previous_away := true
		# JUG-080 (D267): tras un primer intento rechazado sin granada, los dos primeros suben juntos.
		var paired := clearing.stairs_pair and clearing.launched < STAIRS_PAIR
		if clearing.launched > 0 and not aggressive and not paired:
			var previous := _registry.get_entity(clearing.entrants[clearing.launched - 1]) as Soldier
			previous_away = previous == null or not previous.is_capable() \
				or step.building.room_at(previous.global_position) == step.room_id \
				or GroundMath.flat_distance(previous.global_position, clearing.launch_from) >= FLOW_GAP \
				or _clock.tick - clearing.last_launch_tick >= roundi(ENTRY_TIMEOUT_SECONDS * ticks)
		if previous_away and (paired or _clock.tick - clearing.last_launch_tick >= roundi(interval * ticks)):
			var unit := _registry.get_entity(clearing.entrants[clearing.launched]) as Soldier
			if clearing.launched == 0:
				_support.on_entry(clearing)
			if unit != null and unit.is_capable():
				clearing.launch_from = unit.global_position
				_send(clearing, unit, clearing.dominion[unit.entity_id], true)
			clearing.launched += 1
			clearing.last_launch_tick = _clock.tick
	# JUG-074 (D263): a uno ya enviado que se quedó sin orden fuera (la onda de la granada de otro
	# equipo lo derribó, lo que cancela la marcha, y ya se reincorporó) se le vuelve a mandar a su
	# punto, cada STACK_RETRY_SECONDS. Antes esperaban tumbados hasta abandonar la habitación.
	for i in clearing.launched:
		var sent := _registry.get_entity(clearing.entrants[i]) as Soldier
		if sent == null or not sent.is_capable() or sent.is_recovering() or sent.locomotion.is_moving \
				or step.building.room_at(sent.global_position) == step.room_id:
			continue
		if _clock.tick - int(clearing.stack_retry.get(sent.entity_id, clearing.last_launch_tick)) \
				>= roundi(STACK_RETRY_SECONDS * ticks):
			clearing.stack_retry[sent.entity_id] = _clock.tick
			_send(clearing, sent, clearing.dominion[sent.entity_id], true)
	var all_scanned := clearing.launched == clearing.entrants.size()
	for i in range(clearing.launched, clearing.entrants.size()):
		var waiting := _registry.get_entity(clearing.entrants[i]) as Soldier
		if waiting != null and waiting.is_capable() and not waiting.locomotion.is_moving:
			_hold_aim(waiting)
	for entity_id in clearing.entrants:
		var unit := _registry.get_entity(entity_id) as Soldier
		if unit == null or not unit.is_capable():
			continue
		if step.building.room_at(unit.global_position) == step.room_id and clearing.first_inside_tick < 0:
			clearing.first_inside_tick = _clock.tick
		if not _scan(clearing, unit):
			all_scanned = false
	# JUG-075: en cuanto el último de los que suben primero está en la escalera, los demás detrás.
	if _is_stairs(step) and not clearing.followers_sent and clearing.launched == clearing.entrants.size() and not enemy:
		var last := _registry.get_entity(clearing.entrants.back()) as Soldier
		if last == null or not last.is_capable() or _on_stairs(step.building, last.global_position) \
				or step.building.room_at(last.global_position) == step.room_id:
			_send_followers(clearing)
	if clearing.first_inside_tick < 0:
		if _clock.tick - clearing.phase_tick >= roundi(ENTER_ABORT_SECONDS * ticks):
			_dispatcher.notify(ABANDONED_TEXT % [clearing.command_id, step.building.display_name_of(step.room_id)])
			clearing.plan.failed[_plan_key(step)] = true
			# JUG-075 (D259): con más casa por despejar (u otros equipos), siguen con ella; antes la
			# orden del equipo terminaba y se quedaban fuera del despeje.
			var plan := clearing.plan
			clearing.plan.claimed.erase(_plan_key(step))
			if _teams(plan).size() > 1 or not _options(clearing, _alive(clearing)).is_empty():
				for unit in _alive(clearing):
					_release_heading(unit)
				clearing.step_index += 1
				_advance(clearing)
				for team in _teams(plan):
					if team != clearing and team.phase == Phase.HOLD and _clearings.get(team.key) == team:
						_advance(team)
				_check_plan(plan)
			else:
				_finish_all(clearing, OrderOutcome.Kind.BLOCKED)
		return
	var timed_out := _clock.tick - clearing.first_inside_tick >= roundi(CLEAR_TIMEOUT_SECONDS * ticks)
	var quiet_seconds := AGGRESSIVE_QUIET_SECONDS if aggressive else QUIET_SECONDS
	var quiet := clearing.last_enemy_tick < 0 or _clock.tick - clearing.last_enemy_tick >= roundi(quiet_seconds * ticks)
	if (all_scanned or timed_out) and quiet and clearing.launched > 0:
		_cleared(clearing)


## JUG-080 (D267): subiendo la escalera, a alguien del equipo le dieron (o cayó) desde que empezaron.
func _stairs_hit(clearing: Clearing) -> bool:
	if clearing.stairs_contact:
		return true
	for unit in _alive(clearing):
		if unit.health.current < float(clearing.climb_health.get(unit.entity_id, unit.health.current)) - 0.01:
			return true
	return false


## JUG-080 (D267): la escalera está defendida (le dieron a uno subiendo): no siguen subiendo de uno
## en uno. Los que no están arriba vuelven a su sitio de la fila; con granada, una escaleras arriba y
## suben tras la explosión; sin ella, vuelven a subir de dos en dos. Como mucho MAX_STAIRS_REACTIONS
## veces por escalera.
func _react_on_stairs(clearing: Clearing) -> void:
	var step := clearing.current()
	clearing.stairs_reactions += 1
	clearing.stairs_contact = false
	_dispatcher.notify(STAIRS_DEFENDED_TEXT % [clearing.command_id, step.building.display_name_of(step.room_id)])
	for unit in _alive(clearing):
		if step.building.room_at(unit.global_position) == step.room_id:
			continue
		var spot: Vector3 = clearing.stack.get(unit.entity_id, Vector3.INF)
		if not spot.is_finite() or _on_stairs(step.building, spot):
			spot = off_stairs_spot(step.building, unit)
		if spot.is_finite():
			clearing.stack[unit.entity_id] = spot
			_send(clearing, unit, spot, true)
	clearing.entrants.clear()
	clearing.dominion.clear()
	clearing.checks.clear()
	clearing.check_index.clear()
	clearing.check_since.clear()
	clearing.rest.clear()
	clearing.launched = 0
	clearing.first_inside_tick = -1
	clearing.followers_sent = false
	var grenades := 0
	for unit in _alive(clearing):
		grenades += unit.grenades
	if grenades > 0 and _grenades != null:
		clearing.thrower_id = ""
		clearing.grenade_replans = 0
		clearing.grenade_id = ""
		_begin_grenade(clearing)
		return
	clearing.stairs_pair = true
	clearing.phase = Phase.STACK
	clearing.phase_tick = _clock.tick


## Un paso del barrido de `unit` en su punto de dominio; true si ya miró todos sus puntos.
func _scan(clearing: Clearing, unit: Soldier) -> bool:
	var checks: Array[Vector3] = clearing.checks.get(unit.entity_id, [] as Array[Vector3])
	var index: int = clearing.check_index.get(unit.entity_id, 0)
	if index >= checks.size():
		_release_heading(unit)
		_hold_aim(unit)
		if not unit.fire_control.is_busy():
			_turn_to(unit, clearing.rest.get(unit.entity_id, checks.back() if not checks.is_empty() else unit.global_position))
		return true
	var point: Vector3 = clearing.dominion[unit.entity_id]
	var step := clearing.current()
	if unit.locomotion.is_moving and step.building.room_at(unit.global_position) == step.room_id \
			and not unit.fire_control.is_firing_on_move() and not unit.fire_control.is_busy():
		# JUG-043: ya dentro, apunta a su punto mientras anda. En la táctica cuenta como mirado;
		# en la agresiva la ráfaga se tira al llegar.
		var direction := GroundMath.flat(checks[index] - unit.global_position)
		unit.locomotion.heading = direction.normalized() if direction.length() > 0.3 else Vector3.INF
		if not clearing.recon_by_fire and unit.locomotion.heading.is_finite() \
				and absf(angle_difference(unit.rotation.y, GroundMath.yaw_toward(direction))) <= CHECK_ALIGNED:
			var seen: int = clearing.check_since.get_or_add(unit.entity_id, _clock.tick)
			if _clock.tick - seen >= roundi(CHECK_SECONDS * SimulationClock.TICKS_PER_SECOND):
				clearing.check_index[unit.entity_id] = index + 1
				clearing.check_since.erase(unit.entity_id)
		return false
	if unit.locomotion.is_moving or unit.locomotion.is_braking() \
			or GroundMath.flat_distance(unit.global_position, point) > ARRIVED_DISTANCE:
		return false
	_release_heading(unit)
	_hold_aim(unit)
	# Disparando (FireControl lo gira hacia el blanco): el barrido espera.
	if unit.fire_control.is_busy():
		clearing.check_since.erase(unit.entity_id)
		return false
	# JUG-042: en la agresiva, una ráfaga corta a cada punto (reconocimiento por fuego); si no
	# puede tirarla (sin línea, alto el fuego), lo mira como en la táctica.
	var key := "%s|%d" % [unit.entity_id, index]
	if clearing.recon_by_fire and not clearing.bursts.has(key):
		clearing.bursts[key] = false
		if unit.fire_stance != Soldier.FireStance.HOLD_FIRE:
			var burst := _submit(clearing, Command.Kind.SUPPRESS, [unit.entity_id] as Array[String],
				{Command.SECONDS_PARAMETER: BURST_SECONDS}, checks[index])
			clearing.bursts[key] = not burst.accepted_actor_ids.is_empty()
			if clearing.bursts[key]:
				return false
	if clearing.bursts.get(key, false) == true:
		clearing.check_index[unit.entity_id] = index + 1
		return false
	# JUG-082 (D269): girándose hacia unos disparos que oyó, el barrido espera.
	if unit.is_alerted():
		clearing.check_since.erase(unit.entity_id)
		return false
	var wanted := GroundMath.yaw_toward(GroundMath.flat(checks[index] - unit.global_position))
	unit.rotation.y = rotate_toward(unit.rotation.y, wanted, Locomotion.turn_rate(0.0) * get_physics_process_delta_time())
	if absf(angle_difference(unit.rotation.y, wanted)) > CHECK_ALIGNED:
		clearing.check_since.erase(unit.entity_id)
		return false
	var since: int = clearing.check_since.get_or_add(unit.entity_id, _clock.tick)
	if _clock.tick - since >= roundi(CHECK_SECONDS * SimulationClock.TICKS_PER_SECOND):
		clearing.check_index[unit.entity_id] = index + 1
		clearing.check_since.erase(unit.entity_id)
	return false


## Gira a `unit` hacia `point` a su ritmo de giro parado (como al barrer).
func _turn_to(unit: Soldier, point: Vector3) -> void:
	var direction := GroundMath.flat(point - unit.global_position)
	if direction.length() < 0.1 or unit.fire_control.is_busy() or unit.is_alerted():
		return
	unit.rotation.y = rotate_toward(unit.rotation.y, GroundMath.yaw_toward(direction),
		Locomotion.turn_rate(0.0) * get_physics_process_delta_time())


## Deja de imponer hacia dónde mira mientras anda (si no dispara en marcha, que lo pone FireControl).
func _release_heading(unit: Soldier) -> void:
	if unit != null and not unit.fire_control.is_firing_on_move() and unit.locomotion.heading.is_finite():
		unit.locomotion.heading = Vector3.INF


func _hold_aim(unit: Soldier) -> void:
	if not unit.fire_control.is_busy():
		unit.fire_control.hold_aim(_clock.tick + HOLD_TICKS)


## Algún miembro ve a un enemigo capaz dentro de la habitación que despejan.
func _enemy_inside(clearing: Clearing) -> bool:
	var step := clearing.current()
	for unit in _alive(clearing):
		for record in unit.memory.visible_records():
			var enemy := _registry.get_entity(record.entity_id) as Soldier
			if enemy != null and enemy.is_capable() and step.building.room_at(enemy.global_position) == step.room_id:
				return true
	return false


func _cleared(clearing: Clearing) -> void:
	var step := clearing.current()
	_cleared_at[_room_key(clearing.faction_id, step.building, step.room_id)] = _clock.tick
	cleared_count += 1
	_dispatcher.notify(CLEARED_TEXT % [clearing.command_id, step.building.display_name_of(step.room_id)])
	room_cleared.emit(clearing.command_id, step.building, step.room_id)
	for unit in _alive(clearing):
		_release_heading(unit)
	clearing.step_index += 1
	# JUG-073 (D258): la siguiente (o repartirse); los equipos que cubrían, a las que queden libres.
	clearing.plan.done[_plan_key(step)] = true
	clearing.plan.claimed.erase(_plan_key(step))
	var plan := clearing.plan
	_advance(clearing)
	for team in _teams(plan):
		if team != clearing and team.phase == Phase.HOLD and _clearings.get(team.key) == team:
			_advance(team)
	_check_plan(plan)


# --- Reparto (JUG-073, D258) --------------------------------------------------------------------

## El equipo coge la habitación libre más cercana; ya dentro, con varias a mano y gente para dos
## equipos de MIN_TEAM o más, se reparte: cada equipo a una de las más cercanas, con los que
## tiene más cerca de su entrada. Sin ninguna libre, cubre (HOLD).
func _advance(clearing: Clearing) -> void:
	var units := _alive(clearing)
	var options: Array[Step] = []
	if not units.is_empty():
		options = _options(clearing, units)
	if options.is_empty():
		_begin_hold(clearing)
		return
	# JUG-075 (D259): a la escalera, todos juntos (con la planta ya despejada, los demás equipos
	# cubren): suben de dos en dos y arriba se vuelven a repartir.
	if _is_stairs(options[0]):
		var merged := _merge(clearing.plan, clearing)
		var stairs := options[0]
		var up := stairs.building.room(stairs.room_id).level > stairs.building.room(stairs.from_room).level
		_dispatcher.notify(STAIRS_TEXT % [clearing.command_id, "suben" if up else "bajan",
			stairs.building.display_name_of(stairs.room_id)])
		_claim(merged, options[0])
		_begin_stack(merged)
		return
	var inside: Array[Step] = []
	for option in options:
		if option.from_room != Building.OUTSIDE and not _is_stairs(option):
			inside.append(option)
	var count := mini(inside.size(), floori(units.size() / float(MIN_TEAM)))
	if count <= 1:
		_claim(clearing, options[0])
		_begin_stack(clearing)
		return
	var picks := inside.slice(0, count)
	var team_of := _split_units(units, picks)
	var teams: Array[Clearing] = [clearing]
	for i in range(1, picks.size()):
		var ids: Array[String] = []
		for k in units.size():
			if team_of[k] == i:
				ids.append(units[k].entity_id)
		teams.append(_fork(clearing, ids))
	var parts: Array[String] = []
	for i in picks.size():
		var names: Array[String] = []
		for k in units.size():
			if team_of[k] == i:
				names.append(units[k].entity_id)
		parts.append("%s a %s" % [", ".join(names), picks[i].building.display_name_of(picks[i].room_id)])
	_dispatcher.notify(SPLIT_TEXT % [clearing.command_id, "; ".join(parts)])
	for i in picks.size():
		_claim(teams[i], picks[i])
		_begin_stack(teams[i])


## Habitaciones del plan que el equipo (`units`) puede ir a despejar ya, cada una con su entrada,
## de la más cercana a la más lejana (a igualdad, en el orden del plan).
func _options(clearing: Clearing, units: Array[Soldier]) -> Array[Step]:
	var plan := clearing.plan
	var rooms := {}
	for step in plan.steps:
		rooms[_plan_key(step)] = true
	var options: Array[Step] = []
	var lengths: Array[float] = []
	for i in plan.steps.size():
		var step := plan.steps[i]
		var key := _plan_key(step)
		if plan.done.has(key) or plan.claimed.has(key) or plan.failed.has(key) or not _reachable(plan, rooms, i):
			continue
		var entry := _best_entry(plan, step, units)
		var length := _team_length(units, entry)
		var at := options.size()
		for k in options.size():
			if length < lengths[k]:
				at = k
				break
		options.insert(at, entry)
		lengths.insert(at, length)
	return options


## La habitación `index` del plan ya se puede despejar: se entra desde una despejada o desde una
## que no hay que despejar (en la que empezaron, o despejada hace poco); desde fuera, solo cuando
## las anteriores del plan ya están (no se rodea la casa para entrar por otra puerta).
static func _reachable(plan: Plan, rooms: Dictionary, index: int) -> bool:
	var step := plan.steps[index]
	if step.from_room == Building.OUTSIDE:
		for k in index:
			var key := _plan_key(plan.steps[k])
			if not plan.done.has(key) and not plan.failed.has(key):
				return false
		return true
	var from_key := _room_plan_key(step.building, step.from_room)
	if not plan.done.has(from_key) and rooms.has(from_key):
		return false
	# JUG-075 (D259): por la escalera, solo con la planta de la que se sale acabada.
	if _is_stairs(step):
		var level := step.building.room(step.from_room).level
		for other in plan.steps:
			var key := _plan_key(other)
			if other.building == step.building and step.building.room(other.room_id).level == level and not other.annex \
					and not plan.done.has(key) and not plan.failed.has(key):
				return false
	return true


## La entrada a la habitación de `step` más corta para `units`: la del plan u otra desde una
## habitación ya despejada (sin escalera ni puertas al exterior).
func _best_entry(plan: Plan, step: Step, units: Array[Soldier]) -> Step:
	var best := step
	var best_length := _team_length(units, step)
	for portal_id in step.building.portals_of(step.room_id):
		if portal_id == step.portal_id or step.building.portal(portal_id).kind == Building.PortalKind.STAIRS:
			continue
		var beyond := step.building.other_side(portal_id, step.room_id)
		if beyond == Building.OUTSIDE or not plan.done.has(_room_plan_key(step.building, beyond)):
			continue
		var other := Step.new()
		other.building = step.building
		other.portal_id = portal_id
		other.room_id = step.room_id
		other.from_room = beyond
		other.annex = step.annex
		var length := _team_length(units, other)
		if length < best_length:
			best = other
			best_length = length
	return best


## Lo que anda hasta la entrada de `step` el más cercano de `units` (por el navmesh).
func _team_length(units: Array[Soldier], step: Step) -> float:
	var best := INF
	for unit in units:
		best = minf(best, _approach_length(unit, step))
	return best


func _approach_length(unit: Soldier, step: Step) -> float:
	var point := _mouth(step) - _inward(step) * APPROACH_OFFSET
	point = NavigationServer3D.map_get_closest_point(_map, point)
	var length := _path_length(unit.global_position, point)
	return length if is_finite(length) else GroundMath.reach_distance(unit.global_position, point) * 3.0


## A qué equipo va cada uno de `units` (índice de `picks`): MIN_TEAM a cada uno y el resto a las
## habitaciones con más puntos de dominio libres; cada vez, la pareja (soldado, equipo con hueco)
## con la entrada más cerca.
func _split_units(units: Array[Soldier], picks: Array[Step]) -> Array[int]:
	var quotas: Array[int] = []
	var capacity: Array[int] = []
	for step in picks:
		quotas.append(MIN_TEAM)
		capacity.append(dominion_points(step.building, step.portal_id, step.room_id, 1.0).size())
	for _extra in units.size() - MIN_TEAM * picks.size():
		var best := 0
		for i in picks.size():
			if capacity[i] - quotas[i] > capacity[best] - quotas[best]:
				best = i
		quotas[best] += 1
	var lengths: Array[float] = []
	for unit in units:
		for step in picks:
			lengths.append(_approach_length(unit, step))
	var team_of: Array[int] = []
	team_of.resize(units.size())
	team_of.fill(-1)
	var sizes: Array[int] = []
	sizes.resize(picks.size())
	sizes.fill(0)
	for _round in units.size():
		var best_unit := -1
		var best_team := -1
		for k in units.size():
			if team_of[k] >= 0:
				continue
			for i in picks.size():
				if sizes[i] >= quotas[i]:
					continue
				if best_unit < 0 or lengths[k * picks.size() + i] < lengths[best_unit * picks.size() + best_team]:
					best_unit = k
					best_team = i
		team_of[best_unit] = best_team
		sizes[best_team] += 1
	return team_of


## Un equipo nuevo de la orden de `clearing` con `ids` (que salen de `clearing`).
func _fork(clearing: Clearing, ids: Array[String]) -> Clearing:
	var team := Clearing.new()
	team.command_id = clearing.command_id
	team.faction_id = clearing.faction_id
	team.mode = clearing.mode
	team.secure = clearing.secure
	team.kind = clearing.kind
	team.parameters = clearing.parameters
	team.target = clearing.target
	team.plan = clearing.plan
	team.steps = clearing.steps
	team.step_index = clearing.step_index
	team.active = clearing.active
	clearing.plan.forks += 1
	team.key = "%s#%d" % [clearing.command_id, clearing.plan.forks]
	for entity_id in ids:
		clearing.members.erase(entity_id)
		team.members.append(entity_id)
		team.rest[entity_id] = clearing.rest.get(entity_id, Vector3.INF)
	team.members.sort()
	_clearings[team.key] = team
	return team


func _claim(clearing: Clearing, step: Step) -> void:
	if clearing.active != null and clearing.plan.claimed.get(_plan_key(clearing.active), "") == clearing.key:
		clearing.plan.claimed.erase(_plan_key(clearing.active))
	clearing.active = step
	clearing.plan.claimed[_plan_key(step)] = clearing.key


func _begin_hold(clearing: Clearing) -> void:
	clearing.phase = Phase.HOLD
	clearing.phase_tick = _clock.tick


## Sin habitación libre, el equipo cubre desde donde está (hacia donde miraba al terminar su
## barrido) hasta que se libere una o se acabe el edificio.
func _step_hold(clearing: Clearing) -> void:
	for unit in _alive(clearing):
		if unit.locomotion.is_moving or unit.locomotion.is_braking():
			continue
		# JUG-078 (D265): cubriendo, tampoco en lo alto ni en la salida de una escalera.
		var building := clearing.current().building if clearing.current() != null else null
		if building != null and (_on_upper_steps(building, unit.global_position) or blocks_stairs_exit(building, unit.global_position, true)):
			var spot := off_stairs_spot(building, unit)
			if spot.is_finite():
				_send(clearing, unit, spot, true)
				continue
		_hold_aim(unit)
		var rest: Vector3 = clearing.rest.get(unit.entity_id, Vector3.INF)
		if rest.is_finite():
			_turn_to(unit, rest)


## Con todos los equipos de la orden cubriendo (ya nada libre para ellos), se juntan en el primero
## y dan la orden original.
func _check_plan(plan: Plan) -> void:
	var teams := _teams(plan)
	if teams.is_empty():
		return
	for team in teams:
		if team.phase != Phase.HOLD:
			return
	var primary := teams[0]
	for team in teams:
		if team.key == team.command_id:
			primary = team
	_begin_final(_merge(plan, primary))


## Junta en `into` a todos los equipos del plan (el apoyo exterior vuelve con ellos) y lo devuelve.
func _merge(plan: Plan, into: Clearing) -> Clearing:
	for team in _teams(plan):
		_support.rejoin(team)
		if team == into:
			continue
		for entity_id in team.members:
			if not into.members.has(entity_id):
				into.members.append(entity_id)
			if team.rest.has(entity_id):
				into.rest[entity_id] = team.rest[entity_id]
		if team.active != null and plan.claimed.get(_plan_key(team.active), "") == team.key:
			plan.claimed.erase(_plan_key(team.active))
		team.members.clear()
		_clearings.erase(team.key)
	into.members.sort()
	return into


# --- Destino ----------------------------------------------------------------------------------

## La orden original, ya dentro: los puestos de las aberturas (OCCUPY; quien no recibe puesto
## se agrupa, como en CommandInput) o, con un MOVE, agruparse dentro fuera de la vista de los
## huecos (D221): la formación de campo abierto no cabe en una habitación.
func _begin_final(clearing: Clearing) -> void:
	clearing.phase = Phase.FINAL
	clearing.phase_tick = _clock.tick
	var ids: Array[String] = []
	for unit in _alive(clearing):
		ids.append(unit.entity_id)
	if ids.is_empty():
		_drop(clearing)
		return
	var parameters := clearing.parameters.duplicate()
	var kind := clearing.kind
	if _secures(clearing):
		kind = Command.Kind.OCCUPY_COVER_LINE
		parameters = {Command.DEFEND_PARAMETER: true}
	elif kind == Command.Kind.MOVE:
		parameters[Command.GATHER_PARAMETER] = true
	var result := _submit(clearing, kind, ids, parameters)
	_note_final(clearing, result)
	if kind == Command.Kind.OCCUPY_COVER_LINE and not result.rejected_actor_ids.is_empty():
		var rest := _submit(clearing, Command.Kind.MOVE, result.rejected_actor_ids.duplicate(), {Command.GATHER_PARAMETER: true})
		_note_final(clearing, rest)
	for entity_id in ids:
		if not clearing.final_orders.has(entity_id):
			_finish(clearing, entity_id, OrderOutcome.Kind.BLOCKED)


## JUG-078 (D265): el usuario: «quiero que sea autonomo [...] que se aseguren y se resguarden, que lo
## hagan por si mismo cuando les indico que entren a la casa con el menu». Despejada toda la casa
## desde su menú («Entrada táctica» o «agresiva»), la orden final es defenderla (OCCUPY_COVER_LINE
## con DEFEND_PARAMETER, como «Defender la casa»): cada uno a vigilar una entrada a la calle, una
## ventana o la escalera. Quien no recibe sitio se agrupa dentro, como siempre.
func _secures(clearing: Clearing) -> bool:
	if not clearing.secure or clearing.current() == null:
		return false
	return clearing.current().building.contains(clearing.target)


func _note_final(clearing: Clearing, result: CommandResult) -> void:
	for entity_id in result.accepted_actor_ids:
		clearing.final_orders[entity_id] = result.command_id
		clearing.final_targets[entity_id] = result.destination_by_actor.get(entity_id, clearing.target)


func _step_final(clearing: Clearing) -> void:
	for entity_id in clearing.members.duplicate():
		if _dispatcher.current_order(entity_id) == clearing.final_orders.get(entity_id, ""):
			continue
		var unit := _registry.get_entity(entity_id) as Soldier
		var target: Vector3 = clearing.final_targets.get(entity_id, clearing.target)
		var arrived := unit != null and unit.is_capable() and not unit.locomotion.is_moving \
			and GroundMath.reach_distance(unit.global_position, target) <= ARRIVED_DISTANCE
		if arrived:
			_face_nearest_opening(clearing, unit)
		_finish(clearing, entity_id, OrderOutcome.Kind.ARRIVED if arrived else OrderOutcome.Kind.BLOCKED)


## JUG-043: ya en su sitio final, mira hacia la abertura más cercana de su habitación (por donde
## puede venir alguien), si tiene línea hasta ella.
func _face_nearest_opening(clearing: Clearing, unit: Soldier) -> void:
	if unit.fire_control.is_busy() or clearing.current() == null:
		return
	var building := clearing.current().building
	var room_id := building.room_at(unit.global_position)
	if room_id == Building.OUTSIDE:
		return
	var best := Vector3.INF
	for portal_id in building.portals_of(room_id):
		var center := building.portal_center(portal_id)
		if not best.is_finite() or GroundMath.flat_distance(unit.global_position, center) \
				< GroundMath.flat_distance(unit.global_position, best):
			best = center
	if best.is_finite():
		unit.face(best - unit.global_position)


# --- Órdenes y bajas --------------------------------------------------------------------------

func _send(clearing: Clearing, unit: Soldier, spot: Vector3, tactical: bool) -> void:
	var parameters := {Command.GAIT_PARAMETER: Command.GAIT_TACTICAL} if tactical else {}
	_submit(clearing, Command.Kind.MOVE, [unit.entity_id] as Array[String], parameters, spot)


func _submit(clearing: Clearing, kind: Command.Kind, ids: Array[String], parameters: Dictionary,
		target: Vector3 = Vector3.INF) -> CommandResult:
	var command := _dispatcher.create_command(kind, Command.SQUAD_ISSUER_ID, clearing.faction_id, ids,
		target if target.is_finite() else clearing.target)
	command.parameters = parameters.duplicate()
	return _dispatcher.submit(command)


func _on_command_resolved(result: CommandResult) -> void:
	if result.issuer_id == Command.AUTONOMOUS_ISSUER_ID or result.issuer_id == Command.SQUAD_ISSUER_ID:
		return
	if result.kind == Command.Kind.keys()[Command.Kind.SET_FIRE_STANCE]:
		return
	var outcome := OrderOutcome.Kind.CANCELLED if result.kind == Command.Kind.keys()[Command.Kind.STOP] \
		else OrderOutcome.Kind.SUPERSEDED
	for actor_id in result.accepted_actor_ids:
		var command_id := clearing_of(actor_id)
		if not command_id.is_empty() and command_id != result.command_id:
			_remove(actor_id, outcome)


func _on_down(entity_id: String) -> void:
	var clearing := _team_of(entity_id)
	if clearing == null:
		return
	var command_id := clearing.command_id
	var unit := _registry.get_entity(entity_id) as Soldier
	var halted := false
	if clearing.phase == Phase.ENTER and unit != null:
		var step := clearing.current()
		# JUG-080 (D267): en la escalera no se paran donde están: reaccionan (`_react_on_stairs`).
		if _is_stairs(step):
			clearing.stairs_contact = true
		else:
			halted = GroundMath.flat_distance(unit.global_position, step.building.portal_center(step.portal_id)) \
				<= THRESHOLD_DOWN_DISTANCE
	_finish(clearing, entity_id, OrderOutcome.Kind.ACTOR_DOWN)
	if halted and _clearings.get(clearing.key) == clearing:
		var step := clearing.current()
		# JUG-073: los otros equipos no la intentan.
		clearing.plan.failed[_plan_key(step)] = true
		_dispatcher.notify(HALTED_TEXT % [command_id, step.building.display_name_of(step.room_id)])
		var outside: Array[String] = []
		for member_id in clearing.members:
			var member := _registry.get_entity(member_id) as Soldier
			if member != null and step.building.room_at(member.global_position) != step.room_id:
				outside.append(member_id)
		if not outside.is_empty():
			_submit(clearing, Command.Kind.STOP, outside, {})
		_finish_all(clearing, OrderOutcome.Kind.BLOCKED)


func _remove(entity_id: String, outcome: OrderOutcome.Kind) -> void:
	var team := _team_of(entity_id)
	if team != null:
		_finish(team, entity_id, outcome)


func _finish(clearing: Clearing, entity_id: String, outcome: OrderOutcome.Kind) -> void:
	_release_heading(_registry.get_entity(entity_id) as Soldier)
	var leaving := _registry.get_entity(entity_id) as Soldier
	if leaving != null:
		leaving.throw_hand = Vector3.INF
	clearing.members.erase(entity_id)
	clearing.supporters.erase(entity_id)
	member_finished.emit(clearing.command_id, entity_id, outcome)
	if clearing.members.is_empty():
		_retire(clearing)


## JUG-073 (D258): el equipo se queda sin nadie: suelta su habitación (sin despejar) y los demás
## equipos de la orden siguen (o, si ya no queda nada para ellos, dan la orden original).
func _retire(clearing: Clearing) -> void:
	if _clearings.get(clearing.key) != clearing:
		return
	_clearings.erase(clearing.key)
	if clearing.active != null and clearing.plan.claimed.get(_plan_key(clearing.active), "") == clearing.key:
		clearing.plan.claimed.erase(_plan_key(clearing.active))
	if clearing.phase == Phase.FINAL:
		return
	for team in _teams(clearing.plan):
		if team.phase == Phase.HOLD and _clearings.get(team.key) == team:
			_advance(team)
	_check_plan(clearing.plan)


func _finish_all(clearing: Clearing, outcome: OrderOutcome.Kind) -> void:
	for entity_id in clearing.members.duplicate():
		_finish(clearing, entity_id, outcome)


func _drop(clearing: Clearing) -> void:
	_finish_all(clearing, OrderOutcome.Kind.BLOCKED)
	_retire(clearing)


## El equipo de entrada (JUG-061: sin el apoyo exterior).
func _alive(clearing: Clearing) -> Array[Soldier]:
	var units: Array[Soldier] = []
	for entity_id in clearing.members:
		var unit := _registry.get_entity(entity_id) as Soldier
		if unit != null and unit.is_capable() and not clearing.supporters.has(entity_id):
			units.append(unit)
	return units


## JUG-061: el apoyo exterior.
func _alive_supporters(clearing: Clearing) -> Array[Soldier]:
	var units: Array[Soldier] = []
	for entity_id in clearing.supporters:
		var unit := _registry.get_entity(entity_id) as Soldier
		if unit != null and unit.is_capable():
			units.append(unit)
	return units


static func _inward(step: Step) -> Vector3:
	var portal := step.building.portal(step.portal_id)
	var local := portal.normal if portal.sides[1] == step.room_id else -portal.normal
	return (step.building.global_basis * local).normalized()
