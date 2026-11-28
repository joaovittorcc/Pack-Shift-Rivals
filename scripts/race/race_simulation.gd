class_name RaceSimulation
extends RefCounted

## Motor lógico de corrida automática (M1).
## Independente de nós de cena e de FPS de renderização: avança sempre em passos fixos (FIXED_DT).

const FIXED_DT: float = 1.0 / 60.0

## Parâmetros provisórios [PROPOSTA] para tempos de volta curtos (~16–18s/volta em 240m).
const MIN_BASE_SPEED: float = 9.0
const MAX_BASE_SPEED: float = 18.0
const MIN_ACCEL_RATE: float = 4.0
const MAX_ACCEL_RATE: float = 14.0
const MAX_CURVE_PENALTY: float = 0.42
const HANDLING_MITIGATION: float = 0.65


class CompetitorState extends RefCounted:
	var index: int = 0
	var competitor_id: String = ""
	var car: CarData
	var is_player: bool = false
	var lane_offset: float = 0.0

	var total_distance: float = 0.0
	var current_speed: float = 0.0
	var current_lap: int = 1
	var lap_start_time: float = 0.0
	var lap_times: Array[float] = []

	var finished: bool = false
	var finish_time: float = -1.0
	var finish_tick: int = -1
	var placement: int = 1

	## Multiplicador reservado para cartas de habilidade na próxima etapa do M1.
	var speed_multiplier: float = 1.0


var track: TrackData
var competitors: Array[CompetitorState] = []
var current_tick: int = 0
var elapsed_time: float = 0.0
var race_finished: bool = false
var _time_accumulator: float = 0.0


func setup(p_track: TrackData, p_cars: Array[CarData], p_player_index: int = 0) -> void:
	assert(p_track != null, "TrackData não pode ser nulo.")
	assert(p_cars.size() >= 1, "A corrida precisa de pelo menos 1 carro.")

	track = p_track
	competitors.clear()
	current_tick = 0
	elapsed_time = 0.0
	race_finished = false
	_time_accumulator = 0.0

	var lane_spacing: float = 1.8
	var half_span: float = (float(p_cars.size() - 1) * lane_spacing) * 0.5

	for i: int in range(p_cars.size()):
		var state := CompetitorState.new()
		state.index = i
		state.competitor_id = "player" if i == p_player_index else "rival_%d" % i
		state.car = p_cars[i]
		state.is_player = (i == p_player_index)
		state.lane_offset = (float(i) * lane_spacing) - half_span
		state.placement = i + 1
		competitors.append(state)


## Acumula delta variável da engine e executa apenas ticks fixos determinísticos.
func advance_time(delta: float) -> int:
	if race_finished or delta <= 0.0:
		return 0

	_time_accumulator += delta
	var ticks_executed: int = 0
	while _time_accumulator >= FIXED_DT and not race_finished:
		_time_accumulator -= FIXED_DT
		step_tick()
		ticks_executed += 1
	return ticks_executed


## Executa exatamente um passo lógico fixo (FIXED_DT).
func step_tick() -> void:
	if race_finished:
		return

	current_tick += 1
	var prev_time: float = elapsed_time
	elapsed_time = float(current_tick) * FIXED_DT
	var total_race_distance: float = track.lap_length * float(track.total_laps)

	for state: CompetitorState in competitors:
		if state.finished:
			continue

		var prev_distance: float = state.total_distance
		var lap_ratio: float = get_lap_ratio(state)
		var curvature: float = track.get_curvature_at_ratio(lap_ratio)

		var target_speed: float = _compute_target_speed(state.car, curvature) * state.speed_multiplier
		var accel_rate: float = _compute_accel_rate(state.car)

		if state.current_speed < target_speed:
			state.current_speed = minf(state.current_speed + accel_rate * FIXED_DT, target_speed)
		else:
			# Desaceleração controlada ao entrar em curva.
			state.current_speed = maxf(state.current_speed - (accel_rate * 1.4) * FIXED_DT, target_speed)

		var step_distance: float = state.current_speed * FIXED_DT
		state.total_distance = prev_distance + step_distance

		# Detectar conclusão de voltas (com interpolação exata dentro do tick).
		var prev_laps_completed: int = int(floor(prev_distance / track.lap_length))
		var curr_laps_completed: int = int(floor(state.total_distance / track.lap_length))

		for completed_lap: int in range(prev_laps_completed + 1, curr_laps_completed + 1):
			if completed_lap > track.total_laps:
				break
			var lap_boundary_distance: float = float(completed_lap) * track.lap_length
			var fraction: float = 1.0
			if step_distance > 0.0:
				fraction = clampf((lap_boundary_distance - prev_distance) / step_distance, 0.0, 1.0)
			var cross_time: float = prev_time + (fraction * FIXED_DT)
			state.lap_times.append(cross_time - state.lap_start_time)
			state.lap_start_time = cross_time

			if completed_lap >= track.total_laps:
				state.finished = true
				state.finish_time = cross_time
				state.finish_tick = current_tick
				state.current_lap = track.total_laps
				state.total_distance = total_race_distance
			else:
				state.current_lap = completed_lap + 1

	_update_standings()

	var all_done: bool = true
	for state: CompetitorState in competitors:
		if not state.finished:
			all_done = false
			break
	if all_done:
		race_finished = true


func get_lap_ratio(state: CompetitorState) -> float:
	if track == null or track.lap_length <= 0.0:
		return 0.0
	if state.finished:
		return 0.0
	return fposmod(state.total_distance, track.lap_length) / track.lap_length


func get_total_progress_ratio(state: CompetitorState) -> float:
	if track == null or track.lap_length <= 0.0 or track.total_laps <= 0:
		return 0.0
	var total_dist: float = track.lap_length * float(track.total_laps)
	return clampf(state.total_distance / total_dist, 0.0, 1.0)


func get_standings() -> Array[CompetitorState]:
	var ordered: Array[CompetitorState] = competitors.duplicate()
	ordered.sort_custom(_compare_competitors)
	return ordered


func get_winner() -> CompetitorState:
	if not race_finished or competitors.is_empty():
		return null
	return get_standings()[0]


func _update_standings() -> void:
	var ordered: Array[CompetitorState] = get_standings()
	for rank: int in range(ordered.size()):
		ordered[rank].placement = rank + 1


func _compare_competitors(a: CompetitorState, b: CompetitorState) -> bool:
	# Quem terminou vem antes de quem ainda corre.
	if a.finished != b.finished:
		return a.finished
	# Se ambos terminaram, menor tempo de chegada vence; empate exato desempata por índice.
	if a.finished and b.finished:
		if not is_equal_approx(a.finish_time, b.finish_time):
			return a.finish_time < b.finish_time
		return a.index < b.index
	# Durante a corrida, maior distância percorrida vence; empate exato desempata por índice.
	if not is_equal_approx(a.total_distance, b.total_distance):
		return a.total_distance > b.total_distance
	return a.index < b.index


func _compute_target_speed(car: CarData, curvature: float) -> float:
	var speed_norm: float = clampf(car.max_speed / 100.0, 0.0, 1.0)
	var handling_norm: float = clampf(car.handling / 100.0, 0.0, 1.0)
	var straight_speed: float = lerpf(MIN_BASE_SPEED, MAX_BASE_SPEED, speed_norm)
	var penalty_factor: float = curvature * MAX_CURVE_PENALTY * (1.0 - handling_norm * HANDLING_MITIGATION)
	return straight_speed * (1.0 - penalty_factor)


func _compute_accel_rate(car: CarData) -> float:
	var accel_norm: float = clampf(car.acceleration / 100.0, 0.0, 1.0)
	return lerpf(MIN_ACCEL_RATE, MAX_ACCEL_RATE, accel_norm)
