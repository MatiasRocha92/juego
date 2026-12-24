class_name Hud
extends Control

## Muestra ayuda, el estado de la selección y un registro breve de eventos. Dibuja el
## rectángulo de arrastre. Solo lee el estado de los soldados; nunca lo cambia.

const MAX_LOG_LINES: int = 8
## Soldados con ficha detallada; del resto solo se cuenta cuántos hay.
const MAX_DETAILED_UNITS: int = 4
const REFRESH_SECONDS: float = 0.2
const HELP_TEXT: String = "Clic / arrastrar: seleccionar · doble clic: su escuadrón\nShift: añadir o quitar · Esc: ninguno\nClic en una casa: entrar, entrada táctica o agresiva (granadas)\nClic derecho: mover (sobre enemigo: atacar; sobre compañero caído: RCP o tratarlo)\nDoble clic derecho en el suelo: ir corriendo\nMayús + clic derecho: trotar apuntando (algo más despacio)\nClic derecho junto a una cobertura o dentro de una casa: agruparse a cubierto sin tomar posiciones (azul: dónde)\nCtrl + clic derecho: tomar posiciones en la cobertura más cercana (verde: dónde)\nAlt + clic derecho: fuego de supresión\nBotón «Avance» del escuadrón: directo o táctico (por saltos, cubriéndose); «Saltos»: sucesivos o alternos\nZ: al suelo (corriendo se lanza)\nEspacio: detener · H: alto el fuego / fuego a discreción\nWASD · Q/E · rueda: cámara · clic en el minimapa: centrarla\nF3: líneas de visión de todos · F4: coberturas · F5: reiniciar · F6: explosión de prueba en el cursor\nF7: mortero/artillería en el cursor (Mayús+F7: cuál) · F8: contenido gráfico · F9: gran calibre a los seleccionados · F10: por qué deciden los seleccionados · F11: dónde le pueden ver (lo que sabe) · T: trazar una trinchera (la cava uno de los seleccionados y los demás montan guardia; T sobre una sin terminar: que la sigan) · Supr: cancelar la obra / borrar la trinchera bajo el cursor (mapas del creador) · R: ocultar o mostrar los tejados (mapas del creador) · Campo de pruebas: «Disparo de prueba» (clic: bala o explosión)"

## JUG-181 (D415): con la interfaz escalada a la pantalla la lista entera de teclas no entra; empieza
## plegada en una línea y F1 la muestra u oculta.
const HELP_FOLDED_TEXT: String = "F1: ver todas las teclas"
const HELP_SHOWN_TEXT: String = "F1: ocultar las teclas"

## Si se ve la lista entera de teclas (F1).
var help_shown: bool = false
var _registry: EntityRegistry
var _cover: CoverService
var _autonomous_cover: AutonomousCover
var _peek: PeekController
var _bounds: BoundingAdvance
var _postures: PostureController
var _signals: SignalService
var _search: ContactSearch
var _care: CasualtyCare
## JUG-054: para «vendándose la pierna…» (lo pone el laboratorio).
var self_aid: SelfAid
## JUG-055: para «curando a…» / «lo cura…» (lo pone el laboratorio).
var buddy_aid: BuddyAid
## Escuadrones (D121): el encabezado de la selección dice de cuál es.
var squads: SquadRoster
var _log_lines: Array[String] = []
var _selected_ids: Array[String] = []
var _selection_rect: Rect2 = Rect2()
var _refresh_left: float = 0.0
## JUG-019: la copia del registro en la salida estándar va por su hilo.
var _echo := LogEcho.new()

@onready var info_label: Label = $Panel/InfoLabel


func _ready() -> void:
	_echo.start()
	_refresh()


func _exit_tree() -> void:
	_echo.stop()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F1:
		toggle_help()
		get_viewport().set_input_as_handled()


func toggle_help() -> void:
	help_shown = not help_shown
	_refresh()


func setup(registry: EntityRegistry, cover: CoverService = null, autonomous_cover: AutonomousCover = null,
		peek: PeekController = null, bounds: BoundingAdvance = null, postures: PostureController = null,
		signals: SignalService = null, search: ContactSearch = null, care: CasualtyCare = null) -> void:
	_registry = registry
	_care = care
	_search = search
	_postures = postures
	_signals = signals
	_cover = cover
	_autonomous_cover = autonomous_cover
	_peek = peek
	_bounds = bounds


func set_selected_ids(ids: Array[String]) -> void:
	_selected_ids = ids
	_refresh()


func set_selection_rect(rect: Rect2) -> void:
	_selection_rect = rect
	queue_redraw()


func add_log(text: String) -> void:
	_echo.write(text)
	for line in text.split("\n"):
		_log_lines.append(line)
	while _log_lines.size() > MAX_LOG_LINES:
		_log_lines.pop_front()
	_refresh()


## Ficha de un soldado: salud, munición, qué hace, postura de fuego, supresión, postura del
## cuerpo (si no está de pie, o si se incorpora a observar), asomo,
## papel en un avance por saltos, a quién ve, a quién recuerda y, si hay IA de cobertura, la
## última decisión con sus términos.
static func describe(unit: Soldier, cover: CoverService = null, decisions: AutonomousCover = null,
		peek: PeekController = null, bounds: BoundingAdvance = null, postures: PostureController = null,
		signals: SignalService = null, search: ContactSearch = null, care: CasualtyCare = null,
		self_aid: SelfAid = null, buddy_aid: BuddyAid = null) -> String:
	if not unit.is_capable():
		# D110: mientras agita el brazo (HelpCalls).
		return "%s · %s%s" % [unit.entity_id, unit.health.describe(), ", pide ayuda" if unit.help_gesture else ""]
	var weapon := unit.weapon
	# Ir a reanimar o hacer la RCP es lo que hace (D101): sustituye a «corriendo» o «quieto».
	var caring := care.describe(unit.entity_id) if care != null else ""
	if caring.is_empty() and self_aid != null:
		caring = self_aid.describe(unit.entity_id)
	if caring.is_empty() and buddy_aid != null:
		caring = buddy_aid.describe(unit.entity_id)
	# Reserva infinita (D106): «30+∞».
	var reserve := "∞" if weapon.definition.infinite_reserve else str(weapon.reserve_rounds)
	var head := "%s · salud %.0f/%.0f · munición %d+%s · %s" % [unit.entity_id, unit.health.current,
		unit.health.max_health, weapon.rounds_in_magazine, reserve, caring if not caring.is_empty() else activity(unit, cover)]
	if unit.fire_stance != Soldier.FireStance.FIRE_AT_WILL:
		head += " · %s" % Soldier.FIRE_STANCE_TEXT[unit.fire_stance]
	# F6-6 (D278): rendido.
	if unit.surrendered:
		head += " · RENDIDO"
	# F6-5 (D277): moral, solo si no está entera.
	if unit.morale < 0.995:
		var mood := "quebrado" if unit.morale < MoraleService.BROKEN_BELOW else ("afectado" if unit.morale < MoraleService.SHAKEN_BELOW else "firme")
		head += " · moral %d %% (%s)" % [roundi(unit.morale * 100.0), mood]
	if unit.health.invulnerable:
		head += " · PRUEBA: vida infinita"
	var state := PackedStringArray()
	state.append(unit.weapon.describe_carry())
	if unit.weapon.motion_spread_factor() > 1.05 and GroundMath.flat(unit.velocity).length() < 0.05:
		state.append("asentando puntería")
	if unit.weapon.recoil() > 0.05:
		state.append("retroceso ×%.1f" % unit.weapon.recoil_spread_factor())
	if unit.health.state == HealthComponent.State.WOUNDED_MOBILE:
		state.append(unit.health.describe())
	if unit.suppression.value > 0.0 or unit.suppression.is_suppressed():
		state.append(unit.suppression.describe())
	var body := unit.posture.describe()
	var observing := postures.describe(unit.entity_id) if postures != null else ""
	if not observing.is_empty():
		body = observing if body.is_empty() else "%s, %s" % [body, observing]
	if not body.is_empty():
		state.append(body)
	var signaling := signals.describe(unit.entity_id) if signals != null else ""
	if not signaling.is_empty():
		state.append(signaling)
	var peeking := peek.describe(unit.entity_id) if peek != null else ""
	if not peeking.is_empty():
		state.append(peeking)
	var advancing := bounds.describe(unit.entity_id) if bounds != null else ""
	if not advancing.is_empty():
		state.append(advancing)
	var searching := search.describe(unit.entity_id) if search != null else ""
	if not searching.is_empty():
		state.append(searching)
	var seen := PackedStringArray()
	var remembered := PackedStringArray()
	for record in unit.memory.records():
		if record.is_visible:
			seen.append(record.entity_id)
		else:
			# Una zona no tiene entidad (D093, D094).
			var label: String = {"sound": "zona oída", "signal": "zona señalada"}.get(record.source, record.entity_id)
			remembered.append("%s %d %%" % [label, roundi(record.confidence * 100.0)])
	seen.sort()
	remembered.sort()
	var lines := PackedStringArray([head])
	if not state.is_empty():
		lines.append("   %s" % " · ".join(state))
	if not seen.is_empty():
		lines.append("   ve: %s" % ", ".join(seen))
	if not remembered.is_empty():
		lines.append("   recuerda: %s" % ", ".join(remembered))
	if decisions != null and decisions.last_decision.has(unit.entity_id):
		lines.append("   cobertura: %s" % decisions.last_decision[unit.entity_id].describe())
	# F6-1 (D273): la decisión de utilidad y su motivo (detalle en la vista F10).
	if decisions != null and decisions.decisions.has(unit.entity_id):
		lines.append("   decide %s" % (decisions.decisions[unit.entity_id] as UtilityDecision).describe())
	return "\n".join(lines)


static func activity(unit: Soldier, cover: CoverService = null) -> String:
	if unit.posture.is_diving():
		return "tirándose al suelo"
	if unit.locomotion.is_braking():
		if unit.fire_control.is_attacking:
			return "frenando para atacar"
		if unit.fire_control.is_suppressing:
			return "frenando para suprimir"
		return "frenando"
	var held := cover.held_by(unit.entity_id) if cover != null else null
	var place := ""
	if held != null:
		place = " (a cubierto en %s)" % held.candidate_id if cover.is_in_cover(unit) else ""
	if unit.weapon.is_waiting_to_reload():
		return "esperando espacio/apoyo para recargar" + place
	if unit.weapon.is_reloading():
		return "recargando" + place
	if unit.fire_control.is_attacking and unit.fire_control.target != null:
		return "atacando a %s%s" % [unit.fire_control.target.entity_id, place]
	if unit.fire_control.is_suppressing:
		return "suprimiendo zona (%.0f s)%s" % [unit.fire_control.suppress_seconds_left(), place]
	if unit.locomotion.is_moving:
		var to_cover := held != null and GroundMath.flat_distance(unit.locomotion.target, held.position) \
			<= CoverService.DESTINATION_TOLERANCE
		var running := "corriendo " if unit.locomotion.is_sprinting() else ""
		if to_cover:
			return "%shacia la cobertura %s" % [running, held.candidate_id]
		if unit.locomotion.gait == Locomotion.Gait.TACTICAL:
			return "trotando apuntando"
		return "corriendo" if not running.is_empty() else "trotando"
	if unit.weapon.is_out_of_ammo():
		return "sin munición" + place
	return "a cubierto en %s" % held.candidate_id if not place.is_empty() else "quieto"


func _process(delta: float) -> void:
	if _selected_ids.is_empty():
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh()


func _refresh() -> void:
	_refresh_left = REFRESH_SECONDS
	if info_label == null:
		return
	var help := HELP_SHOWN_TEXT + "\n" + HELP_TEXT if help_shown else HELP_FOLDED_TEXT
	var sections := PackedStringArray([help, _selection_text(), "\n".join(_log_lines)])
	info_label.text = "\n\n".join(sections)


func _selection_text() -> String:
	var text := "Seleccionados (%d)%s" % [_selected_ids.size(), _squad_text()]
	if _selected_ids.is_empty() or _registry == null:
		return text + ": " + ", ".join(_selected_ids)
	var lines := PackedStringArray([text + ":"])
	for entity_id in _selected_ids.slice(0, MAX_DETAILED_UNITS):
		var unit := _registry.get_entity(entity_id) as Soldier
		if unit != null:
			lines.append(describe(unit, _cover, _autonomous_cover, _peek, _bounds, _postures, _signals, _search, _care, self_aid, buddy_aid))
	if _selected_ids.size() > MAX_DETAILED_UNITS:
		lines.append("… y %d más" % (_selected_ids.size() - MAX_DETAILED_UNITS))
	return "\n".join(lines)


## « · Escuadrón N» si todos los seleccionados son del mismo escuadrón, o "".
func _squad_text() -> String:
	if squads == null or _selected_ids.is_empty():
		return ""
	var squad := squads.squad_of(_selected_ids[0])
	if squad == null:
		return ""
	for entity_id in _selected_ids:
		if squads.squad_of(entity_id) != squad:
			return ""
	return " · %s" % squad.display_name()


func _draw() -> void:
	if _selection_rect.size == Vector2.ZERO:
		return
	draw_rect(_selection_rect, Color(1, 0.9, 0.2, 0.15), true)
	draw_rect(_selection_rect, Color(1, 0.9, 0.2, 0.9), false, 2.0)
