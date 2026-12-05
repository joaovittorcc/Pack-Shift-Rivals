class_name CityHubV3Controller
extends Node3D

## Hub 3D da Cidade V3 (9 quarteirões, 240x240m) em PRIMEIRA PESSOA.
## Carrega cidade_v3.glb otimizado + cidade_v3_manifest.json (58 marcadores, 6 rotas, 24 colisores).
## Aplica materiais PBR procedurais, iluminação calibrada por prédio (Pranchas 08-12),
## prateleira dinâmica de 24 slots com carros .glb reais, tráfego vivo e GPS rápido [G].

const CITY_GLB_PATH: String = "res://assets/models/city/cidade_v3.glb"
## Praça Central V4 (gerada por assets/blender/gerar_praca_v4_maquete.py). Se existir, substitui a praça antiga.
const PLAZA_V4_GLB_PATH: String = "res://assets/models/city/praca_v4.glb"
## Retângulo do lote da praça em coordenadas Godot (x mín, x máx, z mín, z máx).
const PLAZA_LOT_RECT := Rect2(-31.5, -31.5, 63.0, 59.4)
## Bar Rota 88 V2 (assets/blender/gerar_bar_rota88_v2.py): interior 26 x 22 m. Se existir, substitui o bar antigo.
const BAR_V2_GLB_PATH: String = "res://assets/models/city/bar_rota88_v2.glb"
## Área do Bar V2 em coordenadas Godot (x, z): prédio + faixa da calçada da frente sem props avulsos.
const BAR_V2_RECT := Rect2(47.0, 52.6, 27.6, 24.0)
const HOUSE_FINISH: PackedScene = preload("res://assets/models/city/casa_v3_acabamento.glb")
const HOUSE_TROPHY: PackedScene = preload("res://assets/models/city/casa_v3_trofeu.glb")
const RIVALS_CAFE_SCENE: PackedScene = preload("res://scenes/city/rivals_cafe.tscn")
const RIVALS_CAFE_WORLD_POS := Vector3(-16.0, 0.27, 65.0)
const RIVALS_CAFE_WORLD_YAW: float = PI
const CITY_MANIFEST_PATH: String = "res://data/city/cidade_v3_manifest.json"
const KENNEY_TRUCKS: Array[String] = [
	"res://assets/kenney_racing/models/vehicle-truck-green.glb",
	"res://assets/kenney_racing/models/vehicle-truck-yellow.glb",
	"res://assets/kenney_racing/models/vehicle-truck-red.glb",
	"res://assets/kenney_racing/models/vehicle-truck-purple.glb",
]
const PROP_PLANT: String = "res://assets/models/props/prop_potted_plant.glb"
const PROP_CAFE_SET: String = "res://assets/models/props/prop_cafe_table_set.glb"
const PROP_PEDESTAL: String = "res://assets/models/props/prop_display_pedestal.glb"
const PROP_PACK_STACK: String = "res://assets/models/props/prop_pack_box_stack.glb"
const PROP_AFRAME: String = "res://assets/models/props/prop_aframe_sign.glb"
const PROP_CHERRY_TREE: String = "res://assets/models/props/prop_cherry_blossom_tree.glb"

const WALK_SPEED: float = 8.2
const SPRINT_SPEED: float = 15.0
const JUMP_VELOCITY: float = 4.6
const GRAVITY: float = 18.0
const BASE_MOUSE_SENSITIVITY: float = 0.0024
const EYE_HEIGHT: float = 1.62
const INTERACT_RADIUS: float = 4.6
const STEP_HEIGHT: float = 0.32
const WORLD_LIMIT: float = 114.0

var _manifest: Dictionary = {}
var _markers: Dictionary = {}
var _sky_controller: DayNightSkyController
var _city_root: Node3D
var _plaza_v4: Node3D
var _plaza_v4_mats: Dictionary = {}
var _bar_v2: Node3D
var _loja3: Node3D  ## Loja 3 — Boutique Rivals Shop (modelo próprio, ver CityV3RivalsShop)
var _loja2: Node3D  ## Loja 2 — Garagem Turbo Pro (modelo próprio, ver CityV3TurboPro)
var _rivals_cafe: RivalsCafeWrapper
var _garage_door: Node3D
var _garage_door_open: bool = true
var _garage_door_open_pitch: float = 0.0
var _garage_door_tween: Tween
var _front_door: Node3D
var _front_door_open: bool = true
var _front_door_open_yaw: float = 0.0
var _front_door_tween: Tween

var _player: CharacterBody3D
var _noclip: bool = false  # debug: F2 liga/desliga voo atravessando paredes (só build de desenvolvimento)
var _camera: Camera3D
var _shelf_root: Node3D
var _trophy_root: Node3D
var _display_mounts: Node3D
var _scanner_ring: MeshInstance3D
var _ui: CityUIController

var _gps_layer: CanvasLayer
var _gps_panel: PanelContainer
var _gps_list: VBoxContainer
var _gps_open: bool = false
var _gps_destinations: Array[Dictionary] = []

var _interactables: Array[Dictionary] = []
var _active_interactable: Dictionary = {}
var _traffic_agents: Array[Dictionary] = []
var _animated_npcs: Array[Dictionary] = []
var _spinning_showcases: Array[Node3D] = []
var _ambient_air_particles: GPUParticles3D = null
var _anim_clock: float = 0.0

var _yaw: float = 0.0
var _pitch: float = -0.04
var _walk_time: float = 0.0
var _footstep_distance: float = 0.0
var _alternate_step: bool = false
var _cam_bob_weight: float = 0.0
var _cam_roll: float = 0.0
var _cam_land_dip: float = 0.0
var _was_in_air: bool = false
var _sprint_intensity: float = 0.0
var _previous_screen_space_aa: Viewport.ScreenSpaceAA


const CANDY_MATTE := preload("res://scripts/city/city_v3_candy_matte.gd")
const HORIZON := preload("res://scripts/city/city_v3_horizon.gd")
const NEIGHBORHOOD := preload("res://scripts/city/city_v3_neighborhood.gd")


func _ready() -> void:
	_previous_screen_space_aa = get_viewport().screen_space_aa
	if _previous_screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED:
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_load_manifest()
	# Vizinhança da casa (2026-12-04): prédios trocados por casas e lanchonete saem dos colisores/ACs.
	var original_colliders: Array = _manifest.get("building_colliders", []) as Array
	_manifest["building_colliders"] = NEIGHBORHOOD.filter_colliders(original_colliders)
	_build_environment()
	_build_city_v3_geometry()
	if _city_root != null:
		NEIGHBORHOOD.build(_city_root, _sky_controller, original_colliders)
		NEIGHBORHOOD.build_cafe_block(_city_root, _sky_controller)
		NEIGHBORHOOD.build_bar_block(_city_root, _sky_controller)
		NEIGHBORHOOD.build_shop_and_posto(_city_root, _sky_controller)
		NEIGHBORHOOD.build_storefronts(_city_root, _sky_controller, _manifest.get("building_colliders", []) as Array)
	_build_interior_lighting()
	_build_markers_and_npcs()
	CitySkyCharactersStaging.attach_to(self)
	_build_concept_art_polish()
	_build_traffic_from_manifest()
	if _city_root != null:
		CANDY_MATTE.apply(_city_root)
		HORIZON.build(_city_root, _sky_controller)
	_build_player_first_person()
	_build_ui()
	_build_gps_overlay()
	refresh_home_shelf()
	_capture_mouse_if_allowed()
	if AudioManager != null:
		AudioManager.set_music_mode("city")


func _exit_tree() -> void:
	if is_instance_valid(AudioManager):
		AudioManager.stop_city_audio()
	get_viewport().screen_space_aa = _previous_screen_space_aa
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	_anim_clock += delta
	_update_traffic(delta)

	var ppos: Vector3 = get_player_position()
	for npc_anim: Dictionary in _animated_npcs:
		NpcCharacterFactory.update_npc_idle(npc_anim, _anim_clock, ppos, delta)

	for sc: Node3D in _spinning_showcases:
		if is_instance_valid(sc):
			sc.rotate_y(delta * 0.9)

	if _scanner_ring != null:
		_scanner_ring.rotate_y(delta * 1.6)

	if _ambient_air_particles != null and is_instance_valid(_ambient_air_particles):
		_ambient_air_particles.global_position = Vector3(ppos.x, ppos.y + 2.2, ppos.z)

	if _ui != null:
		_ui.update_hud_player(ppos, _yaw, delta)
	if _sky_controller != null and AudioManager != null:
		AudioManager.update_city_ambience(_sky_controller.time_of_day, delta)

	var ui_blocking: bool = _gps_open or (_ui != null and _ui.is_any_ui_open())
	if ui_blocking:
		_footstep_distance = 0.0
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
		if is_inside_plaza_lot(get_player_position()) and GameState.visit_plaza():
			_ui.refresh_hud()
			_ui.show_toast("Tutorial concluído! Acompanhe as Copas Rivals no celular [J].")


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F2:
		_set_noclip(not _noclip)
		get_viewport().set_input_as_handled()
		return

	if _gps_open:
		if event is InputEventKey and event.pressed and not event.echo:
			var k: Key = (event as InputEventKey).keycode
			if k == KEY_ESCAPE or k == KEY_G or k == KEY_M:
				_set_gps_open(false)
		return

	if _ui != null and _ui.is_modal_open():
		if event is InputEventKey and event.pressed and not event.echo:
			if (event as InputEventKey).keycode == KEY_ESCAPE:
				_ui.close_all_modals()
				_capture_mouse_if_allowed()
		return

	if _ui != null and _ui.hud_overlay != null and _ui.hud_overlay.is_overlay_open():
		if event is InputEventKey and event.pressed and not event.echo:
			var ok_key: Key = (event as InputEventKey).keycode
			if ok_key == KEY_ESCAPE:
				_ui.hud_overlay.handle_escape()
				get_viewport().set_input_as_handled()
			elif ok_key == KEY_TAB:
				_ui.hud_overlay.toggle_backpack()
				get_viewport().set_input_as_handled()
			elif ok_key == KEY_M or ok_key == KEY_G:
				_ui.hud_overlay.toggle_map()
				get_viewport().set_input_as_handled()
			elif ok_key == KEY_J:
				_ui.hud_overlay.open_missions_direct()
				get_viewport().set_input_as_handled()
			elif ok_key == KEY_P:
				_ui.hud_overlay.open_phone("home")
				get_viewport().set_input_as_handled()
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
		_pitch = clampf(_pitch - motion.relative.y * sens, -1.25, 1.25)
		_apply_look_rotation()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = (event as InputEventKey).keycode
		if key == KEY_E and not _active_interactable.is_empty():
			_trigger_interactable(_active_interactable)
		elif key == KEY_N and _sky_controller != null:
			var clock_txt: String = _sky_controller.advance_phase()
			if AudioManager != null:
				AudioManager.play_sfx("click")
			if _ui != null:
				_ui.refresh_hud()
				_ui.show_toast("Horário alterado: %s" % clock_txt, Color(1.0, 0.88, 0.42, 1.0))
		elif key == KEY_M or key == KEY_G:
			if _ui != null and _ui.hud_overlay != null:
				_ui.hud_overlay.toggle_map()
			else:
				_set_gps_open(true)
		elif key == KEY_TAB or key == KEY_I:
			if _ui != null and _ui.hud_overlay != null:
				_ui.hud_overlay.toggle_backpack()
			elif _ui != null:
				_ui.open_album()
		elif key == KEY_J:
			if _ui != null and _ui.hud_overlay != null:
				_ui.hud_overlay.open_missions_direct()
		elif key == KEY_P:
			if _ui != null and _ui.hud_overlay != null:
				_ui.hud_overlay.open_phone("home")
		elif key == KEY_ESCAPE:
			if _ui != null:
				_ui.open_pause_menu()


func get_player_position() -> Vector3:
	return _player.global_position if _player != null else _marker_vec("SPAWN_JOGADOR", Vector3(-79.5, 0.36, 68.5))


func recapture_mouse() -> void:
	_capture_mouse_if_allowed()


func _capture_mouse_if_allowed() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _gps_open and (_ui == null or not _ui.is_any_ui_open()):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_look_rotation() -> void:
	if _player != null:
		_player.rotation.y = _yaw
	if _camera != null:
		_camera.rotation.x = _pitch


func _load_manifest() -> void:
	if not FileAccess.file_exists(CITY_MANIFEST_PATH):
		return
	var f: FileAccess = FileAccess.open(CITY_MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_manifest = parsed as Dictionary
		if _manifest.has("markers") and _manifest["markers"] is Dictionary:
			_markers = _manifest["markers"] as Dictionary


func _marker_vec(marker_name: String, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if _markers.has(marker_name) and _markers[marker_name] is Array:
		var arr: Array = _markers[marker_name] as Array
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


# --- 1. ATMOSFERA & CÉU VIVO COM CICLO DIA/NOITE ---

func _build_environment() -> void:
	_sky_controller = DayNightSkyController.new()
	_sky_controller.name = "DayNightSky"
	add_child(_sky_controller)

	# Postes noturnos curados nos pontos de maior movimento (acendem suavemente ao anoitecer)
	_sky_controller.register_night_street_lights([
		Vector3(-78.8, 5.2, 56.0),  # Frente da Casa / Garagem
		Vector3(-56.0, 5.4, 48.0),  # Avenida Oeste
		Vector3(-25.0, 5.4, 48.0),  # Frente MiniBox
		Vector3(0.0, 5.4, 48.0),    # Avenida Central
		Vector3(30.0, 5.4, 48.0),   # Avenida Leste
		Vector3(60.0, 5.4, 52.0),   # Frente Bar Rota 88
		Vector3(-25.0, 5.4, 30.0),  # Avenida lado Praça Oeste
		Vector3(0.0, 4.4, 25.0),    # Portal sul da Praça
		Vector3(25.0, 5.4, 30.0),   # Avenida lado Praça Leste
		Vector3(0.0, 7.0, -21.0),   # Palco Rivals Cup (Praça V4, norte)
		Vector3(0.0, 6.0, -4.0),    # Arena central
		Vector3(21.0, 4.5, 3.0),    # Fonte (Praça V4, leste)
		Vector3(-48.0, 5.4, -12.0), # Frente Garagem Turbo Pro
		Vector3(48.0, 5.4, -12.0),  # Frente Boutique Colecionador
		Vector3(70.0, 5.8, -55.0),  # Posto Octane
	])


# --- 2. GEOMETRIA CIDADE V3 (.GLB OTIMIZADO POR SETOR + PBR + COLISÕES) ---

func _build_city_v3_geometry() -> void:
	# Chão de segurança invisível para impedir queda caso algum ponto tenha folga
	var safety_body := StaticBody3D.new()
	safety_body.name = "SafetyGround"
	var safety_col := CollisionShape3D.new()
	var safety_box := BoxShape3D.new()
	safety_box.size = Vector3(260.0, 1.0, 260.0)
	safety_col.shape = safety_box
	safety_col.position = Vector3(0.0, -0.52, 0.0)
	safety_body.add_child(safety_col)
	add_child(safety_body)

	if not ResourceLoader.exists(CITY_GLB_PATH):
		push_warning("Cidade V3 GLB não encontrado em: %s" % CITY_GLB_PATH)
		return

	var packed: PackedScene = load(CITY_GLB_PATH) as PackedScene
	if packed == null:
		return

	_city_root = packed.instantiate() as Node3D
	_city_root.name = "CidadeV3Art"
	add_child(_city_root)

	var trimesh_sectors: Array[String] = [
		"Sector_00_Terreno",
		"Sector_01_Vias",
		"Sector_02_Calcadas",
		"Sector_03_Praca",
		"Sector_06_TurboPro",
		"Sector_07_Boutique",
		"Sector_08_BarRota88",
		"Sector_09_Posto",
		"Sector_12_Veiculos",
	]

	var use_plaza_v4: bool = ResourceLoader.exists(PLAZA_V4_GLB_PATH)
	if use_plaza_v4:
		trimesh_sectors.erase("Sector_03_Praca")
	var use_bar_v2: bool = ResourceLoader.exists(BAR_V2_GLB_PATH)
	if use_bar_v2:
		trimesh_sectors.erase("Sector_08_BarRota88")
	var use_loja3: bool = ResourceLoader.exists(CityV3RivalsShop.GLB_PATH)
	if use_loja3:
		trimesh_sectors.erase("Sector_07_Boutique")
	var use_loja2: bool = ResourceLoader.exists(CityV3TurboPro.GLB_PATH)
	if use_loja2:
		trimesh_sectors.erase("Sector_06_TurboPro")
	_process_glb_node(_city_root, trimesh_sectors)
	_remove_glb_traffic_signals()
	if CityV3VegetationV2.available():
		_remove_legacy_street_trees()
	if use_plaza_v4:
		_build_plaza_v4()
	if use_bar_v2:
		_build_bar_v2()
	if use_loja3:
		var old_boutique: Node3D = _city_root.find_child("Sector_07_Boutique", true, false) as Node3D
		if old_boutique != null:
			old_boutique.hide()
		_loja3 = CityV3RivalsShop.build(_city_root, _sky_controller)
	if use_loja2:
		var old_turbo: Node3D = _city_root.find_child("Sector_06_TurboPro", true, false) as Node3D
		if old_turbo != null:
			old_turbo.hide()
		_loja2 = CityV3TurboPro.build(_city_root, _sky_controller)
	_rivals_cafe = RIVALS_CAFE_SCENE.instantiate() as RivalsCafeWrapper
	_rivals_cafe.name = "Loja1_RivalsCafe"
	_rivals_cafe.show_optional_sidewalk = false
	_rivals_cafe.position = RIVALS_CAFE_WORLD_POS
	_rivals_cafe.rotation.y = RIVALS_CAFE_WORLD_YAW
	_city_root.add_child(_rivals_cafe)
	_apply_small_prop_culling(_rivals_cafe, 1.8, 48.0)
	# Remove a árvore antiga da calçada (-18.5, 50.12) que tapava a fachada/letreiro do Rivals Café.
	var cafe_furniture: MeshInstance3D = _city_root.find_child("Sector_11_Mobiliario", true, false) as MeshInstance3D
	if cafe_furniture != null:
		_strip_mesh_triangles_in_box(cafe_furniture, AABB(Vector3(-20.2, -0.5, 48.6), Vector3(3.4, 8.0, 3.0)))
	var house: Node3D = HOUSE_FINISH.instantiate() as Node3D
	_city_root.add_child(house)
	_apply_small_prop_culling(house, 1.8, 48.0)
	_display_mounts = house.find_child("SuportesExposicao", true, false) as Node3D
	var house_base: MeshInstance3D = house.find_child("CasaPrincipalBase", true, false) as MeshInstance3D
	_process_glb_node(house_base, ["CasaPrincipalBase"])
	var furniture_collision: MeshInstance3D = house.find_child("CasaPrincipalColisao", true, false) as MeshInstance3D
	furniture_collision.hide()
	furniture_collision.create_trimesh_collision()
	_add_house_stair_collision()

	# Colisores BoxShape3D simplificados para os 24 prédios de fundo (zero peso na física)
	if _manifest.has("building_colliders") and _manifest["building_colliders"] is Array:
		var edif_body := StaticBody3D.new()
		edif_body.name = "SecondaryBuildingColliders"
		add_child(edif_body)
		for entry: Variant in _manifest["building_colliders"]:
			if not (entry is Dictionary):
				continue
			var d: Dictionary = entry as Dictionary
			var c_arr: Array = d.get("center", [0, 0, 0])
			var s_arr: Array = d.get("size", [1, 1, 1])
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(float(s_arr[0]), float(s_arr[1]), float(s_arr[2]))
			cs.shape = bx
			cs.position = Vector3(float(c_arr[0]), float(c_arr[1]), float(c_arr[2]))
			edif_body.add_child(cs)


func _apply_small_prop_culling(node: Node, max_diag: float, vis_end: float) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nm: String = String(mi.name)
		if mi.mesh != null and nm != "CasaPrincipalBase" and nm != "CasaPrincipalColisao" and not nm.begins_with("Prop_Porta") and not nm.begins_with("Prop_Portao") and not nm.begins_with("Letreiro"):
			var diag: float = mi.mesh.get_aabb().size.length()
			if diag <= max_diag:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = vis_end
	for child: Node in node.get_children():
		_apply_small_prop_culling(child, max_diag, vis_end)


func _add_house_stair_collision() -> void:
	# Rampa invisível por cima dos degraus. A cápsula segue uma superfície contínua.
	# As medidas vão da aproximação ao primeiro espelho até o piso do patamar.
	var bottom_left := Vector3(-89.58, 0.36, 63.66)
	var bottom_right := Vector3(-88.02, 0.36, 63.66)
	var top_left := Vector3(-89.58, 3.639, 69.43)
	var top_right := Vector3(-88.02, 3.639, 69.43)
	var landing_offset := Vector3(0.0, 0.0, 0.4)
	var ramp := ConcavePolygonShape3D.new()
	ramp.backface_collision = true
	ramp.set_faces(PackedVector3Array([
		bottom_left, top_left, bottom_right,
		bottom_right, top_left, top_right,
		top_left, top_left + landing_offset, top_right,
		top_right, top_left + landing_offset, top_right + landing_offset,
	]))
	var collision := CollisionShape3D.new()
	collision.shape = ramp
	var body := StaticBody3D.new()
	body.name = "HouseStairRamp"
	body.add_child(collision)
	_city_root.add_child(body)


# --- PRAÇA CENTRAL V4 (arena, palco ao norte, pista em oito, 3 bases de rivais) ---

func _build_plaza_v4() -> void:
	var old_plaza: Node3D = _city_root.find_child("Sector_03_Praca", true, false) as Node3D
	if old_plaza != null:
		old_plaza.hide()
	# O poste da calçada no eixo da entrada sul fica dentro da malha única do mobiliário: recorta só ele.
	var furniture: MeshInstance3D = _city_root.find_child("Sector_11_Mobiliario", true, false) as MeshInstance3D
	if furniture != null:
		_strip_mesh_triangles_in_box(furniture, AABB(Vector3(-0.9, -0.5, 28.9), Vector3(1.8, 8.0, 2.8)))

	var packed: PackedScene = load(PLAZA_V4_GLB_PATH) as PackedScene
	if packed == null:
		return
	_plaza_v4 = packed.instantiate() as Node3D
	_plaza_v4.name = "PracaV4"
	_city_root.add_child(_plaza_v4)
	_prepare_plaza_v4_node(_plaza_v4)
	_build_plaza_v4_light_cones()


## Cones de luz quentes: refletores do palco (acesos o dia todo, fortes à noite) e postes da praça
## (acendem ao anoitecer). A neblina volumétrica do céu deixa os feixes visíveis.
func _build_plaza_v4_light_cones() -> void:
	var holder := Node3D.new()
	holder.name = "PracaV4Luzes"
	_plaza_v4.add_child(holder)
	var stage_target: Vector3 = _plaza_v4_marker("ALVO_LUZ_PALCO", Vector3(0.0, 1.6, -25.0))
	# Neblina local do palco: segura o feixe dos refletores (leve de dia, densa à noite)
	var stage_fog_mat := FogMaterial.new()
	stage_fog_mat.albedo = Color(1.0, 0.92, 0.82)
	stage_fog_mat.edge_fade = 0.35
	var stage_fog := FogVolume.new()
	stage_fog.name = "NeblinaPalco"
	stage_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	stage_fog.size = Vector3(17.0, 9.0, 9.0)
	stage_fog.material = stage_fog_mat
	holder.add_child(stage_fog)
	stage_fog.global_position = stage_target + Vector3(0.0, 3.4, 1.5)
	if _sky_controller != null:
		_sky_controller.register_mood_fog(stage_fog_mat, 0.012, 0.05)
	var lamp_fog_mat := FogMaterial.new()
	lamp_fog_mat.albedo = Color(1.0, 0.9, 0.78)
	lamp_fog_mat.edge_fade = 0.5
	if _sky_controller != null:
		_sky_controller.register_mood_fog(lamp_fog_mat, 0.0, 0.035)
	var warm_tints: Array[Color] = [Color(1.0, 0.82, 0.55), Color(1.0, 0.7, 0.5), Color(1.0, 0.7, 0.5), Color(1.0, 0.82, 0.55)]
	for i: int in range(4):
		var p: Vector3 = _plaza_v4_marker("LUZ_PALCO_%d" % (i + 1), Vector3.INF)
		if p == Vector3.INF:
			continue
		var spot := SpotLight3D.new()
		spot.name = "RefletorPalco_%d" % (i + 1)
		holder.add_child(spot)
		spot.global_position = p
		# Cruza os feixes: refletores da esquerda miram à direita do centro e vice-versa
		spot.look_at(stage_target + Vector3(-signf(p.x) * 1.6, 0.0, 0.0), Vector3.UP)
		spot.light_color = warm_tints[i]
		spot.spot_range = 16.0
		spot.spot_angle = 17.0
		spot.spot_attenuation = 0.6
		spot.light_volumetric_fog_energy = 9.0
		spot.shadow_enabled = false
		if _sky_controller != null:
			_sky_controller.register_mood_light(spot, 2.2, 7.5)
	for i: int in range(1, 32):
		var lp: Vector3 = _plaza_v4_marker("LUZ_POSTE_%02d" % i, Vector3.INF)
		if lp == Vector3.INF:
			break
		var lamp := SpotLight3D.new()
		lamp.name = "PostePraca_%02d" % i
		holder.add_child(lamp)
		lamp.global_position = lp
		lamp.rotation = Vector3(-PI * 0.5, 0.0, 0.0)  # aponta para o chão
		lamp.light_color = Color(1.0, 0.78, 0.5)
		lamp.spot_range = 7.0
		lamp.spot_angle = 42.0
		lamp.spot_attenuation = 0.8
		lamp.light_volumetric_fog_energy = 4.0
		lamp.shadow_enabled = false
		if _sky_controller != null:
			_sky_controller.register_mood_light(lamp, 0.0, 3.2)
		var lamp_fog := FogVolume.new()
		lamp_fog.name = "NeblinaPoste_%02d" % i
		lamp_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_CYLINDER
		lamp_fog.size = Vector3(4.6, 4.0, 4.6)
		lamp_fog.material = lamp_fog_mat
		holder.add_child(lamp_fog)
		lamp_fog.global_position = lp + Vector3(0.0, -1.9, 0.0)


func _prepare_plaza_v4_node(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		for surf_idx: int in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(surf_idx, _polish_plaza_v4_material(mi.get_active_material(surf_idx)))
		if mi.name == "PV4_01_PISO":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mi.name == "PV4_11_MOBILIARIO":
			mi.visibility_range_end = 135.0
		mi.create_trimesh_collision()
	for child: Node in node.get_children():
		_prepare_plaza_v4_node(child)


## Mantém as cores autorais da praça (paleta quente do Blender) e só dá acabamento:
## leve variação de tom nos pisos e gramados, rugosidade macia e brilho noturno nas lâmpadas.
func _polish_plaza_v4_material(src: Material) -> Material:
	if not (src is StandardMaterial3D):
		return src
	var key: String = src.resource_name
	if _plaza_v4_mats.has(key):
		return _plaza_v4_mats[key] as Material
	var mat: StandardMaterial3D = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
	var lname: String = key.to_lower()
	# Só pisos e gramado ganham variação, fina e de baixo contraste (sem manchas); pedra, madeira e copas ficam lisas.
	# O Bar V2 (materiais "BAR2 | ...") fica liso: o ruído fazia anéis no piso de tábuas.
	if not key.begins_with("BAR2"):
		if "piso" in lname:
			# Segura o albedo dos pisos claros para não estourar de manhã/tarde mantendo detalhe quente.
			mat.albedo_color = mat.albedo_color.darkened(0.18)
			mat.roughness = maxf(mat.roughness, 0.90)
		elif "pedra" in lname:
			mat.albedo_color = mat.albedo_color.darkened(0.15)
			mat.roughness = maxf(mat.roughness, 0.86)
		elif "cerejeira" in lname:
			# O ajuste de tom das cerejeiras ocorre em CityV3VegetationSystem._make_wind_material (evita escurecer 2x).
			mat.roughness = maxf(mat.roughness, 0.88)
	var textured: bool = not key.begins_with("BAR2") and ("grama" in lname or "piso" in lname or "terra" in lname)
	if textured:
		mat.roughness = maxf(mat.roughness, 0.88)
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.6, 0.6, 0.6)
		if DisplayServer.get_name() != "headless":
			var seed_val: int = absi(hash(key)) % 997
			mat.albedo_texture = PBRMaterialFactory._make_noise_tex(128, 0.12, Color(0.90, 0.89, 0.88), Color(1.01, 1.0, 0.99), seed_val)
	if "lamp" in lname and _sky_controller != null:
		_sky_controller.register_night_emissive_material(mat)
	_plaza_v4_mats[key] = mat
	return mat


# --- BAR ROTA 88 V2 (fachada de tijolo com toldos e neon, salão 26 x 22 m com pista central) ---

func _build_bar_v2() -> void:
	var old_bar: Node3D = _city_root.find_child("Sector_08_BarRota88", true, false) as Node3D
	if old_bar != null:
		old_bar.hide()
	# Árvore da calçada que ficaria colada na porta nova (está na malha única do mobiliário)
	var furniture: MeshInstance3D = _city_root.find_child("Sector_11_Mobiliario", true, false) as MeshInstance3D
	if furniture != null:
		_strip_mesh_triangles_in_box(furniture, AABB(Vector3(59.8, -0.5, 48.8), Vector3(3.4, 8.0, 2.6)))
	var packed: PackedScene = load(BAR_V2_GLB_PATH) as PackedScene
	if packed == null:
		return
	_bar_v2 = packed.instantiate() as Node3D
	_bar_v2.name = "BarRota88V2"
	_city_root.add_child(_bar_v2)
	_prepare_plaza_v4_node(_bar_v2)  # mesmo acabamento leve + colisão trimesh da praça
	_build_bar_v2_lights()


func _bar_v2_marker(marker_name: String, fallback: Vector3) -> Vector3:
	if _bar_v2 == null:
		return fallback
	var n: Node3D = _bar_v2.find_child(marker_name, true, false) as Node3D
	return n.global_position if n != null else fallback


func _bar_v2_markers(prefix: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if _bar_v2 == null:
		return out
	for child: Node in _bar_v2.get_children():
		if child is Node3D and String(child.name).begins_with(prefix):
			out.append(child as Node3D)
	return out


## Salão sempre aceso (quente, sem sombra), pendentes e lâmpadas da pista como cones para baixo,
## neon vermelho e lanternas da fachada que acendem ao anoitecer.
func _build_bar_v2_lights() -> void:
	var holder := Node3D.new()
	holder.name = "BarV2Luzes"
	_bar_v2.add_child(holder)
	for mk: Node3D in _bar_v2_markers("LUZ_BAR_SALAO"):
		var o := OmniLight3D.new()
		holder.add_child(o)
		o.global_position = mk.global_position
		o.light_color = Color(1.0, 0.74, 0.46)
		o.light_energy = 1.25
		o.omni_range = 10.0
		o.shadow_enabled = false
	for prefix: String in ["LUZ_BAR_PENDENTE", "LUZ_BAR_PISTA"]:
		for mk: Node3D in _bar_v2_markers(prefix):
			var sp := SpotLight3D.new()
			holder.add_child(sp)
			sp.global_position = mk.global_position
			sp.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
			sp.light_color = Color(1.0, 0.76, 0.48)
			sp.light_energy = 3.2 if prefix == "LUZ_BAR_PISTA" else 2.4
			sp.spot_range = 5.0
			sp.spot_angle = 48.0 if prefix == "LUZ_BAR_PISTA" else 40.0
			sp.shadow_enabled = false
	var neon: Vector3 = _bar_v2_marker("LUZ_BAR_NEON", Vector3.INF)
	if neon != Vector3.INF:
		var n := OmniLight3D.new()
		holder.add_child(n)
		n.global_position = neon
		n.light_color = Color(1.0, 0.32, 0.36)
		n.light_energy = 1.4
		n.omni_range = 6.5
	for mk: Node3D in _bar_v2_markers("LUZ_BAR_LANTERNA"):
		var l := OmniLight3D.new()
		holder.add_child(l)
		l.global_position = mk.global_position
		l.light_color = Color(1.0, 0.76, 0.46)
		l.omni_range = 5.5
		l.shadow_enabled = false
		if _sky_controller != null:
			_sky_controller.register_mood_light(l, 0.0, 2.2)


func _plaza_v4_marker(marker_name: String, fallback: Vector3) -> Vector3:
	if _plaza_v4 == null:
		return fallback
	var n: Node3D = _plaza_v4.find_child(marker_name, true, false) as Node3D
	return n.global_position if n != null else fallback


static func is_inside_plaza_lot(pos: Vector3) -> bool:
	return PLAZA_LOT_RECT.has_point(Vector2(pos.x, pos.z))


## A vegetação V2 substitui as árvores e canteiros antigos que vinham na malha única do mobiliário
## (superfícies de terra, tronco e copas); postes, bancos e lixeiras continuam.
func _remove_legacy_street_trees() -> void:
	var furniture: MeshInstance3D = _city_root.find_child("Sector_11_Mobiliario", true, false) as MeshInstance3D
	if furniture == null or not (furniture.mesh is ArrayMesh):
		return
	var src: ArrayMesh = furniture.mesh as ArrayMesh
	var drop: Array[String] = ["PSR | soil", "PSR | wood", "PSR | leaf", "PSR | leaf2", "PSR | leaf3"]
	var out := ArrayMesh.new()
	for s: int in range(src.get_surface_count()):
		var mat: Material = furniture.get_active_material(s)
		var mname: String = src.surface_get_material(s).resource_name if src.surface_get_material(s) != null else ""
		if mname in drop:
			continue
		out.add_surface_from_arrays(src.surface_get_primitive_type(s), src.surface_get_arrays(s))
		out.surface_set_material(out.get_surface_count() - 1, mat)
	furniture.mesh = out


## Esquinas (2026-12-03): os semáforos de caixa da malha do mobiliário ficavam em cima da entrada da faixa
## de pedestres. Saem todos; os semáforos ficam só em CityV3LivingProps, fora da linha de caminhada.
func _remove_glb_traffic_signals() -> void:
	var furniture: MeshInstance3D = _city_root.find_child("Sector_11_Mobiliario", true, false) as MeshInstance3D
	if furniture == null:
		return
	for p: Vector2 in [
		Vector2(-46.15, 51.7), Vector2(-33.85, 28.3), Vector2(33.85, 51.7), Vector2(46.15, 28.3),
		Vector2(-46.15, -32.0), Vector2(-33.85, -48.0), Vector2(33.85, -32.0), Vector2(46.15, -48.0),
	]:
		_strip_mesh_triangles_in_box(furniture, AABB(Vector3(p.x - 0.6, 0.3, p.y - 0.6), Vector3(1.2, 4.6, 1.2)))


func _strip_mesh_triangles_in_box(mi: MeshInstance3D, box: AABB) -> void:
	var src: ArrayMesh = mi.mesh as ArrayMesh
	if src == null:
		return
	var xf: Transform3D = mi.global_transform
	var out := ArrayMesh.new()
	var overrides: Array[Material] = []
	for s: int in range(src.get_surface_count()):
		overrides.append(mi.get_surface_override_material(s))
		var arrays: Array = src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if not idx.is_empty() and src.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
			var kept := PackedInt32Array()
			for t: int in range(0, idx.size(), 3):
				var centroid: Vector3 = xf * ((verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0)
				if not box.has_point(centroid):
					kept.append(idx[t])
					kept.append(idx[t + 1])
					kept.append(idx[t + 2])
			if kept.is_empty():
				overrides.pop_back()
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(src.surface_get_primitive_type(s), arrays)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
	mi.mesh = out
	for s: int in range(overrides.size()):
		mi.set_surface_override_material(s, overrides[s])


## Calçadas (2026-12-03): passeio em placas, lote em pavers e meio-fio claro. Outros materiais seguem iguais.
func _sidewalk_material_for(base: StandardMaterial3D) -> StandardMaterial3D:
	var n: String = base.resource_name.to_lower()
	if "paver2" in n:
		return base
	if "concrete" in n:
		return PBRMaterialFactory.get_sidewalk_material("slab")
	if "paver" in n:
		return PBRMaterialFactory.get_sidewalk_material("lot")
	if "curb" in n:
		return PBRMaterialFactory.get_sidewalk_material("curb")
	return base


func _process_glb_node(node: Node, trimesh_sectors: Array[String]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.name == "Sector_04_Casa" or mi.name == "Sector_05_Minibox":
			mi.hide()
			return
		if mi.mesh != null:
			var house_surface: bool = mi.name in [&"CasaPrincipalBase", &"Prop_PortaCasa", &"Prop_PortaoGaragem"]
			for surf_idx: int in range(mi.mesh.get_surface_count()):
				var src_mat: Material = mi.get_active_material(surf_idx)
				var pbr_mat: StandardMaterial3D = PBRMaterialFactory.upgrade_city_v3_material(src_mat, house_surface)
				if mi.name == "Sector_02_Calcadas":
					pbr_mat = _sidewalk_material_for(pbr_mat)
				mi.set_surface_override_material(surf_idx, pbr_mat)
				if _sky_controller != null:
					var mname: String = pbr_mat.resource_name.to_lower()
					if "lamp" in mname or "window2" in mname:
						_sky_controller.register_night_emissive_material(pbr_mat)
					elif "asphalt" in mname:
						_sky_controller.register_wet_road_material(pbr_mat)

		if mi.name == "Prop_PortaoGaragem":
			_garage_door = mi
			_garage_door_open_pitch = mi.rotation.x
			_add_house_door_collision(mi)
			_build_garage_door_panels(mi)
		elif mi.name == "Prop_PortaCasa":
			_prepare_house_front_door(mi)
		elif trimesh_sectors.has(mi.name):
			mi.create_trimesh_collision()

	for child: Node in node.get_children():
		_process_glb_node(child, trimesh_sectors)


func _add_house_door_collision(leaf: MeshInstance3D) -> void:
	var bounds: AABB = leaf.get_aabb()
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = bounds.get_center()
	var body := StaticBody3D.new()
	body.add_child(collider)
	leaf.add_child(body)


func _build_garage_door_panels(leaf: MeshInstance3D) -> void:
	var bounds: AABB = leaf.get_aabb()
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color(0.31, 0.34, 0.39)
	finish.roughness = 0.48
	finish.metallic = 0.22
	var seam_mat := StandardMaterial3D.new()
	seam_mat.albedo_color = Color(0.16, 0.18, 0.22)
	seam_mat.roughness = 0.62
	var backing_center: Vector3 = bounds.get_center()
	backing_center.z = bounds.position.z
	var backing_size := Vector3(bounds.size.x, bounds.size.y, 0.033)
	var backing: MeshInstance3D = _add_box_to(leaf, "GarageDoorBacking", backing_center, backing_size, seam_mat.albedo_color)
	backing.material_override = seam_mat
	var panel_count: int = 10
	var pitch: float = bounds.size.y / float(panel_count)
	var rib := BoxMesh.new()
	rib.size = Vector3(bounds.size.x - 0.024, pitch - 0.016, 0.028)
	var panels := MultiMesh.new()
	panels.transform_format = MultiMesh.TRANSFORM_3D
	panels.mesh = rib
	panels.instance_count = panel_count
	for index: int in range(panel_count):
		var center := Vector3(bounds.get_center().x, bounds.position.y + (float(index) + 0.5) * pitch, bounds.end.z - 0.016)
		panels.set_instance_transform(index, Transform3D(Basis.IDENTITY, center))
	var ribs := MultiMeshInstance3D.new()
	ribs.name = "GarageDoorPanels"
	ribs.multimesh = panels
	ribs.material_override = finish
	leaf.add_child(ribs)
	leaf.mesh = null


func _prepare_house_front_door(leaf: MeshInstance3D) -> void:
	var hinge := Node3D.new()
	hinge.name = "HouseFrontDoorHinge"
	var bounds: AABB = leaf.get_aabb()
	var offset: Vector3 = bounds.size.x * Vector3.RIGHT * 0.5
	var pose: Transform3D = leaf.transform
	pose.origin -= pose.basis * offset
	leaf.get_parent().add_child(hinge)
	hinge.transform = pose
	leaf.reparent(hinge, false)
	leaf.transform = Transform3D(Basis.IDENTITY, offset)
	_front_door = hinge
	_front_door_open_yaw = hinge.rotation.y
	_add_house_door_collision(leaf)

	# Folha em carvalho com painéis horizontais frisados (Prancha 06) vedando todo o vão (1.20 x 2.36 m).
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.66, 0.39, 0.21)
	wood_mat.roughness = 0.54
	var groove_mat := StandardMaterial3D.new()
	groove_mat.albedo_color = Color(0.42, 0.24, 0.12)
	groove_mat.roughness = 0.68
	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color(0.76, 0.78, 0.82)
	handle_mat.metallic = 0.72
	handle_mat.roughness = 0.28

	var leaf_w: float = maxf(bounds.size.x, 1.19)
	var leaf_h: float = maxf(bounds.size.y, 2.35)
	var leaf_d: float = maxf(bounds.size.z, 0.075)
	var center: Vector3 = bounds.get_center() + Vector3((leaf_w - bounds.size.x) * 0.5, (leaf_h - bounds.size.y) * 0.5, 0.0)

	var core: MeshInstance3D = _add_box_to(leaf, "FrontDoorCore", center, Vector3(leaf_w, leaf_h, leaf_d * 0.72), groove_mat.albedo_color)
	core.material_override = groove_mat
	var slat_count: int = 6
	var slat_h: float = (leaf_h - 0.16) / float(slat_count)
	for s_i: int in range(slat_count):
		var sy: float = center.y - (leaf_h - 0.16) * 0.5 + (float(s_i) + 0.5) * slat_h
		var slat: MeshInstance3D = _add_box_to(leaf, "DoorSlat_%d" % s_i, Vector3(center.x, sy, center.z), Vector3(leaf_w - 0.14, slat_h - 0.016, leaf_d), wood_mat.albedo_color)
		slat.material_override = wood_mat
	for side_x: float in [-1.0, 1.0]:
		var stile: MeshInstance3D = _add_box_to(leaf, "DoorStile_%d" % int(side_x), Vector3(center.x + side_x * (leaf_w * 0.5 - 0.045), center.y, center.z), Vector3(0.09, leaf_h, leaf_d + 0.008), wood_mat.albedo_color)
		stile.material_override = wood_mat
	for side_y: float in [-1.0, 1.0]:
		var rail: MeshInstance3D = _add_box_to(leaf, "DoorRail_%d" % int(side_y), Vector3(center.x, center.y + side_y * (leaf_h * 0.5 - 0.045), center.z), Vector3(leaf_w, 0.09, leaf_d + 0.008), wood_mat.albedo_color)
		rail.material_override = wood_mat
	var handle_out: MeshInstance3D = _add_box_to(leaf, "DoorHandleOut", Vector3(center.x + leaf_w * 0.36, center.y - 0.06, center.z - leaf_d * 0.68), Vector3(0.036, 0.36, 0.046), handle_mat.albedo_color)
	handle_out.material_override = handle_mat
	var handle_in: MeshInstance3D = _add_box_to(leaf, "DoorHandleIn", Vector3(center.x + leaf_w * 0.36, center.y - 0.06, center.z + leaf_d * 0.68), Vector3(0.036, 0.36, 0.046), handle_mat.albedo_color)
	handle_in.material_override = handle_mat
	leaf.mesh = null


# --- 3. ILUMINAÇÃO CALIBRADA POR PRÉDIO (PRANCHAS 08 A 12) ---

func _build_interior_lighting() -> void:
	var lights_root := Node3D.new()
	lights_root.name = "CalibratedInteriorLights"
	add_child(lights_root)

	# 07 — Garagem-Hub (oficina acolhedora + brilho do scanner) + Casa (sala e quarto)
	var garage_key := SpotLight3D.new()
	garage_key.name = "GarageWorkLight"
	garage_key.position = Vector3(-79.7, 3.15, 68.4)
	garage_key.light_color = Color(1.0, 0.87, 0.72)
	garage_key.light_energy = 3.65
	garage_key.spot_range = 7.5
	garage_key.spot_angle = 57.0
	garage_key.shadow_enabled = true
	garage_key.shadow_blur = 1.35
	garage_key.shadow_normal_bias = 0.65
	garage_key.distance_fade_enabled = true
	garage_key.distance_fade_shadow = 13.0
	garage_key.distance_fade_begin = 17.0
	garage_key.distance_fade_length = 5.0
	lights_root.add_child(garage_key)
	garage_key.look_at(Vector3(-78.4, 0.8, 70.3))
	_add_omni(lights_root, "GarageFill", Vector3(-77.7, 2.76, 66.0), Color(1.0, 0.93, 0.83), 0.92, 6.2)
	_add_omni(lights_root, "GarageBounce", Vector3(-77.1, 2.25, 70.15), Color(1.0, 0.84, 0.70), 0.48, 4.8)
	_add_omni(lights_root, "GarageRightShelfGlow", Vector3(-80.7, 2.05, 65.4), Color(1.0, 0.84, 0.62), 0.42, 3.6)
	_add_omni(lights_root, "ShelfWarmLeft", Vector3(-77.64, 2.88, 71.64), Color(1.0, 0.81, 0.57), 0.28, 1.75)
	_add_omni(lights_root, "ShelfWarmRight", Vector3(-79.96, 2.88, 71.64), Color(1.0, 0.81, 0.57), 0.28, 1.75)
	_add_omni(lights_root, "ScannerGlow", _marker_vec("INTERACT_SCANNER", Vector3(-79.55, 0.36, 70.75)) + Vector3(0.0, 1.25, 0.55), Color(0.32, 0.78, 0.98), 0.46, 3.0)
	_add_omni(lights_root, "LivingRoomLight", Vector3(-84.6, 2.88, 65.4), Color(1.0, 0.88, 0.74), 1.30, 5.8)
	_add_omni(lights_root, "DinnerPendant", Vector3(-85.89, 2.71, 69.48), Color(1.0, 0.82, 0.64), 1.05, 5.4)
	_add_omni(lights_root, "KitchenCounterLight", Vector3(-85.6, 1.97, 71.42), Color(1.0, 0.80, 0.60), 0.76, 3.6)
	_add_omni(lights_root, "BedroomLight", Vector3(-84.45, 6.12, 65.58), Color(1.0, 0.90, 0.78), 1.15, 5.8)
	_add_omni(lights_root, "BedsideLamp", Vector3(-84.82, 4.60, 67.01), Color(1.0, 0.76, 0.54), 0.62, 3.4)
	_add_omni(lights_root, "BedsideLampLeft", Vector3(-82.02, 4.56, 67.02), Color(1.0, 0.76, 0.54), 0.42, 2.8)
	_add_omni(lights_root, "UpperHallLight", Vector3(-87.0, 6.10, 70.40), Color(1.0, 0.90, 0.78), 0.78, 4.8)
	_add_omni(lights_root, "BathroomLight", Vector3(-82.81, 5.98, 71.03), Color(1.0, 0.89, 0.76), 1.12, 4.0)
	_add_omni(lights_root, "BathroomMirrorLight", Vector3(-82.15, 5.55, 70.34), Color(1.0, 0.82, 0.62), 0.52, 2.8)
	_add_omni(lights_root, "HouseEntryLight", Vector3(-83.0, 2.68, 62.10), Color(1.0, 0.76, 0.48), 0.54, 3.2)
	_add_omni(lights_root, "GarageEntryLight", Vector3(-78.8, 2.86, 62.09), Color(1.0, 0.79, 0.57), 0.40, 2.9)

	# Sonda de reflexão leve (UPDATE_ONCE = zero custo por frame) para espelho, vidros, torneiras e troféus.
	var house_probe := ReflectionProbe.new()
	house_probe.name = "HouseReflectionProbe"
	house_probe.position = Vector3(-82.5, 3.3, 67.5)
	house_probe.size = Vector3(16.0, 7.6, 12.0)
	house_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	house_probe.interior = true
	house_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	house_probe.ambient_color = Color(0.95, 0.88, 0.78)
	house_probe.ambient_color_energy = 0.45
	house_probe.intensity = 0.75
	lights_root.add_child(house_probe)

	# 09 — Loja 1 (RIVALS — Café & Coleções): iluminação quente, arandelas e ReflectionProbe próprios no RivalsCafeWrapper.

	# 10 — Loja Garagem Turbo Pro (técnica, moderna, azulada)
	if _loja2 == null:  # a Turbo Pro nova tem iluminação própria (CityV3TurboPro)
		var tp_pos: Vector3 = _marker_vec("INTERACT_LOJA_TURBO_PRO", Vector3(-65.6, 0.32, -17.0))
		_add_omni(lights_root, "TurboProLightA", tp_pos + Vector3(5.5, 2.7, 4.5), Color(0.82, 0.93, 1.0), 1.9, 15.0)
		_add_omni(lights_root, "TurboProAccent", tp_pos + Vector3(0.5, 2.4, 0.0), Color(0.32, 0.72, 1.0), 1.3, 10.0)

	# 11 — Boutique Colecionador (premium, spots quentes + acento roxo/dourado)
	if _loja3 == null:  # a Rivals Shop tem iluminação própria (CityV3RivalsShop)
		var bq_pos: Vector3 = _marker_vec("INTERACT_LOJA_BOUTIQUE_COLECIONADOR", Vector3(67.6, 0.32, -7.0))
		_add_omni(lights_root, "BoutiqueWarmSpot", bq_pos + Vector3(-5.5, 2.7, -4.5), Color(1.0, 0.9, 0.74), 1.85, 14.0)
		_add_omni(lights_root, "BoutiquePurpleAccent", bq_pos + Vector3(-0.5, 2.4, 0.0), Color(0.84, 0.62, 1.0), 1.4, 11.0)

	# 08 — Bar Rota 88 (madeira escura, luz âmbar quente + toque discreto de neon)
	var bar_pos: Vector3 = _marker_vec("RIVAL_BAR_2", Vector3(60.0, 0.32, 62.45))
	if _bar_v2 == null:  # o Bar V2 tem luzes próprias (_build_bar_v2_lights)
		_add_omni(lights_root, "BarWarmA", bar_pos + Vector3(-3.2, 2.6, 2.0), Color(1.0, 0.72, 0.42), 2.1, 14.0)
		_add_omni(lights_root, "BarWarmB", bar_pos + Vector3(3.2, 2.6, 2.0), Color(1.0, 0.7, 0.4), 2.1, 14.0)
		_add_omni(lights_root, "BarNeonAccent", bar_pos + Vector3(0.0, 2.3, -2.5), Color(1.0, 0.34, 0.48), 1.35, 9.5)


func _add_omni(parent: Node3D, node_name: String, pos: Vector3, col: Color, energy: float, light_range: float) -> void:
	var l := OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = false
	parent.add_child(l)


# --- 4. CONEXÃO DOS 58 MARCADORES, PRATELEIRA DINÂMICA, LOJAS E RIVAIS ---

func _build_markers_and_npcs() -> void:
	_shelf_root = Node3D.new()
	_shelf_root.name = "GarageShelfCars"
	add_child(_shelf_root)

	_trophy_root = Node3D.new()
	_trophy_root.name = "GarageTrophies"
	add_child(_trophy_root)

	# Garagem-Hub: Scanner, PC, Mesa de Pacotes, Portão da Garagem e Porta da Casa
	var scanner_pos: Vector3 = _marker_vec("INTERACT_SCANNER", Vector3(-79.55, 0.36, 70.75))
	_scanner_ring = _add_interact_ring(scanner_pos + Vector3(0.0, 0.02, -0.35), Color(0.28, 0.88, 1.0, 1.0), 0.72, 0.10)
	_interactables.append({
		"kind": "scanner",
		"label": "Usar Scanner de Miniaturas (Garagem)",
		"pos": scanner_pos,
		"radius": 2.6,
		"ring": _scanner_ring,
	})

	var pc_pos: Vector3 = _marker_vec("INTERACT_PC", Vector3(-78.1, 0.36, 70.75))
	var pc_ring: MeshInstance3D = _add_interact_ring(pc_pos + Vector3(0.0, 0.02, -0.35), Color(0.42, 0.82, 1.0, 1.0), 0.65, 0.10)
	_interactables.append({
		"kind": "album",
		"label": "Abrir Computador (Álbum & Coleção)",
		"pos": pc_pos,
		"radius": 2.4,
		"ring": pc_ring,
	})

	var pack_pos: Vector3 = _marker_vec("INTERACT_PACK_OPEN", Vector3(-78.3, 0.36, 66.1))
	var pack_ring: MeshInstance3D = _add_interact_ring(pack_pos, Color(1.0, 0.82, 0.32, 1.0), 0.75, 0.10)
	_interactables.append({
		"kind": "scanner",
		"label": "Mesa da Oficina (Scanner & Miniaturas)",
		"pos": pack_pos,
		"radius": 2.5,
		"ring": pack_ring,
	})

	var gdoor_pos: Vector3 = _marker_vec("INTERACT_GARAGE_DOOR", Vector3(-78.8, 0.36, 62.2))
	_interactables.append({
		"kind": "garage_door",
		"label": "Abrir / Fechar Portão da Garagem",
		"pos": gdoor_pos,
		"radius": 2.6,
		"ring": null,
	})

	var fdoor_pos: Vector3 = _marker_vec("PORTA_INTERACAO_CASA_JOGADOR", Vector3(-83.0, 0.36, 61.7))
	_interactables.append({
		"kind": "front_door",
		"label": "Abrir / Fechar Porta da Casa",
		"pos": fdoor_pos,
		"radius": 2.3,
		"ring": null,
	})

	# A cama do andar superior está incorporada à malha de acabamento da casa.
	_interactables.append({
		"kind": "bed",
		"label": "Dormir até amanhã",
		"pos": Vector3(-83.30, 3.64, 66.10),
		"radius": 2.15,
	})

	# As 3 Lojas oficiais com atendentes nos balcões
	var loja1_interact: Vector3 = _rivals_cafe.get_marker_global_position("Interact_Balcao", Vector3(0.0, 0.02, -4.25)) if _rivals_cafe != null else _marker_vec("INTERACT_LOJA_MINIBOX")
	var loja1_npc: Vector3 = _rivals_cafe.get_marker_global_position("NPC_Vendedor", Vector3(0.0, 0.02, -6.1)) if _rivals_cafe != null else _marker_vec("NPC_BALCAO_MINIBOX")
	var shop_defs: Array[Dictionary] = [
		{
			"shop_id": "shop_minibox",
			"title": "LOJA 1 — RIVALS CAFÉ (MINIBOX)",
			"prompt": "Comprar Pacotes na Rivals Café",
			"interact_pos": loja1_interact,
			"npc_pos": loja1_npc,
			"npc_offset": Vector3.ZERO,
			"npc_yaw": PI,
			"color": Color(1.0, 0.8, 0.28, 1.0),
			"shirt": Color(0.92, 0.34, 0.24, 1.0),
			"gps_name": "Loja 1: Rivals Café (MiniBox)",
			"door_marker": "PORTA_INTERACAO_MINIBOX",
		},
		{
			"shop_id": "shop_garagem",
			"title": "LOJA 2 — GARAGEM TURBO PRO",
			"prompt": "Comprar na Garagem Turbo Pro",
			"interact_marker": "INTERACT_LOJA_TURBO_PRO",
			"npc_marker": "NPC_BALCAO_TURBO_PRO",
			"npc_offset": Vector3(0.0, 0.0, 0.95), # Ao lado do terminal do caixa.
			"npc_yaw": PI * 0.5,
			"color": Color(0.32, 0.84, 1.0, 1.0),
			"shirt": Color(0.18, 0.58, 0.94, 1.0),
			"gps_name": "Garagem Turbo Pro (Classes B/A)",
			"door_marker": "PORTA_INTERACAO_TURBO_PRO",
		},
		{
			"shop_id": "shop_boutique",
			"title": "LOJA 3 — BOUTIQUE COLECIONADOR",
			"prompt": "Comprar na Boutique Colecionador",
			"interact_marker": "INTERACT_LOJA_BOUTIQUE_COLECIONADOR",
			"npc_marker": "NPC_BALCAO_BOUTIQUE_COLECIONADOR",
			"npc_offset": Vector3(0.0, 0.0, 0.9), # Ao lado do terminal do caixa.
			"npc_yaw": -PI * 0.5,
			"color": Color(0.82, 0.54, 1.0, 1.0),
			"shirt": Color(0.56, 0.26, 0.78, 1.0),
			"gps_name": "Boutique Colecionador (Cofre Raro+)",
			"door_marker": "PORTA_INTERACAO_BOUTIQUE_COLECIONADOR",
		},
	]
	if _loja2 != null:  # balcão e vendedora na posição da Turbo Pro nova
		for sd: Dictionary in shop_defs:
			if sd["shop_id"] == "shop_garagem":
				sd["interact_pos"] = CityV3TurboPro.marker(_loja2, "INTERACT_LJ2", _marker_vec(sd["interact_marker"]))
				sd["npc_pos"] = CityV3TurboPro.marker(_loja2, "NPC_LJ2", _marker_vec(sd["npc_marker"]))
				sd["npc_offset"] = Vector3.ZERO
				sd["npc_yaw"] = CityV3TurboPro.marker_yaw(_loja2, "NPC_LJ2", PI * 0.5)
				sd["color"] = Color(0.78, 0.5, 1.0, 1.0)  # roxo da marca nova (antes ciano)
	if _loja3 != null:  # balcão e treinador na posição da Rivals Shop
		for sd: Dictionary in shop_defs:
			if sd["shop_id"] == "shop_boutique":
				sd["interact_pos"] = CityV3RivalsShop.marker(_loja3, "INTERACT_LJ3", _marker_vec(sd["interact_marker"]))
				sd["npc_pos"] = CityV3RivalsShop.marker(_loja3, "NPC_LJ3", _marker_vec(sd["npc_marker"]))
				sd["npc_offset"] = Vector3.ZERO
				sd["npc_yaw"] = PI
	var loja1_vendor_anim: AnimationPlayer = null
	for sd: Dictionary in shop_defs:
		var ipos: Vector3 = sd["interact_pos"] if sd.has("interact_pos") else _marker_vec(sd["interact_marker"])
		var npos: Vector3 = sd["npc_pos"] if sd.has("npc_pos") else _marker_vec(sd["npc_marker"])
		var npc_offset: Vector3 = sd.get("npc_offset", Vector3.ZERO)
		var npc_id: String = "npc_%s" % str(sd["shop_id"]).replace("shop_", "")
		var keeper: Node3D = _spawn_animated_npc(npc_id, npos + npc_offset, float(sd["npc_yaw"]), sd["shirt"], Color(0.16, 0.2, 0.3, 1.0), sd["color"], sd["shirt"].darkened(0.2))
		var vendor_animation: AnimationPlayer = null
		var player: AnimationPlayer = keeper.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if player != null and player.has_animation(&"Idle_A") and player.has_animation(&"Interact"):
			player.get_animation(&"Idle_A").loop_mode = Animation.LOOP_LINEAR
			player.set_blend_time(&"Interact", &"Idle_A", 0.15)
			vendor_animation = player
		if sd["shop_id"] == "shop_minibox":
			loja1_vendor_anim = vendor_animation
		_add_floating_label(self, sd["title"], ipos + Vector3(0.0, 2.35, 0.0), sd["color"])
		var ring: MeshInstance3D = _add_interact_ring(ipos, sd["color"], 1.1)
		_interactables.append({
			"kind": "shop",
			"shop_id": sd["shop_id"],
			"shop_title": sd["title"],
			"label": sd["prompt"],
			"pos": ipos,
			"radius": 3.8,
			"ring": ring,
			"vendor_animation": vendor_animation,
		})

	# Pontos adicionais da Loja 1 (RIVALS — Café & Coleções): estantes de compra e mesas de desafio
	if _rivals_cafe != null:
		var shelf_spots: Array[Dictionary] = [
			{
				"marker": "Compra_Pacotes",
				"label": "Estante de Pacotes — Comprar Miniaturas",
				"color": Color(1.0, 0.78, 0.24, 1.0),
			},
			{
				"marker": "Compra_Poderes",
				"label": "Estante de Cartas Táticas — Comprar Poderes",
				"color": Color(0.38, 0.84, 1.0, 1.0),
			},
		]
		for spot: Dictionary in shelf_spots:
			var spos: Vector3 = _rivals_cafe.get_marker_global_position(spot["marker"])
			var sring: MeshInstance3D = _add_interact_ring(spos, spot["color"], 0.85, 0.22)
			_interactables.append({
				"kind": "shop",
				"shop_id": "shop_minibox",
				"shop_title": "LOJA 1 — RIVALS CAFÉ (MINIBOX)",
				"label": spot["label"],
				"pos": spos,
				"radius": 2.8,
				"ring": sring,
				"vendor_animation": loja1_vendor_anim,
			})

		var cafe_rival: RivalData = GameState.catalog.get_rival("rival_cafe_class_c")
		var cafe_pos: Vector3 = _rivals_cafe.get_marker_global_position("Desafio_01") + Vector3(-0.78, 0.0, -1.08)
		var cafe_color: Color = cafe_rival.accent_color
		_spawn_animated_npc("npc_cafe_mesa_1", cafe_pos, 0.45, cafe_color, Color(0.16, 0.19, 0.26), Color(1.0, 0.88, 0.34), cafe_color.darkened(0.2))
		_add_floating_label(self, "%s · Classe C" % cafe_rival.display_name, cafe_pos + Vector3(0.0, 2.25, 0.0), cafe_color)
		_interactables.append({
			"kind": "rival",
			"rival_id": cafe_rival.id,
			"label": "Desafiar %s (Classe C)" % cafe_rival.display_name,
			"pos": cafe_pos,
			"radius": 3.0,
			"ring": _add_interact_ring(cafe_pos, cafe_color, 0.9, 0.24),
		})

		var guest_pos: Vector3 = _rivals_cafe.get_marker_global_position("Desafio_04") + Vector3(0.78, 0.0, -1.08)
		_spawn_animated_npc("npc_cafe_mesa_4", guest_pos, -0.45, Color(0.76, 0.44, 1.0), Color(0.16, 0.19, 0.26), Color(1.0, 0.88, 0.34), Color(0.58, 0.3, 0.8))

	var bar_rivals: Array[RivalData] = GameState.get_active_bar_rivals()
	for slot: int in range(bar_rivals.size()):
		var rival: RivalData = bar_rivals[slot]
		var table: int = slot + 1
		var bpos: Vector3 = _marker_vec("RIVAL_BAR_%d" % table)
		var byaw: float = PI
		if _bar_v2 != null:
			var marker: Node3D = _bar_v2.find_child("RIVAL_BAR_V2_%d" % table, true, false) as Node3D
			if marker != null:
				bpos = marker.global_position
				byaw = marker.global_rotation.y
		var color: Color = rival.accent_color
		_spawn_animated_npc("npc_bar_%d" % table, bpos, byaw, color, Color(0.14, 0.17, 0.24), Color(1.0, 0.88, 0.32), color.darkened(0.3))
		_add_floating_label(self, "%s · Classe %s" % [rival.display_name, rival.max_class], bpos + Vector3(0.0, 2.25, 0.0), color)
		_interactables.append({
			"kind": "bar_table",
			"rival_id": rival.id,
			"label": "Desafiar %s (Classe %s)" % [rival.display_name, rival.max_class],
			"pos": bpos,
			"radius": 3.0,
			"ring": _add_interact_ring(bpos, color, 0.9, 0.20),
		})

	var counter: Vector3 = _bar_v2_marker("INTERACT_BAR_V2", _marker_vec("RIVAL_BAR_2") + Vector3(0.0, 0.0, -1.5))
	_add_floating_label(self, "BAR ROTA 88\n[E] Desafiantes em rodízio", counter + Vector3(0.0, 2.55, 0.0), Color(1.0, 0.56, 0.48))
	_interactables.append({
		"kind": "bar",
		"label": "Ver desafiantes do Bar Rota 88",
		"pos": counter,
		"radius": 3.0,
		"ring": _add_interact_ring(counter, Color(1.0, 0.44, 0.54), 1.35),
	})

	# Praça Central — Palco RIVALS CUP (Campeonatos de 8 carros)
	var champ_pos: Vector3 = _plaza_v4_marker("PONTO_CAMPEONATO_V4", _marker_vec("PONTO_CAMPEONATO", Vector3(0.0, 0.32, 15.0)))
	var champ_ring: MeshInstance3D = _add_interact_ring(champ_pos, Color(1.0, 0.86, 0.24, 1.0), 1.55)
	_add_floating_label(self, "RIVALS CUP — CAMPEONATOS\n[E] Classes B / A / S · 8 Carrinhos", champ_pos + Vector3(0.0, 2.75, 0.0), Color(1.0, 0.9, 0.3, 1.0))
	_interactables.append({
		"kind": "championship",
		"label": "Inscrever-se no Rivals Cup (Campeonato 8 Carrinhos)",
		"pos": champ_pos,
		"radius": 4.6,
		"ring": champ_ring,
	})

	# NPCs de ambiente (Praça e Posto Octane)
	_spawn_animated_npc("npc_praca", _plaza_v4_marker("NPC_PRACA_V4", _marker_vec("NPC_PRACA", Vector3(-8.0, 0.31, 15.0))), 0.5, Color(0.24, 0.78, 0.42, 1.0), Color(0.2, 0.24, 0.32, 1.0), Color(1.0, 0.84, 0.22, 1.0), Color(0.18, 0.56, 0.3, 1.0))
	_spawn_animated_npc("npc_posto", _marker_vec("NPC_POSTO", Vector3(58.0, 0.31, -51.0)), 1.2, Color(0.96, 0.34, 0.14, 1.0), Color(0.16, 0.18, 0.24, 1.0), Color(1.0, 0.86, 0.2, 1.0), Color(0.84, 0.2, 0.12, 1.0))

	# Destinos do GPS Rápido [G]
	var loja1_gps_pos: Vector3 = _rivals_cafe.get_marker_global_position("Door_Outside", Vector3(-16.0, 0.32, 54.5)) if _rivals_cafe != null else _marker_vec("PORTA_INTERACAO_MINIBOX", Vector3(-16.0, 0.32, 56.6)) + Vector3(0.0, 0.0, -3.5)
	_gps_destinations = [
		{"name": "Minha Casa / Garagem-Hub", "pos": _marker_vec("SPAWN_JOGADOR", Vector3(-79.5, 0.36, 68.5)), "yaw": PI},
		{"name": "Loja 1: Rivals Café (MiniBox)", "pos": loja1_gps_pos, "yaw": PI},
		{"name": "Loja 2: Garagem Turbo Pro", "pos": CityV3TurboPro.marker(_loja2, "PORTA_LJ2", _marker_vec("PORTA_INTERACAO_TURBO_PRO", Vector3(-51.1, 0.32, -12.0)) + Vector3(3.5, 0.0, 0.0)), "yaw": PI * 0.5},
		{"name": "Loja 3: Boutique Colecionador", "pos": _marker_vec("PORTA_INTERACAO_BOUTIQUE_COLECIONADOR", Vector3(53.1, 0.32, -12.0)) + Vector3(-3.5, 0.0, 0.0), "yaw": -PI * 0.5},
		{"name": "Bar Rota 88 (Rivais C/B/A/S)", "pos": _bar_v2_marker("PORTA_BAR_V2", _marker_vec("PORTA_INTERACAO_BAR_ROTA_88", Vector3(60.0, 0.32, 57.6)) + Vector3(0.0, 0.0, -3.5)), "yaw": PI},
		# Praça V4: palco fica ao norte (-Z), então o jogador chega pelo sul olhando para ele.
		{"name": "Praça Central / Rivals Cup (B/A/S)", "pos": champ_pos + (Vector3(0.0, 0.0, 5.5) if _plaza_v4 != null else Vector3(0.0, 0.0, -5.5)), "yaw": 0.0 if _plaza_v4 != null else PI},
		{"name": "Posto Octane", "pos": _marker_vec("PONTO_POSTO", Vector3(72.0, 0.32, -51.0)) + Vector3(0.0, 0.0, 6.0), "yaw": 0.0},
	]
	_build_rival_interactables(champ_pos)


func _build_rival_interactables(champ_pos: Vector3) -> void:
	var corner: RivalData = GameState.catalog.get_rival("rival_corner_01")
	if corner != null:
		var pos: Vector3 = _marker_vec("RIVAL_RUA_LUCAS")
		_spawn_rival_challenge(corner, "npc_lucas", pos, 0.0, pos + Vector3(1.35, 0.0, 0.0), false)

	var active: Array[RivalData] = GameState.get_active_plaza_rivals()
	for i: int in range(active.size()):
		var rival: RivalData = active[i]
		var slot: int = i + 1
		var fallback: Vector3 = champ_pos + Vector3((i - 1) * 10.0, 0.0, -8.0)
		var pos: Vector3 = _plaza_v4_marker("RIVAL_PRACA_%d" % slot, fallback)
		var pedestal: Vector3 = _plaza_v4_marker("PEDESTAL_RIVAL_PRACA_%d" % slot, Vector3.INF)
		var has_pedestal: bool = pedestal != Vector3.INF
		var yaw: float = PI
		if has_pedestal:
			var away: Vector3 = pos - pedestal
			yaw = atan2(away.x, away.z)
		else:
			pedestal = pos + Vector3(1.35, 0.0, 0.0)

		var npc_id: String = "npc_praca_rival_%d" % slot
		match rival.id:
			"rival_port_02":
				npc_id = "npc_marina"
			"rival_tech_03":
				npc_id = "npc_kaio"
		_spawn_rival_challenge(rival, npc_id, pos, yaw, pedestal, has_pedestal)

	if _plaza_v4 != null:
		CityV3PlazaRivalsSignage.build(_plaza_v4, _plaza_v4, _sky_controller, active)


func _spawn_rival_challenge(
	rival: RivalData, npc_id: String, pos: Vector3, yaw: float, pedestal: Vector3, spins: bool
) -> void:
	var color: Color = CityV3PlazaRivalsSignage.get_class_color(rival.max_class) if rival.roster_pool == RivalData.PLAZA_POOL else rival.accent_color
	_spawn_animated_npc(npc_id, pos, yaw, rival.accent_color, Color(0.15, 0.18, 0.26, 1.0), Color(1.0, 0.88, 0.24, 1.0), rival.accent_color.darkened(0.15))
	var track: TrackData = GameState.catalog.get_track(rival.track_id)
	var track_name: String = track.display_name if track != null else ""
	var rec_txt: String = CityV3PlazaRivalsSignage.format_record(rival.id)
	_add_floating_label(self, "[CLASSE %s] %s\n%s · %s" % [rival.max_class.to_upper(), rival.display_name.to_upper(), track_name, rec_txt], pos + Vector3(0.0, 2.28, 0.0), color)

	var car: CarData = GameState.catalog.get_car(rival.car_id)
	if car != null:
		if spins:
			_spawn_spinning_car(car, pedestal, 0.5)
		else:
			_spawn_car_on_pedestal(car, pedestal, 0.34)

	_interactables.append({
		"kind": "rival",
		"rival_id": rival.id,
		"label": "Desafiar %s (%s)" % [rival.display_name, track_name],
		"pos": pos,
		"radius": 4.2,
		"ring": _add_interact_ring(pos, color, 1.3),
	})
	_gps_destinations.append({
		"name": "Rival: %s · Classe %s" % [rival.display_name, rival.max_class],
		"pos": pos + Vector3(sin(yaw), 0.0, cos(yaw)) * 4.0,
		"yaw": yaw,
	})


func refresh_home_shelf() -> void:
	if _shelf_root != null:
		for c: Node in _shelf_root.get_children():
			c.queue_free()
	if _trophy_root != null:
		for c: Node in _trophy_root.get_children():
			c.queue_free()

	if GameState == null or GameState.profile == null or _display_mounts == null:
		return

	# A exposição usa os pontos do próprio modelo para acompanhar a altura de cada prateleira.
	var slot_num: int = 1
	for car: CarData in GameState.catalog.cars_list:
		if not GameState.profile.has_car(car.id):
			continue
		if slot_num > 24:
			break
		var slot_key: String = "COLLECTION_SLOT_%02d" % slot_num
		var mount: Node3D = _display_mounts.get_node(slot_key) as Node3D
		var visual: Node3D = CarMeshFactory.build_car_visual(car, false, false)["root"]
		visual.scale = Vector3.ONE * 0.165
		visual.rotation.y = PI * 0.5
		visual.position = _shelf_root.to_local(mount.global_position)
		_shelf_root.add_child(visual)
		if slot_num == 1:
			var preview: Node3D = CarMeshFactory.build_car_visual(car)["root"]
			preview.scale = Vector3.ONE * 0.12
			preview.rotation.y = PI * 0.5
			preview.position = Vector3(-79.57, 1.536, 71.61)
			_shelf_root.add_child(preview)
		slot_num += 1

	for t_idx: int in range(mini(GameState.profile.trophies.size(), 5)):
		var t_key: String = "TROPHY_SLOT_%02d" % (t_idx + 1)
		var mount: Node3D = _display_mounts.get_node(t_key) as Node3D
		var cup: Node3D = HOUSE_TROPHY.instantiate() as Node3D
		cup.position = _trophy_root.to_local(mount.global_position)
		_trophy_root.add_child(cup)


# --- 5. TRÁFEGO REAL NAS 6 ROTAS DO JSON (CARROS .GLB + CAMINHONETES CC0) ---

func _build_traffic_from_manifest() -> void:
	if not _manifest.has("traffic_paths") or not (_manifest["traffic_paths"] is Dictionary):
		return
	var paths_dict: Dictionary = _manifest["traffic_paths"] as Dictionary
	var cars_list: Array[CarData] = GameState.catalog.cars_list if (GameState != null and GameState.catalog != null) else []
	var agent_idx: int = 0

	for path_name: Variant in paths_dict.keys():
		var raw_pts: Variant = paths_dict[path_name]
		if not (raw_pts is Array) or (raw_pts as Array).size() < 2:
			continue
		var pts: Array[Vector3] = []
		for p: Variant in (raw_pts as Array):
			if p is Array and (p as Array).size() >= 3:
				pts.append(Vector3(float(p[0]), 0.1, float(p[2])))
		if pts.size() < 2:
			continue
		# Avenida segue até o fundo dos túneis do horizonte: o carro some lá dentro e renasce no outro túnel.
		if str(path_name).begins_with("TRAFFIC_AVENIDA"):
			pts[0].x = signf(pts[0].x) * 160.0
			pts[pts.size() - 1].x = signf(pts[pts.size() - 1].x) * 160.0
		var is_loop: bool = str(path_name).begins_with("TRAFFIC_OUTER")
		var count: int = 2 if is_loop else 1
		for k: int in range(count):
			var car_node: Node3D = _spawn_traffic_vehicle(agent_idx, cars_list)
			add_child(car_node)
			var start_t: float = float(k) / float(count) + float(agent_idx % 3) * 0.11
			_traffic_agents.append({
				"node": car_node,
				"points": pts,
				"is_loop": is_loop,
				"seg": int(floor(start_t * float(pts.size() - 1))) % max(pts.size() - 1, 1),
				"t": fposmod(start_t * 2.3, 1.0),
				"speed": 9.5 + float(agent_idx % 4) * 1.6,
			})
			agent_idx += 1


func _spawn_traffic_vehicle(idx: int, cars_list: Array[CarData]) -> Node3D:
	# Alterna entre nossos carrinhos .glb do Blender e caminhonetes CC0 do Kenney
	if idx % 2 == 1:
		var truck_path: String = KENNEY_TRUCKS[(idx / 2) % KENNEY_TRUCKS.size()]
		if ResourceLoader.exists(truck_path):
			var packed: PackedScene = load(truck_path) as PackedScene
			if packed != null:
				var inst: Node = packed.instantiate()
				if inst is Node3D:
					var holder := Node3D.new()
					var truck: Node3D = inst as Node3D
					truck.scale = Vector3.ONE * 1.45
					truck.rotation.y = PI
					holder.add_child(truck)
					return holder
	if not cars_list.is_empty():
		var car_data: CarData = cars_list[idx % cars_list.size()]
		var vis: Node3D = CarMeshFactory.build_car_visual(car_data, false, false)["root"]
		vis.scale = Vector3.ONE * 1.05
		return vis
	var fallback := Node3D.new()
	_add_box_to(fallback, "CarBox", Vector3(0.0, 0.7, 0.0), Vector3(1.8, 1.1, 3.8), Color(0.25, 0.65, 0.9, 1.0))
	return fallback


func _update_traffic(delta: float) -> void:
	for a: Dictionary in _traffic_agents:
		var node: Node3D = a["node"]
		var pts: Array[Vector3] = a["points"]
		var is_loop: bool = a["is_loop"]
		var seg: int = int(a["seg"])
		var p0: Vector3 = pts[seg]
		var next_idx: int = (seg + 1) % pts.size() if is_loop else mini(seg + 1, pts.size() - 1)
		var p1: Vector3 = pts[next_idx]
		var seg_len: float = maxf(p0.distance_to(p1), 0.1)
		var t: float = float(a["t"]) + (float(a["speed"]) * delta) / seg_len
		if t >= 1.0:
			t -= 1.0
			if is_loop:
				seg = (seg + 1) % pts.size()
			else:
				seg += 1
				if seg >= pts.size() - 1:
					seg = 0
			a["seg"] = seg
			p0 = pts[seg]
			next_idx = (seg + 1) % pts.size() if is_loop else mini(seg + 1, pts.size() - 1)
			p1 = pts[next_idx]
		a["t"] = t
		var pos: Vector3 = p0.lerp(p1, t)
		node.position = pos
		var dir: Vector3 = p1 - p0
		dir.y = 0.0
		if dir.length_squared() > 0.001:
			node.rotation.y = atan2(-dir.x, -dir.z)


# --- 6. JOGADOR 1ª PESSOA (CharacterBody3D + STEP-UP SUAVE EM MEIO-FIO E ESCADAS) ---

func _build_player_first_person() -> void:
	_player = CharacterBody3D.new()
	_player.name = "FirstPersonPlayer"
	_player.floor_max_angle = deg_to_rad(52.0)
	_player.floor_snap_length = 0.25

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0.0, 0.86, 0.0)
	_player.add_child(col)

	var spawn: Vector3 = _marker_vec("SPAWN_JOGADOR", Vector3(-79.5, 0.36, 68.5))
	if GameState != null and GameState.has_saved_city_pos:
		# Usa posição salva apenas se estiver dentro do mapa V3 razoável
		var sp: Vector3 = GameState.saved_city_player_pos
		if absf(sp.x) <= WORLD_LIMIT and absf(sp.z) <= WORLD_LIMIT:
			spawn = sp
	_player.position = spawn + Vector3(0.0, 0.06, 0.0)
	# Olha inicialmente para a bancada da garagem / scanner
	_yaw = PI
	_pitch = -0.05
	add_child(_player)

	_camera = Camera3D.new()
	_camera.name = "FirstPersonCamera"
	_camera.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	_camera.fov = 74.0
	_camera.near = 0.08
	_camera.far = 900.0
	_player.add_child(_camera)
	_camera.make_current()
	_apply_look_rotation()


func _set_noclip(on: bool) -> void:
	if _player == null:
		return
	_noclip = on
	for c: Node in _player.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = on
	_player.velocity = Vector3.ZERO
	print("[DEBUG] noclip ", "LIGADO (WASD voa, Espaço sobe, Ctrl desce, Shift acelera)" if on else "desligado")


func _update_noclip_movement(delta: float) -> void:
	var cam_basis: Basis = _camera.global_transform.basis if _camera != null else _player.global_transform.basis
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir -= cam_basis.z
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir += cam_basis.z
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir += cam_basis.x
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir -= cam_basis.x
	if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E):
		dir += Vector3.UP
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_Q):
		dir += Vector3.DOWN
	if dir.length_squared() > 0.001:
		dir = dir.normalized()
	var speed: float = 40.0 if Input.is_key_pressed(KEY_SHIFT) else 12.0
	_player.global_position += dir * speed * delta


func _update_first_person_movement(delta: float) -> void:
	if _player == null:
		return
	if _noclip:
		_update_noclip_movement(delta)
		return

	var input_x: float = 0.0
	var input_z: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_z += 1.0

	var forward: Vector3 = -_player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = _player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var move_dir: Vector3 = right * input_x + forward * (-input_z)
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()

	var speed: float = SPRINT_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
	_player.velocity.x = move_dir.x * speed
	_player.velocity.z = move_dir.z * speed

	if _player.is_on_floor():
		if Input.is_key_pressed(KEY_SPACE):
			_player.velocity.y = JUMP_VELOCITY
		else:
			_player.velocity.y = -0.2
	else:
		_player.velocity.y = maxf(_player.velocity.y - GRAVITY * delta, -24.0)

	# Auto step-up suave em meio-fios (~0.19m) e degraus da escada (0.09m)
	var pre_pos: Vector3 = _player.global_position
	var was_on_floor: bool = _player.is_on_floor()
	_player.move_and_slide()

	if was_on_floor and move_dir.length_squared() > 0.01:
		var horiz_moved: float = Vector2(_player.global_position.x - pre_pos.x, _player.global_position.z - pre_pos.z).length()
		var expected: float = speed * delta * 0.45
		if horiz_moved < expected and _player.is_on_wall():
			var step_motion := Vector3(move_dir.x * speed * delta, 0.0, move_dir.z * speed * delta)
			var test_xform: Transform3D = _player.global_transform
			test_xform.origin = pre_pos + Vector3(0.0, STEP_HEIGHT, 0.0)
			if not _player.test_move(test_xform, step_motion):
				_player.global_position = test_xform.origin + step_motion
				_player.move_and_collide(Vector3(0.0, -STEP_HEIGHT - 0.05, 0.0))

	# Limite suave do bairro (240x240m)
	_player.global_position.x = clampf(_player.global_position.x, -WORLD_LIMIT, WORLD_LIMIT)
	_player.global_position.z = clampf(_player.global_position.z, -WORLD_LIMIT, WORLD_LIMIT)
	if _player.global_position.y < -2.0:
		_player.global_position = _marker_vec("SPAWN_JOGADOR", Vector3(-79.5, 0.5, 68.5))

	# Animação natural de andar/correr (head-bob em figura-8, leve balanço lateral, roll e FOV de corrida)
	var is_moving: bool = move_dir.length_squared() > 0.01 and _player.is_on_floor()
	var is_sprinting: bool = is_moving and Input.is_key_pressed(KEY_SHIFT)
	var moved: Vector3 = _player.global_position - pre_pos
	var distance: float = Vector2(moved.x, moved.z).length()
	if is_moving and was_on_floor and distance > 0.001 and distance <= speed * delta * 1.5:
		var step_length: float = 3.6 if is_sprinting else 2.9
		_footstep_distance += distance
		if _footstep_distance >= step_length:
			_footstep_distance -= step_length
			_alternate_step = not _alternate_step
			if AudioManager != null:
				AudioManager.play_city_footstep(is_sprinting, _alternate_step)
	else:
		_footstep_distance = 0.0

	if _was_in_air and _player.is_on_floor():
		_cam_land_dip = -0.11
	_was_in_air = not _player.is_on_floor()
	_cam_land_dip = lerpf(_cam_land_dip, 0.0, minf(delta * 11.0, 1.0))

	_cam_bob_weight = lerpf(_cam_bob_weight, 1.0 if is_moving else 0.0, minf(delta * 9.0, 1.0))
	_sprint_intensity = lerpf(_sprint_intensity, 1.0 if is_sprinting else 0.0, minf(delta * 7.5, 1.0))

	if _camera != null:
		if is_moving:
			_walk_time += delta * lerpf(9.2, 13.8, _sprint_intensity)
		var amp_y: float = lerpf(0.052, 0.078, _sprint_intensity)
		var amp_x: float = lerpf(0.026, 0.042, _sprint_intensity)
		var roll_step: float = lerpf(0.008, 0.016, _sprint_intensity)

		var idle_breath: float = sin(_anim_clock * 1.9) * 0.006 * (1.0 - _cam_bob_weight)
		var target_y: float = EYE_HEIGHT + sin(_walk_time) * amp_y * _cam_bob_weight + idle_breath + _cam_land_dip
		var target_x: float = cos(_walk_time * 0.5) * amp_x * _cam_bob_weight
		var target_roll: float = sin(_walk_time * 0.5) * roll_step * _cam_bob_weight - input_x * 0.018 * _cam_bob_weight

		_camera.position.y = lerpf(_camera.position.y, target_y, minf(delta * 14.0, 1.0))
		_camera.position.x = lerpf(_camera.position.x, target_x, minf(delta * 14.0, 1.0))
		_cam_roll = lerpf(_cam_roll, target_roll, minf(delta * 12.0, 1.0))
		_camera.rotation.z = _cam_roll
		_camera.fov = lerpf(_camera.fov, lerpf(74.0, 79.5, _sprint_intensity), minf(delta * 8.0, 1.0))

	if _ui != null and _ui.hud_overlay != null:
		_ui.hud_overlay.set_sprint_vignette(_sprint_intensity)


func _update_nearest_interactable() -> void:
	if _player == null or _ui == null:
		return
	var ppos: Vector3 = _player.global_position
	var best: Dictionary = {}
	var best_dist: float = 999.0

	for item: Dictionary in _interactables:
		var ipos: Vector3 = item["pos"]
		var max_r: float = float(item.get("radius", INTERACT_RADIUS))
		var dist: float = ppos.distance_to(ipos)
		if dist <= max_r and dist < best_dist:
			best_dist = dist
			best = item

	_active_interactable = best
	if best.is_empty():
		_ui.set_interact_prompt("")
	else:
		_ui.set_interact_prompt("[E] %s" % best["label"])


func _trigger_interactable(item: Dictionary) -> void:
	if AudioManager != null:
		AudioManager.play_sfx("click")
	match item.get("kind", ""):
		"scanner":
			if _ui != null:
				_ui.open_scanner()
		"album":
			if _ui != null:
				_ui.open_album()
		"shop":
			if _ui != null:
				var vendor_animation: AnimationPlayer = item.get("vendor_animation") as AnimationPlayer
				if vendor_animation != null and vendor_animation.current_animation != &"Interact":
					vendor_animation.play(&"Interact", 0.12)
					vendor_animation.queue(&"Idle_A")
				_ui.open_shop(item.get("shop_id", "shop_minibox"), item.get("shop_title", "LOJA"))
		"bar":
			if _ui != null:
				_ui.open_bar_rivals()
		"championship":
			if _ui != null:
				_ui.open_championships()
		"rival", "bar_table":
			if _ui != null:
				_ui.open_rival_challenge(item.get("rival_id", ""))
		"garage_door":
			_toggle_garage_door()
		"front_door":
			_toggle_front_door()
		"bed":
			if _ui != null:
				_ui.open_sleep_confirmation(_sky_controller)


func _toggle_garage_door() -> void:
	if _garage_door == null:
		return
	_garage_door_open = not _garage_door_open
	var pitch: float = _garage_door_open_pitch if _garage_door_open else 0.0
	if _garage_door_tween != null:
		_garage_door_tween.kill()
	_garage_door_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_garage_door_tween.tween_property(_garage_door, "rotation:x", pitch, 0.55).set_trans(Tween.TRANS_CUBIC)


func _toggle_front_door() -> void:
	if _front_door == null:
		return
	_front_door_open = not _front_door_open
	var target_rot: float = _front_door_open_yaw if _front_door_open else _front_door_open_yaw - PI * 0.5
	if _front_door_tween != null:
		_front_door_tween.kill()
	_front_door_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_front_door_tween.tween_property(_front_door, "rotation:y", target_rot, 0.35).set_trans(Tween.TRANS_CUBIC)


# --- 7. UI + OVERLAY DE GPS RÁPIDO [G] ---

func _build_ui() -> void:
	_ui = CityUIController.new()
	_ui.name = "CityUI"
	_ui.city_hub = self
	add_child(_ui)
	_ui.configure_hud_city_data(_manifest, _gps_destinations, _sky_controller)
	if _ui.hud_overlay != null:
		_ui.hud_overlay.travel_requested.connect(func(dpos: Vector3, yaw_target: float, dest_name: String) -> void:
			if _player != null:
				_player.global_position = dpos + Vector3(0.0, 0.15, 0.0)
				_player.velocity = Vector3.ZERO
				_yaw = yaw_target
				_pitch = -0.04
				_apply_look_rotation()
			if AudioManager != null:
				AudioManager.play_sfx("click")
			if _ui != null:
				_ui.show_toast("Chegou em: %s" % dest_name, Color(0.45, 0.92, 1.0, 1.0))
			_capture_mouse_if_allowed()
		)


func _build_gps_overlay() -> void:
	_gps_layer = CanvasLayer.new()
	_gps_layer.name = "GPSOverlay"
	_gps_layer.layer = 18
	add_child(_gps_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIThemeFactory.create_game_theme()
	_gps_layer.add_child(root)

	_gps_panel = PanelContainer.new()
	_gps_panel.anchor_left = 0.5
	_gps_panel.anchor_right = 0.5
	_gps_panel.anchor_top = 0.5
	_gps_panel.anchor_bottom = 0.5
	_gps_panel.offset_left = -280.0
	_gps_panel.offset_right = 280.0
	_gps_panel.offset_top = -255.0
	_gps_panel.offset_bottom = 255.0
	_gps_panel.visible = false
	root.add_child(_gps_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_bottom", 16)
	_gps_panel.add_child(m)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	m.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "GPS DA CIDADE V3 — VIAGEM RÁPIDA [G]"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.modulate = Color(0.38, 0.88, 1.0, 1.0)
	vbox.add_child(hdr)

	var sub := Label.new()
	sub.text = "Clique em um ponto para ir direto até lá (ou caminhe livremente pelo bairro):"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(0.78, 0.84, 0.92, 1.0)
	vbox.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_gps_list = VBoxContainer.new()
	_gps_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gps_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_gps_list)

	var close_btn := Button.new()
	close_btn.text = "Fechar GPS [Esc / G]"
	close_btn.pressed.connect(func() -> void: _set_gps_open(false))
	vbox.add_child(close_btn)


func _set_gps_open(open_state: bool) -> void:
	_gps_open = open_state
	if _gps_panel == null:
		return
	_gps_panel.visible = open_state
	if open_state:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh_gps_list()
	else:
		_capture_mouse_if_allowed()


func _refresh_gps_list() -> void:
	if _gps_list == null:
		return
	for c: Node in _gps_list.get_children():
		c.queue_free()
	var ppos: Vector3 = get_player_position()
	for dest: Dictionary in _gps_destinations:
		var dpos: Vector3 = dest["pos"]
		var dist_m: int = int(round(ppos.distance_to(dpos)))
		var btn := Button.new()
		btn.text = "%s   (%d m)" % [dest["name"], dist_m]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var yaw_target: float = float(dest.get("yaw", 0.0))
		btn.pressed.connect(func() -> void:
			if _player != null:
				_player.global_position = dpos + Vector3(0.0, 0.15, 0.0)
				_player.velocity = Vector3.ZERO
				_yaw = yaw_target
				_pitch = -0.04
				_apply_look_rotation()
			if AudioManager != null:
				AudioManager.play_sfx("click")
			_set_gps_open(false)
			if _ui != null:
				_ui.show_toast("Chegou em: %s" % dest["name"], Color(0.45, 0.92, 1.0, 1.0))
		)
		_gps_list.add_child(btn)


# --- 8. POLIMENTO CONCEITUAL V3 (TOLDOS, PALCO RIVALS CUP, TERRAÇO BAR, INTERIORS & PROPS) ---

func _build_concept_art_polish() -> void:
	var decor := Node3D.new()
	decor.name = "ConceptArtDecor"
	add_child(decor)

	var cars_list: Array[CarData] = GameState.catalog.cars_list if (GameState != null and GameState.catalog != null) else []

	# A) GARAGEM-HUB & CASA DO PROTAGONISTA (fiel à referência 06/07)
	# Pacotes e caixas apoiados sobre o tapete de corte da mesa de abertura (sem sobrepor cartazes/ferramentas do GLB).
	_spawn_prop_glb(decor, PROP_PACK_STACK, Vector3(-77.22, 1.28, 65.72), 0.22, 0.82)

	# B) LOJA 1 — RIVALS CAFÉ & COLEÇÕES (toldos, letreiro, floreiras, bancos e interiores já integrados no RivalsCafeWrapper)
	_spawn_prop_glb(decor, PROP_AFRAME, Vector3(-10.8, 0.27, 55.3), PI + 0.22, 0.98)

	# C) LOJA 2 — GARAGEM TURBO PRO (toldo azul esportivo + ilhas + carros classe B/A girando) — só sem o modelo novo
	if _loja2 == null:  # a Turbo Pro nova traz fachada, vitrines e floreiras no próprio modelo
		_add_sloped_awning(decor, Vector3(-50.4, 3.65, -12.0), Vector3(11.6, 0.16, 1.5), PI * 0.5, Color(0.12, 0.54, 0.98, 1.0))
		_add_emissive_box(decor, "TurboProGlowSign", Vector3(-50.75, 4.35, -12.0), Vector3(0.16, 0.22, 7.6), Color(0.24, 0.82, 1.0, 1.0), 1.8)
		_spawn_prop_glb(decor, PROP_AFRAME, Vector3(-48.6, 0.27, -8.5), -PI * 0.5 + 0.2, 1.05)
		_spawn_prop_glb(decor, PROP_PLANT, Vector3(-50.5, 0.32, -14.6), 0.6, 1.1)
		_spawn_prop_glb(decor, PROP_PLANT, Vector3(-50.5, 0.32, -9.4), 2.2, 1.1)
		_build_shop_display_island(decor, Vector3(-57.6, 0.32, -10.8), PI * 0.5, Color(0.18, 0.64, 1.0, 1.0))
		_build_shop_display_island(decor, Vector3(-61.8, 0.32, -10.8), PI * 0.5, Color(0.96, 0.36, 0.2, 1.0))
		if cars_list.size() >= 6:
			_spawn_car_on_pedestal(cars_list[4], Vector3(-58.2, 0.32, -15.6), 0.34)
			_spawn_car_on_pedestal(cars_list[5], Vector3(-62.2, 0.32, -14.8), 0.34)

	# D) LOJA 3 — BOUTIQUE COLECIONADOR (toldo roxo + detalhes dourados + vitrines premium)
	if _loja3 == null:  # a Rivals Shop traz fachada, vitrines e floreiras no próprio modelo
		_add_sloped_awning(decor, Vector3(52.4, 3.65, -12.0), Vector3(11.6, 0.16, 1.5), -PI * 0.5, Color(0.58, 0.24, 0.88, 1.0))
		_add_emissive_box(decor, "BoutiqueGlowSign", Vector3(52.75, 4.35, -12.0), Vector3(0.16, 0.22, 7.6), Color(1.0, 0.8, 0.24, 1.0), 1.8)
		_spawn_prop_glb(decor, PROP_AFRAME, Vector3(50.6, 0.27, -8.5), PI * 0.5 - 0.2, 1.05)
		_spawn_prop_glb(decor, PROP_PLANT, Vector3(52.5, 0.32, -14.6), 1.1, 1.1)
		_spawn_prop_glb(decor, PROP_PLANT, Vector3(52.5, 0.32, -9.4), 2.5, 1.1)
		_build_shop_display_island(decor, Vector3(58.4, 0.32, -9.0), PI * 0.5, Color(0.76, 0.42, 1.0, 1.0))
		if cars_list.size() >= 11:
			_spawn_car_on_pedestal(cars_list[8], Vector3(59.4, 0.32, -13.0), 0.35)
			_spawn_car_on_pedestal(cars_list[10], Vector3(63.2, 0.32, -14.6), 0.35)
			_spawn_car_on_pedestal(cars_list[11], Vector3(63.2, 0.32, -9.4), 0.35)

	# E) BAR ROTA 88 (terraço com mesas de bistrô + toldo vermelho quente + neon + plantas) — só no bar antigo
	if _bar_v2 == null:
		_add_sloped_awning(decor, Vector3(60.0, 3.55, 56.9), Vector3(11.8, 0.16, 1.55), 0.0, Color(0.9, 0.22, 0.18, 1.0))
		_add_emissive_box(decor, "BarNeonStrip", Vector3(60.0, 4.2, 57.2), Vector3(9.0, 0.22, 0.16), Color(1.0, 0.48, 0.16, 1.0), 2.4)
		_spawn_prop_glb(decor, PROP_CAFE_SET, Vector3(55.4, 0.32, 54.4), 0.3, 1.0)
		_spawn_prop_glb(decor, PROP_CAFE_SET, Vector3(64.6, 0.32, 54.4), -0.35, 1.0)
		_spawn_prop_glb(decor, PROP_AFRAME, Vector3(62.2, 0.27, 54.6), PI - 0.2, 1.05)
		_spawn_prop_glb(decor, PROP_PLANT, Vector3(57.7, 0.32, 57.0), 0.5, 1.1)
		_spawn_prop_glb(decor, PROP_PLANT, Vector3(62.3, 0.32, 57.0), 2.0, 1.1)

	# F) PRAÇA CENTRAL / PALCO RIVALS CUP (arco metálico de festival, bandeiras, cerejeiras rosa e mesas!)
	# A Praça V4 já traz palco, árvores e mobiliário no próprio modelo: esta decoração é só da praça antiga.
	if _plaza_v4 == null:
		_build_legacy_plaza_decor(decor, cars_list)

	# G) PROPS VIVOS DE CIDADE, VAPOR ESTILO NY, NATUREZA E PARTÍCULAS ATMOSFÉRICAS
	var living_root: Node3D = _city_root if _city_root != null else self
	CityV3LivingProps.skip_plaza_lot = _plaza_v4 != null
	CityV3LivingProps.skip_rects.clear()
	if _bar_v2 != null:
		CityV3LivingProps.skip_rects.append(BAR_V2_RECT)
	if _loja3 != null:
		CityV3LivingProps.skip_rects.append(CityV3RivalsShop.LOT_RECT)
	if _loja2 != null:
		CityV3LivingProps.skip_rects.append(CityV3TurboPro.LOT_RECT)
	var living_res: Dictionary = CityV3LivingProps.populate(living_root, _manifest)
	_ambient_air_particles = living_res.get("air_particles") as GPUParticles3D


func _build_legacy_plaza_decor(decor: Node3D, cars_list: Array[CarData]) -> void:
	var stage_center := Vector3(0.0, 0.32, 18.0)
	# Torres laterais + viga superior do palco Rivals Cup
	for side: float in [-5.8, 5.8]:
		_add_box_to(decor, "TrussPillar_%.1f" % side, stage_center + Vector3(side, 3.2, 0.0), Vector3(0.45, 6.4, 0.45), Color(0.22, 0.26, 0.34, 1.0))
		_add_emissive_box(decor, "StageBanner_%.1f" % side, stage_center + Vector3(side, 3.6, -0.35), Vector3(1.1, 3.2, 0.08), Color(0.58, 0.24, 0.94, 1.0), 1.1)
	_add_box_to(decor, "TrussTopBeam", stage_center + Vector3(0.0, 6.3, 0.0), Vector3(12.2, 0.5, 0.5), Color(0.22, 0.26, 0.34, 1.0))
	_add_emissive_box(decor, "RivalsCupNeonHeader", stage_center + Vector3(0.0, 5.85, -0.32), Vector3(10.6, 0.9, 0.14), Color(0.48, 0.2, 0.92, 1.0), 1.45)
	_add_emissive_box(decor, "RivalsCupGoldTrim", stage_center + Vector3(0.0, 5.35, -0.36), Vector3(10.8, 0.14, 0.16), Color(1.0, 0.84, 0.2, 1.0), 2.2)

	# Carro campeão girando em pedestal no palco Rivals Cup
	if not cars_list.is_empty():
		_spawn_car_on_pedestal(cars_list[cars_list.size() - 1], Vector3(4.2, 0.32, 15.6), 0.38)

	# 2 Árvores cerejeiras rosa vibrantes fora dos canteiros existentes (gramado sul da Praça)
	_spawn_prop_glb(decor, PROP_CHERRY_TREE, Vector3(-11.5, 0.34, 10.5), 0.6, 1.15)
	_spawn_prop_glb(decor, PROP_CHERRY_TREE, Vector3(11.5, 0.34, 10.5), 2.4, 1.15)

	# Mesas de convivência com guarda-sol perto da pérgola + vasos em volta da fonte
	_spawn_prop_glb(decor, PROP_CAFE_SET, Vector3(-12.5, 0.36, -16.0), 0.4, 1.0)
	_spawn_prop_glb(decor, PROP_CAFE_SET, Vector3(12.5, 0.43, -16.0), -0.5, 1.0)
	for fpos: Vector3 in [
		Vector3(-6.2, 0.32, -6.2), Vector3(6.2, 0.32, -6.2),
		Vector3(-6.2, 0.32, 6.2), Vector3(6.2, 0.32, 6.2),
	]:
		_spawn_prop_glb(decor, PROP_PLANT, fpos, fpos.x * 0.3, 1.15)


func _spawn_animated_npc(
	custom_id: String,
	pos: Vector3,
	yaw: float,
	shirt_col: Color,
	pants_col: Color,
	accent_col: Color,
	cap_col: Color
) -> Node3D:
	var anim_data: Dictionary = NpcCharacterFactory.build_npc(custom_id, shirt_col, pants_col, accent_col, cap_col)
	var npc_root: Node3D = anim_data["root"] as Node3D
	npc_root.position = pos
	npc_root.rotation.y = yaw
	add_child(npc_root)
	_animated_npcs.append(anim_data)
	return npc_root


func _spawn_prop_glb(parent: Node3D, res_path: String, pos: Vector3, yaw: float = 0.0, prop_scale: float = 1.0) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var packed: PackedScene = load(res_path) as PackedScene
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	if inst is Node3D:
		var n3: Node3D = inst as Node3D
		n3.position = pos
		n3.rotation.y = yaw
		n3.scale = Vector3.ONE * prop_scale
		parent.add_child(n3)
		return n3
	inst.queue_free()
	return null


func _spawn_car_on_pedestal(car: CarData, pos: Vector3, car_scale: float = 0.34) -> void:
	_spawn_prop_glb(self, PROP_PEDESTAL, pos, 0.0, 1.0)
	var holder := Node3D.new()
	holder.position = pos + Vector3(0.0, 0.96, 0.0)
	add_child(holder)
	var cvis: Node3D = CarMeshFactory.build_car_visual(car, false, false)["root"]
	cvis.scale = Vector3.ONE * car_scale
	holder.add_child(cvis)
	_spinning_showcases.append(holder)


## Carro girando sobre um pedestal que já existe no cenário (bases de rivais da Praça V4).
func _spawn_spinning_car(car: CarData, top_pos: Vector3, car_scale: float) -> void:
	var holder := Node3D.new()
	holder.position = top_pos
	add_child(holder)
	var cvis: Node3D = CarMeshFactory.build_car_visual(car, false, false)["root"]
	cvis.scale = Vector3.ONE * car_scale
	holder.add_child(cvis)
	_spinning_showcases.append(holder)


func _build_shop_display_island(parent: Node3D, pos: Vector3, yaw: float, accent: Color) -> void:
	var island := Node3D.new()
	island.position = pos
	island.rotation.y = yaw
	parent.add_child(island)
	_add_box_to(island, "IslandBase", Vector3(0.0, 0.44, 0.0), Vector3(1.65, 0.88, 1.05), Color(0.2, 0.24, 0.32, 1.0))
	_add_emissive_box(island, "IslandTrim", Vector3(0.0, 0.84, 0.0), Vector3(1.7, 0.08, 1.1), accent, 0.75)
	_spawn_prop_glb(island, PROP_PACK_STACK, Vector3(-0.35, 0.88, 0.0), 0.15, 1.05)
	_spawn_prop_glb(island, PROP_PACK_STACK, Vector3(0.38, 0.88, 0.05), -0.35, 0.95)


func _add_sloped_awning(parent: Node3D, pos: Vector3, sz: Vector3, yaw: float, col: Color) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	var mi: MeshInstance3D = _add_box_to(holder, "AwningSlope", Vector3.ZERO, sz, col)
	mi.rotation.x = 0.28


func _add_poster(parent: Node3D, pos: Vector3, sz: Vector3, accent_col: Color, bg_col: Color) -> void:
	_add_box_to(parent, "PosterFrame", pos, sz + Vector3(0.02, 0.1, 0.1), Color(0.14, 0.16, 0.22, 1.0))
	_add_box_to(parent, "PosterArt", pos + Vector3(-0.02, 0.0, 0.0), sz, bg_col)
	_add_emissive_box(parent, "PosterStripe", pos + Vector3(-0.035, 0.0, 0.0), Vector3(0.02, sz.y * 0.32, sz.z * 0.72), accent_col, 0.65)


func _add_emissive_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, energy: float = 1.4) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.3
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_interact_ring(pos: Vector3, color: Color, radius: float = 1.2, opacity: float = 0.32) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.04
	ring.mesh = cyl
	ring.position = pos + Vector3(0.0, 0.04, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, opacity)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.1 * opacity / 0.32
	ring.material_override = mat
	add_child(ring)
	return ring


func _add_floating_label(parent: Node3D, text: String, pos: Vector3, color: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 30
	lbl.pixel_size = 0.0055
	lbl.modulate = color
	lbl.outline_size = 6
	parent.add_child(lbl)


func _add_box_to(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	mi.material_override = mat
	parent.add_child(mi)
	return mi
