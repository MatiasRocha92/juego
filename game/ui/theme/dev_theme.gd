class_name DevTheme
extends RefCounted

## JUG-181 (S-0, D415): tema compartido del modo DEV, extraído del creador de mapas (JUG-150, D344;
## maqueta dibujos/maqueta-panel): paneles opacos oscuros, divisiones discretas, texto claro y ámbar
## para la selección, el foco y la acción principal. Todo con controles nativos de Godot.
## Las pantallas nuevas usan `shared()` y las variaciones de tipo (`theme_type_variation`):
## HeroButton, BigButton, CardPanel, TitleLabel, HintLabel, TopBar y StatusBar.
## `EditorTheme` (creador de mapas) es una fachada sobre esta clase.

const BACKGROUND: Color = Color("#171816")
const PANEL: Color = Color("#20211F")
const PANEL_ALT: Color = Color("#252623")
const LINE: Color = Color("#34352F")
const TEXT: Color = Color("#EEEADE")
const TEXT_DIM: Color = Color("#A9A69C")
const ACCENT: Color = Color("#F4BC64")
const ACCENT_DARK: Color = Color("#3A3020")
const DANGER: Color = Color("#E07A5F")
## JUG-252: estado bien («con sonido», «guardado»): verde apagado, mismo brillo que el ámbar.
const SUCCESS: Color = Color("#8CC084")
const HOVER: Color = Color("#2E2F2B")
const HOVER_LINE: Color = Color("#4A4B44")
const DISABLED_LINE: Color = Color("#2B2C28")
const DISABLED_TEXT: Color = Color("#6B695F")
const ON_ACCENT: Color = Color("#1B1A16")

const FONT_SIZE: int = 13
const FONT_BAR: int = 15
const FONT_TITLE: int = 26
const FONT_CARD: int = 20
const FONT_HINT: int = 14
const FONT_BIG_BUTTON: int = 16
const BIG_BUTTON_HEIGHT: int = 48

static var _shared: Theme


## Una sola instancia para todas las pantallas del modo DEV.
static func shared() -> Theme:
	if _shared == null:
		_shared = build()
	return _shared


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE
	theme.set_stylebox("panel", "PanelContainer", box(PANEL, LINE, 0))
	theme.set_stylebox("panel", "Panel", box(PANEL, LINE, 0))
	for type in ["Label"]:
		theme.set_color("font_color", type, TEXT)
	# Botones (y por herencia OptionButton, MenuButton, CheckBox…).
	theme.set_stylebox("normal", "Button", box(PANEL_ALT, LINE, 1, 4))
	theme.set_stylebox("hover", "Button", box(HOVER, HOVER_LINE, 1, 4))
	theme.set_stylebox("pressed", "Button", box(ACCENT_DARK, ACCENT, 1, 4))
	theme.set_stylebox("hover_pressed", "Button", box(Color("#45382A"), ACCENT, 1, 4))
	theme.set_stylebox("disabled", "Button", box(PANEL, DISABLED_LINE, 1, 4))
	theme.set_stylebox("focus", "Button", focus_box())
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", TEXT)
	theme.set_color("font_pressed_color", "Button", ACCENT)
	theme.set_color("font_hover_pressed_color", "Button", ACCENT)
	theme.set_color("font_focus_color", "Button", TEXT)
	theme.set_color("font_disabled_color", "Button", DISABLED_TEXT)
	# Casillas: sin caja de botón (solo la marca y el texto).
	for type in ["CheckBox", "CheckButton"]:
		for style in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			theme.set_stylebox(style, type, StyleBoxEmpty.new())
		theme.set_color("font_pressed_color", type, TEXT)
		theme.set_color("font_hover_pressed_color", type, TEXT)
	for type in ["LineEdit"]:
		theme.set_stylebox("normal", type, box(Color("#1A1B19"), LINE, 1, 4))
		theme.set_stylebox("focus", type, focus_box())
		theme.set_stylebox("read_only", type, box(PANEL, LINE, 1, 4))
		theme.set_color("font_color", type, TEXT)
		theme.set_color("caret_color", type, ACCENT)
		theme.set_color("selection_color", type, Color(ACCENT, 0.35))
	theme.set_stylebox("panel", "ItemList", box(Color("#1A1B19"), LINE, 1, 4))
	theme.set_stylebox("focus", "ItemList", focus_box())
	theme.set_stylebox("selected", "ItemList", box(ACCENT_DARK, ACCENT, 1, 3))
	theme.set_stylebox("selected_focus", "ItemList", box(ACCENT_DARK, ACCENT, 1, 3))
	theme.set_stylebox("hovered", "ItemList", box(HOVER, Color(0, 0, 0, 0), 0, 3))
	theme.set_color("font_color", "ItemList", TEXT)
	theme.set_color("font_selected_color", "ItemList", ACCENT)
	theme.set_color("font_hovered_color", "ItemList", TEXT)
	# JUG-252: listas con columnas y grupos plegables (Tree), como ItemList: fondo hundido, elegido en ámbar.
	# Nombres comprobados en Godot 4.7.2 con ThemeDB.get_default_theme().get_stylebox_list("Tree").
	theme.set_stylebox("panel", "Tree", box(Color("#1A1B19"), LINE, 1, 4))
	theme.set_stylebox("focus", "Tree", focus_box())
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		theme.set_stylebox(state, "Tree", box(ACCENT_DARK, ACCENT, 1, 3))
	theme.set_stylebox("hovered", "Tree", box(HOVER, Color(0, 0, 0, 0), 0, 3))
	theme.set_stylebox("hovered_dimmed", "Tree", box(HOVER, Color(0, 0, 0, 0), 0, 3))
	theme.set_stylebox("cursor", "Tree", box(Color(0, 0, 0, 0), Color(ACCENT, 0.6), 1, 3))
	theme.set_stylebox("cursor_unfocused", "Tree", box(Color(0, 0, 0, 0), Color(ACCENT, 0.3), 1, 3))
	theme.set_stylebox("title_button_normal", "Tree", box(PANEL, LINE, 1, 0))
	theme.set_stylebox("title_button_hover", "Tree", box(HOVER, HOVER_LINE, 1, 0))
	theme.set_stylebox("title_button_pressed", "Tree", box(ACCENT_DARK, ACCENT, 1, 0))
	theme.set_color("font_color", "Tree", TEXT)
	theme.set_color("font_selected_color", "Tree", ACCENT)
	theme.set_color("font_hovered_color", "Tree", TEXT)
	theme.set_color("font_hovered_selected_color", "Tree", ACCENT)
	theme.set_color("title_button_color", "Tree", TEXT_DIM)
	theme.set_color("guide_color", "Tree", Color(LINE, 0.6))
	theme.set_color("relationship_line_color", "Tree", LINE)
	theme.set_stylebox("panel", "PopupMenu", box(PANEL_ALT, LINE, 1, 4))
	theme.set_stylebox("hover", "PopupMenu", box(ACCENT_DARK, ACCENT, 1, 3))
	theme.set_color("font_color", "PopupMenu", TEXT)
	theme.set_color("font_hover_color", "PopupMenu", ACCENT)
	theme.set_stylebox("panel", "TooltipPanel", box(PANEL_ALT, ACCENT, 1, 4))
	theme.set_color("font_color", "TooltipLabel", TEXT)
	theme.set_stylebox("separator", "HSeparator", line_box(true))
	theme.set_constant("separation", "HSeparator", 12)
	theme.set_stylebox("separator", "VSeparator", line_box(false))
	theme.set_constant("separation", "VBoxContainer", 6)
	theme.set_constant("separation", "HBoxContainer", 6)
	theme.set_stylebox("panel", "AcceptDialog", box(PANEL, ACCENT, 1, 6))
	_add_foldable(theme)
	_add_variations(theme)
	return theme


## Solapa plegable (FoldableContainer). Nombres de elementos comprobados en Godot 4.7.2 con
## ThemeDB.get_default_theme(): title_panel, title_hover_panel, title_collapsed_panel,
## title_collapsed_hover_panel, panel, focus; font_color, hover_font_color, collapsed_font_color.
static func _add_foldable(theme: Theme) -> void:
	var title := box(PANEL_ALT, LINE, 1, 4)
	title.corner_radius_bottom_left = 0
	title.corner_radius_bottom_right = 0
	var title_hover := box(HOVER, HOVER_LINE, 1, 4)
	title_hover.corner_radius_bottom_left = 0
	title_hover.corner_radius_bottom_right = 0
	theme.set_stylebox("title_panel", "FoldableContainer", title)
	theme.set_stylebox("title_hover_panel", "FoldableContainer", title_hover)
	theme.set_stylebox("title_collapsed_panel", "FoldableContainer", box(PANEL_ALT, LINE, 1, 4))
	theme.set_stylebox("title_collapsed_hover_panel", "FoldableContainer", box(HOVER, HOVER_LINE, 1, 4))
	var panel := box(PANEL, LINE, 1, 4)
	panel.border_width_top = 0
	panel.corner_radius_top_left = 0
	panel.corner_radius_top_right = 0
	theme.set_stylebox("panel", "FoldableContainer", panel)
	theme.set_stylebox("focus", "FoldableContainer", focus_box())
	theme.set_color("font_color", "FoldableContainer", TEXT)
	theme.set_color("hover_font_color", "FoldableContainer", ACCENT)
	theme.set_color("collapsed_font_color", "FoldableContainer", TEXT)


## Variaciones para las pantallas nuevas (se eligen con `Control.theme_type_variation`).
static func _add_variations(theme: Theme) -> void:
	# Acción principal: ámbar con texto oscuro, grande.
	theme.set_type_variation("HeroButton", "Button")
	theme.set_stylebox("normal", "HeroButton", _big(box(ACCENT, ACCENT, 1, 4)))
	theme.set_stylebox("hover", "HeroButton", _big(box(Color("#F8CB82"), Color("#F8CB82"), 1, 4)))
	theme.set_stylebox("pressed", "HeroButton", _big(box(Color("#D9A04C"), Color("#D9A04C"), 1, 4)))
	theme.set_stylebox("hover_pressed", "HeroButton", _big(box(Color("#D9A04C"), Color("#D9A04C"), 1, 4)))
	theme.set_stylebox("disabled", "HeroButton", _big(box(PANEL, DISABLED_LINE, 1, 4)))
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(color, "HeroButton", ON_ACCENT)
	theme.set_font_size("font_size", "HeroButton", FONT_BIG_BUTTON)
	# Botón grande normal (mismo estilo que Button, más alto y con letra mayor).
	theme.set_type_variation("BigButton", "Button")
	theme.set_stylebox("normal", "BigButton", _big(box(PANEL_ALT, LINE, 1, 4)))
	theme.set_stylebox("hover", "BigButton", _big(box(HOVER, HOVER_LINE, 1, 4)))
	theme.set_stylebox("pressed", "BigButton", _big(box(ACCENT_DARK, ACCENT, 1, 4)))
	theme.set_stylebox("hover_pressed", "BigButton", _big(box(Color("#45382A"), ACCENT, 1, 4)))
	theme.set_stylebox("disabled", "BigButton", _big(box(PANEL, DISABLED_LINE, 1, 4)))
	theme.set_font_size("font_size", "BigButton", FONT_BIG_BUTTON)
	# Tarjeta: panel algo más claro que el fondo, borde y margen amplio.
	theme.set_type_variation("CardPanel", "PanelContainer")
	var card := box(PANEL_ALT, LINE, 1, 6)
	card.set_content_margin_all(20)
	theme.set_stylebox("panel", "CardPanel", card)
	# Textos.
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", FONT_TITLE)
	theme.set_type_variation("CardTitleLabel", "Label")
	theme.set_font_size("font_size", "CardTitleLabel", FONT_CARD)
	theme.set_type_variation("BarTitleLabel", "Label")
	theme.set_font_size("font_size", "BarTitleLabel", FONT_BAR)
	theme.set_type_variation("HintLabel", "Label")
	theme.set_font_size("font_size", "HintLabel", FONT_HINT)
	theme.set_color("font_color", "HintLabel", TEXT_DIM)
	# Barras superior y de estado (el estilo de las barras del creador).
	theme.set_type_variation("TopBar", "PanelContainer")
	theme.set_stylebox("panel", "TopBar", bar_style(false))
	theme.set_type_variation("StatusBar", "PanelContainer")
	var status := bar_style(false)
	status.border_width_bottom = 0
	status.content_margin_top = 5
	status.content_margin_bottom = 5
	theme.set_stylebox("panel", "StatusBar", status)


static func _big(style: StyleBoxFlat) -> StyleBoxFlat:
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


static func box(bg: Color, border: Color, width: int, radius: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


## Contorno ámbar del foco (Tab), por encima del estilo del control.
static func focus_box() -> StyleBoxFlat:
	var style := box(Color(0, 0, 0, 0), ACCENT, 2, 4)
	style.draw_center = false
	return style


static func line_box(horizontal: bool) -> StyleBoxLine:
	var style := StyleBoxLine.new()
	style.color = LINE
	style.thickness = 1
	style.vertical = not horizontal
	return style


## Estilo de las barras (superior, izquierda y de estado) del creador de mapas.
static func bar_style(vertical: bool) -> StyleBoxFlat:
	var style := box(PANEL, LINE, 0)
	if vertical:
		style.border_width_right = 1
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 8
	else:
		style.border_width_bottom = 1
		style.border_width_top = 1
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 7
		style.content_margin_bottom = 7
	return style


## Botón de acción principal («Probar mapa»): fondo ámbar, texto oscuro (overrides por botón;
## las pantallas nuevas usan la variación HeroButton).
static func accent_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", box(ACCENT, ACCENT, 1, 4))
	button.add_theme_stylebox_override("hover", box(Color("#F8CB82"), Color("#F8CB82"), 1, 4))
	button.add_theme_stylebox_override("pressed", box(Color("#D9A04C"), Color("#D9A04C"), 1, 4))
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color, ON_ACCENT)


## Etiqueta tenue (ayudas, títulos de campo).
static func dim(label: Label) -> Label:
	label.add_theme_color_override("font_color", TEXT_DIM)
	return label


## Chip pequeño con borde (estado «Guardado», atajos, «Próximamente»).
static func chip(label: Label, color: Color) -> Label:
	var style := box(Color(color, 0.12), Color(color, 0.7), 1, 8)
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	label.add_theme_stylebox_override("normal", style)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 11)
	return label
