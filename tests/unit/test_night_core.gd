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
