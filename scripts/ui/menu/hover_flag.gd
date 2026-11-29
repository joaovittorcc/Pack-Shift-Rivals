class_name HoverFlag
extends Control

## Pequena bandeirinha quadriculada pixel-art que surge ao lado esquerdo do botão
## EXCLUSIVAMENTE durante hover ou foco de teclado/controle (120–180 ms),
## com opacidade suave, pequeno deslocamento horizontal e ondulação discreta.

const TEX_FLAG := "res://assets/ui/main_menu/hover_flag_pixel.png"
const SHADER_WAVE := "res://assets/shaders/menu/hover_flag_wave.gdshader"

@export var show_duration_sec: float = 0.15
@export var slide_offset_px: float = -10.0

var _tex_rect: TextureRect
var _wave_mat: ShaderMaterial
var _tween: Tween
var _is_shown: bool = false
var _reduce_motion: bool = false
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false

	_tex_rect = TextureRect.new()
	_tex_rect.name = "FlagSprite"
	_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tex_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_tex_rect.position = Vector2(slide_offset_px, 0.0)

	if ResourceLoader.exists(TEX_FLAG):
		_tex_rect.texture = load(TEX_FLAG) as Texture2D
	if ResourceLoader.exists(SHADER_WAVE):
		var sh: Shader = load(SHADER_WAVE) as Shader
		if sh != null:
			_wave_mat = ShaderMaterial.new()
			_wave_mat.shader = sh
			_wave_mat.set_shader_parameter("wave_strength", 1.0)
			_wave_mat.set_shader_parameter("time_sec", 0.0)
			_tex_rect.material = _wave_mat
	add_child(_tex_rect)


func _process(delta: float) -> void:
	if not _is_shown or _reduce_motion or _wave_mat == null:
		return
	_time += delta
	_wave_mat.set_shader_parameter("time_sec", _time)


func set_reduce_motion(enabled: bool) -> void:
	_reduce_motion = enabled
	if _wave_mat != null:
		_wave_mat.set_shader_parameter("wave_strength", 0.0 if enabled else 1.0)
	if enabled and _tex_rect != null:
		_kill_tween()
		_tex_rect.position = Vector2.ZERO
		_tex_rect.modulate.a = 1.0 if _is_shown else 0.0


func set_shown(show_flag: bool) -> void:
	if _is_shown == show_flag and (_tween == null or not _tween.is_valid()):
		return
	_is_shown = show_flag
	_kill_tween()

	if _tex_rect == null:
		return

	if _reduce_motion:
		_tex_rect.position = Vector2.ZERO
		_tex_rect.modulate.a = 1.0 if show_flag else 0.0
		return

	_tween = create_tween()
	_tween.set_parallel(true)
	if show_flag:
		_tween.tween_property(_tex_rect, "modulate:a", 1.0, show_duration_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_tex_rect, "position:x", 0.0, show_duration_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(_tex_rect, "modulate:a", 0.0, show_duration_sec * 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_tex_rect, "position:x", slide_offset_px, show_duration_sec * 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func is_flag_visible() -> bool:
	return _is_shown


func get_flag_alpha() -> float:
	return _tex_rect.modulate.a if _tex_rect != null else 0.0


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
