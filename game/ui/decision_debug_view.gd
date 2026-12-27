class_name DecisionDebugView
extends MeshInstance3D

## F6-1 (D273): depuración visible de las decisiones de utilidad (doc 03: «por qué eligió eso»).
## F10 la enciende o apaga. Para cada soldado seleccionado con una decisión reciente:
## - una línea desde él a cada opción mirada, del verde (la mejor) al rojo (la peor); la elegida,
##   más gruesa (doble) y amarilla;
## - sobre el soldado, lo elegido y el motivo; con un solo soldado seleccionado, además un rótulo
##   sobre cada opción con su puntuación y sus términos de más peso (con varios se amontonarían).
## Solo lee `AutonomousCover.decisions` (datos copiados): no consulta la física ni cambia nada.

const HEIGHT: float = 0.15
const CHOSEN_COLOR: Color = Color(1.0, 0.9, 0.2, 1.0)
const GOOD_COLOR: Color = Color(0.3, 1.0, 0.4, 0.8)
const BAD_COLOR: Color = Color(1.0, 0.3, 0.3, 0.6)
const HEAD_HEIGHT: float = 2.3
const LABEL_HEIGHT: float = 0.6
const LABEL_STAGGER: float = 1.4
## Más antigua que esto (ticks), no se dibuja: ya no explica lo que hace.
const STALE_TICKS: int = 10 * SimulationClock.TICKS_PER_SECOND

## Para las pruebas: líneas y rótulos del último cuadro.
var line_count: int = 0
var label_count: int = 0
var _units: Array[Soldier] = []
var _decider: AutonomousCover
var _clock: SimulationClock
var _immediate := ImmediateMesh.new()
var _labels: Array[Label3D] = []


func _ready() -> void:
	mesh = _immediate
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func setup(units: Array[Soldier], decider: AutonomousCover, clock: SimulationClock) -> void:
	_units.assign(units)
	_decider = decider
	_clock = clock


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_F10 and not event.shift_pressed:
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_immediate.clear_surfaces()
	line_count = 0
	label_count = 0
	if visible and _decider != null and _clock != null:
		var selected := 0
		for unit in _units:
			selected += 1 if is_instance_valid(unit) and unit.is_selected() else 0
		var began := false
		for unit in _units:
			if not is_instance_valid(unit) or not unit.is_selected() or not _decider.decisions.has(unit.entity_id):
				continue
			var decision := _decider.decisions[unit.entity_id] as UtilityDecision
			if _clock.tick - decision.tick > STALE_TICKS:
				continue
			if not began:
				_immediate.surface_begin(Mesh.PRIMITIVE_LINES)
				began = true
			_draw(unit, decision, selected == 1)
		if began:
			_immediate.surface_end()
	for i in _labels.size():
		_labels[i].visible = i < label_count


func _draw(unit: Soldier, decision: UtilityDecision, detailed: bool) -> void:
	var low := INF
	var high := -INF
	for option in decision.options:
		low = minf(low, option.score)
		high = maxf(high, option.score)
	var origin := unit.global_position + Vector3.UP * HEIGHT
	var picked := decision.chosen_option()
	_label(unit.global_position + Vector3.UP * HEAD_HEIGHT, "%s\n%s" % [picked.short() if picked != null else "—", decision.reason]
		if detailed else (picked.label if picked != null else "—"))
	for i in decision.options.size():
		var option := decision.options[i]
		if not option.position.is_finite():
			continue
		var spot := option.position + Vector3.UP * HEIGHT
		var t := 1.0 if is_equal_approx(high, low) else (option.score - low) / (high - low)
		var color := CHOSEN_COLOR if i == decision.chosen else BAD_COLOR.lerp(GOOD_COLOR, t)
		if i > 0 or i == decision.chosen:
			_line(origin, spot, color)
			if i == decision.chosen:
				_line(origin + Vector3.UP * 0.03, spot + Vector3.UP * 0.03, color)
		if detailed and i > 0:
			# Alternando la altura: dos coberturas vecinas (a 1,5 m) no se tapan el rótulo.
			_label(spot + Vector3.UP * (LABEL_HEIGHT + LABEL_STAGGER * (i % 2)), "%s\n%s" % [option.short(), option.breakdown(3, "\n")])


func _line(from: Vector3, to: Vector3, color: Color) -> void:
	_immediate.surface_set_color(color)
	_immediate.surface_add_vertex(from)
	_immediate.surface_set_color(color)
	_immediate.surface_add_vertex(to)
	line_count += 1


func _label(at: Vector3, text: String) -> void:
	if label_count >= _labels.size():
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.pixel_size = 0.0005
		label.font_size = 16
		label.outline_size = 6
		add_child(label)
		_labels.append(label)
	var label := _labels[label_count]
	label.global_position = at
	label.text = text
	label_count += 1
