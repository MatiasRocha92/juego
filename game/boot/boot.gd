extends Control

## Menú del modo DEV (JUG-181, S-0, D414/D415): dos herramientas grandes (creador de mapas y
## laboratorio de sonido) y los laboratorios de desarrollo en una solapa que siempre empieza cerrada.
## La UI no tiene lógica de juego: solo cambia de escena (y prepara `MapLab.pending_*` como antes).
## Con `-- --baseline` mide el tiempo de frame de esta escena y cierra el juego (M0).

const LAB_FIELD_PATH: String = "res://content/maps/labs/lab_field.tscn"
const LAB_POSTURE_PATH: String = "res://content/maps/labs/lab_posture.tscn"
const LAB_MEDICAL_PATH: String = "res://content/maps/labs/lab_medical.tscn"
const LAB_WEAPON_SPACE_PATH: String = "res://content/maps/labs/lab_weapon_space.tscn"
const LAB_HOUSE_PATH: String = "res://content/maps/labs/lab_house.tscn"
const LAB_VAULT_PATH: String = "res://content/maps/labs/lab_vault.tscn"
const LAB_TWO_STOREY_PATH: String = "res://content/maps/labs/lab_two_storey.tscn"
const LAB_PROCEDURAL_PATH: String = "res://content/maps/labs/lab_procedural.tscn"
const LAB_VEHICLE_PATH: String = "res://content/maps/labs/lab_vehicle.tscn"
const LAB_SOLDIERS_PATH: String = "res://content/maps/labs/lab_soldiers.tscn"
const MAP_EDITOR_PATH: String = "res://content/maps/editor/map_editor.tscn"
## Lo crea S-1; mientras no exista, la tarjeta se ve deshabilitada con «Próximamente» (D415).
const SOUND_LAB_PATH: String = "res://content/maps/labs/lab_sound.tscn"
const RENDERER_NAMES: Dictionary = {"forward_plus": "Forward+", "mobile": "Mobile", "gl_compatibility": "Compatibilidad"}
const WARMUP_FRAMES: int = 60
const MEASURED_FRAMES: int = 600

## Botón de la solapa → escena que abre. Los tres últimos abren la partida del creador con un mapa
## preparado (ver `_prepare_lab`). El orden es el de la solapa.
const LAB_SCENES: Dictionary = {
	"OpenFieldLabButton": LAB_FIELD_PATH,
	"OpenPostureLabButton": LAB_POSTURE_PATH,
	"OpenMedicalLabButton": LAB_MEDICAL_PATH,
	"OpenWeaponSpaceButton": LAB_WEAPON_SPACE_PATH,
	"OpenHouseLabButton": LAB_HOUSE_PATH,
	"OpenVaultLabButton": LAB_VAULT_PATH,
	"OpenTwoStoreyLabButton": LAB_TWO_STOREY_PATH,
	"OpenProceduralLabButton": LAB_PROCEDURAL_PATH,
	"OpenCraterLabButton": MapLab.PLAY_SCENE_PATH,
	"OpenDestructionLabButton": MapLab.PLAY_SCENE_PATH,
	"OpenExplosionLabButton": MapLab.PLAY_SCENE_PATH,
	"OpenVehicleLabButton": LAB_VEHICLE_PATH,
	"OpenSoldierLabButton": LAB_SOLDIERS_PATH,
}

## Ayuda al pasar el mouse: qué prueba cada laboratorio, sus teclas y su tarjeta de origen.
const LAB_TIPS: Dictionary = {
	"OpenFieldLabButton": "Dos bandos en un campo con trincheras y casas: la IA completa en combate.\n(Antes: «Jugar campo principal integrado».)",
	"OpenPostureLabButton": "Soldados que se paran, se agachan, se tiran al piso y se asoman detrás de coberturas.",
	"OpenMedicalLabButton": "Heridas, rescate de heridos y botiquines (99 cargas para probar sin quedarse sin vendas).",
	"OpenWeaponSpaceButton": "Un solo soldado con el fusil y las ayudas de dibujo activas (espacio del cañón).",
	"OpenHouseLabButton": "Entrar y despejar una casa de una planta (F4).",
	"OpenVaultLabButton": "Soldados saltando muros bajos y obstáculos (JUG-065).",
	"OpenTwoStoreyLabButton": "Despejar y defender una casa de dos plantas con escalera (F4-4).",
	"OpenProceduralLabButton": "Una casa armada por el generador, para probar que la conducta sirve en cualquier casa (JUG-074).",
	"OpenCraterLabButton": "Mapa preparado para probar cráteres. Teclas: F6 y F7 hacen explotar en el cursor (F8, JUG-105).",
	"OpenDestructionLabButton": "Casas que se rompen por partes y se caen si pierden apoyo.\nTeclas: F6 y F7 en el cursor, K muestra las cargas (F8-1).",
	"OpenExplosionLabButton": "Explosiones con onda, humo y esquirlas.\nTeclas: F7 tira un 155 mm en el cursor, U pone cámara lenta (JUG-120).",
	"OpenVehicleLabButton": "Un Bradley con suspensión, torreta y orugas que se cortan con explosiones.
Teclas: WASD manejar, mouse apuntar, clic explosión, R reparar, C cámara (JUG-211).",
	"OpenSoldierLabButton": "Los 16 soldados nuevos con sus armas, caras y animaciones. Todavía no pelean (JUG-348).\nBotón derecho girar, rueda acercar, WASD mover.",
}

var _measuring: bool = false
var _frame_count: int = 0
var _frame_ms: Array[float] = []

@onready var info_label: Label = %InfoLabel
@onready var labs_fold: FoldableContainer = %LabsFold
@onready var map_editor_button: Button = %OpenMapEditorButton
@onready var sound_lab_button: Button = %OpenSoundLabButton


func _ready() -> void:
	theme = DevTheme.shared()
	var info := BuildInfo.collect()
	var description := BuildInfo.describe(info)
	print("[BOOT] Entorno\n%s" % description)
	var renderer: String = RENDERER_NAMES.get(info["rendering_method"], info["rendering_method"])
	info_label.text = "Godot %s · %s · %s · %s" % [info["engine"], renderer, info["physics_3d"], info["gpu"]]
	info_label.tooltip_text = description
	_add_icons()
	map_editor_button.pressed.connect(_open.bind(MAP_EDITOR_PATH))
	_setup_sound_lab()
	for button_name: String in LAB_SCENES:
		var button := get_node("%" + button_name) as Button
		var path: String = LAB_SCENES[button_name]
		button.tooltip_text = LAB_TIPS.get(button_name, "")
		if not ResourceLoader.exists(path):
			button.disabled = true
			button.tooltip_text = "No se encontró la escena (%s)." % path
			continue
		button.pressed.connect(_open_lab.bind(button_name))
	%QuitButton.pressed.connect(_quit)
	labs_fold.folded = true
	labs_fold.folding_changed.connect(_on_labs_folding_changed)
	map_editor_button.grab_focus.call_deferred()

	_measuring = OS.get_cmdline_user_args().has("--baseline")
	if _measuring:
		# Sin vsync, para que el baseline no quede fijado al refresco del monitor.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("[BOOT] Midiendo baseline: %d frames tras %d de calentamiento" % [MEASURED_FRAMES, WARMUP_FRAMES])


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return
	get_viewport().set_input_as_handled()
	_quit()


func _process(delta: float) -> void:
	if not _measuring:
		return
	_frame_count += 1
	if _frame_count <= WARMUP_FRAMES:
		return
	_frame_ms.append(delta * 1000.0)
	if _frame_ms.size() >= MEASURED_FRAMES:
		_report_baseline()
		get_tree().quit()


func _setup_sound_lab() -> void:
	var available := ResourceLoader.exists(SOUND_LAB_PATH)
	sound_lab_button.disabled = not available
	var card := %SoundLabCard as Control
	if available:
		sound_lab_button.tooltip_text = "Abre el laboratorio de sonido"
		sound_lab_button.pressed.connect(_open.bind(SOUND_LAB_PATH))
		card.tooltip_text = ""
		return
	sound_lab_button.tooltip_text = "Todavía no existe: llega en el paso S-1."
	# Por si el botón deshabilitado no mostrara su ayuda, la tarjeta entera también la tiene.
	card.tooltip_text = "Laboratorio de sonido: llega en el paso S-1."
	var chip := DevTheme.chip(Label.new(), DevTheme.ACCENT)
	chip.name = "SoonChip"
	chip.text = "Próximamente"
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := %SoundIconRow as HBoxContainer
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	row.add_child(chip)


func _add_icons() -> void:
	var logo := EditorIcon.make("diamond", 18)
	logo.color = DevTheme.ACCENT
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	%TopRow.add_child(logo)
	%TopRow.move_child(logo, 0)
	var map_icon := EditorIcon.make("map", 40)
	map_icon.color = DevTheme.ACCENT
	%MapIconRow.add_child(map_icon)
	var speaker := EditorIcon.make("speaker", 40)
	speaker.color = DevTheme.ACCENT if ResourceLoader.exists(SOUND_LAB_PATH) else DevTheme.TEXT_DIM
	%SoundIconRow.add_child(speaker)


## Al abrir la solapa, la lista sube para que se vean los botones (si no entra, queda la barra).
func _on_labs_folding_changed(is_folded: bool) -> void:
	if is_folded:
		return
	await get_tree().process_frame
	if not is_inside_tree() or labs_fold.folded:
		return
	var scroll := %Scroll as ScrollContainer
	var offset := labs_fold.global_position.y - scroll.global_position.y + scroll.scroll_vertical
	scroll.scroll_vertical = maxi(0, int(offset) - 12)


func _open(path: String) -> void:
	get_tree().change_scene_to_file(path)


## Prepara el mapa de la partida exactamente como antes de JUG-181 y abre la escena del botón.
func _open_lab(button_name: String) -> void:
	match button_name:
		# JUG-105: partida en un mapa preparado para probar los cráteres (F6/F7 en el cursor).
		"OpenCraterLabButton":
			MapLab.pending_map = MapLab.crater_lab_map()
		# F8-1 (D296): casas destructibles con grafo de cargas (F6/F7 en el cursor, K: cargas).
		"OpenDestructionLabButton":
			MapLab.pending_map = MapLab.destruction_lab_map()
			MapLab.pending_structures = MapLab.destruction_lab_houses()
		# JUG-120 (D314): explosiones (F7 en el cursor: 155 mm; U: cámara lenta).
		"OpenExplosionLabButton":
			MapLab.pending_map = MapLab.explosion_lab_map()
	_open(LAB_SCENES[button_name])


func _quit() -> void:
	get_tree().quit()


func _report_baseline() -> void:
	var sorted := _frame_ms.duplicate()
	sorted.sort()
	var report := {
		"scene": "res://game/boot/boot.tscn",
		"frames": sorted.size(),
		"window": DisplayServer.window_get_size(),
		"p50_ms": _percentile(sorted, 0.50),
		"p95_ms": _percentile(sorted, 0.95),
		"p99_ms": _percentile(sorted, 0.99),
		"max_ms": snappedf(sorted[sorted.size() - 1], 0.001),
	}
	print("[BOOT] Baseline %s" % JSON.stringify(report))


func _percentile(sorted: Array[float], fraction: float) -> float:
	var index := clampi(int(ceil(fraction * sorted.size())) - 1, 0, sorted.size() - 1)
	return snappedf(sorted[index], 0.001)
