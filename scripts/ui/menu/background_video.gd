class_name BackgroundVideo
extends Control

## Controlador do vídeo de fundo em loop do Menu Principal (Rivals Café).
## - Reprodução automática contínua em Ogg Theora (VideoStreamPlayer), sem áudio e sem controles.
## - Preserva proporção 16:9 sem deformação e sem reiniciar durante navegação da UI.
## - Camada limpa sobreposta apenas sobre os dois carrinhos estáticos do vídeo para permitir
##   a corrida 3D independente em tempo real sem sobrepor carros fantasmas.
## - Fallback estático automático quando modo estático estiver ativo ou se o vídeo falhar.

signal video_looped(count: int)

const VIDEO_PATH := "res://assets/video/main_menu_bg.ogv"
const FALLBACK_IMAGE_PATH := "res://assets/ui/main_menu/menu_bg_fallback.png"
const CLEAN_PATCH_PATH := "res://assets/ui/main_menu/oval_track_clean_patch.png"

var fallback_rect: TextureRect
var video_player: VideoStreamPlayer
var clean_track_patch: TextureRect

var static_mode: bool = false
var has_valid_video: bool = false
var loop_count: int = 0
var _last_stream_pos: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

	# 1. Imagem estática de fallback (sempre carregada por baixo -> evita frame preto entre loops!)
	fallback_rect = TextureRect.new()
	fallback_rect.name = "FallbackImage"
	fallback_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fallback_rect.stretch_mode = TextureRect.STRETCH_SCALE
	fallback_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(FALLBACK_IMAGE_PATH):
		fallback_rect.texture = load(FALLBACK_IMAGE_PATH) as Texture2D
	add_child(fallback_rect)

	# 2. VideoStreamPlayer nativo (Ogg Theora sem áudio, loop contínuo, sem controles)
	video_player = VideoStreamPlayer.new()
	video_player.name = "CafeVideoPlayer"
	video_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	video_player.expand = true
	video_player.autoplay = false
	video_player.loop = true
	video_player.volume_db = -80.0
	video_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(video_player)

	if ResourceLoader.exists(VIDEO_PATH):
		var stream: VideoStream = load(VIDEO_PATH) as VideoStream
		if stream != null:
			video_player.stream = stream
			has_valid_video = true

	# 3. Patch limpo de asfalto cobrindo EXCLUSIVAMENTE os dois carrinhos estáticos pintados no vídeo
	#    (mantém 100% dos personagens, folhas, lago e luzes do vídeo animando ao vivo!)
	clean_track_patch = TextureRect.new()
	clean_track_patch.name = "CleanOvalTrackPatch"
	clean_track_patch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clean_track_patch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clean_track_patch.stretch_mode = TextureRect.STRETCH_SCALE
	clean_track_patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(CLEAN_PATCH_PATH):
		clean_track_patch.texture = load(CLEAN_PATCH_PATH) as Texture2D
	add_child(clean_track_patch)

	_apply_playback_state()


func set_static_mode(enabled: bool) -> void:
	if static_mode == enabled:
		return
	static_mode = enabled
	_apply_playback_state()


func _apply_playback_state() -> void:
	if video_player == null:
		return
	if static_mode or not has_valid_video:
		if video_player.is_playing():
			video_player.stop()
		video_player.visible = false
		# Fallback já tem o asfalto limpo embutido
		if clean_track_patch != null:
			clean_track_patch.visible = false
		return

	video_player.visible = true
	if clean_track_patch != null:
		clean_track_patch.visible = true
	if not video_player.is_playing():
		video_player.play()


func is_video_playing() -> bool:
	return video_player != null and video_player.visible and video_player.is_playing()


func get_stream_position() -> float:
	return video_player.stream_position if video_player != null else 0.0


func _process(_delta: float) -> void:
	if static_mode or not has_valid_video or video_player == null:
		return
	if not video_player.is_playing():
		# Garante continuidade automática caso algum backend encerre antes do loop nativo
		video_player.play()
		loop_count += 1
		video_looped.emit(loop_count)
		_last_stream_pos = 0.0
		return

	var pos: float = video_player.stream_position
	if _last_stream_pos > 1.0 and pos + 0.5 < _last_stream_pos:
		loop_count += 1
		video_looped.emit(loop_count)
	_last_stream_pos = pos
