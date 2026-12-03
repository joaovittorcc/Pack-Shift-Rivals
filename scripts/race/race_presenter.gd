class_name RacePresenter
extends Node3D

## Apresentação 3D + HUD para 1v1 e Campeonatos de 8 carrinhos (M1–M5).
## Consome exclusivamente RaceSimulation; nenhuma regra de corrida vive aqui.

const DEFAULT_TRACK_PATH: String = "res://data/tracks/track_oval_greybox.tres"
const DEFAULT_CAR_PATHS: Array[String] = [
	"res://data/cars/car_vento_gt.tres",
	"res://data/cars/car_apex_rs.tres",
]
const DEFAULT_CARD_PATHS: Array[String] = [
	"res://data/cards/card_turbo.tres",
	"res://data/cards/card_missile.tres",
	"res://data/cards/card_freeze.tres",
]
const INITIAL_PLAYER_STOCKS: Array[int] = [4, 3, 2]
const RIVAL_STOCKS: Array[int] = [2, 1, 1]

const OVAL_STRAIGHT_HALF: float = 24.0
const OVAL_TURN_RADIUS: float = 14.0
const CURVE_SAMPLE_COUNT: int = 112
const KENNEY_TENTS_PATH: String = "res://assets/kenney_racing/models/decoration-tents.glb"
const KENNEY_FOREST_PATH: String = "res://assets/kenney_racing/models/decoration-forest.glb"
const KENNEY_SMOKE_TEX: String = "res://assets/kenney_racing/sprites/smoke.png"

const RACE_PROP_PATHS: Dictionary = {
	"maple_1": "res://assets/city_props/nature/maple_tree_1.glb",
	"maple_3": "res://assets/city_props/nature/maple_tree_3.glb",
	"birch_2": "res://assets/city_props/nature/birch_tree_2.glb",
	"bush_fl": "res://assets/city_props/nature/bush_flowers.glb",
	"bush_lg": "res://assets/city_props/nature/bush_large_flowers.glb",
	"fl_1": "res://assets/city_props/nature/flower_clump_1.glb",
	"fl_3": "res://assets/city_props/nature/flower_clump_3.glb",
	"fl_5": "res://assets/city_props/nature/flower_clump_5.glb",
	"palm": "res://assets/city_props/kenney/tree_palm.glb",
	"oak": "res://assets/city_props/kenney/tree_oak.glb",
	"fall": "res://assets/city_props/kenney/tree_detailed_fall.glb",
	"bench": "res://assets/city_props/urban/prop_park_bench.glb",
	"bollard": "res://assets/city_props/urban/prop_bollard.glb",
	"planter": "res://assets/city_props/urban/prop_street_planter.glb",
	"steam": "res://assets/city_props/urban/prop_steam_grate.glb",
	"obelisk": "res://assets/city_props/kenney/statue_obelisk.glb",
	"cone": "res://assets/city_props/kenney/construction-cone.glb",
	"barrier": "res://assets/city_props/kenney/construction-barrier.glb",
}

enum CameraMode {
	DYNAMIC_BROADCAST,
	LOCK_ON_PLAYER,
}

const DYNAMIC_SHOT_DURATION: float = 6.5
const LOCK_PLAYER_OFFSET: Vector3 = Vector3(11.0, 12.5, 13.0)
const PELOTON_SHOT_OFFSET: Vector3 = Vector3(22.0, 24.0, 28.0)

const DYNAMIC_SHOTS: Array[Dictionary] = [
	{
		"name": "Diagonal Direita",
		"type": "fixed",
		"pos": Vector3(54.0, 58.0, 66.0),
		"target": Vector3(2.0, 0.0, 2.0),
	},
	{
		"name": "Vista de Cima",
		"type": "fixed",
		"pos": Vector3(0.0, 78.0, 44.0),
		"target": Vector3(0.0, 0.0, 2.0),
	},
	{
		"name": "Diagonal Esquerda",
		"type": "fixed",
		"pos": Vector3(-54.0, 58.0, 66.0),
		"target": Vector3(-2.0, 0.0, 2.0),
	},
	{
		"name": "Foco no Pelotão",
		"type": "peloton",
		"offset": PELOTON_SHOT_OFFSET,
	},
]

@export var track_data: TrackData
@export var cars_data: Array[CarData] = []
@export var cards_data: Array[CardData] = []

var simulation: RaceSimulation
var camera_mode: CameraMode = CameraMode.DYNAMIC_BROADCAST
var camera_zoom: float = 1.0
var bot_enabled: bool = true
var campaign_mode: bool = false
var is_championship: bool = false

var _campaign_rival: RivalData
var _campaign_outcome: Dictionary = {}
var _competitor_labels: Array[String] = []
var _bot_personalities: Array[RivalData.BotPersonality] = []
var _bot_loadouts_cards: Array[Array] = []
var _bot_loadouts_stocks: Array[Array] = []

var player_session_stocks: Array[int] = []
var selected_target_index: int = 1

var _dynamic_shot_index: int = 0
var _dynamic_shot_timer: float = 0.0
var _camera_look_current: Vector3 = Vector3(2.0, 0.0, 2.0)
var _last_seen_event_count: int = 0
var _toast_timer: float = 0.0
var _race_stock_committed: bool = false

# Contagem regressiva 3-2-1-VAI e Pausa offline
var _countdown_remaining: float = 0.0
var _last_countdown_int: int = -1
var _race_paused: bool = false

var _track_path: Path3D
var _camera: Camera3D
var _car_followers: Array[PathFollow3D] = []
var _car_visual_roots: Array[Node3D] = []
var _car_smoke_nodes: Array[CPUParticles3D] = []
var _car_prev_yaw: Array[float] = []
var _car_vfx_nodes: Array[Dictionary] = []
var _projectiles: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _camera_shake: float = 0.0
var _minimap: RaceMinimap

# Referências da HUD
var _lbl_lap: Label
var _lbl_pos: Label
var _lbl_timer: Label
var _lbl_standings: Label
var _lbl_rival_cards: Label
var _lbl_camera: Label
var _lbl_toast: Label
var _toast_panel: PanelContainer
var _lbl_countdown: Label
var _card_buttons: Array[Button] = []
var _card_visuals: Array[CollectibleCard] = []
var _card_title_labels: Array[Label] = []
var _card_status_labels: Array[Label] = []
var _card_last_ids: Array[String] = []
var _btn_bot_toggle: Button
var _btn_target: Button
var _pause_panel: PanelContainer
var _result_panel: PanelContainer
var _lbl_result: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_configure_from_game_state_or_defaults()
	_build_environment()
	_build_track()
	var shape: TrackData.LayoutShape = track_data.layout_shape if track_data != null else TrackData.LayoutShape.OVAL
	_build_themed_track_scenery(shape)
	_build_camera()
	_build_hud()
	start_new_race()
	if AudioManager != null:
		AudioManager.set_music_mode("championship" if is_championship else "race")


func _exit_tree() -> void:
	if AudioManager != null:
		AudioManager.stop_race_loops()


func _physics_process(delta: float) -> void:
	if simulation == null:
		return

	if _race_paused:
		if AudioManager != null:
			AudioManager.stop_race_loops()
		return

	if _countdown_remaining > 0.0:
		if AudioManager != null:
			AudioManager.set_race_engine(true, 0.18, false, false)
		_countdown_remaining = maxf(_countdown_remaining - delta, 0.0)
		var step_int: int = int(ceil(_countdown_remaining))
		if step_int != _last_countdown_int:
			_last_countdown_int = step_int
			if step_int > 0:
				_lbl_countdown.text = str(step_int)
				_lbl_countdown.visible = true
				if AudioManager != null:
					AudioManager.play_sfx("countdown_tick")
			else:
				_lbl_countdown.text = "VAI!"
				if AudioManager != null:
					AudioManager.play_sfx("countdown_go")
				_show_toast("LARGADA! Teclas 1, 2, 3 ativam cartas" + (" · [T] troca alvo" if is_championship else ""), Color(0.85, 0.95, 1.0, 1.0))
		if _countdown_remaining <= 0.0:
			_lbl_countdown.visible = false
		_update_camera(delta)
		_update_toast(delta)
		_update_hud()
		return

	simulation.advance_time(delta)
	_ensure_valid_target_index()
	_sync_car_transforms(delta)
	_sync_car_vfx()
	_consume_new_events()
	_update_projectiles_and_bursts(delta)
	_update_camera(delta)
	_update_toast(delta)
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.keycode == KEY_ESCAPE:
			if simulation != null and not simulation.race_finished:
				_set_race_paused(not _race_paused)
			return
		if _race_paused:
			return
		match key_event.keycode:
			KEY_R:
				if not campaign_mode:
					start_new_race()
			KEY_C:
				_toggle_camera_mode()
			KEY_V:
				_next_dynamic_shot()
			KEY_T:
				_cycle_target()
			KEY_1, KEY_KP_1:
				_try_use_player_card(0)
			KEY_2, KEY_KP_2:
				_try_use_player_card(1)
			KEY_3, KEY_KP_3:
				_try_use_player_card(2)
			KEY_EQUAL, KEY_KP_ADD:
				camera_zoom = clampf(camera_zoom - 0.1, 0.5, 1.8)
			KEY_MINUS, KEY_KP_SUBTRACT:
				camera_zoom = clampf(camera_zoom + 0.1, 0.5, 1.8)
	elif event is InputEventMouseButton and event.pressed and not _race_paused:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_zoom = clampf(camera_zoom - 0.08, 0.5, 1.8)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_zoom = clampf(camera_zoom + 0.08, 0.5, 1.8)


func _configure_from_game_state_or_defaults() -> void:
	campaign_mode = false
	is_championship = false
	_campaign_rival = null
	_campaign_outcome.clear()
	_competitor_labels.clear()
	_bot_personalities.clear()
	_bot_loadouts_cards.clear()
	_bot_loadouts_stocks.clear()

	if GameState != null and not GameState.pending_race.is_empty():
		var req: Dictionary = GameState.pending_race
		var track: TrackData = GameState.catalog.get_track(req.get("track_id", ""))
		var player_car: CarData = GameState.catalog.get_car(req.get("player_car_id", ""))
		var rival: RivalData = GameState.catalog.get_rival(req.get("rival_id", ""))

		if track != null and player_car != null and rival != null:
			campaign_mode = true
			is_championship = rival.is_championship
			_campaign_rival = rival
			bot_enabled = true
			track_data = track

			cars_data = [player_car]
			_competitor_labels = ["Você (%s)" % player_car.display_name]

			cards_data.clear()
			player_session_stocks.clear()
			for cid: Variant in req.get("player_card_ids", []):
				var card: CardData = GameState.catalog.get_card(str(cid))
				if card != null:
					cards_data.append(card)
					player_session_stocks.append(GameState.profile.get_card_count(card.id))

			if rival.is_championship and not rival.championship_car_ids.is_empty():
				var personalities: Array[RivalData.BotPersonality] = [
					RivalData.BotPersonality.AGGRESSIVE,
					RivalData.BotPersonality.DEFENSIVE,
					RivalData.BotPersonality.OPPORTUNIST,
					RivalData.BotPersonality.BALANCED,
				]
				var card_presets: Array[Array] = [
					["card_turbo", "card_missile", "card_shield"],
					["card_turbo", "card_freeze", "card_recovery"],
					["card_shield", "card_recovery", "card_final_surge"],
					["card_turbo", "card_missile", "card_final_surge"],
				]
				for b_idx: int in range(rival.championship_car_ids.size()):
					var b_car: CarData = GameState.catalog.get_car(rival.championship_car_ids[b_idx])
					if b_car == null:
						continue
					cars_data.append(b_car)
					var b_name: String = rival.championship_bot_names[b_idx] if b_idx < rival.championship_bot_names.size() else "Piloto %d" % (b_idx + 1)
					_competitor_labels.append("%s (%s)" % [b_name, b_car.display_name])
					_bot_personalities.append(personalities[b_idx % personalities.size()])

					var preset_ids: Array = card_presets[b_idx % card_presets.size()]
					var b_cards: Array[CardData] = []
					var b_stocks: Array[int] = []
					for pid: Variant in preset_ids:
						var c: CardData = GameState.catalog.get_card(str(pid))
						if c != null:
							b_cards.append(c)
							b_stocks.append(2 if c.effect_type == CardData.EffectType.TURBO else 1)
					_bot_loadouts_cards.append(b_cards)
					_bot_loadouts_stocks.append(b_stocks)
			else:
				var rival_car: CarData = GameState.catalog.get_car(rival.car_id)
				if rival_car != null:
					cars_data.append(rival_car)
					_competitor_labels.append("%s (%s)" % [rival.display_name, rival_car.display_name])
					_bot_personalities.append(rival.personality)
					var r_cards: Array[CardData] = []
					var r_stocks: Array[int] = []
					for idx: int in range(rival.card_ids.size()):
						var rc: CardData = GameState.catalog.get_card(rival.card_ids[idx])
						if rc != null:
							r_cards.append(rc)
							r_stocks.append(rival.card_stocks[idx] if idx < rival.card_stocks.size() else 1)
					_bot_loadouts_cards.append(r_cards)
					_bot_loadouts_stocks.append(r_stocks)
			return

	_load_defaults_if_needed()
	_reset_session_stocks()
	_competitor_labels = ["Você (Vento GT)", "Rival (Apex RS)"]
	_bot_personalities = [RivalData.BotPersonality.BALANCED]
	_bot_loadouts_cards = [cards_data.duplicate()]
	_bot_loadouts_stocks = [RIVAL_STOCKS.duplicate()]


func start_new_race() -> void:
	if not campaign_mode:
		_commit_player_stocks_if_needed()

	simulation = RaceSimulation.new()
	simulation.setup(track_data, cars_data, 0, _competitor_labels)
	simulation.set_competitor_loadout(0, cards_data, player_session_stocks)

	for b_offset: int in range(_bot_loadouts_cards.size()):
		var comp_idx: int = b_offset + 1
		if comp_idx >= simulation.competitors.size():
			break
		var typed_cards: Array[CardData] = []
		for c: Variant in _bot_loadouts_cards[b_offset]:
			typed_cards.append(c as CardData)
		var typed_stocks: Array[int] = []
		for s: Variant in _bot_loadouts_stocks[b_offset]:
			typed_stocks.append(int(s))
		simulation.set_competitor_loadout(comp_idx, typed_cards, typed_stocks)
		if b_offset < _bot_personalities.size():
			simulation.set_competitor_personality(comp_idx, _bot_personalities[b_offset])

	if bot_enabled:
		simulation.set_bot_controller(RaceBotController.new())

	_dynamic_shot_index = 0
	_dynamic_shot_timer = 0.0
	_last_seen_event_count = 0
	_race_stock_committed = false
	_race_paused = false
	selected_target_index = 1 if simulation.competitors.size() > 1 else -1

	var skip_countdown: bool = DisplayServer.get_name() == "headless" or (GameState != null and GameState.settings != null and GameState.settings.auto_skip_animations)
	_countdown_remaining = 0.0 if skip_countdown else 2.2
	_last_countdown_int = -1

	_rebuild_car_nodes()
	_sync_car_transforms()
	_sync_car_vfx()
	if _result_panel != null:
		_result_panel.visible = false
	if _pause_panel != null:
		_pause_panel.visible = false
	if _lbl_countdown != null:
		_lbl_countdown.visible = (_countdown_remaining > 0.0)
	_update_camera_label()
	_update_hud()


func _set_race_paused(should_pause: bool) -> void:
	_race_paused = should_pause
	if simulation != null:
		simulation.paused = should_pause
	if _pause_panel != null:
		_pause_panel.visible = should_pause
	if AudioManager != null:
		AudioManager.play_sfx("click")


func _ensure_valid_target_index() -> void:
	if simulation == null or simulation.competitors.size() <= 1:
		selected_target_index = -1
		return
	if selected_target_index <= 0 or selected_target_index >= simulation.competitors.size() or simulation.competitors[selected_target_index].finished:
		selected_target_index = simulation.find_best_offensive_target(0)


func _cycle_target() -> void:
	if simulation == null or simulation.competitors.size() <= 2:
		return
	var start: int = maxi(selected_target_index, 0)
	for step: int in range(1, simulation.competitors.size()):
		var candidate: int = (start + step) % simulation.competitors.size()
		if candidate != 0 and not simulation.competitors[candidate].finished:
			selected_target_index = candidate
			if AudioManager != null:
				AudioManager.play_sfx("click")
			_show_toast("Alvo selecionado: %s" % simulation.competitors[candidate].display_label, Color(1.0, 0.48, 0.42, 1.0))
			return


func _reset_session_stocks() -> void:
	player_session_stocks = INITIAL_PLAYER_STOCKS.duplicate()


func _refill_stocks_and_restart() -> void:
	_race_stock_committed = true
	_reset_session_stocks()
	start_new_race()


func _commit_player_stocks_if_needed() -> void:
	if _race_stock_committed or simulation == null or simulation.competitors.is_empty():
		return
	var player: RaceSimulation.CompetitorState = simulation.competitors[0]
	for i: int in range(player.card_slots.size()):
		if i < player_session_stocks.size():
			player_session_stocks[i] = player.card_slots[i].stock_remaining
	_race_stock_committed = true


func _try_use_player_card(slot_index: int) -> void:
	if simulation == null or _race_paused:
		return
	if _countdown_remaining > 0.0:
		_show_toast("Aguarde a largada!", Color(1.0, 0.82, 0.35, 1.0))
		return
	_ensure_valid_target_index()
	var res: Dictionary = simulation.use_card(0, slot_index, selected_target_index)
	if res.get("accepted", false):
		_consume_new_events()
		_update_hud()
	else:
		if AudioManager != null:
			AudioManager.play_sfx("blocked")
		var reason: String = res.get("reason", "Carta indisponível.")
		_show_toast("Bloqueado: %s" % reason, Color(1.0, 0.55, 0.45, 1.0))


func _toggle_camera_mode() -> void:
	if camera_mode == CameraMode.DYNAMIC_BROADCAST:
		camera_mode = CameraMode.LOCK_ON_PLAYER
	else:
		camera_mode = CameraMode.DYNAMIC_BROADCAST
		_dynamic_shot_timer = 0.0
	_update_camera_label()


func _next_dynamic_shot() -> void:
	camera_mode = CameraMode.DYNAMIC_BROADCAST
	_dynamic_shot_index = (_dynamic_shot_index + 1) % DYNAMIC_SHOTS.size()
	_dynamic_shot_timer = 0.0
	_update_camera_label()


func _toggle_bot() -> void:
	bot_enabled = not bot_enabled
	if _btn_bot_toggle != null:
		_btn_bot_toggle.text = "Bot Rival: ON" if bot_enabled else "Bot Rival: OFF"
	start_new_race()


func _load_defaults_if_needed() -> void:
	if track_data == null:
		track_data = load(DEFAULT_TRACK_PATH) as TrackData
	if cars_data.is_empty():
		for path: String in DEFAULT_CAR_PATHS:
			var car: CarData = load(path) as CarData
			if car != null:
				cars_data.append(car)
	if cards_data.is_empty():
		for path: String in DEFAULT_CARD_PATHS:
			var card: CardData = load(path) as CardData
			if card != null:
				cards_data.append(card)


func _build_environment() -> void:
	var shape: TrackData.LayoutShape = track_data.layout_shape if track_data != null else TrackData.LayoutShape.OVAL

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-46.0, 36.0, 0.0)
	sun.light_energy = 1.02
	sun.light_color = Color(1.0, 0.92, 0.78, 1.0)
	sun.shadow_enabled = true
	sun.shadow_blur = 2.2
	if shape == TrackData.LayoutShape.SPEEDWAY:
		sun.light_color = Color(1.0, 0.84, 0.64, 1.0)
		sun.light_energy = 0.98
	elif shape == TrackData.LayoutShape.CHAMPIONSHIP_ARENA:
		sun.light_color = Color(0.84, 0.90, 1.0, 1.0)
		sun.light_energy = 0.82
	add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	if shape == TrackData.LayoutShape.CHAMPIONSHIP_ARENA:
		sky_mat.sky_top_color = Color(0.015, 0.02, 0.055, 1.0)
		sky_mat.sky_horizon_color = Color(0.07, 0.11, 0.22, 1.0)
		sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.10, 1.0)
	elif shape == TrackData.LayoutShape.SPEEDWAY:
		sky_mat.sky_top_color = Color(0.24, 0.34, 0.60, 1.0)
		sky_mat.sky_horizon_color = Color(0.98, 0.68, 0.46, 1.0)
		sky_mat.ground_bottom_color = Color(0.16, 0.28, 0.40, 1.0)
	else:
		sky_mat.sky_top_color = Color(0.28, 0.54, 0.85, 1.0)
		sky_mat.sky_horizon_color = Color(0.76, 0.87, 0.96, 1.0)
		sky_mat.ground_bottom_color = Color(0.24, 0.42, 0.24, 1.0)

	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.77, 0.85, 1.0) if shape != TrackData.LayoutShape.CHAMPIONSHIP_ARENA else Color(0.32, 0.38, 0.56, 1.0)
	env.ambient_light_energy = 0.64 if shape != TrackData.LayoutShape.CHAMPIONSHIP_ARENA else 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 0.98
	env.ssil_enabled = false
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.14
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 0.97
	env.adjustment_saturation = 0.98
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.fog_density = 0.00035
	env.fog_light_color = sky_mat.sky_horizon_color

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(520.0, 460.0)
	ground.mesh = plane
	ground.position = Vector3(0.0, -0.05, 0.0)
	if shape == TrackData.LayoutShape.SPEEDWAY:
		ground.material_override = PBRMaterialFactory.get_concrete(Color(0.56, 0.57, 0.55, 1.0))
	elif shape == TrackData.LayoutShape.CHAMPIONSHIP_ARENA:
		ground.material_override = PBRMaterialFactory.get_grass(Color(0.24, 0.46, 0.28, 1.0))
	else:
		ground.material_override = PBRMaterialFactory.get_grass(Color(0.32, 0.62, 0.30, 1.0))
	add_child(ground)

	_build_race_clouds(shape)


func _build_race_clouds(shape: TrackData.LayoutShape) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.albedo_color = Color(0.98, 0.97, 0.95, 1.0)
	if shape == TrackData.LayoutShape.SPEEDWAY:
		cloud_mat.albedo_color = Color(1.0, 0.85, 0.72, 1.0)
	elif shape == TrackData.LayoutShape.CHAMPIONSHIP_ARENA:
		cloud_mat.albedo_color = Color(0.14, 0.19, 0.34, 1.0)

	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 1.5
	puff_mesh.radial_segments = 12
	puff_mesh.rings = 6

	var cloud_holder := Node3D.new()
	cloud_holder.name = "RaceHorizonClouds"
	add_child(cloud_holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	for i: int in range(20):
		var ang: float = (float(i) / 20.0) * TAU + rng.randf_range(-0.12, 0.12)
		var dist: float = rng.randf_range(95.0, 148.0)
		var cl := Node3D.new()
		cl.position = Vector3(cos(ang) * dist, rng.randf_range(16.0, 28.0), sin(ang) * dist)
		cl.rotation.y = ang + PI * 0.5
		cloud_holder.add_child(cl)
		for p_i: int in range(5):
			var puff := MeshInstance3D.new()
			puff.mesh = puff_mesh
			puff.material_override = cloud_mat
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var r_s: float = rng.randf_range(4.2, 7.2) * (1.2 if p_i in [1, 2, 3] else 0.82)
			puff.position = Vector3((float(p_i) - 2.0) * 5.2, 1.2 if p_i == 2 else 0.0, rng.randf_range(-1.5, 1.5))
			puff.scale = Vector3(r_s * 1.2, r_s * 0.85, r_s)
			cl.add_child(puff)


func _is_clear_of_track(pos: Vector3, margin: float = 3.2) -> bool:
	if _track_path == null or _track_path.curve == null:
		return true
	var closest: Vector3 = _track_path.curve.get_closest_point(Vector3(pos.x, 0.0, pos.z))
	var half_w: float = (track_data.track_width * 0.5) if track_data != null else 3.5
	var dx: float = pos.x - closest.x
	var dz: float = pos.z - closest.z
	return sqrt(dx * dx + dz * dz) >= (half_w + margin)


func _spawn_safe_prop(prop_key: String, pos: Vector3, yaw: float = 0.0, prop_scale: float = 1.0, clearance: float = 3.4) -> bool:
	if not _is_clear_of_track(pos, clearance):
		return false
	var path: String = str(RACE_PROP_PATHS.get(prop_key, ""))
	if path.is_empty():
		return false
	return _add_kenney_prop(path, pos, yaw, prop_scale)


func _build_themed_track_scenery(shape: TrackData.LayoutShape) -> void:
	match shape:
		TrackData.LayoutShape.CHAMPIONSHIP_ARENA:
			# Torres de estádio + arquibancadas + tendas + bancos e floreiras ao redor da Arena
			for tower_pos: Vector3 in [
				Vector3(-46.0, 0.0, -27.0),
				Vector3(46.0, 0.0, -27.0),
				Vector3(-46.0, 0.0, 27.0),
				Vector3(46.0, 0.0, 27.0),
			]:
				_add_scenery_box(tower_pos + Vector3(0.0, 7.5, 0.0), Vector3(1.5, 15.0, 1.5), Color(0.24, 0.28, 0.36, 1.0))
				_add_scenery_box(tower_pos + Vector3(0.0, 15.5, 0.0), Vector3(4.0, 1.2, 1.8), Color(1.0, 0.96, 0.82, 1.0), true)
			for z_sign: float in [-1.0, 1.0]:
				for tier: int in range(3):
					var z_pos: float = z_sign * (32.0 + float(tier) * 2.4)
					var y_pos: float = 1.0 + float(tier) * 1.4
					_add_scenery_box(Vector3(0.0, y_pos, z_pos), Vector3(54.0, 1.2, 2.0), Color(0.24 + float(tier) * 0.06, 0.30, 0.46, 1.0))
			_add_kenney_prop(KENNEY_TENTS_PATH, Vector3(-16.0, 0.0, 3.0), 0.0, 1.35)
			_add_kenney_prop(KENNEY_TENTS_PATH, Vector3(16.0, 0.0, 3.0), PI, 1.35)
			for bx: float in [-18.0, 0.0, 18.0]:
				_spawn_safe_prop("bench", Vector3(bx, 0.0, -28.0), 0.0, 1.0, 2.5)
				_spawn_safe_prop("bench", Vector3(bx, 0.0, 28.0), PI, 1.0, 2.5)
			for cx: float in [-34.0, 34.0]:
				_spawn_safe_prop("obelisk", Vector3(cx, 0.0, 0.0), 0.0, 0.85, 3.0)
				_spawn_safe_prop("maple_1", Vector3(cx * 1.45, 0.0, -18.0), 0.5, 0.95, 4.0)
				_spawn_safe_prop("birch_2", Vector3(cx * 1.45, 0.0, 18.0), 1.8, 0.95, 4.0)
		TrackData.LayoutShape.SPEEDWAY:
			# Água do porto + bollards no cais + contêineres coloridos + palmeiras + tendas
			_add_scenery_box(Vector3(0.0, -0.04, -40.0), Vector3(220.0, 0.08, 42.0), Color(0.14, 0.44, 0.66, 1.0))
			for bx: float in range(-64, 68, 8):
				_spawn_safe_prop("bollard", Vector3(float(bx), 0.0, -18.5), 0.0, 1.1, 2.2)
			var container_colors: Array[Color] = [
				Color(0.86, 0.28, 0.24, 1.0),
				Color(0.20, 0.58, 0.88, 1.0),
				Color(0.94, 0.70, 0.20, 1.0),
				Color(0.24, 0.70, 0.46, 1.0),
			]
			for i: int in range(6):
				var cx: float = -30.0 + float(i) * 12.0
				_add_scenery_box(Vector3(cx, 1.6, 25.0), Vector3(7.2, 3.2, 3.0), container_colors[i % container_colors.size()])
				if i % 2 == 0:
					_add_scenery_box(Vector3(cx, 4.8, 25.0), Vector3(7.2, 3.2, 3.0), container_colors[(i + 1) % container_colors.size()])
			_add_kenney_prop(KENNEY_TENTS_PATH, Vector3(0.0, 0.0, 0.0), 0.0, 1.2)
			for px: float in [-42.0, -18.0, 18.0, 42.0]:
				_spawn_safe_prop("palm", Vector3(px, 0.0, 29.0), px * 0.2, 1.2, 3.2)
			for cone_x: float in [-24.0, -12.0, 12.0, 24.0]:
				_spawn_safe_prop("cone", Vector3(cone_x, 0.0, 5.5), 0.0, 1.2, 2.4)
			_spawn_safe_prop("steam", Vector3(-8.0, 0.0, 4.5), 0.0, 1.2, 2.4)
			_spawn_safe_prop("steam", Vector3(8.0, 0.0, -4.5), 0.0, 1.2, 2.4)
		TrackData.LayoutShape.TECHNICAL:
			# Parque urbano vibrante da Praça: árvores Maple/Birch/Oak/Palms, flores, arbustos, bancos e tendas (0 colisão com a pista!)
			_add_kenney_prop(KENNEY_TENTS_PATH, Vector3(2.0, 0.0, -1.0), PI * 0.5, 1.2)
			var tech_trees: Array[Array] = [
				["maple_1", Vector3(-44.0, 0.0, -24.0), 0.4, 1.0],
				["birch_2", Vector3(-46.0, 0.0, 6.0), 1.3, 1.0],
				["maple_3", Vector3(-42.0, 0.0, 28.0), 2.1, 0.95],
				["palm", Vector3(-16.0, 0.0, 32.0), 0.7, 1.15],
				["fall", Vector3(14.0, 0.0, 32.0), 1.9, 1.15],
				["maple_1", Vector3(44.0, 0.0, 24.0), 0.9, 1.0],
				["birch_2", Vector3(46.0, 0.0, -6.0), 2.4, 1.0],
				["oak", Vector3(40.0, 0.0, -28.0), 0.2, 1.15],
				["maple_3", Vector3(8.0, 0.0, -32.0), 1.5, 0.95],
				["palm", Vector3(-18.0, 0.0, -30.0), 2.8, 1.15],
				["oak", Vector3(-13.5, 0.0, 0.0), 0.5, 1.05],
				["fall", Vector3(15.5, 0.0, 0.5), 1.2, 1.05],
			]
			for tt: Array in tech_trees:
				_spawn_safe_prop(str(tt[0]), tt[1] as Vector3, float(tt[2]), float(tt[3]), 3.5)

			var flora_spots: Array[Vector3] = [
				Vector3(-8.0, 0.0, 4.0), Vector3(10.0, 0.0, 4.0),
				Vector3(-34.0, 0.0, 22.0), Vector3(34.0, 0.0, -22.0),
				Vector3(-36.0, 0.0, -12.0), Vector3(36.0, 0.0, 12.0),
				Vector3(0.0, 0.0, 29.0), Vector3(-2.0, 0.0, -29.0),
			]
			var fl_keys: Array[String] = ["bush_fl", "bush_lg", "fl_1", "fl_3", "fl_5"]
			for f_i: int in range(flora_spots.size()):
				var fp: Vector3 = flora_spots[f_i]
				_spawn_safe_prop(fl_keys[f_i % fl_keys.size()], fp, float(f_i) * 0.9, 1.25, 2.8)
				_spawn_safe_prop(fl_keys[(f_i + 2) % fl_keys.size()], fp + Vector3(1.8, 0.0, 1.2), float(f_i), 1.35, 2.8)

			for bp: Array in [
				[Vector3(0.0, 0.0, 26.5), PI],
				[Vector3(-34.0, 0.0, 0.0), PI * 0.5],
				[Vector3(34.0, 0.0, 0.0), -PI * 0.5],
			]:
				_spawn_safe_prop("bench", bp[0] as Vector3, float(bp[1]), 1.05, 2.8)
		_:
			# Oval clássico acolhedor: arquibancada, tendas, bancos, árvores coloridas e flores
			_add_scenery_box(Vector3(0.0, 1.5, -26.0), Vector3(28.0, 3.0, 4.2), Color(0.28, 0.34, 0.44, 1.0))
			_add_scenery_box(Vector3(0.0, 3.2, -26.0), Vector3(29.0, 0.5, 4.8), Color(0.88, 0.32, 0.24, 1.0))
			_add_kenney_prop(KENNEY_TENTS_PATH, Vector3(-10.0, 0.0, 0.0), 0.0, 1.3)
			_add_kenney_prop(KENNEY_TENTS_PATH, Vector3(10.0, 0.0, 0.0), PI, 1.3)
			for bp: Array in [
				[Vector3(-12.0, 0.0, 23.0), PI],
				[Vector3(0.0, 0.0, 23.0), PI],
				[Vector3(12.0, 0.0, 23.0), PI],
			]:
				_spawn_safe_prop("bench", bp[0] as Vector3, float(bp[1]), 1.05, 2.8)
			for oval_t: Array in [
				["maple_1", Vector3(-40.0, 0.0, -25.0), 0.4, 1.0],
				["birch_2", Vector3(40.0, 0.0, -25.0), 1.3, 1.0],
				["fall", Vector3(-40.0, 0.0, 25.0), 2.1, 1.1],
				["oak", Vector3(40.0, 0.0, 25.0), 0.8, 1.1],
				["maple_3", Vector3(-50.0, 0.0, 0.0), 1.6, 1.0],
				["palm", Vector3(50.0, 0.0, 0.0), 2.5, 1.15],
				["bush_fl", Vector3(-24.0, 0.0, 24.5), 0.2, 1.15],
				["bush_lg", Vector3(24.0, 0.0, 24.5), 1.4, 1.05],
			]:
				_spawn_safe_prop(str(oval_t[0]), oval_t[1] as Vector3, float(oval_t[2]), float(oval_t[3]), 3.5)


func _add_kenney_prop(res_path: String, pos: Vector3, yaw: float = 0.0, prop_scale: float = 1.0) -> bool:
	if not ResourceLoader.exists(res_path):
		return false
	var packed: PackedScene = load(res_path) as PackedScene
	if packed == null:
		return false
	var inst: Node = packed.instantiate()
	if inst is Node3D:
		var n3: Node3D = inst as Node3D
		n3.position = pos
		n3.rotation.y = yaw
		n3.scale = Vector3.ONE * prop_scale
		add_child(n3)
		return true
	inst.queue_free()
	return false


func _add_scenery_box(pos: Vector3, sz: Vector3, col: Color, emissive: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	mi.mesh = box
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.8
	if emissive:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.0
	mi.material_override = mat
	add_child(mi)


func _add_scenery_tree(pos: Vector3) -> void:
	if _add_kenney_prop(KENNEY_FOREST_PATH, pos + Vector3(0.0, -0.22, 0.0), fmod(absf(pos.x * 0.7 + pos.z * 0.3), TAU), 1.35):
		return
	_add_scenery_box(pos + Vector3(0.0, 1.3, 0.0), Vector3(0.75, 2.6, 0.75), Color(0.42, 0.28, 0.16, 1.0))
	_add_scenery_box(pos + Vector3(0.0, 3.5, 0.0), Vector3(3.0, 2.8, 3.0), Color(0.24, 0.58, 0.32, 1.0))


func _build_track() -> void:
	_track_path = Path3D.new()
	_track_path.name = "TrackPath"
	var curve := Curve3D.new()
	curve.bake_interval = 0.5

	var points: Array[Vector3] = _generate_track_points()
	for pt: Vector3 in points:
		curve.add_point(pt)
	curve.add_point(points[0])

	_track_path.curve = curve
	add_child(_track_path)

	var width: float = track_data.track_width if track_data != null else 7.0
	_build_road_mesh(curve, width)
	_build_start_finish_line(curve, width)


func _generate_track_points() -> Array[Vector3]:
	var shape: TrackData.LayoutShape = track_data.layout_shape if track_data != null else TrackData.LayoutShape.OVAL
	var points: Array[Vector3] = []

	if shape == TrackData.LayoutShape.SPEEDWAY:
		var straight_half: float = 34.0
		var turn_radius: float = 11.5
		for i: int in range(20):
			points.append(Vector3(lerpf(-straight_half, straight_half, float(i) / 20.0), 0.0, turn_radius))
		for i: int in range(20):
			var angle: float = lerpf(PI * 0.5, -PI * 0.5, float(i) / 20.0)
			points.append(Vector3(straight_half + cos(angle) * turn_radius, 0.0, sin(angle) * turn_radius))
		for i: int in range(20):
			points.append(Vector3(lerpf(straight_half, -straight_half, float(i) / 20.0), 0.0, -turn_radius))
		for i: int in range(20):
			var angle: float = lerpf(-PI * 0.5, -PI * 1.5, float(i) / 20.0)
			points.append(Vector3(-straight_half + cos(angle) * turn_radius, 0.0, sin(angle) * turn_radius))
		return points

	if shape == TrackData.LayoutShape.TECHNICAL:
		return _smooth_closed_waypoints([
			Vector3(-24.0, 0.0, 15.0),
			Vector3(-6.0, 0.0, 15.0),
			Vector3(4.0, 0.0, 7.0),
			Vector3(16.0, 0.0, 16.0),
			Vector3(31.0, 0.0, 12.0),
			Vector3(33.0, 0.0, -4.0),
			Vector3(21.0, 0.0, -16.0),
			Vector3(8.0, 0.0, -8.0),
			Vector3(-4.0, 0.0, -18.0),
			Vector3(-22.0, 0.0, -15.0),
			Vector3(-33.0, 0.0, -4.0),
			Vector3(-31.0, 0.0, 10.0),
		], 8)

	if shape == TrackData.LayoutShape.CHAMPIONSHIP_ARENA:
		return _smooth_closed_waypoints([
			Vector3(-30.0, 0.0, 19.0),
			Vector3(0.0, 0.0, 20.0),
			Vector3(30.0, 0.0, 18.0),
			Vector3(41.0, 0.0, 4.0),
			Vector3(33.0, 0.0, -15.0),
			Vector3(12.0, 0.0, -19.0),
			Vector3(0.0, 0.0, -9.0),
			Vector3(-16.0, 0.0, -20.0),
			Vector3(-37.0, 0.0, -13.0),
			Vector3(-41.0, 0.0, 6.0),
		], 10)

	# Padrão: OVAL
	for i: int in range(16):
		points.append(Vector3(lerpf(-OVAL_STRAIGHT_HALF, OVAL_STRAIGHT_HALF, float(i) / 16.0), 0.0, OVAL_TURN_RADIUS))
	for i: int in range(24):
		var angle: float = lerpf(PI * 0.5, -PI * 0.5, float(i) / 24.0)
		points.append(Vector3(OVAL_STRAIGHT_HALF + cos(angle) * OVAL_TURN_RADIUS, 0.0, sin(angle) * OVAL_TURN_RADIUS))
	for i: int in range(16):
		points.append(Vector3(lerpf(OVAL_STRAIGHT_HALF, -OVAL_STRAIGHT_HALF, float(i) / 16.0), 0.0, -OVAL_TURN_RADIUS))
	for i: int in range(24):
		var angle: float = lerpf(-PI * 0.5, -PI * 1.5, float(i) / 24.0)
		points.append(Vector3(-OVAL_STRAIGHT_HALF + cos(angle) * OVAL_TURN_RADIUS, 0.0, sin(angle) * OVAL_TURN_RADIUS))
	return points


func _smooth_closed_waypoints(waypoints: Array[Vector3], sub_steps: int) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var n: int = waypoints.size()
	for i: int in range(n):
		var p0: Vector3 = waypoints[(i - 1 + n) % n]
		var p1: Vector3 = waypoints[i]
		var p2: Vector3 = waypoints[(i + 1) % n]
		var p3: Vector3 = waypoints[(i + 2) % n]
		for s: int in range(sub_steps):
			var pt: Vector3 = _catmull_rom(p0, p1, p2, p3, float(s) / float(sub_steps))
			pt.y = 0.0
			pts.append(pt)
	return pts


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _build_road_mesh(curve: Curve3D, width: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var total_len: float = curve.get_baked_length()
	var half_w: float = width * 0.5

	for i: int in range(CURVE_SAMPLE_COUNT):
		var d0: float = (float(i) / float(CURVE_SAMPLE_COUNT)) * total_len
		var d1: float = (float(i + 1) / float(CURVE_SAMPLE_COUNT)) * total_len
		var xf0: Transform3D = curve.sample_baked_with_rotation(d0, true)
		var xf1: Transform3D = curve.sample_baked_with_rotation(d1, true)

		var l0: Vector3 = xf0.origin - xf0.basis.x * half_w + Vector3(0.0, 0.02, 0.0)
		var r0: Vector3 = xf0.origin + xf0.basis.x * half_w + Vector3(0.0, 0.02, 0.0)
		var l1: Vector3 = xf1.origin - xf1.basis.x * half_w + Vector3(0.0, 0.02, 0.0)
		var r1: Vector3 = xf1.origin + xf1.basis.x * half_w + Vector3(0.0, 0.02, 0.0)

		st.set_normal(Vector3.UP)
		st.add_vertex(l0)
		st.add_vertex(l1)
		st.add_vertex(r1)

		st.set_normal(Vector3.UP)
		st.add_vertex(l0)
		st.add_vertex(r1)
		st.add_vertex(r0)

	var road_mesh := MeshInstance3D.new()
	road_mesh.name = "RoadMesh"
	road_mesh.mesh = st.commit()
	var road_col: Color = track_data.road_color if track_data != null else Color(0.18, 0.19, 0.22, 1.0)
	var road_mat: StandardMaterial3D = PBRMaterialFactory.get_asphalt(road_col, Vector3(0.32, 0.32, 0.32))
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh.material_override = road_mat
	add_child(road_mesh)

	var curb_primary: Color = Color(1.0, 0.82, 0.2, 1.0) if is_championship else Color(0.9, 0.22, 0.2, 1.0)
	_build_zebra_curb(curve, half_w + 0.45, curb_primary, Color(0.95, 0.96, 0.98, 1.0))
	_build_zebra_curb(curve, -(half_w + 0.45), curb_primary, Color(0.95, 0.96, 0.98, 1.0))


func _build_zebra_curb(curve: Curve3D, lateral_offset: float, col_a: Color, col_b: Color) -> void:
	var st_a := SurfaceTool.new()
	var st_b := SurfaceTool.new()
	st_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)

	var total_len: float = curve.get_baked_length()
	var strip_half: float = 0.45

	for i: int in range(CURVE_SAMPLE_COUNT):
		var d0: float = (float(i) / float(CURVE_SAMPLE_COUNT)) * total_len
		var d1: float = (float(i + 1) / float(CURVE_SAMPLE_COUNT)) * total_len
		var xf0: Transform3D = curve.sample_baked_with_rotation(d0, true)
		var xf1: Transform3D = curve.sample_baked_with_rotation(d1, true)

		var l0: Vector3 = xf0.origin + xf0.basis.x * (lateral_offset - strip_half) + Vector3(0.0, 0.035, 0.0)
		var r0: Vector3 = xf0.origin + xf0.basis.x * (lateral_offset + strip_half) + Vector3(0.0, 0.035, 0.0)
		var l1: Vector3 = xf1.origin + xf1.basis.x * (lateral_offset - strip_half) + Vector3(0.0, 0.035, 0.0)
		var r1: Vector3 = xf1.origin + xf1.basis.x * (lateral_offset + strip_half) + Vector3(0.0, 0.035, 0.0)

		var target_st: SurfaceTool = st_a if (i % 2 == 0) else st_b
		target_st.set_normal(Vector3.UP)
		target_st.add_vertex(l0)
		target_st.add_vertex(l1)
		target_st.add_vertex(r1)
		target_st.set_normal(Vector3.UP)
		target_st.add_vertex(l0)
		target_st.add_vertex(r1)
		target_st.add_vertex(r0)

	for pair: Array in [[st_a, col_a], [st_b, col_b]]:
		var strip := MeshInstance3D.new()
		strip.mesh = (pair[0] as SurfaceTool).commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = pair[1] as Color
		mat.roughness = 0.88
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		strip.material_override = mat
		add_child(strip)


func _build_start_finish_line(curve: Curve3D, width: float) -> void:
	var xf: Transform3D = curve.sample_baked_with_rotation(0.0, true)
	var gate := Node3D.new()
	gate.name = "StartFinishGate"
	gate.transform = xf
	add_child(gate)

	# Faixa xadrez (2 fileiras x 8 quadrados)
	var cols: int = 8
	var tile_w: float = width / float(cols)
	for row: int in range(2):
		for col: int in range(cols):
			var sq := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(tile_w, 0.05, 0.65)
			sq.mesh = b
			var x_off: float = -width * 0.5 + tile_w * (float(col) + 0.5)
			var z_off: float = -0.325 + float(row) * 0.65
			sq.position = Vector3(x_off, 0.045, z_off)
			var mat := StandardMaterial3D.new()
			var is_white: bool = ((row + col) % 2 == 0)
			mat.albedo_color = Color(0.96, 0.96, 0.98, 1.0) if is_white else Color(0.08, 0.09, 0.12, 1.0)
			sq.material_override = mat
			gate.add_child(sq)

	# Pórtico de largada com faixa luminosa
	var pillar_x: float = width * 0.5 + 1.15
	for side: float in [-1.0, 1.0]:
		var p := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.55, 5.2, 0.55)
		p.mesh = pb
		p.position = Vector3(side * pillar_x, 2.6, 0.0)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.2, 0.24, 0.32, 1.0)
		p.material_override = pmat
		gate.add_child(p)

	var arch := MeshInstance3D.new()
	var ab := BoxMesh.new()
	ab.size = Vector3(width + 2.8, 1.1, 0.6)
	arch.mesh = ab
	arch.position = Vector3(0.0, 5.1, 0.0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.14, 0.18, 0.28, 1.0)
	amat.emission_enabled = true
	amat.emission = Color(1.0, 0.82, 0.22, 1.0) if is_championship else Color(0.24, 0.82, 1.0, 1.0)
	amat.emission_energy_multiplier = 0.9
	arch.material_override = amat
	gate.add_child(arch)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "RaceCamera"
	_camera.fov = 45.0
	var first_shot: Dictionary = DYNAMIC_SHOTS[0]
	_camera.position = first_shot["pos"]
	_camera_look_current = first_shot["target"]
	add_child(_camera)
	_camera.look_at(_camera_look_current, Vector3.UP)
	_camera.make_current()


func _rebuild_car_nodes() -> void:
	for follower: PathFollow3D in _car_followers:
		if is_instance_valid(follower):
			follower.queue_free()
	_car_followers.clear()
	_car_visual_roots.clear()
	_car_smoke_nodes.clear()
	_car_prev_yaw.clear()
	_car_vfx_nodes.clear()

	for state: RaceSimulation.CompetitorState in simulation.competitors:
		var follower := PathFollow3D.new()
		follower.name = "Follower_%s" % state.competitor_id
		follower.loop = true
		follower.rotation_mode = PathFollow3D.ROTATION_ORIENTED
		_track_path.add_child(follower)

		var bundle: Dictionary = CarMeshFactory.build_car_visual(state.car, true, state.is_player)
		var visual: Node3D = bundle["root"]
		visual.position = Vector3(state.lane_offset, 0.0, 0.0)
		follower.add_child(visual)

		var smoke: CPUParticles3D = _build_tire_smoke_emitter()
		visual.add_child(smoke)

		_car_followers.append(follower)
		_car_visual_roots.append(visual)
		_car_smoke_nodes.append(smoke)
		_car_prev_yaw.append(0.0)
		_car_vfx_nodes.append(bundle["vfx"])


func _build_tire_smoke_emitter() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "TireSmoke"
	p.position = Vector3(0.0, 0.24, 1.38)
	p.emitting = false
	p.amount = 14
	p.lifetime = 0.45
	p.local_coords = false
	p.direction = Vector3(0.0, 0.35, 1.0)
	p.spread = 24.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0.0, 1.2, 0.0)
	p.scale_amount_min = 0.45
	p.scale_amount_max = 1.05
	var quad := QuadMesh.new()
	quad.size = Vector2(0.85, 0.85)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.88, 0.9, 0.94, 0.48)
	if DisplayServer.get_name() != "headless" and ResourceLoader.exists(KENNEY_SMOKE_TEX):
		mat.albedo_texture = load(KENNEY_SMOKE_TEX) as Texture2D
	quad.material = mat
	p.mesh = quad
	return p


func _sync_car_transforms(delta: float = 0.0) -> void:
	if simulation == null:
		return
	var player_skidding: bool = false
	var player_boosting: bool = false
	var player_speed_ratio: float = 0.5
	for i: int in range(simulation.competitors.size()):
		if i >= _car_followers.size():
			break
		var state: RaceSimulation.CompetitorState = simulation.competitors[i]
		_car_followers[i].progress_ratio = simulation.get_lap_ratio(state)

		var yaw_now: float = _car_followers[i].rotation.y
		var yaw_rate: float = 0.0
		if delta > 0.0001 and i < _car_prev_yaw.size():
			yaw_rate = wrapf(yaw_now - _car_prev_yaw[i], -PI, PI) / delta
		if i < _car_prev_yaw.size():
			_car_prev_yaw[i] = yaw_now

		var has_boost: bool = state.has_active_effect_type(CardData.EffectType.TURBO) or state.has_active_effect_type(CardData.EffectType.FINAL_SURGE)
		var is_frozen: bool = state.has_active_effect_type(CardData.EffectType.FREEZE)
		var cornering_hard: bool = absf(yaw_rate) > 0.72 and not state.finished

		if i < _car_visual_roots.size() and delta > 0.0001:
			var vis: Node3D = _car_visual_roots[i]
			var target_roll: float = clampf(-yaw_rate * 0.14, -0.22, 0.22)
			var target_pitch: float = 0.06 if has_boost else (-0.04 if is_frozen else 0.0)
			vis.rotation.z = lerpf(vis.rotation.z, target_roll, minf(delta * 8.0, 1.0))
			vis.rotation.x = lerpf(vis.rotation.x, target_pitch, minf(delta * 8.0, 1.0))

		if i < _car_smoke_nodes.size():
			_car_smoke_nodes[i].emitting = (not state.finished and not simulation.race_finished) and (has_boost or cornering_hard)

		if state.is_player:
			player_boosting = has_boost
			player_skidding = cornering_hard or is_frozen
			player_speed_ratio = clampf(state.current_speed / 28.0, 0.15, 1.35)

	if AudioManager != null:
		AudioManager.set_race_engine(not simulation.race_finished and not _race_paused, player_speed_ratio, player_boosting, player_skidding)


func _sync_car_vfx() -> void:
	if simulation == null:
		return
	var pulse: float = 0.85 + 0.25 * sin(simulation.elapsed_time * 18.0)
	for i: int in range(simulation.competitors.size()):
		if i >= _car_vfx_nodes.size():
			break
		var state: RaceSimulation.CompetitorState = simulation.competitors[i]
		var vfx: Dictionary = _car_vfx_nodes[i]
		var turbo_node: MeshInstance3D = vfx["turbo"]
		var missile_node: MeshInstance3D = vfx["missile"]
		var freeze_node: MeshInstance3D = vfx["freeze"]
		var shield_node: MeshInstance3D = vfx["shield"]
		var recovery_node: MeshInstance3D = vfx["recovery"]
		var target_node: MeshInstance3D = vfx["target"]

		var has_boost: bool = state.has_active_effect_type(CardData.EffectType.TURBO) or state.has_active_effect_type(CardData.EffectType.FINAL_SURGE)
		turbo_node.visible = has_boost
		if has_boost:
			turbo_node.scale = Vector3(1.15 if state.has_active_effect_type(CardData.EffectType.FINAL_SURGE) else 1.0, 1.0, pulse)

		missile_node.visible = state.has_active_effect_type(CardData.EffectType.MISSILE)
		if missile_node.visible:
			missile_node.scale = Vector3.ONE * pulse

		freeze_node.visible = state.has_active_effect_type(CardData.EffectType.FREEZE)

		shield_node.visible = state.has_active_effect_type(CardData.EffectType.SHIELD)
		if shield_node.visible:
			shield_node.scale = Vector3.ONE * (0.96 + 0.06 * sin(simulation.elapsed_time * 8.0))

		recovery_node.visible = state.has_active_effect_type(CardData.EffectType.RECOVERY)
		if recovery_node.visible:
			recovery_node.scale = Vector3(pulse, 1.0, pulse)

		target_node.visible = (is_championship and i == selected_target_index and not state.finished and not simulation.race_finished)
		if target_node.visible:
			target_node.scale = Vector3.ONE * (0.94 + 0.1 * sin(simulation.elapsed_time * 10.0))


func _consume_new_events() -> void:
	if simulation == null:
		return
	while _last_seen_event_count < simulation.events.size():
		var ev: Dictionary = simulation.events[_last_seen_event_count]
		_last_seen_event_count += 1
		var color: Color = ev.get("accent_color", Color.WHITE)
		_show_toast(ev.get("message", ""), color)

		var actor_idx: int = int(ev.get("actor_index", -1))
		var target_idx: int = int(ev.get("target_index", -1))
		var etype: int = int(ev.get("effect_type", 0))
		if etype in [CardData.EffectType.MISSILE, CardData.EffectType.FREEZE] and actor_idx >= 0 and target_idx >= 0 and actor_idx != target_idx:
			_spawn_projectile(actor_idx, target_idx, color, etype == CardData.EffectType.MISSILE)
			if target_idx == 0 or actor_idx == 0:
				_camera_shake = maxf(_camera_shake, 0.45)
		elif etype == CardData.EffectType.FINAL_SURGE and actor_idx == 0:
			_camera_shake = maxf(_camera_shake, 0.35)

		if AudioManager != null:
			if ev.get("type", "") == "shield_blocked":
				AudioManager.play_sfx("shield", 1.25)
			else:
				match etype:
					CardData.EffectType.TURBO, CardData.EffectType.FINAL_SURGE:
						AudioManager.play_sfx("turbo")
					CardData.EffectType.MISSILE:
						AudioManager.play_sfx("missile")
					CardData.EffectType.FREEZE:
						AudioManager.play_sfx("freeze")
					CardData.EffectType.SHIELD:
						AudioManager.play_sfx("shield")
					CardData.EffectType.RECOVERY:
						AudioManager.play_sfx("recovery")


func _spawn_projectile(actor_idx: int, target_idx: int, color: Color, is_missile: bool) -> void:
	if actor_idx >= _car_followers.size() or target_idx >= _car_followers.size():
		return
	var proj := MeshInstance3D.new()
	if is_missile:
		var m := CapsuleMesh.new()
		m.radius = 0.28
		m.height = 1.25
		proj.mesh = m
	else:
		var s := SphereMesh.new()
		s.radius = 0.42
		s.height = 0.84
		proj.mesh = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.2
	proj.material_override = mat
	var start_pos: Vector3 = _car_followers[actor_idx].global_position + Vector3(0.0, 1.1, 0.0)
	proj.position = start_pos
	add_child(proj)

	_projectiles.append({
		"node": proj,
		"start": start_pos,
		"target_idx": target_idx,
		"color": color,
		"t": 0.0,
		"duration": 0.36,
	})


func _spawn_impact_burst(pos: Vector3, color: Color) -> void:
	if AudioManager != null:
		AudioManager.play_sfx("impact", 1.05)
	var burst := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.1
	sp.height = 2.2
	burst.mesh = sp
	burst.position = pos + Vector3(0.0, 0.9, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.72)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.5
	burst.material_override = mat
	add_child(burst)

	_bursts.append({
		"node": burst,
		"t": 0.0,
		"duration": 0.32,
	})


func _update_projectiles_and_bursts(delta: float) -> void:
	var active_proj: Array[Dictionary] = []
	for p: Dictionary in _projectiles:
		var node: MeshInstance3D = p["node"]
		if not is_instance_valid(node):
			continue
		p["t"] = float(p["t"]) + delta
		var ratio: float = clampf(float(p["t"]) / float(p["duration"]), 0.0, 1.0)
		var t_idx: int = int(p["target_idx"])
		var end_pos: Vector3 = _car_followers[t_idx].global_position + Vector3(0.0, 1.0, 0.0) if t_idx < _car_followers.size() else (p["start"] as Vector3)
		var pos: Vector3 = (p["start"] as Vector3).lerp(end_pos, ratio)
		pos.y += sin(ratio * PI) * 4.8
		node.position = pos
		node.rotate_x(delta * 14.0)
		if ratio >= 1.0:
			_spawn_impact_burst(end_pos, p["color"])
			node.queue_free()
		else:
			active_proj.append(p)
	_projectiles = active_proj

	var active_bursts: Array[Dictionary] = []
	for b: Dictionary in _bursts:
		var node: MeshInstance3D = b["node"]
		if not is_instance_valid(node):
			continue
		b["t"] = float(b["t"]) + delta
		var ratio: float = clampf(float(b["t"]) / float(b["duration"]), 0.0, 1.0)
		node.scale = Vector3.ONE * lerpf(0.6, 2.2, ratio)
		if ratio >= 1.0:
			node.queue_free()
		else:
			active_bursts.append(b)
	_bursts = active_bursts


func _show_toast(text: String, color: Color) -> void:
	if _lbl_toast == null or _toast_panel == null:
		return
	_lbl_toast.text = text
	_lbl_toast.modulate = color
	_toast_panel.visible = true
	_toast_timer = 2.8


func _update_toast(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false


func _update_camera(delta: float) -> void:
	if _camera == null:
		return

	var desired_pos: Vector3 = _camera.position
	var desired_target: Vector3 = _camera_look_current
	var lerp_speed: float = 3.2

	if camera_mode == CameraMode.DYNAMIC_BROADCAST:
		if simulation != null and not simulation.race_finished and _countdown_remaining <= 0.0:
			_dynamic_shot_timer += delta
			if _dynamic_shot_timer >= DYNAMIC_SHOT_DURATION:
				_dynamic_shot_timer = 0.0
				_dynamic_shot_index = (_dynamic_shot_index + 1) % DYNAMIC_SHOTS.size()
				_update_camera_label()

		var shot: Dictionary = DYNAMIC_SHOTS[_dynamic_shot_index]
		if shot["type"] == "fixed":
			var base_target: Vector3 = shot["target"]
			var base_pos: Vector3 = shot["pos"]
			var arena_scale: float = 1.15 if is_championship else 1.0
			desired_target = base_target
			desired_pos = base_target + (base_pos - base_target) * (camera_zoom * arena_scale)
			lerp_speed = 2.6
		else:
			var mid: Vector3 = _get_focus_midpoint()
			var shot_offset: Vector3 = shot["offset"]
			desired_target = mid
			desired_pos = mid + (shot_offset * camera_zoom)
			lerp_speed = 4.2
	elif not _car_followers.is_empty():
		var player_pos: Vector3 = _car_followers[0].global_position
		desired_target = player_pos + Vector3(0.0, 0.6, 0.0)
		desired_pos = player_pos + (LOCK_PLAYER_OFFSET * camera_zoom)
		lerp_speed = 6.5

	var weight: float = clampf(delta * lerp_speed, 0.0, 1.0)
	_camera.position = _camera.position.lerp(desired_pos, weight)
	_camera_look_current = _camera_look_current.lerp(desired_target, weight)

	if _camera_shake > 0.0:
		_camera_shake = maxf(_camera_shake - delta * 1.4, 0.0)
		var shake_offset := Vector3(
			sin(simulation.elapsed_time * 55.0) * _camera_shake * 0.55,
			cos(simulation.elapsed_time * 62.0) * _camera_shake * 0.45,
			0.0
		)
		_camera.look_at(_camera_look_current + shake_offset, Vector3.UP)
	else:
		_camera.look_at(_camera_look_current, Vector3.UP)


func _get_focus_midpoint() -> Vector3:
	if _car_followers.is_empty():
		return Vector3.ZERO
	if not is_championship:
		var sum := Vector3.ZERO
		for follower: PathFollow3D in _car_followers:
			sum += follower.global_position
		return sum / float(_car_followers.size())
	# Em campeonatos de 8 carros, acompanha o jogador e o alvo selecionado para manter leitura clara!
	var p_pos: Vector3 = _car_followers[0].global_position
	if selected_target_index > 0 and selected_target_index < _car_followers.size():
		return p_pos.lerp(_car_followers[selected_target_index].global_position, 0.35)
	return p_pos


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "RaceHUD"
	add_child(canvas)

	var hud_root := Control.new()
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.theme = UIThemeFactory.create_game_theme()
	canvas.add_child(hud_root)

	# 1. Barra superior de telemetria Street Rivals
	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 16.0
	top_panel.offset_top = 12.0
	top_panel.offset_right = -16.0
	top_panel.offset_bottom = 60.0
	top_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_hud_plate_style(20.0, 6.0))
	hud_root.add_child(top_panel)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 16)
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_panel.add_child(top_bar)

	var lap_group := HBoxContainer.new()
	lap_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lap_group.add_theme_constant_override("separation", 8)
	lap_group.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_bar.add_child(lap_group)
	lap_group.add_child(StreetRivalsTheme.make_icon("icon_missions.png", Vector2(24.0, 24.0)))

	_lbl_lap = Label.new()
	_lbl_lap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StreetRivalsTheme.apply_title_style(_lbl_lap, 21, Color.WHITE)
	lap_group.add_child(_lbl_lap)

	_lbl_pos = Label.new()
	_lbl_pos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_pos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StreetRivalsTheme.apply_title_style(_lbl_pos, 26, StreetRivalsTheme.GOLD)
	top_bar.add_child(_lbl_pos)

	var timer_group := HBoxContainer.new()
	timer_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_group.add_theme_constant_override("separation", 8)
	timer_group.alignment = BoxContainer.ALIGNMENT_END
	top_bar.add_child(timer_group)
	timer_group.add_child(StreetRivalsTheme.make_icon("icon_clock.png", Vector2(22.0, 22.0)))

	_lbl_timer = Label.new()
	_lbl_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	StreetRivalsTheme.apply_title_style(_lbl_timer, 22, StreetRivalsTheme.CREAM)
	timer_group.add_child(_lbl_timer)

	# 2. Banner de eventos ao vivo
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -290.0
	_toast_panel.offset_right = 290.0
	_toast_panel.offset_top = 68.0
	_toast_panel.offset_bottom = 110.0
	_toast_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_hud_plate_style(18.0, 6.0))
	_toast_panel.visible = false
	hud_root.add_child(_toast_panel)

	_lbl_toast = Label.new()
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_toast.add_theme_font_override("font", StreetRivalsTheme.get_font())
	_lbl_toast.add_theme_font_size_override("font_size", 18)
	_toast_panel.add_child(_lbl_toast)

	# 3. Classificação ao vivo (adapta altura para 8 carros)
	var info_panel := PanelContainer.new()
	info_panel.offset_left = 16.0
	info_panel.offset_top = 70.0
	info_panel.offset_right = 396.0
	info_panel.offset_bottom = 322.0 if is_championship else 188.0
	info_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_card_style(false, 16.0, 10.0))
	hud_root.add_child(info_panel)

	var info_col := VBoxContainer.new()
	info_col.add_theme_constant_override("separation", 6)
	info_panel.add_child(info_col)

	var stand_hdr := Label.new()
	stand_hdr.text = "CLASSIFICAÇÃO AO VIVO"
	stand_hdr.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	stand_hdr.add_theme_font_size_override("font_size", 16)
	stand_hdr.add_theme_color_override("font_color", StreetRivalsTheme.RED_LT)
	info_col.add_child(stand_hdr)
	info_col.add_child(HSeparator.new())

	_lbl_standings = Label.new()
	_lbl_standings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_standings.add_theme_font_size_override("font_size", 14)
	info_col.add_child(_lbl_standings)

	# 4. Painel superior-direito (cartas do rival ou alvo do campeonato)
	var rival_panel := PanelContainer.new()
	rival_panel.anchor_left = 1.0
	rival_panel.anchor_right = 1.0
	rival_panel.offset_left = -310.0
	rival_panel.offset_top = 70.0
	rival_panel.offset_right = -16.0
	rival_panel.offset_bottom = 198.0
	rival_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_card_style(false, 16.0, 10.0))
	hud_root.add_child(rival_panel)

	_lbl_rival_cards = Label.new()
	_lbl_rival_cards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_rival_cards.add_theme_font_size_override("font_size", 14)
	rival_panel.add_child(_lbl_rival_cards)

	# 4b. Minimapa 2D da Pista (canto direito abaixo do painel de rival)
	var minimap_panel := PanelContainer.new()
	minimap_panel.anchor_left = 1.0
	minimap_panel.anchor_right = 1.0
	minimap_panel.offset_left = -222.0
	minimap_panel.offset_top = 208.0
	minimap_panel.offset_right = -16.0
	minimap_panel.offset_bottom = 352.0
	minimap_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_card_style(false, 10.0, 8.0))
	hud_root.add_child(minimap_panel)

	var mm_col := VBoxContainer.new()
	mm_col.add_theme_constant_override("separation", 2)
	minimap_panel.add_child(mm_col)

	var mm_hdr := Label.new()
	mm_hdr.text = "TRAÇADO"
	mm_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mm_hdr.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	mm_hdr.add_theme_font_size_override("font_size", 13)
	mm_hdr.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
	mm_col.add_child(mm_hdr)

	_minimap = RaceMinimap.new()
	_minimap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_minimap.custom_minimum_size = Vector2(180.0, 106.0)
	if _track_path != null and _track_path.curve != null:
		_minimap.configure_from_curve(_track_path.curve)
	mm_col.add_child(_minimap)

	# 5. Contagem regressiva central (3... 2... 1... VAI!)
	_lbl_countdown = Label.new()
	_lbl_countdown.anchor_left = 0.5
	_lbl_countdown.anchor_right = 0.5
	_lbl_countdown.anchor_top = 0.5
	_lbl_countdown.anchor_bottom = 0.5
	_lbl_countdown.offset_left = -160.0
	_lbl_countdown.offset_right = 160.0
	_lbl_countdown.offset_top = -80.0
	_lbl_countdown.offset_bottom = 80.0
	_lbl_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_countdown.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	_lbl_countdown.add_theme_font_size_override("font_size", 104)
	_lbl_countdown.add_theme_color_override("font_color", StreetRivalsTheme.GOLD)
	_lbl_countdown.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.06, 1.0))
	_lbl_countdown.add_theme_constant_override("outline_size", 10)
	_lbl_countdown.add_theme_color_override("font_shadow_color", StreetRivalsTheme.RED_DK)
	_lbl_countdown.add_theme_constant_override("shadow_offset_x", 0)
	_lbl_countdown.add_theme_constant_override("shadow_offset_y", 5)
	_lbl_countdown.visible = false
	hud_root.add_child(_lbl_countdown)

	# 6. Painel de Pausa Offline (Esc)
	_pause_panel = PanelContainer.new()
	_pause_panel.z_index = 12
	_pause_panel.anchor_left = 0.5
	_pause_panel.anchor_right = 0.5
	_pause_panel.anchor_top = 0.5
	_pause_panel.anchor_bottom = 0.5
	_pause_panel.offset_left = -230.0
	_pause_panel.offset_right = 230.0
	_pause_panel.offset_top = -135.0
	_pause_panel.offset_bottom = 135.0
	_pause_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_modal_style(26.0, 22.0))
	_pause_panel.visible = false
	hud_root.add_child(_pause_panel)

	var pause_box := VBoxContainer.new()
	pause_box.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_box.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(pause_box)

	var pause_title := Label.new()
	pause_title.text = "CORRIDA PAUSADA"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	StreetRivalsTheme.apply_title_style(pause_title, 28, StreetRivalsTheme.GOLD)
	pause_box.add_child(pause_title)
	pause_box.add_child(HSeparator.new())

	var btn_resume := Button.new()
	btn_resume.text = "Retomar Corrida (Esc)"
	btn_resume.custom_minimum_size = Vector2(280.0, 46.0)
	btn_resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_resume.pressed.connect(func() -> void: _set_race_paused(false))
	pause_box.add_child(btn_resume)

	var btn_leave := Button.new()
	btn_leave.text = "Voltar para a Cidade" if campaign_mode else "Reiniciar Corrida"
	btn_leave.custom_minimum_size = Vector2(280.0, 46.0)
	btn_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_leave.pressed.connect(func() -> void:
		if campaign_mode:
			GameState.go_to_city()
		else:
			start_new_race()
	)
	pause_box.add_child(btn_leave)

	# 7. Painel central de resultado
	_result_panel = PanelContainer.new()
	_result_panel.z_index = 12
	_result_panel.anchor_left = 0.5
	_result_panel.anchor_right = 0.5
	_result_panel.anchor_top = 0.5
	_result_panel.anchor_bottom = 0.5
	_result_panel.offset_left = -330.0
	_result_panel.offset_right = 330.0
	_result_panel.offset_top = -205.0
	_result_panel.offset_bottom = 205.0
	_result_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_modal_style(26.0, 22.0))
	_result_panel.visible = false
	hud_root.add_child(_result_panel)

	var result_box := VBoxContainer.new()
	result_box.alignment = BoxContainer.ALIGNMENT_CENTER
	result_box.add_theme_constant_override("separation", 12)
	_result_panel.add_child(result_box)

	var res_hdr := Label.new()
	res_hdr.text = "RESULTADO DA CORRIDA"
	res_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	StreetRivalsTheme.apply_title_style(res_hdr, 26, StreetRivalsTheme.GOLD)
	result_box.add_child(res_hdr)
	result_box.add_child(HSeparator.new())

	_lbl_result = Label.new()
	_lbl_result.text = "Corrida em andamento..."
	_lbl_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_result.add_theme_font_size_override("font_size", 16)
	result_box.add_child(_lbl_result)

	var result_btns := HBoxContainer.new()
	result_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	result_btns.add_theme_constant_override("separation", 12)
	result_box.add_child(result_btns)

	if campaign_mode:
		var btn_city := Button.new()
		btn_city.text = "Voltar para a Cidade"
		btn_city.custom_minimum_size = Vector2(230.0, 46.0)
		btn_city.pressed.connect(func() -> void: GameState.go_to_city())
		result_btns.add_child(btn_city)
	else:
		var btn_restart_result := Button.new()
		btn_restart_result.text = "Correr Novamente (R)"
		btn_restart_result.custom_minimum_size = Vector2(210.0, 46.0)
		btn_restart_result.pressed.connect(start_new_race)
		result_btns.add_child(btn_restart_result)

		var btn_refill_result := Button.new()
		btn_refill_result.text = "Repor Estoque e Correr"
		btn_refill_result.custom_minimum_size = Vector2(220.0, 46.0)
		btn_refill_result.pressed.connect(_refill_stocks_and_restart)
		result_btns.add_child(btn_refill_result)

	# 8. Área inferior: 3 cartas táticas com arte real + barra de controles
	var bottom_vbox := VBoxContainer.new()
	bottom_vbox.anchor_left = 0.0
	bottom_vbox.anchor_right = 1.0
	bottom_vbox.anchor_top = 1.0
	bottom_vbox.anchor_bottom = 1.0
	bottom_vbox.offset_left = 16.0
	bottom_vbox.offset_right = -16.0
	bottom_vbox.offset_top = -176.0
	bottom_vbox.offset_bottom = -12.0
	bottom_vbox.add_theme_constant_override("separation", 8)
	hud_root.add_child(bottom_vbox)

	var cards_row := HBoxContainer.new()
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 14)
	bottom_vbox.add_child(cards_row)

	_card_buttons.clear()
	_card_visuals.clear()
	_card_title_labels.clear()
	_card_status_labels.clear()
	_card_last_ids.clear()
	for idx: int in range(3):
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(272.0, 108.0)
		cbtn.add_theme_stylebox_override("normal", StreetRivalsTheme.make_agenda_style(10.0, 6.0))
		cbtn.add_theme_stylebox_override("hover", StreetRivalsTheme.make_card_style(true, 10.0, 6.0))
		cbtn.add_theme_stylebox_override("pressed", StreetRivalsTheme.make_ninepatch_box("btn_pressed_9patch.png", 20.0, 10.0, 6.0))
		var captured_idx: int = idx
		cbtn.pressed.connect(func() -> void: _try_use_player_card(captured_idx))
		cards_row.add_child(cbtn)
		_card_buttons.append(cbtn)

		var inner_margin := MarginContainer.new()
		inner_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner_margin.add_theme_constant_override("margin_left", 8)
		inner_margin.add_theme_constant_override("margin_right", 10)
		inner_margin.add_theme_constant_override("margin_top", 6)
		inner_margin.add_theme_constant_override("margin_bottom", 6)
		inner_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cbtn.add_child(inner_margin)

		var inner_row := HBoxContainer.new()
		inner_row.add_theme_constant_override("separation", 10)
		inner_row.alignment = BoxContainer.ALIGNMENT_CENTER
		inner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_margin.add_child(inner_row)

		var cc := CollectibleCard.new()
		cc.set_card_width(66.0)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_row.add_child(cc)
		_card_visuals.append(cc)

		var card_info_col := VBoxContainer.new()
		card_info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_info_col.alignment = BoxContainer.ALIGNMENT_CENTER
		card_info_col.add_theme_constant_override("separation", 4)
		card_info_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_row.add_child(card_info_col)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 6)
		top_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_info_col.add_child(top_row)

		var key_pill := PanelContainer.new()
		key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_pill.add_theme_stylebox_override("panel", StreetRivalsTheme.make_keycap_style(6.0, 2.0))
		top_row.add_child(key_pill)

		var key_lbl := Label.new()
		key_lbl.text = str(idx + 1)
		key_lbl.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
		key_lbl.add_theme_font_size_override("font_size", 15)
		key_lbl.add_theme_color_override("font_color", StreetRivalsTheme.GOLD)
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_pill.add_child(key_lbl)

		var title_lbl := Label.new()
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
		title_lbl.add_theme_font_size_override("font_size", 19)
		title_lbl.add_theme_color_override("font_color", Color.WHITE)
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(title_lbl)
		_card_title_labels.append(title_lbl)

		var status_lbl := Label.new()
		status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status_lbl.add_theme_font_override("font", StreetRivalsTheme.get_font())
		status_lbl.add_theme_font_size_override("font_size", 14)
		status_lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM)
		status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_info_col.add_child(status_lbl)
		_card_status_labels.append(status_lbl)
		_card_last_ids.append("")

	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", StreetRivalsTheme.make_hud_plate_style(14.0, 6.0))
	bottom_vbox.add_child(bottom_panel)

	var bottom_bar := HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 10)
	bottom_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_panel.add_child(bottom_bar)

	if not campaign_mode:
		var btn_restart := Button.new()
		btn_restart.text = "Reiniciar (R)"
		btn_restart.pressed.connect(start_new_race)
		bottom_bar.add_child(btn_restart)

		var btn_refill := Button.new()
		btn_refill.text = "Repor Estoque"
		btn_refill.pressed.connect(_refill_stocks_and_restart)
		bottom_bar.add_child(btn_refill)

		_btn_bot_toggle = Button.new()
		_btn_bot_toggle.text = "Bot Rival: ON"
		_btn_bot_toggle.pressed.connect(_toggle_bot)
		bottom_bar.add_child(_btn_bot_toggle)
	else:
		var btn_pause := Button.new()
		btn_pause.text = "Pausa (Esc)"
		btn_pause.pressed.connect(func() -> void: _set_race_paused(true))
		bottom_bar.add_child(btn_pause)

	if is_championship:
		_btn_target = Button.new()
		_btn_target.text = "Trocar Alvo (T)"
		_btn_target.pressed.connect(_cycle_target)
		bottom_bar.add_child(_btn_target)

	var btn_cam := Button.new()
	btn_cam.text = "Travar Carro (C)"
	btn_cam.pressed.connect(_toggle_camera_mode)
	bottom_bar.add_child(btn_cam)

	var btn_next_angle := Button.new()
	btn_next_angle.text = "Ângulo (V)"
	btn_next_angle.pressed.connect(_next_dynamic_shot)
	bottom_bar.add_child(btn_next_angle)

	_lbl_camera = Label.new()
	_lbl_camera.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_camera.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_camera.add_theme_font_override("font", StreetRivalsTheme.get_font())
	_lbl_camera.add_theme_font_size_override("font_size", 15)
	_lbl_camera.add_theme_color_override("font_color", StreetRivalsTheme.CREAM_DK)
	bottom_bar.add_child(_lbl_camera)

	_update_camera_label()


func _update_camera_label() -> void:
	if _lbl_camera == null:
		return
	var cam_text: String = ""
	if camera_mode == CameraMode.DYNAMIC_BROADCAST:
		var shot_name: String = DYNAMIC_SHOTS[_dynamic_shot_index]["name"]
		cam_text = "Auto (%s)" % shot_name
	else:
		cam_text = "Travada no Carro"
	_lbl_camera.text = "Câmera: %s | Zoom: Scroll" % cam_text


func _update_hud() -> void:
	if simulation == null or simulation.competitors.is_empty():
		return

	var player: RaceSimulation.CompetitorState = simulation.competitors[0]
	var total_racers: int = simulation.competitors.size()
	_lbl_lap.text = "%s  |  VOLTA %d/%d" % [track_data.display_name, player.current_lap, track_data.total_laps]
	_lbl_pos.text = "POSIÇÃO: %dº / %d" % [player.placement, total_racers]
	_lbl_timer.text = "TEMPO %s" % _format_time(simulation.elapsed_time)

	var lines: Array[String] = []
	for state: RaceSimulation.CompetitorState in simulation.get_standings():
		var pct: float = simulation.get_total_progress_ratio(state) * 100.0
		var tag_self: String = "▶ " if state.is_player else ("🎯 " if (is_championship and state.index == selected_target_index) else "   ")
		var status_str: String = _format_time(state.finish_time) if state.finished else "V%d · %.0f%%" % [state.current_lap, pct]
		var fx_tags: Array[String] = []
		for eff: RaceSimulation.ActiveEffect in state.active_effects:
			fx_tags.append("%s" % eff.card_name.to_upper())
		var fx_str: String = "" if fx_tags.is_empty() else " [%s]" % ",".join(fx_tags)
		lines.append("%s%dº %s — %s%s" % [tag_self, state.placement, state.display_label, status_str, fx_str])
	_lbl_standings.text = "\n".join(lines)

	if is_championship:
		var target_name: String = "Nenhum"
		if selected_target_index > 0 and selected_target_index < simulation.competitors.size():
			var t_state: RaceSimulation.CompetitorState = simulation.competitors[selected_target_index]
			target_name = "%dº %s" % [t_state.placement, t_state.display_label]
		_lbl_rival_cards.text = "CAMPEONATO (8 CARROS)\nAlvo ofensivo [T]:\n🎯 %s\n\nPódio: 1º/2º/3º ganham prêmio maior!" % target_name
	elif simulation.competitors.size() > 1:
		var rival: RaceSimulation.CompetitorState = simulation.competitors[1]
		var r_lines: Array[String] = ["CARTAS DO RIVAL (%s):" % ("BOT ON" if bot_enabled else "BOT OFF")]
		for slot: RaceSimulation.CardSlotState in rival.card_slots:
			var r_state: String = "USADA" if slot.uses_this_race >= slot.card.max_uses_per_race else "Disp. (%d/%d)" % [slot.uses_this_race, slot.card.max_uses_per_race]
			r_lines.append("• %s — %s" % [slot.card.display_name, r_state])
		_lbl_rival_cards.text = "\n".join(r_lines)

	for i: int in range(_card_buttons.size()):
		var btn: Button = _card_buttons[i]
		if i >= player.card_slots.size():
			btn.visible = false
			continue
		btn.visible = true
		var slot: RaceSimulation.CardSlotState = player.card_slots[i]
		var state_tag: String = "PRONTO"
		var usable: bool = _countdown_remaining <= 0.0 and not _race_paused and simulation.can_use_card_slot(0, i, selected_target_index)
		if slot.stock_remaining <= 0:
			state_tag = "SEM ESTOQUE"
		elif slot.uses_this_race >= slot.card.max_uses_per_race:
			state_tag = "LIMITE %d/%d" % [slot.uses_this_race, slot.card.max_uses_per_race]
		elif slot.cooldown_remaining > 0.0:
			state_tag = "RECARGA %.1fs" % slot.cooldown_remaining
		elif slot.card.effect_type == CardData.EffectType.RECOVERY and not player.has_debuff():
			state_tag = "AGUARD. DEBUFF"
		elif slot.card.effect_type == CardData.EffectType.FINAL_SURGE and player.current_lap < track_data.total_laps:
			state_tag = "SÓ NA ÚLT. VOLTA"
		else:
			state_tag = "PRONTO (%d/%d)" % [slot.uses_this_race, slot.card.max_uses_per_race]

		var sig: String = "%s:%d" % [slot.card.id, slot.stock_remaining]
		if i < _card_visuals.size() and i < _card_last_ids.size():
			if _card_last_ids[i] != sig:
				_card_last_ids[i] = sig
				_card_visuals[i].setup_card(slot.card, -1)
			_card_visuals[i].set_dimmed(not usable)
		if i < _card_title_labels.size():
			_card_title_labels[i].text = "%s  ×%d" % [slot.card.display_name.to_upper(), slot.stock_remaining]
			_card_title_labels[i].add_theme_color_override("font_color", slot.card.accent_color.lightened(0.2) if usable else Color(0.68, 0.72, 0.78, 0.9))
		if i < _card_status_labels.size():
			_card_status_labels[i].text = state_tag
			_card_status_labels[i].add_theme_color_override("font_color", StreetRivalsTheme.GREEN if usable else StreetRivalsTheme.CREAM_DK)

		btn.tooltip_text = slot.card.description
		btn.modulate = Color.WHITE if usable else Color(0.76, 0.78, 0.84, 0.92)

	# Atualiza Minimapa 2D
	if _minimap != null:
		var dots: Array[Dictionary] = []
		for i: int in range(simulation.competitors.size()):
			if i >= _car_followers.size():
				break
			var st: RaceSimulation.CompetitorState = simulation.competitors[i]
			var p3: Vector3 = _car_followers[i].global_position
			dots.append({
				"pos": Vector2(p3.x, p3.z),
				"color": st.car.body_color,
				"is_player": st.is_player,
				"is_target": (is_championship and i == selected_target_index),
			})
		_minimap.update_racers(dots)

	# Resultado final
	if simulation.race_finished and not _result_panel.visible:
		var player_placement: int = player.placement
		var player_won: bool = (player_placement == 1)

		if campaign_mode and GameState != null:
			var used_cards: Dictionary = simulation.get_used_cards_summary(0)
			_campaign_outcome = GameState.complete_pending_race(player_placement, used_cards)
			_race_stock_committed = true
		else:
			_commit_player_stocks_if_needed()

		if AudioManager != null:
			AudioManager.play_sfx("victory" if player_won else "finish")

		var header: String = "CAMPEÃO! (1º LUGAR)" if (is_championship and player_won) else ("VITÓRIA!" if player_won else "CLASSIFICAÇÃO: %dº LUGAR" % player_placement)
		var summary: Array[String] = [header, ""]
		var standings: Array[RaceSimulation.CompetitorState] = simulation.get_standings()
		var show_limit: int = mini(standings.size(), 8)
		for idx: int in range(show_limit):
			var st: RaceSimulation.CompetitorState = standings[idx]
			summary.append("%dº %s — %s" % [st.placement, st.display_label, _format_time(st.finish_time)])

		if campaign_mode:
			var coins_earned: int = int(_campaign_outcome.get("coins_earned", 0))
			var trophy_line: String = "  🏆 NOVO TROFÉU DE CAMPEONATO!" if bool(_campaign_outcome.get("earned_new_trophy", false)) else ""
			summary.append("")
			summary.append("Recompensa: +%d moedas (Saldo: %d)%s" % [coins_earned, GameState.profile.coins, trophy_line])

		var spent_parts: Array[String] = []
		var kept_parts: Array[String] = []
		for slot: RaceSimulation.CardSlotState in player.card_slots:
			if slot.uses_this_race > 0:
				spent_parts.append("%s (-%d)" % [slot.card.display_name, slot.uses_this_race])
			else:
				kept_parts.append("%s (×%d)" % [slot.card.display_name, slot.stock_remaining])

		summary.append("Cartas gastas: %s" % ("nenhuma" if spent_parts.is_empty() else ", ".join(spent_parts)))
		summary.append("Preservadas: %s" % ("nenhuma" if kept_parts.is_empty() else ", ".join(kept_parts)))
		_lbl_result.text = "\n".join(summary)
		_result_panel.visible = true


func _format_time(seconds: float) -> String:
	var clamped: float = maxf(seconds, 0.0)
	var mins: int = int(floor(clamped / 60.0))
	var secs: float = fmod(clamped, 60.0)
	return "%02d:%05.2f" % [mins, secs]
