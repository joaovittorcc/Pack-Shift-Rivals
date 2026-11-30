extends Node

## Autoload central (GameState): catálogo, perfil, configurações, save e transições (M2–M5).

const SCENE_MAIN_MENU: String = "res://scenes/ui/main_menu.tscn"
const SCENE_CITY_HUB: String = "res://scenes/city/city_hub_v3.tscn"
const SCENE_RACE: String = "res://scenes/race/race_greybox.tscn"

const PlazaRoster = preload("res://scripts/progression/plaza_roster_service.gd")

const DUPLICATE_SALE_PRICES: Dictionary = {
	"comum": 15,
	"incomum": 25,
	"raro": 45,
	"epico": 80,
	"lendario": 150,
}

var catalog: ContentCatalog
var profile: PlayerProfile
var settings: SettingsService
var pending_race: Dictionary = {}
var last_race_report: Dictionary = {}
## Extrato e mensagens ficam no perfil (persistidos no save); estes nomes são atalhos.
var session_transactions: Array[Dictionary]:
	get:
		return profile.transactions if profile != null else ([] as Array[Dictionary])
var inbox_messages: Array[Dictionary]:
	get:
		return profile.inbox if profile != null else ([] as Array[Dictionary])

var saved_city_player_pos: Vector3 = Vector3(-79.5, 0.36, 68.5)
var has_saved_city_pos: bool = false


func _ready() -> void:
	catalog = ContentCatalog.new()
	catalog.load_all()
	profile = PlayerProfile.create_new()
	settings = SettingsService.new()
	settings.load_settings()
	settings.apply_display_mode()
	if AudioManager != null:
		AudioManager.apply_settings(settings)


func save_settings() -> void:
	if settings == null:
		return
	settings.save()
	settings.apply_display_mode()
	if AudioManager != null:
		AudioManager.apply_settings(settings)


func has_saved_game() -> bool:
	return SaveService.has_save()


func has_valid_saved_game() -> bool:
	if not SaveService.has_save():
		return false
	var res: Dictionary = SaveService.load_profile(catalog)
	return bool(res.get("ok", false)) and res.get("profile", null) != null


func prepare_new_game_state() -> void:
	SaveService.delete_save()
	profile = PlayerProfile.create_new()
	pending_race.clear()
	last_race_report.clear()
	has_saved_city_pos = false
	save_now()


func prepare_continue_state() -> bool:
	var res: Dictionary = SaveService.load_profile(catalog)
	if res.get("ok", false):
		profile = res["profile"] as PlayerProfile
		pending_race.clear()
		last_race_report.clear()
		return true
	return false


func start_new_game() -> void:
	prepare_new_game_state()
	go_to_city()


func continue_game() -> bool:
	if prepare_continue_state():
		go_to_city()
		return true
	return false


func save_now() -> Dictionary:
	return SaveService.save_profile(profile)


func buy_and_open_pack(pack_id: String) -> Dictionary:
	var pack: PackData = catalog.get_pack(pack_id)
	var result: Dictionary = PackService.buy_and_open_pack(profile, catalog, pack)
	if result.get("ok", false):
		if pack != null:
			_record_transaction("Compra: %s" % pack.display_name, -pack.price)
		save_now()
	return result


func get_duplicate_sale_price(car: CarData) -> int:
	return int(DUPLICATE_SALE_PRICES.get(car.rarity, 0)) if car != null else 0


func sell_duplicate_car(car_id: String) -> Dictionary:
	var car: CarData = catalog.get_car(car_id)
	var price: int = get_duplicate_sale_price(car)
	var count: int = profile.get_car_count(car_id)
	if price <= 0 or count <= 1:
		return {"ok": false, "reason": "É preciso ter uma cópia extra para vender."}

	var previous_balance: int = profile.coins
	var previous_transactions: Array[Dictionary] = profile.transactions.duplicate()
	profile.owned_cars[car_id] = count - 1
	profile.add_coins(price)
	_record_transaction("Venda: %s (Classe %s)" % [car.display_name, car.get_class_label()], price)
	var saved: Dictionary = save_now()
	if not saved.get("ok", false):
		profile.owned_cars[car_id] = count
		profile.coins = previous_balance
		profile.transactions.assign(previous_transactions)
		return saved
	return {"ok": true, "coins_earned": price}


func _record_transaction(title: String, delta_coins: int) -> void:
	session_transactions.push_front({
		"title": title,
		"delta": delta_coins,
		"balance_after": profile.coins if profile != null else 0,
	})
	if session_transactions.size() > 30:
		session_transactions.pop_back()


func push_inbox_message(sender: String, subject: String, body: String, timestamp: String = "") -> void:
	inbox_messages.push_front({
		"sender": sender,
		"subject": subject,
		"body": body,
		"timestamp": timestamp,
		"read": false,
	})
	if inbox_messages.size() > 30:
		inbox_messages.pop_back()


func get_unread_message_count() -> int:
	var count: int = 0
	for m: Dictionary in inbox_messages:
		if not bool(m.get("read", false)):
			count += 1
	return count


func mark_all_messages_read() -> void:
	for m: Dictionary in inbox_messages:
		m["read"] = true


func get_active_objectives() -> Array[Dictionary]:
	## Gera a lista real de missões/objetivos simultâneos a partir do perfil persistente.
	var list: Array[Dictionary] = []
	if profile == null or catalog == null:
		return list

	var total_cars: int = catalog.cars_list.size()
	var owned_cars_count: int = profile.owned_cars.size()
	var scanned_count: int = profile.get_scanned_car_ids().size()
	var unscanned_count: int = profile.get_unscanned_car_ids().size()
	var total_champs: int = catalog.get_championships().size()

	if scanned_count == 0:
		list.append({
			"id": "obj_first_scan",
			"title": "Digitalize sua primeira miniatura",
			"description": "Vá até a bancada da Garagem em casa e passe uma miniatura no Scanner [E] para correr.",
			"progress": "0/1",
			"completed": false,
			"category": "Oficina",
		})
	elif unscanned_count > 0:
		list.append({
			"id": "obj_pending_scan_%d" % unscanned_count,
			"title": "Miniaturas aguardando Scanner",
			"description": "Você tem %d miniatura(s) física(s) na coleção prontas para digitalizar na Garagem." % unscanned_count,
			"progress": "%d/%d escaneadas" % [scanned_count, owned_cars_count],
			"completed": false,
			"category": "Oficina",
		})

	if profile.races_won == 0:
		list.append({
			"id": "obj_first_win",
			"title": "Vença sua primeira corrida",
			"description": "Desafie Lucas na esquina ou um rival na Praça Central ou no Bar Rota 88.",
			"progress": "0/1 vitória",
			"completed": false,
			"category": "Corridas",
		})

	if owned_cars_count < mini(6, total_cars):
		list.append({
			"id": "obj_collect_six",
			"title": "Expanda sua coleção",
			"description": "Visite a MiniBox, Garagem Turbo Pro e Boutique Colecionador para abrir pacotes.",
			"progress": "%d/6 carrinhos" % owned_cars_count,
			"completed": false,
			"category": "Coleção",
		})

	if total_champs > 0 and profile.trophies.size() < total_champs:
		list.append({
			"id": "obj_championship_trophy",
			"title": "Conquiste o Rivals Cup",
			"description": "Inscreva-se na Praça Central (8 carrinhos) e vença para ganhar troféus na estante.",
			"progress": "%d/%d troféus" % [profile.trophies.size(), total_champs],
			"completed": false,
			"category": "Campeonato",
		})

	if owned_cars_count < total_cars and owned_cars_count >= mini(6, total_cars):
		list.append({
			"id": "obj_complete_album",
			"title": "Complete o Álbum da Cidade",
			"description": "Descubra todos os %d modelos originais da V1." % total_cars,
			"progress": "%d/%d" % [owned_cars_count, total_cars],
			"completed": false,
			"category": "Coleção",
		})

	return list


func scan_car(car_id: String) -> Dictionary:
	var result: Dictionary = profile.scan_car(car_id)
	if result.get("ok", false):
		save_now()
	return result


func get_active_plaza_rivals() -> Array[RivalData]:
	return PlazaRoster.get_active_rivals(catalog, profile)


func launch_race_against_rival(rival: RivalData, player_car_id: String, player_card_ids: Array[String], return_pos: Vector3) -> Dictionary:
	var validation: Dictionary = profile.validate_race_loadout(catalog, rival, player_car_id, player_card_ids)
	if not validation.get("ok", false):
		return validation

	saved_city_player_pos = return_pos
	has_saved_city_pos = true

	var race_id: String = "race_%d_%d" % [Time.get_ticks_msec(), profile.races_played + 1]
	pending_race = {
		"race_id": race_id,
		"rival_id": rival.id,
		"track_id": rival.track_id,
		"is_championship": rival.is_championship,
		"player_car_id": player_car_id,
		"player_card_ids": player_card_ids.duplicate(),
	}
	last_race_report.clear()
	get_tree().change_scene_to_file(SCENE_RACE)
	return {"ok": true, "reasons": []}


func complete_pending_race(player_placement: int, used_cards: Dictionary) -> Dictionary:
	if pending_race.is_empty():
		return {"applied": false, "coins_earned": 0, "spent_cards": {}, "earned_new_trophy": false}

	var rival: RivalData = catalog.get_rival(pending_race.get("rival_id", ""))
	var player_won: bool = (player_placement == 1)
	var reward: int = 0
	var trophy_id: String = ""

	if rival != null:
		if rival.is_championship:
			if player_placement == 1:
				reward = rival.win_reward
				trophy_id = rival.id
			elif player_placement == 2:
				reward = int(round(float(rival.win_reward) * 0.62))
			elif player_placement == 3:
				reward = int(round(float(rival.win_reward) * 0.42))
			else:
				reward = rival.participation_reward
		else:
			reward = rival.win_reward if player_won else rival.participation_reward

	var outcome: Dictionary = profile.apply_race_outcome(
		pending_race.get("race_id", ""),
		player_won,
		used_cards,
		reward,
		trophy_id
	)
	if outcome.get("applied", false):
		if rival != null and not rival.is_championship:
			profile.record_rival_result(rival.id, player_won)
			PlazaRoster.apply_race_result(catalog, profile, rival, player_won)
		var rname: String = rival.display_name if rival != null else "Rival"
		var earned: int = int(outcome.get("coins_earned", 0))
		if earned > 0:
			_record_transaction("Corrida (%s · %dº)" % [rname, player_placement], earned)
		if player_won:
			var msg_body: String = "Você venceu %s e recebeu +%d moedas." % [rname, earned]
			if bool(outcome.get("earned_new_trophy", false)):
				msg_body += " Novo troféu exposto na estante da sua garagem!"
			push_inbox_message("Liga Rivals", "Vitória em %s" % rname, msg_body)
		save_now()
		last_race_report = {
			"player_won": player_won,
			"player_placement": player_placement,
			"is_championship": rival.is_championship if rival != null else false,
			"coins_earned": earned,
			"spent_cards": outcome.get("spent_cards", {}),
			"earned_new_trophy": outcome.get("earned_new_trophy", false),
			"rival_name": rname,
		}
	return outcome


func go_to_city() -> void:
	pending_race.clear()
	get_tree().change_scene_to_file(SCENE_CITY_HUB)


func go_to_main_menu() -> void:
	save_now()
	pending_race.clear()
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)
