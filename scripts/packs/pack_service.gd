class_name PackService
extends RefCounted

## Lógica centralizada de compra e abertura de pacotes nas 3 lojas da cidade.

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

	var car_count: int = pack.get_car_count()
	var allowed_cars: Array[CarData] = catalog.get_cars_by_classes(pack.allowed_classes)
	if (car_count > 0 and allowed_cars.is_empty()) or (pack.items_count > car_count and catalog.cards_list.is_empty()):
		return {"ok": false, "reason": "Pacote sem itens disponíveis.", "items": []}

	var local_rng: RandomNumberGenerator = rng
	if local_rng == null:
		local_rng = RandomNumberGenerator.new()
		local_rng.randomize()

	profile.spend_coins(pack.price)
	profile.packs_opened += 1

	var rolled_items: Array[Dictionary] = []

	for i: int in range(pack.items_count):
		var rolls_car: bool = i < car_count
		var weights: Dictionary = pack.rarity_weights
		if not rolls_car and pack.pack_kind == PackData.PackKind.MIXED:
			weights = pack.mixed_card_rarity_weights
		var chosen_rarity: String = _roll_rarity(weights, local_rng)

		if rolls_car:
			var pool: Array[CarData] = catalog.get_cars_by_rarity_and_classes(chosen_rarity, pack.allowed_classes)
			if pool.is_empty():
				pool = allowed_cars
			var car: CarData = pool[local_rng.randi_range(0, pool.size() - 1)]
			var is_new: bool = profile.add_car(car.id, 1)
			rolled_items.append({
				"kind": "car",
				"id": car.id,
				"name": car.display_name,
				"rarity": car.rarity,
				"car_class": car.car_class,
				"is_new": is_new,
				"owned_count": profile.get_car_count(car.id),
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
		if roll < acc:
			return str(k)
	return str(keys[keys.size() - 1])
