class_name RaceBotController
extends RefCounted

## Controlador de IA determinístico (Nível 1) para rivais em corrida (M1).
## Regras auditáveis, sem aleatoriedade por frame e sem dependência de FPS.

## Espaçamento mínimo em segundos entre ações do mesmo bot para leitura clara.
const MIN_DECISION_INTERVAL: float = 4.5

var _last_action_time_by_bot: Dictionary = {}


func reset() -> void:
	_last_action_time_by_bot.clear()


## Avalia se o competidor bot deve ativar alguma carta no tick atual.
func evaluate_bot(sim: RaceSimulation, bot_index: int) -> void:
	if sim.race_finished or bot_index < 0 or bot_index >= sim.competitors.size():
		return

	var bot: RaceSimulation.CompetitorState = sim.competitors[bot_index]
	if bot.finished or bot.is_player or bot.card_slots.is_empty():
		return

	var last_time: float = _last_action_time_by_bot.get(bot_index, -99.0)
	if (sim.elapsed_time - last_time) < MIN_DECISION_INTERVAL:
		return

	var opponent_index: int = sim.find_primary_opponent_index(bot_index)
	if opponent_index < 0:
		return
	var opponent: RaceSimulation.CompetitorState = sim.competitors[opponent_index]
	if opponent.finished:
		return

	var lap_ratio: float = sim.get_lap_ratio(bot)
	var curvature: float = sim.track.get_curvature_at_ratio(lap_ratio)
	var progress: float = sim.get_total_progress_ratio(bot)
	var distance_gap: float = opponent.total_distance - bot.total_distance

	for slot_idx: int in range(bot.card_slots.size()):
		var slot: RaceSimulation.CardSlotState = bot.card_slots[slot_idx]
		if not sim.can_use_card_slot(bot_index, slot_idx):
			continue

		var should_use: bool = false
		match slot.card.effect_type:
			CardData.EffectType.RECOVERY:
				# Prioridade máxima: limpa debuff assim que for atingido por Míssil/Gelo!
				if bot.has_debuff():
					should_use = true
			CardData.EffectType.SHIELD:
				# Ativa Escudo preventivamente quando está liderando ou na reta final.
				if progress >= 0.35 and distance_gap <= 5.0 and not bot.has_active_effect_type(CardData.EffectType.SHIELD):
					should_use = true
			CardData.EffectType.TURBO:
				# Usa Turbo em reta após 4s ou na reta final.
				if sim.elapsed_time >= 4.0 and curvature < 0.2 and not bot.has_active_effect_type(CardData.EffectType.TURBO):
					should_use = true
			CardData.EffectType.MISSILE:
				# Usa Míssil após 7.5s quando o jogador está à frente ou muito próximo.
				if sim.elapsed_time >= 7.5 and distance_gap > -6.0 and not opponent.has_debuff():
					should_use = true
			CardData.EffectType.FREEZE:
				# Guarda Congelamento para a segunda metade da prova quando o rival ameaça escapar.
				if progress >= 0.52 and (distance_gap > -4.0 or opponent.has_active_effect_type(CardData.EffectType.TURBO)) and not opponent.has_debuff():
					should_use = true

		if should_use:
			var res: Dictionary = sim.use_card(bot_index, slot_idx, opponent_index)
			if res.get("accepted", false):
				_last_action_time_by_bot[bot_index] = sim.elapsed_time
				return
