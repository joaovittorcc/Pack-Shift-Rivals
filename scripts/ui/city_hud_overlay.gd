class_name CityHudOverlay
extends Control

## HUD de Exploração Retrô Moderna + Celular (Home & 7 Apps) + Mochila [Tab] + Mapa [M].
## Gerencia todos os overlays por máquina de estado única (impede sobreposição entre
## Celular, Mapa, Mochila e modais de loja/scanner/corrida).

signal overlay_state_changed(is_blocking: bool)
signal travel_requested(pos: Vector3, yaw: float, label: String)
signal inspect_car_3d_requested(car: CarData)
signal sell_duplicate_car_requested(car_id: String)

enum OverlayState {
	NONE,
	PHONE,
	BACKPACK,
	MAP,
}

var city_hub: Node3D
var sky_controller: DayNightSkyController

var _state: OverlayState = OverlayState.NONE
var _phone_page: String = "home"
var _agenda_tab: String = "campeonatos"
var _collection_filter: String = "TODOS"
var _backpack_category: String = "TODOS"
var _backpack_search: String = ""
var _selected_map_poi: Dictionary = {}

# Controle de aviso de objetivo novo ("Novo objetivo — aperte J")
var _last_objective_signature: String = ""
var _seen_objective_signature: String = ""
var _objective_hint_unread: bool = false

const VIGNETTE_SHADER_CODE: String = """
shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.28;
uniform float softness : hint_range(0.1, 1.0) = 0.62;
uniform vec4 tint_color : source_color = vec4(0.06, 0.04, 0.10, 1.0);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.18, 1.0));
	float vig = smoothstep(0.32, 0.32 + softness, dist);
	COLOR = vec4(tint_color.rgb, vig * intensity);
}
"""

# Nós da HUD de exploração
var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial
var _hud_layer: Control
var _bottom_right_anchor: Control
var _minimap: CityMinimapControl
var _lbl_clock: Label
var _objective_hint_panel: PanelContainer
var _lbl_coins_val: Label
var _backpack_shortcut_btn: Button
var _phone_peek_wrap: Control
var _phone_peek_btn: Button
var _phone_peek_base_y: float = 0.0

# Overlay do Celular
var _phone_backdrop: ColorRect
var _phone_container: Control
var _phone_tween: Tween
var _page_tween: Tween
var _lbl_phone_status_clock: Label
var _phone_screen_body: Control
var _home_view: Control
var _subpage_view: Control
var _subpage_icon: TextureRect
var _subpage_title: Label
var _subpage_content: VBoxContainer
var _lbl_agenda_weekday: Label
var _lbl_agenda_day: Label
var _lbl_agenda_month: Label
var _msg_badge_panel: Control
var _lbl_msg_badge: Label

# Overlay da Mochila [Tab]
var _backpack_overlay: Control
var _backpack_panel: PanelContainer
var _backpack_content: VBoxContainer
var _backpack_search_edit: LineEdit
var _backpack_stats_lbl: Label

# Overlay do Mapa Independente [M]
var _map_overlay: Control
var _map_panel: PanelContainer
var _full_map: CityMinimapControl
var _map_poi_list: VBoxContainer
var _map_selected_lbl: Label
var _map_travel_btn: Button

var _refresh_accum: float = 0.0
var _hud_suppressed: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = RetroHudTheme.create_retro_theme()
	RetroHudTheme.apply_custom_cursors()

	_build_vignette()
	_build_exploration_hud()
	_build_phone_overlay()
	_build_backpack_overlay()
	_build_map_overlay()
	_wire_all_buttons_in(_backpack_overlay)
	_wire_all_buttons_in(_map_overlay)
	refresh_all()


func set_sprint_vignette(sprint_01: float) -> void:
	if _vignette_mat != null:
		var base_val: float = 0.28
		var target: float = lerpf(base_val, 0.48, clampf(sprint_01, 0.0, 1.0))
		_vignette_mat.set_shader_parameter("intensity", target)


func _build_vignette() -> void:
	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "ScreenVignette"
	_vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	if DisplayServer.get_name() != "headless":
		var sh := Shader.new()
		sh.code = VIGNETTE_SHADER_CODE
		_vignette_mat = ShaderMaterial.new()
		_vignette_mat.shader = sh
		_vignette_mat.set_shader_parameter("intensity", 0.28)
		_vignette_rect.material = _vignette_mat
	add_child(_vignette_rect)


func _input(event: InputEvent) -> void:
	if _state == OverlayState.BACKPACK and _backpack_search_edit != null and _backpack_search_edit.has_focus():
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			if (event as InputEventKey).keycode == KEY_ESCAPE:
				_backpack_search_edit.release_focus()
				close_overlay()
				get_viewport().set_input_as_handled()


func configure_city_data(manifest: Dictionary, gps_destinations: Array[Dictionary], sky: DayNightSkyController) -> void:
	sky_controller = sky
	if _minimap != null:
		_minimap.configure_from_manifest(manifest, gps_destinations)
	if _full_map != null:
		_full_map.configure_from_manifest(manifest, gps_destinations)
	_rebuild_map_poi_list()
	refresh_all()


func set_hud_suppressed(suppressed: bool) -> void:
	_hud_suppressed = suppressed
	if _hud_layer != null:
		_hud_layer.visible = not suppressed


func get_overlay_state() -> OverlayState:
	return _state


func is_overlay_open() -> bool:
	return _state != OverlayState.NONE


func get_current_phone_page() -> String:
	return _phone_page


func is_objective_hint_visible() -> bool:
	return _objective_hint_panel != null and _objective_hint_panel.visible


func is_message_badge_visible() -> bool:
	return _msg_badge_panel != null and _msg_badge_panel.visible


func update_player_state(world_pos: Vector3, yaw_rad: float, delta: float) -> void:
	if _minimap != null:
		_minimap.update_player(world_pos, yaw_rad)
	if _full_map != null and _state == OverlayState.MAP:
		_full_map.update_player(world_pos, yaw_rad)

	_refresh_accum += delta
	if _refresh_accum >= 0.25:
		_refresh_accum = 0.0
		_refresh_clock_and_date()


# --- Controle Único de Overlays (Celular / Mochila / Mapa) ---

func open_phone(target_page: String = "home") -> void:
	if _state == OverlayState.PHONE and _phone_page == target_page:
		close_overlay()
		return
	var was_phone: bool = (_state == OverlayState.PHONE)
	_hide_other_overlays(OverlayState.PHONE)
	_state = OverlayState.PHONE
	_phone_backdrop.visible = true
	_phone_container.visible = true
	if _bottom_right_anchor != null:
		_bottom_right_anchor.visible = false
	_navigate_phone(target_page)
	if not was_phone:
		_animate_phone_enter()
	_play_click()
	overlay_state_changed.emit(true)


func open_missions_direct() -> void:
	## Atalho [J]: abre o celular diretamente na página Missões e limpa o aviso da HUD.
	_mark_current_objectives_seen()
	if _state == OverlayState.PHONE and _phone_page == "missoes":
		close_overlay()
		return
	open_phone("missoes")


func toggle_backpack() -> void:
	## Atalho [Tab]: abre/fecha a Mochila ilimitada.
	if _state == OverlayState.BACKPACK:
		close_overlay()
		return
	_hide_other_overlays(OverlayState.BACKPACK)
	_state = OverlayState.BACKPACK
	if _bottom_right_anchor != null:
		_bottom_right_anchor.visible = false
	_backpack_overlay.visible = true
	_rebuild_backpack_view()
	_animate_panel_pop(_backpack_panel)
	_play_click()
	overlay_state_changed.emit(true)


func toggle_map(focus_poi_name: String = "") -> void:
	## Atalho [M] (ou [G]): abre/fecha o Mapa ampliado independente do celular.
	if _state == OverlayState.MAP and focus_poi_name.is_empty():
		close_overlay()
		return
	_hide_other_overlays(OverlayState.MAP)
	_state = OverlayState.MAP
	if _bottom_right_anchor != null:
		_bottom_right_anchor.visible = false
	_map_overlay.visible = true
	_animate_panel_pop(_map_panel)
	if _full_map != null:
		_full_map.reset_view()
		if city_hub != null:
			_full_map.update_player(city_hub.get_player_position(), float(city_hub.get("_yaw")))
		if not focus_poi_name.is_empty():
			_select_map_poi_by_name(focus_poi_name)
	_play_click()
	overlay_state_changed.emit(true)


func handle_escape() -> bool:
	## Esc volta 1 nível dentro do celular ou fecha o overlay ativo.
	## Retorna true se consumiu o Esc; false se nenhum overlay estava aberto (libera Pausa).
	if _state == OverlayState.NONE:
		return false
	if _state == OverlayState.PHONE and _phone_page != "home":
		_navigate_phone("home")
		_play_click()
		return true
	close_overlay()
	return true


func close_overlay() -> void:
	if _state == OverlayState.NONE:
		return
	var was_phone: bool = (_state == OverlayState.PHONE)
	_state = OverlayState.NONE
	_backpack_overlay.visible = false
	_map_overlay.visible = false
	_phone_backdrop.visible = false
	if _bottom_right_anchor != null:
		_bottom_right_anchor.visible = true
	if was_phone:
		_animate_phone_exit()
	else:
		_phone_container.visible = false
	refresh_all()
	overlay_state_changed.emit(false)


func _hide_other_overlays(keep: OverlayState) -> void:
	if keep != OverlayState.PHONE:
		_phone_backdrop.visible = false
		_phone_container.visible = false
	if keep != OverlayState.BACKPACK:
		_backpack_overlay.visible = false
	if keep != OverlayState.MAP:
		_map_overlay.visible = false


func refresh_all() -> void:
	_refresh_balance()
	_refresh_clock_and_date()
	_refresh_objectives_hint()
	_refresh_message_badge()
	if _state == OverlayState.PHONE and _phone_page != "home":
		_render_phone_subpage(_phone_page)
	elif _state == OverlayState.BACKPACK:
		_rebuild_backpack_view()


func _refresh_balance() -> void:
	if _lbl_coins_val == null or GameState == null or GameState.profile == null:
		return
	_lbl_coins_val.text = str(GameState.profile.coins)


func _refresh_clock_and_date() -> void:
	var hhmm: String = "10:30"
	var date_parts: Dictionary = {"weekday": "SÁB", "day": "28", "month": "NOV"}
	if sky_controller != null:
		hhmm = sky_controller.get_clock_hhmm()
		date_parts = sky_controller.get_game_date_parts()
	if _lbl_clock != null:
		_lbl_clock.text = hhmm
	if _lbl_phone_status_clock != null:
		_lbl_phone_status_clock.text = hhmm
	if _lbl_agenda_weekday != null:
		_lbl_agenda_weekday.text = str(date_parts.get("weekday", "SÁB"))
	if _lbl_agenda_day != null:
		_lbl_agenda_day.text = str(date_parts.get("day", "28"))
	if _lbl_agenda_month != null:
		_lbl_agenda_month.text = str(date_parts.get("month", "NOV"))


func _refresh_objectives_hint() -> void:
	if _objective_hint_panel == null or GameState == null:
		return
	var objs: Array[Dictionary] = GameState.get_active_objectives()
	if objs.is_empty():
		_last_objective_signature = ""
		_objective_hint_unread = false
		_objective_hint_panel.visible = false
		return

	var ids: PackedStringArray = PackedStringArray()
	for o: Dictionary in objs:
		ids.append(str(o.get("id", "")))
	var sig: String = "|".join(ids)
	if sig != _last_objective_signature:
		_last_objective_signature = sig
		if sig != _seen_objective_signature:
			_objective_hint_unread = true
	_objective_hint_panel.visible = _objective_hint_unread


func _mark_current_objectives_seen() -> void:
	_seen_objective_signature = _last_objective_signature
	_objective_hint_unread = false
	if _objective_hint_panel != null:
		_objective_hint_panel.visible = false


func _refresh_message_badge() -> void:
	if _msg_badge_panel == null or _lbl_msg_badge == null or GameState == null:
		return
	var unread: int = GameState.get_unread_message_count()
	_msg_badge_panel.visible = unread > 0
	_lbl_msg_badge.text = str(mini(unread, 99))


# ==============================================================================
# 1. CONSTRUÇÃO DA HUD DE EXPLORAÇÃO (01_aprovados/HUD_retro_moderna.png)
# ==============================================================================

func _build_exploration_hud() -> void:
	_hud_layer = Control.new()
	_hud_layer.name = "ExplorationHUD"
	_hud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_layer)

	# --- SUPERIOR ESQUERDO: Minimapa + Relógio + Aviso curto de objetivo ---
	var tl_stack := VBoxContainer.new()
	tl_stack.name = "TopLeftStack"
	tl_stack.anchor_left = 0.0
	tl_stack.anchor_top = 0.0
	tl_stack.offset_left = 20.0
	tl_stack.offset_top = 18.0
	tl_stack.add_theme_constant_override("separation", 8)
	tl_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(tl_stack)

	# Container do Minimapa (152x152 + selo "N" no topo)
	var minimap_holder := Control.new()
	minimap_holder.name = "Minimap"
	minimap_holder.custom_minimum_size = Vector2(154.0, 154.0)
	minimap_holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	minimap_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_stack.add_child(minimap_holder)

	_minimap = CityMinimapControl.new()
	_minimap.name = "MinimapCanvas"
	_minimap.interactive_mode = false
	_minimap.follow_player = true
	_minimap.zoom_level = 2.05
	_minimap.position = Vector2(8.0, 8.0)
	_minimap.size = Vector2(138.0, 138.0)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_holder.add_child(_minimap)

	var minimap_frame := NinePatchRect.new()
	minimap_frame.name = "MinimapFrame"
	minimap_frame.texture = RetroHudTheme.get_tex("frame_minimap.png")
	minimap_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	minimap_frame.patch_margin_left = 14
	minimap_frame.patch_margin_right = 14
	minimap_frame.patch_margin_top = 14
	minimap_frame.patch_margin_bottom = 14
	minimap_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	minimap_frame.modulate = Color(1.0, 0.36, 0.32, 1.0)
	minimap_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_holder.add_child(minimap_frame)

	var north_badge := PanelContainer.new()
	north_badge.name = "NorthBadge"
	var nb_sb := StyleBoxFlat.new()
	nb_sb.bg_color = Color(0.05, 0.08, 0.16, 0.98)
	nb_sb.border_color = RetroHudTheme.COL_GOLD
	nb_sb.set_border_width_all(2)
	nb_sb.set_corner_radius_all(3)
	nb_sb.content_margin_left = 6
	nb_sb.content_margin_right = 6
	nb_sb.content_margin_top = 0
	nb_sb.content_margin_bottom = 0
	north_badge.add_theme_stylebox_override("panel", nb_sb)
	north_badge.position = Vector2(64.0, -4.0)
	north_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_holder.add_child(north_badge)

	var lbl_n := Label.new()
	lbl_n.text = "N"
	lbl_n.add_theme_font_size_override("font_size", 12)
	lbl_n.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
	north_badge.add_child(lbl_n)

	# Relógio compacto imediatamente abaixo do minimapa
	var clock_panel := PanelContainer.new()
	clock_panel.name = "Clock"
	clock_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	clock_panel.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_pill_cyan.png", 14, 14, 5))
	clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_stack.add_child(clock_panel)

	var clock_row := HBoxContainer.new()
	clock_row.add_theme_constant_override("separation", 8)
	clock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_panel.add_child(clock_row)
	clock_row.add_child(RetroHudTheme.make_icon("icon_clock.png", Vector2(20.0, 20.0)))

	_lbl_clock = Label.new()
	_lbl_clock.text = "10:30"
	_lbl_clock.add_theme_font_size_override("font_size", 17)
	_lbl_clock.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
	clock_row.add_child(_lbl_clock)

	# Aviso curto de objetivo novo imediatamente abaixo do relógio
	_objective_hint_panel = PanelContainer.new()
	_objective_hint_panel.name = "ObjectiveHint"
	_objective_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_objective_hint_panel.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_pill_purple.png", 14, 12, 6, RetroHudTheme.COL_NAVY, RetroHudTheme.COL_PURPLE))
	_objective_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_stack.add_child(_objective_hint_panel)

	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 8)
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_hint_panel.add_child(hint_row)
	hint_row.add_child(RetroHudTheme.make_icon("icon_alert.png", Vector2(22.0, 22.0)))

	var lbl_hint := Label.new()
	lbl_hint.text = "Novo objetivo — aperte"
	lbl_hint.add_theme_font_size_override("font_size", 15)
	lbl_hint.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
	hint_row.add_child(lbl_hint)

	hint_row.add_child(_make_keycap("J"))

	# --- SUPERIOR DIREITO: Saldo (MOEDAS: <valor real>) ---
	var balance_panel := PanelContainer.new()
	balance_panel.name = "Balance"
	balance_panel.anchor_left = 1.0
	balance_panel.anchor_right = 1.0
	balance_panel.anchor_top = 0.0
	balance_panel.offset_left = -226.0
	balance_panel.offset_right = -20.0
	balance_panel.offset_top = 18.0
	balance_panel.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_pill_cyan.png", 14, 16, 7))
	balance_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(balance_panel)

	var bal_row := HBoxContainer.new()
	bal_row.add_theme_constant_override("separation", 8)
	bal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bal_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance_panel.add_child(bal_row)
	bal_row.add_child(RetroHudTheme.make_icon("icon_coin.png", Vector2(26.0, 26.0)))

	var lbl_moedas := Label.new()
	lbl_moedas.text = "MOEDAS:"
	lbl_moedas.add_theme_font_size_override("font_size", 17)
	lbl_moedas.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
	bal_row.add_child(lbl_moedas)

	_lbl_coins_val = Label.new()
	_lbl_coins_val.text = "150"
	_lbl_coins_val.add_theme_font_size_override("font_size", 19)
	_lbl_coins_val.add_theme_color_override("font_color", RetroHudTheme.COL_GOLD)
	bal_row.add_child(_lbl_coins_val)

	# --- INFERIOR DIREITO: Mochila (Tab) + Topo do Celular (PhonePeek) ---
	_bottom_right_anchor = Control.new()
	var br_anchor: Control = _bottom_right_anchor
	br_anchor.name = "BottomRightAnchor"
	br_anchor.anchor_left = 1.0
	br_anchor.anchor_right = 1.0
	br_anchor.anchor_top = 1.0
	br_anchor.anchor_bottom = 1.0
	br_anchor.offset_left = -270.0
	br_anchor.offset_right = 0.0
	br_anchor.offset_top = -150.0
	br_anchor.offset_bottom = 0.0
	br_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(br_anchor)

	# Atalho da Mochila imediatamente à esquerda do celular
	var pack_holder := VBoxContainer.new()
	pack_holder.name = "BackpackShortcut"
	pack_holder.position = Vector2(20.0, 48.0)
	pack_holder.add_theme_constant_override("separation", -8)
	pack_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	pack_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_anchor.add_child(pack_holder)

	_backpack_shortcut_btn = Button.new()
	_backpack_shortcut_btn.custom_minimum_size = Vector2(68.0, 68.0)
	_backpack_shortcut_btn.tooltip_text = "Abrir Mochila (Tab)"
	_backpack_shortcut_btn.focus_mode = Control.FOCUS_NONE
	_backpack_shortcut_btn.add_theme_stylebox_override("normal", RetroHudTheme.make_ninepatch_style("frame_keycap.png", 10, 8, 8, Color(0.06, 0.09, 0.2, 0.94), RetroHudTheme.COL_GOLD))
	_backpack_shortcut_btn.add_theme_stylebox_override("hover", RetroHudTheme.make_ninepatch_style("frame_pill_cyan.png", 14, 8, 8))
	_backpack_shortcut_btn.pressed.connect(toggle_backpack)
	_wire_button_juice(_backpack_shortcut_btn, 1.08, 0.92)
	pack_holder.add_child(_backpack_shortcut_btn)

	var bp_icon_center := CenterContainer.new()
	bp_icon_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bp_icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backpack_shortcut_btn.add_child(bp_icon_center)
	bp_icon_center.add_child(RetroHudTheme.make_icon("icon_backpack.png", Vector2(46.0, 46.0)))

	var tab_wrap := CenterContainer.new()
	tab_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pack_holder.add_child(tab_wrap)
	tab_wrap.add_child(_make_keycap("Tab", 13))

	# Topo inclinado do Celular (PhonePeek) no canto inferior direito
	_phone_peek_wrap = Control.new()
	_phone_peek_wrap.name = "PhonePeek"
	_phone_peek_wrap.position = Vector2(106.0, 26.0)
	_phone_peek_wrap.size = Vector2(158.0, 146.0)
	_phone_peek_wrap.rotation = deg_to_rad(-8.5)
	_phone_peek_wrap.pivot_offset = Vector2(79.0, 120.0)
	_phone_peek_base_y = _phone_peek_wrap.position.y
	br_anchor.add_child(_phone_peek_wrap)

	var peek_bezel := Panel.new()
	var pz := StreetRivalsTheme.box(0, 0, StreetRivalsTheme.RED, Color(0.03, 0.028, 0.03, 1.0), 16.0, true, false, 4.0)
	peek_bezel.add_theme_stylebox_override("panel", pz)
	peek_bezel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	peek_bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_peek_wrap.add_child(peek_bezel)

	var peek_wall := TextureRect.new()
	peek_wall.texture = RetroHudTheme.get_tex("phone_peek_wallpaper.png")
	peek_wall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	peek_wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	peek_wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	peek_wall.position = Vector2(11.0, 12.0)
	peek_wall.size = Vector2(136.0, 122.0)
	peek_wall.modulate = Color(1.0, 0.32, 0.3, 0.9)
	peek_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_peek_wrap.add_child(peek_wall)

	# Notch/alto-falante + mini barra de status no topo do PhonePeek
	var peek_notch := ColorRect.new()
	peek_notch.color = Color(0.05, 0.06, 0.12, 0.96)
	peek_notch.position = Vector2(54.0, 14.0)
	peek_notch.size = Vector2(50.0, 10.0)
	peek_notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_peek_wrap.add_child(peek_notch)

	var peek_status := HBoxContainer.new()
	peek_status.position = Vector2(96.0, 26.0)
	peek_status.add_theme_constant_override("separation", 4)
	peek_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_peek_wrap.add_child(peek_status)
	peek_status.add_child(RetroHudTheme.make_icon("icon_signal.png", Vector2(14.0, 11.0)))
	peek_status.add_child(RetroHudTheme.make_icon("icon_battery.png", Vector2(20.0, 11.0)))

	# Botão invisível clicável sobre o PhonePeek (abre o celular com clique + hover suave)
	_phone_peek_btn = Button.new()
	_phone_peek_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phone_peek_btn.flat = true
	_phone_peek_btn.focus_mode = Control.FOCUS_NONE
	_phone_peek_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_phone_peek_btn.tooltip_text = "Abrir Celular (P)"
	_phone_peek_btn.pressed.connect(func() -> void: open_phone("home"))
	_phone_peek_btn.mouse_entered.connect(func() -> void:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_phone_peek_wrap, "position:y", _phone_peek_base_y - 14.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_phone_peek_wrap, "rotation", deg_to_rad(-4.0), 0.14).set_trans(Tween.TRANS_CUBIC)
	)
	_phone_peek_btn.mouse_exited.connect(func() -> void:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_phone_peek_wrap, "position:y", _phone_peek_base_y, 0.14).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(_phone_peek_wrap, "rotation", deg_to_rad(-8.5), 0.14).set_trans(Tween.TRANS_CUBIC)
	)
	_phone_peek_wrap.add_child(_phone_peek_btn)


# ==============================================================================
# 2. CELULAR ABERTO (01_aprovados/Celular_final_sem_mapa.png)
# ==============================================================================

func _build_phone_overlay() -> void:
	_phone_backdrop = ColorRect.new()
	_phone_backdrop.name = "PhoneBackdrop"
	_phone_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phone_backdrop.color = Color(0.02, 0.03, 0.08, 0.32)
	_phone_backdrop.visible = false
	_phone_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close_overlay()
	)
	add_child(_phone_backdrop)

	# Proporção aproximada 2:3 ancorada à direita (~86% altura sem encostar em MOEDAS)
	_phone_container = Control.new()
	_phone_container.name = "PhoneOverlay"
	_phone_container.anchor_left = 1.0
	_phone_container.anchor_right = 1.0
	_phone_container.anchor_top = 0.10
	_phone_container.anchor_bottom = 0.96
	_phone_container.offset_left = -414.0
	_phone_container.offset_right = -24.0
	_phone_container.offset_top = 0.0
	_phone_container.offset_bottom = 0.0
	_phone_container.visible = false
	add_child(_phone_container)

	var bezel := Panel.new()
	bezel.name = "PhoneBezel"
	var bz := StreetRivalsTheme.box(0, 0, Color(0.55, 0.08, 0.1, 1.0), Color(0.03, 0.028, 0.03, 1.0), 30.0, true, false, 5.0)
	bz.cut_tr = true
	bz.cut_bl = true
	bezel.add_theme_stylebox_override("panel", bz)
	bezel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phone_container.add_child(bezel)

	# Notch superior discreto (alto-falante + câmera)
	var notch := PanelContainer.new()
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = Color(0.04, 0.05, 0.11, 1.0)
	n_sb.border_color = Color(0.2, 0.15, 0.42, 0.9)
	n_sb.set_border_width_all(1)
	n_sb.set_corner_radius_all(6)
	notch.add_theme_stylebox_override("panel", n_sb)
	notch.anchor_left = 0.5
	notch.anchor_right = 0.5
	notch.offset_left = -64.0
	notch.offset_right = 64.0
	notch.offset_top = 11.0
	notch.offset_bottom = 24.0
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_container.add_child(notch)

	# Área interna da tela do celular
	var screen_margin := MarginContainer.new()
	screen_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_margin.add_theme_constant_override("margin_left", 20)
	screen_margin.add_theme_constant_override("margin_right", 20)
	screen_margin.add_theme_constant_override("margin_top", 28)
	screen_margin.add_theme_constant_override("margin_bottom", 18)
	_phone_container.add_child(screen_margin)

	var screen_root := VBoxContainer.new()
	screen_root.add_theme_constant_override("separation", 8)
	screen_margin.add_child(screen_root)

	# --- StatusBar (Sinal + PSR + Wi-Fi | Relógio | 100% + Bateria) ---
	var status_bar := HBoxContainer.new()
	status_bar.name = "StatusBar"
	status_bar.add_theme_constant_override("separation", 6)
	screen_root.add_child(status_bar)

	var st_left := HBoxContainer.new()
	st_left.add_theme_constant_override("separation", 5)
	st_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_bar.add_child(st_left)
	st_left.add_child(RetroHudTheme.make_icon("icon_signal.png", Vector2(18.0, 14.0)))
	var lbl_psr := Label.new()
	lbl_psr.text = "PSR"
	lbl_psr.add_theme_font_size_override("font_size", 13)
	st_left.add_child(lbl_psr)
	st_left.add_child(RetroHudTheme.make_icon("icon_wifi.png", Vector2(18.0, 14.0)))

	_lbl_phone_status_clock = Label.new()
	_lbl_phone_status_clock.text = "10:30"
	_lbl_phone_status_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_phone_status_clock.add_theme_font_size_override("font_size", 14)
	status_bar.add_child(_lbl_phone_status_clock)

	var st_right := HBoxContainer.new()
	st_right.add_theme_constant_override("separation", 5)
	st_right.alignment = BoxContainer.ALIGNMENT_END
	st_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_bar.add_child(st_right)
	var lbl_bat := Label.new()
	lbl_bat.text = "100%"
	lbl_bat.add_theme_font_size_override("font_size", 13)
	st_right.add_child(lbl_bat)
	st_right.add_child(RetroHudTheme.make_icon("icon_battery.png", Vector2(24.0, 14.0)))

	# --- Corpo alternável (HomeScreen vs PageRouter Subpage) ---
	_phone_screen_body = Control.new()
	_phone_screen_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_root.add_child(_phone_screen_body)

	_build_phone_home_screen()
	_build_phone_subpage_shell()

	# --- Rodapé pixelado ciano + barra Home ---
	var footer_wrap := Control.new()
	footer_wrap.custom_minimum_size = Vector2(0.0, 26.0)
	footer_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(footer_wrap)

	var mosaic := TextureRect.new()
	mosaic.texture = RetroHudTheme.get_tex("phone_bottom_mosaic.png")
	mosaic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mosaic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mosaic.stretch_mode = TextureRect.STRETCH_SCALE
	mosaic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mosaic.modulate = Color(1.0, 0.3, 0.28, 0.9)
	mosaic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_wrap.add_child(mosaic)

	var home_bar := ColorRect.new()
	home_bar.color = Color(0.95, 0.97, 1.0, 0.92)
	home_bar.anchor_left = 0.5
	home_bar.anchor_right = 0.5
	home_bar.anchor_top = 1.0
	home_bar.anchor_bottom = 1.0
	home_bar.offset_left = -46.0
	home_bar.offset_right = 46.0
	home_bar.offset_top = -7.0
	home_bar.offset_bottom = -3.0
	home_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_wrap.add_child(home_bar)


func _build_phone_home_screen() -> void:
	_home_view = VBoxContainer.new()
	_home_view.name = "HomeScreen"
	_home_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home_view.add_theme_constant_override("separation", 12)
	_phone_screen_body.add_child(_home_view)

	# Cabeçalho com Skyline pixel art roxo + Logo PACK SHIFT RIVALS (placeholder tipográfico oficializado)
	var header_box := Control.new()
	header_box.custom_minimum_size = Vector2(0.0, 82.0)
	_home_view.add_child(header_box)

	var skyline := TextureRect.new()
	skyline.texture = RetroHudTheme.get_tex("phone_skyline.png")
	skyline.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	skyline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skyline.stretch_mode = TextureRect.STRETCH_SCALE
	skyline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skyline.modulate = Color(0.85, 0.22, 0.24, 0.85)
	skyline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_box.add_child(skyline)

	var logo_center := CenterContainer.new()
	logo_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header_box.add_child(logo_center)

	var logo_row := HBoxContainer.new()
	logo_row.add_theme_constant_override("separation", 4)
	logo_row.alignment = BoxContainer.ALIGNMENT_CENTER
	logo_center.add_child(logo_row)

	logo_row.add_child(RetroHudTheme.make_icon("logo_checker_wing.png", Vector2(30.0, 22.0)))

	var logo_text_col := VBoxContainer.new()
	logo_text_col.add_theme_constant_override("separation", -6)
	logo_row.add_child(logo_text_col)

	var lbl_pack_shift := Label.new()
	lbl_pack_shift.text = "PACK SHIFT"
	lbl_pack_shift.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_pack_shift.add_theme_font_size_override("font_size", 16)
	lbl_pack_shift.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
	lbl_pack_shift.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.14, 1.0))
	lbl_pack_shift.add_theme_constant_override("outline_size", 5)
	logo_text_col.add_child(lbl_pack_shift)

	var lbl_rivals := Label.new()
	lbl_rivals.text = "RIVALS"
	lbl_rivals.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_rivals.add_theme_font_size_override("font_size", 30)
	lbl_rivals.add_theme_color_override("font_color", RetroHudTheme.COL_CYAN)
	lbl_rivals.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.14, 1.0))
	lbl_rivals.add_theme_constant_override("outline_size", 7)
	logo_text_col.add_child(lbl_rivals)

	logo_row.add_child(RetroHudTheme.make_icon("logo_checker_wing.png", Vector2(30.0, 22.0)))

	# Cartão horizontal de AGENDA em destaque (borda ciano chanfrada)
	var agenda_btn := Button.new()
	agenda_btn.name = "AgendaCard"
	agenda_btn.custom_minimum_size = Vector2(0.0, 96.0)
	agenda_btn.add_theme_stylebox_override("normal", RetroHudTheme.make_ninepatch_style("frame_agenda_cyan.png", 18, 12, 10))
	agenda_btn.add_theme_stylebox_override("hover", RetroHudTheme.make_ninepatch_style("frame_app_tile_hover.png", 16, 12, 10))
	agenda_btn.add_theme_stylebox_override("focus", RetroHudTheme.make_ninepatch_style("frame_app_tile_hover.png", 16, 12, 10))
	agenda_btn.pressed.connect(func() -> void:
		_play_click()
		_navigate_phone("agenda")
	)
	_wire_button_juice(agenda_btn, 1.03, 0.96)
	_home_view.add_child(agenda_btn)

	var ag_row := HBoxContainer.new()
	ag_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ag_row.add_theme_constant_override("separation", 10)
	ag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ag_margin := MarginContainer.new()
	ag_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ag_margin.add_theme_constant_override("margin_left", 14)
	ag_margin.add_theme_constant_override("margin_right", 14)
	ag_margin.add_theme_constant_override("margin_top", 10)
	ag_margin.add_theme_constant_override("margin_bottom", 10)
	ag_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	agenda_btn.add_child(ag_margin)
	ag_margin.add_child(ag_row)

	ag_row.add_child(RetroHudTheme.make_icon("icon_agenda.png", Vector2(46.0, 46.0)))

	var div1 := ColorRect.new()
	div1.color = RetroHudTheme.COL_PURPLE
	div1.custom_minimum_size = Vector2(2.0, 56.0)
	div1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	div1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ag_row.add_child(div1)

	var ag_info := VBoxContainer.new()
	ag_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ag_info.alignment = BoxContainer.ALIGNMENT_CENTER
	ag_info.add_theme_constant_override("separation", 2)
	ag_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ag_row.add_child(ag_info)

	var ag_title := Label.new()
	ag_title.text = "Agenda"
	ag_title.add_theme_font_size_override("font_size", 19)
	ag_title.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
	ag_info.add_child(ag_title)

	var ag_sub := Label.new()
	ag_sub.text = "Próximos eventos,\ncampeonatos e objetivos."
	ag_sub.add_theme_font_size_override("font_size", 12)
	ag_sub.add_theme_color_override("font_color", RetroHudTheme.COL_MUTED)
	ag_info.add_child(ag_sub)

	var div2 := ColorRect.new()
	div2.color = RetroHudTheme.COL_PURPLE
	div2.custom_minimum_size = Vector2(2.0, 56.0)
	div2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	div2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ag_row.add_child(div2)

	var ag_date := VBoxContainer.new()
	ag_date.custom_minimum_size = Vector2(52.0, 0.0)
	ag_date.alignment = BoxContainer.ALIGNMENT_CENTER
	ag_date.add_theme_constant_override("separation", -2)
	ag_date.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ag_row.add_child(ag_date)

	_lbl_agenda_weekday = Label.new()
	_lbl_agenda_weekday.text = "SÁB"
	_lbl_agenda_weekday.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_agenda_weekday.add_theme_font_size_override("font_size", 12)
	ag_date.add_child(_lbl_agenda_weekday)

	_lbl_agenda_day = Label.new()
	_lbl_agenda_day.text = "28"
	_lbl_agenda_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_agenda_day.add_theme_font_size_override("font_size", 24)
	_lbl_agenda_day.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
	ag_date.add_child(_lbl_agenda_day)

	_lbl_agenda_month = Label.new()
	_lbl_agenda_month.text = "NOV"
	_lbl_agenda_month.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_agenda_month.add_theme_font_size_override("font_size", 12)
	ag_date.add_child(_lbl_agenda_month)

	# --- Grade 3 × 2 exata do mockup aprovado (sem Mapa e sem duplicar Calendário) ---
	var grid := GridContainer.new()
	grid.name = "AppGrid"
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_home_view.add_child(grid)

	var apps: Array[Dictionary] = [
		{"id": "contatos", "label": "Contatos", "icon": "icon_contacts.png"},
		{"id": "configuracoes", "label": "Configurações", "icon": "icon_settings.png"},
		{"id": "missoes", "label": "Missões", "icon": "icon_missions.png"},
		{"id": "mensagens", "label": "Mensagens", "icon": "icon_messages.png", "badge": true},
		{"id": "banco", "label": "Banco", "icon": "icon_bank.png"},
		{"id": "colecao", "label": "Coleção", "icon": "icon_collection.png"},
	]

	for app: Dictionary in apps:
		var app_id: String = str(app["id"])
		var tile := Button.new()
		tile.name = "App_" + app_id
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(96.0, 106.0)
		tile.pressed.connect(func() -> void:
			_play_click()
			_navigate_phone(app_id)
		)
		_wire_button_juice(tile, 1.06, 0.92)
		grid.add_child(tile)

		var vbox := VBoxContainer.new()
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 6)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(vbox)

		var icon_center := CenterContainer.new()
		icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(icon_center)
		icon_center.add_child(RetroHudTheme.make_icon(str(app["icon"]), Vector2(48.0, 48.0)))

		var lbl := Label.new()
		lbl.text = str(app["label"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(lbl)

		if bool(app.get("badge", false)):
			_msg_badge_panel = Control.new()
			_msg_badge_panel.name = "UnreadBadge"
			_msg_badge_panel.anchor_left = 1.0
			_msg_badge_panel.anchor_right = 1.0
			_msg_badge_panel.anchor_top = 0.0
			_msg_badge_panel.offset_left = -28.0
			_msg_badge_panel.offset_right = -2.0
			_msg_badge_panel.offset_top = 2.0
			_msg_badge_panel.offset_bottom = 28.0
			_msg_badge_panel.visible = false
			_msg_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(_msg_badge_panel)

			var b_bg := TextureRect.new()
			b_bg.texture = RetroHudTheme.get_tex("badge_red.png")
			b_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			b_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			b_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			b_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_msg_badge_panel.add_child(b_bg)

			_lbl_msg_badge = Label.new()
			_lbl_msg_badge.text = "0"
			_lbl_msg_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_lbl_msg_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_lbl_msg_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_lbl_msg_badge.add_theme_font_size_override("font_size", 13)
			_lbl_msg_badge.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
			_lbl_msg_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_msg_badge_panel.add_child(_lbl_msg_badge)

	var stats_button := Button.new()
	stats_button.name = "App_estatisticas"
	stats_button.text = "Estatísticas"
	stats_button.custom_minimum_size.y = 36.0
	stats_button.pressed.connect(func() -> void:
		_play_click()
		_navigate_phone("estatisticas")
	)
	_wire_button_juice(stats_button, 1.03, 0.96)
	_home_view.add_child(stats_button)


func _build_phone_subpage_shell() -> void:
	_subpage_view = VBoxContainer.new()
	_subpage_view.name = "PageRouter"
	_subpage_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_subpage_view.add_theme_constant_override("separation", 10)
	_subpage_view.visible = false
	_phone_screen_body.add_child(_subpage_view)

	# Cabeçalho da subpágina com botão Voltar amarelo [<] + ícone + título
	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_pill_cyan.png", 14, 10, 6))
	_subpage_view.add_child(top_bar)

	var tb_row := HBoxContainer.new()
	tb_row.add_theme_constant_override("separation", 8)
	top_bar.add_child(tb_row)

	var btn_back := Button.new()
	btn_back.text = "◀"
	btn_back.custom_minimum_size = Vector2(38.0, 32.0)
	btn_back.add_theme_stylebox_override("normal", RetroHudTheme.make_ninepatch_style("frame_keycap.png", 10, 6, 4, RetroHudTheme.COL_GOLD, RetroHudTheme.COL_GOLD))
	btn_back.add_theme_color_override("font_color", RetroHudTheme.COL_GOLD)
	btn_back.pressed.connect(func() -> void:
		_play_click()
		_navigate_phone("home")
	)
	_wire_button_juice(btn_back, 1.10, 0.90)
	tb_row.add_child(btn_back)

	_subpage_icon = RetroHudTheme.make_icon("icon_agenda.png", Vector2(26.0, 26.0))
	tb_row.add_child(_subpage_icon)

	_subpage_title = Label.new()
	_subpage_title.text = "App"
	_subpage_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subpage_title.add_theme_font_size_override("font_size", 18)
	_subpage_title.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
	tb_row.add_child(_subpage_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_subpage_view.add_child(scroll)

	_subpage_content = VBoxContainer.new()
	_subpage_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subpage_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_subpage_content)


func _navigate_phone(page: String) -> void:
	var prev_page: String = _phone_page
	_phone_page = page
	var is_home: bool = (page == "home")
	_home_view.visible = is_home
	_subpage_view.visible = not is_home
	if not is_home:
		_render_phone_subpage(page)
	_refresh_message_badge()
	if prev_page != page:
		_animate_phone_page_transition(is_home)


func _animate_phone_page_transition(to_home: bool) -> void:
	if _page_tween != null:
		_page_tween.kill()
	var target: Control = _home_view if to_home else _subpage_view
	target.pivot_offset = target.size * 0.5
	_page_tween = create_tween().set_parallel(true)
	if to_home:
		target.scale = Vector2(0.93, 0.93)
		target.modulate.a = 0.0
		_page_tween.tween_property(target, "scale", Vector2.ONE, 0.19).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_page_tween.tween_property(target, "modulate:a", 1.0, 0.16)
	else:
		target.scale = Vector2(0.88, 0.88)
		target.modulate.a = 0.0
		_page_tween.tween_property(target, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_page_tween.tween_property(target, "modulate:a", 1.0, 0.16)
		# Cascata suave nos cards do aplicativo aberto
		var idx: int = 0
		for ch: Node in _subpage_content.get_children():
			if ch is Control and idx < 7:
				var c: Control = ch as Control
				c.modulate.a = 0.0
				var card_tw := create_tween()
				card_tw.tween_interval(float(idx) * 0.03)
				card_tw.tween_property(c, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				idx += 1


func _render_phone_subpage(page: String) -> void:
	for ch: Node in _subpage_content.get_children():
		_subpage_content.remove_child(ch)
		ch.queue_free()

	match page:
		"agenda":
			_subpage_title.text = "Agenda & Campeonatos"
			_subpage_icon.texture = RetroHudTheme.get_tex("icon_agenda.png")
			_populate_page_agenda()
		"contatos":
			_subpage_title.text = "Contatos da Cidade"
			_subpage_icon.texture = RetroHudTheme.get_tex("icon_contacts.png")
			_populate_page_contacts()
		"configuracoes":
			_subpage_title.text = "Configurações"
			_subpage_icon.texture = RetroHudTheme.get_tex("icon_settings.png")
			_populate_page_settings()
		"missoes":
			_subpage_title.text = "Missões Ativas"
			_subpage_icon.texture = RetroHudTheme.get_tex("icon_missions.png")
			_mark_current_objectives_seen()
			_populate_page_missions()
		"mensagens":
			_subpage_title.text = "Mensagens"
			_subpage_icon.texture = RetroHudTheme.get_tex("icon_messages.png")
			if GameState != null:
				GameState.mark_all_messages_read()
			_refresh_message_badge()
			_populate_page_messages()
		"banco":
			_subpage_title.text = "Banco Rivals"
			_subpage_icon.texture = RetroHudTheme.get_tex("icon_bank.png")
			_populate_page_bank()
		"colecao":
			_subpage_title.text = "Coleção de Miniaturas"
			_subpage_icon.texture = RetroHudTheme.get_tex("icon_collection.png")
			_populate_page_collection()
		"estatisticas":
			_subpage_title.text = "Estatísticas"
			_subpage_icon.texture = RetroHudTheme.get_tex("icon_agenda.png")
			_populate_page_statistics()
	_wire_all_buttons_in(_subpage_content)


func _populate_page_statistics() -> void:
	if GameState == null or GameState.profile == null:
		return
	var profile: PlayerProfile = GameState.profile
	_add_phone_card("Progresso", "Corridas: %d\nVitórias: %d\nPacotes abertos: %d\nTroféus: %d" % [
		profile.races_played, profile.races_won, profile.packs_opened, profile.trophies.size(),
	], RetroHudTheme.COL_GOLD)

	var history_title := Label.new()
	history_title.text = "Histórico de duelos por rival"
	_subpage_content.add_child(history_title)
	var rival_ids: Array = profile.rival_records.keys()
	rival_ids.sort()
	if rival_ids.is_empty():
		_add_phone_card("Sem duelos registrados", "Os resultados dos duelos aparecem aqui depois da corrida.", RetroHudTheme.COL_MUTED)
	for rival_id: String in rival_ids:
		var rival: RivalData = GameState.catalog.get_rival(rival_id)
		var record: Dictionary = profile.get_rival_record(rival_id)
		_add_phone_card(
			rival.display_name if rival != null else rival_id,
			"Vitórias: %d · Derrotas: %d" % [record["wins"], record["losses"]],
			rival.accent_color if rival != null else RetroHudTheme.COL_MUTED,
		)


func _populate_page_agenda() -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	_subpage_content.add_child(tabs)

	for t_pair: Array in [["campeonatos", "Campeonatos"], ["eventos", "Rivais & Bar"]]:
		var tid: String = str(t_pair[0])
		var btn := Button.new()
		btn.text = str(t_pair[1])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _agenda_tab == tid:
			btn.add_theme_stylebox_override("normal", RetroHudTheme.make_ninepatch_style("frame_pill_cyan.png", 14, 8, 6))
			btn.add_theme_color_override("font_color", RetroHudTheme.COL_GOLD)
		btn.pressed.connect(func() -> void:
			_agenda_tab = tid
			_render_phone_subpage("agenda")
		)
		tabs.add_child(btn)

	if GameState == null or GameState.catalog == null:
		return

	if _agenda_tab == "campeonatos":
		var hdr := Label.new()
		hdr.text = "Campeonatos da Praça (8 carrinhos)"
		hdr.add_theme_color_override("font_color", RetroHudTheme.COL_CYAN)
		hdr.add_theme_font_size_override("font_size", 14)
		_subpage_content.add_child(hdr)

		for ch: RivalData in GameState.catalog.get_championships():
			var won: bool = GameState.profile.trophies.has(ch.id)
			var status_txt: String = "🏆 Troféu conquistado" if won else "Inscrições abertas na Praça"
			var card: VBoxContainer = _add_phone_card(
				ch.display_name,
				"Teto até Classe %s · Prêmio 1º: +%d moedas\n%s" % [ch.max_class, ch.win_reward, status_txt],
				RetroHudTheme.COL_GOLD if won else RetroHudTheme.COL_CYAN
			)
			var go_map := Button.new()
			go_map.text = "Localizar Praça no Mapa [M]"
			go_map.pressed.connect(func() -> void: toggle_map("Praça Central"))
			card.add_child(go_map)
	else:
		var hdr := Label.new()
		hdr.text = "Desafiantes Ativos na Cidade"
		hdr.add_theme_color_override("font_color", RetroHudTheme.COL_CYAN)
		hdr.add_theme_font_size_override("font_size", 14)
		_subpage_content.add_child(hdr)

		for rival: RivalData in GameState.get_active_plaza_rivals():
			_add_active_plaza_rival_card(rival, true)
		for rival: RivalData in GameState.catalog.rivals_list:
			if rival.is_championship or rival.roster_pool == RivalData.PLAZA_POOL or rival.location_tag == RivalData.BAR_LOCATION:
				continue
			_add_phone_card(
				"%s (Cl.%s)" % [rival.display_name, rival.max_class],
				"%s · Estilo %s · Vitória +%d moedas" % [rival.location_tag, rival.get_personality_label(), rival.win_reward],
				rival.accent_color
			)
		for rival: RivalData in GameState.get_active_bar_rivals():
			_add_phone_card(
				"%s (Cl.%s)" % [rival.display_name, rival.max_class],
				"%s · Estilo %s · Vitória +%d moedas" % [rival.location_tag, rival.get_personality_label(), rival.win_reward],
				rival.accent_color
			)


func _add_active_plaza_rival_card(rival: RivalData, show_reward: bool) -> void:
	var record: Dictionary = GameState.profile.get_rival_record(rival.id)
	var body: String = "Na Praça hoje\nSeu histórico · Vitórias %d · Derrotas %d" % [record["wins"], record["losses"]]
	if show_reward:
		body += "\nEstilo %s · Prêmio +%d moedas" % [rival.get_personality_label(), rival.win_reward]
	var card: VBoxContainer = _add_phone_card(
		"%s (Cl.%s)" % [rival.display_name, rival.max_class], body, rival.accent_color
	)
	var button := Button.new()
	button.text = "Ver no Mapa"
	button.pressed.connect(func() -> void: toggle_map("Rival: %s" % rival.display_name))
	card.add_child(button)


func _populate_page_contacts() -> void:
	var contacts: Array[Dictionary] = [
		{"name": "Vendedor MiniBox", "role": "Loja 1 · Miniaturas, cartas e pacote misto", "poi": "MiniBox", "col": Color(1.0, 0.8, 0.28)},
		{"name": "Gerente Turbo Pro", "role": "Loja 2 · Classes B/A", "poi": "Turbo Pro", "col": Color(0.32, 0.84, 1.0)},
		{"name": "Curadora Boutique", "role": "Loja 3 · Cofre Raro+ e Trio de Miniaturas · Chance de Classe S", "poi": "Boutique", "col": Color(0.82, 0.54, 1.0)},
		{"name": "Lucas da Esquina", "role": "Rival de Rua · Oval (Cl.C)", "poi": "Lucas", "col": Color(0.95, 0.35, 0.28)},
		{"name": "Bia do Café", "role": "Desafiante da Loja 1 · Classe C", "poi": "MiniBox", "col": Color(0.96, 0.42, 0.28)},
		{"name": "Mesa do Bar Rota 88", "role": "Rodízio de rivais C, B, A e S", "poi": "Bar Rota 88", "col": Color(1.0, 0.56, 0.48)},
	]
	for ct: Dictionary in contacts:
		var card: VBoxContainer = _add_phone_card(str(ct["name"]), str(ct["role"]) + "\nStatus: Disponível na cidade", ct["col"])
		var btn := Button.new()
		btn.text = "Ver no Mapa"
		var target_poi: String = str(ct["poi"])
		btn.pressed.connect(func() -> void: toggle_map(target_poi))
		card.add_child(btn)
	if GameState != null and GameState.catalog != null and GameState.profile != null:
		for rival: RivalData in GameState.get_active_plaza_rivals():
			_add_active_plaza_rival_card(rival, false)


func _populate_page_settings() -> void:
	if GameState == null or GameState.settings == null:
		return
	var s: SettingsService = GameState.settings
	_add_phone_slider("Volume Geral", s.master_volume, 0.0, 1.0, func(v: float) -> void:
		s.master_volume = v
		GameState.save_settings()
	)
	_add_phone_slider("Música", s.music_volume, 0.0, 1.0, func(v: float) -> void:
		s.music_volume = v
		GameState.save_settings()
	)
	_add_phone_slider("Efeitos (SFX)", s.sfx_volume, 0.0, 1.0, func(v: float) -> void:
		s.sfx_volume = v
		GameState.save_settings()
	)
	_add_phone_slider("Ambiente", s.ambient_volume, 0.0, 1.0, func(v: float) -> void:
		s.ambient_volume = v
		GameState.save_settings()
	)
	_add_phone_slider("Sensibilidade Mouse", s.mouse_sensitivity, 0.3, 2.5, func(v: float) -> void:
		s.mouse_sensitivity = v
		GameState.save_settings()
	)

	var chk_fs := CheckButton.new()
	chk_fs.text = "Tela Cheia"
	chk_fs.button_pressed = s.fullscreen
	chk_fs.toggled.connect(func(on: bool) -> void:
		s.fullscreen = on
		GameState.save_settings()
	)
	_subpage_content.add_child(chk_fs)

	var chk_skip := CheckButton.new()
	chk_skip.text = "Pular animações de pacote/scan"
	chk_skip.button_pressed = s.auto_skip_animations
	chk_skip.toggled.connect(func(on: bool) -> void:
		s.auto_skip_animations = on
		GameState.save_settings()
	)
	_subpage_content.add_child(chk_skip)


func _populate_page_missions() -> void:
	if GameState == null or GameState.profile == null:
		return
	var tutorial: Dictionary = GameState.get_tutorial_objective()
	if not tutorial.is_empty():
		var guide: VBoxContainer = _add_phone_card(
			"%s · %s" % [tutorial["title"], tutorial["progress"]], tutorial["description"], RetroHudTheme.COL_CYAN
		)
		var skip := Button.new()
		skip.text = "Pular tutorial"
		skip.pressed.connect(func() -> void:
			var result: Dictionary = GameState.skip_tutorial()
			if result.get("ok", false):
				refresh_all()
				_mark_current_objectives_seen()
			else:
				skip.text = str(result.get("reason", "Falha ao salvar. Tente novamente."))
		)
		guide.add_child(skip)

	var goal: Dictionary = GameState.get_plaza_goal()
	_add_phone_card(
		goal["title"], "%s\n%s" % [goal["description"], goal["progress"]],
		RetroHudTheme.COL_GREEN if goal["completed"] else RetroHudTheme.COL_GOLD
	)

	var day := Label.new()
	day.text = "Dia %d · Missões diárias" % GameState.profile.game_day
	day.add_theme_color_override("font_color", RetroHudTheme.COL_CYAN)
	_subpage_content.add_child(day)
	for mission: Dictionary in GameState.get_daily_missions():
		var completed: bool = mission["completed"]
		var payout: String = "+%d moedas %s" % [mission["reward"], "recebidas" if completed else "ao concluir"]
		_add_phone_card(
			mission["title"], "%d/%d · %s" % [mission["progress"], mission["target"], payout],
			RetroHudTheme.COL_GREEN if completed else RetroHudTheme.COL_CYAN
		)

	for objective: Dictionary in GameState.get_active_objectives():
		if objective["id"] == goal["id"] or objective["category"] == "Tutorial":
			continue
		_add_phone_card(
			objective["title"], "%s\n%s" % [objective["description"], objective["progress"]], RetroHudTheme.COL_GOLD
		)


func _populate_page_messages() -> void:
	if GameState == null or GameState.inbox_messages.is_empty():
		_add_phone_card("Caixa vazia", "Nenhuma mensagem recebida ainda. Vitórias e eventos reais aparecerão aqui.", RetroHudTheme.COL_MUTED)
		return

	for m: Dictionary in GameState.inbox_messages:
		var sender: String = str(m.get("sender", "Sistema"))
		var subj: String = str(m.get("subject", "Aviso"))
		var body: String = str(m.get("body", ""))
		_add_phone_card("%s — %s" % [sender, subj], body, RetroHudTheme.COL_CYAN)


func _populate_page_bank() -> void:
	if GameState == null or GameState.profile == null:
		return
	var prof: PlayerProfile = GameState.profile
	_add_phone_card(
		"Saldo Atual: %d moedas" % prof.coins,
		"Vitórias: %d  ·  Troféus: %d  ·  Pacotes abertos: %d" % [prof.races_won, prof.trophies.size(), prof.packs_opened],
		RetroHudTheme.COL_GOLD
	)

	var hdr := Label.new()
	hdr.text = "Extrato desta sessão"
	hdr.add_theme_color_override("font_color", RetroHudTheme.COL_CYAN)
	hdr.add_theme_font_size_override("font_size", 14)
	_subpage_content.add_child(hdr)

	if GameState.session_transactions.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Nenhuma compra ou prêmio registrado nesta sessão."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", RetroHudTheme.COL_MUTED)
		_subpage_content.add_child(empty_lbl)
		return

	for tx: Dictionary in GameState.session_transactions:
		var delta: int = int(tx.get("delta", 0))
		var sign_txt: String = "+%d" % delta if delta >= 0 else str(delta)
		var col: Color = RetroHudTheme.COL_GREEN if delta >= 0 else RetroHudTheme.COL_RED
		_add_phone_card(
			"%s (%s)" % [str(tx.get("title", "Movimento")), sign_txt],
			"Saldo após operação: %d moedas" % int(tx.get("balance_after", prof.coins)),
			col
		)


func _populate_page_collection() -> void:
	if GameState == null or GameState.profile == null or GameState.catalog == null:
		return
	var prof: PlayerProfile = GameState.profile
	var summary := Label.new()
	summary.text = "Descobertos: %d/%d  ·  Escaneados: %d" % [
		prof.owned_cars.size(),
		GameState.catalog.cars_list.size(),
		prof.get_scanned_car_ids().size(),
	]
	summary.add_theme_color_override("font_color", RetroHudTheme.COL_GOLD)
	summary.add_theme_font_size_override("font_size", 14)
	_subpage_content.add_child(summary)

	var flt_row := HFlowContainer.new()
	flt_row.add_theme_constant_override("h_separation", 4)
	flt_row.add_theme_constant_override("v_separation", 4)
	_subpage_content.add_child(flt_row)
	for flt: String in ["TODOS", "DESCOBERTOS", "C", "B", "A", "S", "VARIANTES +", "RARO+"]:
		var fb := Button.new()
		fb.text = flt
		fb.add_theme_font_size_override("font_size", 12)
		if _collection_filter == flt:
			fb.add_theme_color_override("font_color", RetroHudTheme.COL_GOLD)
		var cap_f: String = flt
		fb.pressed.connect(func() -> void:
			_collection_filter = cap_f
			_render_phone_subpage("colecao")
		)
		flt_row.add_child(fb)

	for car: CarData in GameState.catalog.cars_list:
		var owned: int = prof.get_car_count(car.id)
		if _collection_filter == "DESCOBERTOS" and owned <= 0:
			continue
		if _collection_filter in ["C", "B", "A", "S"] and car.car_class != _collection_filter:
			continue
		if _collection_filter == "VARIANTES +" and not car.is_plus:
			continue
		if _collection_filter == "RARO+" and not (car.rarity in ["raro", "epico", "lendario"]):
			continue

		if owned > 0:
			var scan_s: String = "Escaneado ✓" if prof.is_scanned(car.id) else "Aguardando Scanner"
			var card: VBoxContainer = _add_phone_card(
				"%s (×%d) · Cl.%s" % [car.display_name, owned, car.get_class_label()],
				"%s · %s · V%.0f/A%.0f/C%.0f" % [car.rarity.capitalize(), scan_s, car.max_speed, car.acceleration, car.handling],
				ContentCatalog.get_rarity_color(car.rarity)
			)
			var btn_3d := Button.new()
			btn_3d.text = "Inspecionar 3D"
			var cap_car: CarData = car
			btn_3d.pressed.connect(func() -> void:
				close_overlay()
				inspect_car_3d_requested.emit(cap_car)
			)
			card.add_child(btn_3d)
			if owned > 1:
				var sell_btn := Button.new()
				sell_btn.text = "Vender 1 cópia (+%d moedas)" % GameState.get_duplicate_sale_price(car)
				sell_btn.pressed.connect(func() -> void: sell_duplicate_car_requested.emit(cap_car.id))
				card.add_child(sell_btn)
		else:
			_add_phone_card("??? · Classe %s" % car.get_class_label(), "Raridade: %s (encontre nos pacotes)" % car.rarity.capitalize(), RetroHudTheme.COL_MUTED)


func _add_phone_card(title: String, body: String, accent: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_app_tile.png", 14, 10, 8))
	_subpage_content.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_size_override("font_size", 14)
	t_lbl.add_theme_color_override("font_color", accent)
	vbox.add_child(t_lbl)

	var b_lbl := Label.new()
	b_lbl.text = body
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_size_override("font_size", 12)
	b_lbl.add_theme_color_override("font_color", RetroHudTheme.COL_WHITE)
	vbox.add_child(b_lbl)
	return vbox


func _add_phone_slider(label_text: String, val: float, min_v: float, max_v: float, on_change: Callable) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_subpage_content.add_child(box)
	var lbl := Label.new()
	lbl.text = "%s: %.0f%%" % [label_text, val * 100.0] if max_v <= 1.0 else "%s: %.2fx" % [label_text, val]
	lbl.add_theme_font_size_override("font_size", 13)
	box.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = 0.05
	sl.value = val
	sl.value_changed.connect(func(nv: float) -> void:
		lbl.text = "%s: %.0f%%" % [label_text, nv * 100.0] if max_v <= 1.0 else "%s: %.2fx" % [label_text, nv]
		on_change.call(nv)
	)
	box.add_child(sl)


func _animate_phone_enter() -> void:
	if _phone_tween != null:
		_phone_tween.kill()
	# Puxa o celular de baixo para cima como se estivesse tirando do bolso, desinclinando suavemente.
	_phone_container.pivot_offset = Vector2(_phone_container.size.x * 0.5, _phone_container.size.y * 0.85)
	_phone_container.offset_top = 640.0
	_phone_container.offset_bottom = 640.0
	_phone_container.rotation = deg_to_rad(-8.5)
	_phone_container.modulate.a = 0.45
	_phone_backdrop.modulate.a = 0.0
	_phone_tween = create_tween().set_parallel(true)
	_phone_tween.tween_property(_phone_container, "offset_top", 0.0, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_phone_tween.tween_property(_phone_container, "offset_bottom", 0.0, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_phone_tween.tween_property(_phone_container, "rotation", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_phone_tween.tween_property(_phone_container, "modulate:a", 1.0, 0.18)
	_phone_tween.tween_property(_phone_backdrop, "modulate:a", 1.0, 0.20)


func _animate_phone_exit() -> void:
	if _phone_tween != null:
		_phone_tween.kill()
	_phone_container.pivot_offset = Vector2(_phone_container.size.x * 0.5, _phone_container.size.y * 0.85)
	_phone_tween = create_tween().set_parallel(true)
	_phone_tween.tween_property(_phone_container, "offset_top", 660.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_phone_tween.tween_property(_phone_container, "offset_bottom", 660.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_phone_tween.tween_property(_phone_container, "rotation", deg_to_rad(-8.0), 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_phone_tween.tween_property(_phone_container, "modulate:a", 0.0, 0.18)
	_phone_tween.chain().tween_callback(func() -> void:
		if _state != OverlayState.PHONE:
			_phone_container.visible = false
			_phone_container.rotation = 0.0
	)


func _animate_panel_pop(panel: Control) -> void:
	if panel == null:
		return
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.93, 0.93)
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)


func _wire_all_buttons_in(node: Node) -> void:
	for ch: Node in node.get_children():
		if ch is Button and not ch.has_meta("_juiced"):
			ch.set_meta("_juiced", true)
			_wire_button_juice(ch as Button, 1.03, 0.96)
		_wire_all_buttons_in(ch)


func _wire_button_juice(btn: Button, hover_scale: float = 1.04, press_scale: float = 0.95) -> void:
	if btn == null:
		return
	btn.set_meta("_juiced", true)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.mouse_entered.connect(func() -> void:
		if btn.disabled:
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE * hover_scale, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	btn.mouse_exited.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	btn.button_down.connect(func() -> void:
		if btn.disabled:
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE * press_scale, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	btn.button_up.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween()
		var target_s: float = hover_scale if btn.is_hovered() and not btn.disabled else 1.0
		tw.tween_property(btn, "scale", Vector2.ONE * target_s, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


# ==============================================================================
# 3. MOCHILA / INVENTÁRIO ILIMITADO ([Tab])
# ==============================================================================

func _build_backpack_overlay() -> void:
	_backpack_overlay = ColorRect.new()
	_backpack_overlay.name = "InventoryOverlay"
	_backpack_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backpack_overlay.color = Color(0.02, 0.03, 0.08, 0.62)
	_backpack_overlay.visible = false
	add_child(_backpack_overlay)

	_backpack_panel = PanelContainer.new()
	var panel: PanelContainer = _backpack_panel
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -430.0
	panel.offset_right = 430.0
	panel.offset_top = -290.0
	panel.offset_bottom = 290.0
	_backpack_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)
	hdr.add_child(RetroHudTheme.make_icon("icon_backpack.png", Vector2(36.0, 36.0)))

	var title := Label.new()
	title.text = "MOCHILA — INVENTÁRIO ILIMITADO"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", RetroHudTheme.COL_GOLD)
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "Fechar (Tab / Esc)"
	btn_close.pressed.connect(close_overlay)
	hdr.add_child(btn_close)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	vbox.add_child(bar)

	for cat: Array in [["TODOS", "Todos"], ["CARROS", "Carrinhos"], ["CARTAS", "Cartas"], ["PACOTES", "Pacotes Fechados"]]:
		var cid: String = str(cat[0])
		var b := Button.new()
		b.text = str(cat[1])
		b.pressed.connect(func() -> void:
			_backpack_category = cid
			_rebuild_backpack_view()
		)
		bar.add_child(b)

	_backpack_search_edit = LineEdit.new()
	_backpack_search_edit.placeholder_text = "Buscar item..."
	_backpack_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backpack_search_edit.text_changed.connect(func(t: String) -> void:
		_backpack_search = t.strip_edges().to_lower()
		_rebuild_backpack_view()
	)
	bar.add_child(_backpack_search_edit)

	_backpack_stats_lbl = Label.new()
	_backpack_stats_lbl.add_theme_color_override("font_color", RetroHudTheme.COL_CYAN)
	_backpack_stats_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_backpack_stats_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_backpack_content = VBoxContainer.new()
	_backpack_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backpack_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_backpack_content)


func _rebuild_backpack_view() -> void:
	if _backpack_content == null or GameState == null or GameState.profile == null:
		return
	for ch: Node in _backpack_content.get_children():
		ch.queue_free()

	var prof: PlayerProfile = GameState.profile
	var total_car_units: int = 0
	for cid: Variant in prof.owned_cars.keys():
		total_car_units += int(prof.owned_cars[cid])
	var total_card_units: int = 0
	for kid: Variant in prof.card_inventory.keys():
		total_card_units += int(prof.card_inventory[kid])

	_backpack_stats_lbl.text = "Capacidade: Ilimitada  |  Miniaturas: %d unidades (%d modelos)  |  Cartas: %d  |  Pacotes fechados: 0" % [
		total_car_units, prof.owned_cars.size(), total_card_units
	]

	var shown_count: int = 0

	if _backpack_category in ["TODOS", "CARROS"]:
		for car: CarData in GameState.catalog.cars_list:
			var qty: int = prof.get_car_count(car.id)
			if qty <= 0:
				continue
			if not _backpack_search.is_empty() and not (_backpack_search in car.display_name.to_lower()):
				continue
			shown_count += 1
			var row_panel := PanelContainer.new()
			row_panel.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_app_tile.png", 14, 12, 8))
			_backpack_content.add_child(row_panel)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			row_panel.add_child(row)

			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(24.0, 40.0)
			swatch.color = car.body_color
			row.add_child(swatch)

			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.text = "%s (×%d)  ·  Classe %s  ·  %s  ·  %s\nVel %.0f | Acel %.0f | Curvas %.0f" % [
				car.display_name, qty, car.get_class_label(), car.rarity.capitalize(),
				"ESCANEADO ✓" if prof.is_scanned(car.id) else "NÃO ESCANEADO",
				car.max_speed, car.acceleration, car.handling,
			]
			lbl.add_theme_color_override("font_color", ContentCatalog.get_rarity_color(car.rarity))
			row.add_child(lbl)

			var btn_3d := Button.new()
			btn_3d.text = "Ver 3D"
			var cap_car: CarData = car
			btn_3d.pressed.connect(func() -> void:
				close_overlay()
				inspect_car_3d_requested.emit(cap_car)
			)
			row.add_child(btn_3d)

	if _backpack_category in ["TODOS", "CARTAS"]:
		for card: CardData in GameState.catalog.cards_list:
			var qty: int = prof.get_card_count(card.id)
			if qty <= 0:
				continue
			if not _backpack_search.is_empty() and not (_backpack_search in card.display_name.to_lower()):
				continue
			shown_count += 1
			var row_panel := PanelContainer.new()
			row_panel.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_app_tile.png", 14, 12, 8))
			_backpack_content.add_child(row_panel)

			var lbl := Label.new()
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.text = "CARTA: %s (×%d)  ·  Classe %s  ·  máx. %dx/corrida\n%s" % [
				card.display_name, qty, card.card_class, card.max_uses_per_race, card.description
			]
			lbl.add_theme_color_override("font_color", card.accent_color)
			row_panel.add_child(lbl)

	if _backpack_category == "PACOTES" or shown_count == 0:
		var empty_lbl := Label.new()
		if _backpack_category == "PACOTES":
			empty_lbl.text = "Nenhum pacote fechado na mochila no momento. (Pacotes comprados nas lojas abrem na hora na V1.)"
		else:
			empty_lbl.text = "Nenhum item encontrado com este filtro."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", RetroHudTheme.COL_MUTED)
		_backpack_content.add_child(empty_lbl)
	_wire_all_buttons_in(_backpack_content)


# ==============================================================================
# 4. MAPA AMPLIADO INDEPENDENTE ([M] — FORA DO CELULAR)
# ==============================================================================

func _build_map_overlay() -> void:
	_map_overlay = ColorRect.new()
	_map_overlay.name = "MapOverlay"
	_map_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_overlay.color = Color(0.02, 0.03, 0.08, 0.70)
	_map_overlay.visible = false
	add_child(_map_overlay)

	_map_panel = PanelContainer.new()
	var panel: PanelContainer = _map_panel
	panel.anchor_left = 0.07
	panel.anchor_right = 0.93
	panel.anchor_top = 0.07
	panel.anchor_bottom = 0.93
	_map_overlay.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var title := Label.new()
	title.text = "MAPA DA CIDADE — PACK SHIFT RIVALS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", RetroHudTheme.COL_CYAN)
	hdr.add_child(title)

	var btn_zin := Button.new()
	btn_zin.text = "+"
	btn_zin.custom_minimum_size = Vector2(36.0, 32.0)
	btn_zin.pressed.connect(func() -> void:
		if _full_map != null:
			_full_map.set_zoom(_full_map.zoom_level * 1.25)
	)
	hdr.add_child(btn_zin)

	var btn_zout := Button.new()
	btn_zout.text = "−"
	btn_zout.custom_minimum_size = Vector2(36.0, 32.0)
	btn_zout.pressed.connect(func() -> void:
		if _full_map != null:
			_full_map.set_zoom(_full_map.zoom_level / 1.25)
	)
	hdr.add_child(btn_zout)

	var btn_reset := Button.new()
	btn_reset.text = "Centralizar"
	btn_reset.pressed.connect(func() -> void:
		if _full_map != null:
			_full_map.reset_view()
	)
	hdr.add_child(btn_reset)

	var btn_close := Button.new()
	btn_close.text = "Fechar (M / Esc)"
	btn_close.pressed.connect(close_overlay)
	hdr.add_child(btn_close)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_v.add_child(body)

	# Mapa interativo real da Cidade V3
	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_agenda_cyan.png", 16, 8, 8))
	body.add_child(map_frame)

	_full_map = CityMinimapControl.new()
	_full_map.name = "ExpandedCityMap"
	_full_map.interactive_mode = true
	_full_map.follow_player = false
	_full_map.zoom_level = 1.05
	_full_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_full_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full_map.poi_clicked.connect(_on_map_poi_selected)
	map_frame.add_child(_full_map)

	# Painel lateral de Locais / Legenda / Viagem Rápida
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(276.0, 0.0)
	side.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_app_tile.png", 14, 12, 10))
	body.add_child(side)

	var side_v := VBoxContainer.new()
	side_v.add_theme_constant_override("separation", 8)
	side.add_child(side_v)

	var loc_hdr := Label.new()
	loc_hdr.text = "Locais da Cidade"
	loc_hdr.add_theme_font_size_override("font_size", 16)
	loc_hdr.add_theme_color_override("font_color", RetroHudTheme.COL_GOLD)
	side_v.add_child(loc_hdr)

	var poi_scroll := ScrollContainer.new()
	poi_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_v.add_child(poi_scroll)

	_map_poi_list = VBoxContainer.new()
	_map_poi_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_poi_list.add_theme_constant_override("separation", 5)
	poi_scroll.add_child(_map_poi_list)

	_map_selected_lbl = Label.new()
	_map_selected_lbl.text = "Selecione um local no mapa ou na lista."
	_map_selected_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_selected_lbl.add_theme_font_size_override("font_size", 13)
	_map_selected_lbl.add_theme_color_override("font_color", RetroHudTheme.COL_MUTED)
	side_v.add_child(_map_selected_lbl)

	_map_travel_btn = Button.new()
	_map_travel_btn.text = "Ir para Destino Selecionado"
	_map_travel_btn.disabled = true
	_map_travel_btn.pressed.connect(func() -> void:
		if _selected_map_poi.is_empty():
			return
		var target_pos: Vector3 = _selected_map_poi.get("pos", Vector3.ZERO)
		var target_yaw: float = float(_selected_map_poi.get("yaw", 0.0))
		var target_name: String = str(_selected_map_poi.get("name", "Local"))
		close_overlay()
		travel_requested.emit(target_pos, target_yaw, target_name)
	)
	side_v.add_child(_map_travel_btn)


func _rebuild_map_poi_list() -> void:
	if _map_poi_list == null or _full_map == null:
		return
	for ch: Node in _map_poi_list.get_children():
		ch.queue_free()
	for poi: Dictionary in _full_map.get_pois():
		var btn := Button.new()
		btn.text = "• %s" % str(poi["name"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 13)
		btn.add_theme_color_override("font_color", poi["color"])
		var cap_poi: Dictionary = poi
		btn.pressed.connect(func() -> void: _on_map_poi_selected(cap_poi))
		_map_poi_list.add_child(btn)
	_wire_all_buttons_in(_map_poi_list)


func _on_map_poi_selected(poi: Dictionary) -> void:
	_selected_map_poi = poi
	if _full_map != null:
		_full_map.selected_poi_id = str(poi.get("id", ""))
		_full_map.queue_redraw()
	if _map_selected_lbl != null:
		_map_selected_lbl.text = "Destino: %s" % str(poi.get("name", ""))
		_map_selected_lbl.add_theme_color_override("font_color", RetroHudTheme.COL_GOLD)
	if _map_travel_btn != null:
		_map_travel_btn.disabled = false


func _select_map_poi_by_name(query: String) -> void:
	if _full_map == null:
		return
	var low_q: String = query.to_lower()
	for poi: Dictionary in _full_map.get_pois():
		if low_q in str(poi["name"]).to_lower():
			_on_map_poi_selected(poi)
			var p3: Vector3 = poi["pos"]
			_full_map.pan_world_offset = Vector2(p3.x, p3.z) * 0.45
			_full_map.set_zoom(1.35)
			return


func _make_keycap(key_text: String, font_size: int = 14) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_keycap.png", 10, 8, 2, Color(0.08, 0.11, 0.24, 0.98), RetroHudTheme.COL_GOLD))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = key_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", RetroHudTheme.COL_GOLD)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(lbl)
	return pc


func _play_click() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("click")
