class_name BuildingMenu
extends PopupMenu

## JUG-042 (D226): menú de la casa. Un clic izquierdo en una casa (`SelectionController.building_clicked`)
## lo abre en el puntero; la elección manda a la selección a entrar (`CommandInput.issue_building_entry`):
## - «Entrar»: sin despejar, se agrupan dentro;
## - «Entrada táctica»: despejan todas las habitaciones (en fila, de uno en uno, apuntando, D224);
## - «Entrada agresiva»: igual, con una granada en cada habitación antes de entrar, más seguido y
##   disparando a las esquinas;
## - «Defender la casa» (JUG-077): se reparten por las habitaciones y cubren por dónde entraría el
##   enemigo (`CommandInput.issue_building_defense`).
## Sin soldados seleccionados, solo lo dice. Solo escribe por CommandInput.

const FONT_SIZE: int = 13
const ENTRIES: Array[Dictionary] = [
	{"text": "Entrar", "mode": Command.CLEAR_NONE},
	{"text": "Entrada táctica", "mode": Command.CLEAR_TACTICAL},
	{"text": "Entrada agresiva (granadas)", "mode": Command.CLEAR_AGGRESSIVE},
	{"text": "Defender la casa", "mode": DEFEND_MODE},
]
## JUG-077 (F6-7): la entrada «Defender la casa» (OCCUPY_COVER_LINE con Command.DEFEND_PARAMETER).
const DEFEND_MODE: String = "defend"
const NO_SELECTION_TEXT: String = "Selecciona soldados para entrar"

var _selection: SelectionController
var _command_input: CommandInput
var _building: Building
var _point: Vector3


func setup(selection: SelectionController, command_input: CommandInput) -> void:
	name = "BuildingMenu"
	_selection = selection
	_command_input = command_input
	add_theme_font_size_override("font_size", FONT_SIZE)
	selection.building_clicked.connect(open_at)
	id_pressed.connect(choose)


## Abre el menú de `building` en `screen_pos`; `point` es donde cayó el clic.
func open_at(building: Building, point: Vector3, screen_pos: Vector2) -> void:
	_building = building
	_point = point
	clear()
	var room_id := building.entrance_at(point)
	if room_id == Building.OUTSIDE:
		room_id = building.room_at(point)
	add_separator(building.display_name_of(room_id) if room_id != Building.OUTSIDE else "Casa")
	if _selection.selected_ids().is_empty():
		add_item(NO_SELECTION_TEXT, ENTRIES.size())
		set_item_disabled(item_count - 1, true)
	else:
		for i in ENTRIES.size():
			add_item(ENTRIES[i]["text"], i)
	popup(Rect2i(Vector2i(screen_pos), Vector2i.ZERO))


## Elige la entrada `id` (índice de ENTRIES). Devuelve la orden, o null.
func choose(id: int) -> CommandResult:
	hide()
	if _building == null or id < 0 or id >= ENTRIES.size() or _selection.selected_ids().is_empty():
		return null
	if ENTRIES[id]["mode"] == DEFEND_MODE:
		return _command_input.issue_building_defense(_building, _point)
	return _command_input.issue_building_entry(ENTRIES[id]["mode"], _building, _point)
