class_name MenuLoadingOverlay
extends Control

## Carregamento assíncrono real usando ResourceLoader.load_threaded_request / get_status.
## Pré-carrega recursos essenciais da cidade (cidade_v3.glb, casa_v3_acabamento.glb + cena alvo)
## sem barra fictícia: exibe progresso real agregado + indicador responsivo e trata falhas com fallback.

signal load_failed(reason: String)

const MODAL_PATCH := "res://assets/ui/main_menu/modal_panel_9patch.png"
const FONT_PIXEL := "res://assets/ui/main_menu/rivals_pixel_font.fnt"

const ESSENTIAL_CITY_PRELOADS: Array[String] = [
	"res://assets/models/city/cidade_v3.glb",
	"res://assets/models/city/casa_v3_acabamento.glb",
]

const TIPS: Array[String] = [
	"DICA: Digitalize suas novas miniaturas no Scanner da Garagem antes de correr.",
	"DICA: Raridade valoriza a coleção, mas a classe e a pista definem a melhor escolha.",
	"DICA: Cartas equipadas que você não usar na corrida continuam salvas no estoque.",
	"DICA: Observe o loadout do rival antes de desafiar para preparar contrajogadas.",
	"DICA: Pressione [M] na cidade para abrir o mapa e [P] para checar seu celular.",
]

var _target_scene_path: String = ""
var _queue_paths: Array[String] = []
var _loaded_resources: Dictionary = {}
var _is_loading: bool = false
var _reduce_motion: bool = false
var _elapsed: float = 0.0

var _status_label: Label
var _percent_label: Label
var _tip_label: Label
var _progress_bar: ProgressBar
var _pulse_bar: ColorRect
var _error_box: VBoxContainer
var _error_label: Label
var _btn_retry_back: RivalsButton
var _on_cancel_cb: Callable


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.05, 0.07, 0.96)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame := NinePatchRect.new()
	frame.custom_minimum_size = Vector2(560.0, 270.0)
	frame.patch_margin_left = 24
	frame.patch_margin_right = 24
	frame.patch_margin_top = 24
	frame.patch_margin_bottom = 24
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(MODAL_PATCH):
		frame.texture = load(MODAL_PATCH) as Texture2D
	center.add_child(frame)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	frame.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var px_font: Font = load(FONT_PIXEL) as Font if ResourceLoader.exists(FONT_PIXEL) else null

	_status_label = Label.new()
	_status_label.text = "CARREGANDO CIDADE..."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if px_font != null:
		_status_label.add_theme_font_override("font", px_font)
	_status_label.add_theme_font_size_override("font_size", 22)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.42, 1.0))
	vbox.add_child(_status_label)

	var bar_wrap := Control.new()
	bar_wrap.custom_minimum_size = Vector2(460.0, 22.0)
	vbox.add_child(bar_wrap)

	_progress_bar = ProgressBar.new()
	_progress_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.14, 0.09, 0.11, 1.0)
	bg_sb.border_color = Color(0.92, 0.70, 0.26, 1.0)
	bg_sb.set_border_width_all(2)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.84, 0.21, 0.16, 1.0)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	bar_wrap.add_child(_progress_bar)

	_pulse_bar = ColorRect.new()
	_pulse_bar.color = Color(1.0, 0.85, 0.38, 0.72)
	_pulse_bar.size = Vector2(76.0, 14.0)
	_pulse_bar.position = Vector2(4.0, 4.0)
	_pulse_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_child(_pulse_bar)

	_percent_label = Label.new()
	_percent_label.text = "0%"
	_percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if px_font != null:
		_percent_label.add_theme_font_override("font", px_font)
	_percent_label.add_theme_font_size_override("font_size", 16)
	_percent_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84, 1.0))
	vbox.add_child(_percent_label)

	_tip_label = Label.new()
	_tip_label.text = TIPS[0]
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.add_theme_font_size_override("font_size", 14)
	_tip_label.add_theme_color_override("font_color", Color(0.86, 0.80, 0.72, 1.0))
	vbox.add_child(_tip_label)

	_error_box = VBoxContainer.new()
	_error_box.visible = false
	_error_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_error_box)

	_error_label = Label.new()
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.40, 1.0))
	_error_box.add_child(_error_label)

	_btn_retry_back = RivalsButton.new()
	_btn_retry_back.button_label = "VOLTAR AO MENU"
	_btn_retry_back.label_font_size = 18
	_btn_retry_back.custom_minimum_size = Vector2(260.0, 48.0)
	_btn_retry_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_btn_retry_back.activated.connect(func(_b: RivalsButton) -> void:
		cancel_and_hide()
		if _on_cancel_cb.is_valid():
			_on_cancel_cb.call()
	)
	_error_box.add_child(_btn_retry_back)


func start_async_load(scene_path: String, reduce_motion: bool = false, on_cancel: Callable = Callable()) -> bool:
	_target_scene_path = scene_path
	_reduce_motion = reduce_motion
	_on_cancel_cb = on_cancel
	_elapsed = 0.0
	_queue_paths.clear()
	_loaded_resources.clear()
	_error_box.visible = false
	_progress_bar.value = 0.0
	_percent_label.text = "Preparando recursos..."
	_status_label.text = "CARREGANDO CIDADE..."
	_tip_label.text = TIPS[int(Time.get_ticks_msec() / 1000) % TIPS.size()]
	visible = true

	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		_show_error("Cena não encontrada: %s" % scene_path)
		return false

	# Enfileira recursos essenciais da cidade + cena alvo sem carregar o catálogo inteiro desnecessariamente
	if scene_path.ends_with("city_hub_v3.tscn"):
		for res_path: String in ESSENTIAL_CITY_PRELOADS:
			if ResourceLoader.exists(res_path):
				_queue_paths.append(res_path)
	_queue_paths.append(scene_path)

	for p: String in _queue_paths:
		var err: Error = ResourceLoader.load_threaded_request(p, "", false)
		if err != OK:
			_show_error("Não foi possível iniciar o carregamento assíncrono de %s (erro %d)." % [p.get_file(), err])
			return false

	_is_loading = true
	return true


func is_loading() -> bool:
	return _is_loading


func cancel_and_hide() -> void:
	_is_loading = false
	_queue_paths.clear()
	_loaded_resources.clear()
	visible = false


func _show_error(msg: String) -> void:
	_is_loading = false
	_status_label.text = "ERRO NO CARREGAMENTO"
	_error_label.text = msg
	_error_box.visible = true
	_pulse_bar.visible = false
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_ui_sfx", "ui_error", 100)
	_btn_retry_back.grab_focus()
	load_failed.emit(msg)


func _process(delta: float) -> void:
	if not _is_loading or _queue_paths.is_empty():
		return
	_elapsed += delta

	if not _reduce_motion and _progress_bar.size.x > 90.0:
		_pulse_bar.visible = true
		var travel: float = _progress_bar.size.x - _pulse_bar.size.x - 8.0
		var u: float = 0.5 - 0.5 * cos(_elapsed * 3.4)
		_pulse_bar.position.x = 4.0 + travel * u
	else:
		_pulse_bar.visible = false

	var total_progress: float = 0.0
	var all_loaded: bool = true

	for p: String in _queue_paths:
		if _loaded_resources.has(p):
			total_progress += 1.0
			continue

		var prog_arr: Array = []
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(p, prog_arr)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				all_loaded = false
				if not prog_arr.is_empty():
					total_progress += clampf(float(prog_arr[0]), 0.0, 0.99)
			ResourceLoader.THREAD_LOAD_LOADED:
				var res: Resource = ResourceLoader.load_threaded_get(p)
				if res == null:
					_show_error("Recurso retornou nulo ao concluir carregamento: %s" % p.get_file())
					return
				_loaded_resources[p] = res
				total_progress += 1.0
			ResourceLoader.THREAD_LOAD_FAILED:
				_show_error("Falha ao carregar recurso essencial: %s" % p.get_file())
				return
			ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_show_error("Recurso inválido ou interrompido: %s" % p.get_file())
				return

	var pct: float = clampf((total_progress / float(_queue_paths.size())) * 100.0, 0.0, 100.0)
	_progress_bar.value = pct
	if pct > 0.5:
		_percent_label.text = "%d%%" % int(round(pct))
	else:
		_percent_label.text = "Carregando recursos da cidade..."

	if all_loaded:
		_is_loading = false
		_progress_bar.value = 100.0
		_percent_label.text = "100%"
		var packed: PackedScene = _loaded_resources.get(_target_scene_path, null) as PackedScene
		if packed == null:
			_show_error("Cena alvo carregada não é um PackedScene válido.")
			return
		var err: Error = get_tree().change_scene_to_packed(packed)
		if err != OK:
			_show_error("Erro ao alternar para a cidade (código %d)." % err)
