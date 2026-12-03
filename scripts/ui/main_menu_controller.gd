class_name MainMenuController
extends Control

## Menu Principal definitivo de Pack Shift Rivals:
## - BackgroundVideo em loop contínuo (main_menu_bg.ogv sem áudio) + fallback estático + patch limpo do oval
## - MiniatureRaceController 3D em tempo real (2 carros únicos RED e BLUE na pista oval contínua)
## - Logo oficial preservada byte a byte, 5 RivalsButtons pixel art com:
##   * Hover/foco: pequena bandeirinha quadriculada (HoverFlag) à esquerda + brilho discreto (SEM wipe, SEM vermelho)
##   * Clique/confirmação: varredura quadriculada completa esquerda -> direita (CheckeredWipe, 320 ms) revelando vermelho
## - MenuAudio em barramentos independentes, Configurações reais (áudio, vídeo/resolução/modo de janela, controles),
##   Créditos, Confirmações (sobrescrever save e sair), ScreenTransition quadriculada e Loading assíncrono real.

const ART_ASPECT: float = 1280.0 / 720.0
const TEX_OCCLUDERS := "res://assets/ui/main_menu/oval_track_occluders.png"
const TEX_LOGO_OFFICIAL := "res://assets/ui/street/logo_street_rivals_menu.png"
const TEX_LOGO_FRAME := "res://assets/ui/street/panel_agenda_9patch.png"
const TEX_MODAL_FRAME := "res://assets/ui/street/panel_modal_9patch.png"
const TEX_CHECKER_TOP := "res://assets/ui/street/checker_strip_angled.png"
const TEX_CHECKER_BOT := "res://assets/ui/street/checker_strip_angled.png"
const TEX_INK_SLASH := "res://assets/ui/street/ink_slash_red.png"

const COL_GOLD := Color(1.0, 0.80, 0.12, 1.0)
const COL_CREAM := Color(0.965, 0.945, 0.90, 1.0)
const COL_MUTED := Color(0.72, 0.74, 0.78, 1.0)

# Componentes principais (reutilizáveis e auditáveis)
var menu_audio: MenuAudio
var scenario_stage: Control
var background_video: BackgroundVideo
var race_viewport_container: SubViewportContainer
var race_subviewport: SubViewport
var miniature_race: MiniatureRaceController
var occluders_rect: TextureRect
var dust_motes: MenuDustMotes

var menu_canvas: CanvasLayer
var menu_panel: Control
var logo_rect: TextureRect
var buttons_vbox: VBoxContainer

var btn_continue: RivalsButton
var btn_new_game: RivalsButton
var btn_settings: RivalsButton
var btn_credits: RivalsButton
var btn_quit: RivalsButton
var main_buttons: Array[RivalsButton] = []

var lbl_save_info: Label
var options_overlay: Control
var credits_overlay: Control
var confirm_overlay: Control
var loading_overlay: MenuLoadingOverlay
var transition_overlay: MenuTransitionOverlay

var _confirm_title: Label
var _confirm_body: Label
var _confirm_yes_btn: RivalsButton
var _confirm_no_btn: RivalsButton
var _confirm_action: Callable
var _last_focused_main_btn: RivalsButton
var _active_modal: String = ""
var _nav_locked: bool = false
var _save_is_valid: bool = false
var _entrance_tweens: Array[Tween] = []

var _opt_sliders: Dictionary = {}
var _opt_checks: Dictionary = {}
var _opt_resolution: OptionButton
var _opt_window_mode: OptionButton


func _game_state() -> Node:
	return get_node_or_null("/root/GameState")


func _get_settings() -> SettingsService:
	var gs: Node = _game_state()
	if gs != null and gs.get("settings") is SettingsService:
		return gs.get("settings") as SettingsService
	return null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	RetroHudTheme.apply_custom_cursors()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	menu_audio = MenuAudio.new()
	menu_audio.name = "MenuAudio"
	add_child(menu_audio)

	_build_scenario_stage()
	_build_menu_ui()
	_build_overlays()
	_build_transition_overlay()

	_apply_settings_to_menu()
	_refresh_save_state()
	_wire_focus_neighbors()
	_layout_responsive()
	resized.connect(_layout_responsive)

	menu_audio.start_menu_music()
	_play_entrance_cascade()


func _unhandled_input(event: InputEvent) -> void:
	if _nav_locked:
		return
	if event.is_action_pressed("ui_cancel"):
		if not _active_modal.is_empty():
			_close_active_modal(true)
			get_viewport().set_input_as_handled()


func _is_static_bg() -> bool:
	var s: SettingsService = _get_settings()
	return s != null and s.static_menu_background


func _is_reduce_motion() -> bool:
	var s: SettingsService = _get_settings()
	return s != null and s.reduce_motion


# =========================================================================
# 1. FUNDO ANIMADO (VÍDEO EM LOOP + FALLBACK) + CORRIDA OVAL 3D EM TEMPO REAL
# =========================================================================
func _build_scenario_stage() -> void:
	var fallback_bg := ColorRect.new()
	fallback_bg.name = "FallbackDarkFill"
	fallback_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback_bg.color = Color(0.10, 0.065, 0.085, 1.0)
	add_child(fallback_bg)

	scenario_stage = Control.new()
	scenario_stage.name = "ScenarioStage"
	scenario_stage.clip_contents = true
	scenario_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scenario_stage)

	# Camada 1: Vídeo em loop contínuo (main_menu_bg.ogv sem áudio) + imagem de fallback + patch limpo do oval
	background_video = BackgroundVideo.new()
	background_video.name = "BackgroundVideo"
	background_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scenario_stage.add_child(background_video)

	# Camada 2: SubViewport 3D transparente com câmera fixa calibrada + 2 carros 3D reais na pista oval
	race_viewport_container = SubViewportContainer.new()
	race_viewport_container.name = "DemoRaceViewportContainer"
	race_viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	race_viewport_container.stretch = true
	race_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scenario_stage.add_child(race_viewport_container)

	race_subviewport = SubViewport.new()
	race_subviewport.name = "DemoRaceSubViewport"
	race_subviewport.size = Vector2i(1280, 720)
	race_subviewport.transparent_bg = true
	race_subviewport.own_world_3d = true
	race_subviewport.msaa_3d = Viewport.MSAA_4X
	race_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	race_viewport_container.add_child(race_subviewport)

	miniature_race = MiniatureRaceController.new()
	miniature_race.name = "MiniatureRaceController"
	race_subviewport.add_child(miniature_race)

	# Camada 3: Oclusores de primeiro plano (pórtico quadriculado, placa >>>, cerca frontal, braço do treinador)
	occluders_rect = TextureRect.new()
	occluders_rect.name = "TrackOccluders"
	occluders_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	occluders_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	occluders_rect.stretch_mode = TextureRect.STRETCH_SCALE
	occluders_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(TEX_OCCLUDERS):
		occluders_rect.texture = load(TEX_OCCLUDERS) as Texture2D
	scenario_stage.add_child(occluders_rect)

	# Camada 4: Poeira dourada suave na luz do café
	dust_motes = MenuDustMotes.new()
	dust_motes.name = "CafeDustMotes"
	dust_motes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scenario_stage.add_child(dust_motes)


# =========================================================================
# 2. PAINEL DE MENU PIXEL ART (LADO ESQUERDO, LOGO ORIGINAL + 5 BOTÕES)
# =========================================================================
func _build_menu_ui() -> void:
	menu_canvas = CanvasLayer.new()
	menu_canvas.name = "MenuCanvas"
	menu_canvas.layer = 10
	add_child(menu_canvas)

	var canvas_root := Control.new()
	canvas_root.name = "CanvasRoot"
	canvas_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas_root.theme = StreetRivalsTheme.create_theme()
	menu_canvas.add_child(canvas_root)

	menu_panel = Control.new()
	menu_panel.name = "MenuPanel"
	menu_panel.anchor_left = 0.0
	menu_panel.anchor_top = 0.0
	menu_panel.anchor_bottom = 1.0
	menu_panel.offset_left = 0.0
	menu_panel.offset_top = 0.0
	menu_panel.offset_bottom = 0.0
	menu_panel.offset_right = 380.0
	canvas_root.add_child(menu_panel)

	var sidebar_bg := MenuSidebarBackdrop.new()
	sidebar_bg.name = "SidebarBackdrop"
	sidebar_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_panel.add_child(sidebar_bg)

	if ResourceLoader.exists(TEX_INK_SLASH):
		var slash_top := TextureRect.new()
		slash_top.name = "InkSlashTop"
		slash_top.texture = load(TEX_INK_SLASH) as Texture2D
		slash_top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		slash_top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		slash_top.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		slash_top.position = Vector2(-24.0, 2.0)
		slash_top.size = Vector2(210.0, 62.0)
		slash_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_panel.add_child(slash_top)

	if ResourceLoader.exists(TEX_CHECKER_TOP):
		var ctop := TextureRect.new()
		ctop.name = "CheckerCornerTop"
		ctop.texture = load(TEX_CHECKER_TOP) as Texture2D
		ctop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ctop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ctop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		ctop.position = Vector2(-18.0, -8.0)
		ctop.size = Vector2(146.0, 68.0)
		ctop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_panel.add_child(ctop)

	if ResourceLoader.exists(TEX_CHECKER_BOT):
		var cbot := TextureRect.new()
		cbot.name = "CheckerCornerBottom"
		cbot.texture = load(TEX_CHECKER_BOT) as Texture2D
		cbot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		cbot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cbot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		cbot.anchor_left = 1.0
		cbot.anchor_right = 1.0
		cbot.anchor_top = 1.0
		cbot.anchor_bottom = 1.0
		cbot.offset_left = -168.0
		cbot.offset_right = -10.0
		cbot.offset_top = -76.0
		cbot.offset_bottom = -6.0
		cbot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_panel.add_child(cbot)

	var content_margin := MarginContainer.new()
	content_margin.name = "MenuContentMargin"
	content_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Margem esquerda de 44 px acomoda a pequena bandeirinha quadriculada (HoverFlag) sem deslocar nenhum botão!
	content_margin.add_theme_constant_override("margin_left", 44)
	content_margin.add_theme_constant_override("margin_right", 32)
	content_margin.add_theme_constant_override("margin_top", 26)
	content_margin.add_theme_constant_override("margin_bottom", 76)
	menu_panel.add_child(content_margin)

	var main_col := VBoxContainer.new()
	main_col.name = "MainColumn"
	main_col.add_theme_constant_override("separation", 14)
	content_margin.add_child(main_col)

	var logo_frame := NinePatchRect.new()
	logo_frame.name = "LogoFrame"
	logo_frame.custom_minimum_size = Vector2(280.0, 166.0)
	logo_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo_frame.patch_margin_left = 22
	logo_frame.patch_margin_right = 22
	logo_frame.patch_margin_top = 22
	logo_frame.patch_margin_bottom = 22
	logo_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(TEX_LOGO_FRAME):
		logo_frame.texture = load(TEX_LOGO_FRAME) as Texture2D
	main_col.add_child(logo_frame)

	var logo_pad := MarginContainer.new()
	logo_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logo_pad.add_theme_constant_override("margin_left", 10)
	logo_pad.add_theme_constant_override("margin_right", 10)
	logo_pad.add_theme_constant_override("margin_top", 8)
	logo_pad.add_theme_constant_override("margin_bottom", 8)
	logo_frame.add_child(logo_pad)

	logo_rect = TextureRect.new()
	logo_rect.name = "OfficialLogo"
	logo_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(TEX_LOGO_OFFICIAL):
		logo_rect.texture = load(TEX_LOGO_OFFICIAL) as Texture2D
	logo_pad.add_child(logo_rect)

	buttons_vbox = VBoxContainer.new()
	buttons_vbox.name = "ButtonsVBox"
	buttons_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buttons_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_vbox.add_theme_constant_override("separation", 12)
	main_col.add_child(buttons_vbox)

	btn_continue = _make_main_button("BtnContinue", "CONTINUAR", 22, _on_continue_pressed)
	btn_new_game = _make_main_button("BtnNewGame", "NOVO JOGO", 22, _on_new_game_pressed)
	btn_settings = _make_main_button("BtnSettings", "CONFIGURAÇÕES", 19, _on_settings_pressed)
	btn_credits = _make_main_button("BtnCredits", "CRÉDITOS", 22, _on_credits_pressed)
	btn_quit = _make_main_button("BtnQuit", "SAIR", 22, _on_quit_pressed)

	main_buttons = [btn_continue, btn_new_game, btn_settings, btn_credits, btn_quit]

	lbl_save_info = Label.new()
	lbl_save_info.name = "SaveInfoLabel"
	lbl_save_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_save_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_save_info.add_theme_font_size_override("font_size", 12)
	lbl_save_info.add_theme_color_override("font_color", COL_MUTED)
	lbl_save_info.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl_save_info.add_theme_constant_override("shadow_offset_y", 1)
	main_col.add_child(lbl_save_info)


func _make_main_button(node_name: String, label_text: String, font_sz: int, handler: Callable) -> RivalsButton:
	var btn := RivalsButton.new()
	btn.name = node_name
	btn.button_label = label_text
	btn.label_font_size = font_sz
	btn.menu_audio = menu_audio
	btn.show_exterior_hover_flag = true
	btn.custom_minimum_size = Vector2(256.0, 56.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.hovered_changed.connect(_on_main_button_hovered_changed)
	btn.activated.connect(func(_b: RivalsButton) -> void:
		_last_focused_main_btn = btn
		handler.call()
	)
	buttons_vbox.add_child(btn)
	return btn


func _on_main_button_hovered_changed(source: RivalsButton, is_active: bool) -> void:
	if not is_active:
		return
	# Garante que APENAS UM botão apresente a bandeirinha de hover/foco por vez!
	for b: RivalsButton in main_buttons:
		if b != source:
			b.force_clear_hover_indicator()


# =========================================================================
# 3. OVERLAYS: CONFIGURAÇÕES COMPLETAS, CRÉDITOS, CONFIRMAÇÕES E LOADING REAL
# =========================================================================
func _build_overlays() -> void:
	var canvas_root: Control = menu_canvas.get_node("CanvasRoot") as Control
	options_overlay = _build_options_overlay()
	canvas_root.add_child(options_overlay)

	credits_overlay = _build_credits_overlay()
	canvas_root.add_child(credits_overlay)

	confirm_overlay = _build_confirm_overlay()
	canvas_root.add_child(confirm_overlay)
	_confirm_no_btn.focus_neighbor_right = _confirm_yes_btn.get_path()
	_confirm_yes_btn.focus_neighbor_left = _confirm_no_btn.get_path()

	loading_overlay = MenuLoadingOverlay.new()
	loading_overlay.name = "LoadingOverlay"
	canvas_root.add_child(loading_overlay)


func _build_transition_overlay() -> void:
	transition_overlay = MenuTransitionOverlay.new()
	transition_overlay.name = "ScreenTransition"
	add_child(transition_overlay)


func _create_modal_shell(modal_name: String, panel_size: Vector2) -> Dictionary:
	var backdrop := ColorRect.new()
	backdrop.name = modal_name
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.015, 0.02, 0.035, 0.76)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.visible = false

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var frame := NinePatchRect.new()
	frame.custom_minimum_size = panel_size
	frame.patch_margin_left = 28
	frame.patch_margin_right = 28
	frame.patch_margin_top = 28
	frame.patch_margin_bottom = 28
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(TEX_MODAL_FRAME):
		frame.texture = load(TEX_MODAL_FRAME) as Texture2D
	center.add_child(frame)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	frame.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	return {"root": backdrop, "vbox": vbox, "frame": frame}


func _make_pixel_header(title_text: String, font_sz: int = 22) -> Label:
	var lbl := Label.new()
	lbl.text = title_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	StreetRivalsTheme.apply_title_style(lbl, font_sz + 5, COL_GOLD)
	return lbl


func _make_section_label(text_val: String) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_override("font", StreetRivalsTheme.get_font())
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", StreetRivalsTheme.RED_LT)
	return lbl


func _build_options_overlay() -> Control:
	var shell: Dictionary = _create_modal_shell("OptionsOverlay", Vector2(650.0, 590.0))
	var root: Control = shell["root"] as Control
	var vbox: VBoxContainer = shell["vbox"] as VBoxContainer
	vbox.add_child(_make_pixel_header("CONFIGURAÇÕES", 22))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var s: SettingsService = _get_settings()
	if s == null:
		s = SettingsService.new()

	# --- ÁUDIO ---
	list.add_child(_make_section_label("ÁUDIO"))
	_add_setting_slider(list, "master_volume", "Volume Geral", s.master_volume, 0.0, 1.0, 0.05, func(v: float) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.master_volume = v
			_game_state().call("save_settings")
	)
	_add_setting_slider(list, "music_volume", "Volume Música", s.music_volume, 0.0, 1.0, 0.05, func(v: float) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.music_volume = v
			_game_state().call("save_settings")
	)
	_add_setting_slider(list, "sfx_volume", "Volume Efeitos (SFX)", s.sfx_volume, 0.0, 1.0, 0.05, func(v: float) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.sfx_volume = v
			_game_state().call("save_settings")
	)
	_add_setting_slider(list, "ui_volume", "Volume Interface (UI)", s.ui_volume, 0.0, 1.0, 0.05, func(v: float) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.ui_volume = v
			_game_state().call("save_settings")
	)
	_add_setting_slider(list, "ambient_volume", "Volume Ambiente", s.ambient_volume, 0.0, 1.0, 0.05, func(v: float) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.ambient_volume = v
			_game_state().call("save_settings")
	)
	_add_setting_toggle(list, "muted", "Silenciar Áudio (Mute)", s.muted, func(on: bool) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.muted = on
			_game_state().call("save_settings")
	)

	list.add_child(HSeparator.new())

	# --- VÍDEO ---
	list.add_child(_make_section_label("VÍDEO E EXIBIÇÃO"))
	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 12)
	list.add_child(res_row)
	var res_lbl := Label.new()
	res_lbl.text = "Resolução"
	res_lbl.custom_minimum_size = Vector2(215.0, 24.0)
	res_lbl.add_theme_font_size_override("font_size", 15)
	res_lbl.add_theme_color_override("font_color", COL_CREAM)
	res_row.add_child(res_lbl)
	_opt_resolution = OptionButton.new()
	_opt_resolution.name = "Option_resolution"
	_opt_resolution.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for r: Vector2i in SettingsService.SUPPORTED_RESOLUTIONS:
		_opt_resolution.add_item("%d × %d" % [r.x, r.y])
	_opt_resolution.selected = clampi(s.resolution_index, 0, SettingsService.SUPPORTED_RESOLUTIONS.size() - 1)
	_opt_resolution.item_selected.connect(func(idx: int) -> void:
		menu_audio.play_hover()
		var st: SettingsService = _get_settings()
		if st != null:
			st.resolution_index = idx
			_game_state().call("save_settings")
	)
	res_row.add_child(_opt_resolution)

	var wm_row := HBoxContainer.new()
	wm_row.add_theme_constant_override("separation", 12)
	list.add_child(wm_row)
	var wm_lbl := Label.new()
	wm_lbl.text = "Modo de Janela"
	wm_lbl.custom_minimum_size = Vector2(215.0, 24.0)
	wm_lbl.add_theme_font_size_override("font_size", 15)
	wm_lbl.add_theme_color_override("font_color", COL_CREAM)
	wm_row.add_child(wm_lbl)
	_opt_window_mode = OptionButton.new()
	_opt_window_mode.name = "Option_window_mode"
	_opt_window_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opt_window_mode.add_item("Janela")
	_opt_window_mode.add_item("Tela Cheia")
	_opt_window_mode.add_item("Sem Bordas")
	_opt_window_mode.selected = clampi(s.window_mode, 0, 2)
	_opt_window_mode.item_selected.connect(func(idx: int) -> void:
		menu_audio.play_hover()
		var st: SettingsService = _get_settings()
		if st != null:
			st.window_mode = idx
			st.fullscreen = (idx != SettingsService.WindowDisplayMode.WINDOWED)
			_game_state().call("save_settings")
	)
	wm_row.add_child(_opt_window_mode)

	_add_setting_toggle(list, "static_menu_background", "Fundo Estático do Menu (fallback sem vídeo)", s.static_menu_background, func(on: bool) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.static_menu_background = on
			_game_state().call("save_settings")
		_apply_settings_to_menu()
	)
	_add_setting_toggle(list, "reduce_motion", "Reduzir Movimento (acessibilidade)", s.reduce_motion, func(on: bool) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.reduce_motion = on
			_game_state().call("save_settings")
		_apply_settings_to_menu()
	)

	list.add_child(HSeparator.new())

	# --- CONTROLES ---
	list.add_child(_make_section_label("CONTROLES E JOGABILIDADE"))
	_add_setting_slider(list, "mouse_sensitivity", "Sensibilidade Mouse", s.mouse_sensitivity, 0.3, 2.5, 0.05, func(v: float) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.mouse_sensitivity = v
			_game_state().call("save_settings")
	)
	_add_setting_toggle(list, "auto_skip_animations", "Pular animações de pacotes/scanner", s.auto_skip_animations, func(on: bool) -> void:
		var st: SettingsService = _get_settings()
		if st != null:
			st.auto_skip_animations = on
			_game_state().call("save_settings")
	)

	var controls_hint := Label.new()
	controls_hint.text = "Menu: Mouse · Setas / W-S · Enter / Espaço / A (controle) · Esc / B (voltar)\nCidade: WASD · Shift Correr · E Interagir · P Celular · M Mapa · Tab Mochila"
	controls_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_hint.add_theme_font_size_override("font_size", 12)
	controls_hint.add_theme_color_override("font_color", COL_MUTED)
	list.add_child(controls_hint)

	var btn_close := RivalsButton.new()
	btn_close.name = "BtnOptionsClose"
	btn_close.button_label = "VOLTAR"
	btn_close.label_font_size = 20
	btn_close.menu_audio = menu_audio
	btn_close.show_exterior_hover_flag = false
	btn_close.custom_minimum_size = Vector2(220.0, 50.0)
	btn_close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_close.activated.connect(func(_b: RivalsButton) -> void:
		btn_close.reset_confirmed_state()
		_close_active_modal(true)
	)
	vbox.add_child(btn_close)
	root.set_meta("default_focus", btn_close)
	return root


func _add_setting_slider(
	parent: VBoxContainer,
	key: String,
	title: String,
	initial: float,
	min_v: float,
	max_v: float,
	step_v: float,
	cb: Callable
) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = title
	lbl.custom_minimum_size = Vector2(215.0, 24.0)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", COL_CREAM)
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.name = "Slider_" + key
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = initial
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sl)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(54.0, 24.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 14)
	val_lbl.add_theme_color_override("font_color", COL_GOLD)
	val_lbl.text = ("%d%%" % int(round(initial * 100.0))) if max_v <= 1.0 else ("%.2fx" % initial)
	row.add_child(val_lbl)

	sl.value_changed.connect(func(v: float) -> void:
		val_lbl.text = ("%d%%" % int(round(v * 100.0))) if max_v <= 1.0 else ("%.2fx" % v)
		cb.call(v)
	)
	_opt_sliders[key] = sl


func _add_setting_toggle(parent: VBoxContainer, key: String, title: String, initial: bool, cb: Callable) -> void:
	var chk := CheckButton.new()
	chk.name = "Toggle_" + key
	chk.text = title
	chk.button_pressed = initial
	chk.add_theme_font_size_override("font_size", 15)
	chk.add_theme_color_override("font_color", COL_CREAM)
	chk.add_theme_color_override("font_hover_color", COL_GOLD)
	chk.add_theme_color_override("font_pressed_color", COL_GOLD)
	chk.toggled.connect(func(on: bool) -> void:
		menu_audio.play_hover()
		cb.call(on)
	)
	parent.add_child(chk)
	_opt_checks[key] = chk


func _build_credits_overlay() -> Control:
	var shell: Dictionary = _create_modal_shell("CreditsOverlay", Vector2(610.0, 480.0))
	var root: Control = shell["root"] as Control
	var vbox: VBoxContainer = shell["vbox"] as VBoxContainer
	vbox.add_child(_make_pixel_header("CRÉDITOS", 22))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var body := Label.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", COL_CREAM)
	body.text = (
		"PACK SHIFT RIVALS — V1 Single-Player Offline (PC)\n"
		+ "Desenvolvido em Godot Engine 4.7.2 (GDScript tipado) + Blender 5.3.\n\n"
		+ "DIREÇÃO, CONCEITO E IDENTIDADE VISUAL\n"
		+ "• Criador de Pack Shift Rivals — Coleção de miniaturas, Rivals Café, Logo Oficial e Direção de Arte.\n\n"
		+ "CONTEÚDO ORIGINAL DO PROJETO\n"
		+ "• %d miniaturas originais (classes C, B, A e S), Cidade V3, Casa Principal, Rivals Café,\n" % ContentCatalog.CAR_PATHS.size()
		+ "  HUD Street Rivals, Menu Principal definitivo e Trilha/SFX originais.\n\n"
		+ "ASSETS DE TERCEIROS COM LICENÇA VERIFICADA (docs/ASSET_LICENSES.md)\n"
		+ "• Jeremy Tribby (Google Fonts) — Família tipográfica Barlow & Barlow Condensed (SIL OFL 1.1)\n"
		+ "• Kenney (kenney.nl) — Starter Kit Racing, City Kit Roads, Nature Kit & Furniture Kit (CC0 1.0)\n"
		+ "• Landeplage — Skid audio no Kenney Starter Kit Racing (CC0 1.0)\n"
		+ "• Kay Lousberg (KayKit) — Character Animations 1.1 (CC0 1.0)\n"
		+ "• Quaternius — Downtown City MegaKit & Ultimate Stylized Nature Pack (CC0 1.0)\n"
		+ "• CreativeTrio — Trash Bin / Poly Pizza (CC0 1.0)\n"
		+ "• Jens Kull — Trash Bag Grey / Poly Pizza (CC-BY 4.0 — atribuição preservada)\n"
	)
	scroll.add_child(body)

	var btn_close := RivalsButton.new()
	btn_close.name = "BtnCreditsClose"
	btn_close.button_label = "VOLTAR"
	btn_close.label_font_size = 20
	btn_close.menu_audio = menu_audio
	btn_close.show_exterior_hover_flag = false
	btn_close.custom_minimum_size = Vector2(220.0, 50.0)
	btn_close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_close.activated.connect(func(_b: RivalsButton) -> void:
		btn_close.reset_confirmed_state()
		_close_active_modal(true)
	)
	vbox.add_child(btn_close)
	root.set_meta("default_focus", btn_close)
	return root


func _build_confirm_overlay() -> Control:
	var shell: Dictionary = _create_modal_shell("ConfirmOverlay", Vector2(540.0, 270.0))
	var root: Control = shell["root"] as Control
	var vbox: VBoxContainer = shell["vbox"] as VBoxContainer
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)

	_confirm_title = _make_pixel_header("CONFIRMAR", 22)
	vbox.add_child(_confirm_title)

	_confirm_body = Label.new()
	_confirm_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body.add_theme_font_size_override("font_size", 16)
	_confirm_body.add_theme_color_override("font_color", COL_CREAM)
	vbox.add_child(_confirm_body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	vbox.add_child(row)

	_confirm_no_btn = RivalsButton.new()
	_confirm_no_btn.name = "BtnConfirmNo"
	_confirm_no_btn.button_label = "CANCELAR"
	_confirm_no_btn.label_font_size = 18
	_confirm_no_btn.menu_audio = menu_audio
	_confirm_no_btn.show_exterior_hover_flag = false
	_confirm_no_btn.custom_minimum_size = Vector2(200.0, 50.0)
	_confirm_no_btn.activated.connect(func(_b: RivalsButton) -> void:
		_confirm_no_btn.reset_confirmed_state()
		_close_active_modal(true)
	)
	row.add_child(_confirm_no_btn)

	_confirm_yes_btn = RivalsButton.new()
	_confirm_yes_btn.name = "BtnConfirmYes"
	_confirm_yes_btn.button_label = "CONFIRMAR"
	_confirm_yes_btn.label_font_size = 18
	_confirm_yes_btn.menu_audio = menu_audio
	_confirm_yes_btn.show_exterior_hover_flag = false
	_confirm_yes_btn.custom_minimum_size = Vector2(200.0, 50.0)
	_confirm_yes_btn.activated.connect(func(_b: RivalsButton) -> void:
		var act: Callable = _confirm_action
		_confirm_yes_btn.reset_confirmed_state()
		_close_active_modal(false)
		if act.is_valid():
			act.call()
	)
	row.add_child(_confirm_yes_btn)

	_confirm_no_btn.hovered_changed.connect(func(_b: RivalsButton, on: bool) -> void:
		if on: _confirm_yes_btn.force_clear_hover_indicator()
	)
	_confirm_yes_btn.hovered_changed.connect(func(_b: RivalsButton, on: bool) -> void:
		if on: _confirm_no_btn.force_clear_hover_indicator()
	)

	root.set_meta("default_focus", _confirm_no_btn)
	return root


# =========================================================================
# 4. RESPONSIVIDADE (720p / 1080p / 1440p / 4K / ULTRAWIDE), SAVE E AÇÕES
# =========================================================================
func _layout_responsive() -> void:
	var vp: Vector2 = size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return

	# Mantém proporção exata 16:9 sem deformação, sem corte vertical em ultrawide e sem barras pretas!
	var stage_w: float = vp.y * ART_ASPECT
	var stage_h: float = vp.y
	scenario_stage.size = Vector2(stage_w, stage_h)
	scenario_stage.position = Vector2(vp.x - stage_w, 0.0)

	var base_sidebar_w: float = stage_w * 0.295
	var extra_left: float = maxf(0.0, vp.x - stage_w)
	var sidebar_w: float = clampf(base_sidebar_w + extra_left, 310.0, vp.x * 0.44)
	menu_panel.offset_right = sidebar_w

	var content_max_w: float = clampf(base_sidebar_w - 82.0, 228.0, 340.0)
	var content_margin: MarginContainer = menu_panel.find_child("MenuContentMargin", true, false) as MarginContainer
	if content_margin != null:
		var left_pad: int = maxi(52, int((sidebar_w - content_max_w) * 0.56))
		var right_pad: int = maxi(26, int(sidebar_w - content_max_w - float(left_pad)))
		content_margin.add_theme_constant_override("margin_left", left_pad)
		content_margin.add_theme_constant_override("margin_right", right_pad)

	var h_scale: float = clampf(vp.y / 720.0, 0.78, 1.45)
	var btn_h: float = round(clampf(54.0 * h_scale, 44.0, 68.0))
	for btn: RivalsButton in main_buttons:
		btn.custom_minimum_size = Vector2(content_max_w, btn_h)
	var logo_frame: NinePatchRect = menu_panel.find_child("LogoFrame", true, false) as NinePatchRect
	if logo_frame != null:
		logo_frame.custom_minimum_size = Vector2(content_max_w, round(clampf(164.0 * h_scale, 132.0, 214.0)))


func _apply_settings_to_menu() -> void:
	var static_bg: bool = _is_static_bg()
	var red_motion: bool = _is_reduce_motion()

	if background_video != null:
		background_video.set_static_mode(static_bg)
	if miniature_race != null:
		miniature_race.set_static_mode(static_bg)
	if race_subviewport != null:
		race_subviewport.render_target_update_mode = SubViewport.UPDATE_ONCE if static_bg else SubViewport.UPDATE_ALWAYS
	if dust_motes != null:
		dust_motes.active = not (static_bg or red_motion)
		dust_motes.visible = not static_bg

	for btn: RivalsButton in main_buttons:
		btn.set_reduce_motion(red_motion)
	for modal_btn: Node in [
		options_overlay.find_child("BtnOptionsClose", true, false),
		credits_overlay.find_child("BtnCreditsClose", true, false),
		_confirm_no_btn,
		_confirm_yes_btn,
	]:
		if modal_btn is RivalsButton:
			(modal_btn as RivalsButton).set_reduce_motion(red_motion)


func _refresh_save_state() -> void:
	_save_is_valid = false
	var summary: String = "Nenhum save local. Inicie um Novo Jogo!"
	var gs: Node = _game_state()
	if gs != null and bool(gs.call("has_saved_game")):
		var cat: ContentCatalog = gs.get("catalog") as ContentCatalog
		var preview: Dictionary = SaveService.load_profile(cat)
		if bool(preview.get("ok", false)) and preview.get("profile", null) != null:
			_save_is_valid = true
			var prof: PlayerProfile = preview["profile"] as PlayerProfile
			summary = "Save: %d moedas · %d/%d carrinhos · %d vitórias" % [
				prof.coins,
				prof.owned_cars.size(),
				cat.cars_list.size() if cat != null else 12,
				prof.races_won,
			]
		else:
			summary = "Save inválido ou corrompido. Inicie um Novo Jogo."

	btn_continue.set_button_disabled(not _save_is_valid)
	lbl_save_info.text = summary


func _wire_focus_neighbors() -> void:
	var enabled: Array[RivalsButton] = []
	for b: RivalsButton in main_buttons:
		if not b.disabled:
			enabled.append(b)
	var count: int = enabled.size()
	for i: int in range(count):
		var curr: RivalsButton = enabled[i]
		var prev: RivalsButton = enabled[(i - 1 + count) % count]
		var next: RivalsButton = enabled[(i + 1) % count]
		curr.focus_neighbor_top = prev.get_path()
		curr.focus_neighbor_bottom = next.get_path()
		curr.focus_previous = prev.get_path()
		curr.focus_next = next.get_path()

	if count > 0:
		_last_focused_main_btn = enabled[0]
		enabled[0].grab_focus()


func _play_entrance_cascade() -> void:
	for tw: Tween in _entrance_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_entrance_tweens.clear()

	if _is_reduce_motion():
		for b: RivalsButton in main_buttons:
			b.modulate.a = 1.0
		return

	for i: int in range(main_buttons.size()):
		var b: RivalsButton = main_buttons[i]
		b.modulate.a = 0.0
		var tw: Tween = create_tween()
		tw.tween_interval(float(i) * 0.05)
		tw.tween_property(b, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_entrance_tweens.append(tw)


func _reset_all_main_button_confirms() -> void:
	for b: RivalsButton in main_buttons:
		b.reset_confirmed_state()


func _open_modal(modal_id: String, overlay: Control) -> void:
	_close_active_modal(false)
	_active_modal = modal_id
	overlay.visible = true
	var def_focus: Control = overlay.get_meta("default_focus", null) as Control
	if def_focus != null:
		def_focus.grab_focus()


func _close_active_modal(play_back_sound: bool) -> void:
	if _active_modal.is_empty():
		return
	if play_back_sound and menu_audio != null:
		menu_audio.play_back()
	_active_modal = ""
	options_overlay.visible = false
	credits_overlay.visible = false
	confirm_overlay.visible = false
	_reset_all_main_button_confirms()
	if _last_focused_main_btn != null and not _last_focused_main_btn.disabled:
		_last_focused_main_btn.grab_focus()
	else:
		_wire_focus_neighbors()


func _show_confirm(title: String, body: String, yes_label: String, on_confirm: Callable) -> void:
	_confirm_title.text = title
	_confirm_body.text = body
	_confirm_yes_btn.button_label = yes_label
	_confirm_action = on_confirm
	_open_modal("confirm", confirm_overlay)


func _on_continue_pressed() -> void:
	if _nav_locked or not _save_is_valid:
		menu_audio.play_error()
		btn_continue.reset_confirmed_state()
		return
	_start_scene_navigation(false)


func _on_new_game_pressed() -> void:
	if _nav_locked:
		return
	if _save_is_valid:
		_show_confirm(
			"NOVO JOGO",
			"Já existe um save local. Deseja sobrescrever o progresso atual e começar uma nova coleção?",
			"SOBRESCREVER",
			func() -> void: _start_scene_navigation(true)
		)
	else:
		_start_scene_navigation(true)


func _on_settings_pressed() -> void:
	if _nav_locked:
		return
	_sync_options_controls()
	_open_modal("options", options_overlay)


func _on_credits_pressed() -> void:
	if _nav_locked:
		return
	_open_modal("credits", credits_overlay)


func _on_quit_pressed() -> void:
	if _nav_locked:
		return
	_show_confirm(
		"SAIR DO JOGO",
		"Deseja encerrar Pack Shift Rivals e voltar para a área de trabalho?",
		"SAIR",
		func() -> void: get_tree().quit()
	)


func _sync_options_controls() -> void:
	var s: SettingsService = _get_settings()
	if s == null:
		return
	(_opt_sliders["master_volume"] as HSlider).set_value_no_signal(s.master_volume)
	(_opt_sliders["music_volume"] as HSlider).set_value_no_signal(s.music_volume)
	(_opt_sliders["sfx_volume"] as HSlider).set_value_no_signal(s.sfx_volume)
	(_opt_sliders["ui_volume"] as HSlider).set_value_no_signal(s.ui_volume)
	(_opt_sliders["ambient_volume"] as HSlider).set_value_no_signal(s.ambient_volume)
	(_opt_sliders["mouse_sensitivity"] as HSlider).set_value_no_signal(s.mouse_sensitivity)
	(_opt_checks["muted"] as CheckButton).set_pressed_no_signal(s.muted)
	(_opt_checks["static_menu_background"] as CheckButton).set_pressed_no_signal(s.static_menu_background)
	(_opt_checks["reduce_motion"] as CheckButton).set_pressed_no_signal(s.reduce_motion)
	(_opt_checks["auto_skip_animations"] as CheckButton).set_pressed_no_signal(s.auto_skip_animations)
	if _opt_resolution != null:
		_opt_resolution.select(clampi(s.resolution_index, 0, SettingsService.SUPPORTED_RESOLUTIONS.size() - 1))
	if _opt_window_mode != null:
		_opt_window_mode.select(clampi(s.window_mode, 0, 2))


func _start_scene_navigation(is_new_game: bool) -> void:
	if _nav_locked:
		return
	_nav_locked = true
	var red_motion: bool = _is_reduce_motion()

	# Transição temática com faixa quadriculada esquerda -> direita EXCLUSIVA após confirmação!
	transition_overlay.play_cover(func() -> void:
		var gs: Node = _game_state()
		if gs != null:
			if is_new_game:
				gs.call("prepare_new_game_state")
			else:
				if not bool(gs.call("prepare_continue_state")):
					_nav_locked = false
					_reset_all_main_button_confirms()
					transition_overlay.reveal_and_release(red_motion)
					_refresh_save_state()
					_wire_focus_neighbors()
					return

		var target_scene: String = str(gs.get("SCENE_CITY_HUB")) if gs != null else "res://scenes/city/city_hub_v3.tscn"
		if target_scene.is_empty():
			target_scene = "res://scenes/city/city_hub_v3.tscn"
		loading_overlay.start_async_load(target_scene, red_motion, func() -> void:
			_nav_locked = false
			_reset_all_main_button_confirms()
			_refresh_save_state()
			_wire_focus_neighbors()
		)
		transition_overlay.reveal_and_release(red_motion)
	, red_motion, 0.45)


func is_navigation_locked() -> bool:
	return _nav_locked


func get_active_modal() -> String:
	return _active_modal


func has_valid_save() -> bool:
	return _save_is_valid
