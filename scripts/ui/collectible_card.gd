class_name CollectibleCard
extends Control

## Componente reutilizável de carta colecionável (5:7 vertical) para Pack Shift Rivals.
## Usado em abertura de pacotes, álbum, mochila, inspeção 3D, lojas, celular e corrida.
## Suporta verso, estado não descoberto, shader holográfico/dourado (Épico/Lendário/+),
## animação de virada (flip reveal) e elevação suave no hover.

signal card_clicked(item_id: String)

const CARD_ASPECT: float = 1.4 # 1000x1400 (5:7)
const FINAL_DIR: String = "res://assets/ui/cards/finais/"
const BACK_TEX_PATH: String = "res://assets/ui/cards/finais/card_back.png"
const UNDISCOVERED_TEX_PATH: String = "res://assets/ui/cards/molduras/card_undiscovered.png"
const HOLO_SHADER_PATH: String = "res://assets/shaders/ui/card_holo_foil.gdshader"

var _item_id: String = ""
var _rarity: String = "comum"
var _is_plus: bool = false
var _discovered: bool = true
var _face_down: bool = false
var _interactive: bool = false
var _card_width: float = 160.0
var _is_hovered: bool = false

var _front_tex: Texture2D = null
var _back_tex: Texture2D = null
var _undiscovered_tex: Texture2D = null
var _holo_mat: ShaderMaterial = null
var _flip_tween: Tween = null
var _hover_tween: Tween = null

var _visual_root: Control = null
var _card_rect: TextureRect = null
var _badge_panel: PanelContainer = null
var _badge_label: Label = null
var _sub_pill_panel: PanelContainer = null
var _sub_pill_label: Label = null
var _undiscovered_label: Label = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = false
	_ensure_ui()
	set_card_width(160.0)


func _ensure_ui() -> void:
	if _visual_root != null:
		return

	_visual_root = Control.new()
	_visual_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visual_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual_root)

	_card_rect = TextureRect.new()
	_card_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_card_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual_root.add_child(_card_rect)

	# Badge superior direito (ex.: "×2", "NOVO!")
	_badge_panel = PanelContainer.new()
	_badge_panel.visible = false
	_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_badge_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_badge_panel.offset_left = -36.0
	_badge_panel.offset_right = 4.0
	_badge_panel.offset_top = -6.0
	_badge_panel.offset_bottom = 18.0
	_visual_root.add_child(_badge_panel)

	_badge_label = Label.new()
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_label.add_theme_font_size_override("font_size", 12)
	_badge_label.add_theme_color_override("font_color", Color.WHITE)
	_badge_panel.add_child(_badge_label)

	# Badge discreto superior esquerdo ("✓") para escaneado — nunca cobre as barras de status da carta!
	_sub_pill_panel = PanelContainer.new()
	_sub_pill_panel.visible = false
	_sub_pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_pill_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_sub_pill_panel.offset_left = -4.0
	_sub_pill_panel.offset_right = 24.0
	_sub_pill_panel.offset_top = -6.0
	_sub_pill_panel.offset_bottom = 18.0
	_visual_root.add_child(_sub_pill_panel)

	_sub_pill_label = Label.new()
	_sub_pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_pill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub_pill_label.add_theme_font_size_override("font_size", 11)
	_sub_pill_label.add_theme_color_override("font_color", Color.WHITE)
	_sub_pill_panel.add_child(_sub_pill_label)

	# Legenda discreta de pista para cartas não descobertas no álbum
	_undiscovered_label = Label.new()
	_undiscovered_label.visible = false
	_undiscovered_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_undiscovered_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_undiscovered_label.offset_left = 8.0
	_undiscovered_label.offset_right = -8.0
	_undiscovered_label.offset_top = -46.0
	_undiscovered_label.offset_bottom = -12.0
	_undiscovered_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_undiscovered_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_undiscovered_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_undiscovered_label.add_theme_font_size_override("font_size", 11)
	_undiscovered_label.add_theme_color_override("font_color", Color(0.76, 0.82, 0.92, 0.92))
	_visual_root.add_child(_undiscovered_label)

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	resized.connect(_sync_pivot)


func _sync_pivot() -> void:
	if _visual_root != null:
		_visual_root.pivot_offset = size * 0.5


func set_card_width(width_px: float) -> void:
	_card_width = maxf(48.0, width_px)
	var h: float = roundf(_card_width * CARD_ASPECT)
	custom_minimum_size = Vector2(_card_width, h)
	size = custom_minimum_size
	if _visual_root != null:
		_visual_root.pivot_offset = custom_minimum_size * 0.5
	var badge_font: int = clampi(int(roundf(_card_width * 0.082)), 9, 16)
	if _badge_label != null:
		_badge_label.add_theme_font_size_override("font_size", badge_font)
	if _sub_pill_label != null:
		_sub_pill_label.add_theme_font_size_override("font_size", clampi(badge_font - 1, 8, 14))
	if _undiscovered_label != null:
		_undiscovered_label.add_theme_font_size_override("font_size", clampi(badge_font - 1, 8, 13))


func setup_car(car: CarData, discovered: bool = true, count: int = 1, scanned: bool = false) -> void:
	_ensure_ui()
	if car == null:
		return
	_item_id = car.id
	_rarity = car.rarity.to_lower()
	_is_plus = car.is_plus
	_discovered = discovered
	_face_down = false
	_load_textures_for_id(car.id)

	if not discovered:
		var cl_txt: String = "%s+" % car.car_class if car.is_plus else car.car_class
		_undiscovered_label.text = "???\nCl.%s · %s" % [cl_txt, _rarity_label_pt(_rarity)]
		_undiscovered_label.visible = true
		clear_badge()
		clear_sub_pill()
	else:
		_undiscovered_label.visible = false
		if count > 1:
			set_badge_text("×%d" % count, Color(0.08, 0.10, 0.16, 0.94), _rarity_border_color(_rarity))
		else:
			clear_badge()
		if scanned:
			set_sub_pill("✓", Color(0.08, 0.36, 0.20, 0.96), Color(0.28, 0.94, 0.56, 1.0))
		else:
			clear_sub_pill()

	var disp_name: String = ("%s +" % car.display_name) if car.is_plus else car.display_name
	tooltip_text = "%s (Cl.%s · %s)" % [disp_name, car.get_class_label(), _rarity_label_pt(_rarity)] if discovered else "Miniatura não descoberta (Cl.%s · %s)" % [car.get_class_label(), _rarity_label_pt(_rarity)]
	_refresh_visual()


func setup_card(card: CardData, count: int = 1) -> void:
	_ensure_ui()
	if card == null:
		return
	_item_id = card.id
	_rarity = card.rarity.to_lower()
	_is_plus = false
	_discovered = true
	_face_down = false
	_undiscovered_label.visible = false
	_load_textures_for_id(card.id)

	if count >= 0:
		var col_bg := Color(0.08, 0.10, 0.16, 0.94) if count > 0 else Color(0.24, 0.08, 0.10, 0.94)
		var col_bd := _rarity_border_color(_rarity) if count > 0 else Color(0.76, 0.24, 0.28, 1.0)
		set_badge_text("×%d" % count, col_bg, col_bd)
	else:
		clear_badge()
	clear_sub_pill()

	tooltip_text = "%s — %s" % [card.display_name, card.description]
	_refresh_visual()


func setup_back() -> void:
	_ensure_ui()
	_item_id = "card_back"
	_rarity = "comum"
	_is_plus = false
	_discovered = true
	_face_down = true
	_undiscovered_label.visible = false
	clear_badge()
	clear_sub_pill()
	_load_textures_for_id("")
	_refresh_visual()


func set_face_down(face_down: bool) -> void:
	_face_down = face_down
	_refresh_visual()


func set_interactive(enabled: bool) -> void:
	_interactive = enabled
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_PASS


func set_dimmed(dimmed: bool) -> void:
	modulate = Color(0.55, 0.58, 0.64, 0.88) if dimmed else Color.WHITE


func set_badge_text(text: String, bg_col: Color = Color(0.08, 0.10, 0.16, 0.94), border_col: Color = Color(1.0, 0.80, 0.22, 1.0)) -> void:
	_ensure_ui()
	if text.is_empty():
		clear_badge()
		return
	_badge_label.text = text
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	_badge_panel.add_theme_stylebox_override("panel", sb)
	_badge_panel.visible = true


func clear_badge() -> void:
	if _badge_panel != null:
		_badge_panel.visible = false


func set_sub_pill(text: String, bg_col: Color = Color(0.10, 0.14, 0.22, 0.94), border_col: Color = Color(0.32, 0.86, 1.0, 1.0)) -> void:
	_ensure_ui()
	if text.is_empty():
		clear_sub_pill()
		return
	_sub_pill_label.text = text
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	_sub_pill_panel.add_theme_stylebox_override("panel", sb)
	_sub_pill_panel.visible = true


func clear_sub_pill() -> void:
	if _sub_pill_panel != null:
		_sub_pill_panel.visible = false


func get_item_id() -> String:
	return _item_id


func play_flip_reveal(delay_sec: float = 0.0, duration_sec: float = 0.44) -> void:
	_ensure_ui()
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	if not is_inside_tree():
		_face_down = false
		_refresh_visual()
		return

	_face_down = true
	_refresh_visual()
	_visual_root.pivot_offset = custom_minimum_size * 0.5
	_visual_root.scale = Vector2(0.94, 0.94)

	var half: float = maxf(0.12, duration_sec * 0.48)
	_flip_tween = create_tween()
	if delay_sec > 0.0:
		_flip_tween.tween_interval(delay_sec)
	_flip_tween.tween_property(_visual_root, "scale", Vector2(0.02, 1.03), half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(func() -> void:
		_face_down = false
		_refresh_visual()
	)
	_flip_tween.tween_property(_visual_root, "scale", Vector2(1.06, 1.06), half * 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip_tween.tween_property(_visual_root, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _load_textures_for_id(item_id: String) -> void:
	if _back_tex == null and ResourceLoader.exists(BACK_TEX_PATH):
		_back_tex = ResourceLoader.load(BACK_TEX_PATH) as Texture2D
	if _undiscovered_tex == null and ResourceLoader.exists(UNDISCOVERED_TEX_PATH):
		_undiscovered_tex = ResourceLoader.load(UNDISCOVERED_TEX_PATH) as Texture2D
	_front_tex = null
	if not item_id.is_empty():
		var p: String = "%s%s.png" % [FINAL_DIR, item_id]
		if ResourceLoader.exists(p):
			_front_tex = ResourceLoader.load(p) as Texture2D


func _refresh_visual() -> void:
	if _card_rect == null:
		return
	if _face_down:
		_card_rect.texture = _back_tex
		_card_rect.material = null
		if _badge_panel != null:
			_badge_panel.visible = false
		if _sub_pill_panel != null:
			_sub_pill_panel.visible = false
		return

	if not _discovered:
		_card_rect.texture = _undiscovered_tex if _undiscovered_tex != null else _back_tex
		_card_rect.material = null
		return

	_card_rect.texture = _front_tex if _front_tex != null else _back_tex
	_apply_holo_shader_if_needed()


func _apply_holo_shader_if_needed() -> void:
	var mode: int = 0
	if _rarity == "lendario":
		mode = 2
	elif _is_plus:
		mode = 3
	elif _rarity == "epico":
		mode = 1

	if mode == 0 or DisplayServer.get_name() == "headless":
		_card_rect.material = null
		return

	if _holo_mat == null and ResourceLoader.exists(HOLO_SHADER_PATH):
		var sh := ResourceLoader.load(HOLO_SHADER_PATH) as Shader
		if sh != null:
			_holo_mat = ShaderMaterial.new()
			_holo_mat.shader = sh
	if _holo_mat != null:
		_holo_mat.set_shader_parameter("foil_mode", mode)
		_holo_mat.set_shader_parameter("intensity", 0.44 if mode == 2 else 0.36)
		_holo_mat.set_shader_parameter("phase_offset", float(abs(_item_id.hash()) % 100) * 0.07)
		_card_rect.material = _holo_mat


func _gui_input(event: InputEvent) -> void:
	if not _interactive:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			card_clicked.emit(_item_id)
			accept_event()


func _on_mouse_entered() -> void:
	if not _interactive or not is_inside_tree():
		return
	_is_hovered = true
	_animate_hover(true)


func _on_mouse_exited() -> void:
	if not _is_hovered or not is_inside_tree():
		return
	_is_hovered = false
	_animate_hover(false)


func _animate_hover(hovered: bool) -> void:
	if _visual_root == null:
		return
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_visual_root.pivot_offset = custom_minimum_size * 0.5
	z_index = 4 if hovered else 0
	_hover_tween = create_tween().set_parallel(true)
	_hover_tween.tween_property(_visual_root, "scale", Vector2(1.06, 1.06) if hovered else Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(_visual_root, "position", Vector2(0.0, -6.0) if hovered else Vector2.ZERO, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _holo_mat != null:
		_holo_mat.set_shader_parameter("tilt_offset", 0.42 if hovered else 0.0)


static func _rarity_label_pt(r: String) -> String:
	match r.to_lower():
		"incomum":
			return "Incomum"
		"raro":
			return "Raro"
		"epico":
			return "Épico"
		"lendario":
			return "Lendário"
		_:
			return "Comum"


static func _rarity_border_color(r: String) -> Color:
	match r.to_lower():
		"incomum":
			return Color(0.22, 0.90, 0.54, 1.0)
		"raro":
			return Color(0.28, 0.80, 1.0, 1.0)
		"epico":
			return Color(0.86, 0.42, 1.0, 1.0)
		"lendario":
			return Color(1.0, 0.82, 0.22, 1.0)
		_:
			return Color(0.76, 0.82, 0.90, 1.0)
