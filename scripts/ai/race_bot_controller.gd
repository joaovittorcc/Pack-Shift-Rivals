class_name RaceBotController
extends RefCounted

## Controlador de IA determinístico (Nível 2 — Personalidades + suporte a campeonatos de 8 carros).
## Regras auditáveis, sem aleatoriedade por frame e 100% independente de FPS.

var _last_action_time_by_bot: Dictionary = {}


func reset() -> void:
	_last_action_time_by_bot.clear()


func evaluate_bot(sim: RaceSimulation, bot_index: int) -> void:
	if sim.race_finished or sim.paused or bot_index < 0 or bot_index >= sim.competitors.size():
		return

	var bot: RaceSimulation.CompetitorState = sim.competitors[bot_index]
	if bot.finished or bot.is_player or bot.card_slots.is_empty():
		return

	# Espaçamento calibrado por personalidade + pequeno escalonamento por índice no campeonato de 8 carros
	var base_interval: float = 4.5
	var stagger: float = float((bot_index - 1) % 7) * 0.9 if sim.competitors.size() > 2 else 0.0
	match bot.personality:
		RivalData.BotPersonality.AGGRESSIVE:
			base_interval = 3.4
		RivalData.BotPersonality.DEFENSIVE:
			base_interval = 5.0
		RivalData.BotPersonality.OPPORTUNIST:
			base_interval = 4.2

	var last_time: float = _last_action_time_by_bot.get(bot_index, -99.0)
	if (sim.elapsed_time - last_time) < base_interval:
		return

	var target_index: int = sim.find_best_offensive_target(bot_index)
	if target_index < 0:
		return
	var target: RaceSimulation.CompetitorState = sim.competitors[target_index]
	if target.finished:
		return

	var lap_ratio: float = sim.get_lap_ratio(bot)
	var curvature: float = sim.track.get_curvature_at_ratio(lap_ratio)
	var progress: float = sim.get_total_progress_ratio(bot)
	var distance_gap: float = target.total_distance - bot.total_distance

	var turbo_start_time: float = (2.6 if bot.personality == RivalData.BotPersonality.AGGRESSIVE else 4.0) + stagger
	var missile_start_time: float = (5.0 if bot.personality == RivalData.BotPersonality.AGGRESSIVE else 7.5) + stagger
	var shield_min_progress: float = 0.25 if bot.personality == RivalData.BotPersonality.DEFENSIVE else 0.4

	for slot_idx: int in range(bot.card_slots.size()):
		var slot: RaceSimulation.CardSlotState = bot.card_slots[slot_idx]
		if not sim.can_use_card_slot(bot_index, slot_idx, target_index):
			continue

		var should_use: bool = false
		match slot.card.effect_type:
			CardData.EffectType.RECOVERY:
				if bot.has_debuff():
					should_use = true
			CardData.EffectType.SHIELD:
				if progress >= shield_min_progress and (bot.placement <= 2 or distance_gap <= 6.0) and not bot.has_active_effect_type(CardData.EffectType.SHIELD):
					should_use = true
			CardData.EffectType.FINAL_SURGE:
				if bot.current_lap >= sim.track.total_laps and (bot.placement > 1 or progress >= 0.78):
					should_use = true
			CardData.EffectType.TURBO:
				if sim.elapsed_time >= turbo_start_time and curvature < 0.22 and not bot.has_active_effect_type(CardData.EffectType.TURBO):
					should_use = true
			CardData.EffectType.MISSILE:
				if sim.elapsed_time >= missile_start_time and distance_gap > -7.0 and not target.has_debuff():
					should_use = true
			CardData.EffectType.FREEZE:
				var freeze_thresh: float = 0.42 if bot.personality == RivalData.BotPersonality.OPPORTUNIST else 0.52
				if progress >= freeze_thresh and (distance_gap > -4.0 or target.has_active_effect_type(CardData.EffectType.TURBO)) and not target.has_debuff():
					should_use = true

		if should_use:
			var res: Dictionary = sim.use_card(bot_index, slot_idx, target_index)
			if res.get("accepted", false):
				_last_action_time_by_bot[bot_index] = sim.elapsed_time
				return
