class_name BmisActionMatrix
extends Control

## JUG-297, JUG-298: matriz 4 × 3 de órdenes, por páginas (infantería, vehículos). Las acciones se declaran en `PAGES`
## (rótulo, icono, ayuda) y lo que hacen se conecta con `bind` o `bind_checked`: agregar una es agregar un renglón y
## conectarla. Las que todavía no están conectadas se ven apagadas y su ayuda lo dice.

const FRAME: Texture2D = preload("res://assets/ui/bmis/matrix_frame.png")
const FRAME_SIZE: Vector2 = Vector2(615, 461)
const KEY_X: Array[int] = [52, 188, 323, 459]
const KEY_Y: Array[int] = [46, 180, 313]
const KEY_SIZE: float = 109.0
const REFRESH_SECONDS: float = 0.15
const NOT_YET: String = " · en este mapa no hay a quién mandárselo"
const INFANTRY: StringName = &"infantry"
const VEHICLE: StringName = &"vehicle"
## JUG-302: páginas que se abren desde una tecla de infantería.
const MARCH: StringName = &"march"
const CQB: StringName = &"cqb"
const HEAL: StringName = &"heal"
const SQUADS: StringName = &"squads"
## Por página, en el orden de la lámina: [id, rótulo, icono, ayuda]; `[]` es un hueco sin tecla. El id es único entre
## todas.
const PAGES: Dictionary[StringName, Array] = {
	INFANTRY: [
		["fast_march", "MARCHA\nRÁPIDA", "fast_march", "Elegir cómo van con un clic derecho: normal, corriendo, apuntando o en sigilo. La elegida queda puesta"],
		["hold_fire", "NO\nDISPARAR", "hold_fire", "Alto el fuego: no disparan aunque vean al enemigo (H)"],
		["fire_at_will", "DISPARO AL\nCONTACTO", "fire_at_will", "Fuego a discreción: disparan a lo que ven (H)"],
		["cqb", "CQB", "cqb", "Entrar, despejar o defender una casa, y cómo apoyan los que quedan afuera"],
		["grenades", "GRANADAS", "grenades", "Granada de mano: después, clic en el lugar (hasta 30 m). La lanza el más cercano que puede (G)"],
		["smoke", "HUMO", "smoke", "Granada de humo: después, clic en el lugar (hasta 30 m). Tapa la vista cerca de un minuto (Mayús + G)"],
		["heal", "CURAR", "heal", "Mandar a atender heridos y elegir si van solos (X: atender al más urgente)"],
		["retreat", "REPLIEGUE", "retreat", "Corren al sitio cercano con menos peligro según los enemigos que recuerdan (B)"],
		["squads", "ESCUADRO-\nNES", "squads", "Lista de escuadrones, avance por saltos y unir escuadrones"],
		["cover", "CUBRIR", "cover", "Toman posiciones a cubierto donde están (C). Para elegir el lugar: Ctrl + clic derecho"],
		["support", "APOYO", "support", "Los elegidos se quedan y suprimen al enemigo mientras otros avanzan. Otra orden, o apretar de nuevo, lo termina (F)"],
		["suppress", "SUPRESIÓN", "suppress", "Fuego de supresión: después, clic en la zona (también Alt + clic derecho)"],
	],
	VEHICLE: [
		["weapon", "ARMA", "weapon", "Cambia de arma o de munición. Explosiva: contra infantería y casas. Perforante: contra blindados. Coaxial: contra infantería"],
		["missile", "MISIL", "missile", "Prepara el lanzador; después, clic derecho sobre el blanco (quieto; 65 m o más el TOW, 40 m el Kornet). Otra vez: cancela (M)"],
		["smoke_salvo", "GRANADAS\nDE HUMO", "smoke_salvo", "Salva de granadas de humo (G)"],
		["door", "HUMO DE\nMOTOR", "engine_smoke", "Prende o apaga el humo de motor (Mayús + G)"],
		["dismount", "DESEM-\nBARCAR", "dismount", "Los pasajeros bajan y se abren en abanico (U)"],
		["ramp", "BAJAR\nRAMPA", "ramp", "Baja o sube la rampa trasera (B)"],
		["escort", "ESCOLTA", "escort", "Los que bajaron siguen al vehículo detrás, en dos filas, cuando anda (el vehículo va despacio)"],
		["medevac", "EVACUACIÓN\nMÉDICA", "medevac", "Junta a los heridos cercanos, los carga y los atiende a bordo (X)"],
		["vehicle_back", "< BACK", "", "Vuelve: con soldados también elegidos, a sus órdenes; si no, suelta el vehículo"],
		["repair", "REPARAR\nORUGAS", "repair", "Reparación en el campo: con el vehículo quieto, lleva el tiempo de su ficha"],
		["bail_out", "ABANDONAR", "bail_out", "Todos salen por la rampa y las escotillas y se alejan. Otra vez: cancela (P)"],
		["stop", "DETENER", "stop", "Se para y deja de disparar (Espacio)"],
	],
	MARCH: [
		["march_normal", "NORMAL", "march_normal", "Trote con el arma baja: el paso de siempre"],
		["march_run", "RÁPIDA", "fast_march", "Corriendo, derecho al lugar. Se cansan y no disparan bien (también con doble clic derecho)"],
		["march_aim", "APUNTANDO", "march_aim", "Trote con el arma al hombro, listos para tirar (también Mayús + clic derecho)"],
		["march_stealth", "SIGILO", "march_stealth", "Paso que no se oye, rodeando lo que el enemigo bate (también Ctrl + Mayús + clic derecho)"],
		[], [], [], [], ["march_back", "< BACK", "", "Vuelve a las órdenes"], [], [], [],
	],
	CQB: [
		["cqb_enter", "ENTRAR", "door", "Después, clic en la casa: entran y se agrupan, sin despejar"],
		["cqb_tactical", "ENTRADA\nTÁCTICA", "cqb", "Después, clic en la casa: la despejan habitación por habitación, apuntando"],
		["cqb_aggressive", "ENTRADA\nAGRESIVA", "breach", "Después, clic en la casa: igual, con una granada en cada habitación y más rápido"],
		["cqb_defend", "DEFENDER", "cover", "Después, clic en la casa: se reparten y cubren por dónde entraría el enemigo"],
		["cqb_support", "APOYO:\nSUPRESIÓN", "suppress", "Qué hacen desde afuera los que no entran: suprimir, granadas por las ventanas o humo"],
		["cqb_clear", "DESPEJAR\nAL PASO", "cqb", "Encendida: al cruzar una casa, el escuadrón despeja las habitaciones del camino"],
		[], [], ["cqb_back", "< BACK", "", "Vuelve a las órdenes"], [], [], [],
	],
	HEAL: [
		["heal_nearest", "ATENDER", "heal", "Va uno al herido más urgente: primero al que necesita RCP, después al más cercano (X)"],
		["heal_auto", "RESCATE:\nAUTOMÁTICO", "rescue", "Automático: van solos por un compañero caído si pueden. Manual: solo cuando lo ordenas"],
		[], [], [], [], [], [], ["heal_back", "< BACK", "", "Vuelve a las órdenes"], [], [], [],
	],
	SQUADS: [
		["squads_list", "LISTA", "squads", "Muestra u oculta la lista de escuadrones con todas sus opciones"],
		["squads_whole", "ESCUADRÓN\nENTERO", "squads", "Elige a todos los compañeros de los que ya están elegidos (también doble clic)"],
		["squads_advance", "AVANCE\nTÁCTICO", "support", "Encendida: con un clic derecho avanzan por saltos, unos cubren y otros se mueven"],
		["squads_bounds", "SALTOS:\nSUCESIVOS", "march_aim", "Sucesivos: adelante va siempre la misma pareja. Alternos: se van pasando"],
		["squads_merge", "UNIR", "merge", "Une los escuadrones elegidos en uno, si entran"],
		[], [], [], ["squads_back", "< BACK", "", "Vuelve a las órdenes"], [], [], [],
	],
}

var page: StringName = INFANTRY
var keys: Dictionary[String, BmisKey] = {}
## Por acción: () -> String, por qué no se puede ("" si se puede).
var _refusal: Dictionary[String, Callable] = {}
var _lit: Dictionary[String, Callable] = {}
## Por acción: () -> Dictionary con lo que cambia de la tecla: "label", "icon", "help".
var _face: Dictionary[String, Callable] = {}
var _help: Dictionary[String, String] = {}
var _icons: Dictionary[String, Texture2D] = {}
var _left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for page_id in PAGES:
		for entry: Array in PAGES[page_id]:
			if entry.is_empty():
				continue
			var key := BmisKey.new()
			key.name = entry[0]
			key.kind = BmisKey.Kind.ACTION
			key.label = entry[1]
			key.tooltip_text = entry[3] + NOT_YET
			key.icon = _icon(entry[2])
			key.disabled = true
			key.visible = page_id == page
			keys[entry[0]] = key
			_help[entry[0]] = entry[3]
			add_child(key)


func show_page(which: StringName) -> void:
	if page == which:
		return
	page = which
	for page_id in PAGES:
		for entry: Array in PAGES[page_id]:
			if not entry.is_empty():
				keys[entry[0]].visible = page_id == page
	refresh()


## Conecta la acción `id`: `action` al apretar; `available` y `lit` dicen (cada REFRESH_SECONDS) si se puede y si
## está puesta.
func bind(id: String, action: Callable, available: Callable, lit: Callable = Callable()) -> void:
	bind_checked(id, action, func() -> String: return "" if available.call() else "nada elegido que pueda hacerlo", lit)


## Como `bind`, pero `refusal` da el motivo ("" si se puede), que sale en la ayuda, y `face` lo que la tecla muestra.
func bind_checked(id: String, action: Callable, refusal: Callable, lit: Callable = Callable(), face: Callable = Callable()) -> void:
	keys[id].pressed.connect(func() -> void:
		action.call()
		refresh())
	_refusal[id] = refusal
	keys[id].tooltip_text = _help[id]
	if lit.is_valid():
		_lit[id] = lit
	if face.is_valid():
		_face[id] = face


func set_unit(unit: float) -> void:
	size = FRAME_SIZE * unit
	for page_id in PAGES:
		for i in PAGES[page_id].size():
			if PAGES[page_id][i].is_empty():
				continue
			var key := keys[PAGES[page_id][i][0]]
			key.unit = unit
			@warning_ignore("integer_division")
			key.position = Vector2(KEY_X[i % 4], KEY_Y[i / 4]) * unit
			key.size = Vector2.ONE * KEY_SIZE * unit
	queue_redraw()


func refresh() -> void:
	_left = REFRESH_SECONDS
	for entry: Array in PAGES[page]:
		var id: String = "" if entry.is_empty() else entry[0]
		if not _refusal.has(id):
			continue
		var key := keys[id]
		var why: String = _refusal[id].call()
		var face: Dictionary = _face[id].call() if _face.has(id) else {}
		var help: String = face.get("help", _help[id])
		key.label = face.get("label", key.label)
		if face.has("icon"):
			key.icon = _icon(face["icon"])
		key.tooltip_text = help if why.is_empty() else "%s\nNo se puede: %s" % [help, why]
		key.disabled = not why.is_empty()
		key.lit = _lit.has(id) and (not key.disabled or _face.has(id)) and _lit[id].call()
		key.queue_redraw()


func refresh_font() -> void:
	for key: BmisKey in keys.values():
		key.queue_redraw()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0 and is_visible_in_tree():
		refresh()


func _draw() -> void:
	draw_texture_rect(FRAME, Rect2(Vector2.ZERO, size), false)


func _icon(icon_name: String) -> Texture2D:
	if icon_name.is_empty():
		return null
	if not _icons.has(icon_name):
		_icons[icon_name] = load("res://assets/ui/bmis/icon_%s.png" % icon_name)
	return _icons[icon_name]
