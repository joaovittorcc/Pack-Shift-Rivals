class_name PlayerProfile
extends RefCounted

## Perfil persistente do jogador: moeda, coleção física, scans, estoque de cartas e histórico.
## Valores iniciais são [PROPOSTA M2] para validação do vertical slice.

const SCHEMA_VERSION: int = 1
const INITIAL_COINS: int = 150
const INITIAL_CAR_ID: String = "car_vento_gt"
const MAX_LOADOUT_CARDS: int = 3

var schema_version: int = SCHEMA_VERSION
var coins: int = INITIAL_COINS

## car_id -> quantidade física possuída (inclui duplicatas).
var owned_cars: Dictionary = {}
## car_id -> true se já foi digitalizado no scanner (permanente).
var scanned_cars: Dictionary = {}
## card_id -> quantidade consumível em estoque.
var card_inventory: Dictionary = {}

var races_played: int = 0
var races_won: int = 0
var championships_won: int = 0
var trophies: Array[String] = []
var packs_opened: int = 0
var completed_race_ids: Array[String] = []


static func create_new() -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.schema_version = SCHEMA_VERSION
	profile.coins = INITIAL_COINS
	profile.owned_cars = {
		INITIAL_CAR_ID: 1,
		"car_breeze_c1": 1,
	}
	profile.scanned_cars = {}
	profile.card_inventory = {
		"card_turbo": 3,
		"card_missile": 2,
		"card_freeze": 2,
		"card_shield": 2,
		"card_recovery": 2,
		"card_final_surge": 1,
	}
	profile.races_played = 0
	profile.races_won = 0
	profile.championships_won = 0
	profile.trophies = []
	profile.packs_opened = 0
	profile.completed_race_ids = []
	return profile


# --- Contratos de Inventário (Seção 60.1) ---

func has_car(car_id: String) -> bool:
	return int(owned_cars.get(car_id, 0)) > 0


func get_car_count(car_id: String) -> int:
	return int(owned_cars.get(car_id, 0))


func is_scanned(car_id: String) -> bool:
	return bool(scanned_cars.get(car_id, false)) and has_car(car_id)


func add_car(car_id: String, amount: int = 1) -> bool:
	if car_id.is_empty() or amount <= 0:
		return false
	var was_new: bool = not has_car(car_id)
	owned_cars[car_id] = get_car_count(car_id) + amount
	return was_new


func scan_car(car_id: String) -> Dictionary:
	if not has_car(car_id):
		return {"ok": false, "reason": "Você não possui esta miniatura."}
	if is_scanned(car_id):
		return {"ok": false, "reason": "Esta miniatura já foi escaneada."}
	scanned_cars[car_id] = true
	return {"ok": true, "reason": ""}


func get_unscanned_car_ids() -> Array[String]:
	var result: Array[String] = []
	for car_id: Variant in owned_cars.keys():
		var cid: String = str(car_id)
		if has_car(cid) and not is_scanned(cid):
			result.append(cid)
	result.sort()
	return result


func get_scanned_car_ids() -> Array[String]:
	var result: Array[String] = []
	for car_id: Variant in scanned_cars.keys():
		var cid: String = str(car_id)
		if is_scanned(cid):
			result.append(cid)
	result.sort()
	return result


func get_card_count(card_id: String) -> int:
	return int(card_inventory.get(card_id, 0))


func add_card(card_id: String, amount: int = 1) -> void:
	if card_id.is_empty() or amount <= 0:
		return
	card_inventory[card_id] = get_card_count(card_id) + amount


func can_spend_card(card_id: String, amount: int = 1) -> bool:
	return amount > 0 and get_card_count(card_id) >= amount


func spend_card(card_id: String, amount: int = 1) -> Dictionary:
	if not can_spend_card(card_id, amount):
		return {"ok": false, "reason": "Estoque insuficiente para %s." % card_id}
	card_inventory[card_id] = get_card_count(card_id) - amount
	return {"ok": true, "remaining": get_card_count(card_id)}


func can_afford(price: int) -> bool:
	return price >= 0 and coins >= price


func spend_coins(amount: int) -> bool:
	if not can_afford(amount):
		return false
	coins -= amount
	return true


func add_coins(amount: int) -> void:
	if amount > 0:
		coins += amount


# --- Validação Pré-Corrida (Seção 60.2) ---

func validate_race_loadout(catalog: ContentCatalog, rival: RivalData, car_id: String, card_ids: Array[String]) -> Dictionary:
	var reasons: Array[String] = []

	if rival == null:
		reasons.append("Desafio inválido.")
		return {"ok": false, "reasons": reasons}

	var car: CarData = catalog.get_car(car_id)
	if car == null:
		reasons.append("Selecione um carrinho válido.")
	else:
		if not has_car(car_id):
			reasons.append("Você não possui o carrinho %s." % car.display_name)
		elif not is_scanned(car_id):
			reasons.append("%s precisa passar pelo scanner em casa antes de correr." % car.display_name)
		if not ContentCatalog.is_class_allowed(car.car_class, rival.max_class):
			reasons.append("%s (Classe %s) excede o teto da prova (Classe %s)." % [car.display_name, car.car_class, rival.max_class])

	if card_ids.size() > MAX_LOADOUT_CARDS:
		reasons.append("Máximo de %d cartas por corrida." % MAX_LOADOUT_CARDS)

	var seen_cards: Dictionary = {}
	for cid: String in card_ids:
		if cid.is_empty():
			continue
		if seen_cards.has(cid):
			reasons.append("Não é permitido equipar cartas repetidas nos 3 slots.")
			continue
		seen_cards[cid] = true

		var card: CardData = catalog.get_card(cid)
		if card == null:
			reasons.append("Carta desconhecida: %s." % cid)
			continue
		if get_card_count(cid) <= 0:
			reasons.append("Sem estoque para a carta %s." % card.display_name)
		if not ContentCatalog.is_class_allowed(card.card_class, rival.max_class):
			reasons.append("Carta %s (Classe %s) excede o teto Classe %s." % [card.display_name, card.card_class, rival.max_class])

	return {
		"ok": reasons.is_empty(),
		"reasons": reasons,
	}


# --- Transação Idempotente de Resultado de Corrida (Seção 21.5 / 60.4) ---

func apply_race_outcome(race_id: String, player_won: bool, used_cards: Dictionary, reward_coins: int, trophy_id: String = "") -> Dictionary:
	if race_id.is_empty():
		return {"applied": false, "reason": "race_id vazio."}
	if completed_race_ids.has(race_id):
		return {"applied": false, "reason": "Resultado desta corrida já foi contabilizado."}

	completed_race_ids.append(race_id)
	if completed_race_ids.size() > 200:
		completed_race_ids.pop_front()

	var spent_log: Dictionary = {}
	for card_id: Variant in used_cards.keys():
		var cid: String = str(card_id)
		var count: int = int(used_cards[card_id])
		if count > 0:
			var actual: int = mini(count, get_card_count(cid))
			if actual > 0:
				spend_card(cid, actual)
				spent_log[cid] = actual

	races_played += 1
	var earned_new_trophy: bool = false
	if player_won:
		races_won += 1
		if not trophy_id.is_empty():
			championships_won += 1
			if not trophies.has(trophy_id):
				trophies.append(trophy_id)
				earned_new_trophy = true
	add_coins(reward_coins)

	return {
		"applied": true,
		"coins_earned": reward_coins,
		"spent_cards": spent_log,
		"earned_new_trophy": earned_new_trophy,
	}


# --- Serialização ---

func to_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"coins": coins,
		"owned_cars": owned_cars.duplicate(),
		"scanned_cars": scanned_cars.duplicate(),
		"card_inventory": card_inventory.duplicate(),
		"races_played": races_played,
		"races_won": races_won,
		"championships_won": championships_won,
		"trophies": trophies.duplicate(),
		"packs_opened": packs_opened,
		"completed_race_ids": completed_race_ids.duplicate(),
	}


static func from_dict(data: Dictionary, catalog: ContentCatalog) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.schema_version = int(data.get("schema_version", SCHEMA_VERSION))
	profile.coins = maxi(int(data.get("coins", INITIAL_COINS)), 0)

	profile.owned_cars = {}
	var raw_cars: Variant = data.get("owned_cars", {})
	if raw_cars is Dictionary:
		for k: Variant in (raw_cars as Dictionary).keys():
			var cid: String = str(k)
			var qty: int = maxi(int((raw_cars as Dictionary)[k]), 0)
			if qty > 0 and (catalog == null or catalog.get_car(cid) != null):
				profile.owned_cars[cid] = qty

	profile.scanned_cars = {}
	var raw_scanned: Variant = data.get("scanned_cars", {})
	if raw_scanned is Dictionary:
		for k: Variant in (raw_scanned as Dictionary).keys():
			var cid: String = str(k)
			if bool((raw_scanned as Dictionary)[k]) and profile.has_car(cid):
				profile.scanned_cars[cid] = true

	profile.card_inventory = {}
	var raw_cards: Variant = data.get("card_inventory", {})
	if raw_cards is Dictionary:
		for k: Variant in (raw_cards as Dictionary).keys():
			var card_id: String = str(k)
			var qty: int = maxi(int((raw_cards as Dictionary)[k]), 0)
			if catalog == null or catalog.get_card(card_id) != null:
				profile.card_inventory[card_id] = qty

	profile.races_played = maxi(int(data.get("races_played", 0)), 0)
	profile.races_won = maxi(int(data.get("races_won", 0)), 0)
	profile.championships_won = maxi(int(data.get("championships_won", 0)), 0)
	profile.trophies = []
	var raw_trophies: Variant = data.get("trophies", [])
	if raw_trophies is Array:
		for t: Variant in (raw_trophies as Array):
			profile.trophies.append(str(t))
	profile.packs_opened = maxi(int(data.get("packs_opened", 0)), 0)

	profile.completed_race_ids = []
	var raw_ids: Variant = data.get("completed_race_ids", [])
	if raw_ids is Array:
		for item: Variant in (raw_ids as Array):
			profile.completed_race_ids.append(str(item))

	# Garante que nunca fica sem nenhum carro se o arquivo veio vazio/corrompido
	if profile.owned_cars.is_empty():
		profile.owned_cars[INITIAL_CAR_ID] = 1

	return profile
