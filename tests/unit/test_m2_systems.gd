extends SceneTree

## Testes automatizados do Marco M2: Catálogo, Inventário, Scanner, Pacotes, Loadout, Idempotência e Save Offline.
## Executar com: godot --headless --path . --script res://tests/unit/test_m2_systems.gd

const TEST_SAVE_PATH: String = "user://test_m2_save_tmp.json"

var _failures: int = 0


func _initialize() -> void:
	print("=== TESTES M2: Inventário, Pacotes, Scanner, Loadout e Save ===")
	var catalog := ContentCatalog.new()
	catalog.load_all()

	_test_catalog_loaded(catalog)
	_test_scan_required_before_race(catalog)
	_test_pack_purchase_and_insufficient_funds(catalog)
	_test_class_restriction_validation(catalog)
	_test_idempotent_race_outcome_and_card_consumption(catalog)
	_test_save_load_and_backup_recovery(catalog)

	SaveService.delete_save(TEST_SAVE_PATH)

	if _failures == 0:
		print("RESULTADO: TODOS OS 6 TESTES M2 PASSARAM (0 falhas).")
		quit(0)
	else:
		printerr("RESULTADO: %d FALHA(S) ENCONTRADA(S)." % _failures)
		quit(1)


func _assert_true(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  [FALHA] %s" % message)


func _test_catalog_loaded(catalog: ContentCatalog) -> void:
	print("- [1/6] Catálogo carrega 20 carros, 6 cartas, 4 pistas, 7 pacotes e 19 desafios...")
	_assert_true(catalog.cars_list.size() == 20, "Esperado 20 carros, obtido %d." % catalog.cars_list.size())
	_assert_true(catalog.cards_list.size() == 6, "Esperado 6 cartas, obtido %d." % catalog.cards_list.size())
	_assert_true(catalog.tracks_by_id.size() == 4, "Esperado 4 pistas, obtido %d." % catalog.tracks_by_id.size())
	_assert_true(catalog.packs_list.size() == 7, "Esperado 7 pacotes, obtido %d." % catalog.packs_list.size())
	_assert_true(catalog.rivals_list.size() == 19, "Esperado 19 desafios/campeonatos, obtido %d." % catalog.rivals_list.size())
	print("  OK")


func _test_scan_required_before_race(catalog: ContentCatalog) -> void:
	print("- [2/6] Miniatura precisa passar pelo scanner antes de correr...")
	var prof := PlayerProfile.create_new()
	var rival: RivalData = catalog.get_rival("rival_corner_01")

	var before_scan: Dictionary = prof.validate_race_loadout(catalog, rival, PlayerProfile.INITIAL_CAR_ID, ["card_turbo"])
	_assert_true(not before_scan["ok"], "Carro não escaneado não pode entrar na corrida.")

	var scan_res: Dictionary = prof.scan_car(PlayerProfile.INITIAL_CAR_ID)
	_assert_true(scan_res["ok"], "Primeiro scan deve ter sucesso.")
	_assert_true(prof.is_scanned(PlayerProfile.INITIAL_CAR_ID), "Carro deve ficar escaneado permanentemente.")

	var dup_scan: Dictionary = prof.scan_car(PlayerProfile.INITIAL_CAR_ID)
	_assert_true(not dup_scan["ok"], "Scan duplicado do mesmo carro deve ser recusado.")

	var after_scan: Dictionary = prof.validate_race_loadout(catalog, rival, PlayerProfile.INITIAL_CAR_ID, ["card_turbo", "card_missile"])
	_assert_true(after_scan["ok"], "Carro escaneado + cartas válidas deve ser aceito.")
	print("  OK")


func _test_pack_purchase_and_insufficient_funds(catalog: ContentCatalog) -> void:
	print("- [3/6] Compra/abertura de pacotes de miniaturas e cartas + saldo insuficiente...")
	var prof := PlayerProfile.create_new() # 150 moedas
	var car_pack: PackData = catalog.get_pack("pack_cars_basic") # 90
	var card_pack: PackData = catalog.get_pack("pack_cards_basic") # 60

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	var r1: Dictionary = PackService.buy_and_open_pack(prof, catalog, car_pack, rng)
	_assert_true(r1["ok"], "Compra de pacote de miniaturas deve ter sucesso.")
	_assert_true(r1["items"].size() == 1, "Pacote de miniaturas deve retornar 1 item.")
	_assert_true(prof.packs_opened == 1, "Contador de pacotes deve ser 1.")

	var cards_before: int = 0
	for c: CardData in catalog.cards_list:
		cards_before += prof.get_card_count(c.id)
	var r2: Dictionary = PackService.buy_and_open_pack(prof, catalog, card_pack, rng)
	_assert_true(r2["ok"], "Compra de pacote de cartas deve ter sucesso.")
	var cards_after: int = 0
	for c: CardData in catalog.cards_list:
		cards_after += prof.get_card_count(c.id)
	_assert_true(cards_after == cards_before + 3, "Pacote de cartas deve somar exatamente 3 cartas ao estoque.")

	# Zera moedas e verifica recusa limpa
	prof.coins = 10
	var r3: Dictionary = PackService.buy_and_open_pack(prof, catalog, car_pack, rng)
	_assert_true(not r3["ok"], "Compra sem moedas suficientes deve ser recusada.")
	_assert_true(prof.coins == 10, "Saldo não pode mudar em compra recusada.")
	print("  OK")


func _test_class_restriction_validation(catalog: ContentCatalog) -> void:
	print("- [4/6] Regra de classe bloqueia carro acima do teto da prova...")
	var prof := PlayerProfile.create_new()
	var rival: RivalData = catalog.get_rival("rival_corner_01") # max_class = B

	var s_car := CarData.new()
	s_car.id = "car_test_s"
	s_car.display_name = "Test Hyper S"
	s_car.car_class = "S"
	catalog.cars_by_id[s_car.id] = s_car
	prof.add_car(s_car.id, 1)
	prof.scan_car(s_car.id)

	var res: Dictionary = prof.validate_race_loadout(catalog, rival, s_car.id, ["card_turbo"])
	_assert_true(not res["ok"], "Carro Classe S deve ser barrado em prova teto Classe B.")
	catalog.cars_by_id.erase(s_car.id)
	print("  OK")


func _test_idempotent_race_outcome_and_card_consumption(catalog: ContentCatalog) -> void:
	print("- [5/6] Consumo real de cartas usadas + preservação de não usadas + idempotência...")
	var prof := PlayerProfile.create_new() # Turbo 3, Míssil 2, Gelo 2, Coins 150
	var used: Dictionary = {"card_missile": 1}

	var first: Dictionary = prof.apply_race_outcome("race_unique_01", true, used, 120)
	_assert_true(first["applied"], "Primeiro fechamento da corrida deve ser aplicado.")
	_assert_true(prof.coins == 270, "Moedas devem ir de 150 para 270.")
	_assert_true(prof.get_card_count("card_missile") == 1, "Míssil usado deve cair de 2 para 1.")
	_assert_true(prof.get_card_count("card_turbo") == 3, "Turbo não usado deve permanecer em 3.")
	_assert_true(prof.get_card_count("card_freeze") == 2, "Gelo não usado deve permanecer em 2.")

	# Tentar fechar a MESMA corrida novamente não pode pagar nem consumir duas vezes!
	var dup: Dictionary = prof.apply_race_outcome("race_unique_01", true, used, 120)
	_assert_true(not dup["applied"], "Fechamento duplicado do mesmo race_id deve ser ignorado.")
	_assert_true(prof.coins == 270, "Moedas não podem duplicar.")
	_assert_true(prof.get_card_count("card_missile") == 1, "Cartas não podem ser descontadas duas vezes.")
	print("  OK")


func _test_save_load_and_backup_recovery(catalog: ContentCatalog) -> void:
	print("- [6/6] Save/Load offline em user:// + recuperação automática de backup...")
	SaveService.delete_save(TEST_SAVE_PATH)

	var prof := PlayerProfile.create_new()
	prof.coins = 435
	prof.add_car("car_sirocco_gt", 2)
	prof.scan_car("car_sirocco_gt")
	prof.add_card("card_freeze", 5)
	prof.apply_race_outcome("race_saved_99", true, {"card_turbo": 1}, 120)

	# Salva 2 vezes para garantir criação de .bak íntegro
	var s1: Dictionary = SaveService.save_profile(prof, TEST_SAVE_PATH)
	_assert_true(s1["ok"], "Primeira gravação deve ter sucesso.")
	var s2: Dictionary = SaveService.save_profile(prof, TEST_SAVE_PATH)
	_assert_true(s2["ok"], "Segunda gravação (com backup) deve ter sucesso.")

	var loaded: Dictionary = SaveService.load_profile(catalog, TEST_SAVE_PATH)
	_assert_true(loaded["ok"], "Load do arquivo principal deve ter sucesso.")
	var restored: PlayerProfile = loaded["profile"] as PlayerProfile
	_assert_true(restored.coins == 555, "Moedas restauradas devem ser 555 (obtido %d)." % restored.coins)
	_assert_true(restored.get_car_count("car_sirocco_gt") == 2, "Duplicatas de Sirocco GT devem persistir.")
	_assert_true(restored.is_scanned("car_sirocco_gt"), "Estado de scan deve persistir.")
	_assert_true(restored.get_card_count("card_turbo") == 2, "Consumo de Turbo deve persistir.")
	_assert_true(restored.get_card_count("card_freeze") == 7, "Estoque de Gelo deve persistir.")
	_assert_true(restored.completed_race_ids.has("race_saved_99"), "Histórico de race_id deve persistir.")

	# Corrompe o arquivo principal e confirma recuperação pelo .bak
	var corrupt := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	corrupt.store_string("{ json quebrado !!!")
	corrupt.close()

	var recovered: Dictionary = SaveService.load_profile(catalog, TEST_SAVE_PATH)
	_assert_true(recovered["ok"] and recovered["from_backup"], "Save corrompido deve recuperar automaticamente do .bak.")
	_assert_true((recovered["profile"] as PlayerProfile).coins == 555, "Backup recuperado deve preservar moedas.")
	print("  OK | Round-trip e recuperação de backup validados.")
