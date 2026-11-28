extends Node

## Autoload central (GameState) que coordena catálogo, perfil, save e transições de cena (M2).

const SCENE_MAIN_MENU: String = "res://scenes/ui/main_menu.tscn"
const SCENE_CITY_HUB: String = "res://scenes/city/city_hub.tscn"
const SCENE_RACE: String = "res://scenes/race/race_greybox.tscn"

var catalog: ContentCatalog
var profile: PlayerProfile
var pending_race: Dictionary = {}
var last_race_report: Dictionary = {}

## Guarda posição do jogador na cidade ao entrar numa corrida para voltar ao mesmo ponto.
var saved_city_player_pos: Vector3 = Vector3(-14.0, 0.0, 6.0)
var has_saved_city_pos: bool = false


func _ready() -> void:
	catalog = ContentCatalog.new()
	catalog.load_all()
	profile = PlayerProfile.create_new()


func has_saved_game() -> bool:
	return SaveService.has_save()


func start_new_game() -> void:
	SaveService.delete_save()
	profile = PlayerProfile.create_new()
	pending_race.clear()
	last_race_report.clear()
	has_saved_city_pos = false
	save_now()
	go_to_city()


func continue_game() -> bool:
	var res: Dictionary = SaveService.load_profile(catalog)
	if res.get("ok", false):
		profile = res["profile"] as PlayerProfile
		pending_race.clear()
		last_race_report.clear()
		go_to_city()
		return true
	return false


func save_now() -> Dictionary:
	return SaveService.save_profile(profile)


func buy_and_open_pack(pack_id: String) -> Dictionary:
	var pack: PackData = catalog.get_pack(pack_id)
	var result: Dictionary = PackService.buy_and_open_pack(profile, catalog, pack)
	if result.get("ok", false):
		save_now()
	return result


func scan_car(car_id: String) -> Dictionary:
	var result: Dictionary = profile.scan_car(car_id)
	if result.get("ok", false):
		save_now()
	return result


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
		"player_car_id": player_car_id,
		"player_card_ids": player_card_ids.duplicate(),
	}
	last_race_report.clear()
	get_tree().change_scene_to_file(SCENE_RACE)
	return {"ok": true, "reasons": []}


func complete_pending_race(player_won: bool, used_cards: Dictionary) -> Dictionary:
	if pending_race.is_empty():
		return {"applied": false, "coins_earned": 0, "spent_cards": {}}

	var rival: RivalData = catalog.get_rival(pending_race.get("rival_id", ""))
	var reward: int = 0
	if rival != null:
		reward = rival.win_reward if player_won else rival.participation_reward

	var outcome: Dictionary = profile.apply_race_outcome(
		pending_race.get("race_id", ""),
		player_won,
		used_cards,
		reward
	)
	if outcome.get("applied", false):
		save_now()
		last_race_report = {
			"player_won": player_won,
			"coins_earned": outcome.get("coins_earned", 0),
			"spent_cards": outcome.get("spent_cards", {}),
			"rival_name": rival.display_name if rival != null else "Rival",
		}
	return outcome


func go_to_city() -> void:
	pending_race.clear()
	get_tree().change_scene_to_file(SCENE_CITY_HUB)


func go_to_main_menu() -> void:
	save_now()
	pending_race.clear()
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)
