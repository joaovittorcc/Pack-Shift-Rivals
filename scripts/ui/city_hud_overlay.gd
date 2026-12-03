class_name CityHudOverlay
extends Control

## HUD de Exploração Street Rivals + Celular (Home & 8 Apps) + Mochila [Tab] + Mapa [M].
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

# Controle de aviso de objetivo novo ("Novo objetivo!")
var _last_objective_signature: String = ""
var _seen_objective_signature: String = ""
var _objective_hint_unread: bool = false

const VIGNETTE_SHADER_CODE: String = """
shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.24;
uniform float softness : hint_range(0.1, 1.0) = 0.64;
uniform vec4 tint_color : source_color = vec4(0.04, 0.04, 0.06, 1.0);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.18, 1.0));
	float vig = smoothstep(0.34, 0.34 + softness, dist);
	COLOR = vec4(tint_color.rgb, vig * intensity);
}
"""

# Nós da HUD de exploração
var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial
var _hud_layer: Control
var _bottom_right_anchor: Control
var _minimap: CityMinimapControl
var _clock_weather_icon: TextureRect
var _lbl_clock: Label
var _lbl_clock_date: Label
var _objective_hint_panel: PanelContainer
var _lbl_objective_desc: Label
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
var _backpack_cat_buttons: Dictionary = {}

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
	theme = StreetRivalsTheme.create_theme()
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
		var target: float = lerpf(0.24, 0.44, clampf(sprint_01, 0.0, 1.0))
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
		_vignette_mat.set_shader_parameter("intensity", 0.24)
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
	var is_night: bool = false
	if sky_controller != null:
		hhmm = sky_controller.get_clock_hhmm()
		date_parts = sky_controller.get_game_date_parts()
		var t_val: Variant = sky_controller.get("time_of_day")
		if t_val != null:
			var hr: float = fposmod(float(t_val), 24.0)
			is_night = (hr < 6.0 or hr >= 18.2)
	if _lbl_clock != null:
		_lbl_clock.text = hhmm
	if _lbl_clock_date != null:
		_lbl_clock_date.text = "%s, %s %s" % [
			str(date_parts.get("weekday", "SÁB")).to_upper(),
			str(date_parts.get("day", "28")),
			str(date_parts.get("month", "NOV")).to_upper(),
		]
	if _clock_weather_icon != null:
		var icon_name: String = "icon_moon.png" if is_night else "icon_sun.png"
		var desired_tex: Texture2D = StreetRivalsTheme.get_tex(icon_name)
		if desired_tex != null and _clock_weather_icon.texture != desired_tex:
			_clock_weather_icon.texture = desired_tex
	if _lbl_phone_status_clock != null:
		_lbl_phone_status_clock.text = hhmm
	if _lbl_agenda_weekday != null:
		_lbl_agenda_weekday.text = str(date_parts.get("weekday", "SÁB")).to_upper()
	if _lbl_agenda_day != null:
		_lbl_agenda_day.text = str(date_parts.get("day", "28"))
	if _lbl_agenda_month != null:
		_lbl_agenda_month.text = str(date_parts.get("month", "NOV")).to_upper()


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
	if _lbl_objective_desc != null:
		var first_obj: Dictionary = objs[0]
		var desc_txt: String = str(first_obj.get("description", first_obj.get("title", "Confira suas missões.")))
		if desc_txt.length() > 74:
			desc_txt = desc_txt.substr(0, 71).strip_edges() + "..."
		_lbl_objective_desc.text = desc_txt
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
# 1. CONSTRUÇÃO DA HUD DE EXPLORAÇÃO (Estilo Street Rivals)
# ==============================================================================

func _build_exploration_hud() -> void:
	_hud_layer = Control.new()
	_hud_layer.name = "ExplorationHUD"
	_hud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_layer)

	# --- SUPERIOR ESQUERDO: Minimapa REDONDO + Placa Relógio/Data ao lado + Card Objetivo abaixo ---
	var tl_stack := VBoxContainer.new()
	tl_stack.name = "TopLeftStack"
	tl_stack.anchor_left = 0.0
	tl_stack.anchor_top = 0.0
	tl_stack.offset_left = 14.0
	tl_stack.offset_top = 12.0
	tl_stack.add_theme_constant_override("separation", 10)
	tl_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(tl_stack)

	var top_left_row := HBoxContainer.new()
	top_left_row.add_theme_constant_override("separation", 8)
	top_left_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_left_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_stack.add_child(top_left_row)

	# Container do Minimapa REDONDO (172x172) com anel metálico, quadriculado, risco vermelho e selo N
	var ring_sz: float = 172.0
	var minimap_holder := Control.new()
	minimap_holder.name = "Minimap"
	minimap_holder.custom_minimum_size = Vector2(ring_sz, ring_sz)
	minimap_holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	minimap_holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	minimap_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_row.add_child(minimap_holder)

	# Máscara circular real via Panel com clip_children = CLIP_CHILDREN_ONLY
	var circle_clip := Panel.new()
	circle_clip.name = "MinimapCircleMask"
	var cx: float = ring_sz * 0.52
	var cy: float = ring_sz * 0.52
	var r_in: float = ring_sz * 0.394
	circle_clip.position = Vector2(cx - r_in, cy - r_in)
	circle_clip.size = Vector2(r_in * 2.0, r_in * 2.0)
	circle_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	circle_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mask_sb := StyleBoxFlat.new()
	mask_sb.bg_color = Color.WHITE
	mask_sb.set_corner_radius_all(int(ceil(r_in)) + 4)
	mask_sb.anti_aliasing = true
	mask_sb.anti_aliasing_size = 1.2
	circle_clip.add_theme_stylebox_override("panel", mask_sb)
	minimap_holder.add_child(circle_clip)

	_minimap = CityMinimapControl.new()
	_minimap.name = "MinimapCanvas"
	_minimap.interactive_mode = false
	_minimap.follow_player = true
	_minimap.zoom_level = 2.0
	_minimap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	circle_clip.add_child(_minimap)

	var minimap_ring := TextureRect.new()
	minimap_ring.name = "MinimapFrame"
	minimap_ring.texture = StreetRivalsTheme.get_tex("minimap_ring.png")
	minimap_ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	minimap_ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap_ring.stretch_mode = TextureRect.STRETCH_SCALE
	minimap_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	minimap_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_holder.add_child(minimap_ring)

	# Placa do Relógio + Sol/Lua + Data à direita do minimapa (igual à referência!)
	var clock_wrap := VBoxContainer.new()
	clock_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	clock_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_row.add_child(clock_wrap)

	var clock_spacer := Control.new()
	clock_spacer.custom_minimum_size = Vector2(0.0, 12.0)
	clock_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_wrap.add_child(clock_spacer)

	var clock_panel := PanelContainer.new()
	clock_panel.name = "Clock"
	clock_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	clock_panel.custom_minimum_size = Vector2(154.0, 62.0)
	clock_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_hud_plate_style(14.0, 8.0))
	clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_wrap.add_child(clock_panel)

	var clock_row := HBoxContainer.new()
	clock_row.add_theme_constant_override("separation", 10)
	clock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_panel.add_child(clock_row)

	_clock_weather_icon = StreetRivalsTheme.make_icon("icon_sun.png", Vector2(36.0, 36.0))
	clock_row.add_child(_clock_weather_icon)

	var clock_text_col := VBoxContainer.new()
	clock_text_col.add_theme_constant_override("separation", -4)
	clock_text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_row.add_child(clock_text_col)

	_lbl_clock = Label.new()
	_lbl_clock.text = "10:30"
	_lbl_clock.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	_lbl_clock.add_theme_font_size_override("font_size", 28)
	_lbl_clock.add_theme_color_override("font_color", Color.WHITE)
	_lbl_clock.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 1.0))
	_lbl_clock.add_theme_constant_override("outline_size", 3)
	clock_text_col.add_child(_lbl_clock)

	_lbl_clock_date = Label.new()
	_lbl_clock_date.text = "SÁB, 28 NOV"
	_lbl_clock_date.add_theme_font_override("font", StreetRivalsTheme.get_font())
	_lbl_clock_date.add_theme_font_size_override("font_size", 13)
	_lbl_clock_date.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
	clock_text_col.add_child(_lbl_clock_date)

	# Card de Objetivo Novo: faixa amarela "Novo objetivo!" + corpo preto com descrição e [J]
	_objective_hint_panel = PanelContainer.new()
	_objective_hint_panel.name = "ObjectiveHint"
	_objective_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_objective_hint_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_objective_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_stack.add_child(_objective_hint_panel)

	var obj_col := VBoxContainer.new()
	obj_col.add_theme_constant_override("separation", -3)
	obj_col.custom_minimum_size = Vector2(256.0, 0.0)
	obj_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_hint_panel.add_child(obj_col)

	var yellow_hdr := PanelContainer.new()
	yellow_hdr.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	yellow_hdr.add_theme_stylebox_override("panel", StreetRivalsTheme.make_alert_yellow_style(12.0, 4.0))
	yellow_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_col.add_child(yellow_hdr)

	var yh_row := HBoxContainer.new()
	yh_row.add_theme_constant_override("separation", 8)
	yh_row.alignment = BoxContainer.ALIGNMENT_CENTER
	yh_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	yellow_hdr.add_child(yh_row)

	var bang_lbl := Label.new()
	bang_lbl.text = "!"
	bang_lbl.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	bang_lbl.add_theme_font_size_override("font_size", 22)
	bang_lbl.add_theme_color_override("font_color", Color(0.05, 0.05, 0.07, 1.0))
	bang_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	yh_row.add_child(bang_lbl)

	var lbl_new_obj := Label.new()
	lbl_new_obj.text = "Novo objetivo!"
	lbl_new_obj.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	lbl_new_obj.add_theme_font_size_override("font_size", 19)
	lbl_new_obj.add_theme_color_override("font_color", Color(0.05, 0.05, 0.07, 1.0))
	lbl_new_obj.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	yh_row.add_child(lbl_new_obj)

	yh_row.add_child(_make_keycap("J", 13))

	var obj_body := PanelContainer.new()
	obj_body.custom_minimum_size = Vector2(256.0, 0.0)
	obj_body.add_theme_stylebox_override("panel", StreetRivalsTheme.make_hud_plate_style(14.0, 9.0))
	obj_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_col.add_child(obj_body)

	var ob_row := HBoxContainer.new()
	ob_row.add_theme_constant_override("separation", 8)
	ob_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_body.add_child(ob_row)

	_lbl_objective_desc = Label.new()
	_lbl_objective_desc.text = "Confira suas missões no celular."
	_lbl_objective_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_objective_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_objective_desc.add_theme_font_override("font", StreetRivalsTheme.get_body_italic_font())
	_lbl_objective_desc.add_theme_font_size_override("font_size", 14)
	_lbl_objective_desc.add_theme_color_override("font_color", Color.WHITE)
	ob_row.add_child(_lbl_objective_desc)

	var chev_lbl := Label.new()
	chev_lbl.text = "»"
	chev_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	chev_lbl.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	chev_lbl.add_theme_font_size_override("font_size", 20)
	chev_lbl.add_theme_color_override("font_color", StreetRivalsTheme.RED_LT)
	ob_row.add_child(chev_lbl)

	# --- SUPERIOR DIREITO: Placa MOEDAS com medalhão dourado sobreposto ---
	var balance_anchor := Control.new()
	balance_anchor.name = "Balance"
	balance_anchor.anchor_left = 1.0
	balance_anchor.anchor_right = 1.0
	balance_anchor.anchor_top = 0.0
	balance_anchor.offset_left = -280.0
	balance_anchor.offset_right = -18.0
	balance_anchor.offset_top = 16.0
	balance_anchor.offset_bottom = 72.0
	balance_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(balance_anchor)

	var bal_align := HBoxContainer.new()
	bal_align.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bal_align.alignment = BoxContainer.ALIGNMENT_END
	bal_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance_anchor.add_child(bal_align)

	var bal_group := HBoxContainer.new()
	bal_group.add_theme_constant_override("separation", -18)
	bal_group.alignment = BoxContainer.ALIGNMENT_CENTER
	bal_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bal_align.add_child(bal_group)

	var coin_wrap := Control.new()
	coin_wrap.custom_minimum_size = Vector2(48.0, 48.0)
	coin_wrap.z_index = 1
	coin_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bal_group.add_child(coin_wrap)

	var coin_ic := StreetRivalsTheme.make_icon("icon_coin.png", Vector2(48.0, 48.0))
	coin_ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coin_wrap.add_child(coin_ic)

	var balance_panel := PanelContainer.new()
	balance_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bal_sb: StyleBox = StreetRivalsTheme.make_hud_plate_style(18.0, 7.0)
	bal_sb.content_margin_left = 26.0
	bal_sb.content_margin_right = 20.0
	balance_panel.add_theme_stylebox_override("panel", bal_sb)
	balance_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bal_group.add_child(balance_panel)

	var bal_row := HBoxContainer.new()
	bal_row.add_theme_constant_override("separation", 8)
	bal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bal_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance_panel.add_child(bal_row)

	var lbl_moedas := Label.new()
	lbl_moedas.text = "MOEDAS:"
	lbl_moedas.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	lbl_moedas.add_theme_font_size_override("font_size", 22)
	lbl_moedas.add_theme_color_override("font_color", Color.WHITE)
	lbl_moedas.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 1.0))
	lbl_moedas.add_theme_constant_override("outline_size", 3)
	bal_row.add_child(lbl_moedas)

	_lbl_coins_val = Label.new()
	_lbl_coins_val.text = "150"
	_lbl_coins_val.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	_lbl_coins_val.add_theme_font_size_override("font_size", 25)
	_lbl_coins_val.add_theme_color_override("font_color", StreetRivalsTheme.GOLD)
	_lbl_coins_val.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 1.0))
	_lbl_coins_val.add_theme_constant_override("outline_size", 3)
	bal_row.add_child(_lbl_coins_val)

	# --- INFERIOR DIREITO: Mochila (Tab) + Topo do Celular Street Rivals (PhonePeek) ---
	_bottom_right_anchor = Control.new()
	var br_anchor: Control = _bottom_right_anchor
	br_anchor.name = "BottomRightAnchor"
	br_anchor.anchor_left = 1.0
	br_anchor.anchor_right = 1.0
	br_anchor.anchor_top = 1.0
	br_anchor.anchor_bottom = 1.0
	br_anchor.offset_left = -268.0
	br_anchor.offset_right = 0.0
	br_anchor.offset_top = -152.0
	br_anchor.offset_bottom = 0.0
	br_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(br_anchor)

	var pack_holder := VBoxContainer.new()
	pack_holder.name = "BackpackShortcut"
	pack_holder.position = Vector2(18.0, 46.0)
	pack_holder.add_theme_constant_override("separation", -6)
	pack_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	pack_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_anchor.add_child(pack_holder)

	_backpack_shortcut_btn = Button.new()
	_backpack_shortcut_btn.custom_minimum_size = Vector2(68.0, 68.0)
	_backpack_shortcut_btn.tooltip_text = "Abrir Mochila (Tab)"
	_backpack_shortcut_btn.focus_mode = Control.FOCUS_NONE
	_backpack_shortcut_btn.add_theme_stylebox_override("normal", StreetRivalsTheme.make_card_style(false, 8.0, 8.0))
	_backpack_shortcut_btn.add_theme_stylebox_override("hover", StreetRivalsTheme.make_card_style(true, 8.0, 8.0))
	_backpack_shortcut_btn.pressed.connect(toggle_backpack)
	_wire_button_juice(_backpack_shortcut_btn, 1.08, 0.92)
	pack_holder.add_child(_backpack_shortcut_btn)

	var bp_icon_center := CenterContainer.new()
	bp_icon_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bp_icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backpack_shortcut_btn.add_child(bp_icon_center)
	bp_icon_center.add_child(StreetRivalsTheme.make_icon("icon_backpack.png", Vector2(44.0, 44.0)))

	var tab_wrap := CenterContainer.new()
	tab_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pack_holder.add_child(tab_wrap)
	tab_wrap.add_child(_make_keycap("Tab", 13))

	# Topo inclinado do Celular moderno (PhonePeek)
	_phone_peek_wrap = Control.new()
	_phone_peek_wrap.name = "PhonePeek"
	_phone_peek_wrap.position = Vector2(106.0, 24.0)
	_phone_peek_wrap.size = Vector2(154.0, 152.0)
	_phone_peek_wrap.rotation = deg_to_rad(-8.0)
	_phone_peek_wrap.pivot_offset = Vector2(77.0, 120.0)
	_phone_peek_base_y = _phone_peek_wrap.position.y
	br_anchor.add_child(_phone_peek_wrap)

	var peek_bezel := TextureRect.new()
	peek_bezel.texture = StreetRivalsTheme.get_tex("frame_phone_bezel.png")
	peek_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	peek_bezel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	peek_bezel.stretch_mode = TextureRect.STRETCH_SCALE
	peek_bezel.position = Vector2(0.0, 0.0)
	peek_bezel.size = Vector2(154.0, 252.0)
	peek_bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_peek_wrap.add_child(peek_bezel)

	var peek_wall := TextureRect.new()
	peek_wall.texture = StreetRivalsTheme.get_tex("phone_wallpaper.png")
	peek_wall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	peek_wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	peek_wall.stretch_mode = TextureRect.STRETCH_SCALE
	peek_wall.position = Vector2(8.0, 8.0)
	peek_wall.size = Vector2(138.0, 236.0)
	peek_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_peek_wrap.add_child(peek_wall)

	var peek_logo := StreetRivalsTheme.make_icon("logo_street_rivals.png", Vector2(114.0, 52.0))
	peek_logo.position = Vector2(20.0, 38.0)
	peek_logo.size = Vector2(114.0, 52.0)
	_phone_peek_wrap.add_child(peek_logo)

	var peek_status := HBoxContainer.new()
	peek_status.position = Vector2(16.0, 16.0)
	peek_status.size = Vector2(122.0, 14.0)
	peek_status.alignment = BoxContainer.ALIGNMENT_END
	peek_status.add_theme_constant_override("separation", 4)
	peek_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_peek_wrap.add_child(peek_status)
	peek_status.add_child(StreetRivalsTheme.make_icon("icon_signal.png", Vector2(14.0, 11.0)))
	peek_status.add_child(StreetRivalsTheme.make_icon("icon_battery.png", Vector2(20.0, 11.0)))

	var p_key := _make_keycap("P", 13)
	p_key.position = Vector2(60.0, 96.0)
	_phone_peek_wrap.add_child(p_key)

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
		tw.tween_property(_phone_peek_wrap, "rotation", deg_to_rad(-3.5), 0.14).set_trans(Tween.TRANS_CUBIC)
	)
	_phone_peek_btn.mouse_exited.connect(func() -> void:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_phone_peek_wrap, "position:y", _phone_peek_base_y, 0.14).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(_phone_peek_wrap, "rotation", deg_to_rad(-8.0), 0.14).set_trans(Tween.TRANS_CUBIC)
	)
	_phone_peek_wrap.add_child(_phone_peek_btn)


# ==============================================================================
# 2. CELULAR MODERNO STREET RIVALS (Fiel à imagem de referência!)
# ==============================================================================

func _build_phone_overlay() -> void:
	_phone_backdrop = ColorRect.new()
	_phone_backdrop.name = "PhoneBackdrop"
	_phone_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phone_backdrop.color = Color(0.01, 0.015, 0.03, 0.36)
	_phone_backdrop.visible = false
	_phone_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close_overlay()
	)
	add_child(_phone_backdrop)

	# Smartphone ancorado à direita com folga limpa abaixo da placa MOEDAS
	_phone_backdrop.z_index = 8
	_phone_container = Control.new()
	_phone_container.name = "PhoneOverlay"
	_phone_container.z_index = 10
	_phone_container.anchor_left = 1.0
	_phone_container.anchor_right = 1.0
	_phone_container.anchor_top = 0.115
	_phone_container.anchor_bottom = 0.97
	_phone_container.offset_left = -396.0
	_phone_container.offset_right = -24.0
	_phone_container.offset_top = 0.0
	_phone_container.offset_bottom = 0.0
	_phone_container.visible = false
	add_child(_phone_container)

	# Moldura metálica do smartphone (PNG 4x supersampled com ilha dinâmica e botões laterais)
	var bezel := TextureRect.new()
	bezel.name = "PhoneBezel"
	bezel.texture = StreetRivalsTheme.get_tex("frame_phone_bezel.png")
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bezel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bezel.stretch_mode = TextureRect.STRETCH_SCALE
	bezel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bezel.mouse_filter = Control.MOUSE_FILTER_STOP
	_phone_container.add_child(bezel)

	# Papel de parede Street Rivals (skyline + riscos vermelhos + quadriculado)
	var wall := TextureRect.new()
	wall.name = "PhoneWallpaper"
	wall.texture = StreetRivalsTheme.get_tex("phone_wallpaper.png")
	wall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.stretch_mode = TextureRect.STRETCH_SCALE
	wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wall.offset_left = 17.0
	wall.offset_right = -17.0
	wall.offset_top = 18.0
	wall.offset_bottom = -18.0
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_container.add_child(wall)

	# Re-desenha a ilha dinâmica discretamente por cima do papel de parede
	var notch := PanelContainer.new()
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = Color(0.02, 0.025, 0.035, 1.0)
	n_sb.border_color = Color(0.18, 0.20, 0.25, 0.85)
	n_sb.set_border_width_all(1)
	n_sb.set_corner_radius_all(8)
	notch.add_theme_stylebox_override("panel", n_sb)
	notch.anchor_left = 0.5
	notch.anchor_right = 0.5
	notch.offset_left = -46.0
	notch.offset_right = 46.0
	notch.offset_top = 24.0
	notch.offset_bottom = 39.0
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_container.add_child(notch)

	# Área interna útil da tela do celular
	var screen_margin := MarginContainer.new()
	screen_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_margin.add_theme_constant_override("margin_left", 24)
	screen_margin.add_theme_constant_override("margin_right", 24)
	screen_margin.add_theme_constant_override("margin_top", 44)
	screen_margin.add_theme_constant_override("margin_bottom", 24)
	_phone_container.add_child(screen_margin)

	var screen_root := VBoxContainer.new()
	screen_root.add_theme_constant_override("separation", 8)
	screen_margin.add_child(screen_root)

	# --- StatusBar (Sinal + PSR + Wi-Fi | Relógio | 100% + Bateria verde) ---
	var status_bar := HBoxContainer.new()
	status_bar.name = "StatusBar"
	status_bar.add_theme_constant_override("separation", 6)
	screen_root.add_child(status_bar)

	var st_left := HBoxContainer.new()
	st_left.add_theme_constant_override("separation", 5)
	st_left.alignment = BoxContainer.ALIGNMENT_BEGIN
	st_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_bar.add_child(st_left)
	st_left.add_child(StreetRivalsTheme.make_icon("icon_signal.png", Vector2(16.0, 13.0)))
	var lbl_psr := Label.new()
	lbl_psr.text = "PSR"
	lbl_psr.add_theme_font_override("font", StreetRivalsTheme.get_body_font())
	lbl_psr.add_theme_font_size_override("font_size", 13)
	lbl_psr.add_theme_color_override("font_color", Color.WHITE)
	st_left.add_child(lbl_psr)
	st_left.add_child(StreetRivalsTheme.make_icon("icon_wifi.png", Vector2(16.0, 13.0)))

	_lbl_phone_status_clock = Label.new()
	_lbl_phone_status_clock.text = "10:30"
	_lbl_phone_status_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_phone_status_clock.add_theme_font_override("font", StreetRivalsTheme.get_body_font())
	_lbl_phone_status_clock.add_theme_font_size_override("font_size", 14)
	_lbl_phone_status_clock.add_theme_color_override("font_color", Color.WHITE)
	status_bar.add_child(_lbl_phone_status_clock)

	var st_right := HBoxContainer.new()
	st_right.add_theme_constant_override("separation", 5)
	st_right.alignment = BoxContainer.ALIGNMENT_END
	st_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_bar.add_child(st_right)
	var lbl_bat := Label.new()
	lbl_bat.text = "100%"
	lbl_bat.add_theme_font_override("font", StreetRivalsTheme.get_body_font())
	lbl_bat.add_theme_font_size_override("font_size", 13)
	lbl_bat.add_theme_color_override("font_color", Color.WHITE)
	st_right.add_child(lbl_bat)
	st_right.add_child(StreetRivalsTheme.make_icon("icon_battery.png", Vector2(24.0, 13.0)))

	# --- Corpo alternável (HomeScreen vs PageRouter Subpage) ---
	_phone_screen_body = Control.new()
	_phone_screen_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_root.add_child(_phone_screen_body)

	_build_phone_home_screen()
	_build_phone_subpage_shell()

	# --- Barra Home moderna branca na base ---
	var footer_wrap := CenterContainer.new()
	footer_wrap.custom_minimum_size = Vector2(0.0, 12.0)
	footer_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(footer_wrap)

	var home_bar := Panel.new()
	home_bar.custom_minimum_size = Vector2(92.0, 4.0)
	var hb_sb := StyleBoxFlat.new()
	hb_sb.bg_color = Color(0.95, 0.96, 0.98, 0.92)
	hb_sb.set_corner_radius_all(3)
	home_bar.add_theme_stylebox_override("panel", hb_sb)
	home_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_wrap.add_child(home_bar)


func _build_phone_home_screen() -> void:
	_home_view = VBoxContainer.new()
	_home_view.name = "HomeScreen"
	_home_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home_view.add_theme_constant_override("separation", 10)
	_phone_screen_body.add_child(_home_view)

	# Cabeçalho com o logo PACK SHIFT RIVALS (coroa + inclinado) sobre o papel de parede com skyline e risco vermelho
	var header_box := CenterContainer.new()
	header_box.custom_minimum_size = Vector2(0.0, 84.0)
	header_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_view.add_child(header_box)

	var logo_tr := StreetRivalsTheme.make_icon("logo_street_rivals.png", Vector2(208.0, 84.0))
	header_box.add_child(logo_tr)

	# Cartão horizontal de AGENDA em destaque (moldura metálica + detalhe vermelho)
	var agenda_btn := Button.new()
	agenda_btn.name = "AgendaCard"
	agenda_btn.custom_minimum_size = Vector2(0.0, 86.0)
	agenda_btn.add_theme_stylebox_override("normal", StreetRivalsTheme.make_agenda_style(12.0, 8.0))
	agenda_btn.add_theme_stylebox_override("hover", StreetRivalsTheme.make_card_style(true, 12.0, 8.0))
	agenda_btn.add_theme_stylebox_override("focus", StreetRivalsTheme.make_card_style(true, 12.0, 8.0))
	agenda_btn.add_theme_stylebox_override("pressed", StreetRivalsTheme.make_ninepatch_box("btn_pressed_9patch.png", 20.0, 12.0, 8.0))
	agenda_btn.pressed.connect(func() -> void:
		_play_click()
		_navigate_phone("agenda")
	)
	_wire_button_juice(agenda_btn, 1.03, 0.96)
	_home_view.add_child(agenda_btn)

	var ag_margin := MarginContainer.new()
	ag_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ag_margin.add_theme_constant_override("margin_left", 14)
	ag_margin.add_theme_constant_override("margin_right", 14)
	ag_margin.add_theme_constant_override("margin_top", 10)
	ag_margin.add_theme_constant_override("margin_bottom", 10)
	ag_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	agenda_btn.add_child(ag_margin)

	var ag_row := HBoxContainer.new()
	ag_row.add_theme_constant_override("separation", 10)
	ag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ag_margin.add_child(ag_row)

	ag_row.add_child(StreetRivalsTheme.make_icon("icon_agenda.png", Vector2(46.0, 46.0)))

	var ag_info := VBoxContainer.new()
	ag_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ag_info.alignment = BoxContainer.ALIGNMENT_CENTER
	ag_info.add_theme_constant_override("separation", 1)
	ag_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ag_row.add_child(ag_info)

	var ag_title := Label.new()
	ag_title.text = "Agenda"
	ag_title.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	ag_title.add_theme_font_size_override("font_size", 23)
	ag_title.add_theme_color_override("font_color", Color.WHITE)
	ag_info.add_child(ag_title)

	var ag_sub := Label.new()
	ag_sub.text = "Próximos eventos,\ncampeonatos e objetivos."
	ag_sub.add_theme_font_override("font", StreetRivalsTheme.get_body_font())
	ag_sub.add_theme_font_size_override("font_size", 11)
	ag_sub.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
	ag_info.add_child(ag_sub)

	var div2 := ColorRect.new()
	div2.color = Color(0.75, 0.78, 0.84, 0.35)
	div2.custom_minimum_size = Vector2(1.5, 56.0)
	div2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	div2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ag_row.add_child(div2)

	var ag_date := VBoxContainer.new()
	ag_date.custom_minimum_size = Vector2(46.0, 0.0)
	ag_date.alignment = BoxContainer.ALIGNMENT_CENTER
	ag_date.add_theme_constant_override("separation", -4)
	ag_date.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ag_row.add_child(ag_date)

	_lbl_agenda_weekday = Label.new()
	_lbl_agenda_weekday.text = "SÁB"
	_lbl_agenda_weekday.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_agenda_weekday.add_theme_font_override("font", StreetRivalsTheme.get_font())
	_lbl_agenda_weekday.add_theme_font_size_override("font_size", 13)
	_lbl_agenda_weekday.add_theme_color_override("font_color", StreetRivalsTheme.CREAM)
	ag_date.add_child(_lbl_agenda_weekday)

	_lbl_agenda_day = Label.new()
	_lbl_agenda_day.text = "28"
	_lbl_agenda_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_agenda_day.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	_lbl_agenda_day.add_theme_font_size_override("font_size", 28)
	_lbl_agenda_day.add_theme_color_override("font_color", Color.WHITE)
	ag_date.add_child(_lbl_agenda_day)

	_lbl_agenda_month = Label.new()
	_lbl_agenda_month.text = "NOV"
	_lbl_agenda_month.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_agenda_month.add_theme_font_override("font", StreetRivalsTheme.get_font())
	_lbl_agenda_month.add_theme_font_size_override("font_size", 13)
	_lbl_agenda_month.add_theme_color_override("font_color", StreetRivalsTheme.CREAM)
	ag_date.add_child(_lbl_agenda_month)

	# --- Grade 3 × 2 exata da referência (6 apps oficiais) ---
	var grid := GridContainer.new()
	grid.name = "AppGrid"
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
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
		tile.custom_minimum_size = Vector2(92.0, 96.0)
		tile.add_theme_stylebox_override("normal", StreetRivalsTheme.make_card_style(false, 6.0, 6.0))
		tile.add_theme_stylebox_override("hover", StreetRivalsTheme.make_card_style(true, 6.0, 6.0))
		tile.add_theme_stylebox_override("focus", StreetRivalsTheme.make_card_style(true, 6.0, 6.0))
		tile.add_theme_stylebox_override("pressed", StreetRivalsTheme.make_ninepatch_box("btn_pressed_9patch.png", 20.0, 6.0, 6.0))
		tile.pressed.connect(func() -> void:
			_play_click()
			_navigate_phone(app_id)
		)
		_wire_button_juice(tile, 1.05, 0.93)
		grid.add_child(tile)

		var vbox := VBoxContainer.new()
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 5)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(vbox)

		var icon_center := CenterContainer.new()
		icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(icon_center)
		icon_center.add_child(StreetRivalsTheme.make_icon(str(app["icon"]), Vector2(46.0, 46.0)))

		var lbl := Label.new()
		lbl.text = str(app["label"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_override("font", StreetRivalsTheme.get_font())
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(lbl)

		if bool(app.get("badge", false)):
			_msg_badge_panel = Control.new()
			_msg_badge_panel.name = "UnreadBadge"
			_msg_badge_panel.anchor_left = 1.0
			_msg_badge_panel.anchor_right = 1.0
			_msg_badge_panel.anchor_top = 0.0
			_msg_badge_panel.offset_left = -26.0
			_msg_badge_panel.offset_right = 2.0
			_msg_badge_panel.offset_top = -4.0
			_msg_badge_panel.offset_bottom = 24.0
			_msg_badge_panel.visible = false
			_msg_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(_msg_badge_panel)

			var b_bg := TextureRect.new()
			b_bg.texture = StreetRivalsTheme.get_tex("badge_red.png")
			b_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			b_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			b_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			b_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_msg_badge_panel.add_child(b_bg)

			_lbl_msg_badge = Label.new()
			_lbl_msg_badge.text = "0"
			_lbl_msg_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_lbl_msg_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_lbl_msg_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_lbl_msg_badge.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
			_lbl_msg_badge.add_theme_font_size_override("font_size", 15)
			_lbl_msg_badge.add_theme_color_override("font_color", Color.WHITE)
			_lbl_msg_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_msg_badge_panel.add_child(_lbl_msg_badge)

	# --- Barra inferior full-width ESTATÍSTICAS com ícone de barras (igual à referência!) ---
	var stats_button := Button.new()
	stats_button.name = "App_estatisticas"
	stats_button.custom_minimum_size = Vector2(0.0, 46.0)
	stats_button.add_theme_stylebox_override("normal", StreetRivalsTheme.make_agenda_style(12.0, 6.0))
	stats_button.add_theme_stylebox_override("hover", StreetRivalsTheme.make_card_style(true, 12.0, 6.0))
	stats_button.add_theme_stylebox_override("focus", StreetRivalsTheme.make_card_style(true, 12.0, 6.0))
	stats_button.add_theme_stylebox_override("pressed", StreetRivalsTheme.make_ninepatch_box("btn_pressed_9patch.png", 20.0, 12.0, 6.0))
	stats_button.pressed.connect(func() -> void:
		_play_click()
		_navigate_phone("estatisticas")
	)
	_wire_button_juice(stats_button, 1.03, 0.96)
	_home_view.add_child(stats_button)

	var st_center := CenterContainer.new()
	st_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	st_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_button.add_child(st_center)

	var st_row := HBoxContainer.new()
	st_row.add_theme_constant_override("separation", 10)
	st_row.alignment = BoxContainer.ALIGNMENT_CENTER
	st_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_center.add_child(st_row)
	st_row.add_child(StreetRivalsTheme.make_icon("icon_statistics.png", Vector2(24.0, 24.0)))

	var lbl_stats := Label.new()
	lbl_stats.text = "Estatísticas"
	lbl_stats.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	lbl_stats.add_theme_font_size_override("font_size", 20)
	lbl_stats.add_theme_color_override("font_color", Color.WHITE)
	lbl_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_row.add_child(lbl_stats)


func _build_phone_subpage_shell() -> void:
	_subpage_view = VBoxContainer.new()
	_subpage_view.name = "PageRouter"
	_subpage_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_subpage_view.add_theme_constant_override("separation", 10)
	_subpage_view.visible = false
	_phone_screen_body.add_child(_subpage_view)

	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", StreetRivalsTheme.make_hud_plate_style(10.0, 6.0))
	_subpage_view.add_child(top_bar)

	var tb_row := HBoxContainer.new()
	tb_row.add_theme_constant_override("separation", 8)
	tb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(tb_row)

	var btn_back := Button.new()
	btn_back.custom_minimum_size = Vector2(38.0, 32.0)
	btn_back.add_theme_stylebox_override("normal", StreetRivalsTheme.make_keycap_style(6.0, 4.0))
	btn_back.add_theme_stylebox_override("hover", StreetRivalsTheme.make_card_style(true, 6.0, 4.0))
	btn_back.pressed.connect(func() -> void:
		_play_click()
		_navigate_phone("home")
	)
	_wire_button_juice(btn_back, 1.08, 0.90)
	tb_row.add_child(btn_back)

	var back_c := CenterContainer.new()
	back_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_back.add_child(back_c)
	back_c.add_child(StreetRivalsTheme.make_icon("icon_back.png", Vector2(18.0, 18.0)))

	_subpage_icon = StreetRivalsTheme.make_icon("icon_agenda.png", Vector2(26.0, 26.0))
	tb_row.add_child(_subpage_icon)

	_subpage_title = Label.new()
	_subpage_title.text = "App"
	_subpage_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subpage_title.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	_subpage_title.add_theme_font_size_override("font_size", 20)
	_subpage_title.add_theme_color_override("font_color", Color.WHITE)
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
		target.scale = Vector2(0.94, 0.94)
		target.modulate.a = 0.0
		_page_tween.tween_property(target, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_page_tween.tween_property(target, "modulate:a", 1.0, 0.15)
	else:
		target.scale = Vector2(0.90, 0.90)
		target.modulate.a = 0.0
		_page_tween.tween_property(target, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_page_tween.tween_property(target, "modulate:a", 1.0, 0.15)
		var idx: int = 0
		for ch: Node in _subpage_content.get_children():
			if ch is Control and idx < 7:
				var c: Control = ch as Control
				c.modulate.a = 0.0
				var card_tw := create_tween()
				card_tw.tween_interval(float(idx) * 0.025)
				card_tw.tween_property(c, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				idx += 1


func _render_phone_subpage(page: String) -> void:
	for ch: Node in _subpage_content.get_children():
		_subpage_content.remove_child(ch)
		ch.queue_free()

	match page:
		"agenda":
			_subpage_title.text = "Agenda & Campeonatos"
			_subpage_icon.texture = StreetRivalsTheme.get_tex("icon_agenda.png")
			_populate_page_agenda()
		"contatos":
			_subpage_title.text = "Contatos da Cidade"
			_subpage_icon.texture = StreetRivalsTheme.get_tex("icon_contacts.png")
			_populate_page_contacts()
		"configuracoes":
			_subpage_title.text = "Configurações"
			_subpage_icon.texture = StreetRivalsTheme.get_tex("icon_settings.png")
			_populate_page_settings()
		"missoes":
			_subpage_title.text = "Missões Ativas"
			_subpage_icon.texture = StreetRivalsTheme.get_tex("icon_missions.png")
			_mark_current_objectives_seen()
			_populate_page_missions()
		"mensagens":
			_subpage_title.text = "Mensagens"
			_subpage_icon.texture = StreetRivalsTheme.get_tex("icon_messages.png")
			if GameState != null:
				GameState.mark_all_messages_read()
			_refresh_message_badge()
			_populate_page_messages()
		"banco":
			_subpage_title.text = "Banco Rivals"
			_subpage_icon.texture = StreetRivalsTheme.get_tex("icon_bank.png")
			_populate_page_bank()
		"colecao":
			_subpage_title.text = "Coleção de Miniaturas"
			_subpage_icon.texture = StreetRivalsTheme.get_tex("icon_collection.png")
			_populate_page_collection()
		"estatisticas":
			_subpage_title.text = "Estatísticas"
			_subpage_icon.texture = StreetRivalsTheme.get_tex("icon_statistics.png")
			_populate_page_statistics()
	_wire_all_buttons_in(_subpage_content)


func _populate_page_statistics() -> void:
	if GameState == null or GameState.profile == null:
		return
	var profile: PlayerProfile = GameState.profile
	_add_phone_card("Progresso da Carreira", "Corridas: %d\nVitórias: %d\nPacotes abertos: %d\nTroféus: %d" % [
		profile.races_played, profile.races_won, profile.packs_opened, profile.trophies.size(),
	], StreetRivalsTheme.GOLD)

	var history_title := Label.new()
	history_title.text = "HISTÓRICO DE DUELOS POR RIVAL"
	history_title.add_theme_font_override("font", StreetRivalsTheme.get_font())
	history_title.add_theme_font_size_override("font_size", 15)
	history_title.add_theme_color_override("font_color", StreetRivalsTheme.RED_LT)
	_subpage_content.add_child(history_title)

	var rival_ids: Array = profile.rival_records.keys()
	rival_ids.sort()
	if rival_ids.is_empty():
		_add_phone_card("Sem duelos registrados", "Os resultados dos duelos aparecem aqui depois da corrida.", StreetRivalsTheme.CREAM_DK)
	for rival_id: String in rival_ids:
		var rival: RivalData = GameState.catalog.get_rival(rival_id)
		var record: Dictionary = profile.get_rival_record(rival_id)
		_add_phone_card(
			rival.display_name if rival != null else rival_id,
			"Vitórias: %d · Derrotas: %d" % [record["wins"], record["losses"]],
			rival.accent_color if rival != null else StreetRivalsTheme.CREAM_DK,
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
			btn.add_theme_stylebox_override("normal", StreetRivalsTheme.make_card_style(true, 10.0, 6.0))
			btn.add_theme_color_override("font_color", StreetRivalsTheme.GOLD)
		btn.pressed.connect(func() -> void:
			_agenda_tab = tid
			_render_phone_subpage("agenda")
		)
		tabs.add_child(btn)

	if GameState == null or GameState.catalog == null:
		return

	if _agenda_tab == "campeonatos":
		var hdr := Label.new()
		hdr.text = "CAMPEONATOS DA PRAÇA (8 CARRINHOS)"
		hdr.add_theme_font_override("font", StreetRivalsTheme.get_font())
		hdr.add_theme_color_override("font_color", StreetRivalsTheme.RED_LT)
		hdr.add_theme_font_size_override("font_size", 15)
		_subpage_content.add_child(hdr)

		for ch: RivalData in GameState.catalog.get_championships():
			var won: bool = GameState.profile.trophies.has(ch.id)
			var status_txt: String = "★ Troféu conquistado" if won else "Inscrições abertas na Praça"
			var card: VBoxContainer = _add_phone_card(
				ch.display_name,
				"Teto até Classe %s · Prêmio 1º: +%d moedas\n%s" % [ch.max_class, ch.win_reward, status_txt],
				StreetRivalsTheme.GOLD if won else StreetRivalsTheme.CREAM
			)
			var go_map := Button.new()
			go_map.text = "Localizar Praça no Mapa [M]"
			go_map.pressed.connect(func() -> void: toggle_map("Praça Central"))
			card.add_child(go_map)
	else:
		var hdr := Label.new()
		hdr.text = "DESAFIANTES ATIVOS NA CIDADE"
		hdr.add_theme_font_override("font", StreetRivalsTheme.get_font())
		hdr.add_theme_color_override("font_color", StreetRivalsTheme.RED_LT)
		hdr.add_theme_font_size_override("font_size", 15)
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
			"%s · %s" % [tutorial["title"], tutorial["progress"]], tutorial["description"], StreetRivalsTheme.GOLD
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
		StreetRivalsTheme.GREEN if goal["completed"] else StreetRivalsTheme.GOLD
	)

	var day := Label.new()
	day.text = "Dia %d · Missões diárias" % GameState.profile.game_day
	day.add_theme_font_override("font", StreetRivalsTheme.get_font())
	day.add_theme_font_size_override("font_size", 15)
	day.add_theme_color_override("font_color", StreetRivalsTheme.RED_LT)
	_subpage_content.add_child(day)

	for mission: Dictionary in GameState.get_daily_missions():
		var completed: bool = mission["completed"]
		var payout: String = "+%d moedas %s" % [mission["reward"], "recebidas" if completed else "ao concluir"]
		_add_phone_card(
			mission["title"], "%d/%d · %s" % [mission["progress"], mission["target"], payout],
			StreetRivalsTheme.GREEN if completed else StreetRivalsTheme.CREAM
		)

	for objective: Dictionary in GameState.get_active_objectives():
		if objective["id"] == goal["id"] or objective["category"] == "Tutorial":
			continue
		_add_phone_card(
			objective["title"], "%s\n%s" % [objective["description"], objective["progress"]], StreetRivalsTheme.GOLD
		)


func _populate_page_messages() -> void:
	if GameState == null or GameState.inbox_messages.is_empty():
		_add_phone_card("Caixa vazia", "Nenhuma mensagem recebida ainda. Vitórias e eventos reais aparecerão aqui.", StreetRivalsTheme.CREAM_DK)
		return

	for m: Dictionary in GameState.inbox_messages:
		var sender: String = str(m.get("sender", "Sistema"))
		var subj: String = str(m.get("subject", "Aviso"))
		var body: String = str(m.get("body", ""))
		_add_phone_card("%s — %s" % [sender, subj], body, StreetRivalsTheme.GOLD)


func _populate_page_bank() -> void:
	if GameState == null or GameState.profile == null:
		return
	var prof: PlayerProfile = GameState.profile
	_add_phone_card(
		"Saldo Atual: %d moedas" % prof.coins,
		"Vitórias: %d  ·  Troféus: %d  ·  Pacotes abertos: %d" % [prof.races_won, prof.trophies.size(), prof.packs_opened],
		StreetRivalsTheme.GOLD
	)

	var hdr := Label.new()
	hdr.text = "EXTRATO DESTA SESSÃO"
	hdr.add_theme_font_override("font", StreetRivalsTheme.get_font())
	hdr.add_theme_color_override("font_color", StreetRivalsTheme.RED_LT)
	hdr.add_theme_font_size_override("font_size", 15)
	_subpage_content.add_child(hdr)

	if GameState.session_transactions.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Nenhuma compra ou prêmio registrado nesta sessão."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
		_subpage_content.add_child(empty_lbl)
		return

	for tx: Dictionary in GameState.session_transactions:
		var delta: int = int(tx.get("delta", 0))
		var sign_txt: String = "+%d" % delta if delta >= 0 else str(delta)
		var col: Color = StreetRivalsTheme.GREEN if delta >= 0 else StreetRivalsTheme.RED_LT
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
	summary.add_theme_font_override("font", StreetRivalsTheme.get_font())
	summary.add_theme_color_override("font_color", StreetRivalsTheme.GOLD)
	summary.add_theme_font_size_override("font_size", 15)
	_subpage_content.add_child(summary)

	var flt_row := HFlowContainer.new()
	flt_row.add_theme_constant_override("h_separation", 4)
	flt_row.add_theme_constant_override("v_separation", 4)
	_subpage_content.add_child(flt_row)
	for flt: String in ["TODOS", "DESCOBERTOS", "C", "B", "A", "S", "VARIANTES +", "RARO+"]:
		var fb := Button.new()
		fb.text = flt
		fb.add_theme_font_size_override("font_size", 13)
		if _collection_filter == flt:
			fb.add_theme_stylebox_override("normal", StreetRivalsTheme.make_card_style(true, 10.0, 4.0))
			fb.add_theme_color_override("font_color", StreetRivalsTheme.GOLD)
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

		var panel := PanelContainer.new()
		if owned > 0:
			panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_rarity_card_style(car.rarity, 10.0, 8.0))
		else:
			panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_card_style(false, 10.0, 8.0))
		_subpage_content.add_child(panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(row)

		var cc := CollectibleCard.new()
		cc.set_card_width(66.0)
		cc.setup_car(car, owned > 0, owned, owned > 0 and prof.is_scanned(car.id))
		if owned > 0:
			cc.set_interactive(true)
			var cap_car_click: CarData = car
			cc.card_clicked.connect(func(_id: String) -> void:
				close_overlay()
				inspect_car_3d_requested.emit(cap_car_click)
			)
		row.add_child(cc)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		row.add_child(col)

		if owned > 0:
			var scan_s: String = "Escaneado ✓" if prof.is_scanned(car.id) else "Aguardando Scanner"
			var t_lbl := Label.new()
			t_lbl.text = "%s (×%d) · Cl.%s" % [car.display_name, owned, car.get_class_label()]
			t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t_lbl.add_theme_font_override("font", StreetRivalsTheme.get_font())
			t_lbl.add_theme_font_size_override("font_size", 15)
			t_lbl.add_theme_color_override("font_color", ContentCatalog.get_rarity_color(car.rarity))
			col.add_child(t_lbl)

			var b_lbl := Label.new()
			b_lbl.text = "%s · %s\nV%.0f / A%.0f / C%.0f" % [car.rarity.capitalize(), scan_s, car.max_speed, car.acceleration, car.handling]
			b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b_lbl.add_theme_font_size_override("font_size", 12)
			b_lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM)
			col.add_child(b_lbl)

			var btn_3d := Button.new()
			btn_3d.text = "Inspecionar 3D"
			var cap_car: CarData = car
			btn_3d.pressed.connect(func() -> void:
				close_overlay()
				inspect_car_3d_requested.emit(cap_car)
			)
			col.add_child(btn_3d)
			if owned > 1:
				var sell_btn := Button.new()
				sell_btn.text = "Vender 1 cópia (+%d moedas)" % GameState.get_duplicate_sale_price(car)
				sell_btn.pressed.connect(func() -> void: sell_duplicate_car_requested.emit(cap_car.id))
				col.add_child(sell_btn)
		else:
			var t_lbl := Label.new()
			t_lbl.text = "??? · Classe %s" % car.get_class_label()
			t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t_lbl.add_theme_font_override("font", StreetRivalsTheme.get_font())
			t_lbl.add_theme_font_size_override("font_size", 15)
			t_lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
			col.add_child(t_lbl)

			var b_lbl := Label.new()
			b_lbl.text = "Raridade: %s\nEncontre nos pacotes das lojas" % car.rarity.capitalize()
			b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b_lbl.add_theme_font_size_override("font_size", 12)
			b_lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
			col.add_child(b_lbl)


func _add_phone_card(title: String, body: String, accent: Color, rarity: String = "") -> VBoxContainer:
	var panel := PanelContainer.new()
	if not rarity.is_empty():
		panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_rarity_card_style(rarity, 12.0, 9.0))
	else:
		panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_card_style(false, 12.0, 9.0))
	_subpage_content.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_override("font", StreetRivalsTheme.get_font())
	t_lbl.add_theme_font_size_override("font_size", 16)
	t_lbl.add_theme_color_override("font_color", accent)
	vbox.add_child(t_lbl)

	var b_lbl := Label.new()
	b_lbl.text = body
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_size_override("font_size", 12)
	b_lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM)
	vbox.add_child(b_lbl)
	return vbox


func _add_phone_slider(label_text: String, val: float, min_v: float, max_v: float, on_change: Callable) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_card_style(false, 10.0, 6.0))
	_subpage_content.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)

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
	panel.scale = Vector2(0.94, 0.94)
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.14)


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
	_backpack_overlay.z_index = 12
	_backpack_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backpack_overlay.color = Color(0.015, 0.02, 0.035, 0.68)
	_backpack_overlay.visible = false
	add_child(_backpack_overlay)

	_backpack_panel = PanelContainer.new()
	var panel: PanelContainer = _backpack_panel
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -450.0
	panel.offset_right = 450.0
	panel.offset_top = -300.0
	panel.offset_bottom = 300.0
	panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_modal_style(24.0, 20.0))
	_backpack_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(hdr)
	hdr.add_child(StreetRivalsTheme.make_icon("icon_backpack.png", Vector2(38.0, 38.0)))

	var title := Label.new()
	title.text = "MOCHILA — INVENTÁRIO ILIMITADO"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StreetRivalsTheme.apply_title_style(title, 26, StreetRivalsTheme.GOLD)
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "Fechar (Tab / Esc)"
	btn_close.pressed.connect(close_overlay)
	hdr.add_child(btn_close)

	vbox.add_child(HSeparator.new())

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	vbox.add_child(bar)

	_backpack_cat_buttons.clear()
	for cat: Array in [["TODOS", "Todos"], ["CARROS", "Carrinhos"], ["CARTAS", "Cartas"], ["PACOTES", "Pacotes"]]:
		var cid: String = str(cat[0])
		var b := Button.new()
		b.text = str(cat[1])
		b.pressed.connect(func() -> void:
			_backpack_category = cid
			_rebuild_backpack_view()
		)
		bar.add_child(b)
		_backpack_cat_buttons[cid] = b

	_backpack_search_edit = LineEdit.new()
	_backpack_search_edit.placeholder_text = "Buscar item..."
	_backpack_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backpack_search_edit.text_changed.connect(func(t: String) -> void:
		_backpack_search = t.strip_edges().to_lower()
		_rebuild_backpack_view()
	)
	bar.add_child(_backpack_search_edit)

	_backpack_stats_lbl = Label.new()
	_backpack_stats_lbl.add_theme_font_override("font", StreetRivalsTheme.get_font())
	_backpack_stats_lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
	_backpack_stats_lbl.add_theme_font_size_override("font_size", 15)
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
	for cid_key: Variant in _backpack_cat_buttons.keys():
		var cbtn: Button = _backpack_cat_buttons[cid_key] as Button
		var active: bool = (str(cid_key) == _backpack_category)
		cbtn.add_theme_stylebox_override("normal", StreetRivalsTheme.make_card_style(active, 14.0, 6.0))
		cbtn.add_theme_color_override("font_color", StreetRivalsTheme.GOLD if active else StreetRivalsTheme.CREAM)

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
			row_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_rarity_card_style(car.rarity, 14.0, 10.0))
			_backpack_content.add_child(row_panel)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row_panel.add_child(row)

			var cc_car := CollectibleCard.new()
			cc_car.set_card_width(64.0)
			cc_car.setup_car(car, true, qty, prof.is_scanned(car.id))
			cc_car.set_interactive(true)
			var cap_car_card: CarData = car
			cc_car.card_clicked.connect(func(_id: String) -> void:
				close_overlay()
				inspect_car_3d_requested.emit(cap_car_card)
			)
			row.add_child(cc_car)

			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.text = "%s (×%d)  ·  Classe %s  ·  %s  ·  %s\nVel %.0f  |  Acel %.0f  |  Curvas %.0f" % [
				car.display_name, qty, car.get_class_label(), car.rarity.capitalize(),
				"ESCANEADO ✓" if prof.is_scanned(car.id) else "NÃO ESCANEADO",
				car.max_speed, car.acceleration, car.handling,
			]
			lbl.add_theme_color_override("font_color", ContentCatalog.get_rarity_color(car.rarity))
			row.add_child(lbl)

			var btn_3d := Button.new()
			btn_3d.text = "Ver 3D"
			btn_3d.custom_minimum_size = Vector2(96.0, 38.0)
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
			row_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_rarity_card_style(card.rarity, 14.0, 10.0))
			_backpack_content.add_child(row_panel)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row_panel.add_child(row)

			var cc_tac := CollectibleCard.new()
			cc_tac.set_card_width(64.0)
			cc_tac.setup_card(card, qty)
			row.add_child(cc_tac)

			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.text = "CARTA: %s (×%d)  ·  Classe %s  ·  máx. %dx/corrida\n%s" % [
				card.display_name, qty, card.card_class, card.max_uses_per_race, card.description
			]
			lbl.add_theme_color_override("font_color", card.accent_color)
			row.add_child(lbl)

	if _backpack_category == "PACOTES" or shown_count == 0:
		var empty_lbl := Label.new()
		if _backpack_category == "PACOTES":
			empty_lbl.text = "Nenhum pacote fechado na mochila no momento. (Pacotes comprados nas lojas abrem na hora na V1.)"
		else:
			empty_lbl.text = "Nenhum item encontrado com este filtro."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
		_backpack_content.add_child(empty_lbl)
	_wire_all_buttons_in(_backpack_content)


# ==============================================================================
# 4. MAPA AMPLIADO INDEPENDENTE ([M] — FORA DO CELULAR)
# ==============================================================================

func _build_map_overlay() -> void:
	_map_overlay = ColorRect.new()
	_map_overlay.name = "MapOverlay"
	_map_overlay.z_index = 12
	_map_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_overlay.color = Color(0.015, 0.02, 0.035, 0.72)
	_map_overlay.visible = false
	add_child(_map_overlay)

	_map_panel = PanelContainer.new()
	var panel: PanelContainer = _map_panel
	panel.anchor_left = 0.06
	panel.anchor_right = 0.94
	panel.anchor_top = 0.06
	panel.anchor_bottom = 0.94
	panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_modal_style(22.0, 18.0))
	_map_overlay.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	root_v.add_child(hdr)

	var title := Label.new()
	title.text = "MAPA DA CIDADE — PACK SHIFT RIVALS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StreetRivalsTheme.apply_title_style(title, 25, StreetRivalsTheme.CREAM)
	hdr.add_child(title)

	var btn_zin := Button.new()
	btn_zin.text = "+"
	btn_zin.custom_minimum_size = Vector2(38.0, 34.0)
	btn_zin.pressed.connect(func() -> void:
		if _full_map != null:
			_full_map.set_zoom(_full_map.zoom_level * 1.25)
	)
	hdr.add_child(btn_zin)

	var btn_zout := Button.new()
	btn_zout.text = "−"
	btn_zout.custom_minimum_size = Vector2(38.0, 34.0)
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

	root_v.add_child(HSeparator.new())

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_v.add_child(body)

	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.add_theme_stylebox_override("panel", StreetRivalsTheme.make_card_style(false, 8.0, 8.0))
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

	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(284.0, 0.0)
	side.add_theme_stylebox_override("panel", StreetRivalsTheme.make_card_style(false, 14.0, 12.0))
	body.add_child(side)

	var side_v := VBoxContainer.new()
	side_v.add_theme_constant_override("separation", 8)
	side.add_child(side_v)

	var loc_hdr := Label.new()
	loc_hdr.text = "LOCAIS DA CIDADE"
	StreetRivalsTheme.apply_title_style(loc_hdr, 19, StreetRivalsTheme.GOLD)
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
	_map_selected_lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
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
		btn.add_theme_font_size_override("font_size", 14)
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
		_map_selected_lbl.add_theme_color_override("font_color", StreetRivalsTheme.GOLD)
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
	pc.custom_minimum_size = Vector2(28.0, 22.0)
	pc.add_theme_stylebox_override("panel", StreetRivalsTheme.make_keycap_style(7.0, 1.0))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = key_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", StreetRivalsTheme.GOLD)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(lbl)
	return pc


func _play_click() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("click")
