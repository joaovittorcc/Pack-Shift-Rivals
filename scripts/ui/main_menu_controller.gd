class_name MainMenuController
extends Control

## Tela de Menu Principal (V1): Continuar, Novo Jogo, Opções e Sair.

var _btn_continue: Button
var _lbl_save_info: Label
var _options_panel: PanelContainer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIThemeFactory.create_game_theme()
	_build_ui()
	_refresh_save_state()
	if AudioManager != null:
		AudioManager.set_music_mode("menu")


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.11, 0.17, 1.0)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560.0, 470.0)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "PACK SHIFT RIVALS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.modulate = Color(0.32, 0.84, 1.0, 1.0)
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Explore a cidade em 3D, colecione miniaturas, escaneie em casa\ne vença duelos e campeonatos de 8 carros com estratégia de cartas."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.modulate = Color(0.82, 0.86, 0.92, 1.0)
	vbox.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 8.0)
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

	var btn_opts := Button.new()
	btn_opts.text = "Opções"
	btn_opts.custom_minimum_size = Vector2(320.0, 44.0)
	btn_opts.pressed.connect(_toggle_options)
	vbox.add_child(btn_opts)

	var btn_quit := Button.new()
	btn_quit.text = "Sair"
	btn_quit.custom_minimum_size = Vector2(320.0, 44.0)
	btn_quit.pressed.connect(func() -> void: get_tree().quit())
	vbox.add_child(btn_quit)

	_lbl_save_info = Label.new()
	_lbl_save_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_save_info.modulate = Color(0.7, 0.8, 0.9, 1.0)
	vbox.add_child(_lbl_save_info)

	var version_lbl := Label.new()
	version_lbl.text = "V1 Single-Player Offline (M0–M5 · Godot 4.7.2)"
	version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version_lbl.modulate = Color(0.55, 0.6, 0.68, 1.0)
	vbox.add_child(version_lbl)

	_build_options_overlay()


func _build_options_overlay() -> void:
	_options_panel = PanelContainer.new()
	_options_panel.anchor_left = 0.5
	_options_panel.anchor_right = 0.5
	_options_panel.anchor_top = 0.5
	_options_panel.anchor_bottom = 0.5
	_options_panel.offset_left = -290.0
	_options_panel.offset_right = 290.0
	_options_panel.offset_top = -200.0
	_options_panel.offset_bottom = 200.0
	_options_panel.visible = false
	add_child(_options_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 20)
	_options_panel.add_child(m)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	m.add_child(box)

	var hdr := Label.new()
	hdr.text = "OPÇÕES"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 22)
	box.add_child(hdr)

	var s: SettingsService = GameState.settings if GameState != null else SettingsService.new()
	_add_opt_slider(box, "Volume Geral", s.master_volume, 0.0, 1.0, func(v: float) -> void:
		s.master_volume = v
		if GameState != null: GameState.save_settings()
	)
	_add_opt_slider(box, "Volume Música", s.music_volume, 0.0, 1.0, func(v: float) -> void:
		s.music_volume = v
		if GameState != null: GameState.save_settings()
	)
	_add_opt_slider(box, "Volume Efeitos", s.sfx_volume, 0.0, 1.0, func(v: float) -> void:
		s.sfx_volume = v
		if GameState != null: GameState.save_settings()
	)
	_add_opt_slider(box, "Sensibilidade Mouse", s.mouse_sensitivity, 0.3, 2.5, func(v: float) -> void:
		s.mouse_sensitivity = v
		if GameState != null: GameState.save_settings()
	)

	var chk_fs := CheckButton.new()
	chk_fs.text = "Tela Cheia"
	chk_fs.button_pressed = s.fullscreen
	chk_fs.toggled.connect(func(on: bool) -> void:
		s.fullscreen = on
		if GameState != null: GameState.save_settings()
	)
	box.add_child(chk_fs)

	var chk_skip := CheckButton.new()
	chk_skip.text = "Pular animações automaticamente"
	chk_skip.button_pressed = s.auto_skip_animations
	chk_skip.toggled.connect(func(on: bool) -> void:
		s.auto_skip_animations = on
		if GameState != null: GameState.save_settings()
	)
	box.add_child(chk_skip)

	var btn_close := Button.new()
	btn_close.text = "Fechar"
	btn_close.pressed.connect(func() -> void: _options_panel.visible = false)
	box.add_child(btn_close)


func _add_opt_slider(parent: VBoxContainer, lbl_txt: String, initial: float, min_v: float, max_v: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var l := Label.new()
	l.text = lbl_txt
	l.custom_minimum_size = Vector2(200.0, 22.0)
	row.add_child(l)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = 0.05
	sl.value = initial
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(cb)
	row.add_child(sl)


func _toggle_options() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("click")
	_options_panel.visible = not _options_panel.visible


func _refresh_save_state() -> void:
	var has_save: bool = GameState != null and GameState.has_saved_game()
	_btn_continue.disabled = not has_save
	if has_save:
		var preview: Dictionary = SaveService.load_profile(GameState.catalog)
		if preview.get("ok", false):
			var prof: PlayerProfile = preview["profile"] as PlayerProfile
			_lbl_save_info.text = "Save: %d moedas · %d/%d miniaturas · %d vitórias · 🏆 %d troféus" % [
				prof.coins,
				prof.owned_cars.size(),
				GameState.catalog.cars_list.size(),
				prof.races_won,
				prof.trophies.size(),
			]
		else:
			_lbl_save_info.text = "Save detectado."
	else:
		_lbl_save_info.text = "Nenhum save local encontrado. Clique em Novo Jogo para começar."


func _on_continue_pressed() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("click")
	if GameState != null:
		GameState.continue_game()


func _on_new_game_pressed() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("click")
	if GameState != null:
		GameState.start_new_game()
