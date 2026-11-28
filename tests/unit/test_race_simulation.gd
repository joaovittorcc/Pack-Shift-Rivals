extends SceneTree

## Testes automatizados da RaceSimulation + Cartas + Bot (M1 completo).
## Executar com: godot --headless --path . --script res://tests/unit/test_race_simulation.gd

var _failures: int = 0


func _initialize() -> void:
	print("=== TESTES M1: RaceSimulation + Cartas + Bot ===")
	_test_repeatability_across_runs()
	_test_fps_independence()
	_test_exact_tie_resolution()
	_test_handling_matters_in_curves()
	_test_turbo_improves_time_and_expires()
	_test_missile_one_use_limit_and_stock_rules()
	_test_zero_stock_card_cannot_fire()
	_test_unused_cards_preserved_in_stock()
	_test_freeze_slows_opponent_temporarily()
	_test_bot_activates_cards_deterministically_across_fps()
	_test_shield_blocks_incoming_missile()
	_test_recovery_requires_and_clears_debuff()
	_test_contrasting_tracks_favor_different_same_class_cars()

	if _failures == 0:
		print("RESULTADO: TODOS OS 13 TESTES PASSARAM (0 falhas).")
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
		printerr("  [FALHA] %s (obtido %.8f, esperado %.8f)" % [message, a, b])


func _load_fixtures() -> Dictionary:
	var track := load("res://data/tracks/track_oval_greybox.tres") as TrackData
	var car_a := load("res://data/cars/car_vento_gt.tres") as CarData
	var car_b := load("res://data/cars/car_apex_rs.tres") as CarData
	var turbo := load("res://data/cards/card_turbo.tres") as CardData
	var missile := load("res://data/cards/card_missile.tres") as CardData
	var freeze := load("res://data/cards/card_freeze.tres") as CardData
	return {
		"track": track,
		"cars": [car_a, car_b],
		"cards": [turbo, missile, freeze],
	}


func _typed_cars(raw: Array) -> Array[CarData]:
	var res: Array[CarData] = []
	for c: CarData in raw:
		res.append(c)
	return res


func _typed_cards(raw: Array) -> Array[CardData]:
	var res: Array[CardData] = []
	for c: CardData in raw:
		res.append(c)
	return res


func _run_to_finish(sim: RaceSimulation, frame_dt: float = -1.0) -> void:
	var safety_steps: int = 200000
	var steps: int = 0
	while not sim.race_finished and steps < safety_steps:
		if frame_dt <= 0.0:
			sim.step_tick()
		else:
			sim.advance_time(frame_dt)
		steps += 1


func _test_repeatability_across_runs() -> void:
	print("- [1/10] Repetibilidade de tempo-base sem cartas em 10 execuções...")
	var fx: Dictionary = _load_fixtures()
	var track: TrackData = fx["track"]
	var cars: Array[CarData] = _typed_cars(fx["cars"])

	var baseline := RaceSimulation.new()
	baseline.setup(track, cars, 0)
	_run_to_finish(baseline)
	_assert_true(baseline.race_finished, "Corrida baseline deve terminar.")

	for run_idx: int in range(1, 10):
		var sim := RaceSimulation.new()
		sim.setup(track, cars, 0)
		_run_to_finish(sim)
		_assert_true(sim.get_winner().competitor_id == baseline.get_winner().competitor_id, "Execução %d mudou o vencedor." % run_idx)
		for i: int in range(cars.size()):
			_assert_almost_eq(sim.competitors[i].finish_time, baseline.competitors[i].finish_time, 0.000001, "Tempo final divergente na execução %d." % run_idx)
	print("  OK | Base: %.3fs vs %.3fs" % [baseline.competitors[0].finish_time, baseline.competitors[1].finish_time])


func _test_fps_independence() -> void:
	print("- [2/10] Independência de FPS sem cartas (30 / 60 / 144 FPS)...")
	var fx: Dictionary = _load_fixtures()
	var track: TrackData = fx["track"]
	var cars: Array[CarData] = _typed_cars(fx["cars"])

	var sim_fixed := RaceSimulation.new()
	sim_fixed.setup(track, cars, 0)
	_run_to_finish(sim_fixed, -1.0)

	for fps: float in [30.0, 60.0, 144.0]:
		var sim := RaceSimulation.new()
		sim.setup(track, cars, 0)
		_run_to_finish(sim, 1.0 / fps)
		for i: int in range(cars.size()):
			_assert_almost_eq(sim.competitors[i].finish_time, sim_fixed.competitors[i].finish_time, 0.000001, "Tempo divergiu em %.0f FPS." % fps)
	print("  OK | 30, 60 e 144 FPS idênticos.")


func _test_exact_tie_resolution() -> void:
	print("- [3/10] Empate exato determinístico...")
	var fx: Dictionary = _load_fixtures()
	var track: TrackData = fx["track"]
	var car_clone_1: CarData = (fx["cars"][0] as CarData).duplicate()
	var car_clone_2: CarData = (fx["cars"][0] as CarData).duplicate()

	var sim := RaceSimulation.new()
	sim.setup(track, [car_clone_1, car_clone_2], 0)
	_run_to_finish(sim)
	_assert_almost_eq(sim.competitors[0].finish_time, sim.competitors[1].finish_time, 0.000001, "Carros idênticos devem empatar.")
	_assert_true(sim.get_winner().index == 0, "Desempate determinístico deve favorecer índice menor.")
	print("  OK")


func _test_handling_matters_in_curves() -> void:
	print("- [4/10] Impacto de handling em pista com curvas...")
	var fx: Dictionary = _load_fixtures()
	var track: TrackData = fx["track"]

	var low_h := CarData.new()
	low_h.id = "low_h"
	low_h.max_speed = 75.0
	low_h.acceleration = 70.0
	low_h.handling = 20.0

	var high_h := CarData.new()
	high_h.id = "high_h"
	high_h.max_speed = 75.0
	high_h.acceleration = 70.0
	high_h.handling = 95.0

	var sim := RaceSimulation.new()
	sim.setup(track, [low_h, high_h], 0)
	_run_to_finish(sim)
	_assert_true(sim.get_winner().car.id == "high_h", "Carro com maior handling deve vencer.")
	print("  OK")


func _test_turbo_improves_time_and_expires() -> void:
	print("- [5/10] Turbo acelera apenas durante sua duração e melhora tempo final...")
	var fx: Dictionary = _load_fixtures()
	var track: TrackData = fx["track"]
	var cars: Array[CarData] = _typed_cars(fx["cars"])
	var cards: Array[CardData] = _typed_cards(fx["cards"])

	var base := RaceSimulation.new()
	base.setup(track, cars, 0)
	_run_to_finish(base)

	var sim := RaceSimulation.new()
	sim.setup(track, cars, 0)
	sim.set_competitor_loadout(0, cards, [5, 3, 2])
	for _t: int in range(120): # 2s
		sim.step_tick()
	var res: Dictionary = sim.use_card(0, 0) # Turbo
	_assert_true(res["accepted"], "Turbo deve ser aceito.")
	_assert_true(sim.competitors[0].speed_multiplier > 1.2, "Multiplicador deve subir durante Turbo.")
	_assert_true(sim.competitors[0].card_slots[0].stock_remaining == 4, "Turbo deve descontar 1 do estoque.")

	# Avança 3.5s (maior que duração 3.0s) e valida expiração
	for _t: int in range(210):
		sim.step_tick()
	_assert_almost_eq(sim.competitors[0].speed_multiplier, 1.0, 0.0001, "Turbo deve expirar e voltar a 1.0.")

	_run_to_finish(sim)
	_assert_true(sim.competitors[0].finish_time < base.competitors[0].finish_time - 0.5, "Turbo deve reduzir tempo final de forma mensurável.")
	print("  OK | Sem Turbo: %.3fs -> Com Turbo: %.3fs" % [base.competitors[0].finish_time, sim.competitors[0].finish_time])


func _test_missile_one_use_limit_and_stock_rules() -> void:
	print("- [6/10] Míssil: 1 uso válido, 2ª tentativa bloqueada sem consumir estoque...")
	var fx: Dictionary = _load_fixtures()
	var track: TrackData = fx["track"]
	var cars: Array[CarData] = _typed_cars(fx["cars"])
	var cards: Array[CardData] = _typed_cards(fx["cards"])

	var sim := RaceSimulation.new()
	sim.setup(track, cars, 0)
	sim.set_competitor_loadout(0, cards, [4, 10, 2])
	for _t: int in range(180):
		sim.step_tick()

	var first: Dictionary = sim.use_card(0, 1) # Míssil (estoque 10 -> 9)
	_assert_true(first["accepted"], "Primeiro míssil deve disparar.")
	_assert_true(sim.competitors[0].card_slots[1].stock_remaining == 9, "Estoque de míssil deve ir de 10 para 9.")
	_assert_true(sim.competitors[1].speed_multiplier < 0.6, "Rival deve sofrer redução de velocidade pelo míssil.")

	# Espera passar cooldown (6s) e tenta disparar o 2º míssil na mesma corrida
	for _t: int in range(360):
		sim.step_tick()
	var second: Dictionary = sim.use_card(0, 1)
	_assert_true(not second["accepted"], "Segundo míssil na mesma corrida DEVE ser recusado.")
	_assert_true(sim.competitors[0].card_slots[1].stock_remaining == 9, "Tentativa recusada NÃO pode descontar estoque.")
	print("  OK | 1º aceito (10->9), 2º recusado (mantido em 9).")


func _test_zero_stock_card_cannot_fire() -> void:
	print("- [7/10] Carta com estoque 0 é recusada sem efeito...")
	var fx: Dictionary = _load_fixtures()
	var sim := RaceSimulation.new()
	sim.setup(fx["track"], _typed_cars(fx["cars"]), 0)
	sim.set_competitor_loadout(0, _typed_cards(fx["cards"]), [0, 0, 0])
	sim.step_tick()

	var res: Dictionary = sim.use_card(0, 1)
	_assert_true(not res["accepted"], "Carta com estoque 0 deve ser recusada.")
	_assert_true(sim.competitors[0].card_slots[1].stock_remaining == 0, "Estoque não pode ficar negativo.")
	_assert_almost_eq(sim.competitors[1].speed_multiplier, 1.0, 0.0001, "Rival não pode sofrer efeito de carta recusada.")
	print("  OK")


func _test_unused_cards_preserved_in_stock() -> void:
	print("- [8/10] Cartas equipadas e não usadas são preservadas ao fim da prova...")
	var fx: Dictionary = _load_fixtures()
	var sim := RaceSimulation.new()
	sim.setup(fx["track"], _typed_cars(fx["cars"]), 0)
	sim.set_competitor_loadout(0, _typed_cards(fx["cards"]), [4, 3, 2])
	for _t: int in range(120):
		sim.step_tick()
	# Usa apenas Turbo; Míssil e Gelo ficam intactos
	var res: Dictionary = sim.use_card(0, 0)
	_assert_true(res["accepted"], "Turbo deve disparar.")
	_run_to_finish(sim)

	_assert_true(sim.competitors[0].card_slots[0].stock_remaining == 3, "Turbo usado deve ficar em 3.")
	_assert_true(sim.competitors[0].card_slots[1].stock_remaining == 3, "Míssil não usado deve permanecer em 3.")
	_assert_true(sim.competitors[0].card_slots[2].stock_remaining == 2, "Gelo não usado deve permanecer em 2.")
	print("  OK")


func _test_freeze_slows_opponent_temporarily() -> void:
	print("- [9/10] Congelamento desacelera rival temporariamente e expira...")
	var fx: Dictionary = _load_fixtures()
	var sim := RaceSimulation.new()
	sim.setup(fx["track"], _typed_cars(fx["cars"]), 0)
	sim.set_competitor_loadout(0, _typed_cards(fx["cards"]), [4, 3, 2])
	for _t: int in range(120):
		sim.step_tick()

	var res: Dictionary = sim.use_card(0, 2) # Gelo
	_assert_true(res["accepted"], "Gelo deve ser aceito.")
	_assert_true(sim.competitors[1].speed_multiplier < 0.35, "Rival congelado deve reduzir velocidade fortemente.")

	for _t: int in range(150): # 2.5s > 2.0s
		sim.step_tick()
	_assert_almost_eq(sim.competitors[1].speed_multiplier, 1.0, 0.0001, "Gelo deve expirar corretamente.")
	print("  OK")


func _test_bot_activates_cards_deterministically_across_fps() -> void:
	print("- [10/10] Bot rival usa cartas durante a corrida e mantém determinismo entre FPS...")
	var fx: Dictionary = _load_fixtures()
	var track: TrackData = fx["track"]
	var cars: Array[CarData] = _typed_cars(fx["cars"])
	var cards: Array[CardData] = _typed_cards(fx["cards"])

	var sim_60 := RaceSimulation.new()
	sim_60.setup(track, cars, 0)
	sim_60.set_competitor_loadout(0, cards, [4, 3, 2])
	sim_60.set_competitor_loadout(1, cards, [2, 1, 1])
	sim_60.set_bot_controller(RaceBotController.new())
	_run_to_finish(sim_60, 1.0 / 60.0)

	var sim_144 := RaceSimulation.new()
	sim_144.setup(track, cars, 0)
	sim_144.set_competitor_loadout(0, cards, [4, 3, 2])
	sim_144.set_competitor_loadout(1, cards, [2, 1, 1])
	sim_144.set_bot_controller(RaceBotController.new())
	_run_to_finish(sim_144, 1.0 / 144.0)

	_assert_true(sim_60.race_finished, "Corrida com bot deve concluir sem travar.")
	var bot_used: Dictionary = sim_60.get_used_cards_summary(1)
	_assert_true(not bot_used.is_empty(), "Bot deve ativar pelo menos uma carta durante a corrida.")
	_assert_true(sim_60.events.size() == sim_144.events.size(), "Quantidade de eventos do bot deve ser idêntica entre 60 e 144 FPS.")
	for i: int in range(cars.size()):
		_assert_almost_eq(sim_60.competitors[i].finish_time, sim_144.competitors[i].finish_time, 0.000001, "Tempo final com bot divergiu entre 60 e 144 FPS.")

	# Confirma que nenhum evento ocorreu após o bot terminar
	var bot_finish_tick: int = sim_60.competitors[1].finish_tick
	for ev: Dictionary in sim_60.events:
		if ev.get("actor_index", -1) == 1:
			_assert_true(ev.get("tick", 0) <= bot_finish_tick, "Bot não pode disparar carta após a chegada.")

	print("  OK | Bot usou: %s | Jogador %.3fs vs Rival %.3fs" % [
		str(bot_used),
		sim_60.competitors[0].finish_time,
		sim_60.competitors[1].finish_time,
	])


func _test_shield_blocks_incoming_missile() -> void:
	print("- [11/13] Escudo bloqueia Míssil recebido, consome Escudo e mantém velocidade...")
	var fx: Dictionary = _load_fixtures()
	var shield := load("res://data/cards/card_shield.tres") as CardData
	var missile := load("res://data/cards/card_missile.tres") as CardData

	var sim := RaceSimulation.new()
	sim.setup(fx["track"], _typed_cars(fx["cars"]), 0)
	sim.set_competitor_loadout(0, [shield], [2])
	sim.set_competitor_loadout(1, [missile], [2])
	for _t: int in range(120):
		sim.step_tick()

	var sh_res: Dictionary = sim.use_card(0, 0)
	_assert_true(sh_res["accepted"], "Escudo deve ativar.")
	_assert_true(sim.competitors[0].has_active_effect_type(CardData.EffectType.SHIELD), "Jogador deve estar com Escudo ativo.")

	var ms_res: Dictionary = sim.use_card(1, 0, 0)
	_assert_true(ms_res["accepted"] and ms_res.get("blocked_by_shield", false), "Míssil deve ser bloqueado pelo Escudo.")
	_assert_true(not sim.competitors[0].has_debuff(), "Jogador protegido NÃO pode levar debuff de Míssil.")
	_assert_true(not sim.competitors[0].has_active_effect_type(CardData.EffectType.SHIELD), "Escudo deve ser consumido após absorver o ataque.")
	_assert_true(sim.competitors[1].card_slots[0].uses_this_race == 1, "Míssil bloqueado ainda consome o uso do atacante.")
	print("  OK")


func _test_recovery_requires_and_clears_debuff() -> void:
	print("- [12/13] Recuperação recusa sem debuff e limpa Gelo/Míssil imediatamente...")
	var fx: Dictionary = _load_fixtures()
	var recovery := load("res://data/cards/card_recovery.tres") as CardData
	var freeze := load("res://data/cards/card_freeze.tres") as CardData

	var sim := RaceSimulation.new()
	sim.setup(fx["track"], _typed_cars(fx["cars"]), 0)
	sim.set_competitor_loadout(0, [recovery], [2])
	sim.set_competitor_loadout(1, [freeze], [2])
	for _t: int in range(120):
		sim.step_tick()

	var invalid: Dictionary = sim.use_card(0, 0)
	_assert_true(not invalid["accepted"], "Recuperação sem debuff deve ser recusada.")
	_assert_true(sim.competitors[0].card_slots[0].stock_remaining == 2, "Recusa não pode descontar estoque.")

	var fr_res: Dictionary = sim.use_card(1, 0, 0)
	_assert_true(fr_res["accepted"] and sim.competitors[0].has_debuff(), "Jogador deve estar congelado.")

	var ok_rec: Dictionary = sim.use_card(0, 0)
	_assert_true(ok_rec["accepted"], "Recuperação sob debuff deve ser aceita.")
	_assert_true(not sim.competitors[0].has_debuff(), "Debuff deve ser limpo imediatamente.")
	_assert_true(sim.competitors[0].speed_multiplier > 1.05, "Recuperação deve conceder breve impulso de retomada.")
	print("  OK")


func _test_contrasting_tracks_favor_different_same_class_cars() -> void:
	print("- [13/13] Pistas contrastantes: Vento GT vence no Porto, Sirocco GT vence na Praça...")
	var port := load("res://data/tracks/track_port_highway.tres") as TrackData
	var tech := load("res://data/tracks/track_plaza_technical.tres") as TrackData
	var vento := load("res://data/cars/car_vento_gt.tres") as CarData # Classe B, vel 78 / curves 66
	var sirocco := load("res://data/cars/car_sirocco_gt.tres") as CarData # Classe B, vel 73 / curves 88

	var sim_port := RaceSimulation.new()
	sim_port.setup(port, [vento, sirocco], 0)
	_run_to_finish(sim_port)

	var sim_tech := RaceSimulation.new()
	sim_tech.setup(tech, [vento, sirocco], 0)
	_run_to_finish(sim_tech)

	_assert_true(sim_port.get_winner().car.id == "car_vento_gt", "Avenida do Porto deve favorecer Vento GT (alta velocidade).")
	_assert_true(sim_tech.get_winner().car.id == "car_sirocco_gt", "Circuito Técnico deve favorecer Sirocco GT (curvas).")
	print("  OK | Porto: %s (%.2fs vs %.2fs) | Praça: %s (%.2fs vs %.2fs)" % [
		sim_port.get_winner().car.display_name, sim_port.competitors[0].finish_time, sim_port.competitors[1].finish_time,
		sim_tech.get_winner().car.display_name, sim_tech.competitors[0].finish_time, sim_tech.competitors[1].finish_time,
	])
