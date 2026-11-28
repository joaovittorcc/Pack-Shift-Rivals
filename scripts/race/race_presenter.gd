class_name RacePresenter
extends Node3D

## Apresentação 3D + HUD mínima da corrida greybox (M1).
## Apenas consome o estado da RaceSimulation; nenhuma regra de corrida vive aqui.

const DEFAULT_TRACK_PATH: String = "res://data/tracks/track_oval_greybox.tres"
const DEFAULT_CAR_PATHS: Array[String] = [
	"res://data/cars/car_vento_gt.tres",
	"res://data/cars/car_apex_rs.tres",
]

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

## Ângulos automáticos da câmera dinâmica (direita, esquerda, de cima e acompanhamento do pelotão).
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

var simulation: RaceSimulation
var camera_mode: CameraMode = CameraMode.DYNAMIC_BROADCAST
var camera_zoom: float = 1.0
var _dynamic_shot_index: int = 0
var _dynamic_shot_timer: float = 0.0
var _camera_look_current: Vector3 = Vector3(2.0, 0.0, 2.0)

var _track_path: Path3D
var _camera: Camera3D
var _car_followers: Array[PathFollow3D] = []
var _car_visuals: Array[Node3D] = []

# Referências da HUD
var _lbl_lap: Label
var _lbl_pos: Label
var _lbl_timer: Label
var _lbl_standings: Label
var _lbl_camera: Label
var _result_panel: PanelContainer
var _lbl_result: Label


func _ready() -> void:
	_load_defaults_if_needed()
	_build_environment()
	_build_oval_track()
	_build_camera()
	_build_hud()
	start_new_race()


func _physics_process(delta: float) -> void:
	if simulation == null:
		return
	simulation.advance_time(delta)
	_sync_car_transforms()
	_update_camera(delta)
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.keycode == KEY_R:
			start_new_race()
		elif key_event.keycode == KEY_C:
			_toggle_camera_mode()
		elif key_event.keycode == KEY_V:
			_next_dynamic_shot()
		elif key_event.keycode == KEY_EQUAL or key_event.keycode == KEY_KP_ADD:
			camera_zoom = clampf(camera_zoom - 0.1, 0.5, 1.8)
		elif key_event.keycode == KEY_MINUS or key_event.keycode == KEY_KP_SUBTRACT:
			camera_zoom = clampf(camera_zoom + 0.1, 0.5, 1.8)
	elif event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_zoom = clampf(camera_zoom - 0.08, 0.5, 1.8)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_zoom = clampf(camera_zoom + 0.08, 0.5, 1.8)


func start_new_race() -> void:
	simulation = RaceSimulation.new()
	simulation.setup(track_data, cars_data, 0)
	_dynamic_shot_index = 0
	_dynamic_shot_timer = 0.0
	_rebuild_car_nodes()
	_sync_car_transforms()
	if _result_panel != null:
		_result_panel.visible = false
	_update_camera_label()
	_update_hud()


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


func _load_defaults_if_needed() -> void:
	if track_data == null:
		track_data = load(DEFAULT_TRACK_PATH) as TrackData
	if cars_data.is_empty():
		for path: String in DEFAULT_CAR_PATHS:
			var car: CarData = load(path) as CarData
			if car != null:
				cars_data.append(car)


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

	# Chão greybox neutro
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(180.0, 140.0)
	ground.mesh = plane
	ground.position = Vector3(0.0, -0.05, 0.0)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.24, 0.29, 0.26, 1.0)
	ground_mat.roughness = 0.95
	ground.material_override = ground_mat
	add_child(ground)


func _build_oval_track() -> void:
	_track_path = Path3D.new()
	_track_path.name = "TrackPath"
	var curve := Curve3D.new()
	curve.bake_interval = 0.5

	# Gera um circuito oval suave e fechado:
	# Começa na reta inferior (z = +R, andando para +X), curva direita, reta superior (-X), curva esquerda.
	var points: Array[Vector3] = []
	var straight_steps: int = 16
	var turn_steps: int = 24

	# Reta inferior (x: -S -> +S, z = +R)
	for i: int in range(straight_steps):
		var t: float = float(i) / float(straight_steps)
		var x: float = lerpf(-OVAL_STRAIGHT_HALF, OVAL_STRAIGHT_HALF, t)
		points.append(Vector3(x, 0.0, OVAL_TURN_RADIUS))

	# Curva direita (centro em +S, 0; ângulo de +PI/2 até -PI/2)
	for i: int in range(turn_steps):
		var t: float = float(i) / float(turn_steps)
		var angle: float = lerpf(PI * 0.5, -PI * 0.5, t)
		var x: float = OVAL_STRAIGHT_HALF + cos(angle) * OVAL_TURN_RADIUS
		var z: float = sin(angle) * OVAL_TURN_RADIUS
		points.append(Vector3(x, 0.0, z))

	# Reta superior (x: +S -> -S, z = -R)
	for i: int in range(straight_steps):
		var t: float = float(i) / float(straight_steps)
		var x: float = lerpf(OVAL_STRAIGHT_HALF, -OVAL_STRAIGHT_HALF, t)
		points.append(Vector3(x, 0.0, -OVAL_TURN_RADIUS))

	# Curva esquerda (centro em -S, 0; ângulo de -PI/2 até -3*PI/2)
	for i: int in range(turn_steps):
		var t: float = float(i) / float(turn_steps)
		var angle: float = lerpf(-PI * 0.5, -PI * 1.5, t)
		var x: float = -OVAL_STRAIGHT_HALF + cos(angle) * OVAL_TURN_RADIUS
		var z: float = sin(angle) * OVAL_TURN_RADIUS
		points.append(Vector3(x, 0.0, z))

	for pt: Vector3 in points:
		curve.add_point(pt)
	# Fecha o circuito conectando ao primeiro ponto.
	curve.add_point(points[0])

	_track_path.curve = curve
	add_child(_track_path)

	# Malha visual da pista gerada ao longo do Path3D
	_build_road_mesh(curve)
	_build_start_finish_line()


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
	road_mat.albedo_color = Color(0.18, 0.19, 0.22, 1.0)
	road_mat.roughness = 0.85
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh.material_override = road_mat
	add_child(road_mesh)

	# Faixas laterais de referência (curbs cinza-claro)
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


func _build_start_finish_line() -> void:
	var line := MeshInstance3D.new()
	line.name = "StartFinishLine"
	var box := BoxMesh.new()
	box.size = Vector3(1.1, 0.05, TRACK_WIDTH)
	line.mesh = box
	line.position = Vector3(-OVAL_STRAIGHT_HALF, 0.04, OVAL_TURN_RADIUS)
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
	_car_visuals.clear()

	for state: RaceSimulation.CompetitorState in simulation.competitors:
		var follower := PathFollow3D.new()
		follower.name = "Follower_%s" % state.competitor_id
		follower.loop = true
		follower.rotation_mode = PathFollow3D.ROTATION_ORIENTED
		_track_path.add_child(follower)

		var visual: Node3D = _create_placeholder_car(state.car)
		visual.position = Vector3(state.lane_offset, 0.0, 0.0)
		follower.add_child(visual)

		_car_followers.append(follower)
		_car_visuals.append(visual)


func _create_placeholder_car(car: CarData) -> Node3D:
	var root := Node3D.new()
	root.name = "CarVisual_%s" % car.id

	# Carroceria (aponta para -Z, orientação padrão do PathFollow3D)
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

	# Cabine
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

	# Farol frontal (para deixar clara a frente do carrinho)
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

	# 4 rodas simples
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

	return root


func _sync_car_transforms() -> void:
	if simulation == null:
		return
	for i: int in range(simulation.competitors.size()):
		if i >= _car_followers.size():
			break
		var state: RaceSimulation.CompetitorState = simulation.competitors[i]
		_car_followers[i].progress_ratio = simulation.get_lap_ratio(state)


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

	# Barra superior
	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 16.0
	top_panel.offset_top = 12.0
	top_panel.offset_right = -16.0
	top_panel.offset_bottom = 64.0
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

	# Painel de telemetria / classificação
	var info_panel := PanelContainer.new()
	info_panel.offset_left = 16.0
	info_panel.offset_top = 76.0
	info_panel.offset_right = 430.0
	info_panel.offset_bottom = 220.0
	canvas.add_child(info_panel)

	_lbl_standings = Label.new()
	_lbl_standings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_panel.add_child(_lbl_standings)

	# Painel central de resultado
	_result_panel = PanelContainer.new()
	_result_panel.anchor_left = 0.5
	_result_panel.anchor_right = 0.5
	_result_panel.anchor_top = 0.5
	_result_panel.anchor_bottom = 0.5
	_result_panel.offset_left = -260.0
	_result_panel.offset_right = 260.0
	_result_panel.offset_top = -110.0
	_result_panel.offset_bottom = 110.0
	_result_panel.visible = false
	canvas.add_child(_result_panel)

	var result_box := VBoxContainer.new()
	result_box.alignment = BoxContainer.ALIGNMENT_CENTER
	result_box.add_theme_constant_override("separation", 12)
	_result_panel.add_child(result_box)

	_lbl_result = Label.new()
	_lbl_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(_lbl_result)

	var btn_restart_result := Button.new()
	btn_restart_result.text = "Correr Novamente (R)"
	btn_restart_result.pressed.connect(start_new_race)
	result_box.add_child(btn_restart_result)

	# Barra inferior (controles + aviso da etapa)
	var bottom_panel := PanelContainer.new()
	bottom_panel.anchor_left = 0.0
	bottom_panel.anchor_right = 1.0
	bottom_panel.anchor_top = 1.0
	bottom_panel.anchor_bottom = 1.0
	bottom_panel.offset_left = 16.0
	bottom_panel.offset_right = -16.0
	bottom_panel.offset_top = -64.0
	bottom_panel.offset_bottom = -12.0
	canvas.add_child(bottom_panel)

	var bottom_bar := HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 16)
	bottom_panel.add_child(bottom_bar)

	var btn_restart := Button.new()
	btn_restart.text = "Reiniciar Corrida (R)"
	btn_restart.pressed.connect(start_new_race)
	bottom_bar.add_child(btn_restart)

	var btn_cam := Button.new()
	btn_cam.text = "Travar no Carro (C)"
	btn_cam.pressed.connect(_toggle_camera_mode)
	bottom_bar.add_child(btn_cam)

	var btn_next_angle := Button.new()
	btn_next_angle.text = "Próx. Ângulo (V)"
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
		cam_text = "Dinâmica Auto (%s)" % shot_name
	else:
		cam_text = "Travada no Carro (Perto)"
	_lbl_camera.text = "Câmera: %s  |  Zoom: Scroll / +/-" % cam_text


func _update_hud() -> void:
	if simulation == null or simulation.competitors.is_empty():
		return

	var player: RaceSimulation.CompetitorState = simulation.competitors[0]
	_lbl_lap.text = "%s  |  VOLTA %d/%d" % [track_data.display_name, player.current_lap, track_data.total_laps]
	_lbl_pos.text = "JOGADOR: %dº LUGAR" % player.placement
	_lbl_timer.text = "TEMPO %s" % _format_time(simulation.elapsed_time)

	var lines: Array[String] = []
	for state: RaceSimulation.CompetitorState in simulation.get_standings():
		var pct: float = simulation.get_total_progress_ratio(state) * 100.0
		var status_str: String = "CHEGOU (%s)" % _format_time(state.finish_time) if state.finished else "Volta %d/%d · %.0f%% · %.1f m/s" % [state.current_lap, track_data.total_laps, pct, state.current_speed]
		var laps_str: String = ""
		if not state.lap_times.is_empty():
			var formatted_laps: Array[String] = []
			for lt: float in state.lap_times:
				formatted_laps.append(_format_time(lt))
			laps_str = " | Voltas: %s" % ", ".join(formatted_laps)
		lines.append("%dº  %s — %s%s" % [state.placement, state.car.display_name, status_str, laps_str])
	_lbl_standings.text = "\n".join(lines)

	if simulation.race_finished and not _result_panel.visible:
		var winner: RaceSimulation.CompetitorState = simulation.get_winner()
		var summary: Array[String] = [
			"CORRIDA FINALIZADA",
			"Vencedor: %s" % winner.car.display_name,
			"",
		]
		for state: RaceSimulation.CompetitorState in simulation.get_standings():
			summary.append("%dº %s — Total: %s" % [state.placement, state.car.display_name, _format_time(state.finish_time)])
		_lbl_result.text = "\n".join(summary)
		_result_panel.visible = true


func _format_time(seconds: float) -> String:
	var clamped: float = maxf(seconds, 0.0)
	var mins: int = int(floor(clamped / 60.0))
	var secs: float = fmod(clamped, 60.0)
	return "%02d:%05.2f" % [mins, secs]
