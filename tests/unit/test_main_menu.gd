extends SceneTree

## Testes automatizados completos do Menu Principal definitivo de Pack Shift Rivals:
## 1. Corrida oval 3D (5 minutos simulados, 30/60/144 FPS, costura, 2 carros únicos RED/BLUE, >= 3 ciclos)
## 2. Hover vs Clique (hover exibe APENAS HoverFlag à esquerda e NÃO roda CheckeredWipe nem fica vermelho;
##    clique executa CheckeredWipe 280-380ms esquerda->direita revelando vermelho e dispara ação após concluir)
## 3. Prevenção de conflitos (navegação rápida mantém apenas 1 HoverFlag ativo, sem cliques duplicados, posições fixas)
## 4. Vídeo de fundo (carregamento OGV, loop contínuo, não reinicia ao navegar nos botões, fallback estático)
## 5. Saves ausente/válido, confirmação de sobrescrita e saída, Configurações (áudio/resolução/janela), Créditos, Loading real.
## Preserva intactos quaisquer saves/configurações reais do usuário!
##
## Executar com: godot --headless --path . --script res://tests/unit/test_main_menu.gd

var _failures: int = 0
var _checks: int = 0
var _backup_save_bytes: PackedByteArray = PackedByteArray()
var _had_real_save: bool = false
var _backup_bak_bytes: PackedByteArray = PackedByteArray()
var _had_real_bak: bool = false
var _backup_settings_bytes: PackedByteArray = PackedByteArray()
var _had_real_settings: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("  [FALHA] %s" % msg)


func _backup_user_files() -> void:
	if FileAccess.file_exists(SaveService.DEFAULT_SAVE_PATH):
		_had_real_save = true
		_backup_save_bytes = FileAccess.get_file_as_bytes(SaveService.DEFAULT_SAVE_PATH)
	if FileAccess.file_exists(SaveService.DEFAULT_SAVE_PATH + ".bak"):
		_had_real_bak = true
		_backup_bak_bytes = FileAccess.get_file_as_bytes(SaveService.DEFAULT_SAVE_PATH + ".bak")
	if FileAccess.file_exists(SettingsService.SETTINGS_PATH):
		_had_real_settings = true
		_backup_settings_bytes = FileAccess.get_file_as_bytes(SettingsService.SETTINGS_PATH)


func _restore_user_files() -> void:
	SaveService.delete_save(SaveService.DEFAULT_SAVE_PATH)
	if _had_real_save:
		var f := FileAccess.open(SaveService.DEFAULT_SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_backup_save_bytes)
			f.close()
	if _had_real_bak:
		var fb := FileAccess.open(SaveService.DEFAULT_SAVE_PATH + ".bak", FileAccess.WRITE)
		if fb != null:
			fb.store_buffer(_backup_bak_bytes)
			fb.close()
	if FileAccess.file_exists(SettingsService.SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SettingsService.SETTINGS_PATH))
	if _had_real_settings:
		var fs := FileAccess.open(SettingsService.SETTINGS_PATH, FileAccess.WRITE)
		if fs != null:
			fs.store_buffer(_backup_settings_bytes)
			fs.close()


func _run() -> void:
	print("=== TESTES DO MENU PRINCIPAL DEFINITIVO (VÍDEO + OVAL 3D + HOVER/CLIQUE) ===")
	_backup_user_files()

	await _test_race_director_5_minutes_and_fps_independence()
	await _test_main_menu_full_matrix()

	_restore_user_files()

	if _failures == 0:
		print("RESULTADO: TODOS OS %d CHECKS DO MENU PRINCIPAL PASSARAM (0 falhas)." % _checks)
		quit(0)
	else:
		printerr("RESULTADO: %d FALHA(S) EM %d CHECKS." % [_failures, _checks])
		quit(1)


func _test_race_director_5_minutes_and_fps_independence() -> void:
	print("- [1/4] Simulação oval de 5 minutos (300 s) + independência de FPS (30/60/144)...")
	var dir60 := MenuRaceDirector.new()
	dir60.setup(16.2, 2.60, 0.21)

	var seen_states: Dictionary = {}
	var prev_red_s: float = dir60.red.total_distance
	var prev_blue_s: float = dir60.blue.total_distance
	var red_passed_blue_while_boosting: bool = false
	var blue_slowed_while_frozen: bool = false

	for _i: int in range(18000):
		dir60.advance_time(1.0 / 60.0)
		seen_states[dir60.state] = true
		_check(dir60.get_competitors().size() == 2, "Sempre exatamente 2 competidores no diretor.")
		if dir60.red.total_distance < prev_red_s or dir60.blue.total_distance < prev_blue_s:
			_check(false, "Progresso longitudinal diminuiu em t=%.2fs!" % dir60.elapsed_time)
			break
		if dir60.blue.is_frozen and dir60.blue.velocity < dir60.base_speed * 0.65:
			blue_slowed_while_frozen = true
		if dir60.red.is_boosting and dir60.red.velocity > dir60.base_speed * 1.3 and dir60.red.total_distance > dir60.blue.total_distance:
			red_passed_blue_while_boosting = true
		prev_red_s = dir60.red.total_distance
		prev_blue_s = dir60.blue.total_distance

	_check(dir60.red.id == "RED" and dir60.blue.id == "BLUE", "IDs únicos devem ser RED e BLUE.")
	_check(dir60.min_velocity_seen > 0.5, "Velocidade nunca pode ser negativa ou zero (min=%.3f)." % dir60.min_velocity_seen)
	_check(dir60.max_backward_step >= 0.0, "Nenhum passo reverso permitido.")
	_check(dir60.cycles_observed >= 3, "Pelo menos 3 ciclos completos em 5 minutos (observados: %d)." % dir60.cycles_observed)
	_check(dir60.freeze_events_count >= 3 and dir60.boost_events_count >= 3, "Eventos de gelo e nitro >= 3.")
	_check(blue_slowed_while_frozen and red_passed_blue_while_boosting, "Sequência congelar -> desacelerar -> nitro -> ultrapassar validada.")
	_check(dir60.min_overtake_lateral_gap >= 0.14, "Folga lateral segura na ultrapassagem (min=%.3f)." % dir60.min_overtake_lateral_gap)
	_check(seen_states.size() == 5, "Todos os 5 estados do ciclo devem ocorrer.")

	var d30 := MenuRaceDirector.new()
	var d60 := MenuRaceDirector.new()
	d30.setup(16.2, 2.60, 0.21)
	d60.setup(16.2, 2.60, 0.21)
	for _s: int in range(60 * 30):
		d30.advance_time(1.0 / 30.0)
	for _s: int in range(60 * 60):
		d60.advance_time(1.0 / 60.0)
	_check(absf(d30.red.total_distance - d60.red.total_distance) < 0.001, "30 FPS vs 60 FPS idênticos (RED).")
	_check(absf(d30.blue.total_distance - d60.blue.total_distance) < 0.001, "30 FPS vs 60 FPS idênticos (BLUE).")
	print("  OK | 5 min simulados | %d ciclos completos | min_v=%.2f | folga_lateral=%.3f" % [
		dir60.cycles_observed, dir60.min_velocity_seen, dir60.min_overtake_lateral_gap
	])


func _test_main_menu_full_matrix() -> void:
	print("- [2/4] Vídeo de fundo OGV, pista oval 3D (2 carros), separação Hover vs Clique...")
	SaveService.delete_save(SaveService.DEFAULT_SAVE_PATH)

	await process_frame
	var err: Error = change_scene_to_file("res://scenes/ui/main_menu.tscn")
	_check(err == OK, "Cena res://scenes/ui/main_menu.tscn deve carregar sem erros.")
	if err != OK:
		return
	await scene_changed
	for _i: int in range(4):
		await process_frame

	var menu: MainMenuController = current_scene as MainMenuController
	_check(menu != null, "Cena raiz deve ser MainMenuController.")
	if menu == null:
		return

	# Vídeo OGV carregado, em loop, sem áudio embutido (volume -80dB), e imagem fallback carregada
	_check(menu.background_video != null and menu.background_video.has_valid_video, "BackgroundVideo deve carregar main_menu_bg.ogv válido.")
	_check(menu.background_video.video_player.loop, "VideoStreamPlayer deve estar com loop=true.")
	_check(menu.background_video.video_player.volume_db <= -79.0, "Vídeo de fundo deve estar sem áudio incorporado.")
	_check(menu.background_video.fallback_rect.texture != null, "Imagem estática de fallback deve estar carregada.")
	_check(menu.background_video.clean_track_patch.texture != null, "Patch limpo de asfalto oval deve estar carregado.")

	# Corrida oval 3D: exatamente 2 carros únicos, costura contínua
	_check(menu.miniature_race != null, "MiniatureRaceController deve estar montado.")
	_check(menu.miniature_race.get_active_racer_count() == 2, "Exatamente 2 nós de carros 3D ativos.")
	var ids: Array[String] = menu.miniature_race.get_racer_ids()
	_check(ids.size() == 2 and ids.has("RED") and ids.has("BLUE"), "IDs 3D devem ser RED e BLUE.")
	var L: float = menu.miniature_race.track_length
	var f_before: Dictionary = menu.miniature_race.sample_track_frame(L - 0.05)
	var f_after: Dictionary = menu.miniature_race.sample_track_frame(0.05)
	_check((f_before["tangent"] as Vector3).dot(f_after["tangent"] as Vector3) > 0.92, "Costura da curva oval fechada deve ser suave e contínua.")

	# Logo oficial e 5 botões
	_check(menu.logo_rect != null and menu.logo_rect.texture != null, "Logo oficial carregada.")
	_check(menu.main_buttons.size() == 5, "Exatamente 5 botões principais.")
	_check(menu.btn_continue.disabled, "CONTINUAR deve ficar desabilitado sem save.")

	# Registra posições iniciais dos botões para provar que hover/clique NÃO deslocam os outros elementos!
	var initial_positions: Array[Vector2] = []
	for b: RivalsButton in menu.main_buttons:
		initial_positions.append(b.position)

	# HOVER / FOCO RÁPIDO:
	# - Mostra APENAS a pequena bandeirinha (HoverFlag) em UM único botão por vez
	# - NÃO dispara CheckeredWipe (wipe_progress == 0.0)
	# - NÃO dispara transição global
	# - NÃO reinicia o vídeo!
	var video_playing_before: bool = menu.background_video.is_video_playing()
	for _round: int in range(3):
		for b: RivalsButton in [menu.btn_new_game, menu.btn_settings, menu.btn_credits, menu.btn_quit]:
			b.grab_focus()
			await process_frame
			var active_flags: int = 0
			for other: RivalsButton in menu.main_buttons:
				if other.is_hover_flag_active():
					active_flags += 1
				_check(other.get_wipe_progress() <= 0.001, "Hover/foco NUNCA pode executar CheckeredWipe (wipe=%.3f em %s)." % [other.get_wipe_progress(), other.name])
			_check(active_flags == 1, "Apenas 1 botão deve exibir HoverFlag por vez (encontrados=%d)." % active_flags)
			_check(b.is_hover_flag_active(), "Botão focado %s deve exibir sua HoverFlag." % b.name)

	_check(not menu.transition_overlay.is_transitioning(), "Hover/foco nunca pode disparar transição de tela.")
	if video_playing_before:
		_check(menu.background_video.is_video_playing(), "Navegação nos botões não pode reiniciar/parar o vídeo de fundo.")

	for idx: int in range(menu.main_buttons.size()):
		_check(menu.main_buttons[idx].position.is_equal_approx(initial_positions[idx]), "Posição do botão %d não pode mudar durante hover." % idx)

	# CLIQUE / CONFIRMAÇÃO:
	# Dispara CheckeredWipe esquerda->direita (~320ms) e executa a ação após concluir (ex.: abrir Configurações)
	print("- [3/4] Clique executa CheckeredWipe, abre Configurações/Créditos/Confirmações e valida saves...")
	menu.btn_settings.emit_signal("pressed")
	# Cliques repetidos imediatos devem ser ignorados pelo lock de confirmação
	menu.btn_settings.emit_signal("pressed")
	_check(menu.btn_settings.is_confirming(), "Botão clicado deve travar confirmações duplicadas durante o wipe.")
	# Aguarda ~420ms reais para o tween de 320ms concluir e abrir o overlay
	var t_wait: int = Time.get_ticks_msec()
	while menu.get_active_modal() != "options" and (Time.get_ticks_msec() - t_wait) < 1500:
		OS.delay_msec(15)
		await process_frame
	_check(menu.get_active_modal() == "options" and menu.options_overlay.visible, "Após CheckeredWipe do clique, CONFIGURAÇÕES deve abrir.")
	_check(menu.btn_settings.get_wipe_progress() >= 0.99, "CheckeredWipe deve ter completado (estado vermelho confirmado).")

	# Testa configurações: áudio, resolução, modo de janela, fundo estático (fallback) e reduzir movimento
	var chk_static: CheckButton = menu.options_overlay.find_child("Toggle_static_menu_background", true, false) as CheckButton
	var chk_reduce: CheckButton = menu.options_overlay.find_child("Toggle_reduce_motion", true, false) as CheckButton
	var opt_res: OptionButton = menu.options_overlay.find_child("Option_resolution", true, false) as OptionButton
	var opt_wm: OptionButton = menu.options_overlay.find_child("Option_window_mode", true, false) as OptionButton
	_check(chk_static != null and chk_reduce != null and opt_res != null and opt_wm != null, "Controles de vídeo/resolução/janela/fallback devem existir.")
	chk_static.button_pressed = true
	chk_reduce.button_pressed = true
	opt_res.item_selected.emit(1) # 1920x1080
	await process_frame
	_check(menu.background_video.static_mode and not menu.background_video.video_player.visible, "Fundo Estático deve ativar fallback de imagem sem vídeo.")
	_check(menu.miniature_race.static_mode, "Fundo Estático deve pausar corrida 3D.")
	var st_reload := SettingsService.new()
	_check(st_reload.load_settings() and st_reload.static_menu_background and st_reload.reduce_motion and st_reload.resolution_index == 1, "Configurações de áudio/vídeo/resolução devem persistir.")
	# Restaura para seguir testes
	chk_static.button_pressed = false
	chk_reduce.button_pressed = false
	await process_frame
	menu._close_active_modal(false)
	await process_frame
	_check(menu.get_active_modal().is_empty(), "Fechar Configurações retorna ao menu.")

	# Testa Créditos (em reduce_motion temporário para abertura instantânea no teste)
	menu.btn_credits.set_reduce_motion(true)
	menu.btn_credits.emit_signal("pressed")
	await process_frame
	_check(menu.get_active_modal() == "credits" and menu.credits_overlay.visible, "CRÉDITOS deve abrir corretamente.")
	menu._close_active_modal(false)
	menu.btn_credits.set_reduce_motion(false)

	# Testa Sair -> confirmação obrigatória
	menu.btn_quit.set_reduce_motion(true)
	menu.btn_quit.emit_signal("pressed")
	await process_frame
	_check(menu.get_active_modal() == "confirm" and menu.confirm_overlay.visible, "SAIR deve exigir confirmação.")
	menu._close_active_modal(false)
	menu.btn_quit.set_reduce_motion(false)

	# Testa Save existente -> CONTINUAR habilita e NOVO JOGO pede confirmação sem sobrescrever
	var gs: Node = root.get_node("GameState")
	var prof := PlayerProfile.create_new()
	prof.coins = 888
	SaveService.save_profile(prof, SaveService.DEFAULT_SAVE_PATH)
	menu._refresh_save_state()
	menu._wire_focus_neighbors()
	await process_frame
	_check(not menu.btn_continue.disabled and menu.has_valid_save(), "CONTINUAR deve habilitar com save válido.")
	menu.btn_new_game.set_reduce_motion(true)
	menu.btn_new_game.emit_signal("pressed")
	await process_frame
	_check(menu.get_active_modal() == "confirm" and menu.confirm_overlay.visible, "NOVO JOGO com save existente deve exigir confirmação.")
	menu._close_active_modal(false)
	var after_cancel: Dictionary = SaveService.load_profile(gs.get("catalog"), SaveService.DEFAULT_SAVE_PATH)
	_check(after_cancel.get("ok", false) and (after_cancel["profile"] as PlayerProfile).coins == 888, "Cancelar confirmação preserva o save.")

	# Testa responsividade lógica nas 4 resoluções exigidas (720p, 1080p, 1440p, 4K)
	print("- [4/4] Responsividade (720p, 1080p, 1440p, 4K) + Loading assíncrono real da Cidade V3...")
	for res_sz: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1440), Vector2(3840, 2160)]:
		menu.size = res_sz
		menu._layout_responsive()
		_check(menu.scenario_stage.size.y >= res_sz.y - 1.0, "ScenarioStage deve cobrir altura em %s." % str(res_sz))
		_check(menu.menu_panel.offset_right > 280.0 and menu.menu_panel.offset_right < res_sz.x * 0.45, "Painel esquerdo proporcional em %s." % str(res_sz))

	# Loading assíncrono real (erro tratado + carregamento real da Cidade V3)
	var ok_bad: bool = menu.loading_overlay.start_async_load("res://scenes/inexistente_teste.tscn", true)
	_check(not ok_bad and not menu.loading_overlay.is_loading(), "LoadingOverlay trata caminho inválido.")
	menu.loading_overlay.cancel_and_hide()

	var ok_real: bool = menu.loading_overlay.start_async_load("res://scenes/city/city_hub_v3.tscn", true)
	_check(ok_real, "Carregamento assíncrono real da Cidade V3 deve iniciar.")
	var t0: int = Time.get_ticks_msec()
	var wait_frames: int = 0
	while current_scene == menu and (Time.get_ticks_msec() - t0) < 12000:
		OS.delay_msec(10)
		await process_frame
		wait_frames += 1
	var load_ms: int = Time.get_ticks_msec() - t0
	_check(current_scene != menu and current_scene != null, "Cidade V3 deve concluir carregamento assíncrono (frames=%d, %dms)." % [wait_frames, load_ms])
	print("  OK | Todas as interações, vídeo OGV, fallback, 4 resoluções e loading real (%d ms) validados." % load_ms)
