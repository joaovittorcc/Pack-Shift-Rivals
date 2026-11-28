class_name PackService
extends RefCounted

## Lógica centralizada de compra e abertura de pacotes (M2).
## Resultado é determinado na transação antes de qualquer animação visual.
## Bônus de duplicata (+25 moedas) é [PROPOSTA M2] sujeita a aprovação futura.

const DUPLICATE_CAR_BONUS_COINS: int = 25


static func buy_and_open_pack(
	profile: PlayerProfile,
	catalog: ContentCatalog,
	pack: PackData,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if profile == null or catalog == null or pack == null:
		return {"ok": false, "reason": "Dados inválidos para compra de pacote.", "items": []}

	if not profile.can_afford(pack.price):
		return {
			"ok": false,
			"reason": "Moedas insuficientes (precisa de %d, você tem %d)." % [pack.price, profile.coins],
			"items": [],
		}

	var local_rng: RandomNumberGenerator = rng
	if local_rng == null:
		local_rng = RandomNumberGenerator.new()
		local_rng.randomize()

	profile.spend_coins(pack.price)
	profile.packs_opened += 1

	var rolled_items: Array[Dictionary] = []
	var total_bonus_coins: int = 0

	for _i: int in range(pack.items_count):
		var chosen_rarity: String = _roll_rarity(pack.rarity_weights, local_rng)

		if pack.pack_kind == PackData.PackKind.CARS:
			var pool: Array[CarData] = catalog.get_cars_by_rarity(chosen_rarity)
			if pool.is_empty():
				pool = catalog.cars_list
			var car: CarData = pool[local_rng.randi_range(0, pool.size() - 1)]
			var is_new: bool = profile.add_car(car.id, 1)
			var bonus: int = 0
			if not is_new:
				bonus = DUPLICATE_CAR_BONUS_COINS
				profile.add_coins(bonus)
				total_bonus_coins += bonus
			rolled_items.append({
				"kind": "car",
				"id": car.id,
				"name": car.display_name,
				"rarity": car.rarity,
				"car_class": car.car_class,
				"is_new": is_new,
				"owned_count": profile.get_car_count(car.id),
				"duplicate_bonus": bonus,
				"color": car.body_color,
				"resource": car,
			})
		else:
			var pool: Array[CardData] = catalog.get_cards_by_rarity(chosen_rarity)
			if pool.is_empty():
				pool = catalog.cards_list
			var card: CardData = pool[local_rng.randi_range(0, pool.size() - 1)]
			profile.add_card(card.id, 1)
			rolled_items.append({
				"kind": "card",
				"id": card.id,
				"name": card.display_name,
				"rarity": card.rarity,
				"card_class": card.card_class,
				"description": card.description,
				"new_stock": profile.get_card_count(card.id),
				"color": card.accent_color,
				"resource": card,
			})

	return {
		"ok": true,
		"reason": "",
		"pack": pack,
		"items": rolled_items,
		"bonus_coins": total_bonus_coins,
		"remaining_coins": profile.coins,
	}


static func _roll_rarity(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var keys: Array = weights.keys()
	keys.sort()
	var total_weight: float = 0.0
	for k: Variant in keys:
		total_weight += maxf(float(weights[k]), 0.0)
	if total_weight <= 0.0:
		return "comum"

	var roll: float = rng.randf() * total_weight
	var acc: float = 0.0
	for k: Variant in keys:
		acc += maxf(float(weights[k]), 0.0)
		if roll <= acc:
			return str(k)
	return str(keys[keys.size() - 1])
