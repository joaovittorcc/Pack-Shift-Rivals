extends SceneTree

## Script utilitário do turno noturno para capturar os mesmos ângulos da Cidade V3 / Praça V4
## em Manhã (08:15), Fim de Tarde (17:35) e Noite (22:15), medindo FPS e contagem de draw calls.
##
## Uso:
##   $env:APPDATA="$env:TEMP\psr_antigravity"
##   Godot_v4.7.2-stable_win64_console.exe --path . -s res://scripts/city/capture_night_shift_views.gd -- docs/noite/capturas/00_antes

const CITY_SCENE_PATH: String = "res://scenes/city/city_hub_v3.tscn"

const TIMES_OF_DAY: Array[Dictionary] = [
	{"id": "manha", "hour": 8.25},
	{"id": "tarde", "hour": 17.55},
	{"id": "noite", "hour": 22.25},
]

const CAM_ANGLES: Array[Dictionary] = [
	{
		"id": "01_praca_aerea",
		"pos": Vector3(0.0, 32.0, 56.0),
		"target": Vector3(0.0, 1.0, -4.0),
		"fov": 52.0,
	},
	{
		"id": "02_praca_entrada_sul",
		"pos": Vector3(0.0, 2.0, 31.5),
		"target": Vector3(0.0, 2.3, -4.0),
		"fov": 64.0,
	},
	{
		"id": "03_praca_fonte_arena",
		"pos": Vector3(9.5, 2.5, 22.0),
		"target": Vector3(17.0, 1.7, -2.0),
		"fov": 64.0,
	},
	{
		"id": "04_praca_terraco_oito",
		"pos": Vector3(-7.5, 3.2, 23.0),
		"target": Vector3(-20.0, 1.8, -10.0),
		"fov": 64.0,
	},
	{
		"id": "05_avenida_lojas",
		"pos": Vector3(-46.0, 3.8, 45.5),
		"target": Vector3(12.0, 3.2, 43.0),
		"fov": 62.0,
	},
	{
		"id": "06_casa_quintal",
		"pos": Vector3(-64.0, 4.2, 48.0),
		"target": Vector3(-83.0, 2.4, 65.0),
		"fov": 60.0,
	},
]

const FACADE_ANGLES: Array[Dictionary] = [
	{
		"id": "07_fachada_rivals_cafe",
		"pos": Vector3(-28.0, 2.6, 42.5),
		"target": Vector3(-16.0, 2.8, 56.5),
		"fov": 58.0,
	},
	{
		"id": "08_fachada_turbo_pro",
		"pos": Vector3(-36.5, 2.8, -5.0),
		"target": Vector3(-52.5, 3.0, -12.0),
		"fov": 58.0,
	},
	{
		"id": "09_fachada_boutique",
		"pos": Vector3(36.5, 2.8, -5.0),
		"target": Vector3(53.5, 3.0, -12.0),
		"fov": 58.0,
	},
	{
		"id": "10_fachada_bar_rota88",
		"pos": Vector3(48.0, 2.8, 41.0),
		"target": Vector3(60.0, 3.2, 55.5),
		"fov": 58.0,
	},
]

const G5_ANGLES: Array[Dictionary] = [
	{
		"id": "11_mural_praca_close",
		"pos": Vector3(4.5, 1.95, 20.6),
		"target": Vector3(6.65, 1.95, 15.8),
		"fov": 52.0,
	},
	{
		"id": "12_vaga_rival_B",
		"pos": Vector3(9.5, 2.5, 25.0),
		"target": Vector3(17.5, 2.6, 18.5),
		"fov": 56.0,
	},
	{
		"id": "13_vaga_rival_A",
		"pos": Vector3(14.5, 2.8, -4.5),
		"target": Vector3(23.0, 2.8, -12.5),
		"fov": 56.0,
	},
	{
		"id": "14_vaga_rival_S",
		"pos": Vector3(-13.5, 2.8, -1.5),
		"target": Vector3(-21.5, 2.8, -9.0),
		"fov": 56.0,
	},
]


func _initialize() -> void:
	call_deferred("_run")


func _get_out_dir() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and not args[0].is_empty():
		return args[0]
	return "docs/noite/capturas/00_antes"


func _run() -> void:
	var out_rel: String = _get_out_dir()
	var out_abs: String = ProjectSettings.globalize_path("res://" + out_rel.trim_prefix("res://"))
	DirAccess.make_dir_recursive_absolute(out_abs)

	if OS.get_cmdline_user_args().has("--g6"):
		await _run_g6_plus_cars_showcase(out_rel, out_abs)
		quit(0)
		return

	var packed: PackedScene = load(CITY_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Falha ao carregar %s" % CITY_SCENE_PATH)
		quit(1)
		return

	var city: Node3D = packed.instantiate() as Node3D
	root.add_child(city)

	# Espera a inicialização completa (colisões, props, materiais, sky)
	for _i: int in range(8):
		await process_frame

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Oculta HUD e overlays para capturas limpas do cenário
	for hide_name: String in ["CityUI", "GPSOverlay"]:
		var n: Node = city.find_child(hide_name, true, false)
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false

	# Desliga movimento do jogador para a câmera fixa não sofrer interferência
	var player: Node = city.find_child("FirstPersonPlayer", true, false)
	if player != null:
		player.set_physics_process(false)
		player.set_process(false)

	var sky: Node = city.find_child("DayNightSky", true, false)
	if sky != null:
		sky.set("cycle_paused", true)

	var cam := Camera3D.new()
	cam.name = "NightShiftCaptureCamera"
	cam.near = 0.1
	cam.far = 420.0
	city.add_child(cam)
	cam.make_current()

	var is_headless: bool = DisplayServer.get_name() == "headless"

	var metrics_lines: Array[String] = []
	metrics_lines.append("out_dir=%s" % out_rel)
	metrics_lines.append("display_driver=%s" % DisplayServer.get_name())

	var include_facades: bool = OS.get_cmdline_user_args().has("--facades")
	var include_g5: bool = OS.get_cmdline_user_args().has("--g5")
	var angles: Array[Dictionary] = CAM_ANGLES.duplicate()
	if include_facades:
		angles.append_array(FACADE_ANGLES)
	if include_g5:
		angles.append_array(G5_ANGLES)

	for t_cfg: Dictionary in TIMES_OF_DAY:
		var t_id: String = str(t_cfg["id"])
		var hour: float = float(t_cfg["hour"])
		if sky != null and sky.has_method("set_time_of_day"):
			sky.call("set_time_of_day", hour)
		for _w: int in range(5):
			await process_frame

		for ang: Dictionary in angles:
			var a_id: String = str(ang["id"])
			var pos: Vector3 = ang["pos"] as Vector3
			var target: Vector3 = ang["target"] as Vector3
			cam.fov = float(ang["fov"])
			cam.global_position = pos
			cam.look_at(target, Vector3.UP)

			for _f: int in range(4):
				await process_frame

			if not is_headless:
				var img: Image = root.get_viewport().get_texture().get_image()
				if img != null:
					var fname: String = "%s_%s.png" % [a_id, t_id]
					var save_path: String = out_abs.path_join(fname)
					var err: Error = img.save_png(save_path)
					if err == OK:
						print("CAPTURED: ", out_rel.path_join(fname))
					else:
						push_warning("Erro ao salvar %s: %d" % [save_path, err])

		# Medição rápida de desempenho no ângulo 01 (aérea) e 02 (entrada) no fim de tarde
		if t_id == "tarde":
			for bench_idx: int in [0, 1, 4]:
				var ang_b: Dictionary = CAM_ANGLES[bench_idx]
				cam.fov = float(ang_b["fov"])
				cam.global_position = ang_b["pos"] as Vector3
				cam.look_at(ang_b["target"] as Vector3, Vector3.UP)
				for _warm: int in range(6):
					await process_frame
				var t0_usec: int = Time.get_ticks_usec()
				var frames: int = 24
				for _s: int in range(frames):
					await process_frame
				var dt_ms: float = float(Time.get_ticks_usec() - t0_usec) / 1000.0
				var avg_ms: float = dt_ms / float(frames)
				var fps: float = 1000.0 / maxf(avg_ms, 0.001)
				var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
				var objs: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
				var line: String = "bench_%s: fps=%.1f avg_ms=%.2f draw_calls=%d objects=%d primitives=%d" % [
					str(ang_b["id"]), fps, avg_ms, draw_calls, objs, primitives
				]
				metrics_lines.append(line)
				print("METRIC: ", line)

	var report_file: FileAccess = FileAccess.open(out_abs.path_join("metrics.txt"), FileAccess.WRITE)
	if report_file != null:
		report_file.store_string("\n".join(metrics_lines) + "\n")
		report_file.close()

	print("CAPTURE_DONE: ", out_rel)
	quit(0)


func _run_g6_plus_cars_showcase(out_rel: String, out_abs: String) -> void:
	# 1) Estúdio comparativo lado a lado: 4 carros normais (fila de trás) vs 4 versões "+" (fila da frente)
	var stage := Node3D.new()
	stage.name = "G6PlusCarsShowcase"
	root.add_child(stage)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.11, 0.17, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.80, 0.90, 1.0)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)

	var key_l := DirectionalLight3D.new()
	key_l.rotation_degrees = Vector3(-40.0, 32.0, 0.0)
	key_l.light_color = Color(1.0, 0.94, 0.84)
	key_l.light_energy = 1.55
	key_l.shadow_enabled = true
	stage.add_child(key_l)

	var rim_l := DirectionalLight3D.new()
	rim_l.rotation_degrees = Vector3(-22.0, -142.0, 0.0)
	rim_l.light_color = Color(0.86, 0.92, 1.0)
	rim_l.light_energy = 0.95
	stage.add_child(rim_l)

	var floor_mi := MeshInstance3D.new()
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(24.0, 0.2, 14.0)
	floor_mi.mesh = floor_mesh
	floor_mi.position = Vector3(0.0, -0.1, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.13, 0.15, 0.20)
	fmat.roughness = 0.86
	fmat.metallic = 0.05
	floor_mi.material_override = fmat
	stage.add_child(floor_mi)

	var gs: Node = root.get_node_or_null("GameState")
	var catalog: ContentCatalog = gs.get("catalog") as ContentCatalog if gs != null else null
	var pairs: Array[Array] = [
		["car_breeze_c1", "car_breeze_c1_plus"],
		["car_apex_rs", "car_apex_rs_plus"],
		["car_valkyrie_aero", "car_valkyrie_aero_plus"],
		["car_zenith_flux", "car_zenith_flux_plus"],
	]
	for idx: int in range(pairs.size()):
		var cx: float = (float(idx) - 1.5) * 3.85
		for row: int in range(2):
			var cid: String = str(pairs[idx][row])
			var cdata: CarData = catalog.get_car(cid) if catalog != null else null
			if cdata == null:
				continue
			var cz: float = -2.2 if row == 0 else 2.0
			var vis: Node3D = CarMeshFactory.build_car_visual(cdata, false, false)["root"]
			vis.position = Vector3(cx, 0.0, cz)
			vis.rotation.y = 0.45
			stage.add_child(vis)

			var lbl := Label3D.new()
			lbl.text = "%s%s (%s)" % [cdata.display_name, "+" if cdata.is_plus else "", cdata.car_class]
			lbl.position = Vector3(cx, 1.75, cz)
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.font_size = 34
			lbl.pixel_size = 0.0048
			lbl.modulate = Color(1.0, 0.86, 0.32) if cdata.is_plus else Color(0.84, 0.88, 0.94)
			lbl.outline_size = 6
			stage.add_child(lbl)

	var cam := Camera3D.new()
	cam.fov = 44.0
	cam.position = Vector3(0.0, 5.4, 11.2)
	stage.add_child(cam)
	cam.look_at(Vector3(0.0, 0.6, 0.0), Vector3.UP)
	cam.make_current()

	for _f: int in range(6):
		await process_frame
	if DisplayServer.get_name() != "headless":
		var img1: Image = root.get_viewport().get_texture().get_image()
		if img1 != null:
			img1.save_png(out_abs.path_join("01_comparativo_normal_vs_plus.png"))
			print("CAPTURED: ", out_rel.path_join("01_comparativo_normal_vs_plus.png"))

	# Close-up nos 2 carros "+" de destaque (Apex RS+ e Zenith Flux+)
	cam.fov = 38.0
	cam.position = Vector3(1.9, 2.3, 6.2)
	cam.look_at(Vector3(1.9, 0.55, 2.0), Vector3.UP)
	for _f2: int in range(5):
		await process_frame
	if DisplayServer.get_name() != "headless":
		var img2: Image = root.get_viewport().get_texture().get_image()
		if img2 != null:
			img2.save_png(out_abs.path_join("02_closeup_plus_perolado.png"))
			print("CAPTURED: ", out_rel.path_join("02_closeup_plus_perolado.png"))

	stage.queue_free()
	await process_frame

	# 2) Estante da garagem na Cidade V3 com carros "+" exibidos (em memória, sem salvar)
	var profile: PlayerProfile = gs.get("profile") as PlayerProfile if gs != null else null
	if profile != null:
		for plus_id: String in ["car_breeze_c1_plus", "car_apex_rs_plus", "car_valkyrie_aero_plus", "car_zenith_flux_plus"]:
			profile.add_car(plus_id)
	var packed: PackedScene = load(CITY_SCENE_PATH) as PackedScene
	if packed != null:
		var city: Node3D = packed.instantiate() as Node3D
		root.add_child(city)
		for _w: int in range(8):
			await process_frame
		for hide_name: String in ["CityUI", "GPSOverlay"]:
			var n: Node = city.find_child(hide_name, true, false)
			if n is CanvasLayer:
				(n as CanvasLayer).visible = false
		var shelf_cam := Camera3D.new()
		shelf_cam.fov = 52.0
		shelf_cam.position = Vector3(-78.8, 2.65, 69.5)
		city.add_child(shelf_cam)
		shelf_cam.look_at(Vector3(-78.8, 2.55, 72.05), Vector3.UP)
		shelf_cam.make_current()
		for _f3: int in range(6):
			await process_frame
		if DisplayServer.get_name() != "headless":
			var img3: Image = root.get_viewport().get_texture().get_image()
			if img3 != null:
				img3.save_png(out_abs.path_join("03_estante_garagem_plus.png"))
				print("CAPTURED: ", out_rel.path_join("03_estante_garagem_plus.png"))
	print("CAPTURE_DONE: ", out_rel)
