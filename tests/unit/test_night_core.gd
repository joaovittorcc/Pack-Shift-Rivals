extends SceneTree

## Testes do núcleo do turno de 30/11: cartas por classe, classes C/B/A/S e "+", save v2.
## Executar com: godot --headless --path . --script res://tests/unit/test_night_core.gd

const TEST_SAVE_PATH: String = "user://test_night_core_tmp.json"

var _failures: int = 0


func _initialize() -> void:
	print("=== TESTES NÚCLEO: classes e save ===")
	var catalog := ContentCatalog.new()
	catalog.load_all()

	_test_cards_usable_in_class_c(catalog)
	_test_class_ladder_and_plus(catalog)
	_test_save_v1_migration(catalog)
	_test_save_v2_roundtrip(catalog)
	_test_rival_records_and_day(catalog)

	SaveService.delete_save(TEST_SAVE_PATH)
	if _failures == 0:
		print("RESULTADO: TODOS OS TESTES DO NÚCLEO PASSARAM (0 falhas).")
		quit(0)
	else:
		printerr("RESULTADO: %d FALHA(S) ENCONTRADA(S)." % _failures)
		quit(1)


func _assert_true(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  [FALHA] %s" % message)


func _scanned_profile(car_id: String) -> PlayerProfile:
	var prof := PlayerProfile.create_new()
	prof.add_car(car_id)
	prof.scan_car(car_id)
	return prof


func _test_cards_usable_in_class_c(catalog: ContentCatalog) -> void:
	print("- Todas as cartas podem ser equipadas em prova de Classe C...")
	var rival: RivalData = catalog.get_rival("rival_bar_class_c")
	_assert_true(rival != null and rival.max_class == "C", "Desafio de Classe C não encontrado.")
	var prof: PlayerProfile = _scanned_profile("car_breeze_c1")
	for card: CardData in catalog.cards_list:
		var res: Dictionary = prof.validate_race_loadout(catalog, rival, "car_breeze_c1", [card.id])
		_assert_true(res["ok"], "Carta %s recusada em Classe C: %s" % [card.id, str(res["reasons"])])


func _make_car(car_class: String, is_plus: bool) -> CarData:
	var car := CarData.new()
	car.id = "test_%s_%s" % [car_class, str(is_plus)]
	car.car_class = car_class
	car.is_plus = is_plus
	return car


func _test_class_ladder_and_plus(catalog: ContentCatalog) -> void:
	print("- Escada C < B < A < S e marca + sem mudar elegibilidade...")
	var ladder: Array[String] = ["C", "B", "A", "S"]
	for i: int in range(ladder.size()):
		for j: int in range(ladder.size()):
			var expected: bool = i <= j
			_assert_true(ContentCatalog.is_class_allowed(ladder[i], ladder[j]) == expected, "Elegibilidade %s em teto %s errada." % [ladder[i], ladder[j]])
	_assert_true(_make_car("B", false).get_class_label() == "B", "Rótulo B esperado.")
	_assert_true(_make_car("S", true).get_class_label() == "S+", "Rótulo S+ esperado.")
	_assert_true(ContentCatalog.is_class_allowed(_make_car("B", true).car_class, "B"), "B+ deve correr em prova B.")
	_assert_true(not ContentCatalog.is_class_allowed("D", "S"), "Classe desconhecida deve ser recusada.")
	for car: CarData in catalog.cars_list:
		_assert_true(ContentCatalog.CLASS_ORDER.has(car.car_class), "Carro %s com classe inválida." % car.id)


func _test_save_v1_migration(catalog: ContentCatalog) -> void:
	print("- Save antigo (schema 1) carrega sem perda...")
	var old: Dictionary = {
		"schema_version": 1, "coins": 777,
		"owned_cars": {"car_vento_gt": 2, "car_breeze_c1": 1},
		"scanned_cars": {"car_vento_gt": true},
		"card_inventory": {"card_turbo": 5},
		"races_played": 4, "races_won": 3, "championships_won": 1,
		"trophies": ["championship_plaza_b"], "packs_opened": 2,
		"completed_race_ids": ["r1", "r2"],
	}
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(old))
	var prof: PlayerProfile = PlayerProfile.from_dict(parsed, catalog)
	_assert_true(prof.coins == 777 and prof.get_car_count("car_vento_gt") == 2, "Moedas/carros perdidos.")
	_assert_true(prof.is_scanned("car_vento_gt") and prof.get_card_count("card_turbo") == 5, "Scan/cartas perdidos.")
	_assert_true(prof.races_won == 3 and prof.trophies == ["championship_plaza_b"], "Histórico perdido.")
	_assert_true(prof.schema_version == PlayerProfile.SCHEMA_VERSION, "Schema deve ser atualizado.")
	_assert_true(prof.game_day == 1 and prof.tutorial_step == 0, "Padrões de campos novos errados.")
	_assert_true(prof.rival_records.is_empty() and prof.praca_state.is_empty() and prof.mission_state.is_empty(), "Estados novos devem começar vazios.")
	_assert_true(prof.transactions.is_empty() and prof.inbox.is_empty(), "Extrato e mensagens começam vazios.")


func _test_save_v2_roundtrip(catalog: ContentCatalog) -> void:
	print("- Campos novos sobrevivem a salvar e carregar...")
	var prof := PlayerProfile.create_new()
	prof.game_day = 7
	prof.tutorial_step = 3
	prof.record_rival_result("rival_corner_01", true)
	prof.praca_state = {"slots": {"B": "x"}, "defeated": {"B": ["y"]}}
	prof.mission_state = {"day": 7, "missions": [{"id": "m1", "progress": 1}]}
	prof.transactions.append({"title": "Teste", "delta": -90, "balance_after": 60})
	prof.inbox.append({"sender": "Liga", "subject": "Oi", "body": "b", "timestamp": "", "read": false})
	_assert_true(SaveService.save_profile(prof, TEST_SAVE_PATH)["ok"], "Falha ao salvar.")
	var res: Dictionary = SaveService.load_profile(catalog, TEST_SAVE_PATH)
	_assert_true(res["ok"], "Falha ao carregar.")
	var back: PlayerProfile = res["profile"]
	_assert_true(back.game_day == 7 and back.tutorial_step == 3, "Dia/tutorial perdidos.")
	_assert_true(back.get_rival_record("rival_corner_01")["wins"] == 1, "Histórico de rival perdido.")
	_assert_true(str(back.praca_state["slots"]["B"]) == "x", "Estado da praça perdido.")
	_assert_true(int(back.mission_state["day"]) == 7, "Missões perdidas.")
	_assert_true(back.transactions.size() == 1 and int(back.transactions[0]["delta"]) == -90, "Extrato perdido.")
	_assert_true(back.inbox.size() == 1 and back.inbox[0]["read"] == false, "Mensagem perdida.")
	var junk: PlayerProfile = PlayerProfile.from_dict({"game_day": -4, "rival_records": "lixo", "transactions": [1, "a"], "inbox": 5, "praca_state": []}, catalog)
	_assert_true(junk.game_day == 1 and junk.rival_records.is_empty() and junk.transactions.is_empty() and junk.inbox.is_empty() and junk.praca_state.is_empty(), "Dados corrompidos devem cair nos padrões.")


func _test_rival_records_and_day(_catalog: ContentCatalog) -> void:
	print("- Histórico por rival e passagem de dia...")
	var prof := PlayerProfile.create_new()
	_assert_true(prof.get_rival_record("a")["wins"] == 0 and prof.get_rival_record("a")["losses"] == 0, "Registro vazio errado.")
	prof.record_rival_result("a", false)
	prof.record_rival_result("a", true)
	prof.record_rival_result("a", true)
	prof.record_rival_result("", true)
	_assert_true(prof.get_rival_record("a")["wins"] == 2 and prof.get_rival_record("a")["losses"] == 1, "Contagem errada.")
	_assert_true(prof.rival_records.size() == 1, "ID vazio não deve ser registrado.")
	_assert_true(prof.advance_day() == 2 and prof.game_day == 2, "advance_day deve somar 1.")
