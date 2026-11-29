class_name RetroHudTheme
extends RefCounted

## Tema retrô moderno compartilhado pela HUD de exploração, Celular, Mapa e Mochila.
## Usa texturas PNG pixeladas em 9-patch com filtragem nearest-neighbor e paleta oficial
## (azul-marinho, roxo, ciano, amarelo e contornos escuros).

const ASSET_DIR: String = "res://assets/ui/retro_hud/"

const COL_NAVY := Color(0.043, 0.075, 0.168, 0.94)
const COL_INDIGO := Color(0.086, 0.114, 0.282, 0.98)
const COL_CYAN := Color(0.173, 0.91, 0.961, 1.0)
const COL_PURPLE := Color(0.608, 0.302, 1.0, 1.0)
const COL_PURPLE_LT := Color(0.784, 0.545, 1.0, 1.0)
const COL_GOLD := Color(1.0, 0.831, 0.231, 1.0)
const COL_WHITE := Color(0.957, 0.973, 1.0, 1.0)
const COL_MUTED := Color(0.68, 0.76, 0.88, 1.0)
const COL_RED := Color(0.949, 0.231, 0.231, 1.0)
const COL_GREEN := Color(0.24, 0.92, 0.52, 1.0)

static var _tex_cache: Dictionary = {}
static var _cursors_applied: bool = false


static func apply_custom_cursors() -> void:
	if _cursors_applied or DisplayServer.get_name() == "headless":
		return
	var arrow: Texture2D = get_tex("cursor_arrow.png")
	if arrow != null:
		Input.set_custom_mouse_cursor(arrow, Input.CURSOR_ARROW, Vector2(2.0, 2.0))
	var pointer: Texture2D = get_tex("cursor_pointer.png")
	if pointer != null:
		Input.set_custom_mouse_cursor(pointer, Input.CURSOR_POINTING_HAND, Vector2(10.0, 2.0))
	_cursors_applied = true


static func get_tex(filename: String) -> Texture2D:
	if _tex_cache.has(filename):
		return _tex_cache[filename] as Texture2D
	var full_path: String = ASSET_DIR + filename
	if ResourceLoader.exists(full_path):
		var loaded: Texture2D = load(full_path) as Texture2D
		_tex_cache[filename] = loaded
		return loaded
	return null


static func make_icon(filename: String, size: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = get_tex(filename)
	tr.custom_minimum_size = size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func make_ninepatch_style(
	filename: String,
	margin_px: int = 16,
	pad_x: int = 12,
	pad_y: int = 8,
	fallback_bg: Color = COL_NAVY,
	fallback_border: Color = COL_CYAN
) -> StyleBox:
	var tex: Texture2D = get_tex(filename)
	if tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.texture_margin_left = margin_px
		sb.texture_margin_right = margin_px
		sb.texture_margin_top = margin_px
		sb.texture_margin_bottom = margin_px
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
		sb.content_margin_top = pad_y
		sb.content_margin_bottom = pad_y
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		return sb

	var fb := StyleBoxFlat.new()
	fb.bg_color = fallback_bg
	fb.border_color = fallback_border
	fb.set_border_width_all(2)
	fb.set_corner_radius_all(6)
	fb.content_margin_left = pad_x
	fb.content_margin_right = pad_x
	fb.content_margin_top = pad_y
	fb.content_margin_bottom = pad_y
	return fb


static func create_retro_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15

	theme.set_stylebox("panel", "PanelContainer", make_ninepatch_style("frame_panel_dark.png", 18, 14, 12))

	var btn_normal: StyleBox = make_ninepatch_style("frame_app_tile.png", 16, 12, 8, COL_INDIGO, COL_PURPLE)
	var btn_hover: StyleBox = make_ninepatch_style("frame_app_tile_hover.png", 16, 12, 8, Color(0.14, 0.2, 0.44, 1.0), COL_CYAN)
	var btn_pressed: StyleBox = make_ninepatch_style("frame_pill_cyan.png", 16, 12, 8, Color(0.08, 0.16, 0.34, 1.0), COL_GOLD)
	var btn_disabled := StyleBoxFlat.new()
	btn_disabled.bg_color = Color(0.08, 0.1, 0.18, 0.72)
	btn_disabled.border_color = Color(0.24, 0.28, 0.42, 0.6)
	btn_disabled.set_border_width_all(2)
	btn_disabled.set_corner_radius_all(4)
	btn_disabled.content_margin_left = 12
	btn_disabled.content_margin_right = 12
	btn_disabled.content_margin_top = 8
	btn_disabled.content_margin_bottom = 8

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)

	theme.set_color("font_color", "Button", COL_WHITE)
	theme.set_color("font_hover_color", "Button", COL_WHITE)
	theme.set_color("font_pressed_color", "Button", COL_GOLD)
	theme.set_color("font_disabled_color", "Button", Color(0.52, 0.56, 0.66, 0.85))
	theme.set_color("font_color", "Label", COL_WHITE)

	var edit_sb := StyleBoxFlat.new()
	edit_sb.bg_color = Color(0.05, 0.08, 0.18, 0.96)
	edit_sb.border_color = COL_CYAN
	edit_sb.set_border_width_all(2)
	edit_sb.set_corner_radius_all(4)
	edit_sb.content_margin_left = 10
	edit_sb.content_margin_right = 10
	edit_sb.content_margin_top = 6
	edit_sb.content_margin_bottom = 6
	theme.set_stylebox("normal", "LineEdit", edit_sb)
	theme.set_stylebox("focus", "LineEdit", edit_sb)
	theme.set_color("font_color", "LineEdit", COL_WHITE)
	theme.set_color("font_placeholder_color", "LineEdit", COL_MUTED)

	return theme
