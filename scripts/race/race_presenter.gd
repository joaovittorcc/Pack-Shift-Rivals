class_name RacePresenter
extends Node3D

## Apresentação 3D + HUD da corrida greybox com cartas de habilidade (M1).
## Consome exclusivamente o estado da RaceSimulation; nenhuma regra de jogo vive aqui.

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
const TRACK_WIDTH: float = 7.0
const CURVE_SAMPLE_COUNT: int = 96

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
		"pos": Vector3(52.0, 56.0, 64.0),
		"target": Vector3(2.0, 0.0, 2.0),
	},
	{
		"name": "Vista de Cima",
		"type": "fixed",
		"pos": Vector3(0.0, 74.0, 42.0),
		"target": Vector3(0.0, 0.0, 2.0),
	},
	{
		"name": "Diagonal Esquerda",
		"type": "fixed",
		"pos": Vector3(-52.0, 56.0, 64.0),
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
var _campaign_rival: RivalData
var _campaign_outcome: Dictionary = {}

## Estoque temporário em sessão (usado apenas no modo sandbox M1).
var player_session_stocks: Array[int] = []
var _rival_cards: Array[CardData] = []
var _rival_card_stocks: Array[int] = []

var _dynamic_shot_index: int = 0
var _dynamic_shot_timer: float = 0.0
var _camera_look_current: Vector3 = Vector3(2.0, 0.0, 2.0)
var _last_seen_event_count: int = 0
var _toast_timer: float = 0.0
var _race_stock_committed: bool = false

var _track_path: Path3D
var _camera: Camera3D
var _car_followers: Array[PathFollow3D] = []
var _car_vfx_nodes: Array[Dictionary] = []

# Referências da HUD
var _lbl_lap: Label
var _lbl_pos: Label
var _lbl_timer: Label
var _lbl_standings: Label
var _lbl_rival_cards: Label
var _lbl_camera: Label
var _lbl_toast: Label
var _toast_panel: PanelContainer
var _card_buttons: Array[Button] = []
var _btn_bot_toggle: Button
var _result_panel: PanelContainer
var _lbl_result: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_configure_from_game_state_or_defaults()
	_build_environment()
	_build_oval_track()
	_build_camera()
	_build_hud()
	start_new_race()


func _configure_from_game_state_or_defaults() -> void:
	campaign_mode = false
	_campaign_rival = null
	_campaign_outcome.clear()
	_rival_cards.clear()
	_rival_card_stocks.clear()

	if GameState != null and not GameState.pending_race.is_empty():
		var req: Dictionary = GameState.pending_race
		var track: TrackData = GameState.catalog.get_track(req.get("track_id", ""))
		var player_car: CarData = GameState.catalog.get_car(req.get("player_car_id", ""))
		var rival: RivalData = GameState.catalog.get_rival(req.get("rival_id", ""))
		var rival_car: CarData = GameState.catalog.get_car(rival.car_id) if rival != null else null

		if track != null and player_car != null and rival != null and rival_car != null:
			campaign_mode = true
			_campaign_rival = rival
			bot_enabled = true
			track_data = track
			cars_data = [player_car, rival_car]

			cards_data.clear()
			player_session_stocks.clear()
			for cid: Variant in req.get("player_card_ids", []):
				var card: CardData = GameState.catalog.get_card(str(cid))
				if card != null:
					cards_data.append(card)
					player_session_stocks.append(GameState.profile.get_card_count(card.id))

			for idx: int in range(rival.card_ids.size()):
				var rc: CardData = GameState.catalog.get_card(rival.card_ids[idx])
				if rc != null:
					_rival_cards.append(rc)
					var st: int = rival.card_stocks[idx] if idx < rival.card_stocks.size() else 1
					_rival_card_stocks.append(st)
			return

	_load_defaults_if_needed()
	_reset_session_stocks()
	_rival_cards = cards_data.duplicate()
	_rival_card_stocks = RIVAL_STOCKS.duplicate()


func _physics_process(delta: float) -> void:
	if simulation == null:
		return
	simulation.advance_time(delta)
	_sync_car_transforms()
	_sync_car_vfx()
	_consume_new_events()
	_update_camera(delta)
	_update_toast(delta)
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		match key_event.keycode:
			KEY_R:
				if not campaign_mode:
					start_new_race()
			KEY_C:
				_toggle_camera_mode()
			KEY_V:
				_next_dynamic_shot()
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
	elif event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_zoom = clampf(camera_zoom - 0.08, 0.5, 1.8)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_zoom = clampf(camera_zoom + 0.08, 0.5, 1.8)


func start_new_race() -> void:
	if not campaign_mode:
		_commit_player_stocks_if_needed()

	simulation = RaceSimulation.new()
	simulation.setup(track_data, cars_data, 0)
	simulation.set_competitor_loadout(0, cards_data, player_session_stocks)
	if cars_data.size() > 1:
		simulation.set_competitor_loadout(1, _rival_cards, _rival_card_stocks)
	if bot_enabled:
		simulation.set_bot_controller(RaceBotController.new())

	_dynamic_shot_index = 0
	_dynamic_shot_timer = 0.0
	_last_seen_event_count = 0
	_race_stock_committed = false

	_rebuild_car_nodes()
	_sync_car_transforms()
	_sync_car_vfx()
	if _result_panel != null:
		_result_panel.visible = false
	_show_toast("Largada! Use teclas 1, 2 e 3 para ativar suas cartas.", Color(0.85, 0.92, 1.0, 1.0))
	_update_camera_label()
	_update_hud()


func _reset_session_stocks() -> void:
	player_session_stocks = INITIAL_PLAYER_STOCKS.duplicate()


func _refill_stocks_and_restart() -> void:
	_race_stock_committed = true
	_reset_session_stocks()
	start_new_race()
	_show_toast("Estoque reposto (Turbo ×4, Míssil ×3, Gelo ×2).", Color(0.55, 0.95, 0.65, 1.0))


func _commit_player_stocks_if_needed() -> void:
	if _race_stock_committed or simulation == null or simulation.competitors.is_empty():
		return
	var player: RaceSimulation.CompetitorState = simulation.competitors[0]
	for i: int in range(player.card_slots.size()):
		if i < player_session_stocks.size():
			player_session_stocks[i] = player.card_slots[i].stock_remaining
	_race_stock_committed = true


func _try_use_player_card(slot_index: int) -> void:
	if simulation == null:
		return
	var res: Dictionary = simulation.use_card(0, slot_index)
	if res.get("accepted", false):
		_consume_new_events()
		_update_hud()
	else:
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
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-52.0, 32.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.17, 0.22, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.72, 0.82, 1.0)
	env.ambient_light_energy = 0.55

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(220.0, 170.0)
	ground.mesh = plane
	ground.position = Vector3(0.0, -0.05, 0.0)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = track_data.ground_color if track_data != null else Color(0.24, 0.29, 0.26, 1.0)
	ground_mat.roughness = 0.95
	ground.material_override = ground_mat
	add_child(ground)


func _build_oval_track() -> void:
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

	_build_road_mesh(curve)
	_build_start_finish_line(curve)


func _generate_track_points() -> Array[Vector3]:
	var shape: TrackData.LayoutShape = track_data.layout_shape if track_data != null else TrackData.LayoutShape.OVAL
	var points: Array[Vector3] = []

	if shape == TrackData.LayoutShape.SPEEDWAY:
		# Avenida do Porto: retões bem longos e curvas mais fechadas nas pontas
		var straight_half: float = 34.0
		var turn_radius: float = 11.5
		for i: int in range(20):
			var t: float = float(i) / 20.0
			points.append(Vector3(lerpf(-straight_half, straight_half, t), 0.0, turn_radius))
		for i: int in range(20):
			var t: float = float(i) / 20.0
			var angle: float = lerpf(PI * 0.5, -PI * 0.5, t)
			points.append(Vector3(straight_half + cos(angle) * turn_radius, 0.0, sin(angle) * turn_radius))
		for i: int in range(20):
			var t: float = float(i) / 20.0
			points.append(Vector3(lerpf(straight_half, -straight_half, t), 0.0, -turn_radius))
		for i: int in range(20):
			var t: float = float(i) / 20.0
			var angle: float = lerpf(-PI * 0.5, -PI * 1.5, t)
			points.append(Vector3(-straight_half + cos(angle) * turn_radius, 0.0, sin(angle) * turn_radius))
		return points

	if shape == TrackData.LayoutShape.TECHNICAL:
		# Circuito Técnico da Praça: loop sinuoso fechado com chicanes e curvas fechadas
		var waypoints: Array[Vector3] = [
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
		]
		# Subdivisão Catmull-Rom simples para curvas fluidas sem quinas duras
		var n: int = waypoints.size()
		var sub_steps: int = 8
		for i: int in range(n):
			var p0: Vector3 = waypoints[(i - 1 + n) % n]
			var p1: Vector3 = waypoints[i]
			var p2: Vector3 = waypoints[(i + 1) % n]
			var p3: Vector3 = waypoints[(i + 2) % n]
			for s: int in range(sub_steps):
				var t: float = float(s) / float(sub_steps)
				var pt: Vector3 = _catmull_rom(p0, p1, p2, p3, t)
				pt.y = 0.0
				points.append(pt)
		return points

	# Padrão: OVAL
	var straight_steps: int = 16
	var turn_steps: int = 24
	for i: int in range(straight_steps):
		var t: float = float(i) / float(straight_steps)
		points.append(Vector3(lerpf(-OVAL_STRAIGHT_HALF, OVAL_STRAIGHT_HALF, t), 0.0, OVAL_TURN_RADIUS))
	for i: int in range(turn_steps):
		var t: float = float(i) / float(turn_steps)
		var angle: float = lerpf(PI * 0.5, -PI * 0.5, t)
		points.append(Vector3(OVAL_STRAIGHT_HALF + cos(angle) * OVAL_TURN_RADIUS, 0.0, sin(angle) * OVAL_TURN_RADIUS))
	for i: int in range(straight_steps):
		var t: float = float(i) / float(straight_steps)
		points.append(Vector3(lerpf(OVAL_STRAIGHT_HALF, -OVAL_STRAIGHT_HALF, t), 0.0, -OVAL_TURN_RADIUS))
	for i: int in range(turn_steps):
		var t: float = float(i) / float(turn_steps)
		var angle: float = lerpf(-PI * 0.5, -PI * 1.5, t)
		points.append(Vector3(-OVAL_STRAIGHT_HALF + cos(angle) * OVAL_TURN_RADIUS, 0.0, sin(angle) * OVAL_TURN_RADIUS))
	return points


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _build_road_mesh(curve: Curve3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var total_len: float = curve.get_baked_length()
	var half_w: float = TRACK_WIDTH * 0.5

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
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = track_data.road_color if track_data != null else Color(0.18, 0.19, 0.22, 1.0)
	road_mat.roughness = 0.85
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh.material_override = road_mat
	add_child(road_mesh)

	_build_border_strip(curve, half_w + 0.35, Color(0.76, 0.78, 0.82, 1.0))
	_build_border_strip(curve, -(half_w + 0.35), Color(0.76, 0.78, 0.82, 1.0))


func _build_border_strip(curve: Curve3D, lateral_offset: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total_len: float = curve.get_baked_length()
	var strip_half: float = 0.35

	for i: int in range(CURVE_SAMPLE_COUNT):
		var d0: float = (float(i) / float(CURVE_SAMPLE_COUNT)) * total_len
		var d1: float = (float(i + 1) / float(CURVE_SAMPLE_COUNT)) * total_len
		var xf0: Transform3D = curve.sample_baked_with_rotation(d0, true)
		var xf1: Transform3D = curve.sample_baked_with_rotation(d1, true)

		var l0: Vector3 = xf0.origin + xf0.basis.x * (lateral_offset - strip_half) + Vector3(0.0, 0.03, 0.0)
		var r0: Vector3 = xf0.origin + xf0.basis.x * (lateral_offset + strip_half) + Vector3(0.0, 0.03, 0.0)
		var l1: Vector3 = xf1.origin + xf1.basis.x * (lateral_offset - strip_half) + Vector3(0.0, 0.03, 0.0)
		var r1: Vector3 = xf1.origin + xf1.basis.x * (lateral_offset + strip_half) + Vector3(0.0, 0.03, 0.0)

		st.set_normal(Vector3.UP)
		st.add_vertex(l0)
		st.add_vertex(l1)
		st.add_vertex(r1)

		st.set_normal(Vector3.UP)
		st.add_vertex(l0)
		st.add_vertex(r1)
		st.add_vertex(r0)

	var strip := MeshInstance3D.new()
	strip.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	strip.material_override = mat
	add_child(strip)


func _build_start_finish_line(curve: Curve3D) -> void:
	var line := MeshInstance3D.new()
	line.name = "StartFinishLine"
	var box := BoxMesh.new()
	box.size = Vector3(TRACK_WIDTH, 0.05, 1.1)
	line.mesh = box
	var xf: Transform3D = curve.sample_baked_with_rotation(0.0, true)
	line.transform = xf
	line.position.y = 0.04
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.96, 0.96, 1.0)
	line.material_override = mat
	add_child(line)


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
	_car_vfx_nodes.clear()

	for state: RaceSimulation.CompetitorState in simulation.competitors:
		var follower := PathFollow3D.new()
		follower.name = "Follower_%s" % state.competitor_id
		follower.loop = true
		follower.rotation_mode = PathFollow3D.ROTATION_ORIENTED
		_track_path.add_child(follower)

		var visual_bundle: Dictionary = _create_placeholder_car(state.car)
		var visual: Node3D = visual_bundle["root"]
		visual.position = Vector3(state.lane_offset, 0.0, 0.0)
		follower.add_child(visual)

		_car_followers.append(follower)
		_car_vfx_nodes.append(visual_bundle["vfx"])


func _create_placeholder_car(car: CarData) -> Dictionary:
	var root := Node3D.new()
	root.name = "CarVisual_%s" % car.id

	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.35, 0.55, 2.75)
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.42, 0.0)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = car.body_color
	body_mat.roughness = 0.35
	body_mat.metallic = 0.25
	body.material_override = body_mat
	root.add_child(body)

	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.1, 0.42, 1.35)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0.0, 0.85, 0.12)
	var cabin_mat := StandardMaterial3D.new()
	cabin_mat.albedo_color = Color(0.12, 0.15, 0.2, 1.0)
	cabin_mat.roughness = 0.2
	cabin.material_override = cabin_mat
	root.add_child(cabin)

	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(1.15, 0.16, 0.14)
	nose.mesh = nose_mesh
	nose.position = Vector3(0.0, 0.48, -1.36)
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = Color(1.0, 0.95, 0.72, 1.0)
	nose_mat.emission_enabled = true
	nose_mat.emission = Color(1.0, 0.92, 0.65, 1.0)
	nose_mat.emission_energy_multiplier = 1.2
	nose.material_override = nose_mat
	root.add_child(nose)

	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.08, 0.08, 0.1, 1.0)
	wheel_mat.roughness = 0.9
	var wheel_positions: Array[Vector3] = [
		Vector3(-0.72, 0.24, -0.82),
		Vector3(0.72, 0.24, -0.82),
		Vector3(-0.72, 0.24, 0.82),
		Vector3(0.72, 0.24, 0.82),
	]
	for wpos: Vector3 in wheel_positions:
		var wheel := MeshInstance3D.new()
		var wmesh := CylinderMesh.new()
		wmesh.top_radius = 0.24
		wmesh.bottom_radius = 0.24
		wmesh.height = 0.22
		wheel.mesh = wmesh
		wheel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		wheel.position = wpos
		wheel.material_override = wheel_mat
		root.add_child(wheel)

	# --- VFX 3D de Cartas (visíveis apenas quando o efeito está ativo) ---
	# 1. Chama de Turbo atrás do carrinho (+Z)
	var vfx_turbo := MeshInstance3D.new()
	var flame_mesh := BoxMesh.new()
	flame_mesh.size = Vector3(0.95, 0.35, 2.2)
	vfx_turbo.mesh = flame_mesh
	vfx_turbo.position = Vector3(0.0, 0.45, 2.2)
	var turbo_mat := StandardMaterial3D.new()
	turbo_mat.albedo_color = Color(1.0, 0.6, 0.1, 0.95)
	turbo_mat.emission_enabled = true
	turbo_mat.emission = Color(1.0, 0.55, 0.05, 1.0)
	turbo_mat.emission_energy_multiplier = 3.0
	vfx_turbo.material_override = turbo_mat
	vfx_turbo.visible = false
	root.add_child(vfx_turbo)

	# 2. Alerta/Impacto de Míssil (halo vermelho acima do carro)
	var vfx_missile := MeshInstance3D.new()
	var missile_mesh := SphereMesh.new()
	missile_mesh.radius = 0.9
	missile_mesh.height = 1.8
	vfx_missile.mesh = missile_mesh
	vfx_missile.position = Vector3(0.0, 1.55, 0.0)
	var missile_mat := StandardMaterial3D.new()
	missile_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	missile_mat.albedo_color = Color(1.0, 0.18, 0.15, 0.65)
	missile_mat.emission_enabled = true
	missile_mat.emission = Color(1.0, 0.2, 0.15, 1.0)
	missile_mat.emission_energy_multiplier = 2.6
	vfx_missile.material_override = missile_mat
	vfx_missile.visible = false
	root.add_child(vfx_missile)

	# 3. Bloco translúcido de Congelamento em volta do carro
	var vfx_freeze := MeshInstance3D.new()
	var ice_mesh := BoxMesh.new()
	ice_mesh.size = Vector3(1.9, 1.35, 3.35)
	vfx_freeze.mesh = ice_mesh
	vfx_freeze.position = Vector3(0.0, 0.68, 0.0)
	var ice_mat := StandardMaterial3D.new()
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.albedo_color = Color(0.35, 0.9, 1.0, 0.5)
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.25, 0.82, 1.0, 1.0)
	ice_mat.emission_energy_multiplier = 1.8
	vfx_freeze.material_override = ice_mat
	vfx_freeze.visible = false
	root.add_child(vfx_freeze)

	# 4. Domo protetor do Escudo
	var vfx_shield := MeshInstance3D.new()
	var shield_mesh := SphereMesh.new()
	shield_mesh.radius = 1.95
	shield_mesh.height = 2.1
	vfx_shield.mesh = shield_mesh
	vfx_shield.position = Vector3(0.0, 0.72, 0.0)
	var shield_mat := StandardMaterial3D.new()
	shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_mat.albedo_color = Color(0.28, 0.94, 0.56, 0.34)
	shield_mat.emission_enabled = true
	shield_mat.emission = Color(0.25, 0.9, 0.55, 1.0)
	shield_mat.emission_energy_multiplier = 1.7
	vfx_shield.material_override = shield_mat
	vfx_shield.visible = false
	root.add_child(vfx_shield)

	# 5. Pulso de Recuperação
	var vfx_recovery := MeshInstance3D.new()
	var rec_mesh := CylinderMesh.new()
	rec_mesh.top_radius = 1.65
	rec_mesh.bottom_radius = 1.65
	rec_mesh.height = 0.25
	vfx_recovery.mesh = rec_mesh
	vfx_recovery.position = Vector3(0.0, 0.35, 0.0)
	var rec_mat := StandardMaterial3D.new()
	rec_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rec_mat.albedo_color = Color(0.86, 0.52, 1.0, 0.65)
	rec_mat.emission_enabled = true
	rec_mat.emission = Color(0.86, 0.52, 1.0, 1.0)
	rec_mat.emission_energy_multiplier = 2.4
	vfx_recovery.material_override = rec_mat
	vfx_recovery.visible = false
	root.add_child(vfx_recovery)

	return {
		"root": root,
		"vfx": {
			"turbo": vfx_turbo,
			"missile": vfx_missile,
			"freeze": vfx_freeze,
			"shield": vfx_shield,
			"recovery": vfx_recovery,
		},
	}


func _sync_car_transforms() -> void:
	if simulation == null:
		return
	for i: int in range(simulation.competitors.size()):
		if i >= _car_followers.size():
			break
		var state: RaceSimulation.CompetitorState = simulation.competitors[i]
		_car_followers[i].progress_ratio = simulation.get_lap_ratio(state)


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

		turbo_node.visible = state.has_active_effect_type(CardData.EffectType.TURBO)
		if turbo_node.visible:
			turbo_node.scale = Vector3(1.0, 1.0, pulse)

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


func _consume_new_events() -> void:
	if simulation == null:
		return
	while _last_seen_event_count < simulation.events.size():
		var ev: Dictionary = simulation.events[_last_seen_event_count]
		_last_seen_event_count += 1
		var color: Color = ev.get("accent_color", Color.WHITE)
		_show_toast(ev.get("message", ""), color)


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
		if simulation != null and not simulation.race_finished:
			_dynamic_shot_timer += delta
			if _dynamic_shot_timer >= DYNAMIC_SHOT_DURATION:
				_dynamic_shot_timer = 0.0
				_dynamic_shot_index = (_dynamic_shot_index + 1) % DYNAMIC_SHOTS.size()
				_update_camera_label()

		var shot: Dictionary = DYNAMIC_SHOTS[_dynamic_shot_index]
		if shot["type"] == "fixed":
			var base_target: Vector3 = shot["target"]
			var base_pos: Vector3 = shot["pos"]
			desired_target = base_target
			desired_pos = base_target + (base_pos - base_target) * camera_zoom
			lerp_speed = 2.6
		else:
			var mid: Vector3 = _get_peloton_midpoint()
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
	_camera.look_at(_camera_look_current, Vector3.UP)


func _get_peloton_midpoint() -> Vector3:
	if _car_followers.is_empty():
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for follower: PathFollow3D in _car_followers:
		sum += follower.global_position
	return sum / float(_car_followers.size())


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "RaceHUD"
	add_child(canvas)

	# 1. Barra superior (volta, posição, cronômetro)
	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 16.0
	top_panel.offset_top = 10.0
	top_panel.offset_right = -16.0
	top_panel.offset_bottom = 54.0
	canvas.add_child(top_panel)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 24)
	top_panel.add_child(top_bar)

	_lbl_lap = Label.new()
	_lbl_lap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_lbl_lap)

	_lbl_pos = Label.new()
	_lbl_pos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_pos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_lbl_pos)

	_lbl_timer = Label.new()
	_lbl_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_timer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_lbl_timer)

	# 2. Banner de eventos (ativação de cartas / alertas)
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -260.0
	_toast_panel.offset_right = 260.0
	_toast_panel.offset_top = 62.0
	_toast_panel.offset_bottom = 100.0
	_toast_panel.visible = false
	canvas.add_child(_toast_panel)

	_lbl_toast = Label.new()
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_lbl_toast)

	# 3. Painel superior-esquerdo (classificação + efeitos ativos)
	var info_panel := PanelContainer.new()
	info_panel.offset_left = 16.0
	info_panel.offset_top = 64.0
	info_panel.offset_right = 430.0
	info_panel.offset_bottom = 188.0
	canvas.add_child(info_panel)

	_lbl_standings = Label.new()
	_lbl_standings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_panel.add_child(_lbl_standings)

	# 4. Painel superior-direito (cartas conhecidas do rival)
	var rival_panel := PanelContainer.new()
	rival_panel.anchor_left = 1.0
	rival_panel.anchor_right = 1.0
	rival_panel.offset_left = -300.0
	rival_panel.offset_top = 64.0
	rival_panel.offset_right = -16.0
	rival_panel.offset_bottom = 188.0
	canvas.add_child(rival_panel)

	_lbl_rival_cards = Label.new()
	_lbl_rival_cards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rival_panel.add_child(_lbl_rival_cards)

	# 5. Painel central de resultado
	_result_panel = PanelContainer.new()
	_result_panel.anchor_left = 0.5
	_result_panel.anchor_right = 0.5
	_result_panel.anchor_top = 0.5
	_result_panel.anchor_bottom = 0.5
	_result_panel.offset_left = -280.0
	_result_panel.offset_right = 280.0
	_result_panel.offset_top = -140.0
	_result_panel.offset_bottom = 140.0
	_result_panel.visible = false
	canvas.add_child(_result_panel)

	var result_box := VBoxContainer.new()
	result_box.alignment = BoxContainer.ALIGNMENT_CENTER
	result_box.add_theme_constant_override("separation", 10)
	_result_panel.add_child(result_box)

	_lbl_result = Label.new()
	_lbl_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(_lbl_result)

	var result_btns := HBoxContainer.new()
	result_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	result_btns.add_theme_constant_override("separation", 12)
	result_box.add_child(result_btns)

	if campaign_mode:
		var btn_city := Button.new()
		btn_city.text = "Voltar para a Cidade"
		btn_city.custom_minimum_size = Vector2(220.0, 44.0)
		btn_city.pressed.connect(func() -> void: GameState.go_to_city())
		result_btns.add_child(btn_city)
	else:
		var btn_restart_result := Button.new()
		btn_restart_result.text = "Correr Novamente (R)"
		btn_restart_result.pressed.connect(start_new_race)
		result_btns.add_child(btn_restart_result)

		var btn_refill_result := Button.new()
		btn_refill_result.text = "Repor Estoque e Correr"
		btn_refill_result.pressed.connect(_refill_stocks_and_restart)
		result_btns.add_child(btn_refill_result)

	# 6. Área inferior: 3 botões de cartas + controles de câmera/teste
	var bottom_vbox := VBoxContainer.new()
	bottom_vbox.anchor_left = 0.0
	bottom_vbox.anchor_right = 1.0
	bottom_vbox.anchor_top = 1.0
	bottom_vbox.anchor_bottom = 1.0
	bottom_vbox.offset_left = 16.0
	bottom_vbox.offset_right = -16.0
	bottom_vbox.offset_top = -132.0
	bottom_vbox.offset_bottom = -10.0
	bottom_vbox.add_theme_constant_override("separation", 6)
	canvas.add_child(bottom_vbox)

	# Fileira dos 3 slots de cartas
	var cards_row := HBoxContainer.new()
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 14)
	bottom_vbox.add_child(cards_row)

	_card_buttons.clear()
	for idx: int in range(3):
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(230.0, 62.0)
		var captured_idx: int = idx
		cbtn.pressed.connect(func() -> void: _try_use_player_card(captured_idx))
		cards_row.add_child(cbtn)
		_card_buttons.append(cbtn)

	# Barra de utilidades
	var bottom_panel := PanelContainer.new()
	bottom_vbox.add_child(bottom_panel)

	var bottom_bar := HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 10)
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
		var btn_abort := Button.new()
		btn_abort.text = "Abandonar → Cidade"
		btn_abort.pressed.connect(func() -> void: GameState.go_to_city())
		bottom_bar.add_child(btn_abort)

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
	_lbl_lap.text = "%s  |  VOLTA %d/%d" % [track_data.display_name, player.current_lap, track_data.total_laps]
	_lbl_pos.text = "JOGADOR: %dº LUGAR" % player.placement
	_lbl_timer.text = "TEMPO %s" % _format_time(simulation.elapsed_time)

	# Telemetria / Classificação
	var lines: Array[String] = []
	for state: RaceSimulation.CompetitorState in simulation.get_standings():
		var pct: float = simulation.get_total_progress_ratio(state) * 100.0
		var status_str: String = "CHEGOU (%s)" % _format_time(state.finish_time) if state.finished else "V%d/%d · %.0f%% · %.1f m/s" % [state.current_lap, track_data.total_laps, pct, state.current_speed]
		var fx_tags: Array[String] = []
		for eff: RaceSimulation.ActiveEffect in state.active_effects:
			fx_tags.append("%s %.1fs" % [eff.card_name.to_upper(), eff.remaining_time])
		var fx_str: String = "" if fx_tags.is_empty() else " [%s]" % ", ".join(fx_tags)
		lines.append("%dº %s — %s%s" % [state.placement, state.car.display_name, status_str, fx_str])
	_lbl_standings.text = "\n".join(lines)

	# Cartas do Rival (visíveis ao jogador conforme decisão confirmada)
	if simulation.competitors.size() > 1:
		var rival: RaceSimulation.CompetitorState = simulation.competitors[1]
		var r_lines: Array[String] = ["CARTAS DO RIVAL (%s):" % ("BOT ON" if bot_enabled else "BOT OFF")]
		for slot: RaceSimulation.CardSlotState in rival.card_slots:
			var r_state: String = "USADA" if slot.uses_this_race >= slot.card.max_uses_per_race else "Disp. (%d/%d)" % [slot.uses_this_race, slot.card.max_uses_per_race]
			r_lines.append("• %s — %s" % [slot.card.display_name, r_state])
		_lbl_rival_cards.text = "\n".join(r_lines)

	# Botões das 3 cartas do jogador
	for i: int in range(_card_buttons.size()):
		var btn: Button = _card_buttons[i]
		if i >= player.card_slots.size():
			btn.visible = false
			continue
		btn.visible = true
		var slot: RaceSimulation.CardSlotState = player.card_slots[i]
		var state_tag: String = "PRONTO"
		var usable: bool = simulation.can_use_card_slot(0, i)
		if slot.stock_remaining <= 0:
			state_tag = "SEM ESTOQUE"
		elif slot.uses_this_race >= slot.card.max_uses_per_race:
			state_tag = "LIMITE %d/%d" % [slot.uses_this_race, slot.card.max_uses_per_race]
		elif slot.cooldown_remaining > 0.0:
			state_tag = "RECARGA %.1fs" % slot.cooldown_remaining
		elif slot.card.effect_type == CardData.EffectType.RECOVERY and not player.has_debuff():
			state_tag = "AGUARD. DEBUFF"
		else:
			state_tag = "PRONTO (%d/%d)" % [slot.uses_this_race, slot.card.max_uses_per_race]

		btn.text = "[%d] %s ×%d\n%s" % [i + 1, slot.card.display_name.to_upper(), slot.stock_remaining, state_tag]
		btn.tooltip_text = slot.card.description
		btn.modulate = slot.card.accent_color if usable else Color(0.55, 0.58, 0.62, 0.85)

	# Resultado final
	if simulation.race_finished and not _result_panel.visible:
		var winner: RaceSimulation.CompetitorState = simulation.get_winner()
		var player_won: bool = (winner != null and winner.index == 0)

		if campaign_mode and GameState != null:
			var used_cards: Dictionary = simulation.get_used_cards_summary(0)
			_campaign_outcome = GameState.complete_pending_race(player_won, used_cards)
			_race_stock_committed = true
		else:
			_commit_player_stocks_if_needed()

		var header: String = "VITÓRIA!" if player_won else "DERROTA"
		var summary: Array[String] = [
			header,
			"Vencedor: %s" % winner.car.display_name,
			"",
		]
		for state: RaceSimulation.CompetitorState in simulation.get_standings():
			summary.append("%dº %s — %s" % [state.placement, state.car.display_name, _format_time(state.finish_time)])

		if campaign_mode:
			var coins_earned: int = int(_campaign_outcome.get("coins_earned", 0))
			summary.append("")
			summary.append("Recompensa: +%d moedas (Saldo atual: %d)" % [coins_earned, GameState.profile.coins])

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
