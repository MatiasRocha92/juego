class_name MapEditor
extends Node3D

## WB-1 (JUG-094, D283): creador de mapas dentro del juego (doc 18). Primera versión:
## - terreno: pinceles Subir, Bajar, Alisar y Aplanar (TerrainBrush) con radio y fuerza; clic
##   izquierdo y arrastrar. Aplanar lleva todo a la altura de donde empezó el trazo;
## - apariciones: un clic pone un escuadrón azul (A) o rojo (B) mirando al centro del mapa; «Borrar
##   aparición» quita la más cercana al clic;
## - Deshacer / Rehacer (Ctrl+Z / Ctrl+Y) de cada trazo y aparición (MapEditHistory);
## - Nuevo (con tamaño), Guardar y Cargar (user://maps, MapData);
## - Probar: valida, guarda y abre la partida en el mapa (MapLab). «◀ Editor» vuelve aquí.
## - WB-2 (JUG-095, D284): objetos (MapObjectCatalog). «Colocar objeto» pone el elegido en la
##   paleta (vista previa transparente; R / Mayús+R lo gira 15°). «Seleccionar» elige uno con un
##   clic, lo mueve arrastrando, R lo gira y Supr lo borra. Todo se deshace. Se asientan en el
##   terreno y se reasientan al pintarlo.
## - WB-3 (JUG-096, D285): casas (HouseGenerator por semilla). Con una casa elegida se cambian la
##   textura de todas sus paredes y la del suelo; «0 · Pintar pared» pone la textura elegida en la
##   pared bajo el ratón (una pared = un lado de una planta). «Aplanar bajo la casa» deja el
##   terreno a nivel bajo ella. Las texturas salen de assets/terrain (TextureLibrary).
## - WB-4 (JUG-097, D286): «P · Pintar suelo» pinta la textura elegida (pasto, barro, tierra,
##   asfalto…) con el radio y la fuerza del pincel. Hasta MapData.MAX_GROUND_LAYERS texturas por
##   mapa; la primera vez se pone de base la primera de pasto que haya.
## - WB-4 (JUG-098, D287): «V · Pasto alto» lo pinta y «B · Quitar pasto» lo borra, con el pincel.
## Cámara: la táctica de la partida (WASD, Q/E, rueda y rueda apretada).
## La escena no tiene más que este nodo: todo lo demás se crea en `_ready`.
## JUG-150 (D344): el HUD (MapEditorHud) se arma aparte y llama a estas operaciones; acá quedan la
## edición, las capas de edición por tipo de contenido (visibilidad y bloqueo, solo del editor) y la
## sesión que sobrevive a «Probar» (cámara, herramienta, selección y capas).

const PLAY_SCENE: String = "res://content/maps/play/map_play.tscn"
const BOOT_SCENE: String = "res://game/boot/boot.tscn"
## JUG-184: 512 y 1024 m con navegación por teselas, colisión por teselas y terreno armado en hilos.
const SIZES: Array[int] = [64, 128, 256, 512, 1024]
## JUG-184: alejamiento máximo de la cámara del creador por metro de lado del mapa (1024 m: 300 m).
## JUG-185: «Ver todo el mapa»: el mapa entero entra en la zona libre entre los paneles con este margen,
## mirando casi desde arriba (OVERVIEW_PITCH_DEG); es también el alejamiento máximo de la rueda.
const OVERVIEW_MARGIN: float = 1.08
const OVERVIEW_PITCH_DEG: float = 88.0
## Plano lejano de la cámara: como mínimo esto (lo de antes) y si no, lo que pide la distancia.
const VIEW_FAR_MIN: float = 1500.0
## Sombras del sol: alcance de 100 m (lo de siempre) que crece al alejar; de más lejos, sin sombras
## (desde arriba casi no se ven y dibujar todo el mapa en el mapa de sombras cuesta).
const SHADOW_OFF_DISTANCE: float = 350.0
const DEFAULT_SIZE: int = 128
const DEFAULT_RADIUS: float = 6.0
const DEFAULT_RAISE: float = 2.0
const DEFAULT_BLEND: float = 1.5
const SPAWN_PICK_RADIUS: float = 4.0
const FACTION_A: String = "A"
const FACTION_B: String = "B"
const FACTION_COLORS: Dictionary = {"A": Color(0.25, 0.45, 0.95), "B": Color(0.9, 0.25, 0.2)}
## Pendiente máxima (altura por metro) en una aparición (validador).
const MAX_SPAWN_SLOPE: float = 0.7
const ROTATE_STEP_DEG: float = 15.0
## Un soldado de una aparición a menos de esto de la huella de un objeto aparecería dentro.
const SPAWN_CLEARANCE: float = 0.4
const GHOST_ALPHA: float = 0.45
const DEFAULT_OBJECT: String = "sandbags"
## Desnivel máximo del terreno bajo una casa (m): más, y la puerta queda alta (validador).
const MAX_HOUSE_UNEVENNESS: float = 0.35
## JUG-102 (D291): el suelo de entrada no puede quedar más alto que esto sobre el terreno de alrededor
## (lo que salvan los escalones).
const MAX_HOUSE_EXPOSURE: float = HouseBuilder.MAX_STEP_DROP
## Ejes de altura y giro: pasos al arrastrar (Mayús: sin pasos).
const HEIGHT_SNAP: float = 0.05
const YAW_SNAP_DEG: float = 5.0
## Distancia en píxeles para agarrar un eje.
const GIZMO_PICK_PX: float = 14.0
const GIZMO_ARROW_LENGTH: float = 3.0
## «Aplanar bajo la casa» llega hasta esto más allá de su huella (m).
const FLATTEN_MARGIN: float = 1.5
const MAX_HOUSE_SEED: int = 99999
## Texto de la opción «sin textura» (color liso / la de todas las paredes).
const NO_TEXTURE_LABEL: String = "(colores de la casa)"
const HOUSE_STYLE_NAMES: Dictionary = {"ua": "Rural ucraniana", "lab": "Laboratorio (antigua)"}
## JUG-101: plantas (casas «ua») y estado de la próxima casa o de la elegida.
const HOUSE_FLOOR_NAMES: Array[String] = ["Una", "Dos"]
## JUG-172 (D369): tipos de casa rural de una planta.
const HOUSE_TYPE_NAMES: Dictionary = {"auto": "Según la semilla", "veranda": "Con veranda al costado", "khata": "Jata vieja",
	"square": "Cuadrada de ladrillo", "front_veranda": "Con veranda al frente", "l_shape": "En L con terraza"}
## JUG-111: sin «En ruinas» (la ruina se hace en el campo y se guarda con el mapa).
const HOUSE_DAMAGE_NAMES: Dictionary = {"": "Intacta", "damaged": "Dañada"}
## Valla que pone «Valla en línea» si la paleta no tiene una valla elegida.
const DEFAULT_FENCE: String = "fence_boards"
## Largo mínimo de una valla en línea (m).
const MIN_FENCE_LINE: float = 0.5
## JUG-175: orden de los tipos en la lista «Tipo» de los caminos.
const ROAD_KIND_ORDER: Array[String] = ["asphalt", "dirt", "trench"]
const WALL_DEFAULT_LABEL: String = "(la de todas)"

## JUG-151 (D346): ERASE_ITEMS (borra objetos, casas, apariciones y puntos de camino bajo el pincel),
## ERASE_GROUND (vuelve el suelo a la textura de base) y FILL (cubo: rellena suelo o pasto alto).
enum Tool { RAISE, LOWER, SMOOTH, FLATTEN, SPAWN_A, SPAWN_B, ERASE_SPAWN, PLACE_OBJECT, SELECT, PAINT_WALL, PAINT_GROUND, PAINT_GRASS, ERASE_GRASS,
	FENCE_LINE, ROAD_LINE, ERASE_ITEMS, ERASE_GROUND, FILL, MEASURE, PLACE_TEMPLATE, SCATTER, AUTO_PAINT, VIEWSHED, STAMP, PLOT, COVER }
const TOOL_NAMES: Array[String] = ["Subir", "Bajar", "Alisar", "Aplanar", "Aparición azul", "Aparición roja", "Borrar aparición",
	"Colocar objeto", "Seleccionar", "Pintar pared", "Pintar suelo", "Pasto alto", "Quitar pasto", "Valla en línea", "Camino",
	"Borrar cosas", "Borrar suelo", "Cubo", "Regla", "Plantilla", "Dispersar", "Auto", "Visión", "Sello", "Parcela", "Cobertura"]
const TOOL_KEYS: Array[String] = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "P", "V", "B", "L", "C", "X", "N", "F", "M", "T", "K", "U", "O", "H", "J", "Y"]
## JUG-152 (C-1, D348): MEASURE es la regla (MapRuler): clic pone puntos; doble clic, clic derecho o
## Enter termina; Retroceso quita el último; Esc borra la medida. No se guarda ni entra en deshacer.
## JUG-151: cubo. Modos: contiguo (desde el clic, lo parecido dentro de la tolerancia), todo el mapa
## (lo parecido en cualquier lado) y rectángulo (arrastrar). Rellena el suelo con una textura o el
## pasto alto con una densidad.
enum FillMode { CONTIGUOUS, ALL, RECT }
const FILL_GROUND: int = 0
const FILL_GRASS: int = 1
## JUG-145 (WB-6, D339): herramienta «Camino». Clic: punto; clic derecho, Enter o doble clic: terminar;
## Esc: cancelar; Retroceso: quitar el último punto; arrastrar un punto: moverlo (curva a medida);
## Ctrl+clic sobre un camino: punto nuevo para curvarlo; Mayús+clic: punto nuevo aunque haya otro cerca;
## Supr: borrar el camino bajo el ratón.
const ROAD_PICK_RADIUS: float = 1.5
const ROAD_WIDTHS: Dictionary = {"asphalt": 6.0, "dirt": 4.0, "trench": 1.8}
const MIN_ROAD_WIDTH: float = 2.5
const MAX_ROAD_WIDTH: float = 14.0
## JUG-147: aplanado del terreno bajo el camino: banquina que se funde con el terreno (m más allá del
## borde) y suavizado a lo largo (muestras de 1 m a cada lado, tres pasadas).
const ROAD_SHOULDER_M: float = 3.0
## JUG-148: banquina de ripio y pasto (m a cada lado) como mucho.
const MAX_ROAD_SHOULDER: float = 2.0
## JUG-149: cuneta: a cuántos m afuera de la banquina va el fondo, medio ancho y hondura (m).
const ROAD_DITCH_OFFSET: float = 0.9
const ROAD_DITCH_HALF: float = 1.0
const ROAD_DITCH_DEPTH: float = 0.3
const ROAD_FLATTEN_SMOOTH: int = 4
## JUG-162: cuánto sube o baja un nodo cada RePág/AvPág (con Mayús, ×4) y a qué distancia un punto nuevo o
## arrastrado se pega a un nodo de otro camino (si no, al eje del otro si cae encima).
const ROAD_ELEVATION_STEP: float = 0.5
const ROAD_SNAP_NODE: float = 3.0
const ROAD_SNAP_EDGE: float = 1.0
## Controles del camino que cambian la obra de tierra.
## JUG-163: cuadros de física sin cambios del terreno antes de rehacer su colisión.
const TERRAIN_COLLISION_DELAY: int = 6
const EARTH_CONTROLS: Array[String] = ["kind", "width", "shoulder", "graded", "elevation", "slope", "berm", "ditch", "bridge"]
## Categoría de la textura de base que se pone al pintar el suelo por primera vez.
const BASE_GROUND_CATEGORY: String = "grass"
## JUG-150/151 (D344, D345): las capas de edición están en el mapa (MapData.layers). No son las
## capas de mezcla de texturas del terreno (MapData.ground_layers, hasta MAX_GROUND_LAYERS).

## Mapa que abrir al entrar (lo deja MapLab al volver de probar).
static var pending_map: MapData = null
## JUG-150: cámara, herramienta, selección y página al ir a probar (se recuperan al volver al mismo mapa).
static var resume_state: Dictionary = {}
## JUG-151: el historial al ir a probar (vuelve si vuelve el mismo mapa).
static var resume_history: MapEditHistory = null
## JUG-151: lo copiado con «Copiar» en Capas (sirve entre mapas).
static var layer_clipboard: Dictionary = {}
## JUG-153: objetos copiados con Ctrl+C (to_dict con dx/dz desde el centro; sirve entre mapas).
static var object_clipboard: Array[Dictionary] = []
## JUG-153: caja de selección: arrastre mínimo (px) para que no sea un clic; Ctrl+D corre la copia.
const BOX_MIN_PX: float = 6.0
const DUPLICATE_OFFSET: Vector3 = Vector3(4, 0, 4)
## JUG-154 (C-3, D350): tamaños de la rejilla (m), radio de la rejilla dibujada (m) y tope de copias
## al repetir.
const SNAP_SIZES: Array[float] = [0.5, 1.0, 2.0, 4.0, 8.0]
const GRID_OVERLAY_M: float = 10.0
const MAX_REPEAT_COPIES: int = 600
## Paso de semilla entre copias con «Variar las casas».
const REPEAT_SEED_STEP: int = 7919
## JUG-155 (D351): margen con que dos huellas pueden tocarse sin contar como pisadas (m) y distancia
## más allá de la cual ni se mira (m).
const OVERLAP_MARGIN: float = 0.05
const OCCUPIED_SEARCH_M: float = 40.0
## JUG-156 (C-5, D353): pincel de dispersión: intentos por objeto a poner.
const SCATTER_TRIES: int = 8
## JUG-157 (C-6, D354): reglas del pintado automático del suelo.
## JUG-158 (D355): también por distancia a los caminos (el agua llega con el río, C-18).
enum AutoMode { SLOPE_ABOVE, SLOPE_BELOW, HEIGHT_ABOVE, HEIGHT_BELOW, ROAD_NEAR, ROAD_FAR }
const AUTO_MODE_NAMES: Array[String] = ["Pendiente mayor que", "Pendiente menor que", "Altura mayor que", "Altura menor que",
	"Cerca de un camino (a menos de)", "Lejos de los caminos (a más de)"]
const MAX_AUTO_RULES: int = 8
## Distancia «sin camino cerca» y ruido del borde irregular (fijo: el mismo mapa da el mismo borde).
const AUTO_FAR: float = 1.0e6
const AUTO_NOISE_SEED: int = 1009
const AUTO_NOISE_FREQUENCY: float = 0.07
## Rapidez del llenado: con fuerza 1, llena SCATTER_RATE veces la cantidad buscada por segundo.
const SCATTER_RATE: float = 3.0

var hud: MapEditorHud
## JUG-185: imagen de fondo para calcar y lo que hace el ratón en la página Calco ("": nada; "move":
## arrastrar mueve la imagen; "calibrate": cada clic marca un punto para calibrar la escala).
var backdrop: MapBackdrop
var backdrop_mode: String = ""
var _backdrop_drag := Vector3.INF
var _backdrop_drag_before: Dictionary = {}
## Vista de antes de «Ver todo el mapa» (vacío: no se usó).
var _overview_return: Dictionary = {}
var _sun: DirectionalLight3D
var _view_distance: float = -1.0
var _view_size := Vector2.ZERO
## JUG-151: capa de cosas elegida en Capas a la que va lo nuevo (vacío: automático, por tipo).
var item_layer_id: String = ""
## JUG-151: borrador de cosas: qué borra (objects, buildings, roads, spawns -> bool).
var erase_filter: Dictionary = {"objects": true, "buildings": true, "roads": true, "spawns": true, "grass": true}
## JUG-151: cubo.
var fill_mode: FillMode = FillMode.CONTIGUOUS
var fill_target: int = FILL_GROUND
var fill_texture: String = ""
## Tolerancia (0–1 de un peso de suelo o de la densidad) y densidad del pasto (0–1).
var fill_tolerance: float = 0.1
var fill_grass: float = 1.0
var _fill_start: Vector3 = Vector3.INF
var _rect_preview: MeshInstance3D
## JUG-152: regla (se ve solo con la herramienta Regla; la medida se conserva al cambiar de herramienta).
var ruler: MapRuler
## JUG-153: caja de selección (inicio en pantalla; INF: ninguna) y arrastre del grupo.
var _box_start: Vector2 = Vector2.INF
var _box_add: bool = false
var _group_dragging: bool = false
var _group_before: Dictionary = {}
var _group_start: Vector3 = Vector3.ZERO
var _group_origin: Dictionary = {}
var _group_rings: Node3D
## JUG-154: rejilla (al colocar, mover, pegar y trazar vallas).
var snap_enabled: bool = false
var snap_size: float = 1.0
var _grid_overlay: MeshInstance3D
var _grid_key: String = ""
## JUG-155 (D351): ejes de la rejilla, alinear y repartir: origen y giro (los del mapa: cero).
var snap_origin: Vector2 = Vector2.ZERO
var snap_yaw: float = 0.0
## JUG-155 (C-4, D352): plantilla elegida para poner.
var template_id_chosen: String = ""
var _template_data: Dictionary = {}
var _template_ghost: Node3D
var _template_ghost_key: String = ""
## JUG-156 (C-5, D353): pincel de dispersión (Mayús al empezar el trazo: saca).
var scatter_ids: Array[String] = ["tree"]
## Objetos cada 100 m², separación mínima entre bordes (m), giro al azar y variación de tamaño (±, 0–0,5).
var scatter_density: float = 2.0
var scatter_spacing: float = 1.0
var scatter_random_yaw: bool = true
var scatter_size_jitter: float = 0.15
var _scatter_rng := RandomNumberGenerator.new()
var _scatter_before: Dictionary = {}
var _scatter_changed: bool = false
var _scatter_erasing: bool = false
## JUG-157 (C-6, D354): reglas en orden (la última manda donde se pisan): prendida, textura, modo
## (AutoMode), valor (grados o metros) y suavidad del borde (misma unidad). JUG-158 (D355): borde
## irregular («rough», ± misma unidad) y pasto alto («grass», 0–1; −1 no lo toca). Se agregan, sacan y
## reordenan (hasta MAX_AUTO_RULES).
## JUG-159 (D356): es el mismo arreglo que `map.auto_rules` (se guarda con el mapa); al abrir un mapa
## sin reglas, las de fábrica (default_auto_rules).
var auto_rules: Array[Dictionary] = []:
	set(value):
		auto_rules = value
		if map != null:
			map.auto_rules = value
## No tocar lo pintado a mano (pincel de suelo, borrar suelo o cubo; MapData.ground_manual).
var auto_keep_painted: bool = false
var _auto_missing: String = ""
var _auto_roads := PackedFloat32Array()
## JUG-159: reglas preparadas sobre una copia de los datos (en el pincel, una por trazo).
var _auto_job: AutoPaintJob
## JUG-160 (C-7, D357): línea de visión (queda dibujada al cambiar de herramienta hasta «Quitar»).
var viewshed: MapViewshed
## JUG-166 (C-10): mapa de cobertura.
var cover_map: MapCoverMap
var _cover_wait: int = 0
## Pasos de física que faltan para recalcular la visión (0: nada pendiente). Se espera uno para que
## lo recién puesto ya esté en el espacio de física.
var _viewshed_wait: int = 0
## JUG-161 (C-8, D358): sello de relieve: forma (TerrainStamp.Shape), ancho × largo (m), alto o
## profundidad (m) y borde suave (0,05–1). El giro es el de «R» (place_yaw).
var stamp_shape: int = TerrainStamp.Shape.HILL
var stamp_size := Vector2(24, 24)
var stamp_height: float = 3.0
var stamp_soft: float = 0.5
var _stamp_preview: MeshInstance3D
var _stamp_label: Label3D
## Aviso de texturas de reglas que no existen (se dice al abrir el mapa).
var _auto_lost: String = ""
var _auto_brush_layers_before: int = 0
## Lo que tardó el último «Aplicar a todo el mapa» (ms).
var last_auto_ms: int = 0
var _erase_before: Dictionary = {}
var _erase_changed: bool = false
## JUG-162: caminos que nivelaban tocados por el borrador (para rehacer la tierra al soltar).
var _erase_earth: Array[MapData.Road] = []
## JUG-150: cambios desde que se abrió o guardó el mapa (indicador «Sin guardar»).
var _revision: int = 0
var _saved_revision: int = 0

var map: MapData
var terrain: MapTerrain
var history := MapEditHistory.new()
var tool: Tool = Tool.RAISE
var radius: float = DEFAULT_RADIUS
## Subir/Bajar: metros por segundo en el centro. Alisar/Aplanar: fracción por segundo.
var strength: float = DEFAULT_RAISE
var camera: TacticalCamera
## WB-2: objeto que pone «Colocar objeto» y su giro.
var object_definition_id: String = DEFAULT_OBJECT
var place_yaw: float = 0.0
## Objeto seleccionado (vacío: ninguno).
## JUG-153 (C-2, D349): todos los elegidos (el principal, `selected_id`, va último). Asignar
## `selected_id` deja elegido solo ese (como antes); el grupo se cambia con select_ids/toggle_selected.
var selected_ids: Array[String] = []
var _keeping_group: bool = false
var selected_id: String = "":
	set(value):
		selected_id = value
		if not _keeping_group:
			selected_ids = [] as Array[String]
			if not value.is_empty():
				selected_ids.append(value)
## WB-3: semilla de la próxima casa y texturas (IDs de TextureLibrary; vacío: color liso).
var house_seed: int = 1
## JUG-100: estilo de la próxima casa ("ua": rural ucraniana; "lab": la de los laboratorios).
var house_style: String = MapObjectBuilder.DEFAULT_HOUSE_STYLE
var house_floors: int = 1
## JUG-172: tipo de la próxima casa (las nuevas, según su semilla).
var house_type: String = "auto"
## JUG-173 (D372): variante del próximo objeto con modelo (-1: según su identificador).
var object_variant: int = -1
var _type_list: OptionButton
var house_damage: String = ""
## JUG-101: valla que traza «Valla en línea».
var fence_definition_id: String = DEFAULT_FENCE
var wall_texture: String = ""
var floor_texture: String = ""
## Textura que pone «Pintar pared» (vacío: la pared vuelve a la de todas).
var paint_texture: String = ""
## WB-4: textura que pone «Pintar suelo».
var ground_texture: String = ""
## JUG-145: tipo y ancho del camino que traza «Camino».
var road_kind: String = MapData.Road.KIND_ASPHALT
var road_width: float = 6.0
var roads: RoadNetwork
var _road_draft := PackedVector2Array()
var _road_drag_id: String = ""
var _road_drag_index: int = -1
var _road_drag_before: Dictionary = {}
var _road_markers: MultiMeshInstance3D
var _road_width_slider: HSlider
var _road_kind_list: OptionButton
## JUG-147: el camino aplana el terreno de abajo al terminarlo o moverlo.
var road_flatten: bool = true
## JUG-149: al aplanar, cava una cuneta a cada lado.
var road_ditch := true
var _road_ditch_check: CheckBox
var _road_flatten_check: CheckBox
## JUG-147: lo último que pidió el ratón (se aplica una vez por paso de física, no por evento).
var _road_pending_move := Vector3.INF
## JUG-148: texturas y banquina de los caminos nuevos (y del elegido, al cambiarlas).
var road_surface: String = ""
var road_shoulder: float = MapData.Road.DEFAULT_SHOULDER
var road_shoulder_texture: String = ""
## JUG-148: camino elegido (el último trazado o movido, o el del punto amarillo que se cliqueó): los
## controles de «Camino» lo cambian. Vacío: ninguno (los controles valen para el próximo).
var chosen_road_id: String = ""
var _road_surface_list: OptionButton
var _road_shoulder_slider: HSlider
var _road_shoulder_list: OptionButton
var _road_chosen_label: Label
var _road_pending_preview := Vector3.INF
## JUG-162 (D359): terraplén de los caminos nuevos (y del elegido al cambiarlo): altura de los nodos,
## talud (m horizontales por metro de alto) y corona de más a cada lado.
var road_elevation: float = 0.0
var road_bank_slope: float = MapData.Road.DEFAULT_BANK_SLOPE
var road_berm: float = 0.0
## JUG-176 (D389): hondura de las trincheras que se trazan (el ancho va en `road_width`: fondo + taludes).
var trench_depth: float = Trench.DEPTH
## JUG-319: tipo de la próxima trinchera (TrenchStyle.Kind).
var trench_style: int = TrenchStyle.Kind.HAND
var _trench_style_list: OptionButton
## JUG-320 (D634): con tablas y troncos desde el principio.
var trench_braced: bool = false
var _trench_braced_check: CheckBox
var _trench_width_slider: HSlider
var _trench_depth_slider: HSlider
## Nodo elegido del camino elegido (−1: ninguno; RePág/AvPág y «Altura» cambian todo el camino).
var chosen_road_point: int = -1
var _road_elevation_slider: HSlider
var _road_slope_slider: HSlider
var _road_berm_slider: HSlider
var _road_node_label: Label
## JUG-163: casilla «Puente» (el tramo del nodo elegido, o todo el camino).
var _road_bridge_check: CheckBox
## Caminos cambiados con un deslizador o RePág/AvPág: road_id -> el camino antes (to_dict). La tierra se
## rehace una vez por paso de física y se suma al paso del historial.
var _earth_queue: Dictionary = {}
var _earth_lines: MeshInstance3D
## JUG-163: caminos rehechos por la última tierra (para no rehacerlos otra vez).
var _roads_rebuilt: Dictionary = {}
var _earth_crown: MeshInstance3D
## JUG-325: la vista previa del terraplén se arma en otro hilo sobre `_earth_copy` (sin el camino `_earth_copy_without`).
var _earth_job := LatestJob.new()
var _earth_copy: MapData
var _earth_copy_without: String = ""
## Al hacer clic en el vacío con «Seleccionar»: dónde (por si cae en un camino).
var _box_hit := Vector3.INF

var _painting: bool = false
var _flatten_target: float = 0.0
var _cursor: MeshInstance3D
var _spawn_markers: Node3D
var _status: Label
var _clear_field_button: Button
var _name_edit: LineEdit
var _load_list: OptionButton
var _size_list: OptionButton
var _radius_slider: HSlider
var _strength_slider: HSlider
var _undo_button: Button
var _redo_button: Button
var _objects_root: Node3D
## JUG-186: firma con la que se construyó el nodo de cada objeto (ID -> int), si recorta el terreno o cambia
## trincheras (ID -> bool) y la casa que está sin techo por estar elegida.
var _object_sigs: Dictionary = {}
var _object_nodes: Dictionary = {}
var _object_terrain_kind: Dictionary = {}
var _roofless_id: String = ""
## JUG-186: nodos de objetos construidos desde que se abrió el creador (pruebas y mediciones).
var object_builds: int = 0
var _ghost: Node3D
var _ghost_key: String = ""
var _selection_ring: MeshInstance3D
var _dragging: bool = false
var _drag_before: Dictionary = {}
var _drag_offset: Vector3 = Vector3.ZERO
var _seed_box: SpinBox
var _wall_list: OptionButton
var _floor_list: OptionButton
var _paint_list: OptionButton
var _style_list: OptionButton
var _floors_list: OptionButton
var _damage_list: OptionButton
var _fence_start: Vector3 = Vector3.INF
var _fence_end: Vector3 = Vector3.INF
var _fence_preview: MeshInstance3D
var _ground_list: OptionButton
## JUG-102 (D291): ejes del edificio elegido: flecha de altura y anillo de giro.
enum GizmoMode { NONE, HEIGHT, YAW }
var _gizmo: Node3D
var _gizmo_arrow: Node3D
var _gizmo_ring: MeshInstance3D
var _gizmo_mode: GizmoMode = GizmoMode.NONE
var _gizmo_before: Dictionary = {}
var _gizmo_grab: float = 0.0
var _gizmo_start: float = 0.0
var _height_box: SpinBox
var _yaw_box: SpinBox
var _layers_label: Label
var _angle_slider: HSlider


func _ready() -> void:
	_build_scene()
	history.changed.connect(func() -> void: _revision += 1)
	_build_ui()
	history.changed.connect(_refresh_history_buttons)
	var resume := {}
	if pending_map != null:
		if str(resume_state.get("map_id", "")) == pending_map.map_id:
			resume = resume_state
		open_map(pending_map)
		# JUG-151: el mismo mapa (el mismo objeto) vuelve con su historial.
		if not resume.is_empty() and resume.get("map_ref") == pending_map and resume_history != null:
			history.adopt(resume_history)
			_saved_revision = _revision
		pending_map = null
	else:
		new_map(DEFAULT_SIZE)
	resume_state = {}
	resume_history = null
	select_tool(Tool.RAISE)
	if not resume.is_empty():
		restore_session(resume)


func _process(_delta: float) -> void:
	# JUG-150: escribiendo en un campo, WASD/Q/E no mueven la cámara.
	if camera != null:
		camera.set_process(not is_typing())
		_update_view_range()
	_show_earth_preview(_earth_job.collect())


## JUG-150: un campo de texto tiene el foco (los atajos del mapa no corren).
func is_typing() -> bool:
	var viewport := get_viewport()
	var focus := viewport.gui_get_focus_owner() if viewport != null else null
	return focus is LineEdit or focus is TextEdit


func is_dirty() -> bool:
	return _revision != _saved_revision


func _mark_dirty() -> void:
	_revision += 1
	if hud != null:
		hud.refresh_header()


## JUG-150: lo que se recupera al volver de probar.
func capture_session() -> Dictionary:
	return {"map_id": map.map_id, "camera_position": camera.position, "camera_yaw": camera.rotation.y, "camera_tilt": camera.tilt_degrees,
		"camera_distance": camera.distance, "overview_return": _overview_return.duplicate(), "tool": tool, "selected_id": selected_id, "item_layer": item_layer_id,
		"definition": object_definition_id, "page": hud.page if hud != null else ""}


func restore_session(state: Dictionary) -> void:
	camera.position = state.get("camera_position", camera.position)
	camera.rotation.y = float(state.get("camera_yaw", camera.rotation.y))
	camera.tilt_degrees = float(state.get("camera_tilt", 0.0))
	camera.distance = minf(float(state.get("camera_distance", camera.distance)), camera.max_distance)
	_overview_return = state.get("overview_return", {})
	choose_item_layer(str(state.get("item_layer", "")))
	select_object_definition(str(state.get("definition", object_definition_id)))
	select_tool(int(state.get("tool", tool)) as Tool)
	selected_id = str(state.get("selected_id", ""))
	if map.find_object(selected_id) == null:
		selected_id = ""
	_apply_layer_visibility()
	_refresh_selection()
	if hud != null:
		hud.restore_page(str(state.get("page", "")))
		hud.refresh_layers()


# --- Capas de edición (JUG-150, JUG-151) -----------------------------------------------------------

## Capa en la que escribe la herramienta `which`: la de campo (terreno, suelo, pasto) o la capa de
## cosas de destino (vacío: ninguna, como Seleccionar sin nada elegido o el borrador de cosas).
func layer_for_tool(which: Tool = tool) -> String:
	match which:
		Tool.RAISE, Tool.LOWER, Tool.SMOOTH, Tool.FLATTEN, Tool.STAMP:
			return _field_id(MapData.Layer.KIND_TERRAIN)
		Tool.PAINT_GROUND, Tool.ERASE_GROUND, Tool.AUTO_PAINT:
			return _field_id(MapData.Layer.KIND_GROUND)
		Tool.PAINT_GRASS, Tool.ERASE_GRASS:
			return _field_id(MapData.Layer.KIND_GRASS)
		Tool.FILL:
			return _field_id(MapData.Layer.KIND_GRASS if fill_target == FILL_GRASS else MapData.Layer.KIND_GROUND)
		Tool.SPAWN_A, Tool.SPAWN_B:
			return target_layer("spawns")
		Tool.PLACE_OBJECT:
			var definition := MapObjectCatalog.get_definition(object_definition_id)
			return target_layer("buildings" if definition != null and MapObjectBuilder.is_building_kind(definition.kind) else "objects")
		Tool.FENCE_LINE, Tool.PLACE_TEMPLATE, Tool.SCATTER:
			return target_layer("objects")
		Tool.PLOT:
			return target_layer("buildings")
		Tool.PAINT_WALL:
			return target_layer("buildings")
		Tool.ROAD_LINE:
			return target_layer("roads")
		Tool.SELECT:
			var item := selected_object()
			return layer_of_object(item) if item != null else item_layer_id
	return ""


func _field_id(kind: String) -> String:
	var layer := map.field_layer(kind) if map != null else null
	return layer.layer_id if layer != null else ""


## Capa a la que va lo nuevo de tipo `item_kind`: la elegida en Capas o, en automático, la de su tipo.
func target_layer(item_kind: String) -> String:
	if map == null:
		return ""
	var chosen := map.find_layer(item_layer_id) if not item_layer_id.is_empty() else null
	if chosen != null and chosen.kind == MapData.Layer.KIND_ITEMS:
		return chosen.layer_id
	var fallback := map.default_layer(item_kind)
	return fallback.layer_id if fallback != null else ""


## Elige la capa de cosas a la que va lo nuevo (vacío: automático, cada cosa a la de su tipo).
func choose_item_layer(layer_id: String) -> void:
	var layer := map.find_layer(layer_id) if not layer_id.is_empty() else null
	item_layer_id = layer.layer_id if layer != null and layer.kind == MapData.Layer.KIND_ITEMS else ""
	if hud != null:
		hud.refresh_layers()


func layer_of_object(item: MapData.MapObject) -> String:
	return map.layer_of_object(item)


## ¿`item_layer` (y lo que tiene) se edita: no está bloqueada ni oculta?
func can_edit_layer(layer: String) -> bool:
	return not is_layer_locked(layer) and is_layer_visible(layer)


## Bloqueada ella o algún grupo de arriba.
func is_layer_locked(layer: String) -> bool:
	if map == null or layer.is_empty():
		return false
	return map.layer_chain(layer).any(func(l: MapData.Layer) -> bool: return l.locked)


## Visible ella y todos sus grupos de arriba.
func is_layer_visible(layer: String) -> bool:
	if map == null or layer.is_empty():
		return true
	return not map.layer_chain(layer).any(func(l: MapData.Layer) -> bool: return l.hidden)


## ¿Se puede ocultar? El terreno y el suelo no (hacen falta para editar).
func can_hide_layer(layer_id: String) -> bool:
	var layer := map.find_layer(layer_id) if map != null else null
	return layer != null and layer.kind != MapData.Layer.KIND_TERRAIN and layer.kind != MapData.Layer.KIND_GROUND


## `id`: una capa o un grupo. Se guarda con el mapa; no entra en deshacer.
func set_layer_locked(id: String, locked: bool) -> void:
	var layer := map.find_layer(id)
	if layer == null or layer.locked == locked:
		return
	layer.locked = locked
	_mark_dirty()
	if hud != null:
		hud.refresh_layers()


func set_layer_hidden(id: String, hidden: bool) -> void:
	var layer := map.find_layer(id)
	if layer == null or layer.hidden == hidden or (hidden and not can_hide_layer(id)):
		return
	layer.hidden = hidden
	_mark_dirty()
	_apply_layer_visibility()
	if hud != null:
		hud.refresh_layers()


func show_all_layers() -> void:
	for layer in map.layers:
		layer.hidden = false
	_mark_dirty()
	_apply_layer_visibility()
	if hud != null:
		hud.refresh_layers()


## Muestra solo `layer_id` (con sus grupos) y las que no se pueden ocultar; otra vez sobre la misma,
## muestra todo.
func isolate_layer(layer_id: String) -> void:
	var keep: Array[String] = []
	for layer in map.layer_chain(layer_id):
		keep.append(layer.layer_id)
	if keep.is_empty():
		return
	var isolated := true
	for layer in map.layers:
		if not layer.is_group() and not keep.has(layer.layer_id) and can_hide_layer(layer.layer_id) and is_layer_visible(layer.layer_id):
			isolated = false
	for layer in map.layers:
		layer.hidden = false
	if not isolated:
		for layer in map.layers:
			if not layer.is_group() and not keep.has(layer.layer_id) and can_hide_layer(layer.layer_id):
				layer.hidden = true
	_mark_dirty()
	_apply_layer_visibility()
	if hud != null:
		hud.refresh_layers()


## Cuántas cosas tiene la capa (-1: es de campo o un grupo).
func layer_count(layer_id: String) -> int:
	var layer := map.find_layer(layer_id) if map != null else null
	if layer == null:
		return -1
	if layer.kind == MapData.Layer.KIND_GROUND:
		return map.ground_layers.size()
	if layer.kind != MapData.Layer.KIND_ITEMS:
		return -1
	var total := 0
	for item in map.objects:
		if map.layer_of_object(item) == layer_id:
			total += 1
	for road in map.roads:
		if map.layer_of_road(road) == layer_id:
			total += 1
	for spawn in map.spawns:
		if map.layer_of_spawn(spawn) == layer_id:
			total += 1
	return total


## JUG-186: lo de layer_count para todas las capas de cosas en una pasada (capa -> cuántas cosas). El panel
## de capas lo pide una vez por refresco (antes recorría todos los objetos una vez por fila: 17 ms con 1000).
func layer_counts() -> Dictionary:
	var counts := {}
	if map == null:
		return counts
	var resolved := {}
	for item in map.objects:
		var key := item.layer_id + "|" + item.definition_id
		if not resolved.has(key):
			resolved[key] = map.layer_of_object(item)
		counts[resolved[key]] = int(counts.get(resolved[key], 0)) + 1
	for road in map.roads:
		var layer := map.layer_of_road(road)
		counts[layer] = int(counts.get(layer, 0)) + 1
	for spawn in map.spawns:
		var layer := map.layer_of_spawn(spawn)
		counts[layer] = int(counts.get(layer, 0)) + 1
	return counts


## Capa o grupo nuevo (`group`) dentro de `parent_id` (vacío: arriba de todo), al final. Con deshacer.
func add_layer(layer_name: String, parent_id: String = "", group: bool = false) -> String:
	var parent := map.find_layer(parent_id) if not parent_id.is_empty() else null
	if parent != null and not parent.is_group():
		parent_id = parent.parent_id
	var before := map.capture_sections()
	var layer := MapData.Layer.make(map.new_id("grupo" if group else "capa"), layer_name.strip_edges(),
		MapData.Layer.KIND_GROUP if group else MapData.Layer.KIND_ITEMS, parent_id)
	if layer.name.is_empty():
		layer.name = "Grupo nuevo" if group else "Capa nueva"
	map.layers.append(layer)
	_record_layers("Nuevo grupo" if group else "Nueva capa", before)
	return layer.layer_id


func rename_layer(layer_id: String, layer_name: String) -> bool:
	var layer := map.find_layer(layer_id)
	if layer == null or layer_name.strip_edges().is_empty() or layer.name == layer_name.strip_edges():
		return false
	var before := map.capture_sections()
	layer.name = layer_name.strip_edges()
	_record_layers("Renombrar capa", before)
	return true


## Mete `layer_id` en el grupo `parent_id` (vacío: arriba de todo), al final. No dentro de sí mismo.
func move_layer_to_group(layer_id: String, parent_id: String) -> bool:
	var layer := map.find_layer(layer_id)
	var parent := map.find_layer(parent_id) if not parent_id.is_empty() else null
	if layer == null or layer.parent_id == parent_id or (not parent_id.is_empty() and (parent == null or not parent.is_group())):
		return false
	if parent != null and map.layer_chain(parent_id).has(layer):
		return false
	var before := map.capture_sections()
	map.layers.erase(layer)
	layer.parent_id = parent_id
	map.layers.append(layer)
	_record_layers("Mover capa", before)
	return true


## Sube (-1) o baja (+1) `layer_id` entre las de su mismo grupo.
func shift_layer(layer_id: String, direction: int) -> bool:
	var layer := map.find_layer(layer_id)
	if layer == null:
		return false
	var siblings := map.layer_children(layer.parent_id)
	var at := siblings.find(layer)
	var other_at := at + signi(direction)
	if other_at < 0 or other_at >= siblings.size():
		return false
	var before := map.capture_sections()
	var a := map.layers.find(layer)
	var b := map.layers.find(siblings[other_at])
	map.layers[a] = siblings[other_at]
	map.layers[b] = layer
	_record_layers("Ordenar capas", before)
	return true


## ¿Se puede borrar? No las de campo ni las de destino por defecto.
func can_delete_layer(layer_id: String) -> bool:
	var layer := map.find_layer(layer_id) if map != null else null
	return layer != null and not layer.is_field() and layer.default_for.is_empty()


## Borra la capa o el grupo. Grupo: sus capas pasan al grupo de arriba. Capa: lo que tiene se borra
## (`with_content`) o pasa a la capa de su tipo. Con deshacer.
func delete_layer(layer_id: String, with_content: bool) -> bool:
	if not can_delete_layer(layer_id) or _blocked(layer_id):
		return false
	var layer := map.find_layer(layer_id)
	var before := map.capture_sections()
	var removed_roads: Array[MapData.Road] = []
	for child in map.layer_children(layer_id):
		child.parent_id = layer.parent_id
	if layer.kind == MapData.Layer.KIND_ITEMS:
		for item in map.objects.duplicate():
			if map.layer_of_object(item) == layer_id:
				if with_content:
					map.objects.erase(item)
				else:
					item.layer_id = ""
		for road in map.roads.duplicate():
			if map.layer_of_road(road) == layer_id:
				if with_content:
					map.roads.erase(road)
					if road.graded:
						removed_roads.append(road)
				else:
					road.layer_id = ""
		for spawn in map.spawns.duplicate():
			if map.layer_of_spawn(spawn) == layer_id:
				if with_content:
					map.spawns.erase(spawn)
				else:
					spawn.layer_id = ""
	map.layers.erase(layer)
	if item_layer_id == layer_id:
		item_layer_id = ""
	_record_layers("Borrar capa «%s»" % layer.name, before, _earth_for(removed_roads) if not removed_roads.is_empty() else {})
	return true


## Copia lo de la capa de cosas `layer_id` (sirve para pegarlo en otro mapa también).
func copy_layer(layer_id: String) -> bool:
	var layer := map.find_layer(layer_id)
	if layer == null or layer.kind != MapData.Layer.KIND_ITEMS:
		_say("Solo se copian capas de cosas (objetos, casas, caminos, apariciones).")
		return false
	var copied := {"name": layer.name, "objects": [], "roads": [], "spawns": []}
	for item in map.objects:
		if map.layer_of_object(item) == layer_id:
			(copied["objects"] as Array).append(item.to_dict())
	for road in map.roads:
		if map.layer_of_road(road) == layer_id:
			(copied["roads"] as Array).append(road.to_dict())
	for spawn in map.spawns:
		if map.layer_of_spawn(spawn) == layer_id:
			(copied["spawns"] as Array).append(spawn.to_dict())
	layer_clipboard = copied
	_say("Capa «%s» copiada: %d objetos, %d caminos, %d apariciones." % [layer.name, (copied["objects"] as Array).size(),
		(copied["roads"] as Array).size(), (copied["spawns"] as Array).size()])
	if hud != null:
		hud.refresh_layers()
	return true


func has_layer_clipboard() -> bool:
	return not layer_clipboard.is_empty()


## Pega lo copiado como capa nueva (junto a `near_id`), con IDs nuevos; lo que cae fuera del mapa no
## se pega. Los edificios en otro mapa se asientan en su terreno. Devuelve el ID de la capa (o vacío).
func paste_layer(near_id: String = "") -> String:
	if layer_clipboard.is_empty():
		return ""
	var near := map.find_layer(near_id) if not near_id.is_empty() else null
	var parent_id := "" if near == null else (near.layer_id if near.is_group() else near.parent_id)
	var before := map.capture_sections(not (layer_clipboard["roads"] as Array).is_empty())
	var layer := MapData.Layer.make(map.new_id("capa"), "%s (copia)" % layer_clipboard["name"], MapData.Layer.KIND_ITEMS, parent_id)
	map.layers.append(layer)
	var skipped := 0
	var pasted_roads: Array[MapData.Road] = []
	for entry: Dictionary in layer_clipboard["objects"]:
		var item := MapData.MapObject.from_dict(entry)
		if not map.contains(Vector3(item.x, 0, item.z)):
			skipped += 1
			continue
		item.object_id = map.new_id("OBJ")
		item.layer_id = layer.layer_id
		map.objects.append(item)
		if MapObjectBuilder.is_building(item) and not item.has_height():
			item.y = MapObjectBuilder.auto_base_height(map, item)
	for entry: Dictionary in layer_clipboard["roads"]:
		var road := MapData.Road.from_dict(entry)
		var inside := true
		for p in road.points:
			inside = inside and map.contains(Vector3(p.x, 0, p.y))
		if not inside:
			skipped += 1
			continue
		road.road_id = map.new_id("camino")
		road.layer_id = layer.layer_id
		map.roads.append(road)
		_clear_grass_under(road)
		if road.graded:
			pasted_roads.append(road)
	for entry: Dictionary in layer_clipboard["spawns"]:
		var spawn := MapData.Spawn.from_dict(entry)
		if not map.contains(Vector3(spawn.x, 0, spawn.z)):
			skipped += 1
			continue
		spawn.spawn_id = map.new_id("SPW")
		spawn.layer_id = layer.layer_id
		map.spawns.append(spawn)
	var over_earth := _roads_over_earth(pasted_roads)
	_record_layers("Pegar capa «%s»" % layer.name, before, _earth_for(pasted_roads) if not pasted_roads.is_empty() else {})
	var notes: Array[String] = []
	if skipped > 0:
		notes.append("%d cosas quedaban fuera del mapa y no se pegaron" % skipped)
	# JUG-163: la obra de tierra pegada se junta con la que ya había (manda el de más prioridad).
	if over_earth > 0:
		notes.append("%d caminos pegados caen sobre el terraplén o desmonte de otros: las obras se juntaron (revisá la altura)" % over_earth)
	if not notes.is_empty():
		_say("Pegada «%s»; %s." % [layer.name, "; ".join(notes)])
	return layer.layer_id


## JUG-163: cuántos de `list` (recién puestos, sin su tierra todavía) pasan sobre la obra de otro camino.
func _roads_over_earth(list: Array[MapData.Road]) -> int:
	var count := 0
	for road in list:
		if road.points.size() < 2:
			continue
		var samples := RoadPath.sample(road.points, 2.0)
		for p in samples.positions:
			var g := map.grid_of(Vector3(p.x, 0, p.y))
			var index := map.index_of(clampi(roundi(g.x), 0, map.side() - 1), clampi(roundi(g.y), 0, map.side() - 1))
			if map.earth_base.has(index):
				count += 1
				break
	return count


## Pasa el objeto elegido a la capa de cosas `layer_id` (con deshacer).
func move_selected_to_layer(layer_id: String) -> bool:
	if selection_count() > 1:
		return move_selection_to_layer(layer_id)
	var item := selected_object()
	var layer := map.find_layer(layer_id)
	if item == null or layer == null or layer.kind != MapData.Layer.KIND_ITEMS or map.layer_of_object(item) == layer_id:
		return false
	if _blocked(map.layer_of_object(item)) or _blocked(layer_id):
		return false
	var before := item.to_dict()
	item.layer_id = "" if layer.default_for == MapData.object_kind(item) else layer_id
	history.record_object_change(before, item.to_dict())
	_refresh_object(item)
	if hud != null:
		hud.refresh_layers()
	return true


## Cierra una operación de capas: historial y todo rehecho.
## JUG-162: `earth`, la obra de tierra rehecha (Earthwork.rebuild), entra en el mismo paso.
func _record_layers(label: String, before: Dictionary, earth: Dictionary = {}) -> void:
	var after := map.capture_sections(before.has("grass"))
	MapData.add_earth_to_sections(before, after, earth)
	history.record_snapshot(label, before, after)
	_after_history()
	if before.has("grass"):
		terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	if hud != null:
		hud.refresh_layers()


## true (y lo avisa) si la capa está bloqueada: la operación no se hace.
func _blocked(layer: String) -> bool:
	if not is_layer_locked(layer):
		return false
	var found := map.find_layer(layer)
	_say("La capa «%s» está bloqueada: desbloqueala en Capas para editarla." % (found.name if found != null else layer))
	return true


## JUG-186: `with_objects` false deja los objetos (_refresh_objects ya los puso); los objetos se buscan en un
## diccionario (antes, uno por uno en la lista: cuadrático con miles).
func _apply_layer_visibility(with_objects: bool = true) -> void:
	if map == null:
		return
	if terrain != null and terrain.grass != null:
		terrain.grass.visible = is_layer_visible(_field_id(MapData.Layer.KIND_GRASS))
	if roads != null:
		for road in map.roads:
			var node := roads.road_node(road.road_id)
			if node != null:
				node.visible = is_layer_visible(map.layer_of_road(road))
	if _spawn_markers != null:
		for marker in _spawn_markers.get_children():
			var spawn := map.find_spawn(marker.name)
			if spawn != null:
				(marker as Node3D).visible = is_layer_visible(map.layer_of_spawn(spawn))
	if _objects_root != null and with_objects:
		var by_id := {}
		for item in map.objects:
			by_id[item.object_id] = item
		var layers := {}
		for child in _objects_root.get_children():
			var item: MapData.MapObject = by_id.get(String(child.name))
			if item != null and child is Node3D:
				(child as Node3D).visible = _object_visible(item, layers)


# --- Operaciones (también para las pruebas) -----------------------------------------------------

func new_map(size: int, id: String = "nuevo") -> void:
	open_map(MapData.create(size, id))


func open_map(data: MapData) -> void:
	map = data
	terrain.build(map)
	roads.build(map)
	# JUG-146: los caminos rotos del campo guardado (sus cráteres ya son parte del terreno).
	if not map.battle.is_empty():
		roads.restore_field(map.battle.get("road_damage", []))
	_road_draft.clear()
	history.clear()
	_open_auto_rules()
	if ruler != null:
		ruler.map = map
		ruler.clear()
	if viewshed != null:
		viewshed.map = map
		viewshed.clear()
		_viewshed_wait = 0
	if cover_map != null:
		cover_map.map = map
		cover_map.clear()
		_cover_wait = 0
	camera.bounds_half_extent = map.half_size()
	camera.ground_height = map.height_at
	# JUG-184/185: se puede alejar hasta ver el mapa entero desde arriba («Ver todo el mapa»).
	_overview_return = {}
	_fit_max_distance()
	camera.distance = minf(camera.distance, camera.max_distance)
	camera.center_on(Vector3.ZERO)
	var backdrop_warning := backdrop.open(map) if backdrop != null else ""
	if backdrop_mode == "calibrate":
		backdrop_mode = "move"
	if _name_edit != null:
		_name_edit.text = map.map_id
	if _size_list != null and SIZES.has(map.size_m):
		_size_list.select(SIZES.find(map.size_m))
	selected_id = ""
	# JUG-102: los edificios de mapas anteriores se quedan a la altura que tenían.
	for item in map.objects:
		if MapObjectBuilder.is_building(item) and not item.has_height():
			item.y = MapObjectBuilder.auto_base_height(map, item)
	_refresh_spawns()
	_clear_object_nodes()
	_refresh_objects()
	_apply_terrain_cutouts()
	_refresh_layers_label()
	_say("Mapa «%s» de %d m.%s%s%s" % [map.map_id, map.size_m, field_summary(), (" " + _auto_lost) if not _auto_lost.is_empty() else "",
		(" " + backdrop_warning) if not backdrop_warning.is_empty() else ""])
	if hud != null:
		hud.refresh_backdrop()
	_auto_lost = ""
	_refresh_field_button()
	item_layer_id = ""
	_apply_layer_visibility()
	_saved_revision = _revision
	if hud != null:
		hud.on_map_opened()


func select_tool(new_tool: Tool) -> void:
	tool = new_tool
	_fence_start = Vector3.INF
	_fill_start = Vector3.INF
	if ruler != null:
		ruler.visible = tool == Tool.MEASURE
		ruler.set_hover(Vector3.INF)
	if tool != Tool.ROAD_LINE:
		cancel_road()
	_refresh_road_markers()
	_update_earth_preview()
	# «Valla en línea» traza la valla elegida en la paleta (o la de tablas).
	if tool == Tool.FENCE_LINE:
		if is_fence(object_definition_id):
			fence_definition_id = object_definition_id
		else:
			select_object_definition(fence_definition_id)
	var blending := tool == Tool.SMOOTH or tool == Tool.FLATTEN or _is_paint_tool()
	strength = DEFAULT_BLEND if blending else DEFAULT_RAISE
	if _strength_slider != null:
		_strength_slider.max_value = 3.0 if blending else 6.0
		_strength_slider.set_value_no_signal(strength)
	if hud != null:
		hud.on_tool_changed()


func is_terrain_tool() -> bool:
	return tool <= Tool.FLATTEN


## Herramientas que usan el pincel (radio y fuerza) arrastrando.
func uses_brush() -> bool:
	return is_terrain_tool() or _is_paint_tool() or tool == Tool.ERASE_ITEMS or tool == Tool.SCATTER


func _is_paint_tool() -> bool:
	return (tool >= Tool.PAINT_GROUND and tool <= Tool.ERASE_GRASS) or tool == Tool.ERASE_GROUND or tool == Tool.AUTO_PAINT


func is_ground_tool() -> bool:
	return tool == Tool.PAINT_GROUND or tool == Tool.ERASE_GROUND or tool == Tool.AUTO_PAINT


func is_grass_tool() -> bool:
	return tool == Tool.PAINT_GRASS or tool == Tool.ERASE_GRASS


func begin_paint(point: Vector3) -> void:
	if _blocked(layer_for_tool()):
		return
	_painting = true
	_flatten_target = map.height_at(point)
	if tool == Tool.ERASE_ITEMS:
		# JUG-158: con «Pasto alto» en los filtros, el deshacer guarda también el pasto.
		_erase_before = map.capture_sections(_erases_grass())
		_erase_changed = false
		_erase_earth.clear()
	elif tool == Tool.SCATTER:
		_scatter_before = map.capture_sections()
		_scatter_changed = false
		_scatter_erasing = Input.is_key_pressed(KEY_SHIFT)
		_scatter_rng.seed = hash([map.next_id, point.x, point.z])
	elif is_ground_tool():
		history.begin_ground_stroke(map)
		_auto_job = null
	elif is_grass_tool():
		history.begin_grass_stroke(map)
	else:
		history.begin_stroke()


## Aplica el pincel actual en `point` durante `delta` segundos.
func paint(point: Vector3, delta: float) -> void:
	if not _painting or not uses_brush():
		return
	var cells := ceili(radius / MapData.CELL_M) + 1
	var grid := map.grid_of(point)
	var area := Rect2i(Vector2i(floori(grid.x) - cells, floori(grid.y) - cells), Vector2i(2 * cells + 1, 2 * cells + 1)) \
		.intersection(Rect2i(0, 0, map.side(), map.side()))
	if tool == Tool.ERASE_ITEMS:
		erase_items_at(point)
		return
	if tool == Tool.SCATTER:
		scatter_at(point, delta, _scatter_erasing)
		return
	if tool == Tool.AUTO_PAINT:
		_auto_paint_brush(point, area, delta)
		return
	if is_ground_tool():
		_paint_ground(point, area, delta)
		return
	if is_grass_tool():
		history.extend_grass_stroke(map, area)
		terrain.refresh_grass(TerrainBrush.paint_grass(map, point, radius, strength * delta, tool == Tool.ERASE_GRASS))
		return
	history.extend_stroke(map, area)
	var changed := TerrainBrush.apply(map, point, radius, strength * delta, tool as TerrainBrush.Mode, _flatten_target)
	terrain.refresh(changed)


func end_paint() -> void:
	if not _painting:
		return
	_painting = false
	if tool == Tool.ERASE_ITEMS:
		if _erase_changed:
			var after := map.capture_sections(_erase_before.has("grass"))
			if not _erase_earth.is_empty():
				MapData.add_earth_to_sections(_erase_before, after, _earth_for(_erase_earth))
			history.record_snapshot("Borrar cosas", _erase_before, after)
		_erase_before = {}
		_erase_earth.clear()
		return
	if tool == Tool.SCATTER:
		if _scatter_changed:
			history.record_snapshot("Quitar dispersos" if _scatter_erasing else "Dispersar", _scatter_before, map.capture_sections())
			if hud != null:
				hud.refresh_layers()
		_scatter_before = {}
		return
	if is_ground_tool():
		history.end_ground_stroke(map, "Pintado automático (pincel)" if tool == Tool.AUTO_PAINT else "")
		_refresh_layers_label()
		if tool == Tool.AUTO_PAINT and hud != null:
			hud.refresh_layers()
		return
	if is_grass_tool():
		history.end_grass_stroke(map)
		return
	if history.end_stroke(map):
		_refresh_spawn_heights()
		_refresh_objects(history.last_area(map))


## WB-4: un paso del pincel de suelo.
func _paint_ground(point: Vector3, area: Rect2i, delta: float) -> void:
	# JUG-151: «Borrar suelo» pinta la textura de base (la primera del mapa).
	var texture := ground_texture
	if tool == Tool.ERASE_GROUND:
		if map.ground_layers.is_empty():
			return
		texture = map.ground_layers[0]
	if texture.is_empty():
		_say("Elige la textura de suelo que pintar.")
		return
	history.extend_ground_stroke(map, area)
	# La primera vez, una base de pasto para el resto del mapa (si se pinta otra cosa).
	if map.ground_layers.is_empty():
		var grass := TextureLibrary.ids(BASE_GROUND_CATEGORY)
		if not grass.is_empty() and grass[0] != texture:
			map.ground_layer_index(grass[0])
	var layer := map.ground_layer_index(texture)
	if layer < 0:
		_say("El mapa ya tiene %d texturas de suelo (%s): pinta con una de ellas." % [MapData.MAX_GROUND_LAYERS, ", ".join(map.ground_layers)])
		return
	var changed := TerrainBrush.paint_layer(map, point, radius, strength * delta, layer)
	_mark_manual(point, changed)
	# JUG-184: solo los colores de la zona pintada (antes, colisión y mallas; y todo el mapa con una textura nueva).
	terrain.refresh_ground(changed)


## JUG-157: marca como pintados a mano los vértices del pincel en `point` dentro de `area`.
func _mark_manual(point: Vector3, area: Rect2i) -> void:
	var grid := map.grid_of(point)
	for iz in range(area.position.y, area.end.y):
		for ix in range(area.position.x, area.end.x):
			if Vector2(ix - grid.x, iz - grid.y).length() * MapData.CELL_M <= radius:
				map.set_ground_manual(map.index_of(ix, iz), true)


func place_spawn(faction_id: String, point: Vector3) -> MapData.Spawn:
	if not map.contains(point) or _blocked(target_layer("spawns")):
		return null
	var to_center := -Vector2(point.x, point.z)
	var yaw := rad_to_deg(atan2(-to_center.x, -to_center.y)) if to_center.length() > 0.5 else 0.0
	var spawn := map.add_spawn(faction_id, point, yaw)
	spawn.layer_id = _layer_for_new("spawns")
	history.record_spawn("add_spawn", spawn)
	_refresh_spawns()
	return spawn


func remove_spawn_at(point: Vector3) -> bool:
	var spawn := _visible_spawn_near(point, SPAWN_PICK_RADIUS)
	if spawn == null or _blocked(map.layer_of_spawn(spawn)):
		return false
	history.record_spawn("remove_spawn", spawn)
	map.spawns.erase(spawn)
	_refresh_spawns()
	return true


## JUG-151: `layer_id` que se guarda en algo nuevo de tipo `item_kind`: vacío si va a la capa de su
## tipo (así sigue a esa capa), o la capa elegida.
func _layer_for_new(item_kind: String) -> String:
	var target := target_layer(item_kind)
	var layer := map.find_layer(target)
	return "" if layer == null or layer.default_for == item_kind else target


func _visible_spawn_near(point: Vector3, pick: float) -> MapData.Spawn:
	var best: MapData.Spawn = null
	var best_distance := pick
	for spawn in map.spawns:
		var distance := Vector2(spawn.x - point.x, spawn.z - point.z).length()
		if distance <= best_distance and is_layer_visible(map.layer_of_spawn(spawn)):
			best_distance = distance
			best = spawn
	return best


## El objeto bajo `point` en una capa visible (el más cercano a su centro).
func _visible_object_at(point: Vector3, margin: float = 0.3) -> MapData.MapObject:
	var best: MapData.MapObject = null
	var best_distance := INF
	for item in map.objects:
		if not item.covers(point, margin) or not is_layer_visible(map.layer_of_object(item)):
			continue
		var distance := Vector2(item.x - point.x, item.z - point.z).length()
		if distance < best_distance:
			best_distance = distance
			best = item
	return best


func undo() -> void:
	_flush_earth()
	var area := history.undo(map)
	if history.last_kind == "backdrop":
		_after_backdrop_step()
		return
	_refresh_after_step(area)
	_after_step(area)
	_refresh_layers_label()


func redo() -> void:
	_flush_earth()
	var area := history.redo(map)
	if history.last_kind == "backdrop":
		_after_backdrop_step()
		return
	_refresh_after_step(area)
	_after_step(area)
	_refresh_layers_label()


## JUG-159 (D356): los pasos de suelo y de pasto no cambian alturas: sin rehacer colisión ni mallas.
func _refresh_after_step(area: Rect2i) -> void:
	match history.last_kind:
		"ground":
			terrain.refresh_ground(area, true)
		"grass":
			terrain.refresh_grass(area)
		_:
			var areas := history.last_road_areas(map)
			if areas.is_empty():
				terrain.refresh(area)
			else:
				terrain.refresh_areas(areas)


## JUG-186: tras deshacer o rehacer: un paso de objetos sueltos pone al día solo esos objetos (sin recorrer
## el mapa ni los caminos); los demás, _after_history con la zona de terreno que cambió.
func _after_step(area: Rect2i) -> void:
	var ids := history.last_object_ids()
	if ids.is_empty():
		var zones: Array[Rect2] = []
		for zone in history.last_road_areas(map):
			zones.append(_plan_rect(zone.grow(1)))
		_after_history(_terrain_area_of_step(area), zones)
		return
	_keep_existing_selection()
	_refresh_spawns()
	_sync_object_ids(ids)
	_refresh_road_markers()
	_update_earth_preview()


## JUG-186: pone al día los nodos de los objetos `ids` (los que están en el mapa se construyen si cambiaron;
## los que no, se quitan). Si el árbol de nodos no coincide con el mapa, lo pone al día entero.
func _sync_object_ids(ids: Array[String]) -> void:
	var by_id := {}
	if ids.size() > 8:
		for item in map.objects:
			by_id[item.object_id] = item
	var cuts := false
	var layers := {}
	for id in ids:
		var item: MapData.MapObject = by_id.get(id) if ids.size() > 8 else map.find_object(id)
		var node: Node3D = _object_nodes.get(id)
		if node != null and not is_instance_valid(node):
			node = null
		if item == null:
			if node != null:
				cuts = cuts or bool(_object_terrain_kind.get(id, true))
				_drop_object_node(node)
			continue
		if node == null or int(_object_sigs.get(id, 0)) != _object_signature(item):
			cuts = cuts or _shapes_terrain(item)
			node = _build_object_node(item)
		if node != null:
			node.visible = _object_visible(item, layers)
	if _objects_root.get_child_count() != map.objects.size():
		_refresh_objects()
		return
	_after_object_change(cuts)
	_apply_layer_visibility(false)
	_refresh_selection()


## La selección, sin los objetos que ya no están (el principal sigue último).
func _keep_existing_selection() -> void:
	var kept: Array[String] = []
	for id in selected_ids:
		if map.find_object(id) != null:
			kept.append(id)
	if map.find_object(selected_id) == null:
		selected_id = ""
	if kept.size() > 1 and map.find_object(selected_id) != null:
		kept.erase(selected_id)
		kept.append(selected_id)
		_keeping_group = true
		selected_ids = kept
		_keeping_group = false


## JUG-186: la zona de vértices cuyas alturas cambió el último paso deshecho o rehecho (vacía si no tocó
## alturas: suelo, pasto, objetos sueltos).
func _terrain_area_of_step(area: Rect2i) -> Rect2i:
	return Rect2i() if history.last_kind in ["ground", "grass"] else area


## Pone todo al día tras un paso del historial o una operación de capas o de grupo. JUG-186: solo lo que
## cambió (objetos por firma, caminos por su estado guardado) y, con `terrain_area`, lo que pisa esa zona.
## `zones`: las partes de esa zona que cambiaron de verdad (vacío: toda).
func _after_history(terrain_area: Rect2i = Rect2i(), zones: Array[Rect2] = []) -> void:
	_keep_existing_selection()
	_refresh_spawns()
	_refresh_objects(terrain_area)
	roads.rebuild_changed()
	if terrain_area.size != Vector2i.ZERO:
		roads.refresh_ground(_plan_rect(terrain_area), zones)
	if not chosen_road_id.is_empty() and map.find_road(chosen_road_id) == null:
		choose_road("")
	elif not chosen_road_id.is_empty():
		var road := map.find_road(chosen_road_id)
		if chosen_road_point >= road.points.size():
			chosen_road_point = -1
		_sync_earth_controls()
	_refresh_road_markers()
	_update_earth_preview()


# --- Caminos (JUG-145, WB-6) -----------------------------------------------------------------------

## Agrega un punto al camino a medio trazar.
func add_road_point(point: Vector3) -> void:
	var p := Vector2(point.x, point.z)
	if not _road_draft.is_empty() and _road_draft[_road_draft.size() - 1].distance_to(p) < 0.5:
		return
	if _road_draft.is_empty() and _blocked(target_layer("roads")):
		return
	# Empezar otro camino suelta el elegido: los controles valen para el nuevo.
	if _road_draft.is_empty() and not chosen_road_id.is_empty():
		choose_road("")
	# JUG-162: se pega a los nodos y ejes de los otros caminos (uniones).
	p = snap_to_roads(p, "")
	if not _road_draft.is_empty() and _road_draft[_road_draft.size() - 1].distance_to(p) < 0.5:
		return
	_road_draft.append(p)
	_update_road_preview(Vector3.INF)
	_refresh_road_markers()


## Termina el camino a medio trazar (al menos dos puntos). Devuelve el camino o null.
func finish_road() -> MapData.Road:
	if _road_draft.size() < 2 or _blocked(target_layer("roads")):
		cancel_road()
		return null
	var road := map.add_road(road_kind, road_width, _road_draft)
	road.layer_id = _layer_for_new("roads")
	road.surface = road_surface
	road.shoulder = road_shoulder
	road.shoulder_texture = road_shoulder_texture
	road.graded = road_flatten and not road.is_trench()
	road.trench_depth = trench_depth
	road.trench_style = trench_style
	road.trench_braced = trench_braced and road.is_trench()
	road.ditch = road_ditch
	road.bank_slope = road_bank_slope
	road.berm = road_berm
	road.elevations.fill(road_elevation)
	var grass := _clear_grass_under(road)
	_roads_rebuilt.clear()
	var earth := _earth_for([road]) if road.graded else {}
	history.record_road("add_road", road, grass, earth.get("heights", {}), earth.get("base", {}))
	_road_draft.clear()
	roads.preview(_road_template(), PackedVector2Array())
	# JUG-325: la tierra ya lo armó (antes se armaba dos veces).
	if not _roads_rebuilt.has(road.road_id):
		roads.rebuild(road.road_id)
	choose_road(road.road_id)
	_say("%s %s: %d puntos, %.0f m de largo." % ["Trinchera" if road.is_trench() else "Camino", road.road_id, road.points.size(),
		RoadPath.sample(road.points).length()])
	return road


func cancel_road() -> void:
	_road_draft.clear()
	if roads != null:
		roads.preview(_road_template(), PackedVector2Array())
	_refresh_road_markers()


## Quita el último punto del camino a medio trazar (Retroceso).
func remove_last_road_point() -> void:
	if not is_drafting_road():
		return
	_road_draft.remove_at(_road_draft.size() - 1)
	if _road_draft.size() < 2:
		roads.preview(_road_template(), PackedVector2Array())
	else:
		_update_road_preview(Vector3.INF)
	_refresh_road_markers()


func is_drafting_road() -> bool:
	return not _road_draft.is_empty()


func delete_road(road_id: String) -> bool:
	var road := map.find_road(road_id)
	if road == null or _blocked(map.layer_of_road(road)):
		return false
	map.roads.erase(road)
	var earth := _earth_for([road]) if road.graded else {}
	history.record_road("remove_road", road, {}, earth.get("heights", {}), earth.get("base", {}))
	if chosen_road_id == road_id:
		choose_road("")
	roads.rebuild(road_id)
	_refresh_road_markers()
	return true


## Mueve el punto `index` del camino (sin deshacer: lo agrupa el arrastre).
func move_road_point(road_id: String, index: int, point: Vector3) -> void:
	var road := map.find_road(road_id)
	if road == null or index < 0 or index >= road.points.size():
		return
	var p := Vector2(point.x, point.z)
	# JUG-162: las puntas se pegan a los otros caminos.
	if index == 0 or index == road.points.size() - 1:
		p = snap_to_roads(p, road_id)
	road.points[index] = p
	# Mientras se arrastra, malla liviana (JUG-325: en otro hilo); al soltar se arma la buena.
	var dragging := road_id == _road_drag_id
	if dragging and not road.is_trench():
		roads.preview_drag(road_id)
	else:
		roads.rebuild(road_id, dragging)
	_refresh_road_markers()
	_update_earth_preview(PackedVector2Array(), not dragging)


## Punto nuevo en el camino, en el tramo más cercano a `point`. Devuelve su índice (-1 si no).
## `record`: se puede deshacer solo (false: lo agrupa el arrastre que sigue, Ctrl+clic).
func insert_road_point(road_id: String, point: Vector3, record: bool = true) -> int:
	var road := map.find_road(road_id)
	if road == null or _blocked(map.layer_of_road(road)):
		return -1
	var before := road.to_dict()
	var p := Vector2(point.x, point.z)
	var k := RoadPath.nearest_segment(road.points, p)
	road.fit_elevations()
	# JUG-162: el nodo nuevo, a la altura media de sus vecinos (JUG-163: y en un puente, sigue siendo puente).
	road.insert_point(k + 1, p, (road.elevation_at(k) + road.elevation_at(k + 1)) * 0.5)
	if record:
		var earth := _earth_for([MapData.Road.from_dict(before), road]) if road.graded else {}
		history.record_road_change(before, road.to_dict(), {}, earth.get("heights", {}), "", earth.get("base", {}))
	roads.rebuild(road_id)
	_refresh_road_markers()
	return k + 1


## Camino bajo `point` (vacío si ninguno).
func road_at(point: Vector3) -> String:
	for road in map.roads:
		if not is_layer_visible(map.layer_of_road(road)):
			continue
		if RoadPath.nearest(RoadPath.sample(road.points, 1.0), Vector2(point.x, point.z)).x <= road.width * 0.5:
			return road.road_id
	return ""


## Punto de control cerca de `point`: {"road_id", "index"} (vacío si ninguno).
func road_point_at(point: Vector3) -> Dictionary:
	var p := Vector2(point.x, point.z)
	var best := ROAD_PICK_RADIUS
	var found := {}
	for road in map.roads:
		if not is_layer_visible(map.layer_of_road(road)):
			continue
		for k in road.points.size():
			var d := road.points[k].distance_to(p)
			if d < best:
				best = d
				found = {"road_id": road.road_id, "index": k}
	return found


## `before`: el camino antes (si se agregó el punto recién, con Ctrl+clic); vacío: como está ahora.
func _begin_road_drag(road_id: String, index: int, before: Dictionary = {}) -> void:
	var dragged := map.find_road(road_id)
	if index < 0 or dragged == null or _blocked(map.layer_of_road(dragged)):
		return
	_road_drag_id = road_id
	_road_drag_index = index
	_road_drag_before = before if not before.is_empty() else map.find_road(road_id).to_dict()
	_road_pending_move = Vector3.INF
	if chosen_road_id != road_id:
		choose_road(road_id)


func _end_road_drag() -> void:
	if _road_drag_id.is_empty():
		return
	if _road_pending_move.is_finite():
		move_road_point(_road_drag_id, _road_drag_index, _road_pending_move)
		_road_pending_move = Vector3.INF
	var road := map.find_road(_road_drag_id)
	var changed := road != null and road.to_dict() != _road_drag_before
	_roads_rebuilt.clear()
	if changed:
		var grass := _clear_grass_under(road)
		var old := MapData.Road.from_dict(_road_drag_before)
		var earth := _earth_for([old, road]) if road.graded or old.graded else {}
		history.record_road_change(_road_drag_before, road.to_dict(), grass, earth.get("heights", {}), "", earth.get("base", {}))
	var dragged := _road_drag_id
	_road_drag_id = ""
	_road_drag_index = -1
	# JUG-325: un clic que no movió nada no rehace el camino.
	if changed or roads.is_drag_previewing():
		roads.preview(_road_template(), PackedVector2Array())
		if not changed or not _roads_rebuilt.has(dragged):
			roads.rebuild(dragged)
	_update_earth_preview()


## Quita el pasto alto bajo el camino. Devuelve los valores de antes (índice -> densidad).
func _clear_grass_under(road: MapData.Road) -> Dictionary:
	var before := {}
	if map.grass_density.is_empty():
		return before
	var samples := RoadPath.sample(road.points, 1.0)
	var reach := road.width * 0.5 + 0.6 + road.shoulder * 0.5
	# JUG-325: una zona por trozo de pasto (la caja de un camino largo era el mapa entero).
	var areas := {}
	# Un disco de `reach` m alrededor de cada muestra (cada metro): solo los vértices cercanos.
	var cells := ceili(reach / MapData.CELL_M)
	for p in samples.positions:
		var g := map.grid_of(Vector3(p.x, 0.0, p.y))
		for iz in range(maxi(0, floori(g.y) - cells), mini(map.size_m, ceili(g.y) + cells) + 1):
			for ix in range(maxi(0, floori(g.x) - cells), mini(map.size_m, ceili(g.x) + cells) + 1):
				var index := map.index_of(ix, iz)
				if map.grass_density[index] == 0:
					continue
				var v := map.vertex_position(ix, iz)
				if Vector2(v.x, v.z).distance_to(p) <= reach:
					before[index] = map.grass_density[index]
					map.grass_density[index] = 0
					var cell := Rect2i(ix, iz, 1, 1)
					var key := Vector2i(ix, iz) / MapGrass.CHUNK_CELLS
					areas[key] = (areas[key] as Rect2i).merge(cell) if areas.has(key) else cell
	for area: Rect2i in areas.values():
		terrain.refresh_grass_soon(area.grow(1))
	return before


func _update_road_preview(hit: Vector3) -> void:
	if roads == null:
		return
	if tool != Tool.ROAD_LINE or _road_draft.is_empty():
		return
	var points := _road_draft.duplicate()
	if hit.is_finite():
		var at := snap_to_roads(Vector2(hit.x, hit.z), "")
		if points[points.size() - 1].distance_to(at) > 0.5:
			points.append(at)
	roads.preview(_road_template(), points)
	_update_earth_preview(points, not hit.is_finite())


## Marcas en los puntos de control de los caminos (solo con «Camino»).
func _refresh_road_markers() -> void:
	if _road_markers == null:
		return
	var points: Array[Vector3] = []
	var sizes: Array[float] = []
	var colors: Array[Color] = []
	if tool == Tool.ROAD_LINE and map != null:
		for road in map.roads:
			for k in road.points.size():
				var p := road.points[k]
				points.append(map.on_ground(Vector3(p.x, 0.0, p.y)))
				# Los del camino elegido, más grandes; JUG-162: el nodo elegido, rojo y más grande todavía.
				var chosen := road.road_id == chosen_road_id
				sizes.append(2.2 if chosen and k == chosen_road_point else (1.7 if chosen else 1.0))
				colors.append(Color(1.0, 0.3, 0.15) if chosen and k == chosen_road_point else Color(1.0, 0.75, 0.1))
		for p in _road_draft:
			points.append(map.on_ground(Vector3(p.x, 0.0, p.y)) + Vector3.UP * (road_elevation if road_flatten else 0.0))
			sizes.append(1.0)
			colors.append(Color(1.0, 0.75, 0.1))
	var mm := _road_markers.multimesh
	mm.instance_count = points.size()
	for n in points.size():
		mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * sizes[n]), points[n] + Vector3.UP * 0.25))
		mm.set_instance_color(n, colors[n])
	_road_markers.visible = not points.is_empty() and is_layer_visible("roads")


func set_road_kind(kind: String) -> void:
	road_kind = kind
	road_width = float(ROAD_WIDTHS.get(kind, road_width))
	if _road_width_slider != null:
		_road_width_slider.set_value_no_signal(road_width)
	# JUG-175 (D386): la trinchera no nivela el terreno ni tiene puentes ni alturas.
	if kind == MapData.Road.KIND_TRENCH:
		road_flatten = false
	_change_chosen_road("kind", func(road: MapData.Road) -> void:
		road.kind = road_kind
		road.width = road_width
		if road.is_trench():
			road.graded = false
			road.elevations.fill(0.0)
			road.bridges.fill(0))
	_update_road_preview(Vector3.INF)


## JUG-176 (D389): ancho del fondo de la trinchera (Caminos › Trinchera).
func set_trench_width(floor_width: float) -> void:
	road_width = clampf(floor_width, Trench.MIN_WIDTH, Trench.MAX_WIDTH) + 2.0 * Trench.BATTER
	_change_chosen_road("trench_width", func(road: MapData.Road) -> void:
		if road.is_trench():
			road.width = road_width)
	_update_road_preview(Vector3.INF)


## JUG-319 (D633): a mano o con excavadora; el ancho pasa a ser el de ese tipo.
func set_trench_style(style: int) -> void:
	trench_style = clampi(style, 0, TrenchStyle.SHAPES.size() - 1)
	road_width = TrenchStyle.default_width(trench_style) + 2.0 * Trench.BATTER
	if _trench_width_slider != null:
		_trench_width_slider.set_value_no_signal(TrenchStyle.default_width(trench_style))
	_change_chosen_road("trench_style", func(road: MapData.Road) -> void:
		if road.is_trench():
			road.trench_style = trench_style
			road.width = road_width)
	_update_road_preview(Vector3.INF)


## JUG-320 (D634): ya reforzada con tablas y troncos.
func set_trench_braced(on: bool) -> void:
	trench_braced = on
	_change_chosen_road("trench_braced", func(road: MapData.Road) -> void:
		if road.is_trench():
			road.trench_braced = on)


## JUG-176 (D389): hondura de la trinchera.
func set_trench_depth(depth: float) -> void:
	trench_depth = clampf(depth, Trench.MIN_DEPTH, Trench.DEPTH)
	_change_chosen_road("trench_depth", func(road: MapData.Road) -> void: road.trench_depth = trench_depth)


func set_road_width(width: float) -> void:
	road_width = clampf(width, MIN_ROAD_WIDTH, MAX_ROAD_WIDTH)
	_change_chosen_road("width", func(road: MapData.Road) -> void: road.width = road_width)
	_update_road_preview(Vector3.INF)


## JUG-148: textura de la superficie (vacío: la del tipo).
func set_road_surface(texture_id: String) -> void:
	road_surface = texture_id
	_change_chosen_road("surface", func(road: MapData.Road) -> void: road.surface = road_surface)
	_update_road_preview(Vector3.INF)


## JUG-148: ancho de la banquina a cada lado (m; 0: sin banquina).
func set_road_shoulder(width: float) -> void:
	road_shoulder = clampf(width, 0.0, MAX_ROAD_SHOULDER)
	_change_chosen_road("shoulder", func(road: MapData.Road) -> void: road.shoulder = road_shoulder)
	_update_road_preview(Vector3.INF)


func set_road_shoulder_texture(texture_id: String) -> void:
	road_shoulder_texture = texture_id
	_change_chosen_road("shoulder_texture", func(road: MapData.Road) -> void: road.shoulder_texture = road_shoulder_texture)
	_update_road_preview(Vector3.INF)


## JUG-148: elige un camino (vacío: ninguno). Los controles de «Camino» pasan a mostrar lo suyo.
func choose_road(road_id: String) -> void:
	var road := map.find_road(road_id) if map != null and not road_id.is_empty() else null
	chosen_road_id = road.road_id if road != null else ""
	if road != null:
		road_kind = road.kind
		road_width = road.width
		road_surface = road.surface
		road_shoulder = road.shoulder
		road_shoulder_texture = road.shoulder_texture
		trench_depth = road.trench_depth
		trench_style = road.trench_style
		trench_braced = road.trench_braced
		if _trench_braced_check != null:
			_trench_braced_check.set_pressed_no_signal(road.trench_braced)
		if _trench_style_list != null:
			_trench_style_list.select(road.trench_style)
		if _trench_width_slider != null:
			_trench_width_slider.set_value_no_signal(road.trench_floor_width())
			_trench_depth_slider.set_value_no_signal(road.trench_depth)
		if _road_kind_list != null:
			_road_kind_list.select(ROAD_KIND_ORDER.find(road.kind) if ROAD_KIND_ORDER.has(road.kind) else 0)
			_road_width_slider.set_value_no_signal(road.width)
			_road_shoulder_slider.set_value_no_signal(road.shoulder)
			_select_texture(_road_surface_list, road.surface)
			_select_texture(_road_shoulder_list, road.shoulder_texture)
		# JUG-162: terraplén.
		road_flatten = road.graded
		road_ditch = road.ditch
		road_bank_slope = road.bank_slope
		road_berm = road.berm
	if road == null or chosen_road_point >= road.points.size():
		chosen_road_point = -1
	_sync_earth_controls()
	if _road_chosen_label != null:
		_road_chosen_label.text = "Camino elegido: %s" % (chosen_road_id if road != null else "ninguno (clic en un camino con «Seleccionar» o en un punto amarillo)")
	_refresh_road_markers()
	_update_earth_preview()


## Cambia el camino elegido con `change` (con deshacer; los cambios seguidos del mismo control, por
## ejemplo al arrastrar un deslizador, son un solo paso).
func _change_chosen_road(control: String, change: Callable) -> void:
	var road := map.find_road(chosen_road_id) if map != null and not chosen_road_id.is_empty() else null
	if road == null or is_drafting_road() or _blocked(map.layer_of_road(road)):
		return
	var before := road.to_dict()
	change.call(road)
	var after := road.to_dict()
	if before == after:
		return
	history.record_road_change(before, after, {}, {}, "%s@%s" % [road.road_id, control])
	# JUG-162: la tierra, una vez por paso de física (y sumada a este paso del historial). JUG-163: la
	# malla del camino la rehace esa misma tierra (no dos veces por pulsación).
	if control in EARTH_CONTROLS and (road.graded or bool(before.get("graded", false))):
		if not _earth_queue.has(road.road_id):
			_earth_queue[road.road_id] = before
	else:
		roads.rebuild(road.road_id)
	_update_earth_preview()


func _road_template() -> MapData.Road:
	var road := MapData.Road.new()
	road.kind = road_kind
	road.width = road_width
	road.surface = road_surface
	road.shoulder = road_shoulder
	road.shoulder_texture = road_shoulder_texture
	road.graded = road_flatten and not road.is_trench()
	road.trench_depth = trench_depth
	road.trench_style = trench_style
	road.trench_braced = trench_braced and road.is_trench()
	road.ditch = road_ditch
	road.bank_slope = road_bank_slope
	road.berm = road_berm
	return road


# --- Objetos (WB-2) ------------------------------------------------------------------------------

func select_object_definition(definition_id: String) -> void:
	if MapObjectCatalog.get_definition(definition_id) == null:
		return
	object_definition_id = definition_id
	if is_fence(definition_id):
		fence_definition_id = definition_id
	if hud != null:
		hud.on_definition_changed()


func place_object(point: Vector3, definition_id: String = "", yaw_degrees: float = NAN) -> MapData.MapObject:
	point = snap_point(point)
	if not map.contains(point):
		return null
	var definition := definition_id if not definition_id.is_empty() else object_definition_id
	var known := MapObjectCatalog.get_definition(definition)
	# JUG-175: una posición preparada pone sus piezas (devuelve la primera).
	if known != null and known.kind == "position":
		var pieces := place_position(point, definition, place_yaw if is_nan(yaw_degrees) else yaw_degrees)
		return pieces[0] if not pieces.is_empty() else null
	# JUG-320: un refugio se pega a la trinchera más cercana, con la puerta hacia ella.
	if known != null and known.kind == "shelter":
		var spot := TrenchShelters.fit(roads.editor_trenches, point, ShelterKind.by_object(definition))
		if spot.is_empty():
			_say("El refugio va pegado a una trinchera: acércalo a una")
			return null
		point = spot["point"]
		yaw_degrees = spot["yaw"]
	var kind := "buildings" if known != null and MapObjectBuilder.is_building_kind(known.kind) else "objects"
	if _blocked(target_layer(kind)):
		return null
	var params := _params_for(definition)
	var item := map.add_object(definition, point, place_yaw if is_nan(yaw_degrees) else yaw_degrees, params)
	item.layer_id = _layer_for_new(kind)
	# JUG-102: un edificio se queda a esta altura aunque luego se toque el terreno.
	if MapObjectBuilder.is_building(item):
		item.y = MapObjectBuilder.auto_base_height(map, item)
	history.record_object("add_object", item)
	_add_object_nodes([item] as Array[MapData.MapObject])
	return item


## Selecciona el objeto bajo `point` (o ninguno). Devuelve el seleccionado.
func select_object_at(point: Vector3) -> MapData.MapObject:
	var item := _visible_object_at(point)
	selected_id = item.object_id if item != null else ""
	_refresh_selection()
	return item


func selected_object() -> MapData.MapObject:
	return map.find_object(selected_id) if not selected_id.is_empty() else null


## Mueve el seleccionado a `point` (una operación del historial).
func move_selected(point: Vector3) -> void:
	var item := selected_object()
	if item == null or not map.contains(point) or _blocked(layer_of_object(item)):
		return
	var before := item.to_dict()
	item.x = point.x
	item.z = point.z
	_reseat(item)
	history.record_object_change(before, item.to_dict())
	_refresh_object(item)


func rotate_selected(degrees: float) -> void:
	if selection_count() > 1:
		rotate_selection(degrees)
		return
	var item := selected_object()
	if item == null or _blocked(layer_of_object(item)):
		return
	var before := item.to_dict()
	item.yaw_degrees = fposmod(item.yaw_degrees + degrees, 360.0)
	history.record_object_change(before, item.to_dict())
	_refresh_object(item)


func delete_selected() -> bool:
	if selection_count() > 1:
		return delete_selection() > 0
	var item := selected_object()
	if item == null or _blocked(layer_of_object(item)):
		return false
	history.record_object("remove_object", item)
	map.objects.erase(item)
	selected_id = ""
	_remove_object_nodes([item.object_id] as Array[String])
	return true


func _begin_drag(point: Vector3) -> void:
	var item := select_object_at(point)
	# Una capa bloqueada deja elegir (para ver sus datos) pero no mover.
	if item == null or _blocked(layer_of_object(item)):
		return
	_dragging = true
	_drag_before = item.to_dict()
	_drag_offset = Vector3(item.x - point.x, 0, item.z - point.z)


func _drag_to(point: Vector3) -> void:
	var item := selected_object()
	var target := snap_point(point + _drag_offset)
	if item == null or not map.contains(target):
		return
	item.x = target.x
	item.z = target.z
	_reseat(item)
	# Mientras se arrastra solo se mueve el nodo (una casa tiene cientos de piezas); se rehace al soltar.
	var node := _objects_root.get_node_or_null(NodePath(item.object_id)) as Node3D
	if node != null:
		node.position = Vector3(item.x, MapObjectBuilder.base_height(map, item), item.z)
	_refresh_selection()


## JUG-102: al mover un edificio se vuelve a asentar en el terreno de su nuevo sitio (luego se
## ajusta con el eje de altura).
func _reseat(item: MapData.MapObject) -> void:
	if MapObjectBuilder.is_building(item):
		item.y = NAN
		item.y = MapObjectBuilder.auto_base_height(map, item)


func _end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	var item := selected_object()
	if item != null:
		history.record_object_change(_drag_before, item.to_dict())
		_refresh_object(item)


# --- Vallas en línea (JUG-101) ---------------------------------------------------------------------

## ¿Es una valla (se puede trazar en línea)?
static func is_fence(definition_id: String) -> bool:
	var definition := MapObjectCatalog.get_definition(definition_id)
	# JUG-174: la alambrada también se tiende en línea.
	return definition != null and (definition.kind == "fence" or definition.kind == "wire" or definition_id.begins_with("fence_"))


## JUG-175: ¿obra de tierra (pozo o posición preparada)? No se dispersa.
static func is_earthwork(definition_id: String) -> bool:
	var definition := MapObjectCatalog.get_definition(definition_id)
	return definition != null and (definition.kind == "trench" or definition.kind == "position")


## JUG-175 (C-12, D385): pone la posición preparada `definition_id` (sus piezas, MapObjectCatalog.PRESETS) con
## el centro en `at` y girada `yaw_deg`. Un deshacer; quedan elegidas.
func place_position(at: Vector3, definition_id: String, yaw_deg: float) -> Array[MapData.MapObject]:
	var placed := _place_entries(position_entries(definition_id), at, yaw_deg, false)
	if not placed.is_empty():
		_say("%s: %d piezas." % [MapObjectCatalog.get_definition(definition_id).display_name, placed.size()])
	return placed


## Piezas de la posición preparada `definition_id` como entradas de plantilla ({definition_id, dx, dz,
## yaw_degrees, params}).
static func position_entries(definition_id: String) -> Array:
	var entries: Array = []
	for piece: Dictionary in MapObjectCatalog.PRESETS.get(definition_id, []):
		entries.append({"definition_id": piece["id"], "dx": piece["x"], "dz": piece["z"], "yaw_degrees": piece["yaw"], "params": {}})
	return entries




## Valla de `start` a `end`: tramos seguidos de la valla elegida (o `definition_id`), girados a lo
## largo de la línea y asentados en el terreno; el último puede pasarse un poco del final. Una sola
## operación del historial. Devuelve los tramos puestos.
func place_fence_line(start: Vector3, end: Vector3, definition_id: String = "") -> Array[MapData.MapObject]:
	var placed: Array[MapData.MapObject] = []
	var id := definition_id if not definition_id.is_empty() else fence_definition_id
	var definition := MapObjectCatalog.get_definition(id)
	var flat := Vector3(end.x - start.x, 0, end.z - start.z)
	var length := flat.length()
	if definition == null or length < MIN_FENCE_LINE:
		return placed
	var direction := flat / length
	if _blocked(target_layer("objects")):
		return placed
	var piece := definition.size.x
	var yaw := fposmod(rad_to_deg(atan2(-direction.z, direction.x)), 360.0)
	for i in maxi(1, ceili(length / piece - 0.15)):
		var center := start + direction * piece * (i + 0.5)
		if map.contains(center):
			var piece_item := map.add_object(id, center, yaw, {})
			piece_item.layer_id = _layer_for_new("objects")
			placed.append(piece_item)
	if not placed.is_empty():
		history.record_objects(placed)
		_add_object_nodes(placed)
		_say("Valla de %.1f m: %d tramos." % [length, placed.size()])
	return placed


func _update_fence_preview(hit: Vector3) -> void:
	var showing := tool == Tool.FENCE_LINE and _fence_start.is_finite() and hit.is_finite()
	_fence_preview.visible = showing
	if not showing:
		return
	_fence_end = hit
	var definition := MapObjectCatalog.get_definition(fence_definition_id)
	var flat := Vector3(hit.x - _fence_start.x, 0, hit.z - _fence_start.z)
	var length := maxf(flat.length(), 0.05)
	var height := definition.size.y if definition != null else 1.5
	(_fence_preview.mesh as BoxMesh).size = Vector3(length, height, 0.12)
	var middle := (_fence_start + hit) * 0.5
	_fence_preview.position = Vector3(middle.x, map.height_at(middle) + height * 0.5, middle.z)
	_fence_preview.rotation = Vector3(0, atan2(-flat.z, flat.x), 0)


# --- Casas (WB-3) ----------------------------------------------------------------------------------

## Parámetros de una casa nueva con la semilla y las texturas elegidas.
func new_house_params() -> Dictionary:
	return {"seed": house_seed, "style": house_style, "floors": house_floors, "type": house_type, "damage": house_damage, "wall_texture": wall_texture,
		"floor_texture": floor_texture, "wall_textures": {}}


## Parámetros de un objeto nuevo: la casa con lo elegido; la bodega, con la semilla.
func _params_for(definition_id: String) -> Dictionary:
	if definition_id == MapObjectCatalog.HOUSE_ID:
		return new_house_params()
	var definition := MapObjectCatalog.get_definition(definition_id)
	if definition != null and (definition.kind == "cellar" or definition.kind == "outbuilding"):
		return {"seed": house_seed}
	if PropStructures.has_model(definition_id) and object_variant >= 0:
		return {"variant": object_variant}
	return {}


## JUG-173: objeto cuya variante se elige: el elegido (uno solo) con modelo, o el próximo a poner; "" si no hay.
func variant_target() -> String:
	var item := selected_object()
	if item != null:
		return item.definition_id if selection_count() <= 1 and PropStructures.has_model(item.definition_id) else ""
	if tool == Tool.PLACE_OBJECT and PropStructures.has_model(object_definition_id):
		return object_definition_id
	return ""


## Variante elegida del objeto elegido o del próximo (-1: según su identificador).
func current_variant() -> int:
	var item := selected_object()
	if item != null:
		return int(item.params.get("variant", -1))
	return object_variant


## JUG-173: cambia la variante del objeto elegido (una operación del historial) o la del próximo.
func set_object_variant(variant: int) -> void:
	var item := selected_object()
	if item == null:
		object_variant = variant
		return
	if not PropStructures.has_model(item.definition_id) or _blocked(layer_of_object(item)):
		return
	var before := item.to_dict()
	if variant < 0:
		item.params.erase("variant")
	else:
		item.params["variant"] = variant
	history.record_object_change(before, item.to_dict())
	_refresh_object(item)


func selected_house() -> MapData.MapObject:
	var item := selected_object()
	return item if item != null and item.definition_id == MapObjectCatalog.HOUSE_ID else null


## Cambia un parámetro de la casa elegida (una operación del historial).
func set_house_param(key: String, value: Variant) -> void:
	var item := selected_house()
	if item == null or _blocked(layer_of_object(item)):
		return
	# JUG-173 (D373): si la casa es de una parcela y cambia su forma, la parcela se vuelve a acomodar.
	if key in ["seed", "type", "floors", "style"] and item.params.has("plot_spec") 			and not _blocked(target_layer("buildings")) and not _blocked(target_layer("objects")):
		var sections := map.capture_sections()
		item.params[key] = value
		refit_plot(item, sections)
		return
	var before := item.to_dict()
	item.params[key] = value
	history.record_object_change(before, item.to_dict())
	_refresh_object(item)


## JUG-101: plantas (1 o 2) de la próxima casa y de la elegida.
func set_house_floors(floors: int) -> void:
	house_floors = clampi(floors, 1, 2)
	set_house_param("floors", house_floors)


## JUG-172: tipo de la próxima casa y de la elegida.
func set_house_type(kind: String) -> void:
	if not HOUSE_TYPE_NAMES.has(kind):
		return
	house_type = kind
	set_house_param("type", house_type)


## JUG-101: estado ("" o "damaged") de la próxima casa y de la elegida.
func set_house_damage(damage: String) -> void:
	if not HouseDamage.STATES.has(damage):
		return
	house_damage = damage
	set_house_param("damage", house_damage)


func set_wall_texture(texture_id: String) -> void:
	wall_texture = texture_id
	set_house_param("wall_texture", texture_id)


func set_floor_texture(texture_id: String) -> void:
	floor_texture = texture_id
	set_house_param("floor_texture", texture_id)


## Pone `texture_id` en la pared `wall_key` de la casa `object_id` (vacío: vuelve a la de todas).
func paint_wall(object_id: String, wall_key: String, texture_id: String) -> bool:
	var item := map.find_object(object_id)
	if item == null or item.definition_id != MapObjectCatalog.HOUSE_ID or wall_key.is_empty() or _blocked(layer_of_object(item)):
		return false
	var before := item.to_dict()
	var overrides: Dictionary = (item.params.get("wall_textures", {}) as Dictionary).duplicate()
	if texture_id.is_empty():
		overrides.erase(wall_key)
	else:
		overrides[wall_key] = texture_id
	item.params["wall_textures"] = overrides
	history.record_object_change(before, item.to_dict())
	_refresh_object(item)
	return true


## La pared de casa bajo el rayo de la cámara: {object_id, wall_key} o vacío.
func wall_under(origin: Vector3, direction: Vector3) -> Dictionary:
	# El techo de la casa elegida está oculto pero tiene colisión: el rayo no lo tiene en cuenta.
	var houses: Array[Building] = []
	for child in _objects_root.get_children():
		var house := MapObjectBuilder.building_of(child)
		if house != null:
			houses.append(house)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 2000.0, 1, Building.hidden_roof_rids(houses))
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var body := hit["collider"] as Node
	var key := HouseBuilder.wall_key_of(body)
	if key.is_empty():
		return {}
	var node := body
	while node != null and node.get_parent() != _objects_root:
		node = node.get_parent()
	return {"object_id": String(node.name), "wall_key": key} if node != null else {}


## Deja a nivel el terreno bajo la casa elegida (a la altura media bajo ella), con FLATTEN_MARGIN
## de más; un trazo del historial.
func flatten_under_selected() -> bool:
	var item := selected_object()
	if item == null or _blocked(_field_id(MapData.Layer.KIND_TERRAIN)):
		return false
	# JUG-102: al nivel de la entrada de la casa (que ya no se mueve con el terreno).
	var target := MapObjectBuilder.ground_level(map, item) if MapObjectBuilder.is_building(item) \
		else (MapObjectBuilder.ground_range(map, item).x + MapObjectBuilder.ground_range(map, item).y) * 0.5
	var half := MapObjectBuilder.footprint_half(item) + Vector2.ONE * FLATTEN_MARGIN
	var reach := half.length()
	var grid := map.grid_of(Vector3(item.x, 0, item.z))
	var cells := ceili(reach / MapData.CELL_M) + 1
	var area := Rect2i(Vector2i(floori(grid.x) - cells, floori(grid.y) - cells), Vector2i(2 * cells + 1, 2 * cells + 1)) \
		.intersection(Rect2i(0, 0, map.side(), map.side()))
	history.begin_stroke()
	history.extend_stroke(map, area)
	var inverse := Basis(Vector3.UP, deg_to_rad(item.yaw_degrees)).inverse()
	for iz in range(area.position.y, area.end.y):
		for ix in range(area.position.x, area.end.x):
			var point := map.vertex_position(ix, iz)
			var local := inverse * Vector3(point.x - item.x, 0, point.z - item.z)
			if absf(local.x) <= half.x and absf(local.z) <= half.y:
				map.set_height(ix, iz, target)
	terrain.refresh(area)
	if history.end_stroke(map):
		_refresh_spawn_heights()
		_refresh_objects(area)
		return true
	return false


func _paint_wall_under_mouse() -> void:
	var mouse := get_viewport().get_mouse_position()
	var target := wall_under(camera.camera.project_ray_origin(mouse), camera.camera.project_ray_normal(mouse))
	if target.is_empty():
		_say("Ahí no hay ninguna pared de casa.")
		return
	paint_wall(target["object_id"], target["wall_key"], paint_texture)
	_say("Pared %s de %s: %s" % [target["wall_key"], target["object_id"], paint_texture if not paint_texture.is_empty() else "la de todas"])


func save_map(id: String = "") -> Error:
	if not id.is_empty():
		map.map_id = MapData.sanitize_id(id)
		map.display_name = id.strip_edges()
	# JUG-185: la imagen de fondo se copia junto al mapa (con el nombre del mapa).
	if backdrop != null:
		var image_error := backdrop.write_for(map.map_id)
		if image_error != OK:
			push_warning("No se pudo guardar la imagen de fondo: %s" % error_string(image_error))
	var error := map.save()
	if error == OK:
		_saved_revision = _revision
		if hud != null:
			hud.refresh_header()
	_say("Guardado en %s" % MapData.path_for(map.map_id) if error == OK else "No se pudo guardar (%s)" % error_string(error))
	_refresh_load_list()
	return error


func load_map(id: String) -> bool:
	var loaded := MapData.load_file(MapData.path_for(id))
	if loaded == null:
		_say("No se pudo cargar «%s»." % id)
		return false
	open_map(loaded)
	return true


## Problemas que impiden jugar el mapa (vacío: se puede).
func validate() -> Array[String]:
	var problems: Array[String] = []
	if map.spawns.is_empty():
		problems.append("no hay ninguna aparición")
	for spawn in map.spawns:
		var point := Vector3(spawn.x, 0, spawn.z)
		if not map.contains(point):
			problems.append("%s está fuera del mapa" % spawn.spawn_id)
			continue
		var slope := Vector2(map.height_at(point + Vector3(1, 0, 0)) - map.height_at(point - Vector3(1, 0, 0)),
			map.height_at(point + Vector3(0, 0, 1)) - map.height_at(point - Vector3(0, 0, 1))).length() * 0.5
		if slope > MAX_SPAWN_SLOPE:
			problems.append("%s está en una cuesta demasiado empinada" % spawn.spawn_id)
		for soldier_point in map.squad_points(spawn):
			var inside := map.object_at(soldier_point, SPAWN_CLEARANCE)
			if inside != null and MapObjectCatalog.get_definition(inside.definition_id) != null:
				problems.append("%s: un soldado aparecería dentro de %s" % [spawn.spawn_id, inside.object_id])
				break
	for item in map.objects:
		if MapObjectCatalog.get_definition(item.definition_id) == null:
			problems.append("%s: definición desconocida «%s»" % [item.object_id, item.definition_id])
		elif not map.contains(Vector3(item.x, 0, item.z)):
			problems.append("%s está fuera del mapa" % item.object_id)
	return problems


## JUG-104 (D294): cosas raras que no impiden jugar. Un edificio cuyo suelo queda más alto que lo que
## salvan los escalones sobre el terreno de alrededor (un hoyo junto a la pared, que se puede hacer a
## propósito; por una puerta así no se entra desde fuera).
func warnings() -> Array[String]:
	var notes: Array[String] = []
	for item in map.objects:
		if MapObjectBuilder.is_building(item) and map.contains(Vector3(item.x, 0, item.z)) 				and MapObjectBuilder.max_exposure(map, item) > MAX_HOUSE_EXPOSURE:
			notes.append("%s: el suelo queda hasta %.1f m sobre el terreno de alrededor: desnivel que los escalones no salvan (si no es a propósito, usa «Aplanar bajo la casa» o baja la casa con el eje)" % [
				item.object_id, MapObjectBuilder.max_exposure(map, item)])
	return notes


## Valida, guarda y abre la partida. Devuelve los problemas (vacío si se abrió).
func play() -> Array[String]:
	var problems := validate()
	if not problems.is_empty():
		_say("No se puede probar: " + "; ".join(problems))
		return problems
	for note in warnings():
		print("[EDITOR] Aviso: " + note)
	save_map(_name_edit.text if _name_edit != null and not _name_edit.text.is_empty() else map.map_id)
	MapLab.map_path = MapData.path_for(map.map_id)
	MapLab.pending_map = map
	resume_state = capture_session()
	resume_state["map_ref"] = map
	resume_history = history
	get_tree().change_scene_to_file(PLAY_SCENE)
	return problems


# --- Borrador de cosas y cubo (JUG-151, D346) ------------------------------------------------------

## Borra lo que cae bajo el pincel en `point` (radio del pincel) en capas visibles y desbloqueadas, según
## `erase_filter`: objetos y casas (por su centro), apariciones y puntos de camino (un camino se parte
## donde se borran puntos; un trozo de menos de dos puntos desaparece). Dentro de un trazo del pincel
## (begin_paint / end_paint: un solo deshacer). Devuelve cuántas cosas cambió.
func erase_items_at(point: Vector3) -> int:
	var p := Vector2(point.x, point.z)
	var changed := 0
	# JUG-158 (D355): también saca el pasto alto del pincel (si está en los filtros y su capa se edita).
	if _erases_grass() and _erase_before.has("grass"):
		var grid := map.grid_of(point)
		var cells := ceili(radius / MapData.CELL_M)
		var area := Rect2i()
		for iz in range(maxi(0, floori(grid.y) - cells), mini(map.side() - 1, ceili(grid.y) + cells) + 1):
			for ix in range(maxi(0, floori(grid.x) - cells), mini(map.side() - 1, ceili(grid.x) + cells) + 1):
				var index := map.index_of(ix, iz)
				if map.grass_density[index] == 0 or Vector2(ix - grid.x, iz - grid.y).length() * MapData.CELL_M > radius:
					continue
				map.grass_density[index] = 0
				var cell := Rect2i(ix, iz, 1, 1)
				area = cell if area.size == Vector2i.ZERO else area.merge(cell)
		if area.size != Vector2i.ZERO:
			terrain.refresh_grass(area.grow(1))
			_erase_changed = true
			changed += 1
	var objects_changed := false
	for item in map.objects.duplicate():
		var kind := MapData.object_kind(item)
		if not bool(erase_filter.get(kind, true)) or Vector2(item.x, item.z).distance_to(p) > radius:
			continue
		if not can_edit_layer(map.layer_of_object(item)):
			continue
		map.objects.erase(item)
		var node := _objects_root.get_node_or_null(NodePath(item.object_id))
		if node != null:
			_drop_object_node(node)
		if selected_id == item.object_id:
			selected_id = ""
		objects_changed = true
		changed += 1
	if objects_changed:
		_apply_terrain_cutouts()
		_refresh_selection()
	var spawns_changed := false
	if bool(erase_filter.get("spawns", true)):
		for spawn in map.spawns.duplicate():
			if Vector2(spawn.x, spawn.z).distance_to(p) <= radius and can_edit_layer(map.layer_of_spawn(spawn)):
				map.spawns.erase(spawn)
				spawns_changed = true
				changed += 1
	if spawns_changed:
		_refresh_spawns()
		_apply_layer_visibility()
	if bool(erase_filter.get("roads", true)):
		for road in map.roads.duplicate():
			if not can_edit_layer(map.layer_of_road(road)):
				continue
			# JUG-162: tramos que quedan (índices de sus puntos, para llevar la altura de cada nodo).
			var runs: Array[PackedInt32Array] = [PackedInt32Array()]
			var removed := false
			for k in road.points.size():
				if road.points[k].distance_to(p) <= radius:
					removed = true
					runs.append(PackedInt32Array())
				else:
					runs[runs.size() - 1].append(k)
			if not removed:
				continue
			changed += 1
			if road.graded:
				_erase_earth.append(MapData.Road.from_dict(road.to_dict()))
			var pieces := runs.filter(func(run: PackedInt32Array) -> bool: return run.size() >= 2)
			if pieces.is_empty():
				map.roads.erase(road)
				if chosen_road_id == road.road_id:
					choose_road("")
				roads.rebuild(road.road_id)
				continue
			var original := MapData.Road.from_dict(road.to_dict())
			_take_points(road, original, pieces[0])
			roads.rebuild(road.road_id)
			for k in range(1, pieces.size()):
				var piece := MapData.Road.from_dict(original.to_dict())
				piece.road_id = map.new_id("camino")
				_take_points(piece, original, pieces[k])
				map.roads.append(piece)
				roads.rebuild(piece.road_id)
		_refresh_road_markers()
		_apply_layer_visibility()
	if changed > 0:
		_erase_changed = true
	return changed


## JUG-158: ¿«Borrar cosas» saca también el pasto alto? (filtro prendido, hay pasto y su capa se edita).
func _erases_grass() -> bool:
	return bool(erase_filter.get("grass", true)) and not map.grass_density.is_empty() \
		and can_edit_layer(_field_id(MapData.Layer.KIND_GRASS))


## Cubo en `point` (modo contiguo o todo el mapa). Devuelve cuántos vértices cambió.
func fill_at(point: Vector3) -> int:
	if not map.contains(point):
		return 0
	var grid := map.grid_of(point)
	var seed := map.index_of(clampi(roundi(grid.x), 0, map.side() - 1), clampi(roundi(grid.y), 0, map.side() - 1))
	return _fill(func() -> PackedInt32Array: return _fill_region(seed))


## Cubo en el rectángulo de `a` a `b`.
func fill_rect(a: Vector3, b: Vector3) -> int:
	if not a.is_finite() or not b.is_finite():
		return 0
	var ga := map.grid_of(a)
	var gb := map.grid_of(b)
	var from := Vector2i(clampi(roundi(minf(ga.x, gb.x)), 0, map.side() - 1), clampi(roundi(minf(ga.y, gb.y)), 0, map.side() - 1))
	var to := Vector2i(clampi(roundi(maxf(ga.x, gb.x)), 0, map.side() - 1), clampi(roundi(maxf(ga.y, gb.y)), 0, map.side() - 1))
	return _fill(func() -> PackedInt32Array:
		var list := PackedInt32Array()
		for iz in range(from.y, to.y + 1):
			for ix in range(from.x, to.x + 1):
				list.append(map.index_of(ix, iz))
		return list)


## Valor que compara el cubo en el vértice `index`: peso de la capa de suelo `layer` o densidad del pasto.
func _fill_value(index: int, layer: int) -> int:
	if fill_target == FILL_GRASS:
		return map.grass_density[index] if not map.grass_density.is_empty() else 0
	return map.ground_weight(index, layer)


## Capa de suelo que más pesa en `index`.
func _dominant_layer(index: int) -> int:
	var best := 0
	for layer in map.ground_layers.size():
		if map.ground_weight(index, layer) > map.ground_weight(index, best):
			best = layer
	return best


## Vértices a rellenar desde `seed`: los parecidos (tolerancia), unidos al clic o en todo el mapa.
func _fill_region(seed: int) -> PackedInt32Array:
	var layer := _dominant_layer(seed) if fill_target == FILL_GROUND else 0
	var reference := _fill_value(seed, layer)
	var tolerance := roundi(fill_tolerance * MapData.FULL_WEIGHT)
	var side := map.side()
	var region := PackedInt32Array()
	if fill_mode == FillMode.ALL:
		for index in side * side:
			if absi(_fill_value(index, layer) - reference) <= tolerance:
				region.append(index)
		return region
	var seen := PackedByteArray()
	seen.resize(side * side)
	var queue := PackedInt32Array([seed])
	seen[seed] = 1
	var head := 0
	while head < queue.size():
		var index := queue[head]
		head += 1
		region.append(index)
		var ix := index % side
		var iz := index / side
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx := ix + step.x
			var nz := iz + step.y
			if nx < 0 or nz < 0 or nx >= side or nz >= side:
				continue
			var next := nz * side + nx
			if seen[next] == 0 and absi(_fill_value(next, layer) - reference) <= tolerance:
				seen[next] = 1
				queue.append(next)
	return region


## Rellena lo que da `region` (llamado después de preparar las capas): un paso del historial.
func _fill(region: Callable) -> int:
	if _blocked(layer_for_tool(Tool.FILL)):
		return 0
	if fill_target == FILL_GRASS:
		history.begin_grass_stroke(map)
		if map.grass_density.is_empty():
			map.grass_density.resize(map.side() * map.side())
			map.grass_density.fill(0)
		var cells: PackedInt32Array = region.call()
		var area := _area_of(cells)
		history.extend_grass_stroke(map, area)
		var density := roundi(fill_grass * MapData.FULL_WEIGHT)
		for index in cells:
			map.grass_density[index] = density
		history.end_grass_stroke(map)
		terrain.refresh_grass(area)
		_say("Cubo: pasto al %d %% en %d vértices." % [roundi(fill_grass * 100.0), cells.size()])
		return cells.size()
	if fill_texture.is_empty():
		_say("Elegí la textura del cubo.")
		return 0
	history.begin_ground_stroke(map)
	var layers_before := map.ground_layers.size()
	if map.ground_layers.is_empty():
		var grass := TextureLibrary.ids(BASE_GROUND_CATEGORY)
		if not grass.is_empty() and grass[0] != fill_texture:
			map.ground_layer_index(grass[0])
	var layer := map.ground_layer_index(fill_texture)
	if layer < 0:
		history.end_ground_stroke(map)
		_say("El mapa ya tiene %d texturas de suelo (%s): rellená con una de ellas." % [MapData.MAX_GROUND_LAYERS, ", ".join(map.ground_layers)])
		return 0
	var cells: PackedInt32Array = region.call()
	var area := _area_of(cells)
	history.extend_ground_stroke(map, area)
	var word := MapData.FULL_WEIGHT << (8 * layer)
	for index in cells:
		map.set_ground_word(index, word)
		map.set_ground_manual(index, true)
	history.end_ground_stroke(map)
	terrain.refresh(Rect2i(0, 0, map.side(), map.side()) if map.ground_layers.size() != layers_before else area)
	_refresh_layers_label()
	_say("Cubo: %s en %d vértices." % [fill_texture, cells.size()])
	return cells.size()


func _area_of(cells: PackedInt32Array) -> Rect2i:
	if cells.is_empty():
		return Rect2i()
	var side := map.side()
	var low := Vector2i(side, side)
	var high := Vector2i(-1, -1)
	for index in cells:
		var cell := Vector2i(index % side, index / side)
		low = Vector2i(mini(low.x, cell.x), mini(low.y, cell.y))
		high = Vector2i(maxi(high.x, cell.x), maxi(high.y, cell.y))
	return Rect2i(low, high - low + Vector2i.ONE)


## Rectángulo ámbar mientras se arrastra el cubo en modo rectángulo.
func _update_rect_preview(hit: Vector3) -> void:
	var showing := tool == Tool.FILL and _fill_start.is_finite() and hit.is_finite()
	if _rect_preview == null:
		if not showing:
			return
		_rect_preview = MeshInstance3D.new()
		_rect_preview.mesh = BoxMesh.new()
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(EditorTheme.ACCENT, 0.35)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_rect_preview.material_override = material
		add_child(_rect_preview)
	_rect_preview.visible = showing
	if not showing:
		return
	_fence_end = hit
	var size := Vector3(absf(hit.x - _fill_start.x), 0.3, absf(hit.z - _fill_start.z))
	(_rect_preview.mesh as BoxMesh).size = size.max(Vector3(0.2, 0.3, 0.2))
	var middle := (_fill_start + hit) * 0.5
	_rect_preview.position = Vector3(middle.x, map.height_at(middle) + 0.15, middle.z)


# --- Entrada -------------------------------------------------------------------------------------

var _paint_time: float = 0.0
var _paint_frame: int = -1


func _physics_process(delta: float) -> void:
	var hit := _mouse_hit()
	# JUG-185: en la página Calco el ratón es de la imagen: sin pincel ni fantasmas de las herramientas.
	if not backdrop_mode.is_empty():
		if _backdrop_drag.is_finite() and hit.is_finite():
			_drag_backdrop(hit)
		backdrop.set_marker_size(maxf(1.5, camera.distance * 0.03))
		hit = Vector3.INF
	_cursor.visible = hit.is_finite() and tool != Tool.PLACE_OBJECT and tool != Tool.SELECT and tool != Tool.PAINT_WALL \
		and tool != Tool.FILL and tool != Tool.MEASURE and tool != Tool.PLACE_TEMPLATE and tool != Tool.STAMP and tool != Tool.PLOT
	if tool == Tool.MEASURE:
		ruler.set_hover(hit)
	if _viewshed_wait > 0:
		_viewshed_wait -= 1
		if _viewshed_wait == 0:
			compute_viewshed()
	if _cover_wait > 0:
		_cover_wait -= 1
		if _cover_wait == 0:
			compute_cover()
	if tool == Tool.COVER and hud != null:
		hud.show_cover_hover(cover_map.describe_at(hit) if hit.is_finite() else "")
	if hit.is_finite():
		_cursor.position = hit + Vector3.UP * 0.05
		_cursor.scale = Vector3.ONE * (radius if uses_brush() else SPAWN_PICK_RADIUS)
		# JUG-103: el pincel se aplica una vez por fotograma con el tiempo de los pasos de física que
		# hubo: si un paso tardaba, Godot hacía varios por fotograma y el editor se congelaba.
		if _painting:
			_paint_time += delta
			if Engine.get_process_frames() != _paint_frame:
				_paint_frame = Engine.get_process_frames()
				paint(hit, _paint_time)
				_paint_time = 0.0
		if _dragging:
			_drag_to(hit)
		if _group_dragging:
			_group_drag_to(hit)
	_update_ghost(snap_point(hit))
	_update_fence_preview(snap_point(hit))
	_update_grid_overlay(hit)
	_update_template_ghost(hit)
	_update_stamp_preview(hit)
	_update_plot_preview(hit)
	_update_rect_preview(hit)
	if _box_start.is_finite() and hud != null:
		hud.show_select_box(Rect2(_box_start, get_viewport().get_mouse_position() - _box_start).abs())
	# JUG-147: el arrastre y la vista previa los piden los movimientos del ratón; se aplican acá, una vez
	# por paso (un camino largo no se rehace por cada evento).
	if tool == Tool.ROAD_LINE:
		if not _road_drag_id.is_empty() and _road_pending_move.is_finite():
			move_road_point(_road_drag_id, _road_drag_index, _road_pending_move)
			_road_pending_move = Vector3.INF
		elif is_drafting_road() and _road_pending_preview.is_finite():
			_update_road_preview(_road_pending_preview)
			_road_pending_preview = Vector3.INF
	if not _earth_queue.is_empty():
		_flush_earth()
	if _gizmo_mode != GizmoMode.NONE:
		_drag_gizmo(get_viewport().get_mouse_position(), Input.is_key_pressed(KEY_SHIFT))


func _unhandled_input(event: InputEvent) -> void:
	# JUG-150: escribiendo en un campo, ningún atajo del mapa.
	if event is InputEventKey and is_typing():
		return
	# Un clic en el mapa le saca el foco al panel (Enter, Espacio y Supr vuelven al mapa).
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		get_viewport().gui_release_focus()
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).keycode == KEY_HOME:
		toggle_overview()
		return
	if not backdrop_mode.is_empty() and _backdrop_input(event):
		return
	if tool == Tool.ROAD_LINE and _road_input(event):
		return
	if tool == Tool.MEASURE and _measure_input(event):
		return
	if tool == Tool.VIEWSHED and _viewshed_input(event):
		return
	if tool == Tool.COVER and _cover_input(event):
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var hit := _mouse_hit()
		if event.pressed and hit.is_finite():
			match tool:
				Tool.SPAWN_A:
					place_spawn(FACTION_A, hit)
				Tool.SPAWN_B:
					place_spawn(FACTION_B, hit)
				Tool.ERASE_SPAWN:
					remove_spawn_at(hit)
				Tool.PLACE_OBJECT:
					place_object(hit)
				Tool.PLACE_TEMPLATE:
					place_template(hit)
				Tool.STAMP:
					place_stamp(hit)
				Tool.PLOT:
					var at := _mouse_hit_at((event as InputEventMouseButton).position)
					_plot_press(at if at.is_finite() else hit)
				Tool.SELECT:
					if not _grab_gizmo(get_viewport().get_mouse_position()):
						_select_press(hit, event)
				Tool.PAINT_WALL:
					_paint_wall_under_mouse()
				Tool.FENCE_LINE:
					_fence_start = snap_point(hit)
					_fence_end = _fence_start
				Tool.FILL:
					if fill_mode == FillMode.RECT:
						_fill_start = hit
					else:
						fill_at(hit)
				_:
					begin_paint(hit)
		elif event.pressed and tool == Tool.SELECT:
			# JUG-102: los ejes se agarran también fuera del terreno (contra el cielo); si no, caja.
			if not _grab_gizmo(get_viewport().get_mouse_position()):
				_select_press(Vector3.INF, event)
		elif not event.pressed:
			end_paint()
			_end_drag()
			_end_group_drag()
			_end_box((event as InputEventMouseButton).position)
			_release_gizmo()
			if tool == Tool.FENCE_LINE and _fence_start.is_finite():
				var end := snap_point(hit) if hit.is_finite() else _fence_end
				place_fence_line(_fence_start, end)
				_fence_start = Vector3.INF
			if tool == Tool.PLOT:
				# Donde se soltó el botón (el puntero de la ventana puede ir atrasado).
				var at := _mouse_hit_at((event as InputEventMouseButton).position)
				_plot_release(at if at.is_finite() else hit)
			if tool == Tool.FILL and _fill_start.is_finite():
				fill_rect(_fill_start, hit if hit.is_finite() else _fence_end)
				_fill_start = Vector3.INF
	elif event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.ctrl_pressed and key.keycode == KEY_Z:
			undo()
		elif key.ctrl_pressed and key.keycode == KEY_Y:
			redo()
		elif key.ctrl_pressed and key.keycode == KEY_C and tool == Tool.SELECT:
			copy_selection()
		elif key.ctrl_pressed and key.keycode == KEY_V and tool == Tool.SELECT:
			var at := _mouse_hit()
			paste_selection(at if at.is_finite() else camera.position * Vector3(1, 0, 1))
		elif key.ctrl_pressed and key.keycode == KEY_D and tool == Tool.SELECT:
			duplicate_selection()
		elif key.ctrl_pressed and key.keycode == KEY_A and tool == Tool.SELECT:
			var all: Array = []
			for item in map.objects:
				if is_layer_visible(map.layer_of_object(item)):
					all.append(item.object_id)
			select_ids(all)
		elif not key.ctrl_pressed and not key.alt_pressed and TOOL_KEYS.has(OS.get_keycode_string(key.keycode)):
			# JUG-151: cada herramienta con su tecla (TOOL_KEYS).
			select_tool(TOOL_KEYS.find(OS.get_keycode_string(key.keycode)) as Tool)
		elif key.keycode == KEY_G and not key.ctrl_pressed:
			set_snap(not snap_enabled)
			_say("Rejilla de %s m %s." % [str(snap_size).replace(".", ","), "prendida" if snap_enabled else "apagada"])
		elif key.keycode == KEY_ESCAPE:
			_fence_start = Vector3.INF
			_plot_drag_start = Vector3.INF
			_fill_start = Vector3.INF
			if tool == Tool.SELECT:
				clear_selection()
		elif key.keycode == KEY_R:
			var step := -ROTATE_STEP_DEG if key.shift_pressed else ROTATE_STEP_DEG
			if tool == Tool.SELECT:
				rotate_selected(step)
			else:
				place_yaw = fposmod(place_yaw + step, 360.0)
		elif key.keycode == KEY_DELETE and tool == Tool.SELECT:
			delete_selected()


## JUG-152: entrada de la regla. true si la usó.
func _measure_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_RIGHT and ruler.is_measuring() and not ruler.finished:
			ruler.finish()
			return true
		if button.button_index != MOUSE_BUTTON_LEFT:
			return false
		var hit := _mouse_hit_at(button.position)
		if button.double_click:
			ruler.finish()
		elif hit.is_finite():
			ruler.add_point(hit)
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_ENTER, KEY_KP_ENTER:
				ruler.finish()
				return true
			KEY_BACKSPACE:
				ruler.remove_last()
				return true
			KEY_ESCAPE:
				ruler.clear()
				return true
	return false


## JUG-160: entrada de «Visión»: clic pone al observador; clic derecho o Esc quita. true si la usó.
func _viewshed_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_RIGHT:
			clear_viewshed()
			return true
		if button.button_index != MOUSE_BUTTON_LEFT:
			return false
		var hit := _mouse_hit_at(button.position)
		if hit.is_finite():
			place_viewshed(hit)
		return true
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		clear_viewshed()
		return true
	return false


## Pone al observador en `point` y pide el cálculo (en el próximo paso de física).
func place_viewshed(point: Vector3) -> void:
	viewshed.set_observer(point)
	request_viewshed()


## Pide recalcular la visión (cambió el mapa o un ajuste).
func request_viewshed() -> void:
	if viewshed != null and viewshed.is_active():
		_viewshed_wait = 2


## Calcula ya (necesita el espacio de física al día: lo recién puesto, un paso después).
func compute_viewshed() -> void:
	if viewshed == null or not viewshed.is_active():
		return
	var started := Time.get_ticks_msec()
	viewshed.compute(get_world_3d().direct_space_state)
	_viewshed_wait = 0
	_say("Visión: ve el %d %% de lo que hay a %s (%d casillas de %s) en %d ms." % [roundi(viewshed.visible_fraction() * 100.0),
		MapRuler.meters(viewshed.range_m), viewshed.seen_count + viewshed.hidden_count, MapRuler.meters(viewshed.step),
		Time.get_ticks_msec() - started])


func clear_viewshed() -> void:
	if viewshed != null:
		viewshed.clear()
		_viewshed_wait = 0


# --- Mapa de cobertura (C-10, JUG-166, D363) ---------------------------------------------------------

## Entrada de «Cobertura»: clic pone el centro y calcula; clic derecho o Esc lo quita. true si la usó.
func _cover_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_RIGHT:
			clear_cover()
			return true
		if button.button_index != MOUSE_BUTTON_LEFT:
			return false
		var hit := _mouse_hit_at(button.position)
		if hit.is_finite():
			place_cover(hit)
		return true
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		clear_cover()
		return true
	return false


## Pone el centro del mapa de cobertura en `point` y pide el cálculo (en el próximo paso de física).
func place_cover(point: Vector3) -> void:
	cover_map.set_center(point)
	request_cover()


## Pide recalcular la cobertura (cambió el mapa o un ajuste).
func request_cover() -> void:
	if cover_map != null and cover_map.is_active():
		_cover_wait = 2


## Calcula ya (necesita el espacio de física al día: lo recién puesto, un paso después).
func compute_cover() -> void:
	if cover_map == null or not cover_map.is_active():
		return
	var started := Time.get_ticks_msec()
	terrain.flush_collision()
	cover_map.compute(get_world_3d().direct_space_state)
	_cover_wait = 0
	_say("Cobertura (%s): %d %% cubierto, %d %% protegido de algún lado, %d %% solo tapado, %d %% campo abierto (%d casillas de %s) en %d ms." % [
		["parado", "agachado", "acostado"][[Posture.Stance.STANDING, Posture.Stance.CROUCHED, Posture.Stance.PRONE].find(cover_map.stance)],
		roundi(cover_map.fraction(MapCoverMap.COVERED) * 100.0), roundi(cover_map.fraction(MapCoverMap.SIDE) * 100.0),
		roundi(cover_map.fraction(MapCoverMap.CONCEALED) * 100.0), roundi(cover_map.fraction(MapCoverMap.OPEN) * 100.0),
		cover_map.total_cells(), MapRuler.meters(cover_map.step), Time.get_ticks_msec() - started])


func clear_cover() -> void:
	if cover_map != null:
		cover_map.clear()
		_cover_wait = 0


## JUG-145: entrada de «Camino». true si la usó.
func _road_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _road_drag_id.is_empty() and not is_drafting_road():
			return false
		var at := _mouse_hit_at(motion.position)
		if not at.is_finite():
			return false
		if not _road_drag_id.is_empty():
			_road_pending_move = at
			return true
		_road_pending_preview = at
		return false
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		var hit := _mouse_hit_at(button.position)
		if button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			if is_drafting_road():
				if hit.is_finite():
					add_road_point(hit)
				finish_road()
				return true
			return false
		if button.button_index != MOUSE_BUTTON_LEFT:
			return false
		if not button.pressed:
			_end_road_drag()
			return true
		if not hit.is_finite():
			return true
		if is_drafting_road():
			add_road_point(hit)
			if button.double_click:
				finish_road()
			return true
		if not button.shift_pressed:
			var grabbed := road_point_at(hit)
			if not grabbed.is_empty():
				# JUG-162: el nodo queda elegido (RePág/AvPág lo suben o bajan; Supr lo quita).
				choose_road_point(str(grabbed["road_id"]), int(grabbed["index"]))
				_begin_road_drag(str(grabbed["road_id"]), int(grabbed["index"]))
				return true
			if button.ctrl_pressed:
				var under := road_at(hit)
				if not under.is_empty():
					# Un solo paso de deshacer para agregar el punto y arrastrarlo.
					var before := map.find_road(under).to_dict()
					_begin_road_drag(under, insert_road_point(under, hit, false), before)
					return true
		add_road_point(hit)
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				finish_road()
				return true
			KEY_ESCAPE:
				if not is_drafting_road():
					if chosen_road_point >= 0:
						choose_road_point(chosen_road_id, -1)
					else:
						choose_road("")
				cancel_road()
				return true
			KEY_PAGEUP, KEY_PAGEDOWN:
				var amount := ROAD_ELEVATION_STEP * (4.0 if key.shift_pressed else 1.0) * (1.0 if key.keycode == KEY_PAGEUP else -1.0)
				raise_road(amount)
				return true
			KEY_BACKSPACE:
				remove_last_road_point()
				return true
			KEY_DELETE:
				# JUG-162: con un nodo elegido, Supr quita ese nodo.
				if chosen_road_point >= 0 and not chosen_road_id.is_empty():
					delete_road_point(chosen_road_id, chosen_road_point)
					return true
				var at := _mouse_hit()
				var under := road_at(at) if at.is_finite() else ""
				if not under.is_empty():
					delete_road(under)
				return true
	return false


func _mouse_hit() -> Vector3:
	var viewport := get_viewport()
	if viewport == null or camera == null:
		return Vector3.INF
	# JUG-150: con el puntero sobre un panel no hay cursor ni pincel en el mapa.
	if viewport.gui_get_hovered_control() != null:
		return Vector3.INF
	return _mouse_hit_at(viewport.get_mouse_position())


## Punto del terreno bajo la posición de pantalla `screen`.
func _mouse_hit_at(screen: Vector2) -> Vector3:
	if camera == null or terrain == null:
		return Vector3.INF
	var cam := camera.camera
	return terrain.ray_hit(cam.project_ray_origin(screen), cam.project_ray_normal(screen))


# --- Vista de todo el mapa (JUG-185) -----------------------------------------------------------------

## Zona de la pantalla libre de paneles (donde se ve el mapa).
func _free_view_rect() -> Rect2:
	var view := get_viewport().get_visible_rect().size
	var free := hud.free_view_rect() if hud != null else Rect2(Vector2.ZERO, view)
	if free.size.x < 50.0 or free.size.y < 50.0:
		free = Rect2(Vector2.ZERO, view)
	return free


## Distancia de la cámara para ver el mapa entero en la zona libre de paneles.
func overview_distance() -> float:
	var view := get_viewport().get_visible_rect().size
	var free := _free_view_rect()
	var side := map.size_m * OVERVIEW_MARGIN
	return camera.fit_distance(side * view.x / free.size.x, side * view.y / free.size.y)


## El alejamiento máximo de la rueda es la vista de todo el mapa (nunca menos que en la partida).
func _fit_max_distance() -> void:
	camera.max_distance = maxf(TacticalCamera.MAX_DISTANCE, overview_distance())
	_view_size = get_viewport().get_visible_rect().size


## Pone la cámara mirando el mapa entero desde arriba, con el norte (−Z) arriba.
func view_whole_map() -> void:
	_fit_max_distance()
	camera.reset_view()
	camera.distance = camera.max_distance
	# El centro del mapa, en el centro de la zona libre (no tapado por el panel de la derecha).
	var view := get_viewport().get_visible_rect().size
	var offset := _free_view_rect().get_center() - view * 0.5
	var meters_per_px := 2.0 * camera.distance * tan(deg_to_rad(TacticalCamera.FOV_DEG) * 0.5) / view.y
	camera.center_on(Vector3(-offset.x * meters_per_px, 0.0, -offset.y * meters_per_px))
	_update_view_range()


func is_overview() -> bool:
	return not _overview_return.is_empty() and camera.distance >= camera.max_distance - 0.5


## «Ver todo el mapa» (tecla Inicio): la primera vez va a la vista de todo el mapa; otra vez, vuelve a
## donde estaba la cámara.
func toggle_overview() -> void:
	if is_overview():
		camera.position = _overview_return["position"]
		camera.rotation.y = float(_overview_return["yaw"])
		camera.tilt_degrees = float(_overview_return.get("tilt", 0.0))
		camera.distance = minf(float(_overview_return["distance"]), camera.max_distance)
		_overview_return = {}
		_say("Vuelta a la vista de antes.")
	else:
		_overview_return = {"position": camera.position, "yaw": camera.rotation.y, "tilt": camera.tilt_degrees, "distance": camera.distance}
		view_whole_map()
		_say("Todo el mapa (%d m). Inicio otra vez: volver a donde estabas." % map.size_m)
	_update_view_range()
	if hud != null:
		hud.refresh_overview_button()


## Plano lejano, plano cercano y sombras según lo lejos que está la cámara (solo al cambiar).
func _update_view_range() -> void:
	var view := get_viewport().get_visible_rect().size
	if view != _view_size and map != null:
		_fit_max_distance()
	var distance := camera.distance
	if is_equal_approx(distance, _view_distance):
		return
	_view_distance = distance
	var cam := camera.camera
	var reach := distance * 1.5 + (float(map.size_m) if map != null else 0.0)
	cam.far = maxf(VIEW_FAR_MIN, reach)
	cam.near = clampf(distance * 0.002, 0.05, 2.0)
	if _sun != null:
		_sun.shadow_enabled = distance <= SHADOW_OFF_DISTANCE
		_sun.directional_shadow_max_distance = camera.shadow_reach()


# --- Imagen de fondo para calcar (JUG-185) -------------------------------------------------------------

const BACKDROP_LABELS: Dictionary = {"x": "Mover imagen de fondo", "z": "Mover imagen de fondo", "yaw": "Girar imagen de fondo",
	"width": "Escalar imagen de fondo"}


## Carga una imagen del disco como fondo del mapa (centrada y del ancho del mapa). true si se cargó.
func load_backdrop(path: String) -> bool:
	var problem := backdrop.read_file(path)
	if not problem.is_empty():
		_say("No se pudo cargar la imagen «%s»: %s." % [path.get_file(), problem])
		# La imagen anterior (si había) sigue: se vuelve a leer del disco.
		backdrop.open(map)
		return false
	var before := map.backdrop.duplicate()
	var settings := backdrop.fitted_settings(before)
	backdrop.adopt(settings)
	map.backdrop = settings
	history.record_backdrop("Poner imagen de fondo", before, settings)
	backdrop.refresh()
	_say("Imagen «%s» (%d × %d px) puesta sobre todo el mapa. Arrastrala para moverla y calibrá la escala con dos puntos." % [
		path.get_file(), backdrop.image_size.x, backdrop.image_size.y])
	if hud != null:
		hud.refresh_backdrop()
	return true


func remove_backdrop() -> void:
	if map.backdrop.is_empty():
		return
	var before := map.backdrop.duplicate()
	map.backdrop = {}
	history.record_backdrop("Quitar imagen de fondo", before, {})
	backdrop.clear_calibration()
	backdrop.refresh()
	_say("Imagen de fondo quitada (Ctrl+Z la devuelve).")
	if hud != null:
		hud.refresh_backdrop()


## Cambia un dato de la imagen. Posición, giro y tamaño se deshacen (un paso por arrastre o deslizador);
## transparencia y visible son de la vista (se guardan, pero no entran en deshacer, como ocultar capas).
func set_backdrop_value(key: String, value: Variant) -> void:
	if map.backdrop.is_empty():
		return
	var before := map.backdrop.duplicate()
	var settings := map.backdrop.duplicate()
	if key == "width":
		# El alto sigue al ancho (la imagen no se deforma).
		var aspect := float(settings["height"]) / maxf(float(settings["width"]), 0.001)
		settings["width"] = float(value)
		settings["height"] = float(value) * aspect
	else:
		settings[key] = value
	map.backdrop = MapData.normalize_backdrop(settings)
	if map.backdrop == before:
		return
	if key in ["opacity", "visible"]:
		_mark_dirty()
	else:
		history.record_backdrop(str(BACKDROP_LABELS.get(key, "Mover imagen de fondo")), before, map.backdrop)
	backdrop.refresh()
	if hud != null and key != "opacity":
		hud.refresh_backdrop()


## Vuelve a poner la imagen centrada, derecha y del ancho del mapa.
func fit_backdrop_to_map() -> void:
	if map.backdrop.is_empty():
		return
	var before := map.backdrop.duplicate()
	var aspect := float(before["height"]) / maxf(float(before["width"]), 0.001)
	var width := float(map.size_m) if aspect <= 1.0 else map.size_m / aspect
	var settings := before.duplicate()
	settings.merge({"x": 0.0, "z": 0.0, "yaw": 0.0, "width": width, "height": width * aspect}, true)
	map.backdrop = MapData.normalize_backdrop(settings)
	history.record_backdrop("Ajustar imagen al mapa", before, map.backdrop)
	backdrop.refresh()
	if hud != null:
		hud.refresh_backdrop()


## Calibrar: lo que hay entre los dos puntos marcados pasa a medir `meters`. true si se pudo.
func apply_backdrop_calibration(meters: float) -> bool:
	var settings := backdrop.calibrated_settings(meters)
	if settings.is_empty():
		_say("Para calibrar: marcá dos puntos sobre la imagen (clic, clic) y escribí los metros reales entre ellos.")
		return false
	var before := map.backdrop.duplicate()
	var measured := backdrop.marked_distance()
	map.backdrop = settings
	history.record_backdrop("Calibrar escala de la imagen", before, settings)
	backdrop.clear_calibration()
	backdrop.refresh()
	backdrop_mode = "move"
	_say("Escala calibrada: lo que medía %.1f m ahora mide %.1f m. La imagen cubre %.0f × %.0f m." % [
		measured, meters, float(settings["width"]), float(settings["height"])])
	if hud != null:
		hud.refresh_backdrop()
	return true


func set_backdrop_mode(mode: String) -> void:
	backdrop_mode = mode
	_backdrop_drag = Vector3.INF
	if mode != "calibrate" and backdrop != null:
		backdrop.clear_calibration()
	if hud != null:
		hud.refresh_backdrop()


func _after_backdrop_step() -> void:
	backdrop.refresh()
	if hud != null:
		hud.refresh_backdrop()


## Entrada del ratón en la página Calco. true si la usó.
func _backdrop_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var hit := _mouse_hit()
		if (event as InputEventMouseButton).pressed:
			if not hit.is_finite():
				return true
			if backdrop_mode == "calibrate":
				var count := backdrop.mark(hit)
				if count == 2:
					_say("Entre los dos puntos hay %.1f m en el mapa. Escribí en el panel cuántos metros son en la realidad y tocá «Aplicar escala»." % backdrop.marked_distance())
				else:
					_say("Primer punto marcado. Hacé clic en el segundo punto (por ejemplo, la otra punta de una calle que conozcas).")
				if hud != null:
					hud.refresh_backdrop()
			elif backdrop.has_image():
				_backdrop_drag = hit
				_backdrop_drag_before = map.backdrop.duplicate()
		else:
			_backdrop_drag = Vector3.INF
			if not _backdrop_drag_before.is_empty():
				history.record_backdrop("Mover imagen de fondo", _backdrop_drag_before, map.backdrop.duplicate())
				_backdrop_drag_before = {}
		return true
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		if backdrop_mode == "calibrate":
			set_backdrop_mode("move")
			_say("Calibración cancelada.")
			return true
	return false


## Arrastrar la imagen: sigue al punto del terreno bajo el ratón (al soltar queda un solo deshacer).
func _drag_backdrop(hit: Vector3) -> void:
	var delta := hit - _backdrop_drag
	if Vector2(delta.x, delta.z).length() < 0.01:
		return
	map.backdrop["x"] = float(map.backdrop["x"]) + delta.x
	map.backdrop["z"] = float(map.backdrop["z"]) + delta.z
	_backdrop_drag = hit
	backdrop.refresh()
	if hud != null:
		hud.refresh_backdrop()

# --- Escena y presentación -----------------------------------------------------------------------

func _build_scene() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	_sun = sun
	terrain = MapTerrain.new()
	terrain.name = "Terrain"
	# JUG-163: la colisión del terreno se pone al día al dejar de cambiarlo (RePág, deslizadores).
	terrain.collision_delay_frames = TERRAIN_COLLISION_DELAY
	# JUG-185: la imagen de fondo se proyecta solo sobre el terreno.
	terrain.chunk_layers = 1 | MapBackdrop.RECEIVER_LAYER
	add_child(terrain)
	roads = RoadNetwork.new()
	roads.trench_cutouts_changed.connect(_on_trench_cutouts_changed)
	roads.name = "Roads"
	add_child(roads)
	_road_markers = MultiMeshInstance3D.new()
	_road_markers.name = "RoadMarkers"
	var marker_mm := MultiMesh.new()
	marker_mm.transform_format = MultiMesh.TRANSFORM_3D
	marker_mm.use_colors = true
	var marker := SphereMesh.new()
	marker.radius = 0.35
	marker.height = 0.7
	var marker_material := StandardMaterial3D.new()
	marker_material.albedo_color = Color.WHITE
	marker_material.vertex_color_use_as_albedo = true
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_material.no_depth_test = true
	marker.material = marker_material
	marker_mm.mesh = marker
	_road_markers.multimesh = marker_mm
	add_child(_road_markers)
	_build_earth_preview()
	camera = TacticalCamera.new()
	camera.name = "TacticalCamera"
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.far = VIEW_FAR_MIN
	cam.current = true
	camera.add_child(cam)
	camera.overview_pitch_deg = OVERVIEW_PITCH_DEG
	add_child(camera)
	backdrop = MapBackdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	_spawn_markers = Node3D.new()
	_spawn_markers.name = "SpawnMarkers"
	add_child(_spawn_markers)
	_objects_root = Node3D.new()
	_objects_root.name = "Objects"
	add_child(_objects_root)
	_selection_ring = MeshInstance3D.new()
	_selection_ring.name = "SelectionRing"
	_selection_ring.mesh = _ring_mesh()
	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.albedo_color = Color(0.3, 1.0, 1.0)
	ring_material.no_depth_test = true
	_selection_ring.material_override = ring_material
	_selection_ring.visible = false
	add_child(_selection_ring)
	_group_rings = Node3D.new()
	_group_rings.name = "GroupRings"
	add_child(_group_rings)
	_fence_preview = MeshInstance3D.new()
	_fence_preview.name = "FencePreview"
	_fence_preview.mesh = BoxMesh.new()
	var fence_material := StandardMaterial3D.new()
	fence_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fence_material.albedo_color = Color(1.0, 0.85, 0.3, GHOST_ALPHA)
	_fence_preview.material_override = fence_material
	_fence_preview.visible = false
	add_child(_fence_preview)
	_build_gizmo()
	_cursor = MeshInstance3D.new()
	_cursor.name = "BrushCursor"
	_cursor.mesh = _ring_mesh()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1, 0.95, 0.4)
	material.no_depth_test = true
	_cursor.material_override = material
	add_child(_cursor)
	ruler = MapRuler.new()
	ruler.name = "Ruler"
	ruler.visible = false
	add_child(ruler)
	viewshed = MapViewshed.new()
	viewshed.name = "Viewshed"
	add_child(viewshed)
	cover_map = MapCoverMap.new()
	cover_map.name = "CoverMap"
	add_child(cover_map)
	_build_stamp_preview()
	_build_plot_preview()
	# Con la visión puesta, cada cambio del mapa la recalcula.
	history.changed.connect(func() -> void:
		if viewshed.is_active():
			request_viewshed()
		if cover_map.is_active():
			request_cover())


func _build_gizmo() -> void:
	_gizmo = Node3D.new()
	_gizmo.name = "Gizmo"
	_gizmo.visible = false
	add_child(_gizmo)
	var arrow_material := StandardMaterial3D.new()
	arrow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow_material.albedo_color = Color(0.35, 1.0, 0.35)
	arrow_material.no_depth_test = true
	arrow_material.render_priority = 2
	_gizmo_arrow = Node3D.new()
	_gizmo_arrow.name = "HeightArrow"
	_gizmo.add_child(_gizmo_arrow)
	var shaft := MeshInstance3D.new()
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.07
	shaft_mesh.bottom_radius = 0.07
	shaft_mesh.height = GIZMO_ARROW_LENGTH
	shaft.mesh = shaft_mesh
	shaft.position.y = GIZMO_ARROW_LENGTH * 0.5
	shaft.material_override = arrow_material
	_gizmo_arrow.add_child(shaft)
	for tip_y: float in [GIZMO_ARROW_LENGTH, 0.0]:
		var tip := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.25
		cone.height = 0.5
		tip.mesh = cone
		tip.position.y = tip_y
		if tip_y == 0.0:
			tip.rotation_degrees.x = 180.0
		tip.material_override = arrow_material
		_gizmo_arrow.add_child(tip)
	_gizmo_ring = MeshInstance3D.new()
	_gizmo_ring.name = "YawRing"
	_gizmo_ring.mesh = _ring_mesh()
	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.albedo_color = Color(1.0, 0.4, 0.9)
	ring_material.no_depth_test = true
	_gizmo_ring.material_override = ring_material
	_gizmo.add_child(_gizmo_ring)


## Edificio elegido (casa o bodega), o null.
func selected_building() -> MapData.MapObject:
	var item := selected_object()
	return item if item != null and MapObjectBuilder.is_building(item) else null


## JUG-102: altura de la base del edificio elegido (una operación del historial).
func set_selected_height(height: float) -> void:
	var item := selected_building()
	if item == null or not is_finite(height) or _blocked(layer_of_object(item)):
		return
	var before := item.to_dict()
	item.y = height
	history.record_object_change(before, item.to_dict())
	_refresh_object(item)


## JUG-102: giro del objeto elegido, en grados (una operación del historial).
func set_selected_yaw(degrees: float) -> void:
	var item := selected_object()
	if item == null or _blocked(layer_of_object(item)):
		return
	var before := item.to_dict()
	item.yaw_degrees = fposmod(degrees, 360.0)
	history.record_object_change(before, item.to_dict())
	_refresh_object(item)


## JUG-102: vuelve a asentar el edificio elegido sobre el terreno de debajo.
func reseat_selected() -> void:
	var item := selected_building()
	if item == null or _blocked(layer_of_object(item)):
		return
	var before := item.to_dict()
	_reseat(item)
	history.record_object_change(before, item.to_dict())
	_refresh_object(item)


## Punto del eje vertical que pasa por `axis_point` más cercano al rayo (su altura).
static func axis_height(axis_point: Vector3, origin: Vector3, direction: Vector3) -> float:
	var w0 := axis_point - origin
	var b := Vector3.UP.dot(direction)
	var c := direction.dot(direction)
	var d := Vector3.UP.dot(w0)
	var e := direction.dot(w0)
	var denominator := c - b * b
	if absf(denominator) < 1e-6:
		return axis_point.y
	return axis_point.y + (b * e - c * d) / denominator


## Ángulo (convenio del giro de los objetos) del punto del rayo a la altura `height` alrededor de
## `center`. NAN si el rayo no baja hasta esa altura.
static func ring_angle(center: Vector3, height: float, origin: Vector3, direction: Vector3) -> float:
	if absf(direction.y) < 1e-6:
		return NAN
	var t := (height - origin.y) / direction.y
	if t < 0.0:
		return NAN
	var point := origin + direction * t
	return atan2(-(point.z - center.z), point.x - center.x)


func _gizmo_center() -> Vector3:
	var item := selected_building()
	return Vector3(item.x, MapObjectBuilder.floor_level(map, item), item.z) if item != null else Vector3.INF


func _gizmo_radius(item: MapData.MapObject) -> float:
	return MapObjectBuilder.footprint_half(item).length() + 1.2


## ¿Agarra el ratón un eje? Empieza a arrastrarlo.
func _grab_gizmo(mouse: Vector2) -> bool:
	var item := selected_building()
	if item == null or not _gizmo.visible:
		return false
	var cam := camera.camera
	var origin := cam.project_ray_origin(mouse)
	var direction := cam.project_ray_normal(mouse)
	var base := _gizmo_arrow.global_position
	var from := cam.unproject_position(base)
	var to := cam.unproject_position(base + Vector3.UP * GIZMO_ARROW_LENGTH)
	var center := _gizmo_center()
	if Geometry2D.get_closest_point_to_segment(mouse, from, to).distance_to(mouse) < GIZMO_PICK_PX:
		_gizmo_mode = GizmoMode.HEIGHT
		_gizmo_grab = axis_height(base, origin, direction)
		_gizmo_start = MapObjectBuilder.base_height(map, item)
	else:
		var radius := _gizmo_radius(item)
		var near := INF
		for i in 64:
			var angle := TAU * i / 64.0
			var point := cam.unproject_position(center + Vector3(cos(angle), 0, sin(angle)) * radius)
			near = minf(near, point.distance_to(mouse))
		if near > GIZMO_PICK_PX:
			return false
		_gizmo_mode = GizmoMode.YAW
		_gizmo_grab = ring_angle(center, center.y, origin, direction)
		_gizmo_start = item.yaw_degrees
		if is_nan(_gizmo_grab):
			_gizmo_mode = GizmoMode.NONE
			return false
	_gizmo_before = item.to_dict()
	return true


## Mientras se arrastra un eje: solo se mueve el nodo; al soltar se rehace el edificio.
func _drag_gizmo(mouse: Vector2, free: bool) -> void:
	var item := selected_building()
	if item == null:
		_gizmo_mode = GizmoMode.NONE
		return
	var cam := camera.camera
	var origin := cam.project_ray_origin(mouse)
	var direction := cam.project_ray_normal(mouse)
	if _gizmo_mode == GizmoMode.HEIGHT:
		var height := _gizmo_start + axis_height(_gizmo_arrow.global_position, origin, direction) - _gizmo_grab
		item.y = height if free else snappedf(height, HEIGHT_SNAP)
	else:
		var center := _gizmo_center()
		var angle := ring_angle(center, center.y, origin, direction)
		if is_nan(angle):
			return
		var yaw := _gizmo_start + rad_to_deg(angle - _gizmo_grab)
		item.yaw_degrees = fposmod(yaw if free else snappedf(yaw, YAW_SNAP_DEG), 360.0)
	var node := _objects_root.get_node_or_null(NodePath(item.object_id)) as Node3D
	if node != null:
		node.position = Vector3(item.x, MapObjectBuilder.base_height(map, item), item.z)
		node.rotation_degrees.y = item.yaw_degrees
	_place_gizmo(item)
	_sync_building_fields(item)


func _release_gizmo() -> void:
	if _gizmo_mode == GizmoMode.NONE:
		return
	_gizmo_mode = GizmoMode.NONE
	var item := selected_building()
	if item != null:
		history.record_object_change(_gizmo_before, item.to_dict())
		_refresh_object(item)


func _place_gizmo(item: MapData.MapObject) -> void:
	_gizmo.visible = item != null and MapObjectBuilder.is_building(item)
	if not _gizmo.visible:
		return
	var level := MapObjectBuilder.floor_level(map, item)
	var top := MapObjectBuilder.base_height(map, item) + MapObjectBuilder.layout_of(item).top_height() + 1.5
	_gizmo_arrow.global_position = Vector3(item.x, top, item.z)
	_gizmo_ring.global_position = Vector3(item.x, level, item.z)
	_gizmo_ring.scale = Vector3.ONE * _gizmo_radius(item)


func _sync_building_fields(item: MapData.MapObject) -> void:
	if _height_box == null:
		return
	var building := item != null and MapObjectBuilder.is_building(item)
	_height_box.editable = building
	_yaw_box.editable = item != null
	if building:
		_height_box.set_value_no_signal(MapObjectBuilder.base_height(map, item))
	if item != null:
		_yaw_box.set_value_no_signal(item.yaw_degrees)


static func _ring_mesh() -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 49:
		var angle := TAU * i / 48.0
		mesh.surface_add_vertex(Vector3(cos(angle), 0, sin(angle)))
	mesh.surface_end()
	return mesh


func _refresh_spawns() -> void:
	# Fuera del árbol ya: si no, el marcador nuevo no podría llevar el ID como nombre.
	for child in _spawn_markers.get_children():
		_spawn_markers.remove_child(child)
		child.queue_free()
	for spawn in map.spawns:
		var marker := MeshInstance3D.new()
		marker.name = spawn.spawn_id
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = 1.2
		mesh.height = 2.5
		marker.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = FACTION_COLORS.get(spawn.faction_id, Color.WHITE)
		marker.material_override = material
		marker.position = map.on_ground(Vector3(spawn.x, 0, spawn.z)) + Vector3.UP * 1.25
		# Una flecha hacia donde mira el escuadrón.
		var arrow := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.3, 0.3, 3.0)
		arrow.mesh = box
		arrow.material_override = material
		arrow.position = spawn.facing() * 1.5 + Vector3.DOWN * 1.0
		arrow.rotation.y = deg_to_rad(spawn.yaw_degrees)
		marker.add_child(arrow)
		_spawn_markers.add_child(marker)


## Rehace todos los objetos (al abrir, deshacer, pintar el terreno…).
## JUG-176 (D390): el terreno, recortado por las plantas y por las trincheras (las que arma RoadNetwork).
func _apply_terrain_cutouts() -> void:
	if terrain == null or map == null:
		return
	var list := MapObjectBuilder.cutouts(map)
	if roads != null:
		list.append_array(roads.trench_cutouts)
		roads.queue_trenches()
	terrain.set_cutouts(list)


func _on_trench_cutouts_changed() -> void:
	if terrain == null or map == null:
		return
	var list := MapObjectBuilder.cutouts(map)
	list.append_array(roads.trench_cutouts)
	terrain.set_cutouts(list)


## JUG-186 (rendimiento): pone los nodos de los objetos al día con `map.objects` rehaciendo solo lo que
## cambió (antes se tiraban y rehacían todos en cada clic: 1,3 s con 1000 objetos):
## - un objeto nuevo, o cuyos datos de construcción cambiaron (firma distinta), se construye;
## - uno que ya no está en el mapa se quita;
## - con `terrain_area` (vértices) o `whole_terrain`: el terreno cambió debajo; los objetos que lo pisan
##   se reasientan (casas, campos minados y pozos, que se dibujan sobre el terreno, se rehacen);
## - las plantas que recortan el terreno y las trincheras se rehacen solo si cambió un edificio, un pozo o
##   el terreno.
## La visibilidad por capas se aplica a todos (una pasada barata: mover de capa no reconstruye).
func _refresh_objects(terrain_area: Rect2i = Rect2i(), whole_terrain: bool = false) -> void:
	if map == null or _objects_root == null:
		return
	var touched := Rect2()
	var has_area := terrain_area.size != Vector2i.ZERO and not whole_terrain
	if has_area:
		var a := map.vertex_position(terrain_area.position.x, terrain_area.position.y)
		var b := map.vertex_position(terrain_area.end.x, terrain_area.end.y)
		touched = Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)).grow(MapData.CELL_M)
	var keep := {}
	var cuts := false
	var changed := whole_terrain or has_area
	var layers := {}
	for item in map.objects:
		var id := item.object_id
		keep[id] = true
		var node: Node3D = _object_nodes.get(id)
		if node != null and not is_instance_valid(node):
			node = null
		if node == null or int(_object_sigs.get(id, 0)) != _object_signature(item):
			cuts = _shapes_terrain(item) or cuts
			changed = true
			node = _build_object_node(item)
		elif whole_terrain or (has_area and _footprint_rect(item).intersects(touched)):
			if _follows_terrain_shape(item):
				cuts = _shapes_terrain(item) or cuts
				node = _build_object_node(item)
			else:
				node.position = Vector3(item.x, MapObjectBuilder.base_height(map, item), item.z)
		if node != null:
			node.visible = _object_visible(item, layers)
	for child in _objects_root.get_children():
		if not keep.has(String(child.name)):
			cuts = cuts or bool(_object_terrain_kind.get(String(child.name), true))
			changed = true
			_drop_object_node(child)
	if cuts:
		_apply_terrain_cutouts()
	elif changed and roads != null:
		# JUG-179: las trincheras esquivan árboles, muros y vallas: cualquier objeto puede cambiarlas.
		roads.queue_trenches()
	# Apariciones, caminos y pasto (como antes; los objetos ya están).
	_apply_layer_visibility(false)
	_refresh_selection()


## JUG-186: objetos nuevos (colocar, valla, pegar, plantilla): solo se construyen esos. Si el árbol de
## nodos no coincide con el mapa (algo cambió por otro lado), lo pone al día entero (_refresh_objects).
func _add_object_nodes(items: Array[MapData.MapObject]) -> void:
	var cuts := false
	for item in items:
		if map.find_object(item.object_id) == null:
			continue
		cuts = _shapes_terrain(item) or cuts
		var node := _build_object_node(item)
		if node != null:
			node.visible = is_layer_visible(map.layer_of_object(item))
	if _objects_root.get_child_count() != map.objects.size():
		_refresh_objects()
		return
	_after_object_change(cuts)
	_refresh_selection()


## JUG-186: quita los nodos de los objetos `ids` (ya sacados del mapa), sin tocar los demás.
func _remove_object_nodes(ids: Array[String]) -> void:
	var cuts := false
	for id in ids:
		var node := _objects_root.get_node_or_null(NodePath(id))
		if node != null:
			cuts = cuts or bool(_object_terrain_kind.get(id, true))
			_drop_object_node(node)
	if _objects_root.get_child_count() != map.objects.size():
		_refresh_objects()
		return
	_after_object_change(cuts)
	_refresh_selection()


## Construye (o rehace) el nodo de `item` y guarda su firma. La casa elegida queda sin techo.
func _build_object_node(item: MapData.MapObject) -> Node3D:
	var old := _objects_root.get_node_or_null(NodePath(item.object_id))
	if old != null:
		_drop_object_node(old)
	var node := MapObjectBuilder.add(_objects_root, map, item, false)
	object_builds += 1
	if node != null:
		_object_nodes[item.object_id] = node
	_object_sigs[item.object_id] = _object_signature(item)
	_object_terrain_kind[item.object_id] = _shapes_terrain(item)
	var house := MapObjectBuilder.building_of(node) if node != null else null
	if house != null:
		var roofless := item.object_id == selected_id and not selected_id.is_empty()
		house.set_roof_hidden(roofless)
		if roofless:
			_roofless_id = selected_id
	return node


## Tras cambiar objetos sueltos: un edificio cambia las plantas que recortan el terreno; cualquier objeto
## puede cambiar las trincheras (JUG-179: esquivan árboles, muros y vallas).
func _after_object_change(buildings: bool) -> void:
	if buildings:
		_apply_terrain_cutouts()
	elif roads != null:
		roads.queue_trenches()


## ¿Se ve `item`? (su capa y los grupos de encima). `cache`: capa resuelta y visibilidad por clave, para una
## pasada sobre muchos objetos (las capas no cambian en medio).
func _object_visible(item: MapData.MapObject, cache: Dictionary) -> bool:
	var key := item.layer_id + "|" + item.definition_id
	if not cache.has(key):
		cache[key] = is_layer_visible(map.layer_of_object(item))
	return cache[key]


func _drop_object_node(node: Node) -> void:
	var id := String(node.name)
	if _object_nodes.get(id) == node:
		_object_nodes.erase(id)
	_object_sigs.erase(id)
	_object_terrain_kind.erase(id)
	if _roofless_id == id:
		_roofless_id = ""
	_objects_root.remove_child(node)
	node.queue_free()


## Tira todos los nodos de objetos (al abrir otro mapa: los IDs se repiten entre mapas).
func _clear_object_nodes() -> void:
	for child in _objects_root.get_children():
		_drop_object_node(child)


## Lo que cambia la construcción del nodo de un objeto (no la capa: esa solo lo oculta).
static func _object_signature(item: MapData.MapObject) -> int:
	return hash([item.definition_id, item.x, item.z, item.yaw_degrees, item.y if is_finite(item.y) else -1.0e30, item.params])


## ¿Su dibujo depende del terreno de debajo además de la altura de la base? (la casa: cimiento y escalones;
## el campo minado: estacas; el pozo: su contorno).
static func _follows_terrain_shape(item: MapData.MapObject) -> bool:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	return definition != null and (MapObjectBuilder.is_building_kind(definition.kind) or definition.kind in ["minefield", "trench"])


## ¿Recorta el terreno o cambia las trincheras? (edificios: plantas; pozos y posiciones: trincheras).
static func _shapes_terrain(item: MapData.MapObject) -> bool:
	var definition := MapObjectCatalog.get_definition(item.definition_id)
	return definition == null or MapObjectBuilder.is_building_kind(definition.kind) or definition.kind in ["trench", "position"]


## Rectángulo en planta que cubre la huella girada de `item`.
static func _footprint_rect(item: MapData.MapObject) -> Rect2:
	var reach := MapObjectBuilder.footprint_half(item).length()
	return Rect2(Vector2(item.x - reach, item.z - reach), Vector2(reach, reach) * 2.0)


## Rehace solo `item` (al soltar un arrastre, cambiar un parámetro, la capa...).
func _refresh_object(item: MapData.MapObject) -> void:
	var node := _build_object_node(item)
	if node != null:
		node.visible = is_layer_visible(map.layer_of_object(item))
	_after_object_change(_shapes_terrain(item))
	_refresh_selection()


func _refresh_selection() -> void:
	var item := selected_object()
	_selection_ring.visible = item != null
	# WB-3: la casa elegida, sin techo (para ver y pintar sus paredes por dentro). JUG-186: solo cambian la
	# que lo pierde y la que lo gana (antes se recorrían todas las casas en cada clic).
	var roofless := item.object_id if item != null else ""
	if roofless != _roofless_id:
		var previous := _objects_root.get_node_or_null(NodePath(_roofless_id)) if not _roofless_id.is_empty() else null
		var previous_house := MapObjectBuilder.building_of(previous) if previous != null else null
		if previous_house != null:
			previous_house.set_roof_hidden(false)
		_roofless_id = ""
		var chosen := _objects_root.get_node_or_null(NodePath(roofless)) if not roofless.is_empty() else null
		var chosen_house := MapObjectBuilder.building_of(chosen) if chosen != null else null
		if chosen_house != null:
			chosen_house.set_roof_hidden(true)
			_roofless_id = roofless
	_sync_house_lists(selected_house())
	if _gizmo != null:
		_place_gizmo(item if selected_ids.size() <= 1 else null)
	_sync_building_fields(item)
	_refresh_group_rings()
	if hud != null:
		hud.on_selection_changed()
	if item == null:
		return
	var half := MapObjectBuilder.footprint_half(item)
	_selection_ring.position = map.on_ground(Vector3(item.x, 0, item.z)) + Vector3.UP * 0.1
	_selection_ring.scale = Vector3.ONE * (half.length() + 0.4)


## Vista previa transparente del objeto que se va a colocar.
func _update_ghost(hit: Vector3) -> void:
	var showing := tool == Tool.PLACE_OBJECT and hit.is_finite()
	var key := "%s:%s:%d:%s:%s:%d:%s:%s" % [object_definition_id, place_yaw, house_seed, wall_texture, floor_texture, house_floors,
		house_damage, house_style]
	# JUG-175: las obras de tierra se dibujan sobre el terreno de donde están: se rehacen al moverse.
	if showing and is_earthwork(object_definition_id):
		key += ":%.1f:%.1f" % [snappedf(hit.x, 0.5), snappedf(hit.z, 0.5)]
	if _ghost != null and (not showing or key != _ghost_key):
		_ghost.queue_free()
		_ghost = null
	if not showing:
		return
	var item := MapData.MapObject.new()
	item.object_id = "Ghost"
	item.definition_id = object_definition_id
	item.x = hit.x
	item.z = hit.z
	item.yaw_degrees = place_yaw
	item.params = _params_for(object_definition_id)
	# JUG-320: el refugio se ve ya pegado a la trinchera.
	var known := MapObjectCatalog.get_definition(object_definition_id)
	if known != null and known.kind == "shelter":
		var spot := TrenchShelters.fit(roads.editor_trenches, hit, ShelterKind.by_object(object_definition_id))
		if not spot.is_empty():
			hit = spot["point"]
			item.x = hit.x
			item.z = hit.z
			item.yaw_degrees = spot["yaw"]
	if _ghost == null and known != null and known.kind == "position":
		_ghost = _position_ghost(object_definition_id, snap_point(hit), place_yaw)
		_ghost_key = key
		return
	elif known != null and known.kind == "position":
		return
	if _ghost == null:
		_ghost = MapObjectBuilder.add(self, map, item, false)
		if _ghost == null:
			return
		_ghost_key = key
		for body in _ghost.find_children("*", "CollisionObject3D", true, false) + [_ghost]:
			if body is CollisionObject3D:
				(body as CollisionObject3D).collision_layer = 0
		for mesh in _ghost.find_children("*", "MeshInstance3D", true, false):
			HouseSurfaces.ghost(mesh as MeshInstance3D, GHOST_ALPHA)
	_ghost.position = Vector3(hit.x, MapObjectBuilder.base_height(map, item), hit.z)
	if known != null and known.kind == "shelter":
		_ghost.rotation_degrees.y = item.yaw_degrees


## JUG-175: vista previa de una posición preparada: sus piezas, transparentes, donde quedarían.
func _position_ghost(definition_id: String, at: Vector3, yaw_deg: float) -> Node3D:
	var root := Node3D.new()
	root.name = "PositionGhost"
	add_child(root)
	var turn := deg_to_rad(yaw_deg)
	var n := 0
	for entry: Dictionary in position_entries(definition_id):
		var item := MapData.MapObject.new()
		item.object_id = "PositionGhost%d" % n
		n += 1
		item.definition_id = str(entry["definition_id"])
		var offset := Vector3(float(entry["dx"]), 0, float(entry["dz"])).rotated(Vector3.UP, turn)
		item.x = at.x + offset.x
		item.z = at.z + offset.z
		item.yaw_degrees = fposmod(float(entry["yaw_degrees"]) + yaw_deg, 360.0)
		item.params = (entry["params"] as Dictionary).duplicate(true)
		var node := MapObjectBuilder.add(root, map, item, false)
		if node != null:
			_ghostify(node)
	return root


func _refresh_spawn_heights() -> void:
	for marker in _spawn_markers.get_children():
		var spawn := map.find_spawn(marker.name)
		if spawn != null:
			(marker as Node3D).position = map.on_ground(Vector3(spawn.x, 0, spawn.z)) + Vector3.UP * 1.25


## JUG-150 (D344): el HUD (encabezado, barra de herramientas, capas, inspector, historial y barra de
## estado) lo arma MapEditorHud y pone sus controles en los campos de este nodo que usan las operaciones.
func _build_ui() -> void:
	hud = MapEditorHud.new()
	hud.name = "EditorUI"
	add_child(hud)
	hud.build(self)


## Desplegable de texturas: primero las de paredes (categoría «wall»), luego las demás. La primera
## opción (`empty_label`) es «sin textura». Llama a `on_pick` con el ID (vacío para la primera).
func _texture_list(empty_label: String, on_pick: Callable, ground_first: bool = false) -> OptionButton:
	var list := OptionButton.new()
	list.add_item(empty_label)
	list.set_item_metadata(0, "")
	var ordered: Array[String] = []
	# Paredes primero para casas; para el suelo, las de pared al final.
	if not ground_first:
		ordered = TextureLibrary.ids("wall")
	for id in TextureLibrary.ids():
		if not ordered.has(id) and (not ground_first or TextureLibrary.get_entry(id).category != "wall"):
			ordered.append(id)
	if ground_first:
		for id in TextureLibrary.ids("wall"):
			ordered.append(id)
	for id in ordered:
		var entry := TextureLibrary.get_entry(id)
		list.add_item("%s (%s)" % [entry.display_name(), "procedural" if entry.procedural else entry.category])
		list.set_item_metadata(list.item_count - 1, id)
	list.item_selected.connect(func(index: int) -> void: on_pick.call(str(list.get_item_metadata(index))))
	return list


## Los desplegables muestran lo de la casa elegida.
func _sync_house_lists(item: MapData.MapObject) -> void:
	if _wall_list == null or item == null:
		return
	_seed_box.set_value_no_signal(int(item.params.get("seed", house_seed)))
	_select_texture(_style_list, MapObjectBuilder.house_style(item))
	_floors_list.select(MapObjectBuilder.house_floors(item) - 1)
	if _type_list != null:
		_select_texture(_type_list, MapObjectBuilder.house_kind(item))
	_select_texture(_damage_list, MapObjectBuilder.house_damage(item))
	_select_texture(_wall_list, str(item.params.get("wall_texture", "")))
	_select_texture(_floor_list, str(item.params.get("floor_texture", "")))


static func _select_texture(list: OptionButton, texture_id: String) -> void:
	for i in list.item_count:
		if str(list.get_item_metadata(i)) == texture_id:
			list.select(i)
			return


func _refresh_layers_label() -> void:
	if _layers_label != null:
		var names: Array[String] = []
		for id in map.ground_layers:
			var entry := TextureLibrary.get_entry(id)
			names.append(entry.display_name() if entry != null else id)
		_layers_label.text = "Suelo del mapa: %s (máx. %d)" % [", ".join(names) if not names.is_empty() else "sin texturas",
			MapData.MAX_GROUND_LAYERS]


## JUG-144: gira el suelo elegido (si ya está en el mapa). No entra en deshacer.
func set_ground_angle(degrees: float) -> void:
	var layer := map.ground_layer_index(ground_texture, false) if not ground_texture.is_empty() else -1
	if layer < 0:
		return
	map.set_ground_angle(layer, degrees)
	terrain.refresh_material()
	_mark_dirty()


func _refresh_load_list() -> void:
	if _load_list == null:
		return
	_load_list.clear()
	for id in MapData.saved_ids():
		_load_list.add_item(id)


func _refresh_history_buttons() -> void:
	if _undo_button != null:
		_undo_button.disabled = not history.can_undo()
		_redo_button.disabled = not history.can_redo()


## JUG-112: qué campo guardado tiene el mapa (vacío si nada).
func field_summary() -> String:
	if map == null or map.battle.is_empty():
		return ""
	var houses := 0
	var saved: Dictionary = map.battle.get("houses", {})
	for key: Variant in saved:
		var entry: Dictionary = saved[key]
		if not (entry.get("dead", []) as Array).is_empty() or not (entry.get("holes", {}) as Dictionary).is_empty():
			houses += 1
	return " Campo guardado: %d casas dañadas y %d escombros (se ven al probarlo)." % [houses, (map.battle.get("rubble", []) as Array).size()]


## JUG-112: quita el campo guardado y allana sus cráteres (deshacer no lo devuelve).
func clear_field() -> void:
	if map == null or map.battle.is_empty():
		return
	CraterService.apply_terrain_undo(map, map.battle.get("undo", {}))
	map.battle = {}
	terrain.build(map)
	roads.build(map)
	_refresh_field_button()
	_mark_dirty()
	_say("Campo guardado borrado: casas enteras y terreno sin cráteres.")


func _refresh_field_button() -> void:
	if _clear_field_button != null:
		_clear_field_button.disabled = map == null or map.battle.is_empty()


func _say(text: String) -> void:
	print("[EDITOR] " + text)
	if _status != null:
		_status.text = text


static func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


static func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button


static func _slider(minimum: float, maximum: float, value: float, on_change: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.1
	slider.value = value
	slider.custom_minimum_size = Vector2(230, 0)
	slider.value_changed.connect(on_change)
	return slider


# --- Selección múltiple (C-2, JUG-153, D349) ---------------------------------------------------------

## Objetos elegidos que siguen en el mapa (el principal, `selected_id`, va último).
func selection() -> Array[MapData.MapObject]:
	var items: Array[MapData.MapObject] = []
	for id in selected_ids:
		var item := map.find_object(id)
		if item != null:
			items.append(item)
	return items


func selection_count() -> int:
	return selection().size()


## Elige los objetos `ids` (con `add`, los suma a los que había). El último es el principal.
func select_ids(ids: Array, add: bool = false) -> void:
	var list: Array[String] = selected_ids.duplicate() if add else ([] as Array[String])
	for id in ids:
		var key := str(id)
		if map.find_object(key) != null and not list.has(key):
			list.append(key)
	_set_selection(list)


## Suma o saca un objeto de la selección (Ctrl+clic).
func toggle_selected(item: MapData.MapObject) -> void:
	if item == null:
		return
	var list: Array[String] = selected_ids.duplicate()
	if list.has(item.object_id):
		list.erase(item.object_id)
	else:
		list.append(item.object_id)
	_set_selection(list)


func clear_selection() -> void:
	_set_selection([] as Array[String])


func _set_selection(list: Array[String]) -> void:
	_keeping_group = true
	selected_ids = list
	selected_id = list[list.size() - 1] if not list.is_empty() else ""
	_keeping_group = false
	_refresh_selection()


## Elige lo que tiene el centro dentro del rectángulo de pantalla `rect` (capas visibles). Devuelve
## cuántos quedaron elegidos.
func select_in_screen_rect(rect: Rect2, add: bool = false) -> int:
	var view_camera := get_viewport().get_camera_3d()
	var ids: Array = []
	if view_camera != null:
		for item in map.objects:
			if not is_layer_visible(map.layer_of_object(item)):
				continue
			var at := Vector3(item.x, MapObjectBuilder.base_height(map, item) + 0.5, item.z)
			if not view_camera.is_position_behind(at) and rect.abs().has_point(view_camera.unproject_position(at)):
				ids.append(item.object_id)
	select_ids(ids, add)
	return selection_count()


## Centro (en planta, sobre el terreno) de la selección.
func selection_center() -> Vector3:
	var items := selection()
	if items.is_empty():
		return Vector3.INF
	var sum := Vector2.ZERO
	for item in items:
		sum += Vector2(item.x, item.z)
	sum /= items.size()
	return map.on_ground(Vector3(sum.x, 0, sum.y))


## true (y lo avisa) si algún elegido está en una capa bloqueada.
func _group_blocked(items: Array[MapData.MapObject]) -> bool:
	for item in items:
		if _blocked(layer_of_object(item)):
			return true
	return false


## Mueve toda la selección `offset` (un deshacer). false si alguno quedaría fuera del mapa.
func move_selection_by(offset: Vector3) -> bool:
	var items := selection()
	if items.is_empty() or _group_blocked(items):
		return false
	for item in items:
		if not map.contains(Vector3(item.x + offset.x, 0, item.z + offset.z)):
			_say("La selección quedaría fuera del mapa.")
			return false
	var before := map.capture_sections()
	for item in items:
		item.x += offset.x
		item.z += offset.z
		_reseat(item)
	_record_group("Mover %d objetos" % items.size(), before)
	return true


## Gira la selección `degrees` alrededor de su centro (posiciones y giro de cada uno; un deshacer).
func rotate_selection(degrees: float) -> bool:
	var items := selection()
	if items.is_empty() or _group_blocked(items):
		return false
	var center := selection_center()
	var turn := deg_to_rad(degrees)
	var before := map.capture_sections()
	for item in items:
		# El giro del juego es como el de Godot: positivo, antihorario visto desde arriba.
		var local := Vector3(item.x - center.x, 0, item.z - center.z).rotated(Vector3.UP, turn)
		item.x = center.x + local.x
		item.z = center.z + local.z
		item.yaw_degrees = fposmod(item.yaw_degrees + degrees, 360.0)
		_reseat(item)
	_record_group("Girar %d objetos" % items.size(), before)
	return true


## Borra toda la selección (un deshacer).
func delete_selection() -> int:
	var items := selection()
	if items.is_empty() or _group_blocked(items):
		return 0
	var before := map.capture_sections()
	for item in items:
		map.objects.erase(item)
	_record_group("Borrar %d objetos" % items.size(), before)
	clear_selection()
	return items.size()


## Pasa toda la selección a la capa de cosas `layer_id` (un deshacer).
func move_selection_to_layer(layer_id: String) -> bool:
	var items := selection()
	var layer := map.find_layer(layer_id)
	if items.is_empty() or layer == null or layer.kind != MapData.Layer.KIND_ITEMS or _group_blocked(items) or _blocked(layer_id):
		return false
	var before := map.capture_sections()
	for item in items:
		item.layer_id = "" if layer.default_for == MapData.object_kind(item) else layer_id
	_record_group("Pasar %d objetos a «%s»" % [items.size(), layer.name], before)
	return true


## Copia la selección (vale para pegar en otro mapa). Devuelve cuántos copió.
func copy_selection() -> int:
	var items := selection()
	if items.is_empty():
		return 0
	var center := selection_center()
	object_clipboard.clear()
	for item in items:
		var entry := item.to_dict()
		entry["dx"] = item.x - center.x
		entry["dz"] = item.z - center.z
		object_clipboard.append(entry)
	_say("Copiados %d objetos (Ctrl+V pega donde está el ratón)." % items.size())
	return items.size()


func has_object_clipboard() -> bool:
	return not object_clipboard.is_empty()


## Pega lo copiado con el centro en `at`: IDs nuevos, la misma capa si existe y se puede editar (si
## no, la de su tipo), fuera lo que no cabe en el mapa, edificios asentados. Un deshacer. Lo pegado
## queda elegido.
func paste_selection(at: Vector3) -> Array[MapData.MapObject]:
	var placed := _place_entries(object_clipboard, at, 0.0, true)
	if not placed.is_empty():
		_say("Pegados %d objetos." % placed.size())
	return placed


## Copia y pega la selección corrida DUPLICATE_OFFSET.
func duplicate_selection() -> Array[MapData.MapObject]:
	var center := selection_center()
	if copy_selection() == 0:
		return [] as Array[MapData.MapObject]
	return paste_selection(center + DUPLICATE_OFFSET)


func _record_group(label: String, before: Dictionary) -> void:
	history.record_snapshot(label, before, map.capture_sections())
	_after_history()
	if hud != null:
		hud.refresh_layers()


## Clic con Seleccionar: Ctrl suma o saca, Mayús suma, sobre un elegido del grupo lo arrastra todo,
## sobre otro lo elige solo, en vacío empieza la caja.
func _select_press(hit: Vector3, button: InputEventMouseButton) -> void:
	var item := _visible_object_at(hit) if hit.is_finite() else null
	if item == null:
		_box_start = button.position
		_box_add = button.shift_pressed or button.ctrl_pressed
		_box_hit = hit
		return
	if button.ctrl_pressed:
		toggle_selected(item)
	elif button.shift_pressed:
		select_ids([item.object_id], true)
	elif selected_ids.size() > 1 and selected_ids.has(item.object_id):
		_begin_group_drag(hit, item)
	else:
		_begin_drag(hit)


func _begin_group_drag(point: Vector3, primary: MapData.MapObject) -> void:
	var list: Array[String] = selected_ids.duplicate()
	list.erase(primary.object_id)
	list.append(primary.object_id)
	_set_selection(list)
	var items := selection()
	if _group_blocked(items):
		return
	_group_before = map.capture_sections()
	_group_start = point
	_group_origin.clear()
	for item in items:
		_group_origin[item.object_id] = Vector2(item.x, item.z)
	_group_dragging = true


func _group_drag_to(point: Vector3) -> void:
	var delta := Vector2(point.x - _group_start.x, point.z - _group_start.z)
	if snap_enabled and _group_origin.has(selected_id):
		var origin: Vector2 = _group_origin[selected_id]
		var landed := snap_point(Vector3(origin.x + delta.x, 0, origin.y + delta.y))
		delta = Vector2(landed.x, landed.z) - origin
	for id: String in _group_origin:
		var target: Vector2 = _group_origin[id] + delta
		if not map.contains(Vector3(target.x, 0, target.y)):
			return
	for id: String in _group_origin:
		var item := map.find_object(id)
		if item == null:
			continue
		var target: Vector2 = _group_origin[id] + delta
		item.x = target.x
		item.z = target.y
		_reseat(item)
		var node := _objects_root.get_node_or_null(NodePath(id)) as Node3D
		if node != null:
			node.position = Vector3(item.x, MapObjectBuilder.base_height(map, item), item.z)
	_refresh_group_rings()


func _end_group_drag() -> void:
	if not _group_dragging:
		return
	_group_dragging = false
	var moved := false
	for id: String in _group_origin:
		var item := map.find_object(id)
		if item != null and Vector2(item.x, item.z).distance_to(_group_origin[id]) > 0.01:
			moved = true
	if moved:
		_record_group("Mover %d objetos" % _group_origin.size(), _group_before)
	_group_origin.clear()


## Suelta la caja: si casi no se movió, es un clic en vacío (suelta la selección, salvo con Mayús/Ctrl).
func _end_box(mouse: Vector2) -> void:
	if not _box_start.is_finite():
		return
	var rect := Rect2(_box_start, mouse - _box_start).abs()
	_box_start = Vector2.INF
	if hud != null:
		hud.show_select_box(Rect2())
	if rect.size.length() < BOX_MIN_PX:
		if not _box_add:
			clear_selection()
			# JUG-162: un clic en un camino lo elige (pasa a «Camino» con sus nodos).
			if _box_hit.is_finite() and not road_at(_box_hit).is_empty():
				select_road(road_at(_box_hit))
		_box_hit = Vector3.INF
		return
	var count := select_in_screen_rect(rect, _box_add)
	_say("Elegidos %d objetos." % count if count != 1 else "Elegido 1 objeto.")


## Anillos de los elegidos que no son el principal (el principal usa _selection_ring).
func _refresh_group_rings() -> void:
	var items := selection()
	var others: Array[MapData.MapObject] = []
	for item in items:
		if item.object_id != selected_id:
			others.append(item)
	while _group_rings.get_child_count() < others.size():
		var ring := MeshInstance3D.new()
		ring.mesh = _selection_ring.mesh
		ring.material_override = _selection_ring.material_override
		_group_rings.add_child(ring)
	for i in _group_rings.get_child_count():
		var ring := _group_rings.get_child(i) as MeshInstance3D
		ring.visible = i < others.size()
		if ring.visible:
			var item := others[i]
			ring.position = map.on_ground(Vector3(item.x, 0, item.z)) + Vector3.UP * 0.1
			ring.scale = Vector3.ONE * (MapObjectBuilder.footprint_half(item).length() + 0.4)
	var primary := selected_object()
	if primary != null:
		_selection_ring.position = map.on_ground(Vector3(primary.x, 0, primary.z)) + Vector3.UP * 0.1


# --- Repetir, alinear y rejilla (C-3, JUG-154, D350) --------------------------------------------------

## Punto ajustado a la rejilla (si está prendida) en planta; la altura no cambia.
func snap_point(point: Vector3) -> Vector3:
	if not snap_enabled or not point.is_finite():
		return point
	var local := to_axes(point)
	return from_axes(Vector2(snappedf(local.x, snap_size), snappedf(local.y, snap_size)), point.y)


func set_snap(enabled: bool, size_m: float = -1.0) -> void:
	snap_enabled = enabled
	if size_m > 0.0:
		snap_size = size_m
	_grid_key = ""
	if _grid_overlay != null and not enabled:
		_grid_overlay.visible = false
	if hud != null:
		hud.on_snap_changed()


## Repite la selección en una rejilla de `columns` × `rows` (la original es la primera celda), con
## separación `spacing` (x a lo largo de las columnas, y de las filas) girada `angle_deg` (como el giro
## de los objetos). Copias con IDs nuevos en la capa de cada original; lo que cae fuera del mapa no
## se pone. Un deshacer. Quedan elegidos los originales y las copias. Con `vary`, cada casa o bodega
## copiada recibe otra semilla (otra planta y otros detalles). Con `skip_occupied` (JUG-155), no pone
## una copia donde pisaría algo que ya está (también otras copias).
func repeat_selection(columns: int, rows: int, spacing: Vector2, angle_deg: float = 0.0, vary: bool = false,
		skip_occupied: bool = false) -> Array[MapData.MapObject]:
	var placed: Array[MapData.MapObject] = []
	var items := selection()
	columns = maxi(1, columns)
	rows = maxi(1, rows)
	if items.is_empty() or columns * rows < 2:
		return placed
	if items.size() * (columns * rows - 1) > MAX_REPEAT_COPIES:
		_say("Demasiadas copias (%d): el máximo es %d." % [items.size() * (columns * rows - 1), MAX_REPEAT_COPIES])
		return placed
	for item in items:
		if _blocked(layer_of_object(item)):
			return placed
	var turn := deg_to_rad(angle_deg)
	var skipped := 0
	for row in rows:
		for column in columns:
			if row == 0 and column == 0:
				continue
			var offset := Vector3(column * spacing.x, 0, row * spacing.y).rotated(Vector3.UP, turn)
			for item in items:
				var point := Vector3(item.x + offset.x, 0, item.z + offset.z)
				if not map.contains(point):
					continue
				var params := item.params.duplicate(true)
				if vary and params.has("seed"):
					params["seed"] = (int(params["seed"]) + (row * columns + column) * REPEAT_SEED_STEP) % 1000000
				if skip_occupied:
					var probe := MapData.MapObject.new()
					probe.definition_id = item.definition_id
					probe.x = point.x
					probe.z = point.z
					probe.yaw_degrees = item.yaw_degrees
					probe.params = params
					if _occupied(probe, []):
						skipped += 1
						continue
				var copy := map.add_object(item.definition_id, point, item.yaw_degrees, params)
				copy.layer_id = item.layer_id
				if MapObjectBuilder.is_building(copy):
					copy.y = MapObjectBuilder.auto_base_height(map, copy)
				placed.append(copy)
	if placed.is_empty():
		_say("Las copias caerían fuera del mapa o sobre algo." if skipped > 0 else "Las copias caerían fuera del mapa.")
		return placed
	history.record_objects(placed)
	_add_object_nodes(placed)
	var ids: Array = []
	for item in items:
		ids.append(item.object_id)
	for item in placed:
		ids.append(item.object_id)
	select_ids(ids)
	_say("Repetido: %d copias (%d × %d)%s." % [placed.size(), columns, rows, ", %d lugares ocupados salteados" % skipped if skipped > 0 else ""])
	return placed


## Alinea la selección en el eje del mapa `axis` («x» o «z») al mínimo, el centro o el máximo
## (`mode`: «min», «center», «max») de los elegidos. Un deshacer.
func align_selection(axis: String, mode: String) -> bool:
	var items := selection()
	if items.size() < 2 or _group_blocked(items):
		return false
	var values: Array[float] = []
	for item in items:
		var local := to_axes(Vector3(item.x, 0, item.z))
		values.append(local.x if axis == "x" else local.y)
	var low: float = values.min()
	var high: float = values.max()
	var target := low if mode == "min" else (high if mode == "max" else (low + high) * 0.5)
	var before := map.capture_sections()
	for item in items:
		var local := to_axes(Vector3(item.x, 0, item.z))
		if axis == "x":
			local.x = target
		else:
			local.y = target
		var world := from_axes(local)
		item.x = world.x
		item.z = world.z
		_reseat(item)
	_record_group("Alinear %d objetos (%s %s)" % [items.size(), axis.to_upper(), mode], before)
	return true


## Reparte la selección a distancias iguales en el eje `axis`, entre los dos de los extremos. Un deshacer.
func distribute_selection(axis: String) -> bool:
	var items := selection()
	if items.size() < 3 or _group_blocked(items):
		return false
	var coordinate := func(item: MapData.MapObject) -> float:
		var local := to_axes(Vector3(item.x, 0, item.z))
		return local.x if axis == "x" else local.y
	items.sort_custom(func(a: MapData.MapObject, b: MapData.MapObject) -> bool: return coordinate.call(a) < coordinate.call(b))
	var first: float = coordinate.call(items[0])
	var last: float = coordinate.call(items[items.size() - 1])
	var before := map.capture_sections()
	for i in items.size():
		var value := lerpf(first, last, float(i) / (items.size() - 1))
		var local := to_axes(Vector3(items[i].x, 0, items[i].z))
		if axis == "x":
			local.x = value
		else:
			local.y = value
		var world := from_axes(local)
		items[i].x = world.x
		items[i].z = world.z
		_reseat(items[i])
	_record_group("Repartir %d objetos (%s)" % [items.size(), axis.to_upper()], before)
	return true


## Les da a todos los elegidos el giro del principal. Un deshacer.
func match_selection_rotation() -> bool:
	var items := selection()
	var primary := selected_object()
	if items.size() < 2 or primary == null or _group_blocked(items):
		return false
	var before := map.capture_sections()
	for item in items:
		item.yaw_degrees = primary.yaw_degrees
	_record_group("Igualar giro de %d objetos" % items.size(), before)
	return true


## Rejilla dibujada alrededor del ratón (con la rejilla prendida y herramientas de colocar o mover).
func _update_grid_overlay(hit: Vector3) -> void:
	var showing := snap_enabled and hit.is_finite() and tool in [Tool.SELECT, Tool.PLACE_OBJECT, Tool.FENCE_LINE, Tool.PLACE_TEMPLATE]
	if _grid_overlay == null:
		if not showing:
			return
		_grid_overlay = MeshInstance3D.new()
		_grid_overlay.name = "GridOverlay"
		_grid_overlay.mesh = ImmediateMesh.new()
		_grid_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# JUG-155: con prueba de profundidad (las casas la tapan); va 6 cm sobre el terreno.
		_grid_overlay.material_override = material
		add_child(_grid_overlay)
	_grid_overlay.visible = showing
	if not showing:
		return
	var center := to_axes(snap_point(hit))
	var key := "%s:%s:%s:%s:%s" % [center.x, center.y, snap_size, snap_yaw, snap_origin]
	if key == _grid_key:
		return
	_grid_key = key
	var mesh := _grid_overlay.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var cells := mini(ceili(GRID_OVERLAY_M / snap_size), 40)
	var extent := cells * snap_size
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for k in range(-cells, cells + 1):
		for along in [true, false]:
			var fixed := k * snap_size
			for step in range(-cells, cells):
				var a := Vector2(fixed, step * snap_size) if along else Vector2(step * snap_size, fixed)
				var b := Vector2(fixed, (step + 1) * snap_size) if along else Vector2((step + 1) * snap_size, fixed)
				var fade := 1.0 - clampf(maxf(a.length(), b.length()) / extent, 0.0, 1.0)
				var color := Color(1, 1, 1, 0.6 * fade)
				for point: Vector2 in [a, b]:
					var world := from_axes(center + point)
					mesh.surface_set_color(color)
					mesh.surface_add_vertex(world + Vector3.UP * (map.height_at(world) + 0.06))
	mesh.surface_end()


# --- Ejes propios y lugares ocupados (JUG-155, D351) ------------------------------------------------

## Toma los ejes del objeto elegido para la rejilla, alinear y repartir (origen en su centro, girados
## como él). false si no hay nada elegido.
func axes_from_selection() -> bool:
	var primary := selected_object()
	if primary == null:
		_say("Elegí un objeto para tomar sus ejes.")
		return false
	snap_origin = Vector2(primary.x, primary.z)
	snap_yaw = primary.yaw_degrees
	_grid_key = ""
	if hud != null:
		hud.on_snap_changed()
	_say("Ejes del objeto %s (giro %d°)." % [primary.object_id, roundi(snap_yaw)])
	return true


func axes_from_map() -> void:
	snap_origin = Vector2.ZERO
	snap_yaw = 0.0
	_grid_key = ""
	if hud != null:
		hud.on_snap_changed()


func uses_object_axes() -> bool:
	return snap_yaw != 0.0 or snap_origin != Vector2.ZERO


## Punto del mapa en los ejes actuales (x, z locales).
func to_axes(point: Vector3) -> Vector2:
	var local := Vector3(point.x - snap_origin.x, 0, point.z - snap_origin.y).rotated(Vector3.UP, -deg_to_rad(snap_yaw))
	return Vector2(local.x, local.z)


## Punto local (x, z en los ejes actuales) al mapa; `y` se copia.
func from_axes(local: Vector2, y: float = 0.0) -> Vector3:
	var world := Vector3(local.x, 0, local.y).rotated(Vector3.UP, deg_to_rad(snap_yaw))
	return Vector3(world.x + snap_origin.x, y, world.z + snap_origin.y)


## ¿Se pisan las huellas (rectángulos girados) de `a` y `b`? Un margen chico deja que se toquen.
static func footprints_overlap(a: MapData.MapObject, b: MapData.MapObject) -> bool:
	var half_a := MapObjectBuilder.footprint_half(a)
	var half_b := MapObjectBuilder.footprint_half(b)
	var ta := deg_to_rad(a.yaw_degrees)
	var tb := deg_to_rad(b.yaw_degrees)
	# Ejes como Basis(UP, yaw): x → (cos, −sin), z → (sin, cos) en (x, z).
	var axes_a := [Vector2(cos(ta), -sin(ta)), Vector2(sin(ta), cos(ta))]
	var axes_b := [Vector2(cos(tb), -sin(tb)), Vector2(sin(tb), cos(tb))]
	var between := Vector2(b.x - a.x, b.z - a.z)
	for axis: Vector2 in axes_a + axes_b:
		var reach_a := half_a.x * absf(axes_a[0].dot(axis)) + half_a.y * absf(axes_a[1].dot(axis))
		var reach_b := half_b.x * absf(axes_b[0].dot(axis)) + half_b.y * absf(axes_b[1].dot(axis))
		if absf(between.dot(axis)) >= reach_a + reach_b - OVERLAP_MARGIN:
			return false
	return true


## ¿Pisa `probe` algún objeto del mapa (salvo los de `ignore`)?
func _occupied(probe: MapData.MapObject, ignore: Array[MapData.MapObject]) -> bool:
	for item in map.objects:
		if item == probe or ignore.has(item):
			continue
		if Vector2(item.x - probe.x, item.z - probe.z).length() > OCCUPIED_SEARCH_M:
			continue
		if footprints_overlap(item, probe):
			return true
	return false


# --- Plantillas propias (C-4, JUG-155, D352) ---------------------------------------------------------

## Guarda la selección como plantilla `name` (posiciones desde su centro). Devuelve su ID ("" si no).
func save_selection_as_template(name: String) -> String:
	var items := selection()
	if items.is_empty():
		_say("Elegí lo que querés guardar como plantilla.")
		return ""
	var center := selection_center()
	var entries: Array = []
	for item in items:
		var entry := {"definition_id": item.definition_id, "dx": item.x - center.x, "dz": item.z - center.z,
			"yaw_degrees": item.yaw_degrees, "params": item.params.duplicate(true)}
		if MapObjectBuilder.is_building(item) and item.has_height():
			var auto := MapObjectBuilder.auto_base_height(map, _without_height(item))
			if absf(item.y - auto) > 0.01:
				entry["y_offset"] = item.y - auto
		entries.append(entry)
	var template_id := MapTemplates.save_template(name, entries)
	if template_id.is_empty():
		_say("No se pudo guardar la plantilla.")
		return ""
	_say("Plantilla «%s» guardada: %d objetos." % [name.strip_edges(), entries.size()])
	if hud != null:
		hud.refresh_templates()
	return template_id


static func _without_height(item: MapData.MapObject) -> MapData.MapObject:
	var copy := MapData.MapObject.from_dict(item.to_dict())
	copy.y = NAN
	return copy


## Elige la plantilla a poner (pasa a la herramienta Plantilla). false si no existe.
func choose_template(template_id: String) -> bool:
	var data := MapTemplates.load_template(template_id)
	if data.is_empty():
		_say("No se encontró la plantilla.")
		return false
	template_id_chosen = template_id
	_template_data = data
	_template_ghost_key = ""
	select_tool(Tool.PLACE_TEMPLATE)
	return true


## Pone la plantilla elegida con el centro en `at`, girada `place_yaw` (y con la rejilla). IDs nuevos,
## capa de destino de cada tipo, fuera lo que no cabe. Un deshacer; lo puesto queda elegido.
func place_template(at: Vector3) -> Array[MapData.MapObject]:
	if _template_data.is_empty():
		return [] as Array[MapData.MapObject]
	var placed := _place_entries(_template_data["objects"], at, place_yaw, false)
	if not placed.is_empty():
		_say("Plantilla «%s»: %d objetos." % [_template_data["name"], placed.size()])
	return placed


func rename_template(template_id: String, name: String) -> bool:
	var done := MapTemplates.rename(template_id, name)
	if done and template_id == template_id_chosen:
		_template_data = MapTemplates.load_template(template_id)
	if hud != null:
		hud.refresh_templates()
	return done


func delete_template(template_id: String) -> bool:
	var done := MapTemplates.remove(template_id)
	if done and template_id == template_id_chosen:
		template_id_chosen = ""
		_template_data = {}
		_template_ghost_key = ""
	if hud != null:
		hud.refresh_templates()
	return done


## Pone objetos guardados (dx/dz desde un centro, giro, params; opcional layer_id y y_offset) con el
## centro en `at` (ajustado a la rejilla) y girados `yaw_deg`. `keep_layer`: conserva el layer_id si la
## capa existe y se puede editar (pegar); si no, la capa de destino de su tipo (plantillas). Un deshacer.
func _place_entries(entries: Array, at: Vector3, yaw_deg: float, keep_layer: bool) -> Array[MapData.MapObject]:
	var placed: Array[MapData.MapObject] = []
	if entries.is_empty() or not at.is_finite():
		return placed
	at = snap_point(at)
	var turn := deg_to_rad(yaw_deg)
	for entry: Dictionary in entries:
		var offset := Vector3(float(entry.get("dx", 0.0)), 0, float(entry.get("dz", 0.0))).rotated(Vector3.UP, turn)
		var point := Vector3(at.x + offset.x, 0, at.z + offset.z)
		var definition_id := str(entry.get("definition_id", ""))
		var known := MapObjectCatalog.get_definition(definition_id)
		if known == null or not map.contains(point):
			continue
		var kind := "buildings" if MapObjectBuilder.is_building_kind(known.kind) else "objects"
		var layer := _layer_for_new(kind)
		if keep_layer:
			var saved := str(entry.get("layer_id", ""))
			if map.find_layer(saved) != null and can_edit_layer(map.resolve_layer(saved, kind)):
				layer = saved
			else:
				layer = ""
		if _blocked(map.resolve_layer(layer, kind)):
			continue
		var params: Dictionary = (entry.get("params", {}) as Dictionary).duplicate(true)
		var item := map.add_object(definition_id, point, fposmod(float(entry.get("yaw_degrees", 0.0)) + yaw_deg, 360.0), params)
		item.layer_id = layer
		if MapObjectBuilder.is_building(item):
			item.y = MapObjectBuilder.auto_base_height(map, item) + float(entry.get("y_offset", 0.0))
		placed.append(item)
	if placed.is_empty():
		_say("Nada para poner acá (fuera del mapa o capa bloqueada).")
		return placed
	history.record_objects(placed)
	_add_object_nodes(placed)
	var ids: Array = []
	for item in placed:
		ids.append(item.object_id)
	select_ids(ids)
	return placed


## Vista previa transparente de la plantilla bajo el ratón.
func _update_template_ghost(hit: Vector3) -> void:
	var showing := tool == Tool.PLACE_TEMPLATE and hit.is_finite() and not _template_data.is_empty()
	var key := "%s:%s" % [template_id_chosen, place_yaw]
	if _template_ghost != null and (not showing or key != _template_ghost_key):
		_template_ghost.queue_free()
		_template_ghost = null
	if not showing:
		return
	var at := snap_point(hit)
	var turn := deg_to_rad(place_yaw)
	if _template_ghost == null:
		_template_ghost = Node3D.new()
		_template_ghost.name = "TemplateGhost"
		add_child(_template_ghost)
		_template_ghost_key = key
		var n := 0
		for entry: Dictionary in _template_data["objects"]:
			var item := MapData.MapObject.new()
			item.object_id = "TemplateGhost%d" % n
			n += 1
			item.definition_id = str(entry.get("definition_id", ""))
			item.yaw_degrees = fposmod(float(entry.get("yaw_degrees", 0.0)) + place_yaw, 360.0)
			item.params = (entry.get("params", {}) as Dictionary).duplicate(true)
			var node := MapObjectBuilder.add(_template_ghost, map, item, false)
			if node == null:
				continue
			node.set_meta("offset", Vector3(float(entry.get("dx", 0.0)), 0, float(entry.get("dz", 0.0))).rotated(Vector3.UP, turn))
			node.set_meta("item", item)
			_ghostify(node)
	for node in _template_ghost.get_children():
		var offset: Vector3 = node.get_meta("offset", Vector3.ZERO)
		var item: MapData.MapObject = node.get_meta("item")
		item.x = at.x + offset.x
		item.z = at.z + offset.z
		(node as Node3D).position = Vector3(item.x, MapObjectBuilder.base_height(map, item), item.z)


## Deja un nodo de vista previa sin colisión y transparente.
func _ghostify(node: Node3D) -> void:
	for body in node.find_children("*", "CollisionObject3D", true, false) + [node]:
		if body is CollisionObject3D:
			(body as CollisionObject3D).collision_layer = 0
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		HouseSurfaces.ghost(mesh as MeshInstance3D, GHOST_ALPHA)


# --- Pincel de dispersión (C-5, JUG-156, D353) ------------------------------------------------------

## Pone (o con `erase`, saca) objetos de `scatter_ids` al azar dentro del pincel en `point`. Llena
## hasta la densidad pedida (objetos cada 100 m²), sin pisar nada, a `scatter_spacing` de los demás y
## fuera de los caminos; cada pasada pone como mucho `strength × delta × SCATTER_RATE` de la cantidad buscada. Al
## sacar, quita los de `scatter_ids` del pincel en capas visibles y sin bloquear. Devuelve cuántos.
func scatter_at(point: Vector3, delta: float, erase: bool = false) -> int:
	if scatter_ids.is_empty() or not point.is_finite():
		return 0
	var flat := Vector2(point.x, point.z)
	var nearby: Array[MapData.MapObject] = []
	for item in map.objects:
		if scatter_ids.has(item.definition_id) and Vector2(item.x, item.z).distance_to(flat) <= radius \
				and is_layer_visible(map.layer_of_object(item)):
			nearby.append(item)
	if erase:
		var removed := 0
		for item in nearby:
			if not can_edit_layer(map.layer_of_object(item)):
				continue
			map.objects.erase(item)
			var node := _objects_root.get_node_or_null(NodePath(item.object_id))
			if node != null:
				_drop_object_node(node)
			if selected_ids.has(item.object_id):
				clear_selection()
			removed += 1
		_scatter_changed = _scatter_changed or removed > 0
		return removed
	var target := roundi(scatter_density * PI * radius * radius / 100.0)
	var missing := target - nearby.size()
	if missing <= 0:
		return 0
	var budget := mini(missing, maxi(1, ceili(target * strength * delta * SCATTER_RATE)))
	var layer := _layer_for_new("objects")
	var placed := 0
	for attempt in budget * SCATTER_TRIES:
		if placed >= budget:
			break
		var reach := radius * sqrt(_scatter_rng.randf())
		var angle := _scatter_rng.randf() * TAU
		var spot := Vector3(point.x + cos(angle) * reach, 0, point.z + sin(angle) * reach)
		if not map.contains(spot) or not road_at(spot).is_empty():
			continue
		var probe := MapData.MapObject.new()
		probe.definition_id = scatter_ids[_scatter_rng.randi() % scatter_ids.size()]
		probe.x = spot.x
		probe.z = spot.z
		probe.yaw_degrees = _scatter_rng.randf() * 360.0 if scatter_random_yaw else place_yaw
		if scatter_size_jitter > 0.0:
			probe.params = {"scale": snappedf(1.0 + _scatter_rng.randf_range(-scatter_size_jitter, scatter_size_jitter), 0.01)}
		if _too_close(probe):
			continue
		var item := map.add_object(probe.definition_id, spot, probe.yaw_degrees, probe.params)
		item.layer_id = layer
		_build_object_node(item)
		placed += 1
	_scatter_changed = _scatter_changed or placed > 0
	return placed


## ¿Está `point` dentro de la huella (girada) de `item`, agrandada `margin`?
static func footprint_contains(item: MapData.MapObject, point: Vector3, margin: float = 0.0) -> bool:
	var half := MapObjectBuilder.footprint_half(item) + Vector2.ONE * margin
	var local := Vector3(point.x - item.x, 0, point.z - item.z).rotated(Vector3.UP, -deg_to_rad(item.yaw_degrees))
	return absf(local.x) <= half.x and absf(local.z) <= half.y


## ¿Pisa `probe` algo o un lugar donde aparece un soldado, o queda a menos de `scatter_spacing`
## (entre bordes aproximados) de otro objeto?
func _too_close(probe: MapData.MapObject) -> bool:
	var reach_probe := MapObjectBuilder.footprint_half(probe).length()
	# Donde aparecen los soldados no se dispersa (el validador no dejaría jugar).
	for spawn in map.spawns:
		if Vector2(spawn.x - probe.x, spawn.z - probe.z).length() > OCCUPIED_SEARCH_M:
			continue
		for soldier_point in map.squad_points(spawn):
			if footprint_contains(probe, soldier_point, SPAWN_CLEARANCE):
				return true
	for item in map.objects:
		var gap := Vector2(item.x - probe.x, item.z - probe.z).length()
		if gap > OCCUPIED_SEARCH_M:
			continue
		if footprints_overlap(item, probe):
			return true
		if scatter_spacing > 0.0 and gap < scatter_spacing + minf(reach_probe, MapObjectBuilder.footprint_half(item).length()):
			return true
	return false


# --- Pintado automático del suelo (C-6, JUG-157/158/159, D354/D355/D356) --------------------------

## Las reglas de fábrica: pasto seco arriba de 4 m, barro debajo de −1 m, grava en más de 25°.
static func default_auto_rules() -> Array[Dictionary]:
	return [
		{"enabled": true, "texture": "proc_dry_grass", "mode": AutoMode.HEIGHT_ABOVE, "value": 4.0, "blend": 2.0, "rough": 0.0, "grass": -1.0},
		{"enabled": true, "texture": "brown_mud", "mode": AutoMode.HEIGHT_BELOW, "value": -1.0, "blend": 1.0, "rough": 0.0, "grass": -1.0},
		{"enabled": true, "texture": "proc_gravel", "mode": AutoMode.SLOPE_ABOVE, "value": 25.0, "blend": 8.0, "rough": 0.0, "grass": -1.0},
	]


## Al abrir un mapa: sus reglas (o las de fábrica). Una textura que ya no existe queda vacía.
func _open_auto_rules() -> void:
	var rules: Array[Dictionary] = []
	var lost: Array[String] = []
	_auto_lost = ""
	for rule in (map.auto_rules if not map.auto_rules.is_empty() else default_auto_rules()):
		var copy := MapData.normalize_auto_rule(rule)
		if not str(copy["texture"]).is_empty() and TextureLibrary.get_entry(str(copy["texture"])) == null:
			lost.append(str(copy["texture"]))
			copy["texture"] = ""
		rules.append(copy)
	auto_rules = rules
	_auto_job = null
	if hud != null:
		hud.rebuild_auto_rules()
	if not lost.is_empty():
		_auto_lost = "Pintado automático: no existen las texturas %s (esas reglas quedaron sin textura)." % ", ".join(lost)


## Cambia un campo de la regla `index` (desde el panel); el mapa queda «Sin guardar».
func set_auto_rule(index: int, key: String, value: Variant) -> void:
	if index < 0 or index >= auto_rules.size():
		return
	auto_rules[index][key] = value
	_mark_dirty()

## Regla nueva (al final de la lista, la que más manda).
func add_auto_rule() -> void:
	if auto_rules.size() >= MAX_AUTO_RULES:
		_say("Hasta %d reglas." % MAX_AUTO_RULES)
		return
	auto_rules.append({"enabled": true, "texture": "", "mode": AutoMode.SLOPE_ABOVE, "value": 15.0, "blend": 4.0,
		"rough": 0.0, "grass": -1.0})
	_mark_dirty()
	if hud != null:
		hud.rebuild_auto_rules()


func remove_auto_rule(index: int) -> void:
	if index < 0 or index >= auto_rules.size():
		return
	auto_rules.remove_at(index)
	_mark_dirty()
	if hud != null:
		hud.rebuild_auto_rules()


## Mueve la regla `index` un lugar arriba (`step` −1) o abajo (+1). Más abajo, más manda.
func move_auto_rule(index: int, step: int) -> void:
	var to := index + step
	if index < 0 or index >= auto_rules.size() or to < 0 or to >= auto_rules.size():
		return
	var rule := auto_rules[index]
	auto_rules[index] = auto_rules[to]
	auto_rules[to] = rule
	_mark_dirty()
	if hud != null:
		hud.rebuild_auto_rules()


static func is_road_mode(mode: int) -> bool:
	return mode == AutoMode.ROAD_NEAR or mode == AutoMode.ROAD_FAR


static func is_slope_mode(mode: int) -> bool:
	return mode == AutoMode.SLOPE_ABOVE or mode == AutoMode.SLOPE_BELOW


## ¿La regla hace algo? (prendida, y con textura o con pasto alto).
func _rule_active(rule: Dictionary) -> bool:
	return bool(rule.get("enabled", false)) and (not str(rule.get("texture", "")).is_empty() or float(rule.get("grass", -1.0)) >= 0.0)


## Pendiente del terreno (grados) en el vértice (ix, iz), por diferencias centrales.
func slope_degrees(ix: int, iz: int) -> float:
	var dx := (map.height_at_index(ix + 1, iz) - map.height_at_index(ix - 1, iz)) / (2.0 * MapData.CELL_M)
	var dz := (map.height_at_index(ix, iz + 1) - map.height_at_index(ix, iz - 1)) / (2.0 * MapData.CELL_M)
	return rad_to_deg(atan(Vector2(dx, dz).length()))


## Distancia (m) del vértice `index` al borde del camino más cercano (muy grande si no hay cerca).
func road_distance(index: int) -> float:
	return _auto_roads[index] if index < _auto_roads.size() else AUTO_FAR


## Prepara las reglas (AutoPaintJob sobre una copia de los datos): capas de suelo (agregando las que
## falten), distancia a los caminos (si alguna regla la usa) y el ruido del borde irregular.
func _prepare_auto() -> Array[int]:
	var layers := _auto_layers()
	var job := AutoPaintJob.new()
	job.side = map.side()
	job.heights = map.heights
	job.weights = map.ground_weights
	job.grass = map.grass_density
	job.manual = map.ground_manual
	job.keep_painted = auto_keep_painted
	job.noise = FastNoiseLite.new()
	job.noise.seed = AUTO_NOISE_SEED
	job.noise.frequency = AUTO_NOISE_FREQUENCY
	var reach := 0.0
	for k in auto_rules.size():
		var rule := auto_rules[k]
		var goal := float(rule.get("grass", -1.0))
		if not _rule_active(rule) or (layers[k] < 0 and goal < 0.0):
			continue
		var mode := int(rule.get("mode", 0))
		job.add_rule(mode, float(rule.get("value", 0.0)), float(rule.get("blend", 0.0)), float(rule.get("rough", 0.0)), layers[k], goal)
		if is_road_mode(mode):
			reach = maxf(reach, float(rule.get("value", 0.0)) + float(rule.get("blend", 0.0)) + float(rule.get("rough", 0.0)) + 1.0)
	_auto_roads = _road_distance_field(reach) if reach > 0.0 else PackedFloat32Array()
	job.roads = _auto_roads
	_auto_job = job
	return layers


## Distancia al borde del camino más cercano en cada vértice, hasta `reach` metros (más allá, AUTO_FAR).
func _road_distance_field(reach: float) -> PackedFloat32Array:
	var side := map.side()
	var field := PackedFloat32Array()
	field.resize(side * side)
	field.fill(AUTO_FAR)
	var half := map.half_size()
	for road in map.roads:
		if road.is_trench():
			continue
		var samples := RoadPath.sample(road.points, 1.0)
		var span := reach + road.width * 0.5
		for s in samples.positions:
			var grid := map.grid_of(Vector3(s.x, 0, s.y))
			var x0 := maxi(0, floori(grid.x - span))
			var x1 := mini(side - 1, ceili(grid.x + span))
			var z0 := maxi(0, floori(grid.y - span))
			var z1 := mini(side - 1, ceili(grid.y + span))
			for iz in range(z0, z1 + 1):
				for ix in range(x0, x1 + 1):
					var d := Vector2(ix * MapData.CELL_M - half - s.x, iz * MapData.CELL_M - half - s.y).length() - road.width * 0.5
					var index := iz * side + ix
					if d < field[index]:
						field[index] = maxf(d, 0.0)
	return field


## Capas de suelo de cada regla (−1: sin textura, apagada o sin lugar), agregando las que falten. La
## base (capa 0) es pasto si el mapa todavía no tenía suelo. Avisa si alguna no entra.
func _auto_layers() -> Array[int]:
	var layers: Array[int] = []
	var any_texture := auto_rules.any(func(rule: Dictionary) -> bool:
		return bool(rule.get("enabled", false)) and not str(rule.get("texture", "")).is_empty())
	if map.ground_layers.is_empty() and any_texture:
		var grass := TextureLibrary.ids(BASE_GROUND_CATEGORY)
		if not grass.is_empty():
			map.ground_layer_index(grass[0])
	var missing: Array[String] = []
	for rule in auto_rules:
		var texture := str(rule.get("texture", ""))
		var layer := -1
		if bool(rule.get("enabled", false)) and not texture.is_empty():
			layer = map.ground_layer_index(texture)
			if layer < 0 and not missing.has(texture):
				missing.append(texture)
		layers.append(layer)
	_auto_missing = ""
	if not missing.is_empty():
		_auto_missing = " El mapa ya tiene %d texturas de suelo (%s): no entran %s." % [MapData.MAX_GROUND_LAYERS,
			", ".join(map.ground_layers), ", ".join(missing)]
		_say(_auto_missing.strip_edges())
	return layers


## Pincel: lleva el vértice (ix, iz) una fracción `amount` hacia lo que pide `_auto_job` (pesos de suelo
## y pasto alto). Con `auto_keep_painted` no toca el suelo pintado a mano; si no, lo pisa y le saca la
## marca. Anota en el historial antes de escribir. Devuelve si cambió.
func _auto_vertex(ix: int, iz: int, amount: float) -> bool:
	var side := map.side()
	var index := iz * side + ix
	var grass_now := map.grass_density[index] / 255.0 if index < map.grass_density.size() else 0.0
	var goal := _auto_job.target(ix, iz, grass_now)
	var changed := false
	var manual := map.is_ground_manual(index)
	if _auto_job.has_texture and not map.ground_weights.is_empty() and not (manual and auto_keep_painted):
		var current := map.ground_word(index)
		if goal[4] > 0.0 or current != MapData.FULL_WEIGHT or manual:
			var word := AutoPaintJob.blend_word(current, goal, amount)
			if word != current or manual:
				history.note_ground(map, index)
				map.set_ground_word(index, word)
				map.set_ground_manual(index, false)
				changed = true
	if goal[6] > 0.0:
		var density := roundi(lerpf(grass_now, goal[5], amount) * 255.0)
		if density != roundi(grass_now * 255.0):
			history.note_ground(map, index)
			if map.grass_density.size() != side * side:
				map.grass_density.resize(side * side)
				map.grass_density.fill(0)
			map.grass_density[index] = density
			changed = true
	return changed


## ¿Alguna regla hace algo, y el campo que toca (suelo o pasto) se puede editar?
func _auto_ready() -> bool:
	if not auto_rules.any(func(rule: Dictionary) -> bool: return _rule_active(rule)):
		_say("Pintado automático: no hay ninguna regla prendida con textura o pasto.")
		return false
	if _blocked(_field_id(MapData.Layer.KIND_GROUND)):
		return false
	var wants_grass := auto_rules.any(func(rule: Dictionary) -> bool: return _rule_active(rule) and float(rule.get("grass", -1.0)) >= 0.0)
	if wants_grass and _blocked(_field_id(MapData.Layer.KIND_GRASS)):
		return false
	return true


## Aplica las reglas a todo el mapa: un paso del historial («Pintado automático»), que guarda solo los
## vértices que cambian. JUG-159 (D356): calcula en hilos sobre una copia (AutoPaintJob.run) y acá, en el
## hilo principal, compara fila por fila y escribe solo lo distinto. Devuelve cuántos vértices cambió.
func auto_paint_map() -> int:
	if not _auto_ready():
		return 0
	var started := Time.get_ticks_msec()
	history.begin_ground_stroke(map)
	var layers_before := map.ground_layers.size()
	_prepare_auto()
	var job := _auto_job
	job.run()
	var side := map.side()
	var row_words := side * 4
	var has_weights := not map.ground_weights.is_empty()
	var clears_manual := job.has_texture and has_weights and not auto_keep_painted and map.ground_manual.has(1)
	var wants_grass := job.grass_goals.size() > 0 and Array(job.grass_goals).any(func(goal: float) -> bool: return goal >= 0.0)
	if wants_grass and map.grass_density.size() != side * side:
		map.grass_density.resize(side * side)
		map.grass_density.fill(0)
	var changed := 0
	var area := Rect2i()
	for band in job.bands:
		for iz in range(band.z0, band.z1):
			var local_row := (iz - band.z0) * side
			var words_differ := has_weights and band.words.slice(local_row * 4, local_row * 4 + row_words) \
				!= map.ground_weights.slice(iz * row_words, iz * row_words + row_words)
			var grass_differ := wants_grass and band.grass.slice(local_row, local_row + side) \
				!= map.grass_density.slice(iz * side, iz * side + side)
			var manual_row := clears_manual and map.ground_manual.slice(iz * side, iz * side + side).has(1)
			if not words_differ and not grass_differ and not manual_row:
				continue
			for ix in side:
				var index := iz * side + ix
				var local := local_row + ix
				var word := band.words.decode_u32(local * 4) if has_weights else MapData.FULL_WEIGHT
				var green := band.grass[local]
				var word_changed := has_weights and word != map.ground_word(index)
				var manual_clear := manual_row and map.ground_manual[index] != 0
				var grass_changed := wants_grass and green != map.grass_density[index]
				if not word_changed and not manual_clear and not grass_changed:
					continue
				history.note_ground(map, index)
				if word_changed:
					map.set_ground_word(index, word)
				if manual_clear:
					map.set_ground_manual(index, false)
				if grass_changed:
					map.grass_density[index] = green
				changed += 1
				var cell := Rect2i(ix, iz, 1, 1)
				area = cell if area.size == Vector2i.ZERO else area.merge(cell)
	history.end_ground_stroke(map, "Pintado automático")
	if map.ground_layers.size() != layers_before:
		area = Rect2i(0, 0, side, side)
	terrain.refresh_ground(area, wants_grass)
	_refresh_layers_label()
	if hud != null:
		hud.refresh_layers()
	last_auto_ms = Time.get_ticks_msec() - started
	_say("Pintado automático: %d vértices en %.1f s. Corregí pintando encima con el pincel de suelo.%s" % [
		changed, last_auto_ms / 1000.0, _auto_missing])
	return changed


## Un paso del pincel «Auto»: aplica las reglas dentro del radio, con la fuerza y caída del pincel.
func _auto_paint_brush(point: Vector3, area: Rect2i, delta: float) -> void:
	if _auto_job == null:
		if not _auto_ready():
			return
		_auto_brush_layers_before = map.ground_layers.size()
		_prepare_auto()
	var grid := map.grid_of(point)
	var changed := false
	for iz in range(area.position.y, area.end.y):
		for ix in range(area.position.x, area.end.x):
			var distance := Vector2(ix - grid.x, iz - grid.y).length() * MapData.CELL_M
			if distance > radius:
				continue
			var amount := clampf(strength * delta, 0.0, 1.0) * (0.5 + 0.5 * cos(PI * distance / radius))
			changed = _auto_vertex(ix, iz, amount) or changed
	if map.ground_layers.size() != _auto_brush_layers_before:
		_auto_brush_layers_before = map.ground_layers.size()
		terrain.refresh_ground(Rect2i(0, 0, map.side(), map.side()), true)
	elif changed:
		terrain.refresh_ground(area, true)


# --- Sellos de relieve (C-8, JUG-161, D358) --------------------------------------------------------

## Pone el sello elegido con centro en `point`: un paso del historial («Sello: loma»…). Las casas, los
## objetos y las apariciones siguen al terreno. Devuelve la zona tocada (vacía si no cambió).
func place_stamp(point: Vector3) -> Rect2i:
	if not point.is_finite() or not map.contains(point) or _blocked(layer_for_tool(Tool.STAMP)):
		return Rect2i()
	var center := snap_point(point)
	history.begin_stroke()
	history.extend_stroke(map, TerrainStamp.area_of(map, center, stamp_size, place_yaw))
	var changed := TerrainStamp.apply(map, center, stamp_shape, stamp_size, stamp_height, place_yaw, stamp_soft)
	var name := TerrainStamp.SHAPE_NAMES[stamp_shape]
	if not history.end_stroke(map, "Sello: %s" % name.to_lower()):
		return Rect2i()
	terrain.refresh(changed)
	_refresh_spawn_heights()
	_refresh_objects(changed)
	_say("%s de %s × %s, %s%s, giro %d°." % [name, MapRuler.meters(stamp_size.x), MapRuler.meters(stamp_size.y),
		"−" if TerrainStamp.sign_of(stamp_shape) < 0.0 else "+", MapRuler.meters(stamp_height), roundi(place_yaw)])
	return changed


func _build_stamp_preview() -> void:
	_stamp_preview = MeshInstance3D.new()
	_stamp_preview.name = "StampPreview"
	_stamp_preview.mesh = ImmediateMesh.new()
	_stamp_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	_stamp_preview.material_override = material
	_stamp_preview.visible = false
	add_child(_stamp_preview)
	_stamp_label = Label3D.new()
	_stamp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_stamp_label.fixed_size = true
	_stamp_label.pixel_size = 0.0008
	_stamp_label.font_size = 26
	_stamp_label.outline_size = 8
	_stamp_label.no_depth_test = true
	_stamp_label.visible = false
	add_child(_stamp_label)


## Contorno del sello bajo el ratón, apoyado en el terreno (amarillo el borde, naranja la parte plana).
func _update_stamp_preview(hit: Vector3) -> void:
	if _stamp_preview == null:
		return
	var show := tool == Tool.STAMP and hit.is_finite()
	_stamp_preview.visible = show
	_stamp_label.visible = show
	if not show:
		return
	var center := snap_point(hit)
	var mesh := _stamp_preview.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var rings := TerrainStamp.outline(stamp_shape, center, stamp_size, place_yaw, stamp_soft)
	for k in rings.size():
		var color := Color(1.0, 0.92, 0.3) if k == 0 else Color(1.0, 0.55, 0.15)
		mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		var ring := rings[k]
		for n in ring.size() - 1:
			var a := ring[n]
			var b := ring[n + 1]
			var pieces := maxi(1, ceili(a.distance_to(b)))
			for m in pieces:
				var p := a.lerp(b, float(m) / pieces)
				mesh.surface_set_color(color)
				mesh.surface_add_vertex(Vector3(p.x, map.height_at(p) + 0.2, p.z))
		var last := ring[ring.size() - 1]
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(Vector3(last.x, map.height_at(last) + 0.2, last.z))
		mesh.surface_end()
	_stamp_label.position = Vector3(center.x, map.height_at(center) + maxf(stamp_height, 1.0) + 1.5, center.z)
	_stamp_label.text = "%s %s × %s · %s%s" % [TerrainStamp.SHAPE_NAMES[stamp_shape], MapRuler.meters(stamp_size.x),
		MapRuler.meters(stamp_size.y), "−" if TerrainStamp.sign_of(stamp_shape) < 0.0 else "+", MapRuler.meters(stamp_height)]


# --- Terraplenes, nodos y uniones de los caminos (JUG-162, D359) -----------------------------------

## Punto `p` pegado a otro camino (no `exclude_id`): a un nodo a menos de ROAD_SNAP_NODE m, o si no al
## eje de un camino sobre el que cae (a menos de medio ancho + ROAD_SNAP_EDGE). Si no, `p` como está.
func snap_to_roads(p: Vector2, exclude_id: String) -> Vector2:
	if map == null:
		return p
	# JUG-175 (D386): una trinchera se pega a las trincheras y un camino a los caminos.
	var own := map.find_road(exclude_id) if not exclude_id.is_empty() else null
	var trench := own.is_trench() if own != null else road_kind == MapData.Road.KIND_TRENCH
	var best := p
	var best_d := ROAD_SNAP_NODE
	for road in map.roads:
		if road.road_id == exclude_id or road.is_trench() != trench or not is_layer_visible(map.layer_of_road(road)):
			continue
		for q in road.points:
			var d := q.distance_to(p)
			if d < best_d:
				best_d = d
				best = q
	if best != p:
		return best
	best_d = INF
	for road in map.roads:
		if road.road_id == exclude_id or road.is_trench() != trench or road.points.size() < 2 or not is_layer_visible(map.layer_of_road(road)):
			continue
		if not RoadNetwork.bounds_of(road).has_point(p):
			continue
		var samples := RoadPath.sample(road.points, 0.5)
		var near := RoadPath.nearest(samples, p)
		if near.x <= road.width * 0.5 + ROAD_SNAP_EDGE and near.x < best_d:
			best_d = near.x
			var f := clampf(near.y / 0.5, 0.0, samples.positions.size() - 1.0)
			var i := mini(floori(f), samples.positions.size() - 2)
			best = samples.positions[i].lerp(samples.positions[i + 1], f - i)
	return best


## Elige el camino `road_id` y su nodo `index` (−1: ninguno, el camino entero).
func choose_road_point(road_id: String, index: int) -> void:
	if chosen_road_id != road_id:
		choose_road(road_id)
	var road := map.find_road(chosen_road_id) if not chosen_road_id.is_empty() else null
	chosen_road_point = index if road != null and index >= 0 and index < road.points.size() else -1
	_sync_earth_controls()
	_refresh_road_markers()


## Elige un camino desde «Seleccionar»: pasa a la herramienta «Camino» con sus nodos a la vista.
func select_road(road_id: String) -> void:
	if map.find_road(road_id) == null:
		return
	select_tool(Tool.ROAD_LINE)
	choose_road(road_id)
	choose_road_point(road_id, -1)
	var road := map.find_road(road_id)
	_say("Camino %s elegido: arrastrá sus nodos; RePág / AvPág lo suben o bajan (el nodo elegido o todo el camino)." % road.road_id)


## RePág / AvPág: sube (o baja) `amount` m el nodo elegido, o todo el camino si no hay nodo elegido. Al
## trazar, cambia la altura del camino nuevo. El camino pasa a nivelar el terreno.
func raise_road(amount: float) -> bool:
	if is_drafting_road() or chosen_road_id.is_empty():
		road_elevation = clampf(road_elevation + amount, -MapData.Road.MAX_ELEVATION, MapData.Road.MAX_ELEVATION)
		road_flatten = true
		_sync_earth_controls()
		_refresh_road_markers()
		_update_road_preview(_mouse_hit())
		_say("Altura del camino nuevo: %+.2f m." % road_elevation)
		return true
	var road := map.find_road(chosen_road_id)
	if road == null or _blocked(map.layer_of_road(road)):
		return false
	var k := chosen_road_point
	_change_chosen_road("elevation", func(changed: MapData.Road) -> void:
		changed.fit_elevations()
		changed.graded = true
		for n in changed.elevations.size():
			if k < 0 or n == k:
				changed.elevations[n] = clampf(changed.elevations[n] + amount, -MapData.Road.MAX_ELEVATION, MapData.Road.MAX_ELEVATION))
	road_flatten = true
	_sync_earth_controls()
	_refresh_road_markers()
	if k >= 0:
		_say("Nodo %d de %s: %+.2f m." % [k + 1, road.road_id, road.elevation_at(k)])
	else:
		_say("Camino %s: nodos %+.2f m." % [road.road_id, amount])
	return true


## «Altura» del panel: la del nodo elegido o la de todos los nodos del camino elegido (o del nuevo).
func set_road_elevation(value: float) -> void:
	road_elevation = clampf(value, -MapData.Road.MAX_ELEVATION, MapData.Road.MAX_ELEVATION)
	var k := chosen_road_point
	_change_chosen_road("elevation", func(road: MapData.Road) -> void:
		road.fit_elevations()
		road.graded = true
		for n in road.elevations.size():
			if k < 0 or n == k:
				road.elevations[n] = road_elevation)
	if road_flatten == false and absf(road_elevation) > 0.001:
		road_flatten = true
		_sync_earth_controls()
	_update_road_preview(_mouse_hit())
	_update_earth_preview()


func set_road_bank_slope(value: float) -> void:
	road_bank_slope = clampf(value, MapData.Road.MIN_BANK_SLOPE, MapData.Road.MAX_BANK_SLOPE)
	_change_chosen_road("slope", func(road: MapData.Road) -> void: road.bank_slope = road_bank_slope)
	_update_road_preview(_mouse_hit())
	_update_earth_preview()


func set_road_berm(value: float) -> void:
	road_berm = clampf(value, 0.0, MapData.Road.MAX_BERM)
	_change_chosen_road("berm", func(road: MapData.Road) -> void: road.berm = road_berm)
	_update_road_preview(_mouse_hit())
	_update_earth_preview()


## «Nivelar el terreno»: el camino hace terraplén y desmonte (si no, se apoya en el terreno).
func set_road_graded(on: bool) -> void:
	road_flatten = on
	_change_chosen_road("graded", func(road: MapData.Road) -> void: road.graded = on)
	_update_earth_preview()


func set_road_ditch(on: bool) -> void:
	road_ditch = on
	_change_chosen_road("ditch", func(road: MapData.Road) -> void: road.ditch = on)
	_update_earth_preview()


## JUG-163: «Puente»: el tramo que sale del nodo elegido (o el que llega, si es el último) o, sin nodo
## elegido, todo el camino. Un puente no mueve tierra debajo; su tablero va recto de estribo a estribo.
func set_road_bridge(on: bool) -> void:
	var k := chosen_road_point
	_change_chosen_road("bridge", func(road: MapData.Road) -> void:
		road.fit_elevations()
		var span := mini(k, road.bridges.size() - 1)
		for n in road.bridges.size():
			if k < 0 or n == span:
				road.bridges[n] = 1 if on else 0)
	_sync_earth_controls()
	_refresh_road_markers()
	var road := map.find_road(chosen_road_id) if not chosen_road_id.is_empty() else null
	if road != null:
		_say(("Puente %s en %s." if on else "Sin puente %s en %s.") % ["en el tramo %d" % (mini(k, road.bridges.size() - 1) + 1) if k >= 0 else "en todo el camino", road.road_id])


## Quita el nodo `index` del camino (con dos nodos, borra el camino). Un paso del historial.
func delete_road_point(road_id: String, index: int) -> bool:
	var road := map.find_road(road_id)
	if road == null or index < 0 or index >= road.points.size() or _blocked(map.layer_of_road(road)):
		return false
	if road.points.size() <= 2:
		return delete_road(road_id)
	var before := road.to_dict()
	road.remove_point(index)
	var earth := _earth_for([MapData.Road.from_dict(before), road]) if road.graded else {}
	history.record_road_change(before, road.to_dict(), {}, earth.get("heights", {}), "", earth.get("base", {}))
	chosen_road_point = -1
	roads.rebuild(road_id)
	_sync_earth_controls()
	_refresh_road_markers()
	_update_earth_preview()
	_say("Nodo quitado: %s queda con %d nodos." % [road_id, road.points.size()])
	return true


## `road` se queda con los puntos `indices` de `original` (y sus alturas).
static func _take_points(road: MapData.Road, original: MapData.Road, indices: PackedInt32Array) -> void:
	road.points = PackedVector2Array()
	road.elevations = PackedFloat32Array()
	road.bridges = PackedByteArray()
	for n in indices.size():
		var k := indices[n]
		road.points.append(original.points[k])
		road.elevations.append(original.elevation_at(k))
		if n > 0:
			road.bridges.append(1 if indices[n - 1] == k - 1 and original.is_bridge(k - 1) else 0)
	road.fit_elevations()


## Controles del panel según el camino elegido (o los del camino nuevo).
func _sync_earth_controls() -> void:
	var road := map.find_road(chosen_road_id) if map != null and not chosen_road_id.is_empty() else null
	var shown := road_elevation
	if road != null:
		shown = road.elevation_at(chosen_road_point) if chosen_road_point >= 0 else road.elevation_at(0)
		road_elevation = shown
	if _road_elevation_slider != null:
		_road_elevation_slider.set_value_no_signal(shown)
		_road_slope_slider.set_value_no_signal(road_bank_slope)
		_road_berm_slider.set_value_no_signal(road_berm)
		_road_flatten_check.set_pressed_no_signal(road_flatten)
		_road_ditch_check.set_pressed_no_signal(road_ditch)
		if _road_bridge_check != null:
			var bridged := false
			if road != null:
				road.fit_elevations()
				bridged = road.is_bridge(mini(chosen_road_point, road.bridges.size() - 1)) if chosen_road_point >= 0 else road.has_bridge()
			_road_bridge_check.set_pressed_no_signal(bridged)
			_road_bridge_check.disabled = road == null
		if hud != null:
			hud.refresh_slider_values()
	if _road_node_label != null:
		if road == null:
			_road_node_label.text = "Camino nuevo: nodos a %+.2f m." % road_elevation
		elif chosen_road_point >= 0:
			_road_node_label.text = "Nodo %d de %d: %+.2f m sobre el terreno." % [chosen_road_point + 1, road.points.size(), road.elevation_at(chosen_road_point)]
		else:
			var low := INF
			var high := -INF
			for k in road.points.size():
				low = minf(low, road.elevation_at(k))
				high = maxf(high, road.elevation_at(k))
			_road_node_label.text = "Todo el camino (%d nodos, de %+.2f a %+.2f m). Clic en un nodo para elegirlo." % [road.points.size(), low, high]


## Línea de obra de un camino (sin preparar).
static func _road_line(road: MapData.Road) -> Earthwork.Line:
	var line := Earthwork.Line.new()
	line.id = road.road_id
	line.points = road.points
	line.elevations = PackedFloat32Array()
	for k in road.points.size():
		line.elevations.append(road.elevation_at(k))
	line.cross = road.width * 0.5
	line.ditch_from = road.width * 0.5 + road.shoulder
	line.core = road.width * 0.5 + road.shoulder + 0.6 + road.berm
	line.slope = road.bank_slope
	line.ditch = road.ditch
	road.fit_elevations()
	line.bridge = road.bridges
	return line


## El camino que nivela al que se une la punta `end` (0 o 1) de `road`: el que pasa por ahí (T) o, si
## las dos puntas se tocan, el que manda. null si ninguno. `on`: el mapa (o una copia para otro hilo).
static func _join_host(on: MapData, road: MapData.Road, end: int) -> MapData.Road:
	if road.points.size() < 2:
		return null
	var p := road.points[0 if end == 0 else road.points.size() - 1]
	var best: MapData.Road = null
	for other in on.roads:
		if other == road or other.road_id == road.road_id or not other.graded or other.is_trench() or other.points.size() < 2:
			continue
		if not RoadNetwork.bounds_of(other).has_point(p):
			continue
		var samples := RoadPath.sample(other.points, 1.0)
		var near := RoadPath.nearest(samples, p)
		if near.x > other.width * 0.5 + 0.5:
			continue
		var at_end := near.y < 1.0 or near.y > samples.length() - 1.0
		if at_end and not RoadNetwork.outranks(other, road):
			continue
		if best == null or RoadNetwork.outranks(other, best):
			best = other
	return best


## Prepara la línea de `road` (antes, la de los caminos a los que se une). `done`: Road -> Line;
## `order`: las líneas en orden de preparación (los que reciben uniones antes).
static func _prepare_road(on: MapData, road: MapData.Road, done: Dictionary, order: Array[Earthwork.Line], visiting: Dictionary) -> Earthwork.Line:
	if done.has(road):
		return done[road]
	visiting[road] = true
	var line := _road_line(road)
	for end in 2:
		var host := _join_host(on, road, end)
		if host == null or visiting.has(host):
			continue
		var host_line := _prepare_road(on, host, done, order, visiting)
		if host_line.is_ready():
			var p := road.points[0 if end == 0 else road.points.size() - 1]
			line.end_heights[end] = host_line.grade_at(RoadPath.nearest(host_line.samples, p).y)
	# JUG-163: cruces en X a nivel con un camino que manda: a su altura (sobre un puente, no).
	for other in on.roads:
		if other == road or not other.graded or other.points.size() < 2 or visiting.has(other) or not RoadNetwork.outranks(other, road):
			continue
		if not RoadNetwork.bounds_of(other).intersects(RoadNetwork.bounds_of(road)):
			continue
		var so := RoadPath.sample(other.points, 1.0)
		var sr := RoadPath.sample(road.points, 1.0)
		var hits := RoadJoins.crossings(other, so, road, sr)
		if hits.is_empty():
			continue
		var other_line := _prepare_road(on, other, done, order, visiting)
		if not other_line.is_ready():
			continue
		for hit in hits:
			if RoadJoins.bridge_at(other, so, hit.z) or RoadJoins.bridge_at(road, sr, hit.w):
				continue
			line.pins.append(Vector2(hit.w, other_line.grade_at(hit.z)))
	Earthwork.prepare(on, on.earth_base, line)
	done[road] = line
	order.append(line)
	visiting.erase(road)
	return line


## Líneas de obra de los caminos que nivelan cerca de `area` (planta), en orden de aplicación: los que
## reciben uniones al final (mandan en el cruce).
func _prepare_lines(area: Rect2) -> Array[Earthwork.Line]:
	var candidates: Array[MapData.Road] = []
	for road in map.roads:
		if road.graded and road.points.size() >= 2 and RoadNetwork.bounds_of(road).grow(Earthwork.MAX_REACH).intersects(area):
			candidates.append(road)
	candidates.sort_custom(func(a: MapData.Road, b: MapData.Road) -> bool: return RoadNetwork.outranks(a, b))
	var done := {}
	var order: Array[Earthwork.Line] = []
	for road in candidates:
		_prepare_road(map, road, done, order, {})
	order.reverse()
	var kept: Array[Earthwork.Line] = []
	for line in order:
		if line.is_ready() and line.bounds().intersects(area):
			kept.append(line)
	return kept


## Zona (planta) que toca la obra de los caminos `list` (versiones de antes y de después de un cambio),
## más la de los caminos que se unen a ellos.
func _earth_area(list: Array[MapData.Road]) -> Rect2:
	var area := Rect2()
	var first := true
	for road in list:
		if road.points.size() < 2:
			continue
		var line := _road_line(road)
		Earthwork.prepare(map, map.earth_base, line)
		var box := line.bounds() if line.is_ready() else RoadNetwork.bounds_of(road)
		area = box if first else area.merge(box)
		first = false
	if first:
		return area
	# Los que tienen una punta adentro cambian de rasante cerca de esa punta.
	var joined := area
	for other in map.roads:
		if not other.graded or other.points.size() < 2 or list.has(other):
			continue
		if area.has_point(other.points[0]) or area.has_point(other.points[other.points.size() - 1]):
			var line := _road_line(other)
			Earthwork.prepare(map, map.earth_base, line)
			if line.is_ready():
				joined = joined.merge(line.bounds())
			continue
		# JUG-163: los que se cruzan en X cambian de rasante cerca del cruce.
		if not RoadNetwork.bounds_of(other).intersects(area):
			continue
		var so := RoadPath.sample(other.points, 1.0)
		for road in list:
			if road.points.size() < 2:
				continue
			for hit in RoadJoins.crossings(road, RoadPath.sample(road.points, 1.0), other, so):
				var reach := Earthwork.JOIN_BLEND_M + other.width * 0.5 + other.shoulder + other.berm + other.bank_slope * 6.0 + 4.0
				joined = joined.merge(Rect2(Vector2(hit.x, hit.y), Vector2.ZERO).grow(reach))
	return joined


## Rehace la obra de tierra de la zona `area` (planta). Devuelve lo de Earthwork.rebuild (vacío con la
## capa «Terreno» bloqueada o sin cambios).
func rebuild_earth(area: Rect2, defer_collision: bool = false) -> Dictionary:
	if map == null or area.size == Vector2.ZERO or is_layer_locked(_field_id(MapData.Layer.KIND_TERRAIN)):
		return {}
	var a := map.grid_of(Vector3(area.position.x, 0, area.position.y))
	var b := map.grid_of(Vector3(area.end.x, 0, area.end.y))
	var grid := Rect2i(Vector2i(floori(a.x), floori(a.y)), Vector2i(ceili(b.x) - floori(a.x) + 1, ceili(b.y) - floori(a.y) + 1))
	var changes := Earthwork.rebuild_tiled(map, map.earth_base, _prepare_lines(area), grid)
	var changed: Rect2i = changes["area"]
	if changed.size != Vector2i.ZERO:
		var zones: Array[Rect2i] = []
		var planned: Array[Rect2] = []
		for zone: Rect2i in changes["areas"]:
			zones.append(zone.grow(1))
			planned.append(_plan_rect(zone.grow(1)))
		terrain.refresh_areas(zones, defer_collision)
		_refresh_spawn_heights()
		_refresh_objects(changed.grow(1))
		_rebuild_roads_near(changed.grow(1), planned)
	return changes


## La obra de los caminos `list` (antes y después de un cambio). `defer_collision`: RePág y deslizadores.
func _earth_for(list: Array[MapData.Road], defer_collision: bool = false) -> Dictionary:
	if list.is_empty():
		return {}
	return rebuild_earth(_earth_area(list), defer_collision)


## Rehace la tierra de los caminos cambiados con deslizadores o RePág/AvPág y la suma al último paso.
func _flush_earth() -> void:
	if _earth_queue.is_empty() or map == null:
		_earth_queue.clear()
		return
	var queued := _earth_queue.duplicate()
	_earth_queue.clear()
	for road_id: String in queued:
		var list: Array[MapData.Road] = [MapData.Road.from_dict(queued[road_id])]
		var road := map.find_road(road_id)
		if road != null:
			list.append(road)
		_roads_rebuilt.clear()
		var earth := _earth_for(list, true)
		history.attach_earth(earth.get("heights", {}), earth.get("base", {}))
		# Si la tierra no cambió (o no rehízo el camino), la malla igual cambia (ancho, puente...).
		if not _roads_rebuilt.has(road_id):
			roads.rebuild(road_id)
	_update_earth_preview()


## JUG-186: rectángulo en planta (m) de la zona de vértices `grid`.
func _plan_rect(grid: Rect2i) -> Rect2:
	var from := map.vertex_position(clampi(grid.position.x, 0, map.side() - 1), clampi(grid.position.y, 0, map.side() - 1))
	var to := map.vertex_position(clampi(grid.end.x, 0, map.side() - 1), clampi(grid.end.y, 0, map.side() - 1))
	return Rect2(Vector2(from.x, from.z), Vector2.ZERO).expand(Vector2(to.x, to.z))


## Rehace las mallas de los caminos que pisan la zona de vértices `grid` (el terreno cambió debajo).
## `zones`: las partes que cambiaron de verdad (vacío: toda).
func _rebuild_roads_near(grid: Rect2i, zones: Array[Rect2] = []) -> void:
	var from := map.vertex_position(clampi(grid.position.x, 0, map.side() - 1), clampi(grid.position.y, 0, map.side() - 1))
	var to := map.vertex_position(clampi(grid.end.x, 0, map.side() - 1), clampi(grid.end.y, 0, map.side() - 1))
	var rect := Rect2(Vector2(from.x, from.z), Vector2.ZERO).expand(Vector2(to.x, to.z))
	for road in map.roads:
		if road.points.size() >= 2 and RoadNetwork.bounds_of(road).intersects(rect):
			_roads_rebuilt[road.road_id] = true
	# JUG-163: solo los tramos que pisan la zona (los caminos que cambiaron de forma, enteros).
	roads.refresh_ground(rect, zones)


func _build_earth_preview() -> void:
	_earth_lines = MeshInstance3D.new()
	_earth_lines.name = "EarthLines"
	_earth_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lines_material := StandardMaterial3D.new()
	lines_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lines_material.vertex_color_use_as_albedo = true
	lines_material.no_depth_test = true
	_earth_lines.material_override = lines_material
	_earth_lines.visible = false
	add_child(_earth_lines)
	_earth_crown = MeshInstance3D.new()
	_earth_crown.name = "EarthCrown"
	_earth_crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crown_material := StandardMaterial3D.new()
	crown_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crown_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crown_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	crown_material.albedo_color = Color(1.0, 0.85, 0.3, 0.3)
	_earth_crown.material_override = crown_material
	_earth_crown.visible = false
	add_child(_earth_crown)


## Vista previa del terraplén: bordes de la corona (amarillo), pie del talud sobre el terreno original
## (naranja) y rayas de talud cada 6 m. Al trazar (`draft_points`) o arrastrar un nodo, también la corona
## translúcida. Con «Camino» puesto: el camino a medio trazar, o si no el elegido.
## JUG-325 (D639): se calcula en otro hilo, sobre una copia del mapa; `fresh` falso (el ratón se mueve) usa la misma
## copia de antes.
func _update_earth_preview(draft_points: PackedVector2Array = PackedVector2Array(), fresh: bool = true) -> void:
	if _earth_lines == null:
		return
	var road: MapData.Road = null
	var floating := false
	if tool == Tool.ROAD_LINE and map != null:
		if is_drafting_road():
			var points := draft_points if draft_points.size() >= 2 else _road_draft
			if points.size() >= 2:
				road = _road_template()
				road.points = points.duplicate()
				road.elevations.resize(points.size())
				road.elevations.fill(road_elevation)
				floating = true
		elif not chosen_road_id.is_empty():
			var chosen := map.find_road(chosen_road_id)
			if chosen != null:
				road = MapData.Road.new()
				road.assign(chosen)
				road.road_id = chosen.road_id
			floating = not _road_drag_id.is_empty()
	if road == null or not road.graded or road.points.size() < 2:
		_earth_job.cancel()
		_earth_copy = null
		_earth_lines.visible = false
		_earth_crown.visible = false
		return
	if fresh or _earth_copy == null or _earth_copy_without != road.road_id:
		_earth_copy = _copy_for_earth(road.road_id)
		_earth_copy_without = road.road_id
	var on := _earth_copy
	_earth_job.request(func() -> Array[ArrayMesh]: return _earth_meshes(on, road, floating))


## Lo que la obra de tierra lee del mapa, sin el camino `without`: el hilo no puede leer el que se está editando.
func _copy_for_earth(without: String) -> MapData:
	var copy := MapData.new()
	copy.size_m = map.size_m
	copy.heights = map.heights.duplicate()
	copy.earth_base = map.earth_base.duplicate()
	for other in map.roads:
		if not other.graded or other.is_trench() or (not without.is_empty() and other.road_id == without):
			continue
		var twin := MapData.Road.new()
		twin.assign(other)
		twin.road_id = other.road_id
		copy.roads.append(twin)
	return copy


## [rayas, corona] del terraplén de `road` (la corona vacía si no `floating`). Corre en otro hilo.
static func _earth_meshes(on: MapData, road: MapData.Road, floating: bool) -> Array[ArrayMesh]:
	var lines := ArrayMesh.new()
	var crown := ArrayMesh.new()
	var order: Array[Earthwork.Line] = []
	var outline := Earthwork.outline(on, on.earth_base, _prepare_road(on, road, {}, order, {}), 2.0)
	var crown_l: PackedVector3Array = outline["crown_left"]
	var crown_r: PackedVector3Array = outline["crown_right"]
	var toe_l: PackedVector3Array = outline["toe_left"]
	var toe_r: PackedVector3Array = outline["toe_right"]
	if crown_l.size() < 2:
		return [lines, crown]
	var yellow := Color(1.0, 0.9, 0.3)
	var orange := Color(1.0, 0.5, 0.12)
	var lift := Vector3.UP * 0.12
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for list: PackedVector3Array in [crown_l, crown_r, toe_l, toe_r]:
		var color := yellow if list == crown_l or list == crown_r else orange
		for n in range(1, list.size()):
			points.append(list[n - 1] + lift)
			points.append(list[n] + lift)
			colors.append(color)
			colors.append(color)
	for n in range(0, crown_l.size(), 3):
		for q: Vector3 in [crown_l[n], toe_l[n], crown_r[n], toe_r[n]]:
			points.append(q + lift)
			colors.append(orange)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	lines.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	if floating:
		var strip := PackedVector3Array()
		for n in crown_l.size():
			strip.append(crown_l[n] + Vector3.UP * 0.1)
			strip.append(crown_r[n] + Vector3.UP * 0.1)
		var flat: Array = []
		flat.resize(Mesh.ARRAY_MAX)
		flat[Mesh.ARRAY_VERTEX] = strip
		crown.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, flat)
	return [lines, crown]


func _show_earth_preview(built: Variant) -> void:
	if built == null:
		return
	var meshes: Array[ArrayMesh] = built
	_earth_lines.mesh = meshes[0]
	_earth_crown.mesh = meshes[1]
	_earth_lines.visible = meshes[0].get_surface_count() > 0
	_earth_crown.visible = meshes[1].get_surface_count() > 0


## Espera y muestra las vistas previas de caminos pendientes (pruebas, capturas).
func finish_road_previews() -> void:
	roads.finish_preview()
	_show_earth_preview(_earth_job.finish())


func _exit_tree() -> void:
	_earth_job.cancel()
	_earth_job.finish()


# --- Parcela (C-9, JUG-164, D361; JUG-165, D362) ---------------------------------------------------

## JUG-173 (D373): vuelve a armar la parcela de la casa `house` (ya con sus parámetros nuevos) como se hizo:
## quita sus otras piezas (vallas, portón, anexos, frutales: las que llevan su «plot») y las pone de nuevo
## alrededor de la casa, que se mueve a su lugar. `before`: la foto de antes del cambio (un deshacer).
func refit_plot(house: MapData.MapObject, before: Dictionary) -> Array[MapData.MapObject]:
	var spec: Dictionary = house.params.get("plot_spec", {})
	var plot_id := str(house.params.get("plot", ""))
	if spec.is_empty() or plot_id.is_empty():
		return [] as Array[MapData.MapObject]
	for item in map.objects.duplicate():
		if item != house and str(item.params.get("plot", "")) == plot_id:
			map.objects.erase(item)
	var saved := [plot_width, plot_depth, plot_setback, plot_fence, plot_gate_mode, plot_annexes, plot_fruit, plot_flatten, plot_paint, plot_clear]
	plot_width = float(spec.get("width", plot_width))
	plot_depth = float(spec.get("depth", plot_depth))
	plot_setback = float(spec.get("setback", plot_setback))
	plot_fence = str(spec.get("fence", plot_fence))
	plot_gate_mode = int(spec.get("gate", plot_gate_mode))
	plot_annexes = (spec.get("annexes", plot_annexes) as Dictionary).duplicate()
	plot_fruit = bool(spec.get("fruit", plot_fruit))
	plot_flatten = bool(spec.get("flatten", plot_flatten))
	plot_paint = false
	plot_clear = false
	var plots: Array[Dictionary] = [{"center": Vector3(float(spec["x"]), 0.0, float(spec["z"])), "yaw": float(spec["yaw"]),
		"mirror": bool(spec.get("mirror", false))}]
	var placed := _place_plots(plots, "Reacomodar la parcela", null, PackedVector2Array(), house, before)
	plot_width = saved[0]
	plot_depth = saved[1]
	plot_setback = saved[2]
	plot_fence = saved[3]
	plot_gate_mode = saved[4]
	plot_annexes = saved[5]
	plot_fruit = saved[6]
	plot_flatten = saved[7]
	plot_paint = saved[8]
	plot_clear = saved[9]
	return placed

## Tramo de valla: ancho y fondo de la parcela van de a tramos enteros.
const PLOT_PIECE: float = 3.0
const PLOT_MIN_WIDTH: float = 12.0
const PLOT_MAX_WIDTH: float = 45.0
const PLOT_MIN_DEPTH: float = 18.0
const PLOT_MAX_DEPTH: float = 90.0
const PLOT_MIN_SETBACK: float = 3.0
const PLOT_MAX_SETBACK: float = 12.0
## Casa y anexos a tantos metros de la valla del costado; anexos separados entre sí.
const PLOT_SIDE_GAP: float = 1.5
const PLOT_ANNEX_GAP: float = 2.0
## Vallas que se pueden elegir y la hoja de portón de cada una.
const PLOT_FENCES: Array[String] = ["fence_boards", "fence_boards_green", "fence_sheet", "fence_brick"]
const PLOT_GATE_LEAVES: Dictionary = {"fence_boards": "gate_leaf_boards", "fence_boards_green": "gate_leaf_green",
	"fence_sheet": "gate_leaf_sheet", "fence_brick": "gate_leaf_sheet"}
const PLOT_ANNEXES: Array[String] = ["summer_kitchen", "shed", "cellar", "well"]
## JUG-165: portón abierto (hojas giradas hacia adentro), cerrado (en la partida se abre cuando alguien
## llega) o sin portón (valla entera).
enum GateMode { OPEN, CLOSED, NONE }
const GATE_MODE_NAMES: Array[String] = ["Abierto", "Cerrado (se abre al llegar alguien)", "Sin portón (valla entera)"]
## JUG-165: aplanado: de la valla a la parte plana (m); de la parte plana a la huerta, que sigue al terreno.
const PLOT_BLEND: float = 1.0
const PLOT_GARDEN_BLEND: float = 3.0
## Huerta: solo si queda al menos este fondo detrás del patio.
const PLOT_GARDEN_MIN: float = 6.0
## Frutales: separación y tamaño (el árbol del catálogo mide 8 m: queda de unos 4,4 m).
const PLOT_FRUIT_STEP: float = 4.5
const PLOT_FRUIT_SCALE: float = 0.55
const PLOT_YARD_TEXTURE: String = "proc_dirt_road"
const PLOT_YARD_CATEGORY: String = "dirt"
const PLOT_GARDEN_TEXTURE: String = "proc_ploughed"
const PLOT_GARDEN_CATEGORY: String = "ploughed_field"
## Lo que estorba y se puede quitar: árboles y objetos de huella chica (cajas); lo demás (casas, muros,
## vallas, sacos) se respeta: la pieza nueva no se pone.
const PLOT_REMOVABLE_AREA: float = 2.0
## Calle con casas: distancia entre las vallas de los dos lados, y arrastre mínimo para trazarla.
const PLOT_STREET_MIN: float = 8.0
const PLOT_STREET_MAX: float = 30.0
const PLOT_STREET_DRAG_MIN: float = 3.0
const PLOT_STREET_ROAD_WIDTH: float = 5.0

## Terreno con casa (doc 19: casa con la fachada a la calle a 5–8 m de la valla, parcela de 20–30 m de
## ancho, anexos detrás). La calle queda del lado −z del marco de la parcela (girado con R).
var plot_width: float = 24.0
var plot_depth: float = 42.0
var plot_setback: float = 6.0
var plot_fence: String = "fence_boards"
var plot_gate_mode: int = GateMode.OPEN
## Espejada: la casa a la derecha (mirando desde la calle) y el portón a la izquierda.
var plot_mirror: bool = false
var plot_annexes: Dictionary = {"summer_kitchen": true, "shed": true, "cellar": true, "well": true}
## JUG-165: pintar patio (tierra) y huerta (arada), frutales, aplanar el patio, quitar lo chico que estorba.
var plot_paint: bool = true
var plot_fruit: bool = true
var plot_flatten: bool = true
var plot_clear: bool = true
## JUG-165: calle con casas: arrastrar traza una calle recta con parcelas a los lados; clic en un camino,
## parcelas a lo largo de él.
var plot_street: bool = false
var plot_both_sides: bool = true
var plot_street_road: bool = true
var plot_street_width: float = 14.0
var _plot_preview: MeshInstance3D
var _plot_drag_start: Vector3 = Vector3.INF


## Lo que lleva una parcela con centro `center` y giro `yaw` (grados): piezas [{definition_id, x, z, yaw,
## params, cx, cz (centro de la huella), half (medio tamaño en el marco de la parcela), role}], zonas para
## pintar, el aplanado y lo que no entró (`skipped`).
## JUG-173: con `house_params` (una casa ya puesta que se reacomoda) la casa lleva esos parámetros.
func plot_layout(center: Vector3, yaw: float, mirror: bool = plot_mirror, house_params: Dictionary = {}) -> Dictionary:
	var width := clampf(roundf(plot_width / PLOT_PIECE) * PLOT_PIECE, PLOT_MIN_WIDTH, PLOT_MAX_WIDTH)
	var depth := clampf(roundf(plot_depth / PLOT_PIECE) * PLOT_PIECE, PLOT_MIN_DEPTH, PLOT_MAX_DEPTH)
	width = floorf(width / PLOT_PIECE) * PLOT_PIECE
	depth = floorf(depth / PLOT_PIECE) * PLOT_PIECE
	var hw := width * 0.5
	var hd := depth * 0.5
	var side := -1.0 if mirror else 1.0
	var items: Array[Dictionary] = []
	var skipped: Array[String] = []
	var fence := plot_fence if MapObjectCatalog.get_definition(plot_fence) != null else "fence_boards"
	# Valla: frente (con el hueco del portón), fondo y costados.
	var front := roundi(width / PLOT_PIECE)
	var gate_slot := -1
	if plot_gate_mode != GateMode.NONE:
		var best := INF
		for i in front:
			var d := absf(-hw + PLOT_PIECE * (i + 0.5) - side * (hw - PLOT_PIECE * 1.5))
			if d < best:
				best = d
				gate_slot = i
	for i in front:
		var lx := -hw + PLOT_PIECE * (i + 0.5)
		if i != gate_slot:
			items.append(_plot_piece(fence, lx, -hd, 0.0, Vector2(1.5, 0.1), "fence"))
		items.append(_plot_piece(fence, lx, hd, 0.0, Vector2(1.5, 0.1), "fence"))
	for j in roundi(depth / PLOT_PIECE):
		var lz := -hd + PLOT_PIECE * (j + 0.5)
		for sx: float in [-hw, hw]:
			items.append(_plot_piece(fence, sx, lz, -90.0, Vector2(0.1, 1.5), "fence"))
	var gx := NAN
	if gate_slot >= 0:
		gx = -hw + PLOT_PIECE * (gate_slot + 0.5)
		# JUG-165: cada hoja está en su bisagra (punta del hueco) y gira hacia adentro (+z).
		var leaf_id := str(PLOT_GATE_LEAVES.get(fence, "gate_leaf_boards"))
		var open := plot_gate_mode == GateMode.OPEN
		for k in 2:
			var hinge := gx - PLOT_PIECE * 0.5 if k == 0 else gx + PLOT_PIECE * 0.5
			var leaf_yaw := 0.0 if k == 0 else 180.0
			var angle := (-90.0 if k == 0 else 90.0) if open else 0.0
			var entry := _plot_piece(leaf_id, hinge, -hd, leaf_yaw, Vector2(0.1, 0.75) if open else Vector2(0.75, 0.1), "gate")
			entry["params"] = {"open": angle}
			entry["cx"] = hinge if open else hinge + (0.75 if k == 0 else -0.75)
			entry["cz"] = -hd + 0.75 if open else -hd
			items.append(entry)
	# Casa: fachada a la calle, del lado contrario al portón.
	if house_params.is_empty():
		house_params = new_house_params()
		house_params["seed"] = absi(hash(Vector2i(roundi(center.x * 10.0), roundi(center.z * 10.0)))) % 1000000
	else:
		house_params = house_params.duplicate(true)
	var house_item := MapData.MapObject.new()
	house_item.definition_id = MapObjectCatalog.HOUSE_ID
	house_item.params = house_params
	var house_half := MapObjectBuilder.footprint_half(house_item)
	var room := hw - PLOT_SIDE_GAP - house_half.x
	var house_x := -side * room if room > 0.0 else 0.0
	var house_z := -hd + plot_setback + house_half.y
	var occupied: Array[Rect2] = []
	var has_house := house_z + house_half.y < hd - 1.0 and house_half.x * 2.0 < width - 1.0
	if has_house:
		var entry := _plot_piece(MapObjectCatalog.HOUSE_ID, house_x, house_z, 0.0, house_half, "house")
		entry["params"] = house_params
		items.append(entry)
		occupied.append(Rect2(Vector2(house_x, house_z) - house_half, house_half * 2.0))
	else:
		skipped.append("casa")
	var house_back := house_z + house_half.y
	# Anexos, alineados con la valla: cocina de verano detrás de la casa, bodega detrás de la cocina (del
	# lado de la casa); cobertizo del lado del portón, pasando la entrada; pozo detrás de la casa.
	var behind := house_back + PLOT_ANNEX_GAP
	var house_side_back := behind
	var yard_end := house_back + 4.0
	var shed_back := NAN
	for id: String in PLOT_ANNEXES:
		if not bool(plot_annexes.get(id, false)):
			continue
		var params := {}
		var item := MapData.MapObject.new()
		item.definition_id = id
		if id == "cellar":
			params = {"seed": int(house_params["seed"]) + 7}
		elif id == "summer_kitchen" or id == "shed":
			# JUG-170: cada parcela con su variante.
			params = {"seed": int(house_params["seed"]) + (11 if id == "shed" else 13)}
		item.params = params
		var half := MapObjectBuilder.footprint_half(item)
		var lx := 0.0
		var lz := 0.0
		match id:
			"summer_kitchen", "cellar":
				lx = -side * (hw - PLOT_SIDE_GAP - half.x)
				lz = house_side_back + half.y
			"shed":
				lx = side * (hw - PLOT_SIDE_GAP - half.x)
				lz = behind + PLOT_PIECE + half.y
			"well":
				lx = house_x
				lz = house_back + 1.5 + half.y
		var rect := Rect2(Vector2(lx, lz) - half, half * 2.0)
		var fits := lz + half.y <= hd - 1.0 and absf(lx) + half.x <= hw - 0.5
		for other in occupied:
			if other.grow(0.5).intersects(rect):
				fits = false
		if not fits:
			skipped.append(MapObjectCatalog.get_definition(id).display_name.to_lower())
			continue
		occupied.append(rect)
		yard_end = maxf(yard_end, lz + half.y + 1.0)
		if id == "summer_kitchen" or id == "cellar":
			house_side_back = lz + half.y + PLOT_ANNEX_GAP
		if id == "shed":
			shed_back = lz + half.y
		var entry := _plot_piece(id, lx, lz, 0.0, half, "annex")
		entry["params"] = params
		items.append(entry)
	yard_end = minf(yard_end, hd - PLOT_BLEND)
	# JUG-165: zonas para pintar (marco de la parcela): entrada desde el portón, patio entre la casa y los
	# anexos, senda de la puerta a la entrada; detrás, la huerta si queda fondo.
	var yard: Array[Rect2] = []
	if not is_nan(gx):
		var drive_end := shed_back if not is_nan(shed_back) else yard_end
		yard.append(Rect2(gx - 2.0, -hd + 0.2, 4.0, drive_end - (-hd + 0.2)))
	var court_x0 := -hw + PLOT_SIDE_GAP
	var court_x1 := hw - PLOT_SIDE_GAP
	yard.append(Rect2(court_x0, house_back - 0.5, court_x1 - court_x0, yard_end - house_back + 0.5))
	if has_house:
		var layout := MapObjectBuilder.layout_of(house_item)
		var door_x := house_x + layout.front_door.x
		var facade := house_z - house_half.y
		var to_x := gx if not is_nan(gx) else door_x
		yard.append(Rect2(minf(door_x, to_x) - 0.7, facade - 1.6, absf(door_x - to_x) + 1.4, 1.6))
	var garden := Rect2()
	var garden_start := yard_end + 2.0
	if hd - PLOT_BLEND - garden_start >= PLOT_GARDEN_MIN:
		garden = Rect2(-hw + PLOT_BLEND, garden_start, width - 2.0 * PLOT_BLEND, hd - PLOT_BLEND - garden_start)
	# Frutales: una fila entre el patio y la huerta (o al fondo), donde no pisan nada.
	if plot_fruit:
		var row_z := garden_start - 1.0 if garden.size != Vector2.ZERO else minf(yard_end + 1.5, hd - 2.0)
		var tree_half := MapObjectCatalog.get_definition("tree").footprint_half() * PLOT_FRUIT_SCALE
		var count := floori((width - 4.0) / PLOT_FRUIT_STEP)
		for i in count:
			var lx := -hw + 2.0 + PLOT_FRUIT_STEP * (i + 0.5) + ((width - 4.0) - PLOT_FRUIT_STEP * count) * 0.5
			var rect := Rect2(Vector2(lx, row_z) - tree_half, tree_half * 2.0)
			var free := row_z + tree_half.y < hd - 0.5
			for other in occupied:
				if other.grow(0.8).intersects(rect):
					free = false
			if not free:
				continue
			var entry := _plot_piece("tree", lx, row_z, fposmod(lx * 37.0, 360.0), tree_half, "fruit")
			entry["params"] = {"scale": PLOT_FRUIT_SCALE}
			items.append(entry)
	# Al mundo.
	var right := Vector3(cos(deg_to_rad(yaw)), 0, -sin(deg_to_rad(yaw)))
	var back := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
	for entry in items:
		var world := center + right * float(entry["x"]) + back * float(entry["z"])
		entry["world"] = Vector3(world.x, 0.0, world.z)
		entry["world_yaw"] = fposmod(yaw + float(entry["yaw"]), 360.0)
	var flat_end := garden_start - 1.0 if garden.size != Vector2.ZERO else hd - PLOT_BLEND
	# JUG-173: cada pieza sabe de qué parcela es; la casa guarda cómo se hizo (para reacomodarla).
	var plot_id := "PLOT_%d_%d_%d" % [roundi(center.x * 10.0), roundi(center.z * 10.0), roundi(yaw)]
	var spec := {"x": center.x, "z": center.z, "yaw": yaw, "mirror": mirror, "width": plot_width, "depth": plot_depth,
		"setback": plot_setback, "fence": plot_fence, "gate": plot_gate_mode, "annexes": plot_annexes.duplicate(),
		"fruit": plot_fruit, "flatten": plot_flatten}
	return {"items": items, "skipped": skipped, "width": width, "depth": depth, "right": right, "back": back,
		"center": Vector3(center.x, 0.0, center.z), "yard": yard, "garden": garden, "flat_end": flat_end,
		"has_garden": garden.size != Vector2.ZERO, "plot_id": plot_id, "spec": spec}


static func _plot_piece(id: String, x: float, z: float, yaw: float, half: Vector2, role: String) -> Dictionary:
	return {"definition_id": id, "x": x, "z": z, "yaw": yaw, "half": half, "cx": x, "cz": z, "role": role}


## Pone una parcela en `point` (girada con R): valla con portón, casa, anexos, frutales, patio y huerta.
## Un deshacer.
func place_plot(point: Vector3) -> Array[MapData.MapObject]:
	if not point.is_finite() or not map.contains(point):
		return [] as Array[MapData.MapObject]
	var plots: Array[Dictionary] = [{"center": snap_point(point), "yaw": place_yaw, "mirror": plot_mirror}]
	return _place_plots(plots, "Parcela")


## JUG-165: calle con casas a lo largo de `points` (planta): parcelas a uno o a los dos lados, con el
## frente a la calle, alternando de qué lado va la casa. Con `lay_road`, también un camino de tierra por
## el medio. Un deshacer.
func place_street(points: PackedVector2Array, lay_road: bool) -> Array[MapData.MapObject]:
	if points.size() < 2:
		return [] as Array[MapData.MapObject]
	var road: MapData.Road = null
	if lay_road and not _blocked(target_layer("roads")):
		road = map.add_road(MapData.Road.KIND_DIRT, PLOT_STREET_ROAD_WIDTH, points)
		road.layer_id = _layer_for_new("roads")
		road.graded = false
	var offset := _street_offset(road.width if road != null else 0.0, road.shoulder if road != null else 0.0)
	var plots := street_plots(points, offset)
	if plots.is_empty() and road == null:
		_say("La calle es muy corta para una parcela de %s de frente." % MapRuler.meters(plot_width))
		return [] as Array[MapData.MapObject]
	return _place_plots(plots, "Calle con casas", road, points)


## JUG-165: parcelas a los lados del camino `road_id` (sin trazar otro).
func place_street_along_road(road_id: String) -> Array[MapData.MapObject]:
	var road := map.find_road(road_id)
	if road == null:
		return [] as Array[MapData.MapObject]
	var plots := street_plots(road.points, _street_offset(road.width, road.shoulder))
	if plots.is_empty():
		_say("El camino es muy corto para una parcela de %s de frente." % MapRuler.meters(plot_width))
		return [] as Array[MapData.MapObject]
	return _place_plots(plots, "Calle con casas · " + road_id, null, road.points)


## De la línea de la calle a la valla del frente: la mitad del ancho de la calle, y al menos el camino con
## su banquina y un metro.
func _street_offset(road_width_m: float, shoulder: float) -> float:
	return maxf(clampf(plot_street_width, PLOT_STREET_MIN, PLOT_STREET_MAX) * 0.5, road_width_m * 0.5 + shoulder + 1.0)


## JUG-165: las parcelas de una calle por `points`: [{center, yaw, mirror}]. Las que se pisarían con otra
## (curvas) o con la calle misma se dejan afuera.
func street_plots(points: PackedVector2Array, offset: float) -> Array[Dictionary]:
	var plots: Array[Dictionary] = []
	if points.size() < 2:
		return plots
	var width := floorf(clampf(roundf(plot_width / PLOT_PIECE) * PLOT_PIECE, PLOT_MIN_WIDTH, PLOT_MAX_WIDTH) / PLOT_PIECE) * PLOT_PIECE
	var depth := floorf(clampf(roundf(plot_depth / PLOT_PIECE) * PLOT_PIECE, PLOT_MIN_DEPTH, PLOT_MAX_DEPTH) / PLOT_PIECE) * PLOT_PIECE
	var samples := RoadPath.sample(points, 1.0)
	var total := samples.distances[samples.distances.size() - 1]
	var count := floori(total / width)
	if count <= 0:
		return plots
	var start := (total - count * width) * 0.5
	var polygons: Array[PackedVector2Array] = []
	var sides: Array[float] = [1.0]
	if plot_both_sides:
		sides.append(-1.0)
	for side in sides:
		for i in count:
			var s := start + width * (i + 0.5)
			var n := clampi(roundi(s / total * (samples.positions.size() - 1)), 0, samples.positions.size() - 1)
			var p := samples.positions[n]
			var t := samples.tangents[n].normalized()
			var b := Vector2(-t.y, t.x) * side
			var c := p + b * (offset + depth * 0.5)
			var yaw := rad_to_deg(atan2(b.x, b.y))
			var polygon := _oriented_rect(c, Vector2(width * 0.5 - 0.5, depth * 0.5 - 0.5), deg_to_rad(yaw))
			var free := map.contains(Vector3(c.x, 0, c.y))
			for other in polygons:
				if free and not Geometry2D.intersect_polygons(polygon, other).is_empty():
					free = false
			if free:
				for q in samples.positions:
					if q.distance_to(c) < width + depth and Geometry2D.is_point_in_polygon(q, polygon):
						free = false
						break
			if not free:
				continue
			polygons.append(polygon)
			plots.append({"center": Vector3(c.x, 0, c.y), "yaw": fposmod(yaw, 360.0), "mirror": plot_mirror != (i % 2 == 1)})
	return plots


## Rectángulo girado en planta: centro, medio tamaño (en su marco) y giro (radianes, como yaw_degrees).
static func _oriented_rect(center: Vector2, half: Vector2, yaw_rad: float) -> PackedVector2Array:
	var right := Vector2(cos(yaw_rad), -sin(yaw_rad))
	var back := Vector2(sin(yaw_rad), cos(yaw_rad))
	return PackedVector2Array([center - right * half.x - back * half.y, center + right * half.x - back * half.y,
		center + right * half.x + back * half.y, center - right * half.x + back * half.y])


## Pone las parcelas `plots` ([{center, yaw, mirror}]) en un solo paso del historial (`label`): aplana el
## patio, respeta lo que ya hay (quita lo chico si `plot_clear`), pinta patio y huerta. `road`: el camino
## de la calle, recién agregado al mapa (entra en el mismo paso).
func _place_plots(plots: Array[Dictionary], label: String, road: MapData.Road = null,
		street: PackedVector2Array = PackedVector2Array(), keep_house: MapData.MapObject = null,
		before_override: Dictionary = {}) -> Array[MapData.MapObject]:
	var placed: Array[MapData.MapObject] = []
	if _blocked(target_layer("buildings")) or _blocked(target_layer("objects")):
		if road != null:
			map.roads.erase(road)
		return placed
	# La foto de antes no lleva el camino nuevo (se agrega en este paso).
	if road != null:
		map.roads.erase(road)
	var before := map.capture_sections() if before_override.is_empty() else before_override
	if road != null:
		map.roads.append(road)
	var heights := {}
	var ground := {}
	var manual := {}
	var grass := {}
	var layers_before: Array[String] = map.ground_layers.duplicate()
	var had_weights := not map.ground_weights.is_empty()
	var area := Rect2i()
	if road != null:
		var cleared := _clear_grass_under(road)
		for index: int in cleared:
			grass[index] = int(cleared[index])
			area = _grow_area(area, index)
	var layouts: Array[Dictionary] = []
	for plot in plots:
		layouts.append(plot_layout(plot["center"], float(plot["yaw"]), bool(plot["mirror"]),
			keep_house.params if keep_house != null else {}))
	if plot_flatten:
		for layout in layouts:
			area = _flatten_plot(layout, heights, area)
	var obstacles := _plot_obstacles()
	if keep_house != null:
		obstacles = obstacles.filter(func(entry: Dictionary) -> bool: return entry.get("item") != keep_house)
	var removed := 0
	var blocked_pieces := 0
	var blocked_buildings: Array[String] = []
	var outside := 0
	var skipped: Array[String] = []
	var order: Array[String] = ["house", "annex", "gate", "fence", "fruit"]
	for layout in layouts:
		for missing: String in layout["skipped"]:
			if not skipped.has(missing):
				skipped.append(missing)
		var own: Array[MapData.MapObject] = []
		for role in order:
			for entry: Dictionary in layout["items"]:
				if str(entry["role"]) != role:
					continue
				var world: Vector3 = entry["world"]
				if not map.contains(world):
					outside += 1
					continue
				var polygon := _entry_polygon(layout, entry)
				# JUG-173: al reacomodar, la casa (la misma) se mueve a su lugar nuevo.
				if role == "house" and keep_house != null:
					keep_house.x = world.x
					keep_house.z = world.z
					keep_house.yaw_degrees = float(entry["world_yaw"])
					keep_house.y = MapObjectBuilder.auto_base_height(map, keep_house)
					own.append(keep_house)
					obstacles.append({"item": keep_house, "polygon": polygon, "removable": false, "new": true})
					continue
				var verdict := _plot_obstacle_check(polygon, role, obstacles, own)
				if verdict == "shared":
					continue
				if verdict == "blocked":
					if role == "house" or role == "annex":
						var what := "casa" if role == "house" else MapObjectCatalog.get_definition(str(entry["definition_id"])).display_name.to_lower()
						if not blocked_buildings.has(what):
							blocked_buildings.append(what)
					elif role != "fruit":
						blocked_pieces += 1
					continue
				removed += _remove_in(polygon, obstacles)
				var id := str(entry["definition_id"])
				var params := (entry.get("params", {}) as Dictionary).duplicate(true)
				params["plot"] = layout["plot_id"]
				if role == "house":
					params["plot_spec"] = (layout["spec"] as Dictionary).duplicate(true)
				var item := map.add_object(id, world, float(entry["world_yaw"]), params)
				var kind := "buildings" if MapObjectBuilder.is_building(item) else "objects"
				item.layer_id = _layer_for_new(kind)
				if MapObjectBuilder.is_building(item):
					item.y = MapObjectBuilder.auto_base_height(map, item)
				placed.append(item)
				own.append(item)
				obstacles.append({"item": item, "polygon": polygon, "removable": false, "new": true})
	if plot_paint:
		area = _paint_plots(layouts, ground, manual, grass, area)
	if placed.is_empty() and road == null and heights.is_empty() and ground.is_empty():
		_say("No se puso nada: todo caía sobre casas, caminos o fuera del mapa.")
		return placed
	var after := map.capture_sections()
	_add_cells(before, after, "earth_heights", heights, func(index: int) -> float: return map.heights[index])
	_add_cells(before, after, "ground_cells", ground, func(index: int) -> int: return map.ground_word(index))
	_add_cells(before, after, "manual_cells", manual, func(index: int) -> int: return 1 if map.is_ground_manual(index) else 0)
	_add_cells(before, after, "grass_cells", grass, func(index: int) -> int: return map.grass_density[index])
	var layers_changed := layers_before != map.ground_layers
	if layers_changed:
		before["ground_layers"] = layers_before
		after["ground_layers"] = map.ground_layers.duplicate()
		if not had_weights:
			before["ground_weights_full"] = PackedByteArray()
			after["ground_weights_full"] = map.ground_weights.duplicate()
	var refresh := Rect2i(0, 0, map.side(), map.side()) if layers_changed else area
	before["area"] = refresh
	after["area"] = refresh
	history.record_snapshot(label, before, after)
	if refresh.size != Vector2i.ZERO:
		terrain.refresh(refresh)
	if road != null:
		roads.rebuild(road.road_id)
	if not heights.is_empty():
		var low := map.vertex_position(refresh.position.x, refresh.position.y)
		var high := map.vertex_position(refresh.end.x - 1, refresh.end.y - 1)
		roads.refresh_ground(Rect2(Vector2(low.x, low.z), Vector2.ZERO).expand(Vector2(high.x, high.z)))
	_refresh_objects(refresh)
	_refresh_layers_label()
	if hud != null:
		hud.refresh_layers()
	var notes := ""
	if not skipped.is_empty():
		notes += "; no entraron: %s (agrandá la parcela)" % ", ".join(skipped)
	if not blocked_buildings.is_empty():
		notes += "; no se pusieron por algo que ya estaba: %s" % ", ".join(blocked_buildings)
	if blocked_pieces > 0:
		notes += "; %d tramos de valla salteados (ya había algo)" % blocked_pieces
	if removed > 0:
		notes += "; %d árboles o cosas chicas quitados" % removed
	if outside > 0:
		notes += "; %d piezas caían fuera del mapa" % outside
	if plot_paint and _plot_paint_note != "":
		notes += "; " + _plot_paint_note
	var layout0: Dictionary = layouts[0] if not layouts.is_empty() else {"width": plot_width, "depth": plot_depth}
	if plots.size() == 1:
		_say("Parcela de %s × %s: %d piezas%s." % [MapRuler.meters(layout0["width"]), MapRuler.meters(layout0["depth"]), placed.size(), notes])
	else:
		_say("Calle con %d parcelas de %s × %s%s: %d piezas%s." % [plots.size(), MapRuler.meters(layout0["width"]),
			MapRuler.meters(layout0["depth"]), " y camino" if road != null else "", placed.size(), notes])
	return placed


## Agrega a las fotos del historial los valores de antes (`changes`: índice -> valor de antes) y los de
## ahora (`now`).
static func _add_cells(before: Dictionary, after: Dictionary, key: String, changes: Dictionary, now: Callable) -> void:
	if changes.is_empty():
		return
	var then := {}
	var later := {}
	for index: int in changes:
		then[index] = changes[index]
		later[index] = now.call(index)
	before[key] = then
	after[key] = later


func _grow_area(area: Rect2i, index: int) -> Rect2i:
	var cell := Rect2i(index % map.side(), index / map.side(), 1, 1)
	return cell if area.size == Vector2i.ZERO else area.merge(cell)


## Vértices dentro del rectángulo girado de la parcela: llama `visit(index, local)` (local: x, z en el
## marco de la parcela).
func _plot_vertices(layout: Dictionary, margin: float, visit: Callable) -> void:
	var center: Vector3 = layout["center"]
	var right: Vector3 = layout["right"]
	var back: Vector3 = layout["back"]
	var hw := float(layout["width"]) * 0.5 + margin
	var hd := float(layout["depth"]) * 0.5 + margin
	var reach := Vector2(hw, hd).length()
	var low := map.grid_of(center - Vector3(reach, 0, reach))
	var high := map.grid_of(center + Vector3(reach, 0, reach))
	for iz in range(maxi(floori(low.y), 0), mini(ceili(high.y) + 1, map.side())):
		for ix in range(maxi(floori(low.x), 0), mini(ceili(high.x) + 1, map.side())):
			var p := map.vertex_position(ix, iz)
			var d := Vector3(p.x - center.x, 0, p.z - center.z)
			var local := Vector2(d.dot(right), d.dot(back))
			if absf(local.x) <= hw and absf(local.y) <= hd:
				visit.call(map.index_of(ix, iz), local)


## JUG-165: aplana el patio a la altura media de su parte plana: del frente hasta la huerta, con una
## transición de PLOT_BLEND contra la valla (afuera no cambia nada) y de PLOT_GARDEN_BLEND hacia la huerta,
## que sigue al terreno. No toca lo que tiene obra de tierra de un camino.
func _flatten_plot(layout: Dictionary, heights: Dictionary, area: Rect2i) -> Rect2i:
	var hw := float(layout["width"]) * 0.5
	var hd := float(layout["depth"]) * 0.5
	var flat_end := float(layout["flat_end"])
	var back_blend := PLOT_GARDEN_BLEND if bool(layout["has_garden"]) else PLOT_BLEND
	var core := Rect2(-hw + PLOT_BLEND, -hd + PLOT_BLEND, 2.0 * (hw - PLOT_BLEND), flat_end - (-hd + PLOT_BLEND))
	var sum := [0.0, 0]
	_plot_vertices(layout, 0.0, func(index: int, local: Vector2) -> void:
		if core.has_point(local):
			sum[0] += map.heights[index]
			sum[1] += 1)
	if int(sum[1]) == 0:
		return area
	var target := float(sum[0]) / int(sum[1])
	var changed := [area]
	_plot_vertices(layout, 0.0, func(index: int, local: Vector2) -> void:
		if map.earth_base.has(index):
			return
		var dx := maxf(maxf(core.position.x - local.x, local.x - core.end.x), 0.0)
		var dz_front := maxf(core.position.y - local.y, 0.0)
		var dz_back := maxf(local.y - core.end.y, 0.0)
		var w := clampf(1.0 - dx / PLOT_BLEND, 0.0, 1.0) * clampf(1.0 - dz_front / PLOT_BLEND, 0.0, 1.0) \
			* clampf(1.0 - dz_back / back_blend, 0.0, 1.0)
		if w <= 0.0:
			return
		w = smoothstep(0.0, 1.0, w)
		var original: float = heights.get(index, map.heights[index])
		var value := lerpf(original, target, w)
		if absf(value - map.heights[index]) < 0.001:
			return
		if not heights.has(index):
			heights[index] = map.heights[index]
		map.heights[index] = value
		changed[0] = _grow_area(changed[0], index))
	return changed[0]


## Lo que ya hay en el mapa, para no pisarlo: [{item, polygon, removable}].
func _plot_obstacles() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for item in map.objects:
		var definition := MapObjectCatalog.get_definition(item.definition_id)
		if definition == null:
			continue
		var half := MapObjectBuilder.footprint_half(item)
		var editable := is_layer_visible(map.layer_of_object(item)) and not _blocked(map.layer_of_object(item))
		var removable := editable and not MapObjectBuilder.is_building_kind(definition.kind) \
			and (definition.kind == "tree" or half.x * half.y * 4.0 < PLOT_REMOVABLE_AREA)
		list.append({"item": item, "polygon": _oriented_rect(Vector2(item.x, item.z), half, deg_to_rad(item.yaw_degrees)),
			"removable": removable, "new": false})
	for road in map.roads:
		if road.points.size() < 2:
			continue
		list.append({"road": RoadPath.sample(road.points, 1.0), "reach": road.width * 0.5 + 0.3,
			"bounds": RoadNetwork.bounds_of(road)})
	# Los soldados de las apariciones: ninguna pieza encima (el validador lo marcaría).
	for spawn in map.spawns:
		for point in map.squad_points(spawn):
			var p := Vector2(point.x, point.z)
			# Con margen: las huellas nuevas se miran achicadas un 10 %.
			var r := SPAWN_CLEARANCE + 0.8
			list.append({"item": null, "polygon": PackedVector2Array([p + Vector2(-r, -r), p + Vector2(r, -r), p + Vector2(r, r), p + Vector2(-r, r)]),
				"removable": false, "new": false})
	return list


## Huella en planta de una pieza de la parcela (achicada un poco para que las que se tocan no choquen).
func _entry_polygon(layout: Dictionary, entry: Dictionary) -> PackedVector2Array:
	var center: Vector3 = layout["center"]
	var right: Vector3 = layout["right"]
	var back: Vector3 = layout["back"]
	var c := center + right * float(entry["cx"]) + back * float(entry["cz"])
	var half: Vector2 = entry["half"]
	half = Vector2(maxf(half.x - maxf(0.02, half.x * 0.1), 0.01), maxf(half.y - maxf(0.02, half.y * 0.1), 0.01))
	var r := Vector2(right.x, right.z)
	var b := Vector2(back.x, back.z)
	var p := Vector2(c.x, c.z)
	return PackedVector2Array([p - r * half.x - b * half.y, p + r * half.x - b * half.y, p + r * half.x + b * half.y, p - r * half.x + b * half.y])


## "free", "clear" (solo hay cosas que se pueden quitar), "shared" (la valla de otra parcela puesta en la
## misma operación) o "blocked". Las piezas de la misma parcela
## (`own`) no se miran entre sí, salvo los frutales.
func _plot_obstacle_check(polygon: PackedVector2Array, role: String, obstacles: Array[Dictionary], own: Array[MapData.MapObject]) -> String:
	var center := (polygon[0] + polygon[2]) * 0.5
	var radius := polygon[0].distance_to(polygon[2]) * 0.5
	var verdict := "free"
	for obstacle in obstacles:
		if obstacle.has("road"):
			var bounds: Rect2 = obstacle["bounds"]
			if not bounds.grow(radius + float(obstacle["reach"])).has_point(center):
				continue
			var samples: RoadPath.Samples = obstacle["road"]
			var reach := float(obstacle["reach"])
			var grown := Geometry2D.offset_polygon(polygon, reach)
			for q in samples.positions:
				if q.distance_to(center) <= radius + reach and not grown.is_empty() and Geometry2D.is_point_in_polygon(q, grown[0]):
					return "blocked"
			continue
		var item: MapData.MapObject = obstacle["item"]
		if item != null and role != "fruit" and own.has(item):
			continue
		var other: PackedVector2Array = obstacle["polygon"]
		var other_center := (other[0] + other[2]) * 0.5
		if other_center.distance_to(center) > radius + other[0].distance_to(other[2]) * 0.5:
			continue
		if Geometry2D.intersect_polygons(polygon, other).is_empty():
			continue
		if bool(obstacle["removable"]) and plot_clear and role != "fruit" and not bool(obstacle["new"]):
			verdict = "clear"
		elif bool(obstacle["new"]) and (role == "fence" or role == "gate"):
			# La valla de la parcela vecina de la misma calle: se comparte.
			return "shared"
		else:
			return "blocked"
	return verdict


## Quita del mapa lo que se puede quitar y pisa `polygon`. Devuelve cuántos.
func _remove_in(polygon: PackedVector2Array, obstacles: Array[Dictionary]) -> int:
	if not plot_clear:
		return 0
	var count := 0
	for k in range(obstacles.size() - 1, -1, -1):
		var obstacle := obstacles[k]
		if obstacle.has("road") or not bool(obstacle["removable"]) or bool(obstacle["new"]):
			continue
		if Geometry2D.intersect_polygons(polygon, obstacle["polygon"]).is_empty():
			continue
		map.objects.erase(obstacle["item"])
		obstacles.remove_at(k)
		count += 1
	return count


var _plot_paint_note: String = ""


## JUG-165: pinta el patio de tierra y la huerta arada (marcados como pintados a mano) y les quita el pasto
## alto. Si el mapa ya tiene sus 4 texturas, usa una de la misma familia o no pinta (y lo avisa).
func _paint_plots(layouts: Array[Dictionary], ground: Dictionary, manual: Dictionary, grass: Dictionary, area: Rect2i) -> Rect2i:
	_plot_paint_note = ""
	if map.ground_layers.is_empty():
		var base := TextureLibrary.ids(BASE_GROUND_CATEGORY)
		if not base.is_empty():
			map.ground_layer_index(base[0])
	var yard_layer := _plot_layer(PLOT_YARD_TEXTURE, PLOT_YARD_CATEGORY)
	var garden_layer := _plot_layer(PLOT_GARDEN_TEXTURE, PLOT_GARDEN_CATEGORY)
	if yard_layer < 0 and garden_layer < 0:
		_plot_paint_note = "sin pintar patio ni huerta: el mapa ya tiene %d texturas de suelo" % MapData.MAX_GROUND_LAYERS
		return area
	if yard_layer < 0 or garden_layer < 0:
		_plot_paint_note = "sin pintar %s: el mapa ya tiene %d texturas de suelo" % ["el patio" if yard_layer < 0 else "la huerta", MapData.MAX_GROUND_LAYERS]
	var changed := [area]
	var has_grass := not map.grass_density.is_empty()
	for layout in layouts:
		var yard: Array[Rect2] = layout["yard"]
		var garden: Rect2 = layout["garden"]
		_plot_vertices(layout, 0.0, func(index: int, local: Vector2) -> void:
			var layer := -1
			for rect in yard:
				if rect.has_point(local):
					layer = yard_layer
					break
			if layer < 0 and garden.size != Vector2.ZERO and garden.has_point(local):
				layer = garden_layer
			if layer < 0:
				return
			if not ground.has(index):
				ground[index] = map.ground_word(index)
				manual[index] = 1 if map.is_ground_manual(index) else 0
			map.set_ground_word(index, MapData.FULL_WEIGHT << (8 * layer))
			map.set_ground_manual(index, true)
			if has_grass and map.grass_density[index] != 0:
				if not grass.has(index):
					grass[index] = map.grass_density[index]
				map.grass_density[index] = 0
			changed[0] = _grow_area(changed[0], index))
	return changed[0]


## Capa de suelo para `texture_id` (o una ya puesta de `category`, o la primera de `category`); -1 si no
## hay lugar.
func _plot_layer(texture_id: String, category: String) -> int:
	var known := TextureLibrary.ids(category)
	var id := texture_id if known.has(texture_id) else (known[0] if not known.is_empty() else "")
	if id.is_empty():
		return -1
	var layer := map.ground_layer_index(id, false)
	if layer >= 0:
		return layer
	for other in known:
		layer = map.ground_layer_index(other, false)
		if layer >= 0:
			return layer
	return map.ground_layer_index(id)


# --- Entrada y vista previa de la parcela ---

## JUG-165: con «Calle con casas», el clic empieza el arrastre; al soltar se pone la calle (o, si fue un
## clic sobre un camino, las parcelas a lo largo de él).
func _plot_press(hit: Vector3) -> void:
	if plot_street:
		_plot_drag_start = snap_point(hit)
	else:
		place_plot(hit)


func _plot_release(hit: Vector3) -> void:
	if not _plot_drag_start.is_finite():
		return
	var start := _plot_drag_start
	_plot_drag_start = Vector3.INF
	var end := snap_point(hit) if hit.is_finite() else start
	if Vector2(end.x - start.x, end.z - start.z).length() >= PLOT_STREET_DRAG_MIN:
		place_street(PackedVector2Array([Vector2(start.x, start.z), Vector2(end.x, end.z)]), plot_street_road)
		return
	var road_id := road_at(start)
	if road_id.is_empty():
		_say("Calle con casas: arrastrá a lo largo de la calle, o hacé clic sobre un camino.")
		return
	place_street_along_road(road_id)


func _build_plot_preview() -> void:
	_plot_preview = MeshInstance3D.new()
	_plot_preview.name = "PlotPreview"
	_plot_preview.mesh = ImmediateMesh.new()
	_plot_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	_plot_preview.material_override = material
	_plot_preview.visible = false
	add_child(_plot_preview)


## Vista previa de la parcela bajo el ratón: valla (amarillo), portón (celeste), casa y anexos (naranja),
## frutales (verde). Con «Calle con casas»: los contornos de las parcelas de la calle que se arrastra o del
## camino bajo el ratón.
func _update_plot_preview(hit: Vector3) -> void:
	if _plot_preview == null:
		return
	_plot_preview.visible = tool == Tool.PLOT and hit.is_finite()
	if not _plot_preview.visible:
		return
	var mesh := _plot_preview.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var center := snap_point(hit)
	if plot_street:
		var points := PackedVector2Array()
		var offset := 0.0
		if _plot_drag_start.is_finite() and Vector2(center.x - _plot_drag_start.x, center.z - _plot_drag_start.z).length() >= PLOT_STREET_DRAG_MIN:
			points = PackedVector2Array([Vector2(_plot_drag_start.x, _plot_drag_start.z), Vector2(center.x, center.z)])
			offset = _street_offset(PLOT_STREET_ROAD_WIDTH if plot_street_road else 0.0, MapData.Road.DEFAULT_SHOULDER if plot_street_road else 0.0)
			_plot_line(mesh, points, Color(0.4, 0.85, 1.0))
		else:
			var road := map.find_road(road_at(center))
			if road != null:
				points = road.points
				offset = _street_offset(road.width, road.shoulder)
		if points.size() < 2:
			_plot_preview.visible = false
			return
		var depth := floorf(clampf(roundf(plot_depth / PLOT_PIECE) * PLOT_PIECE, PLOT_MIN_DEPTH, PLOT_MAX_DEPTH) / PLOT_PIECE) * PLOT_PIECE
		var width := floorf(clampf(roundf(plot_width / PLOT_PIECE) * PLOT_PIECE, PLOT_MIN_WIDTH, PLOT_MAX_WIDTH) / PLOT_PIECE) * PLOT_PIECE
		for plot in street_plots(points, offset):
			var yaw := float(plot["yaw"])
			var right := Vector3(cos(deg_to_rad(yaw)), 0, -sin(deg_to_rad(yaw)))
			var back := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
			_plot_rect(mesh, plot["center"], right, back, Vector2.ZERO, Vector2(width, depth) * 0.5, Color(1.0, 0.9, 0.3))
		return
	var layout := plot_layout(center, place_yaw)
	var right: Vector3 = layout["right"]
	var back: Vector3 = layout["back"]
	var hw := float(layout["width"]) * 0.5
	var hd := float(layout["depth"]) * 0.5
	_plot_rect(mesh, center, right, back, Vector2.ZERO, Vector2(hw, hd), Color(1.0, 0.9, 0.3))
	for entry: Dictionary in layout["items"]:
		var role := str(entry["role"])
		if role == "fence":
			continue
		var color := Color(0.4, 0.85, 1.0) if role == "gate" else (Color(0.45, 0.9, 0.35) if role == "fruit" else Color(1.0, 0.55, 0.15))
		_plot_rect(mesh, center, right, back, Vector2(float(entry["cx"]), float(entry["cz"])), entry["half"], color)


func _plot_line(mesh: ImmediateMesh, points: PackedVector2Array, color: Color) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for q in RoadPath.sample(points, 2.0).positions:
		var p := Vector3(q.x, 0, q.y)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(Vector3(p.x, map.height_at(p) + 0.2, p.z))
	mesh.surface_end()


func _plot_rect(mesh: ImmediateMesh, center: Vector3, right: Vector3, back: Vector3, at: Vector2, half: Vector2, color: Color) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var corners: Array[Vector2] = [at + Vector2(-half.x, -half.y), at + Vector2(half.x, -half.y), at + Vector2(half.x, half.y),
		at + Vector2(-half.x, half.y), at + Vector2(-half.x, -half.y)]
	for n in corners.size() - 1:
		var a := corners[n]
		var b := corners[n + 1]
		var pieces := maxi(1, ceili(a.distance_to(b) / 2.0))
		for m in pieces:
			var q := a.lerp(b, float(m) / pieces)
			var p := center + right * q.x + back * q.y
			mesh.surface_set_color(color)
			mesh.surface_add_vertex(Vector3(p.x, map.height_at(p) + 0.2, p.z))
	var last := center + right * corners[4].x + back * corners[4].y
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(Vector3(last.x, map.height_at(last) + 0.2, last.z))
	mesh.surface_end()
