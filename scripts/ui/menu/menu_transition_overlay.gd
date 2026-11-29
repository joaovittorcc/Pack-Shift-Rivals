class_name MenuTransitionOverlay
extends CanvasLayer

## Transição global de tela cheia com bandeira quadriculada esquerda -> direita (~450 ms).
## Usada SOMENTE ao trocar de tela (nunca em hover) e respeita reduce_motion.

const SHADER_PATH := "res://assets/shaders/menu/screen_checkered_transition.gdshader"

var _rect: ColorRect
var _mat: ShaderMaterial
var _tween: Tween
var _busy: bool = false


func _ready() -> void:
	layer = 100
	_rect = ColorRect.new()
	_rect.name = "CheckeredTransitionRect"
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	_rect.color = Color(0.11, 0.07, 0.09, 1.0)
	if ResourceLoader.exists(SHADER_PATH):
		var sh: Shader = load(SHADER_PATH) as Shader
		if sh != null:
			_mat = ShaderMaterial.new()
			_mat.shader = sh
			_mat.set_shader_parameter("progress", 0.0)
			_mat.set_shader_parameter("reverse_reveal", 0.0)
			_rect.material = _mat
	add_child(_rect)
	get_viewport().size_changed.connect(_sync_size)
	_sync_size()


func _sync_size() -> void:
	if _mat != null and get_viewport() != null:
		_mat.set_shader_parameter("screen_size", get_viewport().get_visible_rect().size)


func is_transitioning() -> bool:
	return _busy


func play_cover(on_covered: Callable, reduce_motion: bool = false, duration_sec: float = 0.45) -> void:
	if _busy:
		return
	_busy = true
	_rect.visible = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_sync_size()

	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_ui_sfx", "ui_transition", 200)

	if _tween != null and _tween.is_valid():
		_tween.kill()

	if reduce_motion or _mat == null:
		_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
		if _mat != null:
			_mat.set_shader_parameter("reverse_reveal", 0.0)
			_mat.set_shader_parameter("progress", 1.0)
		_tween = create_tween()
		_tween.tween_property(_rect, "modulate:a", 1.0, 0.14)
		_tween.tween_callback(func() -> void:
			if on_covered.is_valid():
				on_covered.call()
		)
		return

	_rect.modulate = Color.WHITE
	_mat.set_shader_parameter("reverse_reveal", 0.0)
	_mat.set_shader_parameter("progress", 0.0)
	_tween = create_tween()
	_tween.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter("progress", v),
		0.0,
		1.0,
		duration_sec
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void:
		if on_covered.is_valid():
			on_covered.call()
	)


func reveal_and_release(reduce_motion: bool = false, duration_sec: float = 0.32) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if reduce_motion or _mat == null:
		_rect.visible = false
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy = false
		return

	_mat.set_shader_parameter("reverse_reveal", 1.0)
	_mat.set_shader_parameter("progress", 0.0)
	_tween = create_tween()
	_tween.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter("progress", v),
		0.0,
		1.0,
		duration_sec
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void:
		_rect.visible = false
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy = false
	)
