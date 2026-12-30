class_name PerfWindow
extends CanvasLayer

## JUG-327: ventana de rendimiento en vivo: cuadros por segundo, gráfico de los últimos cuadros, quién frena, en qué se va
## el tiempo y cuánto hay en la escena. Se arrastra con el ratón, se achica y se cierra. La abre y la cierra `PerfBoot`.

const REFRESH_SECONDS: float = 0.5
const WIDTH: float = 300.0
const MARGIN: float = 8.0
## Sin lugar guardado: arriba, a la derecha del medio, libre tanto en la partida como en el creador.
const NO_POSITION: Vector2 = Vector2(-1, -1)
const DEFAULT_TOP: float = 62.0
const DEFAULT_RIGHT: float = 345.0
## Hasta 60 cuadros por segundo, bien; hasta 30, regular; más lento, mal.
const GOOD_MS: float = 1000.0 / 58.0
const FAIR_MS: float = 1000.0 / 30.0

const PARTS: Array[Array] = [
	["Guiones del cuadro", "Efectos, interfaz y cámara: el código del juego que corre en cada cuadro"],
	["Guiones de la batalla", "Soldados, vehículos, puntería y daños: el código del juego que corre 60 veces por segundo"],
	["Física y rutas", "Choques, escombros que caen y búsqueda de caminos (motor)"],
	["Preparar el dibujo", "Lo que tarda el procesador en decirle a la placa qué dibujar"],
]

var sampler := PerfSampler.new()
var _panel := PanelContainer.new()
var _fps := Label.new()
var _frame := Label.new()
var _verdict := Label.new()
var _graph := Control.new()
var _details := VBoxContainer.new()
var _compact_button := Button.new()
var _values: Dictionary[String, Label] = {}
var _elapsed: float = 0.0
var _dragging: bool = false


func _init() -> void:
	name = "PerfWindow"
	# Encima del HUD y debajo del menú de Esc.
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_child(sampler)
	_panel.name = "Panel"
	_panel.theme = BmisTheme.controls()
	_panel.custom_minimum_size.x = WIDTH
	_panel.mouse_default_cursor_shape = Control.CURSOR_MOVE
	var style := BmisTheme.plate(8)
	style.bg_color = Color(0.055, 0.063, 0.055, 0.88)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.gui_input.connect(_on_panel_input)
	_panel.resized.connect(_keep_inside)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	_fps.add_theme_font_size_override("font_size", 20)
	_fps.text = "…"
	head.add_child(_fps)
	_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_frame.add_theme_color_override("font_color", BmisTheme.TEXT_DIM)
	head.add_child(_frame)
	_head_button(head, _compact_button, "Compact", "Achicar o mostrar todos los datos", func() -> void:
		HudSettings.shared().set_performance_compact(not HudSettings.shared().performance_compact))
	_head_button(head, Button.new(), "Close", "Cerrar (tecla a la izquierda del 1)", func() -> void:
		HudSettings.shared().set_show_performance(false)).text = "×"
	_graph.name = "Graph"
	_graph.custom_minimum_size.y = 46
	_graph.mouse_filter = Control.MOUSE_FILTER_PASS
	_graph.tooltip_text = "Cada barra es un cuadro. Líneas: 60 y 30 cuadros por segundo. Las barras altas son tirones"
	_graph.draw.connect(_draw_graph)
	box.add_child(_graph)
	_verdict.name = "Verdict"
	_verdict.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_verdict)
	_details.name = "Details"
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details.add_theme_constant_override("separation", 1)
	box.add_child(_details)
	_section("PROCESADOR, POR CUADRO")
	for i in PARTS.size():
		_row("part%d" % i, PARTS[i][0], PARTS[i][1])
	_section("PLACA DE VIDEO, POR CUADRO")
	_row("gpu", "Dibujar", "Suelo, casas, árboles, soldados, sombras y humo en la pantalla")
	_row("smoke_gpu", "Calcular el humo", "El movimiento del humo volumétrico")
	_row("primitives", "Triángulos", "Los que se dibujaron en el último cuadro")
	_row("draws", "Dibujos", "Órdenes de dibujo del último cuadro")
	_section("VELOCIDAD DEL JUEGO")
	_row("battle", "Batalla", "100 %: a tiempo real. Menos: la batalla va en cámara lenta")
	_row("smoke", "Humo", "100 %: a tiempo real. Entre paréntesis, cuántas nubes hay (como mucho 10)")
	_row("worst", "Peor cuadro reciente", "El más lento de los que se ven en el gráfico")
	_row("hitches", "Tirones, último minuto", "Cuadros de más de %d ms" % int(PerfSampler.HITCH_MS))
	_section("EN LA ESCENA")
	_row("units", "Soldados / vehículos", "")
	_row("bodies", "Cuerpos moviéndose", "Escombros y objetos que está calculando la física")
	_row("nodes", "Nodos", "Piezas de la escena: suben con los escombros, los árboles rotos y las marcas")
	_row("memory", "Memoria / de video", "")
	_apply_compact()
	var saved := HudSettings.shared().performance_position
	_panel.position = saved if saved != NO_POSITION else Vector2(get_viewport().get_visible_rect().size.x - DEFAULT_RIGHT - WIDTH, DEFAULT_TOP)
	HudSettings.shared().changed.connect(_on_settings_changed)
	get_viewport().size_changed.connect(_keep_inside)
	_keep_inside.call_deferred()


func _process(delta: float) -> void:
	_graph.queue_redraw()
	# Con el tiempo real: en cámara lenta se actualiza igual de seguido.
	_elapsed += delta / maxf(Engine.time_scale, 0.001)
	if _elapsed >= REFRESH_SECONDS:
		_elapsed = 0.0
		var sample := sampler.take()
		if not sample.is_empty():
			show_sample(sample)


func show_sample(sample: Dictionary) -> void:
	var frame_ms: float = sample["frame_ms"]
	_fps.text = "%d FPS" % roundi(sample["fps"])
	_fps.add_theme_color_override("font_color", frame_color(frame_ms))
	_frame.text = "  %s ms" % _number(frame_ms)
	var limit := frame_limit()
	_verdict.text = verdict(sample, limit)
	if not _details.visible:
		return
	var parts: Array = sample["parts"]
	for i in PARTS.size():
		_set_ms("part%d" % i, parts[i])
	_set_ms("gpu", sample["gpu_ms"])
	_set_ms("smoke_gpu", sample["smoke_gpu_ms"])
	_show("primitives", "%s M" % _number(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0))
	_show("draws", str(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))))
	if sample["paused"]:
		_show("battle", "en pausa")
		_show("smoke", "en pausa")
	else:
		var battle: float = sample["battle_speed"]
		_show("battle", "%d %%" % roundi(minf(battle, 1.0) * 100.0), _speed_color(battle))
		var clouds := sampler.smoke_active()
		var smoke: float = sample["smoke_speed"]
		_show("smoke", "%d %% (%d)" % [roundi(minf(smoke, 1.0) * 100.0), clouds] if clouds > 0 else "sin humo", _speed_color(smoke) if clouds > 0 else BmisTheme.TEXT)
	_show("worst", "%s ms" % _number(sample["worst_ms"]), frame_color(sample["worst_ms"]))
	_show("hitches", str(sample["hitches"]), BmisTheme.TEXT if int(sample["hitches"]) == 0 else BmisTheme.YELLOW)
	_show("units", _count_units())
	_show("bodies", str(int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))))
	_show("nodes", str(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))))
	_show("memory", "%d / %d MB" % [roundi(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])


## Cuánto tarda el cuadro más rápido que permite la pantalla (0: sin tope).
static func frame_limit() -> float:
	var fps := float(Engine.max_fps)
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		var refresh := DisplayServer.screen_get_refresh_rate()
		if refresh > 0.0:
			fps = minf(fps, refresh) if fps > 0.0 else refresh
	return 1000.0 / fps if fps > 0.0 else 0.0


## Quién decide lo que tarda el cuadro, en palabras.
static func verdict(sample: Dictionary, limit_ms: float) -> String:
	var frame_ms: float = sample["frame_ms"]
	if limit_ms > 0.0 and frame_ms <= limit_ms * 1.05:
		return "Nada frena: al tope de la pantalla (%d)" % roundi(1000.0 / limit_ms)
	var gpu: float = float(sample["gpu_ms"]) + float(sample["smoke_gpu_ms"])
	var parts: Array = sample["parts"]
	var cpu := 0.0
	var most := 0
	for i in parts.size():
		cpu += parts[i]
		if parts[i] > parts[most]:
			most = i
	if gpu >= cpu:
		return "Frena la placa de video (%s ms)" % _number(gpu)
	return "Frena el procesador (%s ms), sobre todo: %s" % [_number(cpu), String(PARTS[most][0]).to_lower()]


static func frame_color(ms: float) -> Color:
	if ms <= GOOD_MS:
		return BmisTheme.GREEN
	return BmisTheme.YELLOW if ms <= FAIR_MS else BmisTheme.RED


static func _speed_color(speed: float) -> Color:
	if speed >= 0.93:
		return BmisTheme.GREEN
	return BmisTheme.YELLOW if speed >= 0.7 else BmisTheme.RED


static func _number(value: float) -> String:
	return ("%.1f" % value).replace(".", ",")


func _count_units() -> String:
	var scene := sampler.scene()
	if scene == null:
		return "–"
	var soldiers: Variant = scene.get("units")
	var force: Object = scene.get("vehicle_force") as Object
	var vehicles: Variant = force.get("vehicles") if force != null else null
	if not soldiers is Array and not vehicles is Array:
		return "–"
	return "%d / %d" % [(soldiers as Array).size() if soldiers is Array else 0, (vehicles as Array).size() if vehicles is Array else 0]


func _draw_graph() -> void:
	var area := _graph.size
	var top_ms := 50.0
	_graph.draw_rect(Rect2(Vector2.ZERO, area), Color(0, 0, 0, 0.35))
	var history := sampler.history
	var bar := area.x / PerfSampler.HISTORY
	var from := PerfSampler.HISTORY - history.size()
	for i in history.size():
		var height := minf(history[i] / top_ms, 1.0) * area.y
		_graph.draw_rect(Rect2((from + i) * bar, area.y - height, maxf(bar, 1.0), height), Color(frame_color(history[i]), 0.85))
	for line: float in [1000.0 / 60.0, FAIR_MS]:
		var y := area.y * (1.0 - line / top_ms)
		_graph.draw_line(Vector2(0, y), Vector2(area.x, y), Color(BmisTheme.TEXT, 0.35))


func _head_button(head: Control, button: Button, id: String, hint: String, action: Callable) -> Button:
	button.name = id
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(26, 24)
	button.pressed.connect(action)
	head.add_child(button)
	return button


func _section(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", BmisTheme.AMBER)
	_details.add_child(label)


func _row(id: String, text: String, hint: String) -> void:
	var row := HBoxContainer.new()
	row.tooltip_text = hint
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", BmisTheme.TEXT_DIM)
	row.add_child(label)
	var value := Label.new()
	value.name = "Value"
	value.text = "–"
	row.add_child(value)
	_details.add_child(row)
	_values[id] = value


func _show(id: String, text: String, color: Color = BmisTheme.TEXT) -> void:
	_values[id].text = text
	_values[id].add_theme_color_override("font_color", color)


func _set_ms(id: String, ms: float) -> void:
	_show(id, "%s ms" % _number(ms), BmisTheme.TEXT if ms <= GOOD_MS else frame_color(ms))


func _apply_compact() -> void:
	var compact := HudSettings.shared().performance_compact
	_details.visible = not compact
	_compact_button.text = "+" if compact else "–"
	_panel.reset_size()


func _on_settings_changed() -> void:
	_panel.theme = BmisTheme.controls()
	_apply_compact()


## Se arrastra desde cualquier parte que no sea un botón; al soltar queda guardado el lugar.
func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.is_pressed()
		if not _dragging:
			HudSettings.shared().set_performance_position(_panel.position)
	elif event is InputEventMouseMotion and _dragging:
		_panel.position += (event as InputEventMouseMotion).relative
		_keep_inside()


func _keep_inside() -> void:
	var free_space := get_viewport().get_visible_rect().size - _panel.size - Vector2.ONE * MARGIN
	_panel.position = _panel.position.clamp(Vector2.ONE * MARGIN, free_space.max(Vector2.ONE * MARGIN))
