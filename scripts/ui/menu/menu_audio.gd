class_name MenuAudio
extends Node

## Controlador de áudio dedicado do Menu Principal.
## Centraliza SFX temáticos (hover, confirmação, transição, voltar, erro) e música de fundo
## pelos barramentos independentes do AudioManager, evitando duplicação de som.


func _am() -> Node:
	return get_node_or_null("/root/AudioManager")


func start_menu_music() -> void:
	var am: Node = _am()
	if am != null:
		am.call("set_music_mode", "menu")


func play_hover() -> bool:
	var am: Node = _am()
	if am != null:
		return bool(am.call("play_ui_sfx", "ui_select", 55))
	return false


func play_confirm() -> bool:
	var am: Node = _am()
	if am != null:
		return bool(am.call("play_ui_sfx", "ui_confirm", 80))
	return false


func play_transition() -> bool:
	var am: Node = _am()
	if am != null:
		return bool(am.call("play_ui_sfx", "ui_transition", 200))
	return false


func play_back() -> bool:
	var am: Node = _am()
	if am != null:
		return bool(am.call("play_ui_sfx", "ui_back", 65))
	return false


func play_error() -> bool:
	var am: Node = _am()
	if am != null:
		return bool(am.call("play_ui_sfx", "ui_error", 110))
	return false
