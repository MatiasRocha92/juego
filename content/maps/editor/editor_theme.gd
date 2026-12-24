class_name EditorTheme
extends RefCounted

## JUG-150 (D344): tema del creador de mapas (maqueta dibujos/maqueta-panel): paneles opacos oscuros,
## divisiones discretas, texto claro y ámbar para la selección, el foco y «Probar mapa».
## JUG-181 (D415): el tema vive ahora en `DevTheme` (game/ui/theme/dev_theme.gd), compartido por todo
## el modo DEV; esta clase queda como fachada con las mismas constantes y firmas para el HUD.

const PANEL: Color = DevTheme.PANEL
const PANEL_ALT: Color = DevTheme.PANEL_ALT
const LINE: Color = DevTheme.LINE
const TEXT: Color = DevTheme.TEXT
const TEXT_DIM: Color = DevTheme.TEXT_DIM
const ACCENT: Color = DevTheme.ACCENT
const ACCENT_DARK: Color = DevTheme.ACCENT_DARK
const DANGER: Color = DevTheme.DANGER
const FONT_SIZE: int = DevTheme.FONT_SIZE


static func build() -> Theme:
	return DevTheme.build()


static func box(bg: Color, border: Color, width: int, radius: int = 0) -> StyleBoxFlat:
	return DevTheme.box(bg, border, width, radius)


## Contorno ámbar del foco (Tab), por encima del estilo del control.
static func focus_box() -> StyleBoxFlat:
	return DevTheme.focus_box()


static func line_box(horizontal: bool) -> StyleBoxLine:
	return DevTheme.line_box(horizontal)


## Botón de acción principal («Probar mapa»): fondo ámbar, texto oscuro.
static func accent_button(button: Button) -> void:
	DevTheme.accent_button(button)


## Etiqueta tenue (ayudas, títulos de campo).
static func dim(label: Label) -> Label:
	return DevTheme.dim(label)


## Chip pequeño con borde (estado «Guardado», atajos).
static func chip(label: Label, color: Color) -> Label:
	return DevTheme.chip(label, color)
