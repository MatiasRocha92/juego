class_name TrenchMenu
extends PopupMenu

## JUG-320 (D634): qué hacer con una trinchera ya cavada o con un refugio (T con el cursor encima). Solo pregunta: `chosen` lleva
## la elección y quien escucha (MapLab) la cumple.

## `kind_id`: tipo de refugio (ShelterKind.id) con Action.SHELTER.
signal chosen(action: Action, trench: Trench, kind_id: String)

enum Action { BRACE, SHELTER, NEW_TRENCH, REPAIR, REMOVE }

const FONT_SIZE: int = 13
## Las entradas de los tipos de refugio: este número más su lugar en ShelterKind.all().
const KINDS_FROM: int = 100

var _trench: Trench


func _init() -> void:
	name = "TrenchMenu"
	add_theme_font_size_override("font_size", FONT_SIZE)
	id_pressed.connect(func(id: int) -> void: choose(id))


## `have_soldiers`: hay soldados seleccionados que pueden trabajar. `shelter`: la trinchera es un refugio terminado;
## `damaged`: le hace falta reparación.
func open_at(trench: Trench, have_soldiers: bool, damaged: bool, screen_pos: Vector2) -> void:
	_trench = trench
	clear()
	if trench.roofed:
		add_separator("%s (hasta %d soldados)" % [ShelterKind.of(trench).title, ShelterKind.of(trench).capacity])
		_entry("Reparar el refugio" if damaged else "Reparar el refugio (está entero)", Action.REPAIR, damaged and have_soldiers)
		_entry("Quitar el refugio", Action.REMOVE, true)
	else:
		add_separator("Trinchera")
		var pending := trench.sections_to_brace()
		var braced := 0
		for k in trench.section_count():
			braced += 1 if trench.is_braced(k) else 0
		if pending == 0:
			_entry("Reforzada con tablas y troncos" if braced > 0 else "No se puede reforzar (poco honda)", Action.BRACE, false)
		else:
			_entry("%s con tablas y troncos (%.0f m)" % ["Reparar el refuerzo" if braced > pending else "Reforzar", pending * Trench.SECTION],
				Action.BRACE, have_soldiers)
		var kinds := ShelterKind.all()
		for n in kinds.size():
			_entry("Poner un %s (hasta %d soldados, %.0f s)" % [kinds[n].title.to_lower(), kinds[n].capacity, kinds[n].dig_seconds + kinds[n].build_seconds], KINDS_FROM + n, true)
			set_item_tooltip(item_count - 1, "Asoma %.0f cm del suelo%s" % [kinds[n].rise() * 100.0, "; aguanta mucho menos" if kinds[n].frailty > 1.3 else ""])
	_entry("Trazar una trinchera nueva desde aquí", Action.NEW_TRENCH, true)
	if not have_soldiers:
		add_separator("Selecciona soldados para que trabajen")
	popup(Rect2i(Vector2i(screen_pos), Vector2i.ZERO))


func _entry(text: String, action: int, enabled: bool) -> void:
	add_item(text, action)
	set_item_disabled(item_count - 1, not enabled)


func choose(id: int) -> void:
	hide()
	if _trench != null:
		if id >= KINDS_FROM:
			chosen.emit(Action.SHELTER, _trench, ShelterKind.all()[id - KINDS_FROM].id)
		else:
			chosen.emit(id as Action, _trench, "")
