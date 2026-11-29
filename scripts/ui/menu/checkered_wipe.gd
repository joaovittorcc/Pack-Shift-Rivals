class_name CheckeredWipe
extends ColorRect

## Camada interna controlada por shader para:
## - Hover/foco: apenas leve aumento de luminosidade (hover_glow), mantendo o botão marrom.
## - Confirmação (clique/Enter/controle): varredura completa da bandeira quadriculada esquerda -> direita
##   (280–380 ms) revelando o estado vermelho confirmado com brilho dourado breve.

const SHADER_WIPE := "res://assets/shaders/menu/btn_checkered_wipe.gdshader"

var _mat: ShaderMaterial
var _hover_tween: Tween
var _wipe_tween: Tween
var _flash_tween: Tween
var _is_wiping: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color(0.23, 0.14, 0.13, 1.0)
	if ResourceLoader.exists(SHADER_WIPE):
		var sh: Shader = load(SHADER_WIPE) as Shader
		if sh != null:
			_mat = ShaderMaterial.new()
			_mat.shader = sh
			_mat.set_shader_parameter("hover_glow", 0.0)
			_mat.set_shader_parameter("wipe_progress", 0.0)
			_mat.set_shader_parameter("flash_gold", 0.0)
			_mat.set_shader_parameter("disabled_mix", 0.0)
			material = _mat
	resized.connect(_sync_rect_size)
	_sync_rect_size()


func _sync_rect_size() -> void:
	if _mat != null:
		_mat.set_shader_parameter("rect_size", Vector2(maxf(size.x, 32.0), maxf(size.y, 20.0)))


func set_disabled_visual(is_disabled: bool) -> void:
	if is_disabled:
		kill_all_tweens()
		_is_wiping = false
	if _mat != null:
		_mat.set_shader_parameter("disabled_mix", 1.0 if is_disabled else 0.0)
		if is_disabled:
			_mat.set_shader_parameter("hover_glow", 0.0)
			_mat.set_shader_parameter("wipe_progress", 0.0)
			_mat.set_shader_parameter("flash_gold", 0.0)


func set_hover_glow(active: bool, duration_sec: float = 0.15, reduce_motion: bool = false) -> void:
	if _mat == null:
		return
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
		_hover_tween = null

	var target: float = 1.0 if active else 0.0
	if reduce_motion:
		_mat.set_shader_parameter("hover_glow", target)
		return

	var cur: float = float(_mat.get_shader_parameter("hover_glow"))
	_hover_tween = create_tween()
	_hover_tween.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter("hover_glow", v),
		cur,
		target,
		duration_sec
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_confirm_wipe(duration_sec: float = 0.32, reduce_motion: bool = false, on_finished: Callable = Callable()) -> void:
	if _wipe_tween != null and _wipe_tween.is_valid():
		_wipe_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()

	_is_wiping = true
	if _mat == null or reduce_motion:
		if _mat != null:
			_mat.set_shader_parameter("wipe_progress", 1.0)
			_mat.set_shader_parameter("flash_gold", 0.0)
		_is_wiping = false
		if on_finished.is_valid():
			on_finished.call()
		return

	_mat.set_shader_parameter("wipe_progress", 0.0)
	_mat.set_shader_parameter("flash_gold", 1.0)

	_wipe_tween = create_tween()
	_wipe_tween.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter("wipe_progress", v),
		0.0,
		1.0,
		duration_sec
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_wipe_tween.tween_callback(func() -> void:
		_is_wiping = false
		if on_finished.is_valid():
			on_finished.call()
	)

	_flash_tween = create_tween()
	_flash_tween.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter("flash_gold", v),
		1.0,
		0.0,
		duration_sec * 0.88
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func reset_confirmed(duration_sec: float = 0.16, reduce_motion: bool = false) -> void:
	_is_wiping = false
	if _wipe_tween != null and _wipe_tween.is_valid():
		_wipe_tween.kill()
		_wipe_tween = null
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
		_flash_tween = null
	if _mat == null:
		return
	_mat.set_shader_parameter("flash_gold", 0.0)
	var cur: float = float(_mat.get_shader_parameter("wipe_progress"))
	if reduce_motion or cur <= 0.001:
		_mat.set_shader_parameter("wipe_progress", 0.0)
		return
	_wipe_tween = create_tween()
	_wipe_tween.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter("wipe_progress", v),
		cur,
		0.0,
		duration_sec
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func get_wipe_progress() -> float:
	if _mat == null:
		return 0.0
	return float(_mat.get_shader_parameter("wipe_progress"))


func get_hover_glow() -> float:
	if _mat == null:
		return 0.0
	return float(_mat.get_shader_parameter("hover_glow"))


func is_wiping() -> bool:
	return _is_wiping


func kill_all_tweens() -> void:
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = null
	if _wipe_tween != null and _wipe_tween.is_valid():
		_wipe_tween.kill()
	_wipe_tween = null
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
