class_name StreetRivalsTheme
extends RefCounted

## Tema "Street Rivals": preto, vermelho e creme, cantos cortados, tipografia esportiva inclinada.
## Fonte única de paleta e estilos usada por RetroHudTheme, UIThemeFactory e a HUD de corrida.

const BLACK := Color(0.055, 0.05, 0.055, 0.96)
const RED := Color(0.86, 0.12, 0.14, 1.0)
const RED_LT := Color(1.0, 0.3, 0.27, 1.0)
const RED_DK := Color(0.5, 0.06, 0.08, 1.0)
const CREAM := Color(0.96, 0.93, 0.85, 1.0)
const CREAM_DK := Color(0.72, 0.69, 0.63, 1.0)
const GOLD := Color(1.0, 0.78, 0.18, 1.0)
const GREEN := Color(0.34, 0.9, 0.5, 1.0)

static var _font: Font = null


static func get_font() -> Font:
	if _font != null:
		return _font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial", "sans-serif"])
	sf.font_weight = 700
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var fv := FontVariation.new()
	fv.base_font = sf
	fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.2, 1.0), Vector2.ZERO)
	_font = fv
	return _font


static func box(
	pad_x: float = 14.0,
	pad_y: float = 10.0,
	border: Color = RED,
	fill: Color = BLACK,
	cut: float = 12.0,
	ink: bool = true,
	checker: bool = false,
	border_width: float = 2.0
) -> StreetStyleBox:
	var sb := StreetStyleBox.new()
	sb.fill = fill
	sb.fill_top = fill.lerp(Color(0.2, 0.17, 0.18, fill.a), 0.55)
	sb.border = border
	sb.border_width = border_width
	sb.cut = cut
	sb.ink = ink
	sb.checker = checker
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


## Escolhe o visual pelo nome do antigo asset (compatível com RetroHudTheme.make_ninepatch_style).
static func style_for(kind: String, pad_x: float, pad_y: float, accent: Color = RED) -> StyleBox:
	var k := kind.to_lower()
	if k.contains("hover"):
		return box(pad_x, pad_y, RED_LT, Color(0.2, 0.06, 0.07, 0.98), 12.0, true, false, 2.5)
	if k.contains("keycap"):
		return box(pad_x, pad_y, GOLD, Color(0.08, 0.07, 0.06, 0.98), 7.0, false, false, 2.0)
	if k.contains("pill"):
		return box(pad_x, pad_y, accent, BLACK, 10.0, true, k.contains("cyan"), 2.0)
	if k.contains("agenda"):
		return box(pad_x, pad_y, accent, BLACK, 16.0, true, true, 2.5)
	if k.contains("panel"):
		return box(pad_x, pad_y, accent, Color(0.05, 0.045, 0.05, 0.97), 16.0, true, true, 2.5)
	return box(pad_x, pad_y, accent, BLACK, 12.0, true, false, 2.0)


static func create_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = get_font()
	theme.default_font_size = 16

	theme.set_stylebox("panel", "PanelContainer", box(16, 12, RED, Color(0.05, 0.045, 0.05, 0.95), 16.0, true, true, 2.5))
	theme.set_stylebox("panel", "Panel", box(16, 12, RED, BLACK, 14.0))

	theme.set_stylebox("normal", "Button", style_for("tile", 16, 9))
	theme.set_stylebox("hover", "Button", style_for("tile_hover", 16, 9))
	theme.set_stylebox("focus", "Button", style_for("tile_hover", 16, 9))
	theme.set_stylebox("pressed", "Button", box(16, 9, GOLD, Color(0.3, 0.05, 0.06, 1.0), 12.0, true, false, 2.5))
	theme.set_stylebox("disabled", "Button", box(16, 9, Color(0.32, 0.3, 0.3, 0.8), Color(0.08, 0.075, 0.08, 0.8), 12.0, false, false, 1.5))
	theme.set_color("font_color", "Button", CREAM)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", GOLD)
	theme.set_color("font_disabled_color", "Button", Color(0.5, 0.48, 0.46, 0.85))
	theme.set_color("font_color", "Label", CREAM)

	theme.set_stylebox("normal", "LineEdit", box(10, 6, RED, Color(0.04, 0.035, 0.04, 0.97), 8.0, false, false, 2.0))
	theme.set_stylebox("focus", "LineEdit", box(10, 6, GOLD, Color(0.06, 0.05, 0.05, 0.98), 8.0, false, false, 2.0))
	theme.set_color("font_color", "LineEdit", CREAM)
	theme.set_color("font_placeholder_color", "LineEdit", CREAM_DK)

	theme.set_stylebox("background", "ProgressBar", box(0, 0, Color(0.4, 0.08, 0.1, 1.0), Color(0.03, 0.03, 0.03, 0.95), 5.0, false, false, 1.5))
	theme.set_stylebox("fill", "ProgressBar", box(0, 0, RED_LT, RED, 4.0, false, false, 0.0))

	var sep := StyleBoxFlat.new()
	sep.bg_color = Color(RED.r, RED.g, RED.b, 0.55)
	theme.set_stylebox("separator", "HSeparator", sep)

	var scroll := StyleBoxFlat.new()
	scroll.bg_color = Color(0.0, 0.0, 0.0, 0.5)
	theme.set_stylebox("scroll", "VScrollBar", scroll)
	var grab := StyleBoxFlat.new()
	grab.bg_color = RED
	grab.set_corner_radius_all(2)
	theme.set_stylebox("grabber", "VScrollBar", grab)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grab)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grab)
	return theme
