extends SceneTree

## Testes automatizados M4 + M5: Campeonato 8 carros, alvo seletivo, Impulso Final,
## Pausa segura, 3 Lojas distintas, Troféus e Configurações persistentes.
## Executar com: godot --headless --path . --script res://tests/unit/test_m4_m5_championship_and_polish.gd

const TEST_SETTINGS_PATH: String = "user://test_settings_tmp.json"
const TEST_SAVE_PATH: String = "user://test_trophy_save_tmp.json"

var _failures: int = 0


func _initialize() -> void:
	print("=== TESTES M4 + M5: Campeonato 8 Carros, Alvo, Pausa, 3 Lojas e Config ===")
	var catalog := ContentCatalog.new()
	catalog.load_all()

	_test_eight_car_championship_runs_deterministically(catalog)
	_test_targeted_missile_hits_selected_rival_in_eight_car_race(catalog)
	_test_final_surge_only_allowed_on_last_lap(catalog)
	_test_pause_blocks_ticks_and_card_consumption(catalog)
	_test_three_distinct_shops_and_boutique_rarity_guarantee(catalog)
	_test_trophy_and_settings_persistence(catalog)

	SaveService.delete_save(TEST_SAVE_PATH)
	if FileAccess.file_exists(TEST_SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_PATH))

	if _failures == 0:
		print("RESULTADO: TODOS OS 6 TESTES M4+M5 PASSARAM (0 falhas).")
		quit(0)
	else:
		printerr("RESULTADO: %d FALHA(S) ENCONTRADA(S)." % _failures)
		quit(1)


func _assert_true(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  [FALHA] %s" % message)


func _assert_almost_eq(a: float, b: float, eps: float, message: String) -> void:
	if absf(a - b) > eps:
		_failures += 1
		printerr("  [FALHA] %s (obtido %.6f, esperado %.6f)" % [message, a, b])


func _build_championship_sim(catalog: ContentCatalog) -> RaceSimulation:
	var event: RivalData = catalog.get_rival("championship_plaza_b")
	var track: TrackData = catalog.get_track(event.track_id)
	var cars: Array[CarData] = [catalog.get_car("car_vento_gt")]
	var labels: Array[String] = ["Você"]
	for i: int in range(event.championship_car_ids.size()):
		cars.append(catalog.get_car(event.championship_car_ids[i]))
		labels.append(event.championship_bot_names[i])

	var sim := RaceSimulation.new()
	sim.setup(track, cars, 0, labels)
	var turbo: CardData = catalog.get_card("card_turbo")
	var missile: CardData = catalog.get_card("card_missile")
	var shield: CardData = catalog.get_card("card_shield")
	for idx: int in range(1, cars.size()):
		sim.set_competitor_loadout(idx, [turbo, missile, shield], [2, 1, 1])
		sim.set_competitor_personality(idx, (idx % 4) as RivalData.BotPersonality)
	sim.set_bot_controller(RaceBotController.new())
	return sim


func _test_eight_car_championship_runs_deterministically(catalog: ContentCatalog) -> void:
	print("- [1/6] Campeonato com 8 carros termina sem trava e é determinístico em 60 vs 144 FPS...")
	var sim60: RaceSimulation = _build_championship_sim(catalog)
	var sim144: RaceSimulation = _build_championship_sim(catalog)
	_assert_true(sim60.competitors.size() == 8, "Campeonato deve ter exatamente 8 carros.")

	var steps: int = 0
	while not sim60.race_finished and steps < 50000:
		sim60.advance_time(1.0 / 60.0)
		steps += 1
	steps = 0
	while not sim144.race_finished and steps < 120000:
		sim144.advance_time(1.0 / 144.0)
		steps += 1

	_assert_true(sim60.race_finished and sim144.race_finished, "Ambas as corridas de 8 carros devem terminar.")
	_assert_true(sim60.events.size() == sim144.events.size() and sim60.events.size() > 0, "Bots devem usar cartas de forma idêntica entre 60 e 144 FPS.")

	for i: int in range(8):
		_assert_true(sim60.competitors[i].finished, "Carro %d deve ter finalizado." % i)
		_assert_almost_eq(sim60.competitors[i].finish_time, sim144.competitors[i].finish_time, 0.00001, "Tempo do carro %d divergiu entre 60 e 144 FPS." % i)

	# Nenhum bot pode disparar carta após seu finish_tick
	for ev: Dictionary in sim60.events:
		var actor_idx: int = int(ev.get("actor_index", -1))
		if actor_idx > 0:
			_assert_true(int(ev.get("tick", 0)) <= sim60.competitors[actor_idx].finish_tick, "Bot %d disparou carta após cruzar chegada." % actor_idx)

	print("  OK | 8 carros concluíram | Vencedor: %s (%.2fs) | %d eventos de carta" % [
		sim60.get_winner().display_label,
		sim60.get_winner().finish_time,
		sim60.events.size(),
	])


func _test_targeted_missile_hits_selected_rival_in_eight_car_race(catalog: ContentCatalog) -> void:
	print("- [2/6] Seleção de alvo em corrida de 8 carros atinge exatamente o alvo escolhido...")
	var sim: RaceSimulation = _build_championship_sim(catalog)
	sim.set_bot_controller(null) # Desativa bots para isolar alvo exato
	var missile: CardData = catalog.get_card("card_missile")
	sim.set_competitor_loadout(0, [missile], [3])
	for _t: int in range(120):
		sim.step_tick()

	var res: Dictionary = sim.use_card(0, 0, 5) # Mira especificamente no competidor 5
	_assert_true(res["accepted"], "Míssil no alvo 5 deve ser aceito.")
	_assert_true(sim.competitors[5].has_debuff(), "Competidor 5 deve receber o debuff de Míssil.")
	_assert_true(not sim.competitors[1].has_debuff(), "Competidor 1 NÃO deve ser atingido quando o alvo é 5.")
	print("  OK")


func _test_final_surge_only_allowed_on_last_lap(catalog: ContentCatalog) -> void:
	print("- [3/6] Impulso Final é recusado nas voltas iniciais e aceito na última volta...")
	var track: TrackData = catalog.get_track("track_oval_greybox") # 2 voltas
	var surge: CardData = catalog.get_card("card_final_surge")
	var sim := RaceSimulation.new()
	sim.setup(track, [catalog.get_car("car_vento_gt"), catalog.get_car("car_apex_rs")], 0)
	sim.set_competitor_loadout(0, [surge], [2])
	for _t: int in range(60):
		sim.step_tick()

	var early: Dictionary = sim.use_card(0, 0)
	_assert_true(not early["accepted"], "Impulso Final deve ser bloqueado na volta 1.")
	_assert_true(sim.competitors[0].card_slots[0].stock_remaining == 2, "Recusa na volta 1 não pode gastar estoque.")

	while sim.competitors[0].current_lap < track.total_laps and not sim.race_finished:
		sim.step_tick()

	var late: Dictionary = sim.use_card(0, 0)
	_assert_true(late["accepted"], "Impulso Final deve ativar na última volta.")
	_assert_true(sim.competitors[0].speed_multiplier >= 1.55, "Impulso Final deve dar forte aceleração.")
	print("  OK")


func _test_pause_blocks_ticks_and_card_consumption(catalog: ContentCatalog) -> void:
	print("- [4/6] Pausa congela a corrida e bloqueia consumo de cartas...")
	var track: TrackData = catalog.get_track("track_oval_greybox")
	var turbo: CardData = catalog.get_card("card_turbo")
	var sim := RaceSimulation.new()
	sim.setup(track, [catalog.get_car("car_vento_gt"), catalog.get_car("car_apex_rs")], 0)
	sim.set_competitor_loadout(0, [turbo], [3])
	for _t: int in range(60):
		sim.step_tick()

	var dist_before: float = sim.competitors[0].total_distance
	sim.paused = true
	var ticks: int = sim.advance_time(2.0)
	var card_res: Dictionary = sim.use_card(0, 0)
	_assert_true(ticks == 0, "Nenhum tick deve rodar enquanto pausado.")
	_assert_almost_eq(sim.competitors[0].total_distance, dist_before, 0.00001, "Distância não pode avançar pausado.")
	_assert_true(not card_res["accepted"], "Carta não pode ativar enquanto pausado.")
	_assert_true(sim.competitors[0].card_slots[0].stock_remaining == 3, "Estoque não pode diminuir enquanto pausado.")
	print("  OK")


func _test_three_distinct_shops_and_boutique_rarity_guarantee(catalog: ContentCatalog) -> void:
	print("- [5/6] 3 Lojas têm catálogos distintos e Cofre da Boutique garante Raro+...")
	var s1: Array[PackData] = catalog.get_packs_for_shop("shop_minibox")
	var s2: Array[PackData] = catalog.get_packs_for_shop("shop_garagem")
	var s3: Array[PackData] = catalog.get_packs_for_shop("shop_boutique")
	_assert_true(s1.size() == 3 and s2.size() == 2 and s3.size() == 2, "Cada loja deve ter pacotes próprios.")

	var prof := PlayerProfile.create_new()
	prof.coins = 20000
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var boutique_pack: PackData = s3[0]
	for _i: int in range(30):
		var r: Dictionary = PackService.buy_and_open_pack(prof, catalog, boutique_pack, rng)
		_assert_true(r["ok"], "Compra na Boutique deve funcionar.")
		var rarity: String = str((r["items"][0] as Dictionary)["rarity"])
		_assert_true(rarity in ["raro", "epico", "lendario"], "Cofre da Boutique nunca deve dropar comum/incomum (veio %s)." % rarity)
	print("  OK")


func _test_trophy_and_settings_persistence(catalog: ContentCatalog) -> void:
	print("- [6/6] Persistência de Troféus de Campeonato e Configurações de PC...")
	var prof := PlayerProfile.create_new()
	var out: Dictionary = prof.apply_race_outcome("champ_win_1", true, {}, 320, "championship_plaza_b")
	_assert_true(out["applied"] and out["earned_new_trophy"], "Vitória em campeonato deve conceder troféu.")
	SaveService.save_profile(prof, TEST_SAVE_PATH)
	var loaded: Dictionary = SaveService.load_profile(catalog, TEST_SAVE_PATH)
	_assert_true(loaded["ok"] and (loaded["profile"] as PlayerProfile).trophies.has("championship_plaza_b"), "Troféu deve persistir no save.")

	var st := SettingsService.new()
	st.master_volume = 0.65
	st.music_volume = 0.3
	st.mouse_sensitivity = 1.65
	st.auto_skip_animations = true
	_assert_true(st.save(TEST_SETTINGS_PATH), "SettingsService deve salvar em user://.")

	var st2 := SettingsService.new()
	_assert_true(st2.load_settings(TEST_SETTINGS_PATH), "SettingsService deve carregar do disco.")
	_assert_almost_eq(st2.master_volume, 0.65, 0.001, "master_volume deve persistir.")
	_assert_almost_eq(st2.mouse_sensitivity, 1.65, 0.001, "mouse_sensitivity deve persistir.")
	_assert_true(st2.auto_skip_animations, "auto_skip_animations deve persistir.")
	print("  OK")
