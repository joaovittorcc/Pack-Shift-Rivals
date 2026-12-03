class_name RetroHudTheme
extends RefCounted

## Fachada de compatibilidade da HUD apontando para o tema oficial Street Rivals
## (assets/ui/street/ + fontes OFL Barlow / Barlow Condensed).

const ASSET_DIR: String = StreetRivalsTheme.ASSET_DIR
const LEGACY_ASSET_DIR: String = "res://assets/ui/retro_hud/"

const COL_NAVY := Color(0.055, 0.058, 0.075, 0.97)
const COL_INDIGO := Color(0.11, 0.12, 0.15, 0.98)
const COL_CYAN := Color(1.0, 0.25, 0.26, 1.0)
const COL_PURPLE := Color(0.86, 0.12, 0.15, 1.0)
const COL_PURPLE_LT := Color(1.0, 0.42, 0.40, 1.0)
const COL_GOLD := Color(1.0, 0.80, 0.12, 1.0)
const COL_WHITE := Color(0.965, 0.945, 0.90, 1.0)
const COL_MUTED := Color(0.72, 0.74, 0.78, 1.0)
const COL_RED := Color(1.0, 0.28, 0.28, 1.0)
const COL_GREEN := Color(0.22, 0.88, 0.44, 1.0)

static var _tex_cache: Dictionary = {}
static var _cursors_applied: bool = false


static func apply_custom_cursors() -> void:
	if _cursors_applied or DisplayServer.get_name() == "headless":
		return
	var arrow: Texture2D = get_tex("cursor_arrow.png")
	if arrow != null:
		Input.set_custom_mouse_cursor(arrow, Input.CURSOR_ARROW, Vector2(3.0, 2.0))
	var pointer: Texture2D = get_tex("cursor_pointer.png")
	if pointer != null:
		Input.set_custom_mouse_cursor(pointer, Input.CURSOR_POINTING_HAND, Vector2(12.0, 2.0))
	_cursors_applied = true


static func get_tex(filename: String) -> Texture2D:
	if _tex_cache.has(filename):
		return _tex_cache[filename] as Texture2D
	var street_tex: Texture2D = StreetRivalsTheme.get_tex(filename)
	if street_tex != null:
		_tex_cache[filename] = street_tex
		return street_tex
	var fallback_path: String = LEGACY_ASSET_DIR + filename
	if ResourceLoader.exists(fallback_path):
		var loaded: Texture2D = load(fallback_path) as Texture2D
		_tex_cache[filename] = loaded
		return loaded
	return null


static func make_icon(filename: String, size: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = get_tex(filename)
	tr.custom_minimum_size = size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func make_ninepatch_style(
	filename: String,
	_margin_px: int = 16,
	pad_x: int = 12,
	pad_y: int = 8,
	_fallback_bg: Color = COL_NAVY,
	fallback_border: Color = COL_CYAN
) -> StyleBox:
	var accent: Color = fallback_border
	if accent == COL_CYAN:
		accent = StreetRivalsTheme.RED
	return StreetRivalsTheme.style_for(filename, pad_x, pad_y, accent)


static func create_retro_theme() -> Theme:
	return StreetRivalsTheme.create_theme()
