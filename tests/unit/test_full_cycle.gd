extends SceneTree

## Ciclo completo sem interface: novo jogo, scan, compra, corrida com cartas, recompensa, save e recarga.
## Não depende de contagens do catálogo, para continuar válido quando o conteúdo crescer.
## Executar com: godot --headless --path . --script res://tests/unit/test_full_cycle.gd

const SAVE_PATH: String = "user://test_full_cycle_tmp.json"
const MAX_TICKS: int = 60 * 600

var _failures: int = 0


func _initialize() -> void:
	print("=== TESTE DE CICLO COMPLETO ===")
	var catalog := ContentCatalog.new()
	catalog.load_all()
	_test_catalog_integrity(catalog)
	_test_loop(catalog)
	_test_every_challenge_can_be_run(catalog)
	SaveService.delete_save(SAVE_PATH)
	if _failures == 0:
		print("RESULTADO: CICLO COMPLETO PASSOU (0 falhas).")
		quit(0)
	else:
		printerr("RESULTADO: %d FALHA(S) ENCONTRADA(S)." % _failures)
		quit(1)


func _assert_true(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  [FALHA] %s" % message)


func _test_catalog_integrity(catalog: ContentCatalog) -> void:
	print("- Referências do catálogo (rivais, pacotes e classes) são válidas...")
	var path_lists: Array = [ContentCatalog.CAR_PATHS, ContentCatalog.CARD_PATHS, ContentCatalog.TRACK_PATHS, ContentCatalog.PACK_PATHS, ContentCatalog.RIVAL_PATHS]
	var sizes: Array = [catalog.cars_by_id.size(), catalog.cards_by_id.size(), catalog.tracks_by_id.size(), catalog.packs_by_id.size(), catalog.rivals_by_id.size()]
	for i: int in range(path_lists.size()):
		_assert_true((path_lists[i] as Array).size() == int(sizes[i]), "Lista %d: arquivo ausente ou id repetido." % i)
	for car: CarData in catalog.cars_list:
		_assert_true(ContentCatalog.CLASS_ORDER.has(car.car_class), "Classe inválida em %s." % car.id)
	for rival: RivalData in catalog.rivals_list:
		_assert_true(catalog.get_track(rival.track_id) != null, "%s: pista inexistente." % rival.id)
		var car: CarData = catalog.get_car(rival.car_id)
		_assert_true(car != null, "%s: carro inexistente." % rival.id)
		if car != null:
			_assert_true(ContentCatalog.is_class_allowed(car.car_class, rival.max_class), "%s usa carro acima do próprio teto." % rival.id)
		for card_id: String in rival.card_ids:
			_assert_true(catalog.get_card(card_id) != null, "%s: carta %s inexistente." % [rival.id, card_id])
		_assert_true(rival.card_stocks.size() == rival.card_ids.size(), "%s: estoques não batem com as cartas." % rival.id)
		for extra_id: String in rival.championship_car_ids:
			var extra: CarData = catalog.get_car(extra_id)
			_assert_true(extra != null and ContentCatalog.is_class_allowed(extra.car_class, rival.max_class), "%s: carro de campeonato inválido (%s)." % [rival.id, extra_id])
		if rival.is_championship:
			_assert_true(rival.championship_car_ids.size() == 7 and rival.championship_bot_names.size() == 7, "%s: campeonato precisa de 7 adversários." % rival.id)


func _test_loop(catalog: ContentCatalog) -> void:
	print("- Novo jogo, scan, compra, corrida, recompensa, save e recarga...")
	var prof := PlayerProfile.create_new()
	_assert_true(prof.scan_car(PlayerProfile.INITIAL_CAR_ID)["ok"], "Scan inicial falhou.")

	var pack: PackData = catalog.get_pack("pack_cars_basic")
	var coins_before: int = prof.coins
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var bought: Dictionary = PackService.buy_and_open_pack(prof, catalog, pack, rng)
	_assert_true(bought.get("ok", false), "Compra do primeiro pacote falhou.")
	_assert_true(prof.coins <= coins_before - pack.price + int(bought.get("bonus_coins", 0)), "Preço não foi cobrado.")

	var rival: RivalData = catalog.get_rival("rival_corner_01")
	var cards: Array[String] = ["card_turbo", "card_shield"]
	var check: Dictionary = prof.validate_race_loadout(catalog, rival, PlayerProfile.INITIAL_CAR_ID, cards)
	if not check["ok"]:
		# O rival da esquina passa a ser Classe C: usa o carro C inicial.
		_assert_true(prof.scan_car("car_breeze_c1")["ok"], "Scan do carro C inicial falhou.")
		check = prof.validate_race_loadout(catalog, rival, "car_breeze_c1", cards)
	_assert_true(check["ok"], "Jogador novo não consegue entrar no primeiro desafio: %s" % str(check["reasons"]))

	var turbo_before: int = prof.get_card_count("card_turbo")
	var coins_pre_race: int = prof.coins
	var outcome: Dictionary = prof.apply_race_outcome("cycle_race_1", true, {"card_turbo": 1}, rival.win_reward)
	_assert_true(outcome["applied"], "Resultado não aplicado.")
	_assert_true(prof.coins == coins_pre_race + rival.win_reward, "Recompensa errada.")
	_assert_true(prof.get_card_count("card_turbo") == turbo_before - 1, "Carta não consumida.")
	prof.record_rival_result(rival.id, true)
	prof.advance_day()

	_assert_true(SaveService.save_profile(prof, SAVE_PATH)["ok"], "Falha ao salvar.")
	var loaded: Dictionary = SaveService.load_profile(catalog, SAVE_PATH)
	_assert_true(loaded["ok"], "Falha ao carregar.")
	var back: PlayerProfile = loaded["profile"]
	_assert_true(back.coins == prof.coins and back.game_day == 2, "Moedas ou dia mudaram após recarregar.")
	_assert_true(back.owned_cars.size() == prof.owned_cars.size(), "Coleção mudou após recarregar.")
	_assert_true(back.get_rival_record(rival.id)["wins"] == 1, "Histórico sumiu após recarregar.")
	_assert_true(not back.apply_race_outcome("cycle_race_1", true, {}, 500)["applied"], "Recompensa pôde ser repetida.")


func _test_every_challenge_can_be_run(catalog: ContentCatalog) -> void:
	print("- Todos os desafios terminam na simulação...")
	for rival: RivalData in catalog.rivals_list:
		var track: TrackData = catalog.get_track(rival.track_id)
		var cars: Array[CarData] = [catalog.get_car(rival.car_id), catalog.get_car(rival.car_id)]
		for extra_id: String in rival.championship_car_ids:
			cars.append(catalog.get_car(extra_id))
		if track == null or cars.has(null):
			continue
		var sim := RaceSimulation.new()
		sim.setup(track, cars)
		sim.set_bot_controller(RaceBotController.new())
		for index: int in range(1, cars.size()):
			var deck: Array[CardData] = []
			for card_id: String in rival.card_ids:
				deck.append(catalog.get_card(card_id))
			sim.set_competitor_loadout(index, deck, rival.card_stocks)
		var ticks: int = 0
		while not sim.race_finished and ticks < MAX_TICKS:
			sim.step_tick()
			ticks += 1
		_assert_true(sim.race_finished, "%s não terminou." % rival.id)
