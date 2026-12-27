class_name SquadPanel
extends PanelContainer

## Panel de escuadrones (D121), abajo en el centro (a la izquierda está la ayuda del HUD): un renglón por escuadrón del bando que
## manda el jugador, con
## - el nombre, capaces / miembros y heridos (clic: seleccionarlo; Shift + clic: añadirlo);
## - el botón del rescate, que alterna entre automático (prudente) y manual;
## - el botón del avance (D126), que alterna entre directo y táctico (por saltos, cubriéndose);
## - el de los saltos (D129): sucesivos o alternos;
## - el del apoyo exterior en una entrada (JUG-061, D245): supresión, granadas o humo por las
##   ventanas;
## - «Unir a…»: une este escuadrón a otro (SquadRoster.merge; si no se puede, dice por qué).
## Lee SquadRoster y los soldados; solo escribe por SquadRoster y por la selección.

const MARGIN: int = 12
const REFRESH_SECONDS: float = 0.25
const FONT_SIZE: int = 13
## Lo que alterna el botón de rescate, en orden (IMMEDIATE no se ofrece al jugador).
const OFFERED_POLICIES: Array[Squad.RescuePolicy] = [Squad.RescuePolicy.PRUDENT, Squad.RescuePolicy.MANUAL]
const POLICY_BUTTON_TEXT: Dictionary = {
	Squad.RescuePolicy.PRUDENT: "Rescate: automático",
	Squad.RescuePolicy.MANUAL: "Rescate: manual",
	Squad.RescuePolicy.IMMEDIATE: "Rescate: inmediato",
}
const ADVANCE_BUTTON_TEXT: Dictionary = {false: "Avance: directo", true: "Avance: táctico"}
const CLEAR_BUTTON_TEXT: Dictionary = {false: "Despejar: no", true: "Despejar: sí"}
const BOUNDS_BUTTON_TEXT: Dictionary = {
	Squad.BoundMode.SUCCESSIVE: "Saltos: sucesivos",
	Squad.BoundMode.ALTERNATE: "Saltos: alternos",
}
const MERGE_PLACEHOLDER: String = "Unir a…"
const SUPPORT_BUTTON_TEXT: Dictionary = {
	Squad.SUPPORT_SUPPRESS: "Apoyo: supresión",
	Squad.SUPPORT_FRAG: "Apoyo: granadas",
	Squad.SUPPORT_SMOKE: "Apoyo: humo",
}
const SUPPORT_LOG_TEXT: Dictionary = {
	Squad.SUPPORT_SUPPRESS: "quien no entre en una casa disparará por las ventanas",
	Squad.SUPPORT_FRAG: "quien no entre en una casa lanzará granadas por las ventanas",
	Squad.SUPPORT_SMOKE: "quien no entre en una casa lanzará humo por las ventanas",
}

var _lab: Lab
var _rows := VBoxContainer.new()
var _faction: String = ""
var _dirty: bool = true
var _refresh_left: float = 0.0
## JUG-297: lo que deja libre debajo y si está plegado (el HUD BMIS lo pone encima de su consola).
var bottom_margin: int = MARGIN
var collapsed: bool = false:
	set(value):
		collapsed = value
		visible = not collapsed and _rows.get_child_count() > 0
		if visible:
			_place()


func setup(lab: Lab) -> void:
	_lab = lab
	name = "SquadPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.55)
	style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	add_child(column)
	var title := Label.new()
	title.text = "Escuadrones"
	title.add_theme_font_size_override("font_size", FONT_SIZE)
	column.add_child(title)
	column.add_child(_rows)
	_lab.squads.squads_changed.connect(func() -> void: _dirty = true)
	_rebuild()


## Renglones del panel (pruebas): el ID de escuadrón de cada uno, en orden.
func row_ids() -> Array[String]:
	var ids: Array[String] = []
	for row in _rows.get_children():
		if not row.is_queued_for_deletion():
			ids.append(String(row.name))
	return ids


## El botón de rescate de `squad_id`: pasa a la siguiente política ofrecida.
func toggle_policy(squad_id: String) -> void:
	var squad := _lab.squads.get_squad(squad_id)
	if squad == null:
		return
	var index := OFFERED_POLICIES.find(squad.rescue_policy)
	var next := OFFERED_POLICIES[(index + 1) % OFFERED_POLICIES.size()]
	_lab.squads.set_rescue_policy(squad_id, next)
	_lab.hud.add_log("%s: rescate %s" % [squad.display_name(), Squad.RESCUE_POLICY_TEXT[next]])


## El botón de avance de `squad_id` (D126): directo ↔ táctico.
func toggle_advance(squad_id: String) -> void:
	var squad := _lab.squads.get_squad(squad_id)
	if squad == null:
		return
	_lab.squads.set_tactical_advance(squad_id, not squad.tactical_advance)
	_lab.hud.add_log("%s: avance %s" % [squad.display_name(), "táctico (por saltos, cubriéndose)" if squad.tactical_advance else "directo"])


## El botón de despejar de `squad_id` (D224): entrar despejando las habitaciones o no.
func toggle_clear_rooms(squad_id: String) -> void:
	var squad := _lab.squads.get_squad(squad_id)
	if squad == null:
		return
	_lab.squads.set_clear_rooms(squad_id, not squad.clear_rooms)
	var text := "entra despejando las habitaciones" if squad.clear_rooms else "cruza las habitaciones sin despejarlas"
	_lab.hud.add_log("%s: %s" % [squad.display_name(), text])


## JUG-061 (D245): el botón del apoyo exterior de `squad_id`: supresión → granadas → humo.
func cycle_entry_support(squad_id: String) -> void:
	var squad := _lab.squads.get_squad(squad_id)
	if squad == null:
		return
	var index := Squad.SUPPORT_MODES.find(squad.entry_support)
	var next := Squad.SUPPORT_MODES[(index + 1) % Squad.SUPPORT_MODES.size()]
	_lab.squads.set_entry_support(squad_id, next)
	_lab.hud.add_log("%s: %s" % [squad.display_name(), SUPPORT_LOG_TEXT[next]])


## El botón de saltos de `squad_id` (D129): sucesivos ↔ alternos.
func toggle_bound_mode(squad_id: String) -> void:
	var squad := _lab.squads.get_squad(squad_id)
	if squad == null:
		return
	var next := Squad.BoundMode.ALTERNATE if squad.bound_mode == Squad.BoundMode.SUCCESSIVE \
		else Squad.BoundMode.SUCCESSIVE
	_lab.squads.set_bound_mode(squad_id, next)
	_lab.hud.add_log("%s: saltos %s" % [squad.display_name(), Squad.BOUND_MODE_TEXT[next]])


## «Unir a…»: "" si se unió, o el motivo (también en el registro).
func request_merge(from_id: String, into_id: String) -> String:
	var from := _lab.squads.get_squad(from_id)
	var into := _lab.squads.get_squad(into_id)
	var from_name := from.display_name() if from != null else from_id
	var into_name := into.display_name() if into != null else into_id
	var blocker := _lab.squads.merge(from_id, into_id)
	if blocker.is_empty():
		_lab.hud.add_log("El %s se une al %s" % [from_name, into_name])
	else:
		_lab.hud.add_log("No se puede unir el %s al %s: %s" % [from_name, into_name, blocker])
	return blocker


func select_squad(squad_id: String, additive: bool) -> void:
	var squad := _lab.squads.get_squad(squad_id)
	if squad != null:
		_lab.selection.select_squad(squad, additive)


func _process(delta: float) -> void:
	if _lab == null:
		return
	if _dirty or _faction != _lab.controlled_faction_id:
		_rebuild()
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_update_texts()


func _rebuild() -> void:
	_dirty = false
	var squads := _lab.squads.squads_of(_lab.controlled_faction_id)
	# JUG-019: al morir un soldado cambia el escuadrón pero no la lista; rehacer los renglones
	# (botones y desplegables nuevos) costaba ≈ 15 ms en ese cuadro. Basta con los textos.
	if _faction == _lab.controlled_faction_id and _same_rows(squads):
		_update_texts()
		return
	_faction = _lab.controlled_faction_id
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	for squad in squads:
		var squad_id := squad.squad_id
		var row := HBoxContainer.new()
		row.name = squad_id
		var select := _button("Select")
		select.pressed.connect(func() -> void: select_squad(squad_id, Input.is_key_pressed(KEY_SHIFT)))
		row.add_child(select)
		var policy := _button("Policy")
		policy.pressed.connect(func() -> void: toggle_policy(squad_id))
		row.add_child(policy)
		var advance := _button("Advance")
		advance.pressed.connect(func() -> void: toggle_advance(squad_id))
		row.add_child(advance)
		var bounds := _button("Bounds")
		bounds.pressed.connect(func() -> void: toggle_bound_mode(squad_id))
		row.add_child(bounds)
		var clear := _button("Clear")
		clear.pressed.connect(func() -> void: toggle_clear_rooms(squad_id))
		row.add_child(clear)
		var support := _button("Support")
		support.pressed.connect(func() -> void: cycle_entry_support(squad_id))
		row.add_child(support)
		var merge := OptionButton.new()
		merge.name = "Merge"
		merge.focus_mode = Control.FOCUS_NONE
		merge.add_theme_font_size_override("font_size", FONT_SIZE)
		merge.add_item(MERGE_PLACEHOLDER)
		for other in squads:
			if other != squad:
				merge.add_item(other.display_name())
				merge.set_item_metadata(merge.item_count - 1, other.squad_id)
		merge.disabled = merge.item_count < 2
		merge.item_selected.connect(func(index: int) -> void:
			merge.select(0)
			if index > 0:
				request_merge(squad_id, String(merge.get_item_metadata(index))))
		row.add_child(merge)
		_rows.add_child(row)
	_update_texts()
	# Sin escuadrones (otro bando sin soldados), el panel no ocupa sitio.
	visible = not squads.is_empty() and not collapsed


## Los renglones son ya los de `squads`, en su orden y con los mismos nombres en «Unir a…».
func _same_rows(squads: Array) -> bool:
	var rows := _rows.get_children()
	if rows.size() != squads.size():
		return false
	for i in rows.size():
		if String(rows[i].name) != squads[i].squad_id:
			return false
		var merge := rows[i].get_node("Merge") as OptionButton
		if merge.item_count != squads.size():
			return false
		var others := 0
		for other in squads:
			if other != squads[i]:
				others += 1
				if merge.get_item_text(others) != other.display_name():
					return false
	return true


func _update_texts() -> void:
	_refresh_left = REFRESH_SECONDS
	for row in _rows.get_children():
		var squad := _lab.squads.get_squad(String(row.name))
		if squad == null:
			continue
		var capable := _lab.squads.capable_members(squad).size()
		var casualties := _lab.squads.casualty_count(squad)
		var wounded := " · %d herido%s" % [casualties, "" if casualties == 1 else "s"] if casualties > 0 else ""
		(row.get_node("Select") as Button).text = "%s · %d/%d%s" % [squad.display_name(), capable,
			squad.member_ids.size(), wounded]
		(row.get_node("Policy") as Button).text = POLICY_BUTTON_TEXT[squad.rescue_policy]
		(row.get_node("Advance") as Button).text = ADVANCE_BUTTON_TEXT[squad.tactical_advance]
		var bounds := row.get_node("Bounds") as Button
		bounds.text = BOUNDS_BUTTON_TEXT[squad.bound_mode]
		# Solo cuenta con el avance táctico.
		bounds.disabled = not squad.tactical_advance
		(row.get_node("Clear") as Button).text = CLEAR_BUTTON_TEXT[squad.clear_rooms]
		(row.get_node("Support") as Button).text = SUPPORT_BUTTON_TEXT[squad.entry_support]
	_place()


## Abajo en el centro, al tamaño de su contenido (cambia con los textos).
func _place() -> void:
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, bottom_margin)


func _button(button_name: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	return button
