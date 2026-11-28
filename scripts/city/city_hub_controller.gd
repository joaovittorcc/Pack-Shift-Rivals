class_name CityHubController
extends Node3D

## Hub 3D compacto da cidadezinha (M2): Casa com Estante & Scanner, Loja de Pacotes,
## Rival na Esquina, tráfego leve e pedestres simples.

const PLAYER_MOVE_SPEED: float = 10.5
const INTERACT_RADIUS: float = 4.6
const BOUNDS_MIN := Vector2(-23.0, -10.5)
const BOUNDS_MAX := Vector2(24.0, 14.5)
const CAMERA_OFFSET := Vector3(11.0, 16.5, 16.5)

var _player: Node3D
var _camera: Camera3D
var _shelf_root: Node3D
var _scanner_ring: MeshInstance3D
var _ui: CityUIController

var _interactables: Array[Dictionary] = []
var _active_interactable: Dictionary = {}
var _traffic_cars: Array[Dictionary] = []
var _pedestrians: Array[Dictionary] = []

var _camera_zoom: float = 1.0
var _walk_time: float = 0.0


func _ready() -> void:
	_build_environment()
	_build_street_and_plaza()
	_build_home_area()
	_build_shop_building()
	_build_rival_corner()
	_build_ambient_traffic_and_pedestrians()
	_build_player()
	_build_camera()
	_build_ui()
	refresh_home_shelf()


func _process(delta: float) -> void:
	_update_ambient_life(delta)

	if _scanner_ring != null:
		_scanner_ring.rotate_y(delta * 1.4)

	var ui_blocking: bool = _ui != null and _ui.is_modal_open()
	if not ui_blocking:
		_update_player_movement(delta)
		_update_nearest_interactable()
	else:
		_active_interactable = {}
		if _ui != null:
			_ui.set_interact_prompt("")

	_update_camera(delta)


func _unhandled_input(event: InputEvent) -> void:
	if _ui != null and _ui.is_modal_open():
		if event is InputEventKey and event.pressed and not event.echo:
			if (event as InputEventKey).keycode == KEY_ESCAPE:
				_ui.close_all_modals()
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
	elif event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_camera_zoom = clampf(_camera_zoom - 0.08, 0.65, 1.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera_zoom = clampf(_camera_zoom + 0.08, 0.65, 1.5)


func get_player_position() -> Vector3:
	return _player.global_position if _player != null else Vector3.ZERO


func refresh_home_shelf() -> void:
	if _shelf_root == null:
		return
	for child: Node in _shelf_root.get_children():
		child.queue_free()

	if GameState == null or GameState.profile == null:
		return

	var slot_idx: int = 0
	for car: CarData in GameState.catalog.cars_list:
		if not GameState.profile.has_car(car.id):
			continue
		var mini := Node3D.new()
		var col: int = slot_idx % 3
		var row: int = slot_idx / 3
		mini.position = Vector3(-1.1 + float(col) * 1.1, 0.65 + float(row) * 0.72, 0.0)

		var body := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.75, 0.24, 0.42)
		body.mesh = bmesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = car.body_color
		mat.roughness = 0.3
		if GameState.profile.is_scanned(car.id):
			mat.emission_enabled = true
			mat.emission = car.body_color * 0.25
		body.material_override = mat
		mini.add_child(body)

		_shelf_root.add_child(mini)
		slot_idx += 1


func _trigger_interactable(item: Dictionary) -> void:
	if _ui == null:
		return
	var kind: String = item.get("kind", "")
	match kind:
		"scanner":
			_ui.open_scanner()
		"shop":
			_ui.open_shop()
		"rival":
			_ui.open_rival_challenge(item.get("rival_id", "rival_corner_01"))


func _update_player_movement(delta: float) -> void:
	if _player == null:
		return
	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0

	if move.length_squared() > 0.01:
		move = move.normalized()
		# Movimento alinhado à visão diagonal da câmera (+X direita, +Z frente)
		var cam_forward: Vector3 = Vector3(-CAMERA_OFFSET.x, 0.0, -CAMERA_OFFSET.z).normalized()
		var cam_right: Vector3 = Vector3(-cam_forward.z, 0.0, cam_forward.x).normalized()
		var world_dir: Vector3 = (cam_right * move.x - cam_forward * move.y).normalized()

		var next_pos: Vector3 = _player.position + world_dir * PLAYER_MOVE_SPEED * delta
		next_pos.x = clampf(next_pos.x, BOUNDS_MIN.x, BOUNDS_MAX.x)
		next_pos.z = clampf(next_pos.z, BOUNDS_MIN.y, BOUNDS_MAX.y)
		_player.position = next_pos

		var target_yaw: float = atan2(world_dir.x, world_dir.z)
		_player.rotation.y = lerp_angle(_player.rotation.y, target_yaw, clampf(delta * 12.0, 0.0, 1.0))

		_walk_time += delta * 12.0
		_player.position.y = absf(sin(_walk_time)) * 0.12
	else:
		_player.position.y = lerpf(_player.position.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))


func _update_nearest_interactable() -> void:
	var best: Dictionary = {}
	var best_dist: float = INTERACT_RADIUS
	var ppos: Vector3 = _player.global_position

	for item: Dictionary in _interactables:
		var pos: Vector3 = item["pos"]
		var d: float = Vector2(ppos.x - pos.x, ppos.z - pos.z).length()
		var ring: MeshInstance3D = item.get("ring", null)
		if ring != null:
			ring.scale = Vector3.ONE * (1.15 if d < INTERACT_RADIUS else 0.95)
		if d < best_dist:
			best_dist = d
			best = item

	_active_interactable = best
	if _ui != null:
		if best.is_empty():
			_ui.set_interact_prompt("")
		else:
			_ui.set_interact_prompt("[E] %s" % best["label"])


func _update_camera(delta: float) -> void:
	if _camera == null or _player == null:
		return
	var target: Vector3 = _player.global_position + Vector3(0.0, 1.0, 0.0)
	var desired_pos: Vector3 = target + (CAMERA_OFFSET * _camera_zoom)
	_camera.position = _camera.position.lerp(desired_pos, clampf(delta * 6.0, 0.0, 1.0))
	_camera.look_at(target, Vector3.UP)


func _update_ambient_life(delta: float) -> void:
	# Carros circulando na rua
	for entry: Dictionary in _traffic_cars:
		var node: Node3D = entry["node"]
		var dir: float = entry["dir"]
		var speed: float = entry["speed"]
		node.position.x += dir * speed * delta
		if dir > 0.0 and node.position.x > 34.0:
			node.position.x = -34.0
		elif dir < 0.0 and node.position.x < -34.0:
			node.position.x = 34.0

	# Pedestres caminhando na calçada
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


# --- Construção do Cenário 3D Compacto ---

func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 36.0, 0.0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.56, 0.76, 0.94, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.92, 0.98, 1.0)
	env.ambient_light_energy = 0.65

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _build_street_and_plaza() -> void:
	# Gramado / base do quarteirão
	_add_box("BaseGround", Vector3(0.0, -0.2, 2.0), Vector3(80.0, 0.4, 52.0), Color(0.36, 0.58, 0.36, 1.0))
	# Calçada norte (onde ficam Casa e Loja)
	_add_box("SidewalkNorth", Vector3(0.0, 0.05, -2.5), Vector3(60.0, 0.14, 13.0), Color(0.76, 0.77, 0.79, 1.0))
	# Rua principal (asfalto)
	_add_box("MainRoad", Vector3(0.0, 0.0, 8.0), Vector3(76.0, 0.1, 8.0), Color(0.2, 0.21, 0.24, 1.0))
	# Faixas tracejadas da rua
	for i: int in range(-8, 9):
		_add_box("RoadDash_%d" % i, Vector3(float(i) * 4.0, 0.06, 8.0), Vector3(2.0, 0.02, 0.24), Color(0.95, 0.85, 0.3, 1.0))
	# Calçada sul + mini praça
	_add_box("SidewalkSouth", Vector3(0.0, 0.05, 14.2), Vector3(60.0, 0.14, 4.4), Color(0.74, 0.75, 0.77, 1.0))

	# Árvores estilizadas para dar identidade à cidadezinha
	for tree_pos: Vector3 in [
		Vector3(-22.0, 0.0, -4.0),
		Vector3(-4.0, 0.0, -7.5),
		Vector3(16.5, 0.0, -7.5),
		Vector3(-12.0, 0.0, 15.2),
		Vector3(6.0, 0.0, 15.2),
	]:
		_add_stylized_tree(tree_pos)


func _build_home_area() -> void:
	var home_root := Node3D.new()
	home_root.name = "PlayerHome"
	home_root.position = Vector3(-14.0, 0.0, -4.5)
	add_child(home_root)

	# Piso interno acolhedor (casa aberta na frente para fácil acesso)
	_add_box_to(home_root, "Floor", Vector3(0.0, 0.12, 0.0), Vector3(9.5, 0.12, 7.2), Color(0.68, 0.54, 0.4, 1.0))
	# Paredes traseira e laterais
	_add_box_to(home_root, "BackWall", Vector3(0.0, 2.1, -3.5), Vector3(9.5, 4.0, 0.35), Color(0.92, 0.89, 0.82, 1.0))
	_add_box_to(home_root, "LeftWall", Vector3(-4.6, 2.1, 0.0), Vector3(0.35, 4.0, 7.2), Color(0.88, 0.85, 0.78, 1.0))
	_add_box_to(home_root, "RightWall", Vector3(4.6, 2.1, 0.0), Vector3(0.35, 4.0, 7.2), Color(0.88, 0.85, 0.78, 1.0))
	# Telhado inclinado estilizado (parcial para ver dentro)
	_add_box_to(home_root, "RoofBand", Vector3(0.0, 4.2, -2.1), Vector3(10.2, 0.45, 3.6), Color(0.32, 0.44, 0.62, 1.0))

	# Mesa do Computador + Monitor + Scanner
	_add_box_to(home_root, "Desk", Vector3(-1.4, 0.6, -2.0), Vector3(3.6, 0.9, 1.4), Color(0.42, 0.3, 0.22, 1.0))
	_add_box_to(home_root, "Monitor", Vector3(-2.1, 1.5, -2.2), Vector3(1.4, 0.9, 0.18), Color(0.12, 0.15, 0.2, 1.0))
	_add_box_to(home_root, "ScreenGlow", Vector3(-2.1, 1.5, -2.08), Vector3(1.2, 0.72, 0.05), Color(0.2, 0.78, 1.0, 1.0), true)

	# Base luminosa do Scanner
	_add_box_to(home_root, "ScannerPad", Vector3(-0.3, 1.12, -1.9), Vector3(1.2, 0.14, 1.0), Color(0.18, 0.22, 0.28, 1.0))
	_scanner_ring = _add_box_to(home_root, "ScannerBeam", Vector3(-0.3, 1.24, -1.9), Vector3(0.95, 0.08, 0.75), Color(0.25, 0.92, 1.0, 1.0), true)

	# Estante de miniaturas (atualizada dinamicamente com os carros do jogador!)
	_add_box_to(home_root, "ShelfBack", Vector3(2.4, 1.4, -2.8), Vector3(3.6, 2.4, 0.5), Color(0.36, 0.26, 0.18, 1.0))
	_shelf_root = Node3D.new()
	_shelf_root.name = "MiniaturesDisplay"
	_shelf_root.position = Vector3(2.4, 0.3, -2.55)
	home_root.add_child(_shelf_root)

	_add_floating_label(home_root, "SUA CASA\n(Computador & Scanner)", Vector3(0.0, 5.2, -1.0), Color(0.45, 0.88, 1.0, 1.0))

	var interact_pos := Vector3(-14.0, 0.0, -0.5)
	var ring: MeshInstance3D = _add_interact_ring(interact_pos, Color(0.25, 0.85, 1.0, 1.0))
	_interactables.append({
		"kind": "scanner",
		"label": "Usar Scanner & Computador (Casa)",
		"pos": interact_pos,
		"ring": ring,
	})


func _build_shop_building() -> void:
	var shop_root := Node3D.new()
	shop_root.name = "MiniBoxShop"
	shop_root.position = Vector3(6.0, 0.0, -5.0)
	add_child(shop_root)

	_add_box_to(shop_root, "ShopBody", Vector3(0.0, 2.3, 0.0), Vector3(10.0, 4.4, 6.5), Color(0.96, 0.91, 0.84, 1.0))
	_add_box_to(shop_root, "ShopAwning", Vector3(0.0, 3.1, 3.6), Vector3(10.4, 0.45, 1.6), Color(0.92, 0.32, 0.24, 1.0))
	_add_box_to(shop_root, "ShopWindow", Vector3(-2.4, 1.5, 3.28), Vector3(3.4, 1.8, 0.12), Color(0.35, 0.78, 0.96, 1.0), true)
	_add_box_to(shop_root, "ShopDoor", Vector3(2.2, 1.3, 3.28), Vector3(1.8, 2.4, 0.12), Color(0.26, 0.3, 0.38, 1.0))
	_add_box_to(shop_root, "ShopSign", Vector3(0.0, 4.8, 3.2), Vector3(6.8, 1.1, 0.35), Color(0.16, 0.22, 0.34, 1.0))

	_add_floating_label(shop_root, "LOJA MINIBOX\n(Pacotes de Carros & Cartas)", Vector3(0.0, 6.2, 2.5), Color(1.0, 0.78, 0.28, 1.0))

	var interact_pos := Vector3(6.0, 0.0, 0.6)
	var ring: MeshInstance3D = _add_interact_ring(interact_pos, Color(1.0, 0.72, 0.2, 1.0))
	_interactables.append({
		"kind": "shop",
		"label": "Entrar na Loja MiniBox",
		"pos": interact_pos,
		"ring": ring,
	})


func _build_rival_corner() -> void:
	var rival_pos := Vector3(19.0, 0.0, 1.5)
	var npc := _create_character_mesh(Color(0.92, 0.26, 0.22, 1.0), Color(0.15, 0.16, 0.2, 1.0))
	npc.name = "RivalLucasNPC"
	npc.position = rival_pos
	npc.rotation.y = -PI * 0.4
	add_child(npc)

	# Carrinho de exibição do rival ao lado dele
	_add_box("RivalShowcasePedestal", rival_pos + Vector3(1.9, 0.35, -0.4), Vector3(1.5, 0.7, 1.5), Color(0.22, 0.24, 0.28, 1.0))
	_add_box("RivalShowcaseCar", rival_pos + Vector3(1.9, 0.85, -0.4), Vector3(1.1, 0.35, 0.6), Color(0.95, 0.3, 0.22, 1.0))

	_add_floating_label(self, "LUCAS DA ESQUINA\n(Desafio 1v1 · Classe B)", rival_pos + Vector3(0.0, 3.3, 0.0), Color(1.0, 0.42, 0.32, 1.0))

	var ring: MeshInstance3D = _add_interact_ring(rival_pos + Vector3(-1.4, 0.0, 0.8), Color(1.0, 0.32, 0.26, 1.0))
	_interactables.append({
		"kind": "rival",
		"rival_id": "rival_corner_01",
		"label": "Desafiar Lucas da Esquina (1v1)",
		"pos": rival_pos + Vector3(-1.4, 0.0, 0.8),
		"ring": ring,
	})


func _build_ambient_traffic_and_pedestrians() -> void:
	var traffic_configs: Array[Dictionary] = [
		{"x": -22.0, "z": 6.2, "dir": 1.0, "speed": 7.5, "color": Color(0.22, 0.56, 0.86, 1.0)},
		{"x": 24.0, "z": 9.8, "dir": -1.0, "speed": 8.2, "color": Color(0.9, 0.76, 0.24, 1.0)},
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
		{"min_x": -16.0, "max_x": -2.0, "z": 13.8, "speed": 0.45, "t": 0.0, "color": Color(0.32, 0.74, 0.58, 1.0)},
		{"min_x": 4.0, "max_x": 18.0, "z": 14.3, "speed": 0.38, "t": 1.7, "color": Color(0.76, 0.48, 0.88, 1.0)},
	]
	for idx: int in range(ped_configs.size()):
		var cfg: Dictionary = ped_configs[idx]
		var ped := _create_character_mesh(cfg["color"], Color(0.22, 0.24, 0.28, 1.0))
		ped.name = "Pedestrian_%d" % idx
		ped.position = Vector3(cfg["min_x"], 0.0, cfg["z"])
		add_child(ped)
		cfg["node"] = ped
		_pedestrians.append(cfg)


func _build_player() -> void:
	_player = _create_character_mesh(Color(0.18, 0.62, 0.98, 1.0), Color(0.18, 0.2, 0.26, 1.0))
	_player.name = "PlayerCharacter"
	if GameState != null and GameState.has_saved_city_pos:
		_player.position = GameState.saved_city_player_pos
	else:
		_player.position = Vector3(-11.0, 0.0, 2.2)
	add_child(_player)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "CityCamera"
	_camera.fov = 44.0
	_camera.position = _player.position + CAMERA_OFFSET
	add_child(_camera)
	_camera.look_at(_player.position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	_camera.make_current()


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
	lbl.font_size = 42
	lbl.pixel_size = 0.012
	lbl.modulate = color
	lbl.outline_size = 8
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
