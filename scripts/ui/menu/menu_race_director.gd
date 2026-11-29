class_name MenuRaceDirector
extends RefCounted

## Diretor determinístico (60 Hz fixos) da corrida tática de demonstração do Menu Principal.
## 100% isolado de saves, perfil, consumo de cartas e economia.
## Invariantes garantidos:
## - Exatamente dois competidores únicos: RED e BLUE (nunca cria/duplica/remove carros).
## - Progresso longitudinal acumulado `s` estritamente monotônico (nunca diminui ou teleporta).
## - Velocidade `v` sempre estritamente positiva (nunca para abruptamente nem inverte direção).
## - Sequência orgânica por trecho e distância relativa:
##   NORMAL -> FREEZE -> BOOST_PASS -> RECOVER -> RESET_NATURAL -> NORMAL ...

const FIXED_DT: float = 1.0 / 60.0

enum State {
	NORMAL,
	FREEZE,
	BOOST_PASS,
	RECOVER,
	RESET_NATURAL,
}


class DemoCarState:
	var id: String = ""
	var total_distance: float = 0.0
	var prev_distance: float = 0.0
	var velocity: float = 0.0
	var lane_offset: float = 0.0
	var prev_lane_offset: float = 0.0
	var target_lane_offset: float = 0.0
	var is_frozen: bool = false
	var freeze_intensity: float = 0.0
	var is_boosting: bool = false
	var boost_intensity: float = 0.0
	var wheel_spin_rad: float = 0.0

	func get_interpolated_distance(alpha: float) -> float:
		return lerpf(prev_distance, total_distance, clampf(alpha, 0.0, 1.0))

	func get_interpolated_lane(alpha: float) -> float:
		return lerpf(prev_lane_offset, lane_offset, clampf(alpha, 0.0, 1.0))


var track_length: float = 20.0
var base_speed: float = 3.15
var lane_half_width: float = 0.24
var min_pass_clearance: float = 0.28

var red: DemoCarState
var blue: DemoCarState
var state: State = State.NORMAL

var elapsed_time: float = 0.0
var state_timer: float = 0.0
var tick_count: int = 0
var cycle_count: int = 0

# Projétil de gelo (vermelho -> azul)
var ice_bolt_active: bool = false
var ice_bolt_progress: float = 0.0
var ice_bolt_duration: float = 0.36
var thaw_burst_timer: float = 0.0

# Estatísticas de auditoria / testes
var min_velocity_seen: float = 999.0
var max_backward_step: float = 0.0
var cycles_observed: int = 0
var min_overtake_lateral_gap: float = 999.0
var freeze_events_count: int = 0
var boost_events_count: int = 0

var _accumulator: float = 0.0
var _freeze_hit_applied: bool = false
var _overtake_completed_in_cycle: bool = false
var _red_was_behind_in_cycle: bool = true

# Trecho visível da reta frontal (frações normalizadas 0..1 ao longo da pista fechada)
# s_norm = 0.0 é a boca do túnel; 0.14..0.52 é a curva esquerda + reta frontal larga;
# 0.52..0.72 é a curva direita + arco quadriculado; 0.72..1.0 é reta interna + túnel.
var showcase_trigger_start: float = 0.56
var showcase_trigger_end: float = 0.80
var pass_zone_start: float = 0.62
var pass_zone_end: float = 0.96


func setup(p_track_length: float, p_base_speed: float = 3.15, p_lane_half_width: float = 0.24) -> void:
	track_length = maxf(p_track_length, 4.0)
	base_speed = maxf(p_base_speed, 0.5)
	lane_half_width = maxf(p_lane_half_width, 0.12)
	min_pass_clearance = lane_half_width * 1.15

	red = DemoCarState.new()
	red.id = "RED"
	blue = DemoCarState.new()
	blue.id = "BLUE"

	# Inicia com Azul liderando à frente do Vermelho saindo da boca do túnel em direção à reta frontal
	blue.total_distance = track_length * 0.11
	blue.prev_distance = blue.total_distance
	blue.velocity = base_speed
	blue.lane_offset = -lane_half_width * 0.55
	blue.prev_lane_offset = blue.lane_offset
	blue.target_lane_offset = blue.lane_offset

	red.total_distance = track_length * 0.015
	red.prev_distance = red.total_distance
	red.velocity = base_speed
	red.lane_offset = lane_half_width * 0.15
	red.prev_lane_offset = red.lane_offset
	red.target_lane_offset = red.lane_offset

	state = State.NORMAL
	elapsed_time = 0.0
	state_timer = 0.0
	tick_count = 0
	cycle_count = 0
	cycles_observed = 0
	freeze_events_count = 0
	boost_events_count = 0
	ice_bolt_active = false
	ice_bolt_progress = 0.0
	thaw_burst_timer = 0.0
	min_velocity_seen = base_speed
	max_backward_step = 0.0
	min_overtake_lateral_gap = 999.0
	_accumulator = 0.0
	_freeze_hit_applied = false
	_overtake_completed_in_cycle = false
	_red_was_behind_in_cycle = true


func get_competitors() -> Array[DemoCarState]:
	return [red, blue]


func get_interpolation_alpha() -> float:
	return clampf(_accumulator / FIXED_DT, 0.0, 1.0)


func advance_time(delta: float) -> int:
	if red == null or blue == null:
		return 0
	var clamped_dt: float = clampf(delta, 0.0, 0.1)
	_accumulator += clamped_dt
	var steps: int = 0
	while _accumulator >= FIXED_DT:
		_accumulator -= FIXED_DT
		step_tick()
		steps += 1
	return steps


func step_tick() -> void:
	if red == null or blue == null:
		return

	tick_count += 1
	elapsed_time += FIXED_DT
	state_timer += FIXED_DT
	if thaw_burst_timer > 0.0:
		thaw_burst_timer = maxf(0.0, thaw_burst_timer - FIXED_DT)

	red.prev_distance = red.total_distance
	blue.prev_distance = blue.total_distance
	red.prev_lane_offset = red.lane_offset
	blue.prev_lane_offset = blue.lane_offset

	var red_target_speed: float = base_speed
	var blue_target_speed: float = base_speed
	var red_accel: float = base_speed * 2.2
	var blue_accel: float = base_speed * 2.0

	# Distância longitudinal com sinal (positivo = BLUE está à frente de RED)
	var blue_ahead_of_red: float = blue.total_distance - red.total_distance
	var red_ahead_of_blue: float = -blue_ahead_of_red
	var blue_norm: float = fposmod(blue.total_distance, track_length) / track_length
	var red_norm: float = fposmod(red.total_distance, track_length) / track_length
	var desired_lead_gap: float = track_length * 0.115

	match state:
		State.NORMAL:
			red.is_boosting = false
			blue.is_frozen = false
			ice_bolt_active = false

			# Azul lidera confortavelmente na faixa interna; Vermelho acompanha de perto pronto para atacar
			blue.target_lane_offset = -lane_half_width * 0.55
			red.target_lane_offset = lane_half_width * 0.25

			# Regula sutilmente a distância para ambos chegarem juntos na zona de ataque
			if blue_ahead_of_red > desired_lead_gap * 1.25:
				red_target_speed = base_speed * 1.12
				blue_target_speed = base_speed * 0.98
			elif blue_ahead_of_red < desired_lead_gap * 0.72:
				red_target_speed = base_speed * 0.93
				blue_target_speed = base_speed * 1.04
			else:
				red_target_speed = base_speed * 1.02
				blue_target_speed = base_speed * 1.00

			# Gatilho por TRECHO + DISTÂNCIA RELATIVA (nunca apenas relógio)
			var in_trigger_zone: bool = blue_norm >= showcase_trigger_start and blue_norm <= showcase_trigger_end
			var in_strike_range: bool = blue_ahead_of_red >= track_length * 0.055 and blue_ahead_of_red <= track_length * 0.18
			if state_timer >= 1.1 and in_trigger_zone and in_strike_range:
				_enter_state(State.FREEZE)

		State.FREEZE:
			# Vermelho dispara projétil de gelo; ao atingir, Azul congela e desacelera suavemente (ainda para frente!)
			if not _freeze_hit_applied:
				ice_bolt_active = true
				ice_bolt_progress = clampf(state_timer / ice_bolt_duration, 0.0, 1.0)
				if ice_bolt_progress >= 1.0:
					_freeze_hit_applied = true
					ice_bolt_active = false
					blue.is_frozen = true
					freeze_events_count += 1

			blue.target_lane_offset = -lane_half_width * 0.65
			red.target_lane_offset = lane_half_width * 0.68

			if blue.is_frozen:
				blue_target_speed = base_speed * 0.42
				blue_accel = base_speed * 2.8
				red_target_speed = base_speed * 1.04
			else:
				blue_target_speed = base_speed * 0.96
				red_target_speed = base_speed * 1.02

			# Assim que o gelo pega e o carro vermelho se aproxima na reta frontal larga, aciona nitro!
			var ready_to_boost: bool = _freeze_hit_applied and state_timer >= ice_bolt_duration + 0.55
			var good_pass_zone: bool = red_norm >= pass_zone_start and red_norm <= pass_zone_end
			if ready_to_boost and (good_pass_zone or state_timer >= 1.45):
				_enter_state(State.BOOST_PASS)

		State.BOOST_PASS:
			# Vermelho aciona nitro próprio e ultrapassa pela faixa livre sem contato!
			blue.is_frozen = true
			red.is_boosting = true

			blue.target_lane_offset = -lane_half_width * 0.68
			red.target_lane_offset = lane_half_width * 0.72

			blue_target_speed = base_speed * 0.40
			blue_accel = base_speed * 2.0
			red_target_speed = base_speed * 1.56
			red_accel = base_speed * 3.4

			if red_ahead_of_blue > track_length * 0.075:
				_overtake_completed_in_cycle = true

			if (_overtake_completed_in_cycle and state_timer >= 1.45) or state_timer >= 2.8:
				_enter_state(State.RECOVER)

		State.RECOVER:
			# Gelo desaparece com estilhaço, Azul volta a acelerar, Vermelho reduz nitro e retorna à linha
			if blue.is_frozen:
				blue.is_frozen = false
				thaw_burst_timer = 0.55
			red.is_boosting = false

			blue.target_lane_offset = -lane_half_width * 0.35
			# Só retorna à linha após folga longitudinal segura
			if absf(red_ahead_of_blue) > track_length * 0.08:
				red.target_lane_offset = 0.0
			else:
				red.target_lane_offset = lane_half_width * 0.65

			blue_target_speed = base_speed * 1.05
			blue_accel = base_speed * 1.7
			red_target_speed = base_speed * 0.96
			red_accel = base_speed * 2.0

			if state_timer >= 1.45:
				_enter_state(State.RESET_NATURAL)

		State.RESET_NATURAL:
			# Continuação natural de voltas: Azul acelera levemente para recuperar a liderança organicamente
			# com mudança de faixa suave e folga segura (sem teleporte ou corte!)
			blue.is_frozen = false
			red.is_boosting = false

			var longitudinal_sep: float = absf(blue.total_distance - red.total_distance)
			if longitudinal_sep < track_length * 0.11:
				# Abre corredor lateral limpo para o Azul retomar a ponta sem jamais sobrepor o Vermelho
				blue.target_lane_offset = -lane_half_width * 0.72
				red.target_lane_offset = lane_half_width * 0.68
			else:
				blue.target_lane_offset = -lane_half_width * 0.52
				red.target_lane_offset = lane_half_width * 0.22

			if blue_ahead_of_red < desired_lead_gap:
				blue_target_speed = base_speed * 1.24
				red_target_speed = base_speed * 0.90
			else:
				blue_target_speed = base_speed * 1.00
				red_target_speed = base_speed * 0.98

			# Novo ciclo só abre quando Azul já retomou a liderança organicamente com folga estável!
			if blue_ahead_of_red >= desired_lead_gap * 0.96 and state_timer >= 1.6:
				cycle_count += 1
				cycles_observed += 1
				_enter_state(State.NORMAL)

	# Atualiza velocidades com aceleração/frenagem progressivas (nunca negativa nem zero)
	red.velocity = maxf(base_speed * 0.25, move_toward(red.velocity, red_target_speed, red_accel * FIXED_DT))
	blue.velocity = maxf(base_speed * 0.25, move_toward(blue.velocity, blue_target_speed, blue_accel * FIXED_DT))

	min_velocity_seen = minf(min_velocity_seen, minf(red.velocity, blue.velocity))

	# Avança progresso longitudinal estritamente monotônico
	var red_step: float = red.velocity * FIXED_DT
	var blue_step: float = blue.velocity * FIXED_DT
	red.total_distance += red_step
	blue.total_distance += blue_step

	max_backward_step = minf(max_backward_step, minf(red.total_distance - red.prev_distance, blue.total_distance - blue.prev_distance))

	# Interpolação lateral suave (sem zigue-zague brusco)
	var lane_rate: float = 4.6
	red.lane_offset = lerpf(red.lane_offset, red.target_lane_offset, 1.0 - exp(-lane_rate * FIXED_DT))
	blue.lane_offset = lerpf(blue.lane_offset, blue.target_lane_offset, 1.0 - exp(-lane_rate * FIXED_DT))

	# Auditoria de folga lateral no instante da ultrapassagem (quando distâncias longitudinais estão próximas)
	if absf(red.total_distance - blue.total_distance) < track_length * 0.045:
		var lat_gap: float = absf(red.lane_offset - blue.lane_offset)
		min_overtake_lateral_gap = minf(min_overtake_lateral_gap, lat_gap)

	# Intensidades visuais suaves para shaders/partículas/luzes
	blue.freeze_intensity = move_toward(blue.freeze_intensity, 1.0 if blue.is_frozen else 0.0, FIXED_DT * 4.5)
	red.boost_intensity = move_toward(red.boost_intensity, 1.0 if red.is_boosting else 0.0, FIXED_DT * 5.0)

	# Giro acumulado das rodas (w = v / R)
	var wheel_radius: float = 0.14
	red.wheel_spin_rad = wrapf(red.wheel_spin_rad + red_step / wheel_radius, 0.0, TAU)
	blue.wheel_spin_rad = wrapf(blue.wheel_spin_rad + blue_step / wheel_radius, 0.0, TAU)


func _enter_state(next_state: State) -> void:
	state = next_state
	state_timer = 0.0
	if next_state == State.FREEZE:
		_freeze_hit_applied = false
		_overtake_completed_in_cycle = false
		ice_bolt_active = true
		ice_bolt_progress = 0.0
	elif next_state == State.BOOST_PASS:
		boost_events_count += 1
		red.is_boosting = true
	elif next_state == State.NORMAL:
		ice_bolt_active = false
		red.is_boosting = false
		blue.is_frozen = false


func get_state_name() -> String:
	match state:
		State.NORMAL: return "NORMAL"
		State.FREEZE: return "FREEZE"
		State.BOOST_PASS: return "BOOST_PASS"
		State.RECOVER: return "RECOVER"
		State.RESET_NATURAL: return "RESET_NATURAL"
	return "UNKNOWN"
