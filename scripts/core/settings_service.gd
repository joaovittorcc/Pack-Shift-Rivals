class_name SettingsService
extends RefCounted

## Persistência de configurações de PC (volumes independentes, tela cheia, sensibilidade do mouse e pular animações).

const SETTINGS_PATH: String = "user://settings_v1.json"

var master_volume: float = 0.8
var music_volume: float = 0.55
var sfx_volume: float = 0.8
var ambient_volume: float = 0.45
var fullscreen: bool = false
var mouse_sensitivity: float = 1.0
var auto_skip_animations: bool = false


func to_dict() -> Dictionary:
	return {
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"ambient_volume": ambient_volume,
		"fullscreen": fullscreen,
		"mouse_sensitivity": mouse_sensitivity,
		"auto_skip_animations": auto_skip_animations,
	}


func apply_from_dict(data: Dictionary) -> void:
	master_volume = clampf(float(data.get("master_volume", 0.8)), 0.0, 1.0)
	music_volume = clampf(float(data.get("music_volume", 0.55)), 0.0, 1.0)
	sfx_volume = clampf(float(data.get("sfx_volume", 0.8)), 0.0, 1.0)
	ambient_volume = clampf(float(data.get("ambient_volume", 0.45)), 0.0, 1.0)
	fullscreen = bool(data.get("fullscreen", false))
	mouse_sensitivity = clampf(float(data.get("mouse_sensitivity", 1.0)), 0.3, 2.5)
	auto_skip_animations = bool(data.get("auto_skip_animations", false))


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


func apply_display_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var target_mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)
