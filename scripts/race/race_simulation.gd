class_name RaceSimulation
extends RefCounted

## Motor lógico de corrida automática 1v1 ou Campeonato com 8 carrinhos + 6 cartas + pausa segura.
## 100% independente de nós de cena e de FPS de renderização (passo fixo FIXED_DT).

const FIXED_DT: float = 1.0 / 60.0

const MIN_BASE_SPEED: float = 9.0
const MAX_BASE_SPEED: float = 18.0
const MIN_ACCEL_RATE: float = 4.0
const MAX_ACCEL_RATE: float = 14.0
const MAX_CURVE_PENALTY: float = 0.42
const HANDLING_MITIGATION: float = 0.65
const MIN_SPEED_MULTIPLIER: float = 0.15
const MAX_SPEED_MULTIPLIER: float = 2.35


class CardSlotState extends RefCounted:
	var card: CardData
	var stock_before_race: int = 0
	var stock_remaining: int = 0
	var uses_this_race: int = 0
	var cooldown_remaining: float = 0.0


class ActiveEffect extends RefCounted:
	var card_id: String = ""
	var card_name: String = ""
	var effect_type: CardData.EffectType = CardData.EffectType.TURBO
	var source_index: int = -1
	var speed_multiplier: float = 1.0
	var remaining_time: float = 0.0
	var accent_color: Color = Color.WHITE


class CompetitorState extends RefCounted:
	var index: int = 0
	var competitor_id: String = ""
	var display_label: String = ""
	var car: CarData
	var is_player: bool = false
	var personality: RivalData.BotPersonality = RivalData.BotPersonality.BALANCED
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

	var speed_multiplier: float = 1.0
	var card_slots: Array[CardSlotState] = []
	var active_effects: Array[ActiveEffect] = []


	func has_active_effect_type(etype: CardData.EffectType) -> bool:
		for eff: ActiveEffect in active_effects:
			if eff.effect_type == etype and eff.remaining_time > 0.0:
				return true
		return false


	func has_debuff() -> bool:
		for eff: ActiveEffect in active_effects:
			if eff.speed_multiplier < 1.0 and eff.remaining_time > 0.0:
				return true
		return false


	func consume_one_shield() -> bool:
		for i: int in range(active_effects.size()):
			if active_effects[i].effect_type == CardData.EffectType.SHIELD and active_effects[i].remaining_time > 0.0:
				active_effects.remove_at(i)
				return true
		return false


	func clear_all_debuffs() -> int:
		var removed: int = 0
		var kept: Array[ActiveEffect] = []
		for eff: ActiveEffect in active_effects:
			if eff.speed_multiplier < 1.0:
				removed += 1
			else:
				kept.append(eff)
		active_effects = kept
		return removed


var track: TrackData
var competitors: Array[CompetitorState] = []
var bot_controller: RaceBotController
var events: Array[Dictionary] = []

var current_tick: int = 0
var elapsed_time: float = 0.0
var race_finished: bool = false
var paused: bool = false
var _time_accumulator: float = 0.0


func setup(p_track: TrackData, p_cars: Array[CarData], p_player_index: int = 0, p_labels: Array[String] = []) -> void:
	assert(p_track != null, "TrackData não pode ser nulo.")
	assert(p_cars.size() >= 1, "A corrida precisa de pelo menos 1 carro.")

	track = p_track
	competitors.clear()
	events.clear()
	bot_controller = null
	current_tick = 0
	elapsed_time = 0.0
	race_finished = false
	paused = false
	_time_accumulator = 0.0

	var usable_width: float = maxf(track.track_width - 2.2, 2.0)
	var count: int = p_cars.size()
	var lane_spacing: float = 1.8 if count <= 2 else (usable_width / float(count - 1))
	var half_span: float = (float(count - 1) * lane_spacing) * 0.5

	for i: int in range(count):
		var state := CompetitorState.new()
		state.index = i
		state.competitor_id = "player" if i == p_player_index else "rival_%d" % i
		state.car = p_cars[i]
		state.is_player = (i == p_player_index)
		if i < p_labels.size() and not p_labels[i].is_empty():
			state.display_label = p_labels[i]
		else:
			state.display_label = p_cars[i].display_name
		state.lane_offset = (float(i) * lane_spacing) - half_span
		state.placement = i + 1
		competitors.append(state)


func set_competitor_personality(competitor_index: int, p_personality: RivalData.BotPersonality) -> void:
	if competitor_index >= 0 and competitor_index < competitors.size():
		competitors[competitor_index].personality = p_personality


func set_competitor_loadout(competitor_index: int, cards: Array[CardData], stocks: Array[int]) -> void:
	if competitor_index < 0 or competitor_index >= competitors.size():
		return
	var state: CompetitorState = competitors[competitor_index]
	state.card_slots.clear()
	for i: int in range(cards.size()):
		if cards[i] == null:
			continue
		var slot := CardSlotState.new()
		slot.card = cards[i]
		var initial_stock: int = maxi(stocks[i], 0) if i < stocks.size() else 0
		slot.stock_before_race = initial_stock
		slot.stock_remaining = initial_stock
		slot.uses_this_race = 0
		slot.cooldown_remaining = 0.0
		state.card_slots.append(slot)


func set_bot_controller(p_bot: RaceBotController) -> void:
	bot_controller = p_bot
	if bot_controller != null:
		bot_controller.reset()


## Alvo ofensivo inteligente: adversário ativo imediatamente à frente (ou líder/vice-líder se você for o 1º).
func find_best_offensive_target(competitor_index: int) -> int:
	if competitor_index < 0 or competitor_index >= competitors.size():
		return -1
	var actor: CompetitorState = competitors[competitor_index]
	var closest_ahead_idx: int = -1
	var closest_ahead_gap: float = INF
	var closest_behind_idx: int = -1
	var closest_behind_gap: float = INF

	for state: CompetitorState in competitors:
		if state.index == competitor_index or state.finished:
			continue
		var gap: float = state.total_distance - actor.total_distance
		if gap >= 0.0:
			if gap < closest_ahead_gap:
				closest_ahead_gap = gap
				closest_ahead_idx = state.index
		else:
			var abs_gap: float = absf(gap)
			if abs_gap < closest_behind_gap:
				closest_behind_gap = abs_gap
				closest_behind_idx = state.index

	return closest_ahead_idx if closest_ahead_idx >= 0 else closest_behind_idx


func find_primary_opponent_index(competitor_index: int) -> int:
	return find_best_offensive_target(competitor_index)


func can_use_card_slot(competitor_index: int, slot_index: int, target_index: int = -1) -> bool:
	return _validate_card_use(competitor_index, slot_index, target_index).get("ok", false)


## Contrato de ativação de carta (Seção 60.3): valida pausa, estoque, limite, cooldown, regra da carta e alvo.
func use_card(competitor_index: int, slot_index: int, target_index: int = -1) -> Dictionary:
	var check: Dictionary = _validate_card_use(competitor_index, slot_index, target_index)
	if not check.get("ok", false):
		return {
			"accepted": false,
			"blocked_by_shield": false,
			"reason": check.get("reason", "Ação inválida."),
			"event": {},
		}

	var actor: CompetitorState = competitors[competitor_index]
	var slot: CardSlotState = actor.card_slots[slot_index]
	var resolved_target_idx: int = check["target_index"]
	var target: CompetitorState = competitors[resolved_target_idx]

	slot.stock_remaining -= 1
	slot.uses_this_race += 1
	slot.cooldown_remaining = slot.card.cooldown_seconds

	var is_offensive: bool = slot.card.target_mode == CardData.TargetMode.OPPONENT
	if is_offensive and target.consume_one_shield():
		_recompute_speed_multiplier(target)
		var blocked_msg: String = "%s bloqueou %s de %s com Escudo!" % [
			target.display_label,
			slot.card.display_name,
			actor.display_label,
		]
		var block_ev: Dictionary = {
			"tick": current_tick,
			"time": elapsed_time,
			"type": "shield_blocked",
			"actor_index": competitor_index,
			"target_index": resolved_target_idx,
			"card_id": slot.card.id,
			"card_name": slot.card.display_name,
			"effect_type": slot.card.effect_type,
			"accent_color": Color(0.32, 0.92, 0.58, 1.0),
			"message": blocked_msg,
		}
		events.append(block_ev)
		return {
			"accepted": true,
			"blocked_by_shield": true,
			"reason": "",
			"event": block_ev,
		}

	if slot.card.effect_type == CardData.EffectType.RECOVERY:
		actor.clear_all_debuffs()

	var effect := ActiveEffect.new()
	effect.card_id = slot.card.id
	effect.card_name = slot.card.display_name
	effect.effect_type = slot.card.effect_type
	effect.source_index = competitor_index
	effect.speed_multiplier = slot.card.speed_multiplier
	effect.remaining_time = slot.card.duration_seconds
	effect.accent_color = slot.card.accent_color
	target.active_effects.append(effect)
	_recompute_speed_multiplier(target)

	var verb: String = "ativou"
	if slot.card.effect_type == CardData.EffectType.MISSILE:
		verb = "disparou Míssil em"
	elif slot.card.effect_type == CardData.EffectType.FREEZE:
		verb = "congelou"
	elif slot.card.effect_type == CardData.EffectType.RECOVERY:
		verb = "limpou penalidades com"

	var msg: String = "%s %s %s!" % [actor.display_label, verb, slot.card.display_name]
	if resolved_target_idx != competitor_index:
		msg = "%s %s %s!" % [actor.display_label, verb, target.display_label]

	var ev: Dictionary = {
		"tick": current_tick,
		"time": elapsed_time,
		"type": "card_used",
		"actor_index": competitor_index,
		"target_index": resolved_target_idx,
		"card_id": slot.card.id,
		"card_name": slot.card.display_name,
		"effect_type": slot.card.effect_type,
		"accent_color": slot.card.accent_color,
		"message": msg,
	}
	events.append(ev)

	return {
		"accepted": true,
		"blocked_by_shield": false,
		"reason": "",
		"event": ev,
	}


func get_used_cards_summary(competitor_index: int) -> Dictionary:
	var summary: Dictionary = {}
	if competitor_index < 0 or competitor_index >= competitors.size():
		return summary
	for slot: CardSlotState in competitors[competitor_index].card_slots:
		if slot.uses_this_race > 0:
			summary[slot.card.id] = slot.uses_this_race
	return summary


func advance_time(delta: float) -> int:
	if paused or race_finished or delta <= 0.0:
		return 0

	_time_accumulator += delta
	var ticks_executed: int = 0
	while _time_accumulator >= FIXED_DT and not race_finished and not paused:
		_time_accumulator -= FIXED_DT
		step_tick()
		ticks_executed += 1
	return ticks_executed


func step_tick() -> void:
	if paused or race_finished:
		return

	current_tick += 1
	var prev_time: float = elapsed_time
	elapsed_time = float(current_tick) * FIXED_DT
	var total_race_distance: float = track.lap_length * float(track.total_laps)

	for state: CompetitorState in competitors:
		for slot: CardSlotState in state.card_slots:
			if slot.cooldown_remaining > 0.0:
				slot.cooldown_remaining = maxf(slot.cooldown_remaining - FIXED_DT, 0.0)
		var remaining_effects: Array[ActiveEffect] = []
		for eff: ActiveEffect in state.active_effects:
			eff.remaining_time -= FIXED_DT
			if eff.remaining_time > 0.0:
				remaining_effects.append(eff)
		state.active_effects = remaining_effects
		_recompute_speed_multiplier(state)

	if bot_controller != null:
		for state: CompetitorState in competitors:
			if not state.is_player and not state.finished:
				bot_controller.evaluate_bot(self, state.index)

	for state: CompetitorState in competitors:
		if state.finished:
			continue

		var prev_distance: float = state.total_distance
		var lap_ratio: float = get_lap_ratio(state)
		var curvature: float = track.get_curvature_at_ratio(lap_ratio)

		var target_speed: float = _compute_target_speed(state.car, curvature) * state.speed_multiplier
		var accel_rate: float = _compute_accel_rate(state.car)

		var speed_change_factor: float = 2.4 if not state.active_effects.is_empty() else 1.0
		if state.current_speed < target_speed:
			state.current_speed = minf(state.current_speed + (accel_rate * speed_change_factor) * FIXED_DT, target_speed)
		else:
			state.current_speed = maxf(state.current_speed - (accel_rate * 1.4 * speed_change_factor) * FIXED_DT, target_speed)

		var step_distance: float = state.current_speed * FIXED_DT
		state.total_distance = prev_distance + step_distance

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
				state.active_effects.clear()
				state.speed_multiplier = 1.0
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


func _validate_card_use(competitor_index: int, slot_index: int, target_index: int) -> Dictionary:
	if paused:
		return {"ok": false, "reason": "Corrida pausada."}
	if race_finished:
		return {"ok": false, "reason": "Corrida já encerrada."}
	if competitor_index < 0 or competitor_index >= competitors.size():
		return {"ok": false, "reason": "Competidor inválido."}

	var actor: CompetitorState = competitors[competitor_index]
	if actor.finished:
		return {"ok": false, "reason": "Competidor já cruzou a linha de chegada."}
	if slot_index < 0 or slot_index >= actor.card_slots.size():
		return {"ok": false, "reason": "Slot de carta inválido."}

	var slot: CardSlotState = actor.card_slots[slot_index]
	if slot.card == null:
		return {"ok": false, "reason": "Slot vazio."}
	if slot.stock_remaining <= 0:
		return {"ok": false, "reason": "%s sem estoque!" % slot.card.display_name}
	if slot.uses_this_race >= slot.card.max_uses_per_race:
		return {"ok": false, "reason": "Limite por corrida atingido (%d/%d)!" % [slot.uses_this_race, slot.card.max_uses_per_race]}
	if slot.cooldown_remaining > 0.0:
		return {"ok": false, "reason": "%s em recarga (%.1fs)." % [slot.card.display_name, slot.cooldown_remaining]}
	if slot.card.effect_type == CardData.EffectType.RECOVERY and not actor.has_debuff():
		return {"ok": false, "reason": "Recuperação exige um efeito negativo ativo."}
	if slot.card.effect_type == CardData.EffectType.FINAL_SURGE and actor.current_lap < track.total_laps:
		return {"ok": false, "reason": "Impulso Final só pode ser ativado na última volta!"}

	var resolved_target: int = competitor_index
	if slot.card.target_mode == CardData.TargetMode.OPPONENT:
		if target_index >= 0 and target_index < competitors.size() and target_index != competitor_index and not competitors[target_index].finished:
			resolved_target = target_index
		else:
			resolved_target = find_best_offensive_target(competitor_index)
		if resolved_target < 0 or competitors[resolved_target].finished:
			return {"ok": false, "reason": "Nenhum alvo válido em pista."}

	return {"ok": true, "reason": "", "target_index": resolved_target}


func _recompute_speed_multiplier(state: CompetitorState) -> void:
	var mult: float = 1.0
	for eff: ActiveEffect in state.active_effects:
		if eff.remaining_time > 0.0:
			mult *= eff.speed_multiplier
	state.speed_multiplier = clampf(mult, MIN_SPEED_MULTIPLIER, MAX_SPEED_MULTIPLIER)


func _update_standings() -> void:
	var ordered: Array[CompetitorState] = get_standings()
	for rank: int in range(ordered.size()):
		ordered[rank].placement = rank + 1


func _compare_competitors(a: CompetitorState, b: CompetitorState) -> bool:
	if a.finished != b.finished:
		return a.finished
	if a.finished and b.finished:
		if not is_equal_approx(a.finish_time, b.finish_time):
			return a.finish_time < b.finish_time
		return a.index < b.index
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
