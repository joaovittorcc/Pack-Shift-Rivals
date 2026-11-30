extends SceneTree

const DAILY_MISSIONS = preload("res://scripts/progression/daily_mission_service.gd")
const BAR_ROSTER = preload("res://scripts/progression/bar_roster_service.gd")
const CITY_SCENE: String = "res://scenes/city/city_hub_v3.tscn"

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state: Node = root.get_node("GameState")
	_test_roster(state.catalog)
	_test_tutorial(state)
	_test_daily_missions(state)
	await _test_city_flow(state)
	print("Rodada 2: %d checks, %d falha(s)." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_roster(catalog: ContentCatalog) -> void:
	var profile := PlayerProfile.create_new()
	var seen: Dictionary = {}
	profile.praca_state["B"] = "rival_port_02"
	for i: int in range(4):
		var active: Array[RivalData] = BAR_ROSTER.get_active_rivals(catalog, profile)
		_check(active.size() == 3, "O Bar oferece três mesas por rodada.")
		for rival: RivalData in active:
			seen[rival.max_class] = true
		BAR_ROSTER.apply_race_result(catalog, profile, active[2])
		var restored: PlayerProfile = _round_trip(profile, catalog)
		_check(BAR_ROSTER.get_active_rivals(catalog, restored) == BAR_ROSTER.get_active_rivals(catalog, profile), "O rodízio sobrevive ao JSON.")
	_check(seen.size() == 4 and seen.has("C") and seen.has("S"), "Rodízio cobre as classes C a S.")
	_check(profile.praca_state["B"] == "rival_port_02", "Rodízio do Bar preserva a vaga B da praça.")


func _test_tutorial(state: Node) -> void:
	state.prepare_new_game_state()
	_check(state.get_tutorial_objective()["progress"] == "1/4", "Novo jogo começa no scanner.")
	state.scan_car(PlayerProfile.INITIAL_CAR_ID)
	_check(state.get_tutorial_objective()["progress"] == "1/4", "Scan do carro B não avança a etapa C.")
	state.scan_car("car_breeze_c1")
	_check(state.get_tutorial_objective()["progress"] == "2/4", "Scan do Breeze C1 aponta para Lucas.")
	state.pending_race = {"race_id": "round2_lucas", "rival_id": "rival_corner_01"}
	state.complete_pending_race(2, {})
	_check(state.prepare_continue_state() and state.get_tutorial_objective()["progress"] == "3/4", "Concluir o duelo com Lucas libera a compra mesmo após uma derrota e recarga.")
	_check(state.buy_and_open_pack("pack_cards_basic")["ok"] and state.get_tutorial_objective()["progress"] == "4/4", "Comprar o primeiro pacote aponta para a praça.")
	_check(state.visit_plaza() and state.get_tutorial_objective().is_empty(), "Visitar a praça encerra o tutorial.")
	_check(state.prepare_continue_state() and state.get_tutorial_objective().is_empty(), "Tutorial concluído permanece encerrado.")

	state.prepare_new_game_state()
	_check(state.skip_tutorial()["ok"] and state.prepare_continue_state() and state.get_tutorial_objective().is_empty(), "Pular tutorial permanece válido ao recarregar.")
	state.profile = PlayerProfile.create_new()
	state.profile.races_played = 2
	state.save_now()
	_check(state.prepare_continue_state() and state.get_tutorial_objective().is_empty(), "Save antigo com corridas não recebe tutorial.")

	state.profile = PlayerProfile.create_new()
	state.profile.owned_cars.erase("car_breeze_c1")
	state.save_now()
	_check(state.prepare_continue_state() and state.get_tutorial_objective().is_empty(), "Save antigo anterior ao carro inicial C não recebe a etapa impossível de escanear esse carro.")

	for class_id: String in ["b", "a", "s"]:
		state.pending_race = {"race_id": "round2_cup_" + class_id, "rival_id": "championship_plaza_" + class_id}
		state.complete_pending_race(1, {})
	_check(state.get_plaza_goal()["completed"] and state.get_plaza_goal()["progress"] == "3/3 troféus", "Uma vitória em cada Copa conclui o objetivo principal.")


func _test_daily_missions(state: Node) -> void:
	state.prepare_new_game_state()
	var missions: Array[Dictionary] = state.get_daily_missions()
	_check(missions.size() == 3, "Dia tem exatamente três missões.")
	var ids: Dictionary = {}
	var expected_reward: int = 0
	for mission: Dictionary in missions:
		ids[mission["id"]] = true
		var reward: int = mission["reward"]
		_check(reward >= 30 and reward <= 60, "Recompensa diária entre 30 e 60.")
		expected_reward += reward
	_check(ids.size() == 3 and DAILY_MISSIONS.get_missions(PlayerProfile.create_new()) == missions, "Mesmo dia tem seleção determinística e sem duplicatas.")

	var catalog: ContentCatalog = state.catalog
	var rival: RivalData = catalog.get_rival("rival_corner_01")
	var pack: PackData = catalog.get_pack("pack_cards_basic")
	var expected_balance: int = state.profile.coins + rival.win_reward + rival.participation_reward - pack.price + expected_reward
	state.pending_race = {"race_id": "round2_daily_win", "rival_id": rival.id}
	state.complete_pending_race(1, {"card_turbo": 2})
	_check(state.prepare_continue_state(), "Progresso parcial carrega antes da segunda corrida.")
	state.pending_race = {"race_id": "round2_daily_duel", "rival_id": rival.id}
	state.complete_pending_race(2, {"card_turbo": 1})
	_check(state.buy_and_open_pack(pack.id)["ok"], "Compra real conta para a missão de pacotes.")
	_check(state.profile.coins == expected_balance and state.profile.transactions.size() == 6, "Ações reais pagam cada missão e geram registro no extrato.")
	_check(state.prepare_continue_state(), "Extrato e missões carregam depois das recompensas.")
	state.pending_race = {"race_id": "round2_daily_duel", "rival_id": rival.id}
	state.complete_pending_race(2, {"card_turbo": 1})
	state.call("_record_mission_progress", {"races": 2, "wins": 1, "duels": 2, "class_c_duels": 2, "cards_spent": 3, "packs": 1})
	_check(state.profile.coins == expected_balance and state.profile.transactions.size() == 6, "Eventos repetidos após recarga não repagam missões concluídas.")
	for mission: Dictionary in state.get_daily_missions():
		_check(mission["completed"], "Missão paga continua concluída.")
	_check(state.sleep_until_tomorrow()["ok"] and state.profile.game_day == 2, "Dormir avança por um dia.")
	_check(state.prepare_continue_state() and state.profile.game_day == 2, "Dia novo persiste.")
	for mission: Dictionary in state.get_daily_missions():
		_check(mission["progress"] == 0 and not mission["completed"], "Dia novo começa com progresso zero.")


func _test_city_flow(state: Node) -> void:
	state.prepare_new_game_state()
	state.scan_car("car_breeze_c1")
	var loaded: bool = change_scene_to_file(CITY_SCENE) == OK
	_check(loaded, "A Cidade V3 carrega.")
	if not loaded:
		return
	await scene_changed
	var city: Node = current_scene
	var ui: Node = city.get("_ui")
	var tables: Array[Dictionary] = []
	var bed: Dictionary = {}
	for interaction: Dictionary in city.get("_interactables"):
		if interaction["kind"] == "bar_table":
			tables.append(interaction)
		elif interaction["kind"] == "bed":
			bed = interaction
	_check(tables.size() == 3 and not bed.is_empty(), "Três mesas e a cama têm interações na cidade.")
	if tables.size() != 3 or bed.is_empty():
		return

	var player: CharacterBody3D = city.get("_player")
	var bed_pos: Vector3 = bed["pos"]
	player.global_position = bed_pos + Vector3(0.0, -3.25, -1.7)
	city.call("_update_nearest_interactable")
	_check(city.get("_active_interactable").get("kind") != "bed", "Cama fica fora do alcance no térreo.")
	player.global_position = bed_pos + Vector3(0.0, 0.0, -1.7)
	city.call("_update_nearest_interactable")
	_check(city.get("_active_interactable").get("kind") == "bed", "Cama é alcançável no quarto.")
	city.call("_trigger_interactable", bed)
	await process_frame
	var modal: Node = ui.get("_modal_content")
	var cancel: Button = _find_button(modal, "Cancelar (Esc)")
	_check(cancel != null, "Modal da cama tem opção de cancelar.")
	if cancel == null:
		return
	cancel.pressed.emit()
	_check(state.profile.game_day == 1 and not ui.call("is_modal_open"), "Cancelar não avança o dia.")
	city.call("_trigger_interactable", bed)
	await process_frame
	var sleep_button: Button = _find_button(modal, "Dormir até amanhã")
	_check(sleep_button != null, "Modal da cama pede confirmação.")
	if sleep_button == null:
		return
	sleep_button.pressed.emit()
	_check(state.profile.game_day == 2, "Confirmar o sono avança o dia.")
	var hud: Node = ui.get("hud_overlay")
	hud.call("open_missions_direct")
	await process_frame
	var phone: Node = hud.get("_subpage_content")
	_check(_has_label(phone, "Dia 2 · Missões diárias") and _has_label(phone, "Chegar ao topo da praça"), "Celular exibe dia e objetivo.")
	for mission: Dictionary in state.get_daily_missions():
		_check(_has_label(phone, mission["title"]), "Celular exibe cada missão sorteada.")
	var skip: Button = _find_button(phone, "Pular tutorial")
	_check(skip != null, "O tutorial pode ser pulado pelo celular.")
	if skip != null:
		skip.pressed.emit()
		_check(state.get_tutorial_objective().is_empty(), "Botão Pular tutorial grava o estado final.")
	hud.call("close_overlay")

	var cards: Array[String] = []
	var catalog: ContentCatalog = state.catalog
	var corner: RivalData = catalog.get_rival("rival_corner_01")
	var rejected: Dictionary = state.launch_race_against_rival(corner, "car_breeze_c1", cards, Vector3.ZERO, "track_port_highway")
	_check(not rejected["ok"] and state.pending_race.is_empty(), "Troca de pista fora do Bar é recusada.")
	var bar_rival: RivalData = catalog.get_rival(tables[0]["rival_id"])
	rejected = state.launch_race_against_rival(bar_rival, "car_breeze_c1", cards, Vector3.ZERO, "track_championship_arena")
	_check(not rejected["ok"] and state.pending_race.is_empty(), "A Arena dos Campeonatos fica fora do seletor de duelos.")
	city.call("_trigger_interactable", tables[0])
	await process_frame
	var picker: OptionButton = _find_track_picker(modal)
	_check(picker != null and picker.item_count == 3, "A mesa abre um seletor com as três pistas de duelo.")
	if picker == null or picker.item_count < 2:
		return
	picker.select(1)
	picker.item_selected.emit(1)
	var track_id: String = str(picker.get_item_metadata(1))
	var confirm: Button = _find_button(modal, "CONFIRMAR E CORRER")
	_check(confirm != null and not confirm.disabled, "Loadout C pode confirmar o duelo do Bar.")
	if confirm == null or confirm.disabled:
		return
	confirm.pressed.emit()
	_check(state.pending_race.get("track_id") == track_id, "Escolha da pista chega ao pedido de corrida.")
	if state.pending_race.is_empty():
		return
	await scene_changed
	var track: TrackData = current_scene.get("track_data")
	_check(track != null and track.id == track_id, "Cena de corrida usa a pista selecionada.")
	state.complete_pending_race(2, {})
	var next_roster: Array[RivalData] = state.get_active_bar_rivals()
	_check(next_roster[0].id != tables[0]["rival_id"] and next_roster[2].max_class == "S", "Resultado no Bar troca a escala das mesas.")
	var balance: int = state.profile.coins
	state.complete_pending_race(2, {})
	_check(state.get_active_bar_rivals() == next_roster and state.profile.coins == balance, "Resultado repetido não gira mesas nem paga novamente.")


func _round_trip(profile: PlayerProfile, catalog: ContentCatalog) -> PlayerProfile:
	var decoded: Dictionary = JSON.parse_string(JSON.stringify(profile.to_dict()))
	return PlayerProfile.from_dict(decoded, catalog)


func _find_button(node: Node, label: String) -> Button:
	if node is Button and (node as Button).text == label:
		return node as Button
	for child: Node in node.get_children():
		var found: Button = _find_button(child, label)
		if found != null:
			return found
	return null


func _find_track_picker(node: Node) -> OptionButton:
	if node is OptionButton:
		return node as OptionButton
	for child: Node in node.get_children():
		var found: OptionButton = _find_track_picker(child)
		if found != null:
			return found
	return null


func _has_label(node: Node, label: String) -> bool:
	if node is Label and (node as Label).text == label:
		return true
	for child: Node in node.get_children():
		if _has_label(child, label):
			return true
	return false


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("[FALHA] " + message)
