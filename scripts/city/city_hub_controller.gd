class_name CityHubController
extends Node3D

## Hub 3D da cidadezinha em PRIMEIRA PESSOA — estética Simulador Indie da Steam (Supermarket / TCG Shop+).
## Interiores entráveis (Sua Casa, 3 Lojas com prateleiras/balcão/atendente, Bar Rota 88),
## texturas PBR procedurais, SSAO, iluminação interna quente e carros .glb do Blender 5.3.

const WALK_SPEED: float = 8.0
const SPRINT_SPEED: float = 12.8
const BASE_MOUSE_SENSITIVITY: float = 0.0024
const EYE_HEIGHT: float = 1.72
const INTERACT_RADIUS: float = 5.2
const BOUNDS_MIN := Vector2(-34.0, -10.5)
const BOUNDS_MAX := Vector2(36.0, 21.5)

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

var _yaw: float = -0.68
var _pitch: float = -0.05
var _walk_time: float = 0.0


func _ready() -> void:
	_build_environment()
	_build_street_and_plaza()
	_build_home_interior()
	_build_three_walkable_shops()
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

	var slot_idx: int = 0
	for car: CarData in GameState.catalog.cars_list:
		if not GameState.profile.has_car(car.id):
			continue
		var col: int = slot_idx % 4
		var row: int = slot_idx / 4
		var visual: Node3D = CarMeshFactory.build_car_visual(car, false, false)["root"]
		visual.scale = Vector3.ONE * 0.24
		visual.rotation.y = PI * 0.5
		visual.position = Vector3(-1.35 + float(col) * 0.9, 0.34 + float(row) * 0.68, 0.0)
		_shelf_root.add_child(visual)
		slot_idx += 1

	if _trophy_root != null:
		for t_idx: int in range(GameState.profile.trophies.size()):
			var cup := MeshInstance3D.new()
			var cmesh := CylinderMesh.new()
			cmesh.top_radius = 0.16
			cmesh.bottom_radius = 0.09
			cmesh.height = 0.42
			cup.mesh = cmesh
			cup.position = Vector3(float(t_idx) * 0.44, 0.21, 0.0)
			var tmat := StandardMaterial3D.new()
			tmat.albedo_color = Color(1.0, 0.84, 0.2, 1.0)
			tmat.metallic = 0.85
			tmat.roughness = 0.18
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
		_camera.position.y = EYE_HEIGHT + sin(_walk_time) * 0.05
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
		node.position.y = absf(sin(t * 9.0)) * 0.06
		node.rotation.y = facing


# --- Iluminação + SSAO + Céu Procedural (visual Simulador Indie da Steam) ---

func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44.0, 36.0, 0.0)
	sun.light_energy = 1.32
	sun.light_color = Color(1.0, 0.96, 0.89, 1.0)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.54, 0.88, 1.0)
	sky_mat.sky_horizon_color = Color(0.76, 0.88, 0.98, 1.0)
	sky_mat.ground_bottom_color = Color(0.22, 0.34, 0.22, 1.0)
	sky_mat.ground_horizon_color = Color(0.62, 0.76, 0.7, 1.0)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.65
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.12

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _build_street_and_plaza() -> void:
	_add_mat_box(self, "BaseGround", Vector3(0.0, -0.2, 4.0), Vector3(170.0, 0.4, 130.0), PBRMaterialFactory.get_grass())
	_add_mat_box(self, "SidewalkNorth", Vector3(0.0, 0.05, -3.0), Vector3(92.0, 0.14, 15.0), PBRMaterialFactory.get_concrete(Color(0.56, 0.58, 0.61, 1.0)))
	_add_mat_box(self, "CurbNorth", Vector3(0.0, 0.1, 4.3), Vector3(92.0, 0.2, 0.36), PBRMaterialFactory.get_concrete(Color(0.42, 0.44, 0.48, 1.0)))
	_add_mat_box(self, "MainRoad", Vector3(0.0, 0.0, 8.0), Vector3(110.0, 0.1, 8.0), PBRMaterialFactory.get_asphalt(Color(0.17, 0.18, 0.21, 1.0), Vector3(0.28, 0.28, 0.28)))

	for i: int in range(-12, 13):
		_add_box("RoadDash_%d" % i, Vector3(float(i) * 4.0, 0.06, 8.0), Vector3(2.0, 0.02, 0.24), Color(0.95, 0.84, 0.28, 1.0))

	for cx: float in [-6.0, 14.0]:
		for stripe: int in range(-3, 4):
			_add_box("Crosswalk_%d_%d" % [int(cx), stripe], Vector3(cx, 0.065, 8.0 + float(stripe) * 0.95), Vector3(3.2, 0.02, 0.45), Color(0.86, 0.88, 0.9, 1.0))

	for lx: float in [-28.0, -14.0, 2.0, 18.0, 32.0]:
		_add_lamppost(Vector3(lx, 0.0, 3.8))
		_add_lamppost(Vector3(lx, 0.0, 12.2))

	_add_mat_box(self, "SidewalkSouth", Vector3(0.0, 0.05, 16.5), Vector3(92.0, 0.14, 10.0), PBRMaterialFactory.get_concrete(Color(0.54, 0.56, 0.59, 1.0)))
	_add_mat_box(self, "CurbSouth", Vector3(0.0, 0.1, 11.7), Vector3(92.0, 0.2, 0.36), PBRMaterialFactory.get_concrete(Color(0.42, 0.44, 0.48, 1.0)))
	_add_mat_box(self, "PlazaTile", Vector3(-6.0, 0.09, 17.5), Vector3(20.0, 0.08, 8.2), PBRMaterialFactory.get_concrete(Color(0.72, 0.67, 0.58, 1.0)))
	_add_mat_box(self, "PlazaFountainBase", Vector3(-6.0, 0.45, 18.6), Vector3(3.4, 0.7, 3.4), PBRMaterialFactory.get_concrete(Color(0.62, 0.66, 0.7, 1.0)))
	_add_box("PlazaWater", Vector3(-6.0, 0.82, 18.6), Vector3(2.7, 0.12, 2.7), Color(0.22, 0.78, 0.98, 1.0), true)

	_add_mat_box(self, "BenchLeft", Vector3(-11.5, 0.42, 18.4), Vector3(2.2, 0.35, 0.75), PBRMaterialFactory.get_wood(Color(0.5, 0.32, 0.2, 1.0)))
	_add_mat_box(self, "BenchRight", Vector3(-0.5, 0.42, 18.4), Vector3(2.2, 0.35, 0.75), PBRMaterialFactory.get_wood(Color(0.5, 0.32, 0.2, 1.0)))

	for tree_pos: Vector3 in [
		Vector3(-32.0, 0.0, -4.0),
		Vector3(-12.5, 0.0, -8.5),
		Vector3(4.0, 0.0, -9.2),
		Vector3(18.0, 0.0, -9.2),
		Vector3(32.5, 0.0, -5.0),
		Vector3(-21.0, 0.0, 19.5),
		Vector3(7.0, 0.0, 19.5),
		Vector3(31.0, 0.0, 19.5),
	]:
		_add_stylized_tree(tree_pos)


# --- 1. SUA CASA (Interior Entrável + Luz Quente + Estante + Scanner) ---

func _build_home_interior() -> void:
	var home_root := Node3D.new()
	home_root.name = "PlayerHome"
	home_root.position = Vector3(-22.0, 0.0, -5.2)
	add_child(home_root)

	var wall_mat: Material = PBRMaterialFactory.get_plaster(Color(0.92, 0.89, 0.83, 1.0))
	var wood_mat: Material = PBRMaterialFactory.get_wood(Color(0.62, 0.45, 0.3, 1.0))
	var desk_mat: Material = PBRMaterialFactory.get_wood(Color(0.36, 0.25, 0.18, 1.0))

	_add_mat_box(home_root, "Floor", Vector3(0.0, 0.13, 0.0), Vector3(10.2, 0.12, 7.6), wood_mat)
	_add_mat_box(home_root, "BackWall", Vector3(0.0, 2.1, -3.7), Vector3(10.2, 4.0, 0.35), wall_mat)
	_add_mat_box(home_root, "LeftWall", Vector3(-4.9, 2.1, 0.0), Vector3(0.35, 4.0, 7.6), wall_mat)
	_add_mat_box(home_root, "RightWall", Vector3(4.9, 2.1, 0.0), Vector3(0.35, 4.0, 7.6), wall_mat)
	# Fachada frontal com porta aberta no centro e janela de vidro à esquerda
	_add_mat_box(home_root, "FrontLeftLow", Vector3(-3.3, 0.65, 3.65), Vector3(3.1, 1.1, 0.28), wall_mat)
	_add_mat_box(home_root, "FrontLeftGlass", Vector3(-3.3, 2.1, 3.65), Vector3(2.9, 1.8, 0.08), PBRMaterialFactory.get_store_glass())
	_add_mat_box(home_root, "FrontRightWall", Vector3(3.3, 2.1, 3.65), Vector3(3.1, 4.0, 0.28), wall_mat)
	_add_mat_box(home_root, "FrontHeader", Vector3(0.0, 3.55, 3.65), Vector3(10.2, 1.1, 0.32), wall_mat)
	_add_box_to(home_root, "Roof", Vector3(0.0, 4.25, 0.0), Vector3(10.8, 0.38, 8.2), Color(0.28, 0.38, 0.56, 1.0))

	# Luz quente interna do quarto/garagem
	_add_interior_lamp(home_root, Vector3(0.0, 3.7, 0.0), Color(1.0, 0.92, 0.78, 1.0), 2.4, 11.0)

	# Mesa do Computador + Teclado + Monitor + Scanner
	_add_mat_box(home_root, "DeskTop", Vector3(-1.8, 0.95, -2.1), Vector3(4.2, 0.14, 1.45), desk_mat)
	_add_mat_box(home_root, "DeskLegL", Vector3(-3.6, 0.48, -2.1), Vector3(0.18, 0.9, 1.25), desk_mat)
	_add_mat_box(home_root, "DeskLegR", Vector3(0.0, 0.48, -2.1), Vector3(0.18, 0.9, 1.25), desk_mat)
	_add_box_to(home_root, "Keyboard", Vector3(-2.6, 1.05, -1.7), Vector3(0.85, 0.05, 0.32), Color(0.14, 0.16, 0.2, 1.0))
	_add_box_to(home_root, "Mouse", Vector3(-1.95, 1.05, -1.7), Vector3(0.16, 0.05, 0.24), Color(0.2, 0.24, 0.3, 1.0))
	_add_box_to(home_root, "Monitor", Vector3(-2.6, 1.56, -2.35), Vector3(1.5, 0.92, 0.14), Color(0.1, 0.13, 0.18, 1.0))
	_add_box_to(home_root, "ScreenGlow", Vector3(-2.6, 1.56, -2.26), Vector3(1.34, 0.76, 0.04), Color(0.2, 0.8, 1.0, 1.0), true)

	_add_box_to(home_root, "ScannerPad", Vector3(-0.7, 1.08, -2.0), Vector3(1.25, 0.12, 1.0), Color(0.16, 0.2, 0.26, 1.0))
	_scanner_ring = _add_box_to(home_root, "ScannerBeam", Vector3(-0.7, 1.19, -2.0), Vector3(0.95, 0.07, 0.75), Color(0.25, 0.95, 1.0, 1.0), true)

	# Pôsteres decorativos de corrida na parede traseira
	_add_box_to(home_root, "Poster1", Vector3(-2.6, 2.75, -3.48), Vector3(1.5, 1.0, 0.06), Color(0.22, 0.62, 0.96, 1.0))
	_add_box_to(home_root, "Poster2", Vector3(-0.6, 2.75, -3.48), Vector3(1.2, 1.0, 0.06), Color(0.96, 0.42, 0.22, 1.0))

	_trophy_root = Node3D.new()
	_trophy_root.name = "TrophyDisplay"
	_trophy_root.position = Vector3(-3.5, 1.02, -1.85)
	home_root.add_child(_trophy_root)

	# Estante de madeira real com 3 prateleiras
	_add_mat_box(home_root, "ShelfBack", Vector3(2.4, 1.48, -3.1), Vector3(4.2, 2.5, 0.28), desk_mat)
	for plank_row: int in range(3):
		_add_mat_box(home_root, "ShelfPlank_%d" % plank_row, Vector3(2.4, 0.52 + float(plank_row) * 0.68, -2.65), Vector3(4.1, 0.08, 0.68), wood_mat)
	_shelf_root = Node3D.new()
	_shelf_root.name = "MiniaturesDisplay"
	_shelf_root.position = Vector3(2.4, 0.22, -2.62)
	home_root.add_child(_shelf_root)

	_add_floating_label(home_root, "SUA CASA\n(Computador, Scanner & Estante)", Vector3(0.0, 4.9, 3.7), Color(0.45, 0.88, 1.0, 1.0))

	var interact_pos := Vector3(-22.0, 0.0, -3.5)
	var ring: MeshInstance3D = _add_interact_ring(interact_pos, Color(0.25, 0.85, 1.0, 1.0))
	_interactables.append({
		"kind": "scanner",
		"label": "Usar Scanner & Computador (Casa)",
		"pos": interact_pos,
		"ring": ring,
	})


# --- 2. AS 3 LOJAS ENTRÁVEIS (ESTILO TCG CARD SHOP / SUPERMARKET SIMULATOR) ---

func _build_three_walkable_shops() -> void:
	var shops: Array[Dictionary] = [
		{
			"shop_id": "shop_minibox",
			"title": "LOJA 1 — MINIBOX CLÁSSICA",
			"label": "LOJA 1: MINIBOX\n(Pacotes Série 1 & Cartas)",
			"prompt": "Comprar Pacotes na MiniBox",
			"pos": Vector3(-3.0, 0.0, -5.5),
			"wall": Color(0.94, 0.9, 0.84, 1.0),
			"floor": Color(0.88, 0.9, 0.92, 1.0),
			"awning": Color(0.9, 0.28, 0.22, 1.0),
			"accent": Color(1.0, 0.78, 0.28, 1.0),
			"light": Color(1.0, 0.95, 0.86, 1.0),
			"keeper": Color(0.92, 0.34, 0.26, 1.0),
		},
		{
			"shop_id": "shop_garagem",
			"title": "LOJA 2 — GARAGEM TURBO PRO",
			"label": "LOJA 2: GARAGEM TURBO\n(Classes B/A & Cartas Pro)",
			"prompt": "Comprar na Garagem Turbo Pro",
			"pos": Vector3(11.0, 0.0, -5.5),
			"wall": Color(0.24, 0.28, 0.36, 1.0),
			"floor": Color(0.32, 0.36, 0.42, 1.0),
			"awning": Color(0.18, 0.68, 0.96, 1.0),
			"accent": Color(0.32, 0.85, 1.0, 1.0),
			"light": Color(0.84, 0.94, 1.0, 1.0),
			"keeper": Color(0.18, 0.62, 0.96, 1.0),
		},
		{
			"shop_id": "shop_boutique",
			"title": "LOJA 3 — BOUTIQUE COLECIONADOR",
			"label": "LOJA 3: BOUTIQUE\n(Cofre Raro / Épico / Lendário)",
			"prompt": "Comprar na Boutique Colecionador",
			"pos": Vector3(25.0, 0.0, -5.5),
			"wall": Color(0.24, 0.18, 0.32, 1.0),
			"floor": Color(0.26, 0.22, 0.3, 1.0),
			"awning": Color(0.96, 0.76, 0.18, 1.0),
			"accent": Color(1.0, 0.84, 0.25, 1.0),
			"light": Color(1.0, 0.9, 0.72, 1.0),
			"keeper": Color(0.92, 0.74, 0.22, 1.0),
		},
	]

	for s: Dictionary in shops:
		var root := Node3D.new()
		root.name = "Shop_%s" % s["shop_id"]
		root.position = s["pos"]
		add_child(root)

		var wall_mat: Material = PBRMaterialFactory.get_plaster(s["wall"])
		var floor_mat: Material = PBRMaterialFactory.get_shop_tile(s["floor"])
		var counter_mat: Material = PBRMaterialFactory.get_wood(Color(0.38, 0.28, 0.2, 1.0))

		# Piso + paredes internas/externas (loja entrável de 9.6m x 6.8m!)
		_add_mat_box(root, "Floor", Vector3(0.0, 0.13, 0.0), Vector3(9.6, 0.12, 6.8), floor_mat)
		_add_mat_box(root, "BackWall", Vector3(0.0, 2.2, -3.3), Vector3(9.6, 4.2, 0.3), wall_mat)
		_add_mat_box(root, "LeftWall", Vector3(-4.65, 2.2, 0.0), Vector3(0.3, 4.2, 6.8), wall_mat)
		_add_mat_box(root, "RightWall", Vector3(4.65, 2.2, 0.0), Vector3(0.3, 4.2, 6.8), wall_mat)
		# Fachada com grande vitrine transparente à esquerda + porta aberta larga à direita!
		_add_mat_box(root, "FrontWindowBase", Vector3(-1.8, 0.55, 3.25), Vector3(5.6, 0.9, 0.26), wall_mat)
		_add_mat_box(root, "FrontGlass", Vector3(-1.8, 2.05, 3.25), Vector3(5.4, 2.1, 0.08), PBRMaterialFactory.get_store_glass())
		_add_mat_box(root, "FrontHeader", Vector3(0.0, 3.7, 3.25), Vector3(9.6, 1.2, 0.32), wall_mat)
		_add_box_to(root, "Roof", Vector3(0.0, 4.4, 0.0), Vector3(10.0, 0.35, 7.2), Color(0.18, 0.2, 0.26, 1.0))
		_add_box_to(root, "Awning", Vector3(0.0, 3.35, 4.05), Vector3(10.0, 0.35, 1.45), s["awning"])
		_add_box_to(root, "SignBox", Vector3(0.0, 4.9, 3.2), Vector3(6.8, 0.95, 0.32), Color(0.12, 0.14, 0.2, 1.0))

		# Luz interna da loja
		_add_interior_lamp(root, Vector3(0.0, 3.85, 0.0), s["light"], 2.8, 12.0)

		# Balcão de atendimento + caixa registradora + atendente NPC
		_add_mat_box(root, "Counter", Vector3(2.1, 0.65, -1.6), Vector3(3.4, 1.05, 0.95), counter_mat)
		_add_box_to(root, "Register", Vector3(2.8, 1.38, -1.6), Vector3(0.65, 0.45, 0.45), Color(0.14, 0.18, 0.24, 1.0))
		_add_box_to(root, "RegisterScreen", Vector3(2.8, 1.42, -1.36), Vector3(0.5, 0.3, 0.04), s["accent"], true)

		var keeper := _create_character_mesh(s["keeper"], Color(0.16, 0.18, 0.22, 1.0))
		keeper.position = Vector3(1.8, 0.14, -2.5)
		root.add_child(keeper)

		# Prateleiras físicas recheadas de caixinhas/pacotes coloridos!
		_build_retail_shelf(root, Vector3(-3.8, 0.14, -0.4), PI * 0.5, s["accent"])
		_build_retail_shelf(root, Vector3(-1.4, 0.14, -2.75), 0.0, s["awning"])

		_add_floating_label(root, s["label"], Vector3(0.0, 5.85, 3.4), s["accent"])

		# Ponto interativo dentro da loja em frente ao balcão (alcançável ao entrar pela porta!)
		var interact_pos: Vector3 = (s["pos"] as Vector3) + Vector3(1.8, 0.0, 0.4)
		var ring: MeshInstance3D = _add_interact_ring(interact_pos, s["accent"])
		_interactables.append({
			"kind": "shop",
			"shop_id": s["shop_id"],
			"shop_title": s["title"],
			"label": s["prompt"],
			"pos": interact_pos,
			"ring": ring,
		})


func _build_retail_shelf(parent: Node3D, pos: Vector3, yaw: float, highlight_col: Color) -> void:
	var shelf := Node3D.new()
	shelf.position = pos
	shelf.rotation.y = yaw
	parent.add_child(shelf)

	var frame_mat: Material = PBRMaterialFactory.get_wood(Color(0.32, 0.26, 0.22, 1.0))
	_add_mat_box(shelf, "Back", Vector3(0.0, 1.15, -0.22), Vector3(2.8, 2.1, 0.12), frame_mat)
	var pack_colors: Array[Color] = [
		highlight_col,
		Color(0.24, 0.72, 1.0, 1.0),
		Color(0.96, 0.36, 0.28, 1.0),
		Color(0.32, 0.88, 0.52, 1.0),
		Color(0.96, 0.8, 0.22, 1.0),
	]
	for row: int in range(3):
		var py: float = 0.42 + float(row) * 0.62
		_add_mat_box(shelf, "Plank_%d" % row, Vector3(0.0, py, 0.02), Vector3(2.75, 0.07, 0.52), frame_mat)
		for col: int in range(5):
			var bx: float = -1.05 + float(col) * 0.52
			var pcol: Color = pack_colors[(row + col) % pack_colors.size()]
			_add_box_to(shelf, "Pack_%d_%d" % [row, col], Vector3(bx, py + 0.2, 0.04), Vector3(0.34, 0.34, 0.22), pcol)


# --- 3. BAR ROTA 88 (INTERIOR ENTRÁVEL COM BALCÃO, LUZ ÂMBAR E RIVAIS C/B/A) ---

func _build_bar_rota_88() -> void:
	var bar_pos := Vector3(22.0, 0.0, 18.0)
	var bar := Node3D.new()
	bar.name = "BarRota88"
	bar.position = bar_pos
	add_child(bar)

	var wall_mat: Material = PBRMaterialFactory.get_plaster(Color(0.28, 0.16, 0.16, 1.0))
	var wood_mat: Material = PBRMaterialFactory.get_wood(Color(0.32, 0.2, 0.14, 1.0))

	_add_mat_box(bar, "Floor", Vector3(0.0, 0.13, 0.0), Vector3(11.0, 0.12, 6.4), wood_mat)
	_add_mat_box(bar, "BackWall", Vector3(0.0, 2.2, 3.1), Vector3(11.0, 4.2, 0.3), wall_mat)
	_add_mat_box(bar, "LeftWall", Vector3(-5.35, 2.2, 0.0), Vector3(0.3, 4.2, 6.4), wall_mat)
	_add_mat_box(bar, "RightWall", Vector3(5.35, 2.2, 0.0), Vector3(0.3, 4.2, 6.4), wall_mat)
	# Frente voltada para a rua (-Z) com porta aberta e janelão
	_add_mat_box(bar, "FrontLeftLow", Vector3(-3.3, 0.6, -3.05), Vector3(4.0, 1.0, 0.28), wall_mat)
	_add_mat_box(bar, "FrontGlass", Vector3(-3.3, 2.05, -3.05), Vector3(3.8, 2.0, 0.08), PBRMaterialFactory.get_store_glass(Color(1.0, 0.72, 0.55, 0.22)))
	_add_mat_box(bar, "FrontRightWall", Vector3(3.6, 2.2, -3.05), Vector3(3.4, 4.2, 0.28), wall_mat)
	_add_mat_box(bar, "FrontHeader", Vector3(0.0, 3.7, -3.05), Vector3(11.0, 1.2, 0.32), wall_mat)
	_add_box_to(bar, "Roof", Vector3(0.0, 4.4, 0.0), Vector3(11.4, 0.35, 6.8), Color(0.16, 0.12, 0.14, 1.0))
	_add_box_to(bar, "NeonStrip", Vector3(0.0, 3.55, -3.24), Vector3(9.4, 0.28, 0.14), Color(1.0, 0.32, 0.52, 1.0), true)

	_add_interior_lamp(bar, Vector3(0.0, 3.7, 0.0), Color(1.0, 0.74, 0.45, 1.0), 3.0, 13.0)

	# Balcão do Bar + banquetas + os 3 desafiantes do bar dentro do salão!
	_add_mat_box(bar, "BarCounter", Vector3(2.2, 0.65, 1.6), Vector3(4.6, 1.05, 0.9), wood_mat)
	for s_i: int in range(3):
		_add_box_to(bar, "Stool_%d" % s_i, Vector3(0.8 + float(s_i) * 1.4, 0.45, 0.7), Vector3(0.5, 0.75, 0.5), Color(0.65, 0.22, 0.22, 1.0))

	var npc_c := _create_character_mesh(Color(0.95, 0.62, 0.2, 1.0), Color(0.16, 0.18, 0.22, 1.0))
	npc_c.position = Vector3(-3.2, 0.14, 1.6)
	npc_c.rotation.y = PI * 0.8
	bar.add_child(npc_c)

	var npc_b := _create_character_mesh(Color(1.0, 0.78, 0.2, 1.0), Color(0.12, 0.14, 0.18, 1.0))
	npc_b.position = Vector3(-1.4, 0.14, 2.0)
	npc_b.rotation.y = PI
	bar.add_child(npc_b)

	var npc_a := _create_character_mesh(Color(0.18, 0.88, 0.78, 1.0), Color(0.14, 0.16, 0.22, 1.0))
	npc_a.position = Vector3(2.4, 0.14, 2.4)
	npc_a.rotation.y = PI
	bar.add_child(npc_a)

	_add_floating_label(bar, "BAR ROTA 88\n(Rivais Classes C, B & A)", Vector3(0.0, 5.2, -3.1), Color(1.0, 0.45, 0.62, 1.0))

	var interact_pos: Vector3 = bar_pos + Vector3(0.0, 0.0, -0.8)
	var ring: MeshInstance3D = _add_interact_ring(interact_pos, Color(1.0, 0.4, 0.58, 1.0))
	_interactables.append({
		"kind": "bar",
		"label": "Conversar no Bar Rota 88 (Desafiantes C / B / A)",
		"pos": interact_pos,
		"ring": ring,
	})


func _build_plaza_championship_stand() -> void:
	var stand_pos := Vector3(-6.0, 0.0, 14.5)
	_add_box("ChampArchLeft", stand_pos + Vector3(-2.6, 2.2, 0.0), Vector3(0.45, 4.4, 0.45), Color(1.0, 0.84, 0.22, 1.0))
	_add_box("ChampArchRight", stand_pos + Vector3(2.6, 2.2, 0.0), Vector3(0.45, 4.4, 0.45), Color(1.0, 0.84, 0.22, 1.0))
	_add_box("ChampBanner", stand_pos + Vector3(0.0, 4.2, 0.0), Vector3(5.8, 0.9, 0.4), Color(0.18, 0.22, 0.34, 1.0), true)
	_add_floating_label(self, "PRAÇA DE CAMPEONATOS\n(8 Carrinhos na Arena · Troféus!)", stand_pos + Vector3(0.0, 5.2, 0.0), Color(1.0, 0.88, 0.28, 1.0))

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

		_add_mat_box(self, "Pedestal_%s" % spot["rival_id"], pos + Vector3(1.6, 0.35, -0.3), Vector3(1.5, 0.7, 1.5), PBRMaterialFactory.get_concrete(Color(0.26, 0.28, 0.32, 1.0)))
		if GameState != null:
			var r_data: RivalData = GameState.catalog.get_rival(spot["rival_id"])
			var r_car: CarData = GameState.catalog.get_car(r_data.car_id) if r_data != null else null
			if r_car != null:
				var mini: Node3D = CarMeshFactory.build_car_visual(r_car, false, false)["root"]
				mini.scale = Vector3.ONE * 0.44
				mini.position = pos + Vector3(1.6, 0.72, -0.3)
				mini.rotation.y = spot["yaw"] + 0.6
				add_child(mini)

		_add_floating_label(self, spot["label"], pos + Vector3(0.0, 2.95, 0.0), color)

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
	# Carros de rua usando nossos modelos reais .glb do Blender 5.3!
	var traffic_configs: Array[Dictionary] = [
		{"x": -30.0, "z": 6.2, "dir": 1.0, "speed": 7.8, "car_id": "car_vento_gt"},
		{"x": 28.0, "z": 9.8, "dir": -1.0, "speed": 8.4, "car_id": "car_kuro_s2"},
		{"x": 5.0, "z": 6.2, "dir": 1.0, "speed": 6.9, "car_id": "car_breeze_c1"},
	]
	for idx: int in range(traffic_configs.size()):
		var cfg: Dictionary = traffic_configs[idx]
		var car_res: CarData = GameState.catalog.get_car(cfg["car_id"]) if GameState != null else null
		var car_node: Node3D = CarMeshFactory.build_car_visual(car_res, false, false)["root"]
		car_node.name = "StreetCar_%d" % idx
		car_node.scale = Vector3.ONE * 1.18
		car_node.position = Vector3(cfg["x"], 0.06, cfg["z"])
		car_node.rotation.y = -PI * 0.5 if float(cfg["dir"]) > 0.0 else PI * 0.5
		add_child(car_node)
		cfg["node"] = car_node
		_traffic_cars.append(cfg)

	var ped_configs: Array[Dictionary] = [
		{"min_x": -10.0, "max_x": 6.0, "z": 13.0, "speed": 0.42, "t": 0.0, "color": Color(0.32, 0.74, 0.58, 1.0)},
		{"min_x": -8.0, "max_x": 18.0, "z": 2.6, "speed": 0.35, "t": 1.7, "color": Color(0.92, 0.56, 0.72, 1.0)},
		{"min_x": 14.0, "max_x": 28.0, "z": 13.2, "speed": 0.38, "t": 3.1, "color": Color(0.42, 0.68, 0.96, 1.0)},
	]
	for idx: int in range(ped_configs.size()):
		var cfg: Dictionary = ped_configs[idx]
		var ped := _create_character_mesh(cfg["color"], Color(0.2, 0.22, 0.26, 1.0))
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
		_player.position = Vector3(-16.5, 0.0, 3.3)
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


# --- Helpers Visuais Estilizados (NPC articulado, luminárias, árvores) ---

func _create_character_mesh(shirt_color: Color, pants_color: Color) -> Node3D:
	var root := Node3D.new()
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.94, 0.78, 0.66, 1.0)
	skin_mat.roughness = 0.65

	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.albedo_color = shirt_color
	shirt_mat.roughness = 0.72

	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = pants_color
	pants_mat.roughness = 0.8

	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = shirt_color.darkened(0.55)
	hair_mat.roughness = 0.75

	# Pernas cilíndricas + tênis
	for sx: float in [-0.17, 0.17]:
		_add_capsule(root, Vector3(sx, 0.46, 0.0), 0.12, 0.86, pants_mat)
		_add_box_to(root, "Shoe", Vector3(sx, 0.09, 0.06), Vector3(0.22, 0.16, 0.34), Color(0.92, 0.94, 0.96, 1.0))

	# Tronco + braços arredondados
	_add_capsule(root, Vector3(0.0, 1.24, 0.0), 0.3, 0.84, shirt_mat)
	for sx: float in [-0.38, 0.38]:
		_add_capsule(root, Vector3(sx, 1.2, 0.0), 0.1, 0.72, shirt_mat)

	# Cabeça esférica + boné/cabelo
	var head := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.26
	sp.height = 0.52
	head.mesh = sp
	head.position = Vector3(0.0, 1.92, 0.0)
	head.material_override = skin_mat
	root.add_child(head)

	var cap := MeshInstance3D.new()
	var csp := SphereMesh.new()
	csp.radius = 0.275
	csp.height = 0.32
	cap.mesh = csp
	cap.position = Vector3(0.0, 2.04, -0.02)
	cap.material_override = hair_mat
	root.add_child(cap)
	_add_box_to(root, "CapVisor", Vector3(0.0, 2.0, 0.24), Vector3(0.36, 0.06, 0.2), shirt_color.darkened(0.25))
	return root


func _add_capsule(parent: Node3D, pos: Vector3, r: float, h: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = r
	cap.height = h
	mi.mesh = cap
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _add_interior_lamp(parent: Node3D, pos: Vector3, col: Color, energy: float, light_range: float) -> void:
	_add_box_to(parent, "CeilingLamp", pos + Vector3(0.0, 0.2, 0.0), Vector3(1.6, 0.1, 0.5), col, true)
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = col
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	parent.add_child(light)


func _add_lamppost(pos: Vector3) -> void:
	_add_box("LampPole_%d_%d" % [int(pos.x), int(pos.z)], pos + Vector3(0.0, 2.4, 0.0), Vector3(0.2, 4.8, 0.2), Color(0.22, 0.25, 0.3, 1.0))
	_add_box("LampBulb_%d_%d" % [int(pos.x), int(pos.z)], pos + Vector3(0.0, 4.9, 0.0), Vector3(0.58, 0.35, 0.58), Color(1.0, 0.95, 0.76, 1.0), true)


func _add_stylized_tree(pos: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = pos
	add_child(tree)
	_add_capsule(tree, Vector3(0.0, 1.1, 0.0), 0.28, 2.2, PBRMaterialFactory.get_wood(Color(0.42, 0.28, 0.16, 1.0)))
	var crown := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.45
	sp.height = 2.6
	crown.mesh = sp
	crown.position = Vector3(0.0, 2.95, 0.0)
	crown.material_override = PBRMaterialFactory.get_grass(Color(0.22, 0.56, 0.28, 1.0))
	tree.add_child(crown)


func _add_interact_ring(pos: Vector3, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.35
	cyl.bottom_radius = 1.35
	cyl.height = 0.05
	ring.mesh = cyl
	ring.position = pos + Vector3(0.0, 0.18, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.38)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.15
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


func _add_mat_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	mesh_inst.material_override = mat
	parent.add_child(mesh_inst)
	return mesh_inst
