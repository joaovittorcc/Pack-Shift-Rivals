extends Node3D

## Cena Sandbox dedicada para inspecionar todos os 23 personagens 3D animados.
## Controles:
##   - WASD / Setas: mover câmera | Q/E: descer/subir | Shift: velocidade 2.5x
##   - Botão direito do mouse + arrastar: girar câmera
##   - Teclas 1..9 (ou botões na HUD): trocar animação de todos os 23 personagens
##   - R: resetar câmera panorâmica | Espaço: pausar/retomar animações

const GROUP_LAYOUT: Array[Dictionary] = [
	{"group": "vilao", "title": "VILÕES (4)", "z": -5.0},
	{"group": "rival_amigo", "title": "RIVAIS — AMIGOS (8)", "z": -1.6},
	{"group": "rival_inimigo", "title": "RIVAIS — INIMIGOS (7)", "z": 1.8},
	{"group": "cole", "title": "COLE (1)", "z": 5.0, "x_offset": -4.6},
	{"group": "equipe", "title": "EQUIPE & LOJAS (3)", "z": 5.0, "x_offset": 2.2},
]

var _characters: Array[Node3D] = []
var _cam: Camera3D = null
var _yaw: float = 0.0
var _pitch: float = -0.32
var _dragging: bool = false
var _paused: bool = false
var _current_anim: String = "Idle"
var _status_label: Label = null


func _ready() -> void:
	_build_environment()
	_build_stage_floor()
	_spawn_all_characters()
	_setup_camera()
	_build_hud()


func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.44, 0.72)
	sky_mat.sky_horizon_color = Color(0.76, 0.84, 0.94)
	sky_mat.ground_bottom_color = Color(0.18, 0.20, 0.24)
	sky_mat.ground_horizon_color = Color(0.45, 0.48, 0.54)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-24.0, -145.0, 0.0)
	fill.light_color = Color(0.76, 0.86, 1.0)
	fill.light_energy = 0.55
	add_child(fill)


func _build_stage_floor() -> void:
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "SandboxFloor"
	var box := BoxMesh.new()
	box.size = Vector3(24.0, 0.2, 18.0)
	floor_mi.mesh = box
	floor_mi.position = Vector3(0.0, -0.1, 0.2)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.24, 0.28)
	mat.roughness = 0.85
	floor_mi.material_override = mat
	add_child(floor_mi)


func _spawn_all_characters() -> void:
	var spacing: float = 1.65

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
		strip_mesh.size = Vector3(maxf(1.6, float(entries.size()) * spacing + 0.5), 0.03, 1.1)
		strip.mesh = strip_mesh
		strip.position = Vector3(x_offset, 0.015, row_z)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = group_col.darkened(0.55)
		smat.roughness = 0.7
		strip.material_override = smat
		add_child(strip)

		# Placa de título do grupo na lateral esquerda da faixa (sem cobrir os personagens de trás)
		var header := Label3D.new()
		header.text = String(row["title"])
		header.font_size = 46
		header.pixel_size = 0.0052
		header.modulate = group_col.lightened(0.25)
		header.outline_size = 10
		header.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		header.position = Vector3(start_x - 1.75, 1.35, row_z)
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
			_characters.append(char_inst)

			# Plaquinha individual com nome + papel
			var tag := Label3D.new()
			tag.text = "%s\n%s" % [String(info["display_name"]), String(info["subtitle"])]
			tag.font_size = 32
			tag.pixel_size = 0.0038
			tag.modulate = Color(0.98, 0.98, 1.0)
			tag.outline_size = 8
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.position = Vector3(px, float(info["height_m"]) + 0.34, row_z)
			add_child(tag)


func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 48.0
	_cam.current = true
	add_child(_cam)
	_reset_camera()


func _reset_camera() -> void:
	_cam.position = Vector3(0.0, 5.2, 13.8)
	_yaw = 0.0
	_pitch = -0.32
	_apply_cam_rot()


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
	title.text = "SANDBOX — 23 PERSONAGENS ANIMADOS (UAL1_Standard)"
	vbox.add_child(title)

	_status_label = Label.new()
	_status_label.text = "Personagens carregados: %d/23 | Animação: Idle" % _characters.size()
	vbox.add_child(_status_label)

	var controls := Label.new()
	controls.text = "WASD/Q/E: mover câmera | Botão Dir. Mouse: girar | R: reset | Espaço: pausar"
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


func set_all_animation(anim_name: String) -> void:
	_current_anim = anim_name
	_paused = false
	for ch: Node3D in _characters:
		if is_instance_valid(ch) and ch.has_method("play_anim"):
			ch.call("play_anim", anim_name, true, 0.2)
	if _status_label != null:
		_status_label.text = "Personagens carregados: %d/23 | Animação: %s" % [_characters.size(), anim_name]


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
			elif ke.keycode >= KEY_1 and ke.keycode <= KEY_9:
				var idx: int = ke.keycode - KEY_1
				if idx < CharacterRosterCatalog.PREVIEW_ANIMATIONS.size():
					set_all_animation(String(CharacterRosterCatalog.PREVIEW_ANIMATIONS[idx]["anim"]))


func _toggle_pause() -> void:
	_paused = not _paused
	for ch: Node3D in _characters:
		if not is_instance_valid(ch):
			continue
		var ap: AnimationPlayer = ch.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null:
			if _paused:
				ap.pause()
			else:
				ap.play(_current_anim)


func _process(delta: float) -> void:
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
