class_name MainMenuController
extends Control

## Tela de Menu Principal (M2): Continuar, Novo Jogo e Sair.

var _btn_continue: Button
var _lbl_save_info: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh_save_state()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.09, 0.12, 0.18, 1.0)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540.0, 420.0)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "PACK SHIFT RIVALS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.modulate = Color(0.32, 0.82, 1.0, 1.0)
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Colecione miniaturas, escaneie no computador de casa\ne vença corridas automáticas com estratégia de cartas."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.modulate = Color(0.82, 0.86, 0.92, 1.0)
	vbox.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 10.0)
	vbox.add_child(spacer)

	_btn_continue = Button.new()
	_btn_continue.text = "Continuar"
	_btn_continue.custom_minimum_size = Vector2(320.0, 48.0)
	_btn_continue.pressed.connect(_on_continue_pressed)
	vbox.add_child(_btn_continue)

	var btn_new := Button.new()
	btn_new.text = "Novo Jogo"
	btn_new.custom_minimum_size = Vector2(320.0, 48.0)
	btn_new.pressed.connect(_on_new_game_pressed)
	vbox.add_child(btn_new)

	var btn_quit := Button.new()
	btn_quit.text = "Sair"
	btn_quit.custom_minimum_size = Vector2(320.0, 44.0)
	btn_quit.pressed.connect(func() -> void: get_tree().quit())
	vbox.add_child(btn_quit)

	_lbl_save_info = Label.new()
	_lbl_save_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_save_info.modulate = Color(0.7, 0.78, 0.88, 1.0)
	vbox.add_child(_lbl_save_info)

	var version_lbl := Label.new()
	version_lbl.text = "Marco M2 — Vertical Slice Offline (Godot 4.7.2)"
	version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version_lbl.modulate = Color(0.55, 0.6, 0.68, 1.0)
	vbox.add_child(version_lbl)


func _refresh_save_state() -> void:
	var has_save: bool = GameState != null and GameState.has_saved_game()
	_btn_continue.disabled = not has_save
	if has_save:
		var preview: Dictionary = SaveService.load_profile(GameState.catalog)
		if preview.get("ok", false):
			var prof: PlayerProfile = preview["profile"] as PlayerProfile
			_lbl_save_info.text = "Save encontrado: %d moedas · %d/%d miniaturas · %d vitórias" % [
				prof.coins,
				prof.owned_cars.size(),
				GameState.catalog.cars_list.size(),
				prof.races_won,
			]
		else:
			_lbl_save_info.text = "Save detectado."
	else:
		_lbl_save_info.text = "Nenhum save local encontrado. Clique em Novo Jogo para começar."


func _on_continue_pressed() -> void:
	if GameState != null:
		GameState.continue_game()


func _on_new_game_pressed() -> void:
	if GameState != null:
		GameState.start_new_game()
