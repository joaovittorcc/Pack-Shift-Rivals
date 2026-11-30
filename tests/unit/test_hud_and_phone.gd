extends SceneTree

## Testes automatizados da HUD Retrô Moderna, Celular, Mochila [Tab] e Mapa [M].
## Executar com: godot --headless --path . --fixed-fps 60 --script res://tests/unit/test_hud_and_phone.gd

var _passed: bool = true
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		push_error("FALHA: " + msg)
		_passed = false


func _tap_key(code: Key) -> void:
	var ev_down := InputEventKey.new()
	ev_down.keycode = code
	ev_down.physical_keycode = code
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	var ev_up := InputEventKey.new()
	ev_up.keycode = code
	ev_up.physical_keycode = code
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	Input.flush_buffered_events()


func _run() -> void:
	await process_frame
	if change_scene_to_file("res://scenes/city/city_hub_v3.tscn") != OK:
		push_error("Cidade V3 não carregou.")
		quit(1)
		return
	await scene_changed
	for _i: int in range(4):
		await process_frame

	var city: Node = current_scene
	var gs: Node = root.get_node("GameState")
	var profile: PlayerProfile = gs.get("profile")
	var catalog: ContentCatalog = gs.get("catalog")
	var ui: Node = city.get("_ui")
	var hud: Control = ui.get("hud_overlay") as Control
	var sky: Node = city.get("_sky_controller")

	const STATE_NONE: int = 0
	const STATE_PHONE: int = 1
	const STATE_BACKPACK: int = 2
	const STATE_MAP: int = 3

	_check(ui != null and hud != null, "CityHudOverlay precisa estar montado.")
	_check(not ui.get("_legacy_top_panel").visible, "Barras antigas da HUD precisam ficar ocultas.")
	_check(not ui.get("_legacy_obj_panel").visible, "Barra antiga de objetivo precisa ficar oculta.")

	# 1. Saldo real + saldo grande + relógio sincronizado
	var coins_lbl: Label = hud.get("_lbl_coins_val") as Label
	_check(coins_lbl.text == str(profile.coins), "Saldo inicial da HUD deve refletir GameState.profile.coins.")
	profile.coins = 987650
	ui.call("refresh_hud")
	_check(coins_lbl.text == "987650", "Saldo grande (987650) precisa sincronizar na HUD.")
	profile.coins = PlayerProfile.INITIAL_COINS
	ui.call("refresh_hud")

	sky.call("set_time_of_day", 21.267)
	hud.call("refresh_all")
	var clock_lbl: Label = hud.get("_lbl_clock") as Label
	_check(clock_lbl.text == "21:16", "Relógio da HUD precisa refletir DayNightSkyController (esperado 21:16, obtido %s)." % clock_lbl.text)

	# 2. Grade do Celular: Agenda + exatamente 6 apps (sem Mapa e sem Calendário duplicado)
	var app_grid: GridContainer = hud.find_child("AppGrid", true, false) as GridContainer
	_check(app_grid != null and app_grid.get_child_count() == 6, "Grade do celular precisa ter exatamente 6 ícones (3x2).")
	_check(hud.find_child("AgendaCard", true, false) != null, "Cartão horizontal Agenda precisa existir na Home.")
	_check(hud.find_child("App_mapa", true, false) == null, "Não deve existir aplicativo Mapa dentro do celular.")
	_check(hud.find_child("App_colecao", true, false) != null, "Aplicativo Coleção precisa estar na grade 3x2.")

	# 3. Objetivos múltiplos + J abre Missões direto e limpa aviso sem apagar objetivos
	var active_objs: Array = gs.call("get_active_objectives")
	_check(active_objs.size() >= 2, "Perfil inicial deve suportar múltiplos objetivos simultâneos.")
	_check(bool(hud.call("is_objective_hint_visible")), "Aviso 'Novo objetivo — aperte J' deve aparecer para objetivo não lido.")
	_tap_key(KEY_J)
	await process_frame
	_check(int(hud.call("get_overlay_state")) == STATE_PHONE, "Tecla J deve abrir o celular.")
	_check(str(hud.call("get_current_phone_page")) == "missoes", "Tecla J deve abrir diretamente na página Missões.")
	_check(not bool(hud.call("is_objective_hint_visible")), "Aviso de objetivo deve sumir após abrir Missões com J.")
	_check(gs.call("get_active_objectives").size() == active_objs.size(), "Abrir Missões não pode apagar objetivos ativos.")

	# 4. Esc navega subpágina -> Home -> Fechado -> Menu de Pausa
	_tap_key(KEY_ESCAPE)
	await process_frame
	_check(int(hud.call("get_overlay_state")) == STATE_PHONE and str(hud.call("get_current_phone_page")) == "home", "1º Esc em subpágina deve voltar à Home do celular.")
	_tap_key(KEY_ESCAPE)
	await process_frame
	_check(int(hud.call("get_overlay_state")) == STATE_NONE, "2º Esc na Home deve fechar o celular.")
	_tap_key(KEY_ESCAPE)
	await process_frame
	_check(bool(ui.call("is_modal_open")), "Esc sem overlay aberto deve abrir o menu de Pausa existente.")
	_tap_key(KEY_ESCAPE)
	await process_frame
	_check(not bool(ui.call("is_modal_open")), "Esc na Pausa deve fechar a Pausa.")

	# 5. Badge dinâmico de mensagens (0 -> oculto, 3 -> visível, leitura -> oculto)
	_check(not bool(hud.call("is_message_badge_visible")), "Badge de mensagens deve ficar oculto com 0 não lidas.")
	gs.call("push_inbox_message", "Lucas", "Desafio na esquina", "Te espero no oval!")
	gs.call("push_inbox_message", "Marina", "Avenida do Porto", "Traz teu melhor Classe B.")
	gs.call("push_inbox_message", "Liga Rivals", "Copa da Praça", "Inscrições abertas.")
	hud.call("refresh_all")
	_check(bool(hud.call("is_message_badge_visible")), "Badge de mensagens deve aparecer quando há não lidas.")
	_check((hud.get("_lbl_msg_badge") as Label).text == "3", "Badge de mensagens deve mostrar contagem exata 3.")
	hud.call("open_phone", "mensagens")
	await process_frame
	_check(not bool(hud.call("is_message_badge_visible")), "Badge deve sumir ao ler as mensagens.")
	hud.call("close_overlay")
	await process_frame

	# 6. Exclusividade entre Mochila [Tab], Mapa [M] e Celular [P] + zero vazamento de movimento
	_tap_key(KEY_TAB)
	await process_frame
	_check(int(hud.call("get_overlay_state")) == STATE_BACKPACK, "Tab deve abrir a Mochila ilimitada.")
	var player: CharacterBody3D = city.get("_player") as CharacterBody3D
	var pos_before: Vector3 = player.position
	var ev_w := InputEventKey.new()
	ev_w.keycode = KEY_W
	ev_w.physical_keycode = KEY_W
	ev_w.pressed = true
	Input.parse_input_event(ev_w)
	for _f: int in range(10):
		await physics_frame
	ev_w.pressed = false
	Input.parse_input_event(ev_w)
	_check(player.position.distance_to(pos_before) < 0.01, "Movimento WASD não pode vazar para o jogador com Mochila aberta.")

	_tap_key(KEY_M)
	await process_frame
	_check(int(hud.call("get_overlay_state")) == STATE_MAP, "M deve alternar para o Mapa independente (sem sobrepor Mochila).")
	_tap_key(KEY_P)
	await process_frame
	_check(int(hud.call("get_overlay_state")) == STATE_PHONE and str(hud.call("get_current_phone_page")) == "home", "P deve alternar para a Home do Celular.")
	_tap_key(KEY_P)
	await process_frame
	_check(int(hud.call("get_overlay_state")) == STATE_NONE, "P novamente deve fechar o Celular.")

	# 7. Teste de 0 objetivos ativos (perfil completo) e inventário cheio
	for c: CarData in catalog.cars_list:
		profile.add_car(c.id, 2)
		profile.scan_car(c.id)
	profile.races_won = 5
	profile.races_played = 5
	gs.call("skip_tutorial")
	for ch: RivalData in catalog.get_championships():
		if not profile.trophies.has(ch.id):
			profile.trophies.append(ch.id)
	hud.call("refresh_all")
	_check(gs.call("get_active_objectives").is_empty(), "Com coleção e troféus completos deve suportar 0 objetivos ativos.")
	_check(not bool(hud.call("is_objective_hint_visible")), "Aviso deve ficar oculto com 0 objetivos ativos.")
	hud.call("toggle_backpack")
	await process_frame
	_check((hud.get("_backpack_content") as VBoxContainer).get_child_count() >= catalog.cars_list.size(), "Mochila ilimitada deve exibir todos os itens sem limite artificial.")
	hud.call("close_overlay")

	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await scene_changed
	if _passed:
		print("HUD & Celular: TODOS OS %d CHECKS PASSARAM (0 falhas)." % _checks)
	quit(0 if _passed else 1)
