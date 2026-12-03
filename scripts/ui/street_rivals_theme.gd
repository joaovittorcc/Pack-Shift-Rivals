class_name StreetRivalsTheme
extends RefCounted

## Tema oficial "Street Rivals" de Pack Shift Rivals:
## Preto carbono, vermelho corrida, molduras metálicas chanfradas em 9-patch,
## detalhes quadriculados e tipografia esportiva inclinada (Barlow Condensed / Barlow, OFL).

const ASSET_DIR: String = "res://assets/ui/street/"
const FONT_DIR: String = "res://assets/fonts/"

const BLACK := Color(0.055, 0.058, 0.075, 0.97)
const OBSIDIAN := Color(0.09, 0.10, 0.13, 0.97)
const RED := Color(0.86, 0.12, 0.15, 1.0)
const RED_LT := Color(1.0, 0.24, 0.25, 1.0)
const RED_DK := Color(0.54, 0.06, 0.09, 1.0)
const SILVER := Color(0.86, 0.89, 0.93, 1.0)
const SILVER_DK := Color(0.42, 0.46, 0.54, 1.0)
const CREAM := Color(0.965, 0.945, 0.90, 1.0)
const CREAM_DK := Color(0.72, 0.73, 0.77, 1.0)
const GOLD := Color(1.0, 0.80, 0.12, 1.0)
const GOLD_LT := Color(1.0, 0.92, 0.45, 1.0)
const GREEN := Color(0.22, 0.88, 0.44, 1.0)
const CYAN := Color(0.32, 0.84, 1.0, 1.0)

static var _font_display: Font = null
static var _font_ui: Font = null
static var _font_body: Font = null
static var _font_body_italic: Font = null


static func _load_font_file(filename: String, fallback_weight: int = 700, skew: bool = false) -> Font:
	var path: String = FONT_DIR + filename
	if ResourceLoader.exists(path):
		var loaded: Font = load(path) as Font
		if loaded != null:
			return loaded
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial", "sans-serif"])
	sf.font_weight = fallback_weight
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	if skew:
		var fv := FontVariation.new()
		fv.base_font = sf
		fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.18, 1.0), Vector2.ZERO)
		return fv
	return sf


static func get_display_font() -> Font:
	if _font_display == null:
		_font_display = _load_font_file("BarlowCondensed-ExtraBoldItalic.ttf", 800, true)
	return _font_display


static func get_font() -> Font:
	if _font_ui == null:
		_font_ui = _load_font_file("BarlowCondensed-BoldItalic.ttf", 700, true)
	return _font_ui


static func get_body_font() -> Font:
	if _font_body == null:
		_font_body = _load_font_file("Barlow-SemiBold.ttf", 600, false)
	return _font_body


static func get_body_italic_font() -> Font:
	if _font_body_italic == null:
		_font_body_italic = _load_font_file("Barlow-BoldItalic.ttf", 700, true)
	return _font_body_italic


static func get_tex(filename: String) -> Texture2D:
	var path: String = ASSET_DIR + filename
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null


static func make_icon(filename: String, icon_size: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = get_tex(filename)
	tr.custom_minimum_size = icon_size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func make_ninepatch_box(
	filename: String,
	margin_px: float = 24.0,
	pad_x: float = 16.0,
	pad_y: float = 10.0,
	fallback_border: Color = SILVER
) -> StyleBox:
	var tex: Texture2D = get_tex(filename)
	if tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.texture_margin_left = margin_px
		sb.texture_margin_right = margin_px
		sb.texture_margin_top = margin_px
		sb.texture_margin_bottom = margin_px
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
		sb.content_margin_top = pad_y
		sb.content_margin_bottom = pad_y
		return sb
	return box(pad_x, pad_y, fallback_border, BLACK)


static func box(
	pad_x: float = 14.0,
	pad_y: float = 10.0,
	border: Color = SILVER,
	fill: Color = BLACK,
	cut: float = 12.0,
	ink: bool = true,
	checker: bool = false,
	border_width: float = 2.0
) -> StreetStyleBox:
	var sb := StreetStyleBox.new()
	sb.fill = fill
	sb.fill_top = fill.lerp(Color(0.20, 0.22, 0.28, fill.a), 0.55)
	sb.border = border
	sb.accent = border if border != SILVER else RED
	sb.border_width = border_width
	sb.cut = cut
	sb.ink = ink
	sb.checker = checker
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func make_hud_plate_style(pad_x: float = 16.0, pad_y: float = 8.0) -> StyleBox:
	return make_ninepatch_box("panel_hud_plate_9patch.png", 20.0, pad_x, pad_y, SILVER)


static func make_alert_yellow_style(pad_x: float = 14.0, pad_y: float = 5.0) -> StyleBox:
	return make_ninepatch_box("panel_alert_yellow_9patch.png", 16.0, pad_x, pad_y, GOLD)


static func make_card_style(is_hover: bool = false, pad_x: float = 12.0, pad_y: float = 10.0) -> StyleBox:
	var fname: String = "panel_card_hover_9patch.png" if is_hover else "panel_card_9patch.png"
	return make_ninepatch_box(fname, 20.0, pad_x, pad_y, RED_LT if is_hover else SILVER)


static func make_agenda_style(pad_x: float = 14.0, pad_y: float = 10.0) -> StyleBox:
	return make_ninepatch_box("panel_agenda_9patch.png", 22.0, pad_x, pad_y, SILVER)


static func make_modal_style(pad_x: float = 20.0, pad_y: float = 16.0) -> StyleBox:
	return make_ninepatch_box("panel_modal_9patch.png", 28.0, pad_x, pad_y, SILVER)


static func make_keycap_style(pad_x: float = 8.0, pad_y: float = 2.0) -> StyleBox:
	return make_ninepatch_box("panel_keycap_9patch.png", 7.0, pad_x, pad_y, GOLD)


static func make_rarity_card_style(rarity: String, pad_x: float = 14.0, pad_y: float = 12.0) -> StyleBox:
	var r: String = rarity.to_lower()
	var fname: String = "card_rarity_comum_9patch.png"
	match r:
		"incomum":
			fname = "card_rarity_incomum_9patch.png"
		"raro":
			fname = "card_rarity_raro_9patch.png"
		"epico":
			fname = "card_rarity_epico_9patch.png"
		"lendario":
			fname = "card_rarity_lendario_9patch.png"
	return make_ninepatch_box(fname, 24.0, pad_x, pad_y, ContentCatalog.get_rarity_color(rarity))


static func make_bar_bg_style() -> StyleBox:
	return make_ninepatch_box("bar_bg_9patch.png", 8.0, 0.0, 0.0, SILVER_DK)


static func make_bar_fill_style(color_key: String = "red") -> StyleBox:
	var fname: String = "bar_fill_%s_9patch.png" % color_key
	return make_ninepatch_box(fname, 6.0, 0.0, 0.0, RED)


## Compatibilidade com chamadas legadas por nome de arquivo.
static func style_for(kind: String, pad_x: float, pad_y: float, accent: Color = RED) -> StyleBox:
	var k: String = kind.to_lower()
	if k.contains("hover"):
		return make_card_style(true, pad_x, pad_y)
	if k.contains("keycap"):
		return make_keycap_style(pad_x, pad_y)
	if k.contains("agenda"):
		return make_agenda_style(pad_x, pad_y)
	if k.contains("pill"):
		return make_hud_plate_style(pad_x, pad_y)
	if k.contains("panel"):
		return make_modal_style(pad_x, pad_y)
	if k.contains("tile"):
		return make_card_style(false, pad_x, pad_y)
	return box(pad_x, pad_y, accent, BLACK, 12.0, true, false, 2.0)


static func apply_title_style(lbl: Label, font_size: int = 24, col: Color = CREAM) -> void:
	lbl.add_theme_font_override("font", get_display_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func create_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = get_body_font()
	theme.default_font_size = 15

	# Painéis e modais
	theme.set_stylebox("panel", "PanelContainer", make_modal_style(18.0, 14.0))
	theme.set_stylebox("panel", "Panel", make_card_style(false, 14.0, 10.0))

	# Botões 9-patch Street Rivals
	theme.set_font("font", "Button", get_font())
	theme.set_font_size("font_size", "Button", 17)
	theme.set_stylebox("normal", "Button", make_ninepatch_box("btn_normal_9patch.png", 20.0, 16.0, 8.0, SILVER))
	theme.set_stylebox("hover", "Button", make_ninepatch_box("btn_hover_9patch.png", 20.0, 16.0, 8.0, RED_LT))
	theme.set_stylebox("focus", "Button", make_ninepatch_box("btn_hover_9patch.png", 20.0, 16.0, 8.0, RED_LT))
	theme.set_stylebox("pressed", "Button", make_ninepatch_box("btn_pressed_9patch.png", 20.0, 16.0, 8.0, GOLD))
	theme.set_stylebox("disabled", "Button", make_ninepatch_box("btn_disabled_9patch.png", 20.0, 16.0, 8.0, SILVER_DK))
	theme.set_color("font_color", "Button", CREAM)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", GOLD_LT)
	theme.set_color("font_disabled_color", "Button", Color(0.52, 0.54, 0.58, 0.82))
	theme.set_color("font_outline_color", "Button", Color(0.03, 0.03, 0.05, 0.95))
	theme.set_constant("outline_size", "Button", 2)

	# OptionButton & PopupMenu
	theme.set_font("font", "OptionButton", get_body_font())
	theme.set_stylebox("normal", "OptionButton", make_ninepatch_box("btn_normal_9patch.png", 18.0, 14.0, 6.0, SILVER))
	theme.set_stylebox("hover", "OptionButton", make_ninepatch_box("btn_hover_9patch.png", 18.0, 14.0, 6.0, RED_LT))
	theme.set_stylebox("pressed", "OptionButton", make_ninepatch_box("btn_pressed_9patch.png", 18.0, 14.0, 6.0, GOLD))
	theme.set_color("font_color", "OptionButton", CREAM)
	theme.set_color("font_hover_color", "OptionButton", Color.WHITE)

	var popup_sb := StyleBoxFlat.new()
	popup_sb.bg_color = Color(0.06, 0.065, 0.085, 0.98)
	popup_sb.border_color = RED
	popup_sb.set_border_width_all(2)
	popup_sb.set_corner_radius_all(4)
	popup_sb.content_margin_left = 8
	popup_sb.content_margin_right = 8
	popup_sb.content_margin_top = 6
	popup_sb.content_margin_bottom = 6
	theme.set_stylebox("panel", "PopupMenu", popup_sb)
	var popup_hov := StyleBoxFlat.new()
	popup_hov.bg_color = Color(0.84, 0.14, 0.17, 0.92)
	popup_hov.set_corner_radius_all(3)
	theme.set_stylebox("hover", "PopupMenu", popup_hov)
	theme.set_color("font_color", "PopupMenu", CREAM)
	theme.set_color("font_hover_color", "PopupMenu", Color.WHITE)

	# CheckButton
	theme.set_font("font", "CheckButton", get_body_font())
	var chk_sb := StyleBoxFlat.new()
	chk_sb.bg_color = Color(0.08, 0.09, 0.12, 0.92)
	chk_sb.border_color = Color(0.32, 0.36, 0.44, 0.85)
	chk_sb.set_border_width_all(1)
	chk_sb.set_corner_radius_all(5)
	chk_sb.content_margin_left = 14
	chk_sb.content_margin_right = 14
	chk_sb.content_margin_top = 7
	chk_sb.content_margin_bottom = 7
	var chk_hov := chk_sb.duplicate() as StyleBoxFlat
	chk_hov.bg_color = Color(0.16, 0.08, 0.10, 0.96)
	chk_hov.border_color = RED_LT
	theme.set_stylebox("normal", "CheckButton", chk_sb)
	theme.set_stylebox("hover", "CheckButton", chk_hov)
	theme.set_stylebox("pressed", "CheckButton", chk_hov)
	theme.set_stylebox("focus", "CheckButton", chk_hov)
	theme.set_stylebox("hover_pressed", "CheckButton", chk_hov)
	theme.set_color("font_color", "CheckButton", CREAM)
	theme.set_color("font_hover_color", "CheckButton", GOLD)
	theme.set_color("font_pressed_color", "CheckButton", GOLD)
	theme.set_color("font_focus_color", "CheckButton", GOLD)

	# Labels
	theme.set_color("font_color", "Label", CREAM)
	theme.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.72))
	theme.set_constant("shadow_offset_x", "Label", 0)
	theme.set_constant("shadow_offset_y", "Label", 1)

	# LineEdit
	theme.set_font("font", "LineEdit", get_body_font())
	theme.set_stylebox("normal", "LineEdit", box(12.0, 6.0, SILVER_DK, Color(0.04, 0.045, 0.06, 0.98), 8.0, false, false, 1.8))
	theme.set_stylebox("focus", "LineEdit", box(12.0, 6.0, GOLD, Color(0.06, 0.065, 0.085, 0.99), 8.0, false, false, 2.0))
	theme.set_color("font_color", "LineEdit", CREAM)
	theme.set_color("font_placeholder_color", "LineEdit", CREAM_DK)
	theme.set_color("caret_color", "LineEdit", GOLD)

	# ProgressBar
	theme.set_stylebox("background", "ProgressBar", make_bar_bg_style())
	theme.set_stylebox("fill", "ProgressBar", make_bar_fill_style("red"))
	theme.set_font("font", "ProgressBar", get_font())
	theme.set_color("font_color", "ProgressBar", Color.WHITE)

	# HSlider
	var sl_bg := StyleBoxFlat.new()
	sl_bg.bg_color = Color(0.11, 0.12, 0.16, 0.96)
	sl_bg.border_color = Color(0.36, 0.40, 0.48, 0.9)
	sl_bg.set_border_width_all(1)
	sl_bg.set_corner_radius_all(4)
	sl_bg.content_margin_top = 4
	sl_bg.content_margin_bottom = 4
	theme.set_stylebox("slider", "HSlider", sl_bg)
	var sl_fill := StyleBoxFlat.new()
	sl_fill.bg_color = RED
	sl_fill.set_corner_radius_all(4)
	theme.set_stylebox("grabber_area", "HSlider", sl_fill)
	var sl_fill_hi := StyleBoxFlat.new()
	sl_fill_hi.bg_color = RED_LT
	sl_fill_hi.set_corner_radius_all(4)
	theme.set_stylebox("grabber_area_highlight", "HSlider", sl_fill_hi)

	# Separador & ScrollBar
	var sep := StyleBoxFlat.new()
	sep.bg_color = Color(RED.r, RED.g, RED.b, 0.65)
	sep.content_margin_top = 1
	sep.content_margin_bottom = 1
	theme.set_stylebox("separator", "HSeparator", sep)

	var scroll := StyleBoxFlat.new()
	scroll.bg_color = Color(0.04, 0.045, 0.06, 0.72)
	scroll.set_corner_radius_all(3)
	theme.set_stylebox("scroll", "VScrollBar", scroll)
	var grab := StyleBoxFlat.new()
	grab.bg_color = RED
	grab.set_corner_radius_all(3)
	theme.set_stylebox("grabber", "VScrollBar", grab)
	var grab_hi := StyleBoxFlat.new()
	grab_hi.bg_color = RED_LT
	grab_hi.set_corner_radius_all(3)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grab_hi)
	var grab_pr := StyleBoxFlat.new()
	grab_pr.bg_color = GOLD
	grab_pr.set_corner_radius_all(3)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grab_pr)
	return theme
