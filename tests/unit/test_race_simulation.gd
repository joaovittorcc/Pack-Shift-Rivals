extends SceneTree

## Testes automatizados da RaceSimulation (M1 — corrida base sem cartas).
## Executar com: godot --headless --path . --script res://tests/unit/test_race_simulation.gd

var _failures: int = 0


func _initialize() -> void:
	print("=== TESTES M1: RaceSimulation (corrida base) ===")
	_test_repeatability_across_runs()
	_test_fps_independence()
	_test_exact_tie_resolution()
	_test_handling_matters_in_curves()

	if _failures == 0:
		print("RESULTADO: TODOS OS TESTES PASSARAM (0 falhas).")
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


func _load_default_fixtures() -> Dictionary:
	var track := load("res://data/tracks/track_oval_greybox.tres") as TrackData
	var car_a := load("res://data/cars/car_vento_gt.tres") as CarData
	var car_b := load("res://data/cars/car_apex_rs.tres") as CarData
	return {"track": track, "cars": [car_a, car_b]}


func _run_to_finish(track: TrackData, cars: Array[CarData], frame_dt: float = -1.0) -> RaceSimulation:
	var sim := RaceSimulation.new()
	sim.setup(track, cars, 0)
	var safety_steps: int = 200000
	var steps: int = 0
	while not sim.race_finished and steps < safety_steps:
		if frame_dt <= 0.0:
			sim.step_tick()
		else:
			sim.advance_time(frame_dt)
		steps += 1
	return sim


func _test_repeatability_across_runs() -> void:
	print("- Testando repetibilidade de tempo-base em 10 execuções...")
	var fx: Dictionary = _load_default_fixtures()
	var track: TrackData = fx["track"]
	var cars: Array[CarData] = []
	for c: CarData in fx["cars"]:
		cars.append(c)

	var baseline: RaceSimulation = _run_to_finish(track, cars)
	_assert_true(baseline.race_finished, "Corrida baseline deve terminar.")
	_assert_true(baseline.competitors[0].lap_times.size() == track.total_laps, "Jogador deve registrar todas as voltas.")
	_assert_true(baseline.competitors[1].lap_times.size() == track.total_laps, "Rival deve registrar todas as voltas.")

	for run_idx: int in range(1, 10):
		var sim: RaceSimulation = _run_to_finish(track, cars)
		_assert_true(sim.get_winner().competitor_id == baseline.get_winner().competitor_id, "Execução %d mudou o vencedor." % run_idx)
		for i: int in range(cars.size()):
			_assert_almost_eq(sim.competitors[i].finish_time, baseline.competitors[i].finish_time, 0.000001, "Tempo final divergente na execução %d." % run_idx)
			for lap_i: int in range(track.total_laps):
				_assert_almost_eq(sim.competitors[i].lap_times[lap_i], baseline.competitors[i].lap_times[lap_i], 0.000001, "Tempo da volta %d divergente na execução %d." % [lap_i + 1, run_idx])

	print("  OK | Vencedor base: %s | Jogador: %.3fs | Rival: %.3fs" % [
		baseline.get_winner().car.display_name,
		baseline.competitors[0].finish_time,
		baseline.competitors[1].finish_time,
	])


func _test_fps_independence() -> void:
	print("- Testando independência de FPS (30 FPS vs 60 FPS vs 144 FPS)...")
	var fx: Dictionary = _load_default_fixtures()
	var track: TrackData = fx["track"]
	var cars: Array[CarData] = []
	for c: CarData in fx["cars"]:
		cars.append(c)

	var sim_fixed: RaceSimulation = _run_to_finish(track, cars, -1.0)
	var sim_30fps: RaceSimulation = _run_to_finish(track, cars, 1.0 / 30.0)
	var sim_60fps: RaceSimulation = _run_to_finish(track, cars, 1.0 / 60.0)
	var sim_144fps: RaceSimulation = _run_to_finish(track, cars, 1.0 / 144.0)

	for label: String in ["30fps", "60fps", "144fps"]:
		var candidate: RaceSimulation = sim_30fps if label == "30fps" else (sim_60fps if label == "60fps" else sim_144fps)
		_assert_true(candidate.get_winner().competitor_id == sim_fixed.get_winner().competitor_id, "Vencedor divergiu em %s." % label)
		for i: int in range(cars.size()):
			_assert_almost_eq(candidate.competitors[i].finish_time, sim_fixed.competitors[i].finish_time, 0.000001, "Tempo final divergiu em %s." % label)
	print("  OK | Resultados idênticos em 30, 60 e 144 FPS.")


func _test_exact_tie_resolution() -> void:
	print("- Testando empate exato entre dois carros idênticos...")
	var fx: Dictionary = _load_default_fixtures()
	var track: TrackData = fx["track"]
	var car_clone_1: CarData = (fx["cars"][0] as CarData).duplicate()
	var car_clone_2: CarData = (fx["cars"][0] as CarData).duplicate()
	var sim: RaceSimulation = _run_to_finish(track, [car_clone_1, car_clone_2])

	_assert_true(sim.race_finished, "Corrida empatada deve concluir.")
	_assert_almost_eq(sim.competitors[0].finish_time, sim.competitors[1].finish_time, 0.000001, "Carros idênticos devem empatar no tempo.")
	_assert_true(sim.get_winner().index == 0, "Desempate determinístico deve favorecer índice menor.")
	print("  OK | Empate exato resolvido de forma determinística.")


func _test_handling_matters_in_curves() -> void:
	print("- Testando impacto do atributo handling em pista com curvas...")
	var fx: Dictionary = _load_default_fixtures()
	var track: TrackData = fx["track"]

	var low_handling := CarData.new()
	low_handling.id = "low_h"
	low_handling.display_name = "Low Handling"
	low_handling.max_speed = 75.0
	low_handling.acceleration = 70.0
	low_handling.handling = 20.0

	var high_handling := CarData.new()
	high_handling.id = "high_h"
	high_handling.display_name = "High Handling"
	high_handling.max_speed = 75.0
	high_handling.acceleration = 70.0
	high_handling.handling = 95.0

	var sim: RaceSimulation = _run_to_finish(track, [low_handling, high_handling])
	_assert_true(sim.get_winner().car.id == "high_h", "Carro com maior handling deve vencer em pista com curvas.")
	print("  OK | Handling influenciou o resultado (%.3fs vs %.3fs)." % [
		sim.competitors[1].finish_time,
		sim.competitors[0].finish_time,
	])
