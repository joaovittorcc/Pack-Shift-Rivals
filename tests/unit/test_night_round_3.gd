extends SceneTree

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state: Node = root.get_node("GameState")
	_test_legacy_save(state)
	_test_synthesis(root.get_node("AudioManager"))
	await _test_city_and_race(state)
	print("Rodada 3: %d verificações, %d falha(s)." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_legacy_save(state: Node) -> void:
	state.prepare_new_game_state()
	var file := FileAccess.open(SaveService.DEFAULT_SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"schema_version": 1, "owned_cars": {"car_kitsune_kei": 1}, "scanned_cars": {},
	}))
	file.close()
	_check(state.prepare_continue_state(), "Save de schema 1 sem Breeze C1 carrega.")
	var tutorial: Dictionary = state.get_tutorial_objective()
	_check("Kitsune" in str(tutorial.get("description", "")), "O tutorial aponta para o carro C disponível.")
	state.scan_car("car_kitsune_kei")
	_check(state.get_tutorial_objective().get("progress") == "2/4", "O carro C alternativo habilita a etapa do Lucas.")


func _test_synthesis(audio: Node) -> void:
	var step: AudioStreamWAV = audio.call("_synth_footstep")
	var day: AudioStreamWAV = audio.call("_synth_city_ambience", false)
	var night: AudioStreamWAV = audio.call("_synth_city_ambience", true)
	_check(step.get_length() > 0.1 and step.get_length() < 0.2 and step.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Passo é um efeito curto sem loop.")
	_check(day.data != night.data and day.loop_end == day.data.size() / 2 and night.loop_end == night.data.size() / 2, "Dia e noite geram amostras distintas e loops completos.")
	_check(day.loop_mode == AudioStreamWAV.LOOP_FORWARD and night.loop_mode == AudioStreamWAV.LOOP_FORWARD, "As duas ambiências são contínuas.")


func _test_city_and_race(state: Node) -> void:
	state.prepare_new_game_state()
	var car_id: String = "car_breeze_c1_plus"
	state.profile.add_car(car_id, 2)
	state.scan_car(car_id)
	var corner: RivalData = state.catalog.get_rival("rival_corner_01")
	var active_plaza: Array[RivalData] = state.get_active_plaza_rivals()
	var old_rival: RivalData = active_plaza[0]
	state.pending_race = {"race_id": "r3_plaza", "rival_id": old_rival.id}
	state.complete_pending_race(1, {})
	state.pending_race = {"race_id": "r3_cup", "rival_id": "championship_plaza_b"}
	state.complete_pending_race(1, {})
	state.buy_and_open_pack("pack_cards_basic")
	_check(state.prepare_continue_state(), "Estatísticas carregam do save.")

	if not _check(change_scene_to_file("res://scenes/city/city_hub_v3.tscn") == OK, "Cidade V3 carrega."):
		return
	await scene_changed
	var ui: Node = current_scene.get("_ui")
	var hud: Node = ui.get("hud_overlay")
	var map: Node = hud.get("_full_map")
	var poi_names: Array = map.get_pois().map(func(poi: Dictionary) -> String: return poi["name"])
	_check(not poi_names.has("Rival: %s · Classe %s" % [old_rival.display_name, old_rival.max_class]), "O rival substituído não aparece no mapa.")
	var active_now: Array[RivalData] = state.get_active_plaza_rivals()
	for rival: RivalData in active_now:
		var pin_name: String = "Rival: %s · Classe %s" % [rival.display_name, rival.max_class]
		var pins: Array[Dictionary] = map.get_pois().filter(func(poi: Dictionary) -> bool:
			return poi["name"] == pin_name and poi["kind"] == "rival"
		)
		_check(pins.size() == 1, "Mapa mostra o rival ativo de classe %s." % rival.max_class)
	ui.open_rival_challenge(old_rival.id)
	_check(not ui.is_modal_open(), "Rival substituído não abre ficha.")
	var no_cards: Array[String] = []
	var denied: Dictionary = state.launch_race_against_rival(old_rival, car_id, no_cards, Vector3.ZERO)
	_check(not denied["ok"] and state.pending_race.is_empty(), "Rival substituído não aceita corrida.")
	var active_bar: Array[RivalData] = state.get_active_bar_rivals()
	for rival: RivalData in state.catalog.get_bar_rivals():
		if not active_bar.has(rival):
			ui.open_rival_challenge(rival.id)
			_check(not ui.is_modal_open(), "Rival fora da escala do Bar não abre ficha.")

	var modal: Node = ui.get("_modal_content")
	for pack_id: String in ["pack_mixed_basic", "pack_cars_trio"]:
		var pack: PackData = state.catalog.get_pack(pack_id)
		ui.open_shop(pack.shop_id)
		_check(_has_label(modal, "%s — %d moedas" % [pack.display_name, pack.price]), "Loja mostra %s." % pack.display_name)
		_check(_has_label(modal, "%s\nChances: %s" % [pack.description, pack.get_rarity_probabilities_text()]), "Loja mostra as chances antes da compra.")
	ui.close_all_modals()

	hud.open_phone()
	var button: Button = hud.find_child("App_estatisticas", true, false) as Button
	if not _check(button != null and button.is_visible_in_tree(), "Atalho de estatísticas fica na tela inicial do celular."):
		return
	button.pressed.emit()
	var phone: Node = hud.get("_subpage_content")
	_check(_has_label(phone, "Corridas: 2\nVitórias: 2\nPacotes abertos: 1\nTroféus: 1"), "Estatísticas mostram os quatro totais persistidos.")
	_check(_has_label(phone, old_rival.display_name) and _has_label(phone, "Vitórias: 1 · Derrotas: 0"), "Histórico mantém rivais que saíram da escala.")

	ui.open_sleep_confirmation(current_scene.get("_sky_controller"))
	_check(ui.is_modal_open() and not hud.is_overlay_open(), "A confirmação de sono substitui o painel aberto.")
	var sleep: Button = _find_button(ui.get("_modal_content"), "Dormir até amanhã")
	if not _check(sleep != null, "Botão de dormir está disponível."):
		return
	sleep.pressed.emit()
	sleep.pressed.emit()
	_check(state.profile.game_day == 2 and not ui.is_any_ui_open(), "O sono avança exatamente um dia e fecha a interface.")

	var selected_cards: Array[String] = ["card_turbo"]
	var validation: Dictionary = state.profile.validate_race_loadout(state.catalog, corner, car_id, selected_cards)
	_check(validation["ok"], "O carro C+ escaneado pode ser escolhido para o duelo C.")
	hud.open_phone("colecao")
	var filter: Button = _find_button(phone, "VARIANTES +")
	if not _check(filter != null, "Coleção do celular tem filtro de variantes +."):
		return
	filter.pressed.emit()
	var car: CarData = state.catalog.get_car(car_id)
	_check(_has_label(phone, "%s (×2) · Cl.C+" % car.display_name), "Filtro exibe o carro com classe C+.")
	var sale_label: String = "Vender 1 cópia (+%d moedas)" % state.get_duplicate_sale_price(car)
	var sale: Button = _find_button(phone, sale_label)
	if not _check(sale != null, "Coleção exibe botão de venda para a cópia extra."):
		return
	sale.pressed.emit()
	_check(state.profile.get_car_count(car_id) == 1 and state.profile.is_scanned(car_id), "A venda preserva a última cópia e o scan.")
	_check(_find_button(phone, sale_label) == null, "A confirmação remove o botão de venda após a última cópia extra.")
	_check(not state.sell_duplicate_car(car_id)["ok"], "É impossível vender a última cópia.")
	hud.close_overlay()
	var launch: Dictionary = state.launch_race_against_rival(corner, car_id, selected_cards, Vector3.ZERO)
	if not _check(launch["ok"], "O mesmo loadout entra na corrida depois da venda."):
		return
	await scene_changed
	var race: Node = current_scene
	var simulation: RaceSimulation = race.get("simulation")
	var turbo_before: int = state.profile.get_card_count("card_turbo")
	_check(simulation.use_card(0, 0)["accepted"], "O Turbo é usado na corrida da campanha.")
	for tick: int in range(60 * 180):
		if simulation.race_finished:
			break
		simulation.step_tick()
	_check(simulation.race_finished, "O duelo chega ao fim pela simulação.")
	race.call("_update_hud")
	var player: RaceSimulation.CompetitorState = simulation.competitors[0]
	var standings_line: String = "%dº %s — %s" % [player.placement, player.display_label, race.call("_format_time", player.finish_time)]
	var summary: Label = race.get("_lbl_result")
	_check(standings_line in summary.text, "Resumo mostra posição e tempo do jogador.")
	_check("Cartas gastas: Turbo (-1)" in summary.text and state.profile.get_card_count("card_turbo") == turbo_before - 1, "Resumo mostra a carta usada e o estoque é debitado.")
	var reward: int = corner.win_reward if player.placement == 1 else corner.participation_reward
	_check("Recompensa: +%d moedas" % reward in summary.text, "Resumo mostra a recompensa correta da corrida.")


func _has_label(node: Node, value: String) -> bool:
	if node is Label and (node as Label).text == value:
		return true
	for child: Node in node.get_children():
		if _has_label(child, value):
			return true
	return false


func _find_button(node: Node, value: String) -> Button:
	if node is Button and (node as Button).text == value:
		return node as Button
	for child: Node in node.get_children():
		var found: Button = _find_button(child, value)
		if found != null:
			return found
	return null


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("[FALHA] " + message)
	return condition
