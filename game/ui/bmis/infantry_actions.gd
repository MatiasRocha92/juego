class_name BmisInfantryActions
extends RefCounted

## JUG-302: conecta las teclas de infantería de la matriz con `InfantryOrders`. Las que abren otra página muestran lo
## elegido en ella (la marcha en uso, la casa por señalar).

const MARCH_KEYS: Dictionary[String, String] = {
	"march_normal": Squad.MARCH_NORMAL, "march_run": Squad.MARCH_RUN,
	"march_aim": Command.GAIT_TACTICAL, "march_stealth": Command.GAIT_STEALTH,
}
const MARCH_LABEL: Dictionary[String, Array] = {
	Squad.MARCH_NORMAL: ["MARCHA:\nNORMAL", "march_normal"], Squad.MARCH_RUN: ["MARCHA:\nRÁPIDA", "fast_march"],
	Command.GAIT_TACTICAL: ["MARCHA:\nAPUNTANDO", "march_aim"], Command.GAIT_STEALTH: ["MARCHA:\nSIGILO", "march_stealth"],
	"?": ["MARCHA:\nVARIAS", "march_normal"],
}
const SUPPORT_LABEL: Dictionary[String, Array] = {
	Squad.SUPPORT_SUPPRESS: ["APOYO:\nSUPRESIÓN", "suppress"], Squad.SUPPORT_FRAG: ["APOYO:\nGRANADAS", "grenades"],
	Squad.SUPPORT_SMOKE: ["APOYO:\nHUMO", "smoke"],
}

var _orders: InfantryOrders
var _lab: Lab


func _init(lab: Lab) -> void:
	_lab = lab
	_orders = lab.infantry_orders


func bind(matrix: BmisActionMatrix) -> void:
	var needs := _orders.needs_units
	for entry: Array in [["fast_march", BmisActionMatrix.MARCH], ["cqb", BmisActionMatrix.CQB], ["heal", BmisActionMatrix.HEAL]]:
		var id: String = entry[0]
		var target: StringName = entry[1]
		var face := _march_face if id == "fast_march" else Callable()
		var lit := func() -> bool: return _orders.march() != Squad.MARCH_NORMAL
		if id == "cqb":
			lit = func() -> bool: return _lab.target_picker.request != null and _lab.target_picker.request.id.begins_with("cqb_")
		elif id == "heal":
			lit = func() -> bool: return not _orders.units().is_empty() and not _orders.casualties().is_empty()
		matrix.bind_checked(id, matrix.show_page.bind(target), needs, lit, face)
	for id: String in ["march_back", "cqb_back", "heal_back", "squads_back"]:
		matrix.bind_checked(id, matrix.show_page.bind(BmisActionMatrix.INFANTRY), func() -> String: return "")
	for id in MARCH_KEYS:
		var march := MARCH_KEYS[id]
		matrix.bind_checked(id, func() -> void: _orders.set_march(march), needs, func() -> bool: return _orders.march() == march)

	for entry: Array in [["grenades", GrenadeOrders.FRAG, "GRANADAS"], ["smoke", GrenadeOrders.SMOKE, "HUMO"]]:
		var which: String = entry[1]
		var title: String = entry[2]
		matrix.bind_checked(entry[0], func() -> void: _orders.arm_grenade(which), func() -> String: return _orders.grenade_refusal(which),
			func() -> bool: return _lab.target_picker.is_armed(which),
			func() -> Dictionary: return {"label": title if _orders.units().is_empty() else "%s\n×%d" % [title, _orders.carried(which)]})
	matrix.bind_checked("suppress", _orders.arm_suppress, needs, func() -> bool: return _lab.target_picker.is_armed("suppress"))
	matrix.bind_checked("support", _orders.toggle_support, needs, _orders.is_supporting)
	matrix.bind_checked("cover", _orders.take_cover, needs)
	matrix.bind_checked("retreat", _orders.retreat, needs)

	for entry: Array in [["cqb_enter", Command.CLEAR_NONE, "ENTRAR"], ["cqb_tactical", Command.CLEAR_TACTICAL, "ENTRADA TÁCTICA"],
			["cqb_aggressive", Command.CLEAR_AGGRESSIVE, "ENTRADA AGRESIVA"], ["cqb_defend", BuildingMenu.DEFEND_MODE, "DEFENDER"]]:
		var mode: String = entry[1]
		var title: String = entry[2]
		matrix.bind_checked(entry[0], func() -> void: _orders.arm_building(mode, title), _orders.building_refusal,
			func() -> bool: return _lab.target_picker.is_armed("cqb_" + mode))
	matrix.bind_checked("cqb_support", _orders.cycle_entry_support, needs, Callable(),
		func() -> Dictionary: return {"label": SUPPORT_LABEL[_orders.entry_support()][0], "icon": SUPPORT_LABEL[_orders.entry_support()][1]})
	matrix.bind_checked("cqb_clear", _orders.toggle_clear_rooms, needs, _orders.clears_rooms)

	matrix.bind_checked("heal_nearest", _orders.heal_nearest, _orders.heal_refusal)
	matrix.bind_checked("heal_auto", _orders.toggle_rescue, needs,
		func() -> bool: return _orders.rescue_policy() != Squad.RescuePolicy.MANUAL,
		func() -> Dictionary: return {"label": "RESCATE:\n%s" % ("MANUAL" if _orders.rescue_policy() == Squad.RescuePolicy.MANUAL else "AUTOMÁTICO")})

	matrix.bind_checked("squads_list", func() -> void: _lab.squad_panel.collapsed = not _lab.squad_panel.collapsed,
		func() -> String: return "", func() -> bool: return not _lab.squad_panel.collapsed)
	matrix.bind_checked("squads_whole", _orders.select_whole_squads, needs)
	matrix.bind_checked("squads_advance", _orders.toggle_tactical, needs, _orders.is_tactical)
	matrix.bind_checked("squads_bounds", _orders.toggle_bounds,
		func() -> String: return needs.call() if not needs.call().is_empty() else ("" if _orders.is_tactical() else "primero prende el avance táctico"),
		Callable(), func() -> Dictionary: return {"label": "SALTOS:\n%s" % Squad.BOUND_MODE_TEXT[_orders.bound_mode()].to_upper()})
	matrix.bind_checked("squads_merge", _orders.merge, _orders.merge_refusal)
	_lab.target_picker.changed.connect(matrix.refresh)


func _march_face() -> Dictionary:
	var row: Array = MARCH_LABEL[_orders.march()]
	return {"label": row[0], "icon": row[1]}
