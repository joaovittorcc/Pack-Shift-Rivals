class_name CityHubController
extends Node3D

## Hub 3D da cidadezinha em PRIMEIRA PESSOA (V1 completo):
## Sua Casa (Estante 3D + Troféus + Scanner), 3 Lojas distintas, Bar Rota 88,
## Praça de Campeonatos (8 carros), 3 Rivais de rua, tráfego e pedestres.

const WALK_SPEED: float = 8.5
const SPRINT_SPEED: float = 13.5
const BASE_MOUSE_SENSITIVITY: float = 0.0024
const EYE_HEIGHT: float = 1.72
const INTERACT_RADIUS: float = 5.0
const BOUNDS_MIN := Vector2(-34.0, -14.0)
const BOUNDS_MAX := Vector2(36.0, 22.0)

var _player: Node3D
var _camera: Camera3D
var _shelf_root: Node3D
var _trophy_root: Node3D
var _scanner_ring: MeshInstance3D
var _ui: CityUIController

var _interactables: Array[Dictionary] = []
var _active_interactable: Dictionary = {}
var _traffic_cars: Array[Dictionary] = []
var _pedestrians: Array[Dictionary] = []

var _yaw: float = -0.3
var _pitch: float = -0.05
var _walk_time: float = 0.0


func _ready() -> void:
	_build_environment()
	_build_street_and_plaza()
	_build_home_area()
	_build_three_shops()
	_build_bar_rota_88()
	_build_plaza_championship_stand()
	_build_street_rivals()
	_build_ambient_traffic_and_pedestrians()
	_build_player_first_person()
	_build_ui()
	refresh_home_shelf()
	_capture_mouse_if_allowed()
	if AudioManager != null:
		AudioManager.set_music_mode("city")


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	_update_ambient_life(delta)

	if _scanner_ring != null:
		_scanner_ring.rotate_y(delta * 1.4)

	var ui_blocking: bool = _ui != null and _ui.is_modal_open()
	if ui_blocking:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_active_interactable = {}
		if _ui != null:
			_ui.set_interact_prompt("")
			_ui.set_crosshair_visible(false)
	else:
		if _ui != null:
			_ui.set_crosshair_visible(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		_update_first_person_movement(delta)
		_update_nearest_interactable()


func _unhandled_input(event: InputEvent) -> void:
	if _ui != null and _ui.is_modal_open():
		if event is InputEventKey and event.pressed and not event.echo:
			if (event as InputEventKey).keycode == KEY_ESCAPE:
				_ui.close_all_modals()
				_capture_mouse_if_allowed()
		return

	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_capture_mouse_if_allowed()
			return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var sens_mult: float = GameState.settings.mouse_sensitivity if (GameState != null and GameState.settings != null) else 1.0
		var sens: float = BASE_MOUSE_SENSITIVITY * sens_mult
		_yaw -= motion.relative.x * sens
		_pitch = clampf(_pitch - motion.relative.y * sens, -1.15, 1.15)
		_apply_look_rotation()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = (event as InputEventKey).keycode
		if key == KEY_E and not _active_interactable.is_empty():
			_trigger_interactable(_active_interactable)
		elif key == KEY_TAB or key == KEY_I:
			if _ui != null:
				_ui.open_album()
		elif key == KEY_ESCAPE:
			if _ui != null:
				_ui.open_pause_menu()


func get_player_position() -> Vector3:
	return _player.global_position if _player != null else Vector3.ZERO


func recapture_mouse() -> void:
	_capture_mouse_if_allowed()


func _capture_mouse_if_allowed() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _ui == null or not _ui.is_modal_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_look_rotation() -> void:
	if _player != null:
		_player.rotation.y = _yaw
	if _camera != null:
		_camera.rotation.x = _pitch


func refresh_home_shelf() -> void:
	if _shelf_root == null:
		return
	for child: Node in _shelf_root.get_children():
		child.queue_free()
	if _trophy_root != null:
		for child: Node in _trophy_root.get_children():
			child.queue_free()

	if GameState == null or GameState.profile == null:
		return

	# Miniaturas 3D estilizadas na estante da casa (até 12 espaços, 4 colunas x 3 prateleiras)
	var slot_idx: int = 0
	for car: CarData in GameState.catalog.cars_list:
		if not GameState.profile.has_car(car.id):
			continue
		var col: int = slot_idx % 4
		var row: int = slot_idx / 4
		var visual: Node3D = CarMeshFactory.build_car_visual(car, false, false)["root"]
		visual.scale = Vector3.ONE * 0.25
		visual.rotation.y = PI * 0.5
		visual.position = Vector3(-1.35 + float(col) * 0.9, 0.35 + float(row) * 0.68, 0.0)
		_shelf_root.add_child(visual)
		slot_idx += 1

	# Troféus dourados de campeonatos conquistados exibidos sobre a mesa!
	if _trophy_root != null:
		for t_idx: int in range(GameState.profile.trophies.size()):
			var cup := MeshInstance3D.new()
			var cmesh := CylinderMesh.new()
			cmesh.top_radius = 0.18
			cmesh.bottom_radius = 0.1
			cmesh.height = 0.42
			cup.mesh = cmesh
			cup.position = Vector3(float(t_idx) * 0.48, 0.21, 0.0)
			var tmat := StandardMaterial3D.new()
			tmat.albedo_color = Color(1.0, 0.84, 0.2, 1.0)
			tmat.metallic = 0.8
			tmat.roughness = 0.2
			tmat.emission_enabled = true
			tmat.emission = Color(1.0, 0.78, 0.15, 1.0) * 0.35
			cup.material_override = tmat
			_trophy_root.add_child(cup)


func _trigger_interactable(item: Dictionary) -> void:
	if _ui == null:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if AudioManager != null:
		AudioManager.play_sfx("click")
	var kind: String = item.get("kind", "")
	match kind:
		"scanner":
			_ui.open_scanner()
		"shop":
			_ui.open_shop(item.get("shop_id", "shop_minibox"), item.get("shop_title", "LOJA"))
		"bar":
			_ui.open_bar_rivals()
		"championship":
			_ui.open_championships()
		"rival":
			_ui.open_rival_challenge(item.get("rival_id", "rival_corner_01"))


func _update_first_person_movement(delta: float) -> void:
	if _player == null or _camera == null:
		return
	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_vec.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_vec.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_vec.x -= 1.0

	if input_vec.length_squared() > 0.01:
		input_vec = input_vec.normalized()
		var forward: Vector3 = -_player.global_transform.basis.z
		forward.y = 0.0
		forward = forward.normalized()
		var right: Vector3 = _player.global_transform.basis.x
		right.y = 0.0
		right = right.normalized()

		var move_dir: Vector3 = (forward * input_vec.y + right * input_vec.x).normalized()
		var speed: float = SPRINT_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
		var next_pos: Vector3 = _player.position + move_dir * speed * delta
		next_pos.x = clampf(next_pos.x, BOUNDS_MIN.x, BOUNDS_MAX.x)
		next_pos.z = clampf(next_pos.z, BOUNDS_MIN.y, BOUNDS_MAX.y)
		_player.position = next_pos

		_walk_time += delta * (13.0 if speed > WALK_SPEED else 9.5)
		_camera.position.y = EYE_HEIGHT + sin(_walk_time) * 0.055
	else:
		_camera.position.y = lerpf(_camera.position.y, EYE_HEIGHT, clampf(delta * 10.0, 0.0, 1.0))


func _update_nearest_interactable() -> void:
	var best: Dictionary = {}
	var best_score: float = 999.0
	var ppos: Vector3 = _player.global_position
	var look_dir: Vector3 = -_camera.global_transform.basis.z

	for item: Dictionary in _interactables:
		var pos: Vector3 = item["pos"]
		var d: float = Vector2(ppos.x - pos.x, ppos.z - pos.z).length()
		var ring: MeshInstance3D = item.get("ring", null)
		if ring != null:
			ring.scale = Vector3.ONE * (1.15 if d < INTERACT_RADIUS else 0.95)
		if d < INTERACT_RADIUS:
			var to_item: Vector3 = (pos - ppos).normalized()
			var alignment: float = look_dir.dot(to_item)
			var score: float = d - alignment * 1.6
			if score < best_score:
				best_score = score
				best = item

	_active_interactable = best
	if _ui != null:
		if best.is_empty():
			_ui.set_interact_prompt("")
		else:
			_ui.set_interact_prompt("[E] %s" % best["label"])


func _update_ambient_life(delta: float) -> void:
	for entry: Dictionary in _traffic_cars:
		var node: Node3D = entry["node"]
		var dir: float = entry["dir"]
		var speed: float = entry["speed"]
		node.position.x += dir * speed * delta
		if dir > 0.0 and node.position.x > 46.0:
			node.position.x = -46.0
		elif dir < 0.0 and node.position.x < -46.0:
			node.position.x = 46.0

	for ped: Dictionary in _pedestrians:
		var node: Node3D = ped["node"]
		var t: float = float(ped["t"]) + delta * float(ped["speed"])
		ped["t"] = t
		var min_x: float = ped["min_x"]
		var max_x: float = ped["max_x"]
		var wave: float = (sin(t) + 1.0) * 0.5
		var next_x: float = lerpf(min_x, max_x, wave)
		var facing: float = PI * 0.5 if next_x >= node.position.x else -PI * 0.5
		node.position.x = next_x
		node.position.y = absf(sin(t * 9.0)) * 0.08
		node.rotation.y = facing


# --- Construção da Cidadezinha 3D ---

func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
	sun.light_energy = 1.38
	sun.light_color = Color(1.0, 0.97, 0.92, 1.0)
	sun.shadow_enabled = true
	add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.56, 0.9, 1.0)
	sky_mat.sky_horizon_color = Color(0.76, 0.89, 0.98, 1.0)
	sky_mat.ground_bottom_color = Color(0.25, 0.36, 0.25, 1.0)
	sky_mat.ground_horizon_color = Color(0.64, 0.78, 0.72, 1.0)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _build_street_and_plaza() -> void:
	_add_box("BaseGround", Vector3(0.0, -0.2, 4.0), Vector3(160.0, 0.4, 120.0), Color(0.28, 0.48, 0.28, 1.0))
	_add_box("SidewalkNorth", Vector3(0.0, 0.05, -3.0), Vector3(88.0, 0.14, 15.0), Color(0.54, 0.56, 0.6, 1.0))
	_add_box("CurbNorth", Vector3(0.0, 0.1, 4.3), Vector3(88.0, 0.2, 0.35), Color(0.42, 0.44, 0.48, 1.0))
	_add_box("MainRoad", Vector3(0.0, 0.0, 8.0), Vector3(104.0, 0.1, 8.0), Color(0.18, 0.19, 0.22, 1.0))
	for i: int in range(-12, 13):
		_add_box("RoadDash_%d" % i, Vector3(float(i) * 4.0, 0.06, 8.0), Vector3(2.0, 0.02, 0.24), Color(0.95, 0.85, 0.3, 1.0))

	# Faixas de pedestres (em frente à Praça e perto das Lojas)
	for cx: float in [-6.0, 14.0]:
		for stripe: int in range(-3, 4):
			_add_box("Crosswalk_%d_%d" % [int(cx), stripe], Vector3(cx, 0.065, 8.0 + float(stripe) * 0.95), Vector3(3.2, 0.02, 0.45), Color(0.84, 0.86, 0.88, 1.0))

	# Postes de iluminação estilizados ao longo das duas calçadas
	for lx: float in [-28.0, -14.0, 2.0, 18.0, 32.0]:
		_add_lamppost(Vector3(lx, 0.0, 3.8))
		_add_lamppost(Vector3(lx, 0.0, 12.2))

	# Calçada sul + Praça Central + Bancos
	_add_box("SidewalkSouth", Vector3(0.0, 0.05, 16.5), Vector3(88.0, 0.14, 10.0), Color(0.52, 0.54, 0.58, 1.0))
	_add_box("CurbSouth", Vector3(0.0, 0.1, 11.7), Vector3(88.0, 0.2, 0.35), Color(0.42, 0.44, 0.48, 1.0))
	_add_box("PlazaTile", Vector3(-6.0, 0.09, 17.5), Vector3(20.0, 0.08, 8.2), Color(0.7, 0.65, 0.56, 1.0))
	_add_box("PlazaFountainBase", Vector3(-6.0, 0.45, 18.6), Vector3(3.4, 0.7, 3.4), Color(0.68, 0.72, 0.76, 1.0))
	_add_box("PlazaWater", Vector3(-6.0, 0.82, 18.6), Vector3(2.7, 0.12, 2.7), Color(0.25, 0.78, 0.98, 1.0), true)
	# Bancos da praça
	_add_box("BenchLeft", Vector3(-11.5, 0.42, 18.4), Vector3(2.2, 0.35, 0.75), Color(0.48, 0.3, 0.18, 1.0))
	_add_box("BenchRight", Vector3(-0.5, 0.42, 18.4), Vector3(2.2, 0.35, 0.75), Color(0.48, 0.3, 0.18, 1.0))

	for tree_pos: Vector3 in [
		Vector3(-32.0, 0.0, -4.0),
		Vector3(-12.0, 0.0, -8.5),
		Vector3(10.0, 0.0, -8.5),
		Vector3(32.0, 0.0, -8.5),
		Vector3(-21.0, 0.0, 19.5),
		Vector3(7.0, 0.0, 19.5),
		Vector3(31.0, 0.0, 19.5),
	]:
		_add_stylized_tree(tree_pos)


func _add_lamppost(pos: Vector3) -> void:
	_add_box("LampPole_%d_%d" % [int(pos.x), int(pos.z)], pos + Vector3(0.0, 2.4, 0.0), Vector3(0.22, 4.8, 0.22), Color(0.24, 0.27, 0.32, 1.0))
	_add_box("LampBulb_%d_%d" % [int(pos.x), int(pos.z)], pos + Vector3(0.0, 4.9, 0.0), Vector3(0.62, 0.38, 0.62), Color(1.0, 0.95, 0.76, 1.0), true)


func _build_home_area() -> void:
	var home_root := Node3D.new()
	home_root.name = "PlayerHome"
	home_root.position = Vector3(-22.0, 0.0, -5.0)
	add_child(home_root)

	_add_box_to(home_root, "Floor", Vector3(0.0, 0.12, 0.0), Vector3(10.2, 0.12, 7.6), Color(0.68, 0.54, 0.4, 1.0))
	_add_box_to(home_root, "BackWall", Vector3(0.0, 2.1, -3.7), Vector3(10.2, 4.0, 0.35), Color(0.92, 0.89, 0.82, 1.0))
	_add_box_to(home_root, "LeftWall", Vector3(-4.9, 2.1, 0.0), Vector3(0.35, 4.0, 7.6), Color(0.88, 0.85, 0.78, 1.0))
	_add_box_to(home_root, "RightWall", Vector3(4.9, 2.1, 0.0), Vector3(0.35, 4.0, 7.6), Color(0.88, 0.85, 0.78, 1.0))
	_add_box_to(home_root, "Roof", Vector3(0.0, 4.2, 0.0), Vector3(10.8, 0.35, 8.2), Color(0.32, 0.44, 0.62, 1.0))

	_add_box_to(home_root, "Desk", Vector3(-1.8, 0.6, -2.1), Vector3(4.0, 0.9, 1.4), Color(0.42, 0.3, 0.22, 1.0))
	_add_box_to(home_root, "Monitor", Vector3(-2.6, 1.5, -2.3), Vector3(1.4, 0.9, 0.18), Color(0.12, 0.15, 0.2, 1.0))
	_add_box_to(home_root, "ScreenGlow", Vector3(-2.6, 1.5, -2.18), Vector3(1.2, 0.72, 0.05), Color(0.2, 0.78, 1.0, 1.0), true)

	_add_box_to(home_root, "ScannerPad", Vector3(-0.7, 1.12, -2.0), Vector3(1.2, 0.14, 1.0), Color(0.18, 0.22, 0.28, 1.0))
	_scanner_ring = _add_box_to(home_root, "ScannerBeam", Vector3(-0.7, 1.24, -2.0), Vector3(0.95, 0.08, 0.75), Color(0.25, 0.92, 1.0, 1.0), true)

	_trophy_root = Node3D.new()
	_trophy_root.name = "TrophyDisplay"
	_trophy_root.position = Vector3(-3.3, 1.06, -1.8)
	home_root.add_child(_trophy_root)

	_add_box_to(home_root, "ShelfBack", Vector3(2.4, 1.45, -3.05), Vector3(4.2, 2.5, 0.35), Color(0.28, 0.2, 0.14, 1.0))
	for plank_row: int in range(3):
		_add_box_to(home_root, "ShelfPlank_%d" % plank_row, Vector3(2.4, 0.52 + float(plank_row) * 0.68, -2.65), Vector3(4.1, 0.08, 0.65), Color(0.56, 0.4, 0.26, 1.0))
	_shelf_root = Node3D.new()
	_shelf_root.name = "MiniaturesDisplay"
	_shelf_root.position = Vector3(2.4, 0.22, -2.62)
	home_root.add_child(_shelf_root)

	_add_floating_label(home_root, "SUA CASA\n(Computador, Scanner & Estante)", Vector3(0.0, 4.9, 2.5), Color(0.45, 0.88, 1.0, 1.0))

	var interact_pos := Vector3(-22.0, 0.0, -1.8)
	var ring: MeshInstance3D = _add_interact_ring(interact_pos, Color(0.25, 0.85, 1.0, 1.0))
	_interactables.append({
		"kind": "scanner",
		"label": "Usar Scanner & Computador (Casa)",
		"pos": interact_pos,
		"ring": ring,
	})


func _build_three_shops() -> void:
	var shops: Array[Dictionary] = [
		{
			"shop_id": "shop_minibox",
			"title": "LOJA 1 — MINIBOX CLÁSSICA",
			"label": "LOJA 1: MINIBOX\n(Pacotes Série 1 & Cartas)",
			"prompt": "Entrar na Loja 1 (MiniBox Clássica)",
			"pos": Vector3(-3.0, 0.0, -5.5),
			"wall": Color(0.96, 0.91, 0.84, 1.0),
			"awning": Color(0.92, 0.32, 0.24, 1.0),
			"accent": Color(1.0, 0.78, 0.28, 1.0),
		},
		{
			"shop_id": "shop_garagem",
			"title": "LOJA 2 — GARAGEM TURBO PRO",
			"label": "LOJA 2: GARAGEM TURBO\n(Classes B/A & Cartas Pro)",
			"prompt": "Entrar na Loja 2 (Garagem Turbo Pro)",
			"pos": Vector3(11.0, 0.0, -5.5),
			"wall": Color(0.22, 0.26, 0.34, 1.0),
			"awning": Color(0.18, 0.68, 0.96, 1.0),
			"accent": Color(0.32, 0.85, 1.0, 1.0),
		},
		{
			"shop_id": "shop_boutique",
			"title": "LOJA 3 — BOUTIQUE COLECIONADOR",
			"label": "LOJA 3: BOUTIQUE\n(Cofre Raro / Épico / Lendário)",
			"prompt": "Entrar na Loja 3 (Boutique Colecionador)",
			"pos": Vector3(25.0, 0.0, -5.5),
			"wall": Color(0.24, 0.18, 0.3, 1.0),
			"awning": Color(0.96, 0.76, 0.18, 1.0),
			"accent": Color(1.0, 0.84, 0.25, 1.0),
		},
	]

	for s: Dictionary in shops:
		var root := Node3D.new()
		root.name = "Shop_%s" % s["shop_id"]
		root.position = s["pos"]
		add_child(root)

		_add_box_to(root, "Body", Vector3(0.0, 2.3, 0.0), Vector3(9.4, 4.4, 6.2), s["wall"])
		_add_box_to(root, "Awning", Vector3(0.0, 3.1, 3.4), Vector3(9.8, 0.45, 1.6), s["awning"])
		_add_box_to(root, "Window", Vector3(-2.1, 1.5, 3.15), Vector3(3.2, 1.8, 0.12), s["accent"], true)
		_add_box_to(root, "Door", Vector3(2.1, 1.3, 3.15), Vector3(1.8, 2.4, 0.12), Color(0.16, 0.18, 0.24, 1.0))
		_add_box_to(root, "Sign", Vector3(0.0, 4.8, 3.0), Vector3(6.8, 1.0, 0.35), Color(0.12, 0.14, 0.2, 1.0))

		_add_floating_label(root, s["label"], Vector3(0.0, 5.9, 3.3), s["accent"])

		var interact_pos: Vector3 = (s["pos"] as Vector3) + Vector3(0.0, 0.0, 5.4)
		var ring: MeshInstance3D = _add_interact_ring(interact_pos, s["accent"])
		_interactables.append({
			"kind": "shop",
			"shop_id": s["shop_id"],
			"shop_title": s["title"],
			"label": s["prompt"],
			"pos": interact_pos,
			"ring": ring,
		})


func _build_bar_rota_88() -> void:
	var bar_pos := Vector3(22.0, 0.0, 18.0)
	var bar := Node3D.new()
	bar.name = "BarRota88"
	bar.position = bar_pos
	add_child(bar)

	_add_box_to(bar, "Body", Vector3(0.0, 2.3, 0.0), Vector3(11.0, 4.4, 6.2), Color(0.28, 0.16, 0.16, 1.0))
	_add_box_to(bar, "NeonStrip", Vector3(0.0, 3.6, -3.15), Vector3(9.4, 0.32, 0.16), Color(1.0, 0.35, 0.52, 1.0), true)
	_add_box_to(bar, "Door", Vector3(0.0, 1.3, -3.15), Vector3(2.2, 2.5, 0.14), Color(0.15, 0.12, 0.14, 1.0))
	_add_floating_label(bar, "BAR ROTA 88\n(Rivais Classes C, B & A)", Vector3(0.0, 5.4, -3.0), Color(1.0, 0.45, 0.62, 1.0))

	var interact_pos: Vector3 = bar_pos + Vector3(0.0, 0.0, -5.0)
	var ring: MeshInstance3D = _add_interact_ring(interact_pos, Color(1.0, 0.4, 0.58, 1.0))
	_interactables.append({
		"kind": "bar",
		"label": "Entrar no Bar Rota 88 (Desafiantes C / B / A)",
		"pos": interact_pos,
		"ring": ring,
	})


func _build_plaza_championship_stand() -> void:
	var stand_pos := Vector3(-6.0, 0.0, 14.5)
	_add_box("ChampArchLeft", stand_pos + Vector3(-2.6, 2.2, 0.0), Vector3(0.45, 4.4, 0.45), Color(1.0, 0.84, 0.22, 1.0))
	_add_box("ChampArchRight", stand_pos + Vector3(2.6, 2.2, 0.0), Vector3(0.45, 4.4, 0.45), Color(1.0, 0.84, 0.22, 1.0))
	_add_box("ChampBanner", stand_pos + Vector3(0.0, 4.2, 0.0), Vector3(5.8, 0.9, 0.4), Color(0.18, 0.22, 0.34, 1.0), true)
	_add_floating_label(self, "PRAÇA DE CAMPEONATOS\n(8 Carrinhos na Arena · Troféus!)", stand_pos + Vector3(0.0, 5.4, 0.0), Color(1.0, 0.88, 0.28, 1.0))

	var interact_pos: Vector3 = stand_pos + Vector3(0.0, 0.0, -1.4)
	var ring: MeshInstance3D = _add_interact_ring(interact_pos, Color(1.0, 0.84, 0.22, 1.0))
	_interactables.append({
		"kind": "championship",
		"label": "Inscrever-se nos Campeonatos (8 Carrinhos)",
		"pos": interact_pos,
		"ring": ring,
	})


func _build_street_rivals() -> void:
	var rival_spots: Array[Dictionary] = [
		{
			"rival_id": "rival_corner_01",
			"pos": Vector3(-13.0, 0.0, 1.8),
			"yaw": 0.35,
			"label": "LUCAS DA ESQUINA\n(Oval · Classe B)",
			"prompt": "Desafiar Lucas (Circuito Oval)",
			"color": Color(0.95, 0.32, 0.24, 1.0),
		},
		{
			"rival_id": "rival_port_02",
			"pos": Vector3(9.5, 0.0, 14.5),
			"yaw": PI,
			"label": "MARINA DO PORTO\n(Velocidade · Classe B)",
			"prompt": "Desafiar Marina (Avenida do Porto)",
			"color": Color(0.24, 0.74, 1.0, 1.0),
		},
		{
			"rival_id": "rival_tech_03",
			"pos": Vector3(-17.5, 0.0, 15.0),
			"yaw": PI * 0.8,
			"label": "KAIO DA PRAÇA\n(Curvas · Classe B)",
			"prompt": "Desafiar Kaio (Circuito Técnico)",
			"color": Color(0.76, 0.42, 1.0, 1.0),
		},
	]

	for spot: Dictionary in rival_spots:
		var pos: Vector3 = spot["pos"]
		var color: Color = spot["color"]
		var npc := _create_character_mesh(color, Color(0.15, 0.16, 0.2, 1.0))
		npc.name = "NPC_%s" % spot["rival_id"]
		npc.position = pos
		npc.rotation.y = spot["yaw"]
		add_child(npc)

		_add_box("Pedestal_%s" % spot["rival_id"], pos + Vector3(1.6, 0.35, -0.3), Vector3(1.5, 0.7, 1.5), Color(0.22, 0.24, 0.28, 1.0))
		if GameState != null:
			var r_data: RivalData = GameState.catalog.get_rival(spot["rival_id"])
			var r_car: CarData = GameState.catalog.get_car(r_data.car_id) if r_data != null else null
			if r_car != null:
				var mini: Node3D = CarMeshFactory.build_car_visual(r_car, false, false)["root"]
				mini.scale = Vector3.ONE * 0.42
				mini.position = pos + Vector3(1.6, 0.72, -0.3)
				mini.rotation.y = spot["yaw"] + 0.6
				add_child(mini)

		_add_floating_label(self, spot["label"], pos + Vector3(0.0, 3.1, 0.0), color)

		var ring_pos: Vector3 = pos + Vector3(0.0, 0.0, -1.3 if pos.z > 10.0 else 1.3)
		var ring: MeshInstance3D = _add_interact_ring(ring_pos, color)
		_interactables.append({
			"kind": "rival",
			"rival_id": spot["rival_id"],
			"label": spot["prompt"],
			"pos": ring_pos,
			"ring": ring,
		})


func _build_ambient_traffic_and_pedestrians() -> void:
	var traffic_configs: Array[Dictionary] = [
		{"x": -30.0, "z": 6.2, "dir": 1.0, "speed": 7.8, "color": Color(0.22, 0.56, 0.86, 1.0)},
		{"x": 28.0, "z": 9.8, "dir": -1.0, "speed": 8.4, "color": Color(0.9, 0.76, 0.24, 1.0)},
		{"x": 5.0, "z": 6.2, "dir": 1.0, "speed": 6.9, "color": Color(0.84, 0.36, 0.32, 1.0)},
	]
	for idx: int in range(traffic_configs.size()):
		var cfg: Dictionary = traffic_configs[idx]
		var car := Node3D.new()
		car.name = "StreetCar_%d" % idx
		car.position = Vector3(cfg["x"], 0.1, cfg["z"])
		_add_box_to(car, "Body", Vector3(0.0, 0.5, 0.0), Vector3(3.4, 0.75, 1.7), cfg["color"])
		_add_box_to(car, "Roof", Vector3(0.0, 1.05, 0.0), Vector3(1.8, 0.55, 1.45), Color(0.16, 0.18, 0.22, 1.0))
		add_child(car)
		cfg["node"] = car
		_traffic_cars.append(cfg)

	var ped_configs: Array[Dictionary] = [
		{"min_x": -10.0, "max_x": 6.0, "z": 13.0, "speed": 0.42, "t": 0.0, "color": Color(0.32, 0.74, 0.58, 1.0)},
		{"min_x": -8.0, "max_x": 18.0, "z": 2.6, "speed": 0.35, "t": 1.7, "color": Color(0.92, 0.56, 0.72, 1.0)},
		{"min_x": 14.0, "max_x": 28.0, "z": 13.2, "speed": 0.38, "t": 3.1, "color": Color(0.42, 0.68, 0.96, 1.0)},
	]
	for idx: int in range(ped_configs.size()):
		var cfg: Dictionary = ped_configs[idx]
		var ped := _create_character_mesh(cfg["color"], Color(0.22, 0.24, 0.28, 1.0))
		ped.name = "Pedestrian_%d" % idx
		ped.position = Vector3(cfg["min_x"], 0.0, cfg["z"])
		add_child(ped)
		cfg["node"] = ped
		_pedestrians.append(cfg)


func _build_player_first_person() -> void:
	_player = Node3D.new()
	_player.name = "FirstPersonPlayer"
	if GameState != null and GameState.has_saved_city_pos:
		_player.position = GameState.saved_city_player_pos
		_yaw = 0.0
	else:
		_player.position = Vector3(-16.0, 0.0, 3.4)
		_yaw = -0.82
	add_child(_player)

	_camera = Camera3D.new()
	_camera.name = "FirstPersonCamera"
	_camera.fov = 72.0
	_camera.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	_player.add_child(_camera)
	_camera.make_current()
	_apply_look_rotation()


func _build_ui() -> void:
	_ui = CityUIController.new()
	_ui.name = "CityUI"
	_ui.city_hub = self
	add_child(_ui)


# --- Helpers Visuais ---

func _create_character_mesh(shirt_color: Color, pants_color: Color) -> Node3D:
	var root := Node3D.new()
	_add_box_to(root, "Legs", Vector3(0.0, 0.45, 0.0), Vector3(0.65, 0.9, 0.45), pants_color)
	_add_box_to(root, "Torso", Vector3(0.0, 1.25, 0.0), Vector3(0.8, 0.85, 0.5), shirt_color)
	_add_box_to(root, "Head", Vector3(0.0, 1.98, 0.0), Vector3(0.56, 0.56, 0.56), Color(0.95, 0.8, 0.68, 1.0))
	_add_box_to(root, "Visor", Vector3(0.0, 2.02, 0.28), Vector3(0.48, 0.14, 0.14), shirt_color.darkened(0.25))
	return root


func _add_stylized_tree(pos: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = pos
	add_child(tree)
	_add_box_to(tree, "Trunk", Vector3(0.0, 1.0, 0.0), Vector3(0.55, 2.0, 0.55), Color(0.45, 0.3, 0.18, 1.0))
	_add_box_to(tree, "Crown", Vector3(0.0, 2.7, 0.0), Vector3(2.3, 2.1, 2.3), Color(0.24, 0.58, 0.3, 1.0))


func _add_interact_ring(pos: Vector3, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.45
	cyl.bottom_radius = 1.45
	cyl.height = 0.06
	ring.mesh = cyl
	ring.position = pos + Vector3(0.0, 0.14, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.42)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.1
	ring.material_override = mat
	add_child(ring)
	return ring


func _add_floating_label(parent: Node3D, text: String, pos: Vector3, color: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 34
	lbl.pixel_size = 0.0065
	lbl.modulate = color
	lbl.outline_size = 6
	parent.add_child(lbl)


func _add_box(node_name: String, pos: Vector3, size: Vector3, color: Color, emissive: bool = false) -> MeshInstance3D:
	return _add_box_to(self, node_name, pos, size, color, emissive)


func _add_box_to(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, emissive: bool = false) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.75
	if emissive:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.1
	mesh_inst.material_override = mat
	parent.add_child(mesh_inst)
	return mesh_inst
