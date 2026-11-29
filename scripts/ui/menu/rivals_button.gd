class_name RivalsButton
extends Button

## Botão reutilizável em pixel art de Pack Shift Rivals com 6 estados independentes:
## - NORMAL: fundo marrom escuro, moldura dourada pixelada, texto creme (ocioso)
## - HOVER / FOCO: pequena bandeirinha quadriculada (HoverFlag) à esquerda (120–180 ms) + leve brilho;
##   NÃO executa a varredura quadriculada completa, NÃO fica vermelho, NÃO desloca outros botões.
## - PRESSIONADO: leve compressão tátil imediata enquanto segurado.
## - CONFIRMADO (somente ao clicar / Enter / confirmar no controle):
##   executa a varredura principal da bandeira quadriculada esquerda -> direita (280–380 ms) via CheckeredWipe
##   revelando o estado vermelho + compressão (~0.96) + retorno + som de engate de marcha; só então dispara a ação!
## - DESABILITADO: visual apagado, bloqueia hover/confirmação e emite toque grave amigável ao clicar.

signal activated(btn: RivalsButton)
signal hovered_changed(btn: RivalsButton, is_active: bool)

enum VisualState {
	NORMAL,
	HOVER,
	FOCUS,
	PRESSED,
	CONFIRMED,
	DISABLED,
}

const TEX_BORDER_ONLY := "res://assets/ui/main_menu/btn_border_only_9patch.png"
const TEX_DISABLED := "res://assets/ui/main_menu/btn_disabled_9patch.png"
const FONT_PIXEL := "res://assets/ui/main_menu/rivals_pixel_font.fnt"

const COL_TEXT_CREAM := Color(0.985, 0.945, 0.855, 1.0)
const COL_TEXT_HOVER := Color(1.0, 0.98, 0.90, 1.0)
const COL_TEXT_CONFIRMED := Color(1.0, 0.995, 0.95, 1.0)
const COL_TEXT_DISABLED := Color(0.58, 0.53, 0.48, 0.85)
const COL_OUTLINE_DARK := Color(0.075, 0.035, 0.045, 1.0)

@export var button_label: String = "BOTÃO":
	set(value):
		button_label = value
		if _label != null:
			_label.text = value

@export var label_font_size: int = 22
@export var hover_duration_sec: float = 0.15
@export var confirm_wipe_duration_sec: float = 0.32
@export var reduce_motion: bool = false
@export var show_exterior_hover_flag: bool = true

var visual_state: VisualState = VisualState.NORMAL
var hover_flag: HoverFlag
var checkered_wipe: CheckeredWipe
var menu_audio: MenuAudio

var _border_patch: NinePatchRect
var _disabled_patch: NinePatchRect
var _label: Label
var _scale_tween: Tween
var _border_tween: Tween
var _is_hovered_or_focused: bool = false
var _confirm_locked: bool = false
var _last_hover_sound_msec: int = -10000


func _ready() -> void:
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = false

	var empty_sb := StyleBoxEmpty.new()
	add_theme_stylebox_override("normal", empty_sb)
	add_theme_stylebox_override("hover", empty_sb)
	add_theme_stylebox_override("pressed", empty_sb)
	add_theme_stylebox_override("focus", empty_sb)
	add_theme_stylebox_override("disabled", empty_sb)

	_build_layers()
	_sync_disabled_visuals()

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	pressed.connect(_on_pressed)
	resized.connect(_on_resized)
	_on_resized()


func _build_layers() -> void:
	# 1. Pequena bandeirinha quadriculada à ESQUERDA do botão (sem afetar layout dos demais botões!)
	hover_flag = HoverFlag.new()
	hover_flag.name = "HoverFlag"
	hover_flag.show_duration_sec = hover_duration_sec
	hover_flag.anchor_left = 0.0
	hover_flag.anchor_top = 0.5
	hover_flag.anchor_bottom = 0.5
	if show_exterior_hover_flag:
		hover_flag.offset_left = -42.0
		hover_flag.offset_right = -4.0
	else:
		hover_flag.offset_left = 12.0
		hover_flag.offset_right = 44.0
	hover_flag.offset_top = -17.0
	hover_flag.offset_bottom = 17.0
	add_child(hover_flag)

	# 2. Container com clip estrito nos limites internos do botão para o CheckeredWipe
	var inner_clip := Control.new()
	inner_clip.name = "InnerClip"
	inner_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner_clip.offset_left = 8.0
	inner_clip.offset_right = -8.0
	inner_clip.offset_top = 8.0
	inner_clip.offset_bottom = -8.0
	inner_clip.clip_contents = true
	inner_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(inner_clip)

	checkered_wipe = CheckeredWipe.new()
	checkered_wipe.name = "CheckeredWipe"
	checkered_wipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner_clip.add_child(checkered_wipe)

	# 3. Moldura dourada pixelada 9-patch (vazada no centro, sobrepõe o clip limpo)
	_border_patch = NinePatchRect.new()
	_border_patch.name = "GoldBorderPatch"
	_border_patch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_border_patch.patch_margin_left = 24
	_border_patch.patch_margin_right = 24
	_border_patch.patch_margin_top = 24
	_border_patch.patch_margin_bottom = 24
	_border_patch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_border_patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(TEX_BORDER_ONLY):
		_border_patch.texture = load(TEX_BORDER_ONLY) as Texture2D
	add_child(_border_patch)

	# 4. Moldura desabilitada
	_disabled_patch = NinePatchRect.new()
	_disabled_patch.name = "DisabledPatch"
	_disabled_patch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_disabled_patch.patch_margin_left = 24
	_disabled_patch.patch_margin_right = 24
	_disabled_patch.patch_margin_top = 24
	_disabled_patch.patch_margin_bottom = 24
	_disabled_patch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_disabled_patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_disabled_patch.visible = false
	if ResourceLoader.exists(TEX_DISABLED):
		_disabled_patch.texture = load(TEX_DISABLED) as Texture2D
	add_child(_disabled_patch)

	# 5. Texto pixel art nítido (sempre acima do CheckeredWipe para legibilidade total)
	_label = Label.new()
	_label.name = "ButtonLabel"
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = 20.0 if show_exterior_hover_flag else 44.0
	_label.offset_right = -20.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.text = button_label
	_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.clip_text = true
	if ResourceLoader.exists(FONT_PIXEL):
		var px_font: Font = load(FONT_PIXEL) as Font
		if px_font != null:
			_label.add_theme_font_override("font", px_font)
	_label.add_theme_font_size_override("font_size", label_font_size)
	_label.add_theme_color_override("font_color", COL_TEXT_CREAM)
	_label.add_theme_color_override("font_outline_color", COL_OUTLINE_DARK)
	_label.add_theme_constant_override("outline_size", 5)
	_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.03, 0.85))
	_label.add_theme_constant_override("shadow_offset_x", 0)
	_label.add_theme_constant_override("shadow_offset_y", 3)
	add_child(_label)


func _on_resized() -> void:
	pivot_offset = size * 0.5


func _play_hover_sound() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_hover_sound_msec < 70:
		return
	_last_hover_sound_msec = now_ms
	if menu_audio != null:
		menu_audio.play_hover()
	else:
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_ui_sfx", "ui_select", 55)


func _play_confirm_sound() -> void:
	if menu_audio != null:
		menu_audio.play_confirm()
	else:
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_ui_sfx", "ui_confirm", 80)


func _play_error_sound() -> void:
	if menu_audio != null:
		menu_audio.play_error()
	else:
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_ui_sfx", "ui_error", 110)


func set_button_disabled(is_disabled: bool) -> void:
	disabled = is_disabled
	focus_mode = Control.FOCUS_NONE if is_disabled else Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_ARROW if is_disabled else Control.CURSOR_POINTING_HAND
	if is_disabled:
		_is_hovered_or_focused = false
		_confirm_locked = false
		visual_state = VisualState.DISABLED
		_kill_tweens()
		if hover_flag != null:
			hover_flag.set_shown(false)
	else:
		visual_state = VisualState.NORMAL
	_sync_disabled_visuals()


func _sync_disabled_visuals() -> void:
	if _disabled_patch != null:
		_disabled_patch.visible = disabled
	if _border_patch != null:
		_border_patch.visible = not disabled
	if checkered_wipe != null:
		checkered_wipe.set_disabled_visual(disabled)
	if _label != null:
		_label.add_theme_color_override("font_color", COL_TEXT_DISABLED if disabled else COL_TEXT_CREAM)


func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled
	if hover_flag != null:
		hover_flag.set_reduce_motion(enabled)
	if enabled:
		_kill_tweens()
		scale = Vector2.ONE


func force_clear_hover_indicator() -> void:
	## Garante que apenas um botão exiba a bandeirinha de hover/foco por vez.
	if disabled or _confirm_locked:
		return
	_is_hovered_or_focused = false
	if visual_state == VisualState.HOVER or visual_state == VisualState.FOCUS:
		visual_state = VisualState.NORMAL
	if hover_flag != null:
		hover_flag.set_shown(false)
	if checkered_wipe != null:
		checkered_wipe.set_hover_glow(false, hover_duration_sec, reduce_motion)
	_tween_border_modulate(Color.WHITE)
	if _label != null:
		_label.add_theme_color_override("font_color", COL_TEXT_CREAM)


func reset_confirmed_state() -> void:
	## Restaura o botão após fechar um overlay modal (Configurações/Créditos/Confirmar).
	_confirm_locked = false
	if disabled:
		visual_state = VisualState.DISABLED
		return
	visual_state = VisualState.FOCUS if has_focus() else VisualState.NORMAL
	if checkered_wipe != null:
		checkered_wipe.reset_confirmed(0.16, reduce_motion)
	scale = Vector2.ONE
	if _label != null:
		_label.add_theme_color_override("font_color", COL_TEXT_HOVER if _is_hovered_or_focused else COL_TEXT_CREAM)


func is_hover_flag_active() -> bool:
	return hover_flag != null and hover_flag.is_flag_visible()


func get_wipe_progress() -> float:
	return checkered_wipe.get_wipe_progress() if checkered_wipe != null else 0.0


func is_confirming() -> bool:
	return _confirm_locked


func _kill_tweens() -> void:
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	_scale_tween = null
	if _border_tween != null and _border_tween.is_valid():
		_border_tween.kill()
	_border_tween = null
	if checkered_wipe != null:
		checkered_wipe.kill_all_tweens()


func _tween_border_modulate(target: Color) -> void:
	if _border_patch == null:
		return
	if _border_tween != null and _border_tween.is_valid():
		_border_tween.kill()
	if reduce_motion:
		_border_patch.modulate = target
		return
	_border_tween = create_tween()
	_border_tween.tween_property(_border_patch, "modulate", target, hover_duration_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_hover_or_focus(active: bool, from_focus: bool, play_sound: bool) -> void:
	if disabled or _confirm_locked:
		return
	var was_active: bool = _is_hovered_or_focused
	_is_hovered_or_focused = active
	visual_state = (VisualState.FOCUS if from_focus else VisualState.HOVER) if active else VisualState.NORMAL

	if active and not was_active and play_sound:
		_play_hover_sound()

	# APENAS a pequena bandeirinha à esquerda + leve aumento de luminosidade (ZERO wipe quadriculado no hover!)
	if hover_flag != null:
		hover_flag.set_shown(active)
	if checkered_wipe != null:
		checkered_wipe.set_hover_glow(active, hover_duration_sec, reduce_motion)
	_tween_border_modulate(Color(1.12, 1.08, 0.96, 1.0) if active else Color.WHITE)
	if _label != null:
		_label.add_theme_color_override("font_color", COL_TEXT_HOVER if active else COL_TEXT_CREAM)

	if active != was_active:
		hovered_changed.emit(self, active)


func _on_mouse_entered() -> void:
	if disabled or _confirm_locked:
		return
	if not has_focus():
		_set_hover_or_focus(true, false, true)
		grab_focus()
	else:
		_set_hover_or_focus(true, false, false)


func _on_mouse_exited() -> void:
	if disabled or _confirm_locked:
		return
	if not has_focus():
		_set_hover_or_focus(false, false, false)


func _on_focus_entered() -> void:
	if disabled or _confirm_locked:
		return
	_set_hover_or_focus(true, true, not _is_hovered_or_focused)


func _on_focus_exited() -> void:
	if disabled or _confirm_locked:
		return
	var vp: Viewport = get_viewport()
	var hovered: bool = vp != null and get_global_rect().has_point(vp.get_mouse_position())
	if not hovered:
		_set_hover_or_focus(false, true, false)


func _on_button_down() -> void:
	if disabled or _confirm_locked:
		return
	visual_state = VisualState.PRESSED
	if not reduce_motion:
		if _scale_tween != null and _scale_tween.is_valid():
			_scale_tween.kill()
		pivot_offset = size * 0.5
		_scale_tween = create_tween()
		_scale_tween.tween_property(self, "scale", Vector2(0.985, 0.985), 0.06)


func _on_button_up() -> void:
	if disabled or _confirm_locked:
		return
	if visual_state == VisualState.PRESSED:
		visual_state = VisualState.HOVER if _is_hovered_or_focused else VisualState.NORMAL
		if not reduce_motion:
			if _scale_tween != null and _scale_tween.is_valid():
				_scale_tween.kill()
			_scale_tween = create_tween()
			_scale_tween.tween_property(self, "scale", Vector2.ONE, 0.09)


func _on_pressed() -> void:
	if disabled:
		_play_error_sound()
		return
	if _confirm_locked:
		return

	_confirm_locked = true
	visual_state = VisualState.CONFIRMED
	_play_confirm_sound()

	if _label != null:
		_label.add_theme_color_override("font_color", COL_TEXT_CONFIRMED)
	_tween_border_modulate(Color(1.18, 1.12, 0.98, 1.0))

	# Compressão tátil (~0.96) seguida de recuperação elástica suave
	if not reduce_motion:
		if _scale_tween != null and _scale_tween.is_valid():
			_scale_tween.kill()
		pivot_offset = size * 0.5
		_scale_tween = create_tween()
		_scale_tween.tween_property(self, "scale", Vector2(0.96, 0.96), 0.075).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_scale_tween.tween_property(self, "scale", Vector2.ONE, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# ANIMAÇÃO PRINCIPAL DA BANDEIRA QUADRICULADA (esquerda -> direita, 320 ms) -> revela vermelho -> executa ação!
	if checkered_wipe != null:
		checkered_wipe.play_confirm_wipe(confirm_wipe_duration_sec, reduce_motion, func() -> void:
			activated.emit(self)
		)
	else:
		activated.emit(self)


func _gui_input(event: InputEvent) -> void:
	if disabled and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_play_error_sound()
			accept_event()
