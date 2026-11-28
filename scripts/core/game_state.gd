extends Node

## Autoload central (GameState): catálogo, perfil, configurações, save e transições (M2–M5).

const SCENE_MAIN_MENU: String = "res://scenes/ui/main_menu.tscn"
const SCENE_CITY_HUB: String = "res://scenes/city/city_hub_v3.tscn"
const SCENE_RACE: String = "res://scenes/race/race_greybox.tscn"

var catalog: ContentCatalog
var profile: PlayerProfile
var settings: SettingsService
var pending_race: Dictionary = {}
var last_race_report: Dictionary = {}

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
		save_now()
		last_race_report = {
			"player_won": player_won,
			"player_placement": player_placement,
			"is_championship": rival.is_championship if rival != null else false,
			"coins_earned": outcome.get("coins_earned", 0),
			"spent_cards": outcome.get("spent_cards", {}),
			"earned_new_trophy": outcome.get("earned_new_trophy", false),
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
