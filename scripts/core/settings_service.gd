class_name SettingsService
extends RefCounted

## Persistência de configurações de PC:
## - Áudio (geral, música, SFX, UI, ambiente, mute)
## - Vídeo (resolução, modo de janela: janela / tela cheia / sem bordas, fundo estático, reduzir movimento)
## - Controles (sensibilidade do mouse, pular animações)

const SETTINGS_PATH: String = "user://settings_v1.json"

const SUPPORTED_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

enum WindowDisplayMode {
	WINDOWED = 0,
	FULLSCREEN = 1,
	BORDERLESS = 2,
}

var master_volume: float = 0.8
var music_volume: float = 0.55
var sfx_volume: float = 0.8
var ui_volume: float = 0.85
var ambient_volume: float = 0.45
var muted: bool = false
var fullscreen: bool = false
var window_mode: int = WindowDisplayMode.WINDOWED
var resolution_index: int = 0
var mouse_sensitivity: float = 1.0
var auto_skip_animations: bool = false
var static_menu_background: bool = false
var reduce_motion: bool = false


func to_dict() -> Dictionary:
	return {
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"ui_volume": ui_volume,
		"ambient_volume": ambient_volume,
		"muted": muted,
		"fullscreen": fullscreen,
		"window_mode": window_mode,
		"resolution_index": resolution_index,
		"mouse_sensitivity": mouse_sensitivity,
		"auto_skip_animations": auto_skip_animations,
		"static_menu_background": static_menu_background,
		"reduce_motion": reduce_motion,
	}


func apply_from_dict(data: Dictionary) -> void:
	master_volume = clampf(float(data.get("master_volume", 0.8)), 0.0, 1.0)
	music_volume = clampf(float(data.get("music_volume", 0.55)), 0.0, 1.0)
	sfx_volume = clampf(float(data.get("sfx_volume", 0.8)), 0.0, 1.0)
	ui_volume = clampf(float(data.get("ui_volume", 0.85)), 0.0, 1.0)
	ambient_volume = clampf(float(data.get("ambient_volume", 0.45)), 0.0, 1.0)
	muted = bool(data.get("muted", false))
	fullscreen = bool(data.get("fullscreen", false))
	if data.has("window_mode"):
		window_mode = clampi(int(data.get("window_mode", 0)), 0, 2)
		fullscreen = (window_mode != WindowDisplayMode.WINDOWED)
	else:
		window_mode = WindowDisplayMode.FULLSCREEN if fullscreen else WindowDisplayMode.WINDOWED
	resolution_index = clampi(int(data.get("resolution_index", 0)), 0, SUPPORTED_RESOLUTIONS.size() - 1)
	mouse_sensitivity = clampf(float(data.get("mouse_sensitivity", 1.0)), 0.3, 2.5)
	auto_skip_animations = bool(data.get("auto_skip_animations", false))
	static_menu_background = bool(data.get("static_menu_background", false))
	reduce_motion = bool(data.get("reduce_motion", false))


func save(path: String = SETTINGS_PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.flush()
	file.close()
	return true


func load_settings(path: String = SETTINGS_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return false
	apply_from_dict(parsed as Dictionary)
	return true


func get_selected_resolution() -> Vector2i:
	return SUPPORTED_RESOLUTIONS[clampi(resolution_index, 0, SUPPORTED_RESOLUTIONS.size() - 1)]


func apply_display_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var effective_mode: int = window_mode
	if fullscreen and effective_mode == WindowDisplayMode.WINDOWED:
		effective_mode = WindowDisplayMode.FULLSCREEN
	elif not fullscreen and effective_mode == WindowDisplayMode.FULLSCREEN:
		effective_mode = WindowDisplayMode.WINDOWED

	match effective_mode:
		WindowDisplayMode.FULLSCREEN:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		WindowDisplayMode.BORDERLESS:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN and DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var target_sz: Vector2i = get_selected_resolution()
			var scr_sz: Vector2i = DisplayServer.screen_get_usable_rect().size
			if scr_sz.x > 0 and scr_sz.y > 0:
				target_sz.x = mini(target_sz.x, scr_sz.x)
				target_sz.y = mini(target_sz.y, scr_sz.y)
			if DisplayServer.window_get_size() != target_sz:
				DisplayServer.window_set_size(target_sz)
