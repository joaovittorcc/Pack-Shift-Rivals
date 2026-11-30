extends SceneTree

## godot --headless --path . --script res://tests/unit/test_night_content.gd

const TEST_SAVE_PATH: String = SaveService.DEFAULT_SAVE_PATH

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var state: Node = root.get_node("GameState")
	var catalog: ContentCatalog = state.catalog
	var original_user_dir: String = ProjectSettings.globalize_path("user://")
	var test_dir_name: String = "psr-night-content-test-%d" % OS.get_process_id()
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", test_dir_name)
	var test_dir: String = ProjectSettings.globalize_path("user://")
	if test_dir == original_user_dir or test_dir.trim_suffix("/").get_file() != test_dir_name:
		printerr("FALHA: não foi possível isolar o save da suíte.")
		quit(1)
		return
	if DirAccess.make_dir_absolute(test_dir) != OK:
		printerr("FALHA: não foi possível criar a pasta de save da suíte.")
		quit(1)
		return

	print("=== TESTES DA RODADA NOTURNA: X1, X5, X6, X2, X3 ===")
	_test_cars_and_plus(catalog)
	_test_packs(catalog)
	_test_duplicate_sale(state)
	_test_plaza_rotation(state)
	_test_championships(state)
	await _test_city_and_phone(state)

	SaveService.delete_save(TEST_SAVE_PATH)
	DirAccess.remove_absolute(test_dir)
	if _failures == 0:
		print("RESULTADO: TODAS AS 6 VERIFICAÇÕES DA RODADA NOTURNA PASSARAM.")
	else:
		printerr("RESULTADO: %d FALHA(S) DA RODADA NOTURNA." % _failures)
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  [FALHA] %s" % message)


func _test_cars_and_plus(catalog: ContentCatalog) -> void:
	print("- X1: elenco S e equivalência das variantes +")
	var base_s: int = 0
	var plus_classes: Dictionary = {}
	for car: CarData in catalog.cars_list:
		if not car.is_plus:
			if car.car_class == "S":
				base_s += 1
			continue
		plus_classes[car.car_class] = true
		var base: CarData = catalog.get_car(car.id.trim_suffix("_plus"))
		_check(base != null, "Base ausente para %s." % car.id)
		if base == null:
			continue
		_check(car.get_class_label() == base.car_class + "+", "Classe exibida incorreta.")
		_check(car.car_class == base.car_class and car.body_style == base.body_style, "A classe e a silhueta devem ser iguais.")
		_check(car.max_speed == base.max_speed and car.acceleration == base.acceleration and car.handling == base.handling, "Atributos da variante devem ser iguais.")
		_check(car.rarity in ["epico", "lendario"] and car.body_color != base.body_color and car.trim_color != base.trim_color, "Variante deve ter raridade alta e pintura própria.")
	_check(base_s == 4 and plus_classes.size() == 4, "Esperados 4 modelos S e variantes nas quatro classes.")


func _test_packs(catalog: ContentCatalog) -> void:
	print("- X5: composição, chances por item e acesso à classe S")
	_check(PackData.PackKind.CARS == 0 and PackData.PackKind.CARDS == 1 and PackData.PackKind.MIXED == 2, "Os valores existentes do enum devem ser preservados.")
	var mixed: PackData = catalog.get_pack("pack_mixed_basic")
	var trio: PackData = catalog.get_pack("pack_cars_trio")
	_check(mixed != null and trio != null, "Pacotes novos devem estar registrados.")
	if mixed == null or trio == null:
		return
	_check(mixed.price == 130 and trio.price == 240, "Preços iniciais dos pacotes incorretos.")
	_check(mixed.get_rarity_probabilities_text().contains("Miniatura:") and mixed.get_rarity_probabilities_text().contains("Cartas (por unidade):"), "Pacote misto deve informar as chances por tipo de item.")
	for pack: PackData in catalog.packs_list:
		if pack.get_car_count() > 0 and pack.shop_id != "shop_boutique":
			_check(not pack.allowed_classes.is_empty() and not pack.allowed_classes.has("S"), "Classe S só pode sair na Boutique.")
		for rarity: String in pack.rarity_weights:
			if float(pack.rarity_weights[rarity]) > 0:
				var available: bool = not catalog.get_cars_by_rarity_and_classes(rarity, pack.allowed_classes).is_empty() if pack.get_car_count() > 0 else not catalog.get_cards_by_rarity(rarity).is_empty()
				_check(available, "Raridade anunciada sem itens em %s: %s." % [pack.id, rarity])
	for rarity: String in mixed.mixed_card_rarity_weights:
		_check(not catalog.get_cards_by_rarity(rarity).is_empty(), "Raridade de carta do pacote misto sem itens.")

	var prof := PlayerProfile.create_new()
	prof.coins = 1000
	for car: CarData in catalog.cars_list:
		if not prof.has_car(car.id):
			prof.add_car(car.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130
	for pack: PackData in [mixed, trio]:
		var before: int = prof.coins
		var result: Dictionary = PackService.buy_and_open_pack(prof, catalog, pack, rng)
		_check(result["ok"] and result["items"].size() == 3, "Pacote %s deve sortear três itens." % pack.id)
		var rolled_cars: int = 0
		for item: Dictionary in result["items"]:
			if item["kind"] == "car":
				rolled_cars += 1
				_check(not item["is_new"] and pack.allowed_classes.has(item["car_class"]), "Cópia e classe do carro sorteado incorretas.")
		_check(rolled_cars == (1 if pack == mixed else 3), "Composição incorreta para %s." % pack.id)
		_check(prof.coins == before - pack.price, "A duplicata só deve aumentar a contagem da miniatura.")


func _test_duplicate_sale(state: Node) -> void:
	print("- X6: preço, extrato, save, falha de gravação e última unidade")
	var car_id: String = PlayerProfile.INITIAL_CAR_ID
	var balance: int = state.profile.coins
	state.profile.add_car(car_id)
	state.profile.scan_car(car_id)

	var tmp_path: String = ProjectSettings.globalize_path(TEST_SAVE_PATH + ".tmp")
	var blocked: Error = DirAccess.make_dir_absolute(tmp_path)
	_check(blocked == OK, "Não foi possível simular falha de gravação.")
	if blocked == OK:
		_check(not state.sell_duplicate_car(car_id)["ok"], "Venda com erro de save deve retornar falha.")
		_check(state.profile.coins == balance and state.profile.get_car_count(car_id) == 2 and state.profile.transactions.is_empty(), "Falha no save deve desfazer a venda em memória.")
		DirAccess.remove_absolute(tmp_path)

	_check(state.sell_duplicate_car(car_id)["ok"], "Venda da cópia extra deve ser aceita.")
	_check(not state.sell_duplicate_car(car_id)["ok"], "A última unidade deve ser preservada.")
	var loaded: Dictionary = SaveService.load_profile(state.catalog, TEST_SAVE_PATH)
	_check(loaded["ok"], "A venda deve ser persistida.")
	if loaded["ok"]:
		var restored: PlayerProfile = loaded["profile"]
		_check(restored.get_car_count(car_id) == 1 and restored.is_scanned(car_id), "Venda deve preservar o carro e seu scan.")
		_check(restored.coins == balance + 15, "O carro comum deve render 15 moedas.")
		_check(restored.transactions.size() == 1, "Deve haver uma única transação de venda.")
		if restored.transactions.size() == 1:
			var entry: Dictionary = restored.transactions[0]
			_check(str(entry["title"]).begins_with("Venda:") and int(entry["delta"]) == 15 and int(entry["balance_after"]) == restored.coins, "Extrato da venda incorreto.")
	for rarity: String in ["comum", "incomum", "raro", "epico", "lendario"]:
		var quote := CarData.new()
		quote.rarity = rarity
		var expected: Dictionary = {"comum": 15, "incomum": 25, "raro": 45, "epico": 80, "lendario": 150}
		_check(state.get_duplicate_sale_price(quote) == expected[rarity], "Preço incorreto para %s." % rarity)


func _test_plaza_rotation(state: Node) -> void:
	print("- X2: três vagas, doze rivais, histórico e rotação após vitória")
	state.profile = PlayerProfile.create_new()
	var starting: Array[RivalData] = state.get_active_plaza_rivals()
	_check(starting.size() == 3, "Devem existir três vagas ativas na praça.")
	if starting.size() != 3:
		return
	_check(starting[0].id == "rival_port_02", "Marina deve abrir a vaga B.")
	for i: int in range(starting.size()):
		var first: RivalData = starting[i]
		_check(first.max_class == ["B", "A", "S"][i], "Vagas devem ser B, A e S nessa ordem.")
		state.pending_race = {"rival_id": first.id, "race_id": "loss_%d" % i}
		state.complete_pending_race(2, {})
		_check(state.get_active_plaza_rivals()[i].id == first.id and state.profile.get_rival_record(first.id)["losses"] == 1, "Derrota do jogador deve manter o rival e entrar no histórico.")

		var faced: Array[String] = []
		for round_index: int in range(4):
			var active: RivalData = state.get_active_plaza_rivals()[i]
			_check(active.max_class == first.max_class and not faced.has(active.id), "A vaga deve percorrer os quatro rivais da mesma classe.")
			faced.append(active.id)
			state.pending_race = {"rival_id": active.id, "race_id": "win_%d_%d" % [i, round_index]}
			var win: Dictionary = state.complete_pending_race(1, {})
			var next_id: String = state.get_active_plaza_rivals()[i].id
			_check(win["applied"] and next_id != active.id and state.profile.get_rival_record(active.id)["wins"] == 1, "Vitória deve trocar a vaga e entrar no histórico.")
			var replay: Dictionary = state.complete_pending_race(1, {})
			_check(not replay["applied"] and state.get_active_plaza_rivals()[i].id == next_id, "Resultado repetido deve ser idempotente.")

			var loaded: Dictionary = SaveService.load_profile(state.catalog, TEST_SAVE_PATH)
			_check(loaded["ok"], "Rotação da praça deve ser persistida.")
			if loaded["ok"]:
				state.profile = loaded["profile"]
				_check(state.get_active_plaza_rivals()[i].id == next_id and state.profile.get_rival_record(active.id)["wins"] == 1, "Rival e histórico devem sobreviver ao reload.")
			for other: int in range(starting.size()):
				if other != i:
					_check(state.get_active_plaza_rivals()[other].id == starting[other].id, "Vitória não deve trocar outras vagas.")
		_check(state.get_active_plaza_rivals()[i].id == first.id, "Primeiro rival deve voltar só após enfrentar todo o elenco.")
		if i == 0:
			_check(faced.has("rival_tech_03"), "Kaio deve integrar a rotação B.")


func _test_championships(state: Node) -> void:
	print("- X3: campeonatos B/A/S, oponentes e prêmio S")
	var rewards: Dictionary = {"B": 320, "A": 480, "S": 750}
	var championships: Array[RivalData] = state.catalog.get_championships()
	_check(championships.size() == 3, "A praça deve oferecer três campeonatos.")
	for event: RivalData in championships:
		_check(event.win_reward == rewards.get(event.max_class, 0), "Prêmio incorreto para %s." % event.id)
		_check(event.championship_car_ids.size() == 7 and event.championship_bot_names.size() == 7, "Cada campeonato precisa de sete oponentes.")
		for car_id: String in event.championship_car_ids:
			var car: CarData = state.catalog.get_car(car_id)
			_check(car != null and ContentCatalog.is_class_allowed(car.car_class, event.max_class), "Oponente inválido no campeonato %s." % event.id)
	var elite: RivalData = state.catalog.get_rival("championship_plaza_s")
	_check(elite != null and elite.is_championship and elite.max_class == "S", "Copa de Elite precisa estar ativa na classe S.")
	if elite != null:
		state.pending_race = {"rival_id": elite.id, "race_id": "elite_win"}
		var result: Dictionary = state.complete_pending_race(1, {})
		_check(result["applied"] and result["coins_earned"] == 750 and state.profile.trophies.has(elite.id), "Vitória S deve pagar 750 e conceder o troféu.")


func _test_city_and_phone(state: Node) -> void:
	print("- Cidade e celular: vagas nos marcadores, contatos, venda e Copa de Elite")
	state.profile = PlayerProfile.create_new()
	var profile: PlayerProfile = state.profile
	profile.praca_state["B"] = "rival_tech_03"
	profile.record_rival_result("rival_tech_03", false)
	var car_id: String = PlayerProfile.INITIAL_CAR_ID
	profile.add_car(car_id, 2)

	var city_path: String = "res://scenes/city/city_hub_v3.tscn"
	var city_loaded: bool = change_scene_to_file(city_path) == OK
	_check(city_loaded, "Cidade V3 deve carregar.")
	if not city_loaded:
		return
	await scene_changed
	var city: Node = current_scene
	var ui: Node = city.get("_ui")
	var hud: Node = ui.get("hud_overlay")
	var active: Array[RivalData] = state.get_active_plaza_rivals()
	var plaza_v4_loaded: bool = city.get("_plaza_v4") != null
	print("  Praça V4 carregada: ", plaza_v4_loaded)
	var positions: Dictionary = {}
	for point: Dictionary in city.get("_interactables"):
		if point["kind"] == "rival":
			positions[point["rival_id"]] = point["pos"]
	_check(positions.size() == 5 and positions.has("rival_corner_01") and positions.has("rival_cafe_class_c") and not positions.has("rival_port_02"), "Na cidade devem estar Lucas, Bia e os três rivais ativos.")
	for i: int in range(active.size()):
		var marker: String = "RIVAL_PRACA_%d" % (i + 1)
		var expected_pos: Vector3 = city.call("_plaza_v4_marker", marker, Vector3.INF)
		_check(positions.has(active[i].id), "Rival ausente da vaga %s." % marker)
		if plaza_v4_loaded:
			_check(expected_pos != Vector3.INF and positions.get(active[i].id) == expected_pos, "Rival deve ocupar o marcador %s." % marker)

	hud.call("open_phone", "contatos")
	await process_frame
	var phone_content: Node = hud.get("_subpage_content")
	_check(_has_label(phone_content, "Kaio da Praça") and not _has_label(phone_content, "Marina do Porto"), "Contatos deve mostrar o rival ativo da classe B.")
	_check(_has_label(phone_content, "Vitórias 0 · Derrotas 1"), "Contatos deve exibir o histórico do jogador.")
	hud.set("_agenda_tab", "eventos")
	hud.call("open_phone", "agenda")
	await process_frame
	for rival: RivalData in active:
		_check(_has_label(phone_content, rival.display_name), "Agenda não mostrou %s." % rival.display_name)

	hud.call("open_phone", "colecao")
	await process_frame
	var phone_sale: Button = _find_button(phone_content, "Vender 1 cópia")
	_check(phone_sale != null, "Coleção do celular precisa permitir a venda.")
	if phone_sale != null:
		phone_sale.pressed.emit()
		await process_frame
		_check(profile.get_car_count(car_id) == 2, "Venda pelo celular deve baixar o estoque.")

	ui.call("open_album")
	await process_frame
	var modal_content: Node = ui.get("_modal_content")
	var album_sale: Button = _find_button(modal_content, "Vender 1")
	_check(album_sale != null, "Álbum precisa permitir a venda.")
	if album_sale != null:
		album_sale.pressed.emit()
		await process_frame
		_check(profile.get_car_count(car_id) == 1 and _find_button(modal_content, "Vender 1") == null, "O botão deve sumir ao restar uma unidade.")

	ui.call("open_championships")
	await process_frame
	_check(_has_label(modal_content, "Copa de Elite") and _has_label(modal_content, "1º Lugar: +750 moedas"), "Palco da praça precisa exibir a Copa de Elite com prêmio de 750.")
	profile.add_car("car_zenith_flux_plus")
	profile.scan_car("car_zenith_flux_plus")
	ui.call("open_rival_challenge", "championship_plaza_s")
	await process_frame
	var confirm: Button = _find_button(modal_content, "CONFIRMAR E CORRER")
	_check(confirm != null and not confirm.disabled, "O loadout escaneado deve poder entrar na Copa de Elite.")
	if confirm != null and not confirm.disabled:
		confirm.pressed.emit()
		_check(current_scene == null, "Confirmar precisa iniciar a transição para a corrida.")
		if current_scene == null:
			await scene_changed
			var simulation: RaceSimulation = current_scene.get("simulation")
			_check(simulation != null and simulation.competitors.size() == 8, "Copa de Elite deve montar o grid de oito carrinhos.")


func _has_label(container: Node, fragment: String) -> bool:
	for label: Label in container.find_children("*", "Label", true, false):
		if label.text.contains(fragment):
			return true
	return false


func _find_button(container: Node, prefix: String) -> Button:
	for button: Button in container.find_children("*", "Button", true, false):
		if button.text.begins_with(prefix):
			return button
	return null
