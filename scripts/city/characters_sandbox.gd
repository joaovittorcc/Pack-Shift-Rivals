extends Node3D

## Cena Sandbox dedicada para inspecionar todos os 23 personagens 3D animados.
## Controles:
##   - WASD / Setas: mover câmera | Q/E: descer/subir | Shift: velocidade 2.5x
##   - Botão direito do mouse + arrastar: girar câmera
##   - Teclas 1..9 / 0 (ou botões na HUD): trocar animação de todos os 23 personagens
##   - Tab / [ ] : focar close-up no próximo/anterior personagem | R: visão geral
##   - T: girar personagens 360° (turntable) | L: alternar luz (Dia / Quente / Noite)
##   - Espaço: pausar/retomar animações

const GROUP_LAYOUT: Array[Dictionary] = [
	{"group": "vilao", "title": "VILÕES (4)", "z": -5.4},
	{"group": "rival_amigo", "title": "RIVAIS AMIGOS (8)", "z": -1.8},
	{"group": "rival_inimigo", "title": "RIVAIS INIMIGOS (7)", "z": 1.8},
	{"group": "cole", "title": "COLE (1)", "z": 5.2, "x_offset": -4.8},
	{"group": "equipe", "title": "EQUIPE & LOJAS (3)", "z": 5.2, "x_offset": 2.4},
]

const LIGHTING_PRESETS: Array[Dictionary] = [
	{
		"name": "Dia Estúdio",
		"sky_top": Color(0.24, 0.44, 0.72),
		"sky_horizon": Color(0.76, 0.84, 0.94),
		"ambient": 0.85,
		"sun_col": Color(1.0, 0.98, 0.94),
		"sun_energy": 1.45,
		"fill_col": Color(0.76, 0.86, 1.0),
		"fill_energy": 0.55,
	},
	{
		"name": "Quente (Bar / Pôr do Sol)",
		"sky_top": Color(0.24, 0.17, 0.28),
		"sky_horizon": Color(0.92, 0.56, 0.34),
		"ambient": 0.62,
		"sun_col": Color(1.0, 0.78, 0.52),
		"sun_energy": 1.55,
		"fill_col": Color(0.55, 0.62, 0.92),
		"fill_energy": 0.45,
	},
	{
		"name": "Noite Neon",
		"sky_top": Color(0.05, 0.07, 0.14),
		"sky_horizon": Color(0.14, 0.16, 0.28),
		"ambient": 0.42,
		"sun_col": Color(0.68, 0.82, 1.0),
		"sun_energy": 1.05,
		"fill_col": Color(1.0, 0.46, 0.72),
		"fill_energy": 0.65,
	},
]

var _characters: Array[Dictionary] = []
var _cam: Camera3D = null
var _env: Environment = null
var _sky_mat: ProceduralSkyMaterial = null
var _sun: DirectionalLight3D = null
var _fill: DirectionalLight3D = null

var _yaw: float = 0.0
var _pitch: float = -0.30
var _dragging: bool = false
var _paused: bool = false
var _turntable: bool = false
var _lighting_idx: int = 0
var _focus_idx: int = -1
var _current_anim: String = "Idle"
var _status_label: Label = null


func _ready() -> void:
	_build_environment()
	_build_stage_floor()
	_spawn_all_characters()
	_setup_camera()
	_build_hud()
	_apply_lighting_preset(0)


func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.ground_bottom_color = Color(0.16, 0.18, 0.22)
	_sky_mat.ground_horizon_color = Color(0.36, 0.40, 0.46)
	sky.sky_material = _sky_mat
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_node.environment = _env
	add_child(env_node)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	_sun.shadow_enabled = true
	add_child(_sun)

	_fill = DirectionalLight3D.new()
	_fill.rotation_degrees = Vector3(-24.0, -145.0, 0.0)
	add_child(_fill)


func _apply_lighting_preset(idx: int) -> void:
	_lighting_idx = idx % LIGHTING_PRESETS.size()
	var p: Dictionary = LIGHTING_PRESETS[_lighting_idx]
	if _sky_mat != null:
		_sky_mat.sky_top_color = p["sky_top"]
		_sky_mat.sky_horizon_color = p["sky_horizon"]
	if _env != null:
		_env.ambient_light_energy = float(p["ambient"])
	if _sun != null:
		_sun.light_color = p["sun_col"]
		_sun.light_energy = float(p["sun_energy"])
	if _fill != null:
		_fill.light_color = p["fill_col"]
		_fill.light_energy = float(p["fill_energy"])
	_refresh_status()


func _build_stage_floor() -> void:
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "SandboxFloor"
	var box := BoxMesh.new()
	box.size = Vector3(28.0, 0.2, 20.0)
	floor_mi.mesh = box
	floor_mi.position = Vector3(0.0, -0.1, 0.2)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.22, 0.26)
	mat.roughness = 0.85
	floor_mi.material_override = mat
	add_child(floor_mi)


func _spawn_all_characters() -> void:
	var spacing: float = 1.72

	for row: Dictionary in GROUP_LAYOUT:
		var group_id: String = String(row["group"])
		var entries: Array[Dictionary] = CharacterRosterCatalog.get_by_group(group_id)
		if entries.is_empty():
			continue

		var row_z: float = float(row["z"])
		var x_offset: float = float(row.get("x_offset", 0.0))
		var start_x: float = x_offset - 0.5 * float(entries.size() - 1) * spacing
		var group_col: Color = entries[0]["color"]

		# Faixa colorida no piso do grupo
		var strip := MeshInstance3D.new()
		var strip_mesh := BoxMesh.new()
		strip_mesh.size = Vector3(maxf(1.8, float(entries.size()) * spacing + 0.6), 0.03, 1.15)
		strip.mesh = strip_mesh
		strip.position = Vector3(x_offset, 0.015, row_z)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = group_col.darkened(0.55)
		smat.roughness = 0.7
		strip.material_override = smat
		add_child(strip)

		# Placa de título do grupo na lateral esquerda da faixa (sem sobrepor personagens)
		var header := Label3D.new()
		header.text = String(row["title"])
		header.font_size = 44
		header.pixel_size = 0.0052
		header.modulate = group_col.lightened(0.25)
		header.outline_size = 10
		header.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		header.position = Vector3(start_x - 2.1, 1.25, row_z)
		add_child(header)

		for i: int in range(entries.size()):
			var info: Dictionary = entries[i]
			var scene_path: String = String(info["scene_path"])
			if not ResourceLoader.exists(scene_path):
				push_warning("Character scene missing: " + scene_path)
				continue
			var ps: PackedScene = load(scene_path) as PackedScene
			if ps == null:
				continue
			var char_inst: Node3D = ps.instantiate() as Node3D
			var px: float = start_x + float(i) * spacing
			char_inst.position = Vector3(px, 0.03, row_z)
			add_child(char_inst)
			_characters.append({"node": char_inst, "info": info})

			# Plaquinha individual com nome + papel
			var tag := Label3D.new()
			tag.text = "%s\n%s" % [String(info["display_name"]), String(info["subtitle"])]
			tag.font_size = 30
			tag.pixel_size = 0.0036
			tag.modulate = Color(0.98, 0.98, 1.0)
			tag.outline_size = 8
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.position = Vector3(px, float(info["height_m"]) + 0.32, row_z)
			add_child(tag)


func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 48.0
	_cam.current = true
	add_child(_cam)
	_reset_camera()


func _reset_camera() -> void:
	_focus_idx = -1
	_cam.position = Vector3(0.0, 5.4, 14.4)
	_yaw = 0.0
	_pitch = -0.30
	_apply_cam_rot()
	_refresh_status()


func _focus_character(delta_idx: int) -> void:
	if _characters.is_empty():
		return
	if _focus_idx < 0:
		_focus_idx = 0 if delta_idx >= 0 else (_characters.size() - 1)
	else:
		_focus_idx = (_focus_idx + delta_idx + _characters.size()) % _characters.size()
	var entry: Dictionary = _characters[_focus_idx]
	var node: Node3D = entry["node"] as Node3D
	var h: float = float(entry["info"]["height_m"])
	_cam.position = node.global_position + Vector3(0.0, h * 0.72, 3.25)
	_yaw = 0.0
	_pitch = -0.04
	_apply_cam_rot()
	_refresh_status()


func _apply_cam_rot() -> void:
	_cam.rotation = Vector3(_pitch, _yaw, 0.0)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.position = Vector2(14.0, 14.0)
	canvas.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "SANDBOX — 23 PERSONAGENS ANIMADOS (UAL1_Standard · 43 Animações)"
	vbox.add_child(title)

	_status_label = Label.new()
	vbox.add_child(_status_label)

	var controls := Label.new()
	controls.text = "WASD/Q/E: mover | Botão Dir.: girar | Tab: focar próximo | T: girar 360° | L: luz | R: visão geral | Espaço: pausar"
	vbox.add_child(controls)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	vbox.add_child(btn_row)

	for item: Dictionary in CharacterRosterCatalog.PREVIEW_ANIMATIONS:
		var btn := Button.new()
		btn.text = "[%s] %s" % [String(item["key"]), String(item["label"])]
		var aname: String = String(item["anim"])
		btn.pressed.connect(func() -> void: set_all_animation(aname))
		btn_row.add_child(btn)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 6)
	vbox.add_child(util_row)

	var prev_btn := Button.new()
	prev_btn.text = "← Anterior"
	prev_btn.pressed.connect(func() -> void: _focus_character(-1))
	util_row.add_child(prev_btn)

	var next_btn := Button.new()
	next_btn.text = "Próximo (Tab) →"
	next_btn.pressed.connect(func() -> void: _focus_character(1))
	util_row.add_child(next_btn)

	var overview_btn := Button.new()
	overview_btn.text = "Visão Geral [R]"
	overview_btn.pressed.connect(_reset_camera)
	util_row.add_child(overview_btn)

	var spin_btn := Button.new()
	spin_btn.text = "Turntable 360° [T]"
	spin_btn.pressed.connect(_toggle_turntable)
	util_row.add_child(spin_btn)

	var light_btn := Button.new()
	light_btn.text = "Iluminação [L]"
	light_btn.pressed.connect(func() -> void: _apply_lighting_preset(_lighting_idx + 1))
	util_row.add_child(light_btn)

	_refresh_status()


func _refresh_status() -> void:
	if _status_label == null:
		return
	var light_name: String = String(LIGHTING_PRESETS[_lighting_idx]["name"])
	var focus_str: String = "Visão Geral"
	if _focus_idx >= 0 and _focus_idx < _characters.size():
		var info: Dictionary = _characters[_focus_idx]["info"]
		focus_str = "#%d %s (%.2fm · %s)" % [
			_focus_idx + 1,
			String(info["display_name"]),
			float(info["height_m"]),
			String(info["subtitle"]),
		]
	_status_label.text = "Elenco: %d/23 | Animação: %s | Luz: %s | Foco: %s%s" % [
		_characters.size(),
		_current_anim,
		light_name,
		focus_str,
		" | 360° ON" if _turntable else "",
	]


func set_all_animation(anim_name: String) -> void:
	_current_anim = anim_name
	_paused = false
	for entry: Dictionary in _characters:
		var ch: Node3D = entry["node"] as Node3D
		if is_instance_valid(ch) and ch.has_method("play_anim"):
			ch.call("play_anim", anim_name, true, 0.2)
	_refresh_status()


func _toggle_turntable() -> void:
	_turntable = not _turntable
	if not _turntable:
		for entry: Dictionary in _characters:
			var ch: Node3D = entry["node"] as Node3D
			if is_instance_valid(ch):
				ch.rotation.y = 0.0
	_refresh_status()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.0045
		_pitch = clampf(_pitch - mm.relative.y * 0.0045, -1.35, 0.85)
		_apply_cam_rot()
	elif event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_R:
				_reset_camera()
			elif ke.keycode == KEY_SPACE:
				_toggle_pause()
			elif ke.keycode == KEY_T:
				_toggle_turntable()
			elif ke.keycode == KEY_L:
				_apply_lighting_preset(_lighting_idx + 1)
			elif ke.keycode == KEY_TAB:
				_focus_character(-1 if ke.shift_pressed else 1)
			elif ke.keycode == KEY_BRACKETLEFT:
				_focus_character(-1)
			elif ke.keycode == KEY_BRACKETRIGHT:
				_focus_character(1)
			elif ke.keycode >= KEY_1 and ke.keycode <= KEY_9:
				var idx: int = ke.keycode - KEY_1
				if idx < CharacterRosterCatalog.PREVIEW_ANIMATIONS.size():
					set_all_animation(String(CharacterRosterCatalog.PREVIEW_ANIMATIONS[idx]["anim"]))
			elif ke.keycode == KEY_0:
				if CharacterRosterCatalog.PREVIEW_ANIMATIONS.size() >= 10:
					set_all_animation(String(CharacterRosterCatalog.PREVIEW_ANIMATIONS[9]["anim"]))


func _toggle_pause() -> void:
	_paused = not _paused
	for entry: Dictionary in _characters:
		var ch: Node3D = entry["node"] as Node3D
		if not is_instance_valid(ch):
			continue
		var ap: AnimationPlayer = ch.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null:
			if _paused:
				ap.pause()
			else:
				ap.play(_current_anim)


func _process(delta: float) -> void:
	if _turntable:
		for entry: Dictionary in _characters:
			var ch: Node3D = entry["node"] as Node3D
			if is_instance_valid(ch):
				ch.rotation.y += delta * 0.85
	if _cam == null:
		return
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir -= _cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir += _cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir -= _cam.global_transform.basis.x
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir += _cam.global_transform.basis.x
	if Input.is_key_pressed(KEY_E):
		dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q):
		dir -= Vector3.UP
	if dir.length_squared() > 0.001:
		var spd: float = 12.0 if Input.is_key_pressed(KEY_SHIFT) else 5.5
		_cam.position += dir.normalized() * spd * delta
