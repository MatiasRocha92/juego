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
const NOT_YET: String = " · todavía sin conectar (etapa 4 del HUD)"
const INFANTRY: StringName = &"infantry"
const VEHICLE: StringName = &"vehicle"
## Por página, en el orden de la lámina: [id, rótulo, icono, ayuda]. El id es único entre todas.
const PAGES: Dictionary[StringName, Array] = {
	INFANTRY: [
		["fast_march", "MARCHA\nRÁPIDA", "fast_march", "Ir corriendo"],
		["hold_fire", "NO\nDISPARAR", "hold_fire", "Alto el fuego: no disparan aunque vean al enemigo (H)"],
		["fire_at_will", "DISPARO AL\nCONTACTO", "fire_at_will", "Fuego a discreción: disparan a lo que ven (H)"],
		["cqb", "CQB", "cqb", "Entrar y despejar edificios"],
		["grenades", "GRANADAS", "grenades", "Lanzar granadas"],
		["smoke", "HUMO", "smoke", "Tapar con humo"],
		["heal", "CURAR", "heal", "Atender a los heridos"],
		["retreat", "REPLIEGUE", "retreat", "Retirarse a cubierto"],
		["squads", "ESCUADRO-\nNES", "squads", "Muestra u oculta la lista de escuadrones y sus opciones"],
		["cover", "CUBRIR", "cover", "Tomar posiciones a cubierto"],
		["support", "APOYO", "support", "Cubrir con fuego a los que avanzan"],
		["suppress", "SUPRESIÓN", "suppress", "Fuego de supresión sobre una zona"],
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
	if lit.is_valid():
		_lit[id] = lit
	if face.is_valid():
		_face[id] = face


func set_unit(unit: float) -> void:
	size = FRAME_SIZE * unit
	for page_id in PAGES:
		for i in PAGES[page_id].size():
			var key := keys[PAGES[page_id][i][0]]
			key.unit = unit
			@warning_ignore("integer_division")
			key.position = Vector2(KEY_X[i % 4], KEY_Y[i / 4]) * unit
			key.size = Vector2.ONE * KEY_SIZE * unit
	queue_redraw()


func refresh() -> void:
	_left = REFRESH_SECONDS
	for entry: Array in PAGES[page]:
		var id: String = entry[0]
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
