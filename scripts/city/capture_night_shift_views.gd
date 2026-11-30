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
