class_name DayNightSkyController
extends Node3D

## Sistema de Céu Vivo e Ciclo Contínuo Dia/Noite para a Cidade V3.
## - Iluminação cozy e relaxante com nuvens 3D cartunescas unificadas em movimento contínuo.
## - Transição suave: Manhã -> Meio-Dia -> Pôr do Sol -> Noite Preta Estrelada com Lua.
## - Acende automaticamente os postes/vitrines e luzes quentes da rua ao anoitecer.

const DAY_DURATION_SECONDS: float = 300.0 # 5 minutos = ciclo completo de 24h

const SKY_SHADER_CODE: String = """
shader_type sky;

uniform vec3 day_top_color : source_color = vec3(0.24, 0.52, 0.86);
uniform vec3 day_horizon_color : source_color = vec3(0.84, 0.90, 0.96);
uniform vec3 sunset_top_color : source_color = vec3(0.20, 0.24, 0.54);
uniform vec3 sunset_horizon_color : source_color = vec3(1.0, 0.56, 0.30);
uniform vec3 night_top_color : source_color = vec3(0.004, 0.007, 0.018);
uniform vec3 night_horizon_color : source_color = vec3(0.018, 0.028, 0.062);
uniform vec3 ground_color : source_color = vec3(0.22, 0.32, 0.19);

uniform float day_factor : hint_range(0.0, 1.0) = 1.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_time = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	float horizon_curve = pow(1.0 - up, 2.15);

	// Gradiente limpo sem segundas nuvens de fundo: pastel suave de dia -> pêssego ao pôr do sol -> preto estrelado à noite
	vec3 top_col = mix(night_top_color, day_top_color, day_factor);
	top_col = mix(top_col, sunset_top_color, sunset_factor * 0.88);

	vec3 hor_col = mix(night_horizon_color, day_horizon_color, day_factor);
	hor_col = mix(hor_col, sunset_horizon_color, sunset_factor);

	vec3 col = mix(top_col, hor_col, horizon_curve);

	if (dir.y >= 0.0) {
		// Sol suave e halo aconchegante (alinhado com LIGHT0_DIRECTION)
		if (LIGHT0_ENABLED) {
			float sun_dot = max(dot(dir, LIGHT0_DIRECTION), 0.0);
			// Disco maior (~5°) com borda macia, coroa quente e halo largo
			float sun_disc = smoothstep(0.9955, 0.9972, sun_dot);
			float sun_corona = pow(sun_dot, 160.0) * 0.9;
			float sun_halo = pow(sun_dot, 9.0) * (0.32 + sunset_factor * 0.5);
			vec3 sun_col = mix(vec3(1.0, 0.95, 0.82), vec3(1.0, 0.62, 0.30), sunset_factor);
			col += sun_col * (sun_halo + sun_corona + sun_disc * 3.2) * (1.0 - night_factor * 0.96);
		}

		// Lua serena e céu bem preto repleto de estrelas cintilantes à noite
		if (night_factor > 0.04 && dir.y > 0.015) {
			vec3 moon_dir = normalize(vec3(0.42, 0.52, -0.74));
			float moon_dot = max(dot(dir, moon_dir), 0.0);
			float moon_disc = smoothstep(0.9985, 0.9993, moon_dot);
			float moon_glow = pow(moon_dot, 42.0) * 0.22;
			col += vec3(0.92, 0.95, 1.0) * (moon_disc * 1.65 + moon_glow) * night_factor;

			if (night_factor > 0.28) {
				// Camada 1: estrelas médias/brilhantes
				vec2 s_grid1 = dir.xz / (dir.y + 0.34) * 86.0;
				float rnd1 = hash21(floor(s_grid1));
				if (rnd1 > 0.976) {
					vec2 local1 = fract(s_grid1) - vec2(0.5);
					float dot1 = smoothstep(0.24, 0.03, length(local1));
					float tw1 = 0.62 + 0.38 * sin(cloud_time * 3.4 + rnd1 * 180.0);
					float vis1 = smoothstep(0.28, 0.72, night_factor) * smoothstep(0.02, 0.18, dir.y);
					vec3 star_tint = mix(vec3(0.86, 0.92, 1.0), vec3(1.0, 0.95, 0.84), fract(rnd1 * 73.1));
					col += star_tint * dot1 * tw1 * 1.75 * vis1;
				}
				// Camada 2: poeira estelar fina
				vec2 s_grid2 = dir.xz / (dir.y + 0.42) * 165.0 + vec2(17.4, 9.2);
				float rnd2 = hash21(floor(s_grid2));
				if (rnd2 > 0.982) {
					vec2 local2 = fract(s_grid2) - vec2(0.5);
					float dot2 = smoothstep(0.20, 0.03, length(local2));
					float tw2 = 0.55 + 0.45 * sin(cloud_time * 4.6 + rnd2 * 240.0);
					float vis2 = smoothstep(0.35, 0.78, night_factor) * smoothstep(0.04, 0.24, dir.y);
					col += vec3(0.90, 0.94, 1.0) * dot2 * tw2 * 1.15 * vis2;
				}
			}
		}
	} else {
		vec3 gcol = mix(ground_color * 0.08, ground_color, day_factor);
		col = mix(hor_col, gcol, clamp(-dir.y * 5.0, 0.0, 1.0));
	}

	// Serra pintada no horizonte (2026-12-03): duas camadas de montanhas, a de trás mais clara (névoa).
	// Inteiros em sin(k * az) mantêm o contorno contínuo na volta completa.
	float az = atan(dir.x, dir.z);
	float far_ridge = 0.055 + 0.030 * sin(3.0 * az + 1.3) + 0.018 * sin(7.0 * az + 0.4)
		+ 0.026 * (1.0 - abs(sin(5.0 * az + 2.1))) + 0.010 * sin(17.0 * az);
	float near_ridge = 0.026 + 0.018 * sin(4.0 * az + 2.7) + 0.014 * (1.0 - abs(sin(9.0 * az + 0.8)))
		+ 0.006 * sin(23.0 * az + 1.1);
	// Sem serra sobre o mar (sul = +Z): ali o horizonte é a linha d'água.
	float sea_dir = smoothstep(0.3, 0.7, dir.z / max(length(dir.xz), 0.0001));
	far_ridge = mix(far_ridge, -1.0, sea_dir);
	near_ridge = mix(near_ridge, -1.0, sea_dir);
	vec3 haze = hor_col;
	vec3 far_col = mix(haze, mix(vec3(0.28, 0.36, 0.52), vec3(0.42, 0.26, 0.40), sunset_factor), 0.42 + night_factor * 0.2);
	vec3 near_col = mix(haze, mix(vec3(0.17, 0.26, 0.30), vec3(0.30, 0.16, 0.26), sunset_factor), 0.66 + night_factor * 0.25);
	far_col = mix(far_col, vec3(0.010, 0.016, 0.036), night_factor * 0.85);
	near_col = mix(near_col, vec3(0.006, 0.010, 0.022), night_factor * 0.9);
	if (dir.y < 0.0 && sea_dir > 0.0) {
		vec3 sea_far = mix(vec3(0.010, 0.020, 0.040), mix(vec3(0.30, 0.52, 0.62), vec3(0.62, 0.42, 0.40), sunset_factor), day_factor);
		col = mix(col, mix(sea_far, hor_col, 0.35), sea_dir);
	}
	if (dir.y < far_ridge && dir.y > -0.25) {
		float shade = smoothstep(far_ridge, far_ridge - 0.05, dir.y);
		col = mix(far_col, far_col * 0.86, shade);
	}
	if (dir.y < near_ridge && dir.y > -0.25) {
		col = near_col;
	}

	if (AT_CUBEMAP_PASS) {
		col *= 0.45;
	}
	COLOR = col;
}
"""

const CLOUD_3D_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

uniform vec3 top_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 bottom_color : source_color = vec3(0.76, 0.87, 0.99);

void fragment() {
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float cel = smoothstep(-0.35, 0.38, world_n.y);
	float mid_step = mix(cel, smoothstep(-0.08, 0.16, world_n.y), 0.45);
	ALBEDO = mix(bottom_color, top_color, mid_step);
}
"""

## Raios de sol em tela (crepusculares): pós-processo de quadro inteiro que lê a profundidade,
## espalha a luz do céu na direção do sol e acende um brilho quente quando o jogador olha para ele.
## O céu fica com profundidade 0 (Z invertido do Forward+); prédios, árvores e nuvens bloqueiam os raios.
const SUN_SHAFTS_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec2 sun_uv = vec2(0.5, 0.5);
uniform float strength = 0.0;
uniform vec3 sun_color : source_color = vec3(1.0, 0.80, 0.55);
uniform float aspect = 1.7777;

const int SAMPLES = 40;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float sky_at(vec2 uv) {
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	return step(texture(depth_tex, uv).r, 0.0000001);
}

void fragment() {
	if (strength <= 0.001) {
		discard;
	}
	vec2 uv = SCREEN_UV;
	vec2 step_uv = (sun_uv - uv) / float(SAMPLES) * 0.92;
	vec2 p = uv;
	float acc = 0.0;
	float w = 1.0;
	for (int i = 0; i < SAMPLES; i++) {
		p += step_uv;
		acc += sky_at(p) * w;
		w *= 0.955;
	}
	acc /= 18.7;

	// Quanto do disco do sol está visível (some atrás de prédios e copas)
	float vis = 0.0;
	for (int k = 0; k < 8; k++) {
		float a = float(k) * 0.7854;
		vis += sky_at(sun_uv + vec2(cos(a) / aspect, sin(a)) * 0.02);
	}
	vis /= 8.0;

	vec2 d = (uv - sun_uv) * vec2(aspect, 1.0);
	float dist = length(d);
	float rays = acc * exp(-dist * 1.35);
	float glare = (exp(-dist * 2.6) * 0.55 + exp(-dist * 8.0) * 0.8) * vis;
	ALBEDO = sun_color * (rays * 0.32 + glare * 0.38) * strength;
}
"""

## Hora do dia em horas decimais (0.0 a 24.0). Começa às 10h30 (céu bem azul e vivo!).
var time_of_day: float = 10.5
var day_index: int = 0
var cycle_paused: bool = false

var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ShaderMaterial
var _night_lights: Array[OmniLight3D] = []
var _night_lamp_mats: Array[StandardMaterial3D] = []
## Materiais de janelas/vitrines que brilham quente à noite e ficam sutis de dia: {"mat", "day", "night"}.
var _night_window_mats: Array[Dictionary] = []
## Nuvens 3D agrupadas em um único MultiMeshInstance3D (1 draw call em vez de ~880).
var _cloud_multimesh: MultiMesh = null
var _cloud_puffs: Array[Dictionary] = []
var _cloud_3d_mat: ShaderMaterial
var _cloud_clock: float = 0.0
var _sun_shafts_mat: ShaderMaterial
## Luzes de clima (cones do palco, postes): {"light", "day", "night"}; a energia acompanha o anoitecer.
var _mood_lights: Array[Dictionary] = []
## Neblinas locais (FogVolume) que deixam os cones de luz visíveis: {"mat", "day", "night"}.
var _mood_fogs: Array[Dictionary] = []
var _day_f: float = 1.0
## Materiais do asfalto que ficam "molhados" à noite: {"mat", "rough"} (rugosidade de dia).
var _wet_mats: Array[Dictionary] = []
var _vignette_mat: ShaderMaterial
## Reflexos de tela no asfalto molhado (custa ~1 ms à noite). Desligado = só brilho especular dos postes.
var wet_road_ssr: bool = false

const VIGNETTE_SHADER_CODE: String = """
shader_type canvas_item;
render_mode unshaded;
uniform float strength = 0.32;
uniform float radius = 0.78;
uniform float softness = 0.55;
uniform vec4 tint : source_color = vec4(0.02, 0.015, 0.03, 1.0);
void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float d = length(uv) * 1.414;
	float v = smoothstep(radius - softness, radius + softness * 0.35, d);
	COLOR = vec4(tint.rgb, v * strength);
}
"""


func _ready() -> void:
	_build_sky_and_sun()
	_build_3d_cartoon_clouds()
	_build_sun_shafts()
	_build_vignette()
	_apply_time_of_day()


func _process(delta: float) -> void:
	_cloud_clock += delta
	if _cloud_multimesh != null and not _cloud_puffs.is_empty():
		for i: int in range(_cloud_puffs.size()):
			var pf: Dictionary = _cloud_puffs[i]
			var cx: float = float(pf["cx"]) + float(pf["speed"]) * delta
			if cx > 290.0:
				cx = -290.0
			pf["cx"] = cx
			var basis: Basis = pf["basis"] as Basis
			var origin: Vector3 = pf["offset"] as Vector3 + Vector3(cx, float(pf["cy"]), float(pf["cz"]))
			_cloud_multimesh.set_instance_transform(i, Transform3D(basis, origin))
	if not cycle_paused:
		var next_time: float = time_of_day + (24.0 / DAY_DURATION_SECONDS) * delta
		if next_time >= 24.0:
			day_index += int(floor(next_time / 24.0))
		time_of_day = fposmod(next_time, 24.0)
	_apply_time_of_day()
	_update_sun_shafts()


func set_time_of_day(hour_decimal: float) -> void:
	time_of_day = fposmod(hour_decimal, 24.0)
	_apply_time_of_day()


func get_clock_hhmm() -> String:
	var h: int = int(floor(time_of_day)) % 24
	var m: int = int(floor((time_of_day - floor(time_of_day)) * 60.0)) % 60
	return "%02d:%02d" % [h, m]


func get_game_date_parts() -> Dictionary:
	const WEEKDAYS: Array[String] = ["SÁB", "DOM", "SEG", "TER", "QUA", "QUI", "SEX"]
	const MONTHS: Array[String] = ["NOV", "DEZ", "JAN", "FEV"]
	var total_day: int = 28 + day_index
	var month_idx: int = 0
	var day_num: int = total_day
	if day_num > 30:
		day_num -= 30
		month_idx = 1 + int((day_num - 1) / 31)
		day_num = ((day_num - 1) % 31) + 1
	return {
		"weekday": WEEKDAYS[day_index % WEEKDAYS.size()],
		"day": "%02d" % day_num,
		"month": MONTHS[month_idx % MONTHS.size()],
	}


func advance_phase() -> String:
	# Pula suavemente entre os 4 períodos marcantes para teste rápido com [N]
	if time_of_day >= 7.0 and time_of_day < 15.5:
		time_of_day = 17.65 # Pôr do sol dourado
	elif time_of_day >= 15.5 and time_of_day < 19.5:
		time_of_day = 22.0 # Noite estrelada com postes acesos
	elif time_of_day >= 19.5 or time_of_day < 5.0:
		time_of_day = 7.5 # Manhã fresca
	else:
		time_of_day = 11.5 # Meio-dia azul vibrante
	_apply_time_of_day()
	return get_formatted_clock()


func get_formatted_clock() -> String:
	var h: int = int(floor(time_of_day)) % 24
	var m: int = int(floor((time_of_day - floor(time_of_day)) * 60.0)) % 60
	var period: String = "Dia"
	if time_of_day >= 5.5 and time_of_day < 8.5:
		period = "Manhã"
	elif time_of_day >= 16.5 and time_of_day < 19.2:
		period = "Pôr do Sol"
	elif time_of_day >= 19.2 or time_of_day < 5.5:
		period = "Noite"
	return "%02d:%02d (%s)" % [h, m, period]


func register_night_street_lights(positions: Array[Vector3]) -> void:
	var holder := Node3D.new()
	holder.name = "NightStreetLightPools"
	add_child(holder)
	for i: int in range(positions.size()):
		var l := OmniLight3D.new()
		l.name = "StreetPool_%d" % i
		l.position = positions[i]
		l.light_color = Color(1.0, 0.82, 0.54, 1.0)
		l.light_energy = 0.0
		l.omni_range = 17.5
		l.shadow_enabled = false
		holder.add_child(l)
		_night_lights.append(l)
	_apply_time_of_day()


func register_mood_light(light: Light3D, day_energy: float, night_energy: float) -> void:
	if light == null:
		return
	_mood_lights.append({"light": light, "day": day_energy, "night": night_energy})
	_apply_time_of_day()


func register_mood_fog(mat: FogMaterial, day_density: float, night_density: float) -> void:
	if mat == null:
		return
	_mood_fogs.append({"mat": mat, "day": day_density, "night": night_density})
	_apply_time_of_day()


## Asfalto: à noite a rugosidade cai e o SSR reflete postes e vitrines (efeito de rua molhada).
func register_wet_road_material(mat: StandardMaterial3D) -> void:
	if mat == null:
		return
	for item: Dictionary in _wet_mats:
		if item["mat"] == mat:
			return
	_wet_mats.append({"mat": mat, "rough": mat.roughness})
	_apply_time_of_day()


func _build_vignette() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var layer := CanvasLayer.new()
	layer.name = "CozyVignette"
	layer.layer = -1  # acima do 3D, abaixo do HUD
	add_child(layer)
	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER_CODE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = shader
	rect.material = _vignette_mat
	layer.add_child(rect)


func register_night_emissive_material(mat: StandardMaterial3D) -> void:
	if mat != null and not _night_lamp_mats.has(mat):
		_night_lamp_mats.append(mat)


func register_night_window_material(mat: StandardMaterial3D, day_energy: float = 0.08, night_energy: float = 2.2) -> void:
	if mat == null:
		return
	for item: Dictionary in _night_window_mats:
		if item["mat"] == mat:
			return
	_night_window_mats.append({"mat": mat, "day": day_energy, "night": night_energy})
	_apply_time_of_day()


func _build_sky_and_sun() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "DynamicSunLight"
	_sun.shadow_enabled = true
	# 2 splits com blend suave: corta quase pela metade as draw calls de sombra mantendo sombras limpas e macias.
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_blend_splits = true
	_sun.shadow_blur = 1.7
	_sun.shadow_bias = 0.045
	_sun.shadow_normal_bias = 1.15
	_sun.directional_shadow_max_distance = 102.0
	_sun.directional_shadow_split_1 = 0.24
	_sun.directional_shadow_fade_start = 0.84
	add_child(_sun)

	var sky := Sky.new()
	if DisplayServer.get_name() != "headless":
		var shader := Shader.new()
		shader.code = SKY_SHADER_CODE
		_sky_mat = ShaderMaterial.new()
		_sky_mat.shader = shader
		sky.sky_material = _sky_mat
		sky.process_mode = Sky.PROCESS_MODE_REALTIME
	else:
		sky.sky_material = ProceduralSkyMaterial.new()

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.84, 0.77, 0.67, 1.0)
	_env.ambient_light_energy = 0.44
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.96
	# SSAO calibrado (G4): sombras de contato macias sob bancos, vasos, árvores e meios-fios sem escurecer demais.
	_env.ssao_enabled = true
	_env.ssao_radius = 1.35
	_env.ssao_intensity = 2.1
	_env.ssao_power = 1.7
	_env.ssao_detail = 0.48
	_env.ssao_horizon = 0.06
	_env.ssao_sharpness = 0.94
	_env.ssao_light_affect = 0.32
	_env.ssil_enabled = false
	_env.glow_enabled = true
	_env.glow_intensity = 0.48
	_env.glow_bloom = 0.15
	_env.glow_hdr_threshold = 0.90
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.02
	_env.adjustment_contrast = 1.1
	_env.adjustment_saturation = 1.22
	# Névoa de distância (modo profundidade): perto fica limpo, o fundo da cidade some aos poucos na cor do céu.
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_sky_affect = 0.0
	_env.fog_density = 0.55
	_env.fog_depth_begin = 42.0
	_env.fog_depth_end = 300.0
	_env.fog_depth_curve = 1.7
	_env.fog_aerial_perspective = 0.18
	# Reflexos de tela (SSR) baratos: só ligam à noite, quando o asfalto fica molhado.
	_env.ssr_enabled = false
	_env.ssr_max_steps = 24
	_env.ssr_fade_in = 0.2
	_env.ssr_fade_out = 2.4
	_env.ssr_depth_tolerance = 0.35
	# Filtro de cor quente (LUT 1D): meios-tons acolhedores, altas luzes douradas, sombras limpas e ricas.
	var grade := Gradient.new()
	grade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grade.colors = PackedColorArray([Color(0.022, 0.016, 0.024), Color(0.535, 0.488, 0.432), Color(1.0, 0.96, 0.875)])
	var lut := GradientTexture1D.new()
	lut.gradient = grade
	lut.width = 256
	_env.adjustment_color_correction = lut
	# Neblina volumétrica sutil: valoriza feixes de sol e cones de luz sem lavar o horizonte.
	_env.volumetric_fog_enabled = true
	_env.volumetric_fog_density = 0.0020
	_env.volumetric_fog_albedo = Color(1.0, 0.91, 0.78, 1.0)
	_env.volumetric_fog_anisotropy = 0.58
	_env.volumetric_fog_length = 78.0
	_env.volumetric_fog_detail_spread = 1.7
	_env.volumetric_fog_ambient_inject = 0.0
	_env.volumetric_fog_sky_affect = 0.0
	_sun.light_volumetric_fog_energy = 1.0

	_world_env = WorldEnvironment.new()
	_world_env.name = "DynamicWorldEnvironment"
	_world_env.environment = _env
	add_child(_world_env)


func _build_3d_cartoon_clouds() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var sh := Shader.new()
	sh.code = CLOUD_3D_SHADER_CODE
	_cloud_3d_mat = ShaderMaterial.new()
	_cloud_3d_mat.shader = sh

	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 1.65
	puff_mesh.radial_segments = 14
	puff_mesh.rings = 7
	puff_mesh.material = _cloud_3d_mat

	_cloud_puffs.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4042
	for _c_idx: int in range(110):
		var cx: float = rng.randf_range(-285.0, 285.0)
		var cz: float = rng.randf_range(-280.0, 280.0)
		var cy: float = rng.randf_range(34.0, 72.0)
		var yaw: float = rng.randf_range(-0.55, 0.55)
		var rot_y := Basis(Vector3.UP, yaw)
		var puff_count: int = rng.randi_range(5, 11)
		var spread: float = rng.randf_range(7.5, 18.5)
		var cluster_scale: float = rng.randf_range(0.75, 1.32)
		var speed: float = rng.randf_range(0.8, 1.9)
		for p_i: int in range(puff_count):
			var t_idx: float = float(p_i) / float(puff_count - 1)
			var px: float = ((t_idx - 0.5) * spread * 1.45 + rng.randf_range(-1.8, 1.8)) * cluster_scale
			var pz: float = rng.randf_range(-spread * 0.36, spread * 0.36) * cluster_scale
			var py: float = ((1.0 - absf(t_idx - 0.5) * 1.65) * 2.8 + rng.randf_range(-0.5, 1.0)) * cluster_scale
			var r_scale: float = rng.randf_range(3.9, 7.8) * (1.18 if (p_i >= 2 and p_i <= puff_count - 3) else 0.80) * cluster_scale
			var local_offset: Vector3 = rot_y * Vector3(px, py, pz)
			var basis: Basis = rot_y.scaled(Vector3(r_scale * 1.18, r_scale * 0.92, r_scale))
			_cloud_puffs.append({
				"cx": cx,
				"cy": cy,
				"cz": cz,
				"speed": speed,
				"offset": local_offset,
				"basis": basis,
			})

	_cloud_multimesh = MultiMesh.new()
	_cloud_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_cloud_multimesh.mesh = puff_mesh
	_cloud_multimesh.instance_count = _cloud_puffs.size()
	for i: int in range(_cloud_puffs.size()):
		var pf: Dictionary = _cloud_puffs[i]
		var origin: Vector3 = (pf["offset"] as Vector3) + Vector3(float(pf["cx"]), float(pf["cy"]), float(pf["cz"]))
		_cloud_multimesh.set_instance_transform(i, Transform3D(pf["basis"] as Basis, origin))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "LowCartoonClouds3D"
	mmi.multimesh = _cloud_multimesh
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 64.0
	add_child(mmi)


func _apply_time_of_day() -> void:
	if _sun == null or _env == null:
		return

	# Ângulo do sol: 6h nasce (0 rad), 12h pino (PI/2), 18h se põe (PI), 0h meia-noite (-PI/2)
	var sun_angle_rad: float = ((time_of_day - 6.0) / 24.0) * TAU
	var sun_height: float = sin(sun_angle_rad) # -1 (meia-noite) .. +1 (meio-dia)

	var day_f: float = smoothstep(-0.12, 0.25, sun_height)
	var night_f: float = 1.0 - smoothstep(-0.18, 0.14, sun_height)
	var sunset_f: float = clampf(1.0 - absf(sun_height - 0.06) / 0.26, 0.0, 1.0)

	# Rotaciona o DirectionalLight3D no céu (estilo cozy: manhã fresca, fim de tarde dourado quente, noite serena)
	if sun_height >= -0.05:
		var pitch_deg: float = -clampf(rad_to_deg(asin(clampf(sun_height, 0.04, 1.0))) * 0.72, 7.5, 58.0)
		var yaw_deg: float = lerpf(158.0, 304.0, clampf((time_of_day - 6.0) / 12.0, 0.0, 1.0))
		_sun.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
		var day_col := Color(1.0, 0.90, 0.74, 1.0)
		var sunset_col := Color(1.0, 0.64, 0.34, 1.0)
		_sun.light_color = day_col.lerp(sunset_col, sunset_f * 0.90)
		_sun.light_energy = lerpf(0.32, 1.22, day_f) * (1.0 + sunset_f * 0.06)
	else:
		# Luar suave azulado para dar silhueta limpa às árvores e prédios sem lavar o céu noturno
		_sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
		_sun.light_color = Color(0.56, 0.68, 0.95, 1.0)
		_sun.light_energy = 0.25

	# Ambiente + Neblina + Glow calibrados: preserva a noite (day_f=0) intacta e evita estouro de piso/copas de dia.
	var amb_day := Color(0.82, 0.76, 0.68, 1.0)
	var amb_sunset := Color(0.74, 0.48, 0.38, 1.0)
	var amb_night := Color(0.11, 0.14, 0.25, 1.0)
	_env.ambient_light_color = amb_night.lerp(amb_day, day_f).lerp(amb_sunset, sunset_f * 0.78)
	# Fosco candy (2026-12-03): menos luz de preenchimento e exposição mais baixa = sombras com peso.
	_env.ambient_light_energy = lerpf(0.21, 0.23, day_f) * (1.0 - sunset_f * 0.06)
	_env.tonemap_exposure = lerpf(0.82, 0.64, day_f)
	_env.adjustment_brightness = lerpf(1.02, 0.98, day_f)
	_env.glow_hdr_threshold = lerpf(0.90, 1.38, day_f)
	_env.glow_bloom = lerpf(0.15, 0.04, day_f)
	_env.glow_intensity = lerpf(0.48, 0.24, day_f)
	_env.fog_density = lerpf(0.58, 0.36, day_f) + sunset_f * 0.08
	_env.fog_depth_begin = lerpf(55.0, 70.0, day_f)
	var fog_day := Color(0.88, 0.86, 0.80, 1.0)
	var fog_sunset := Color(0.95, 0.60, 0.36, 1.0)
	var fog_night := Color(0.016, 0.024, 0.052, 1.0)
	_env.fog_light_color = fog_night.lerp(fog_day, sqrt(day_f)).lerp(fog_sunset, sunset_f * 0.82)
	# Neblina volumétrica leve de dia, dourada sutil no fim de tarde, e macia à noite nos postes
	_env.volumetric_fog_density = lerpf(0.0024, 0.0014, day_f) + sunset_f * 0.0020
	_sun.light_volumetric_fog_energy = lerpf(0.18, 0.95, day_f) + sunset_f * 0.45
	_env.volumetric_fog_albedo = Color(1.0, 0.92, 0.80, 1.0).lerp(Color(1.0, 0.70, 0.46, 1.0), sunset_f)
	_day_f = day_f

	# Atualiza uniforms do shader do céu + nuvens em movimento
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("day_factor", day_f)
		_sky_mat.set_shader_parameter("sunset_factor", sunset_f)
		_sky_mat.set_shader_parameter("night_factor", night_f)
		_sky_mat.set_shader_parameter("cloud_time", _cloud_clock)

	# Acende suavemente os postes de rua, vitrines e materiais emissivos ao entardecer/anoitecer
	var street_strength: float = smoothstep(0.14, 0.62, night_f + sunset_f * 0.42)
	for l: OmniLight3D in _night_lights:
		if is_instance_valid(l):
			l.light_energy = street_strength * 3.1
			l.visible = street_strength > 0.02

	for ml: Dictionary in _mood_lights:
		var lt: Light3D = ml["light"] as Light3D
		if is_instance_valid(lt):
			lt.light_energy = lerpf(float(ml["day"]), float(ml["night"]), street_strength)
			lt.visible = lt.light_energy > 0.02

	for mf: Dictionary in _mood_fogs:
		var fm: FogMaterial = mf["mat"] as FogMaterial
		if fm != null:
			fm.density = lerpf(float(mf["day"]), float(mf["night"]), street_strength)

	var wet_f: float = smoothstep(0.62, 0.96, street_strength)
	_env.ssr_enabled = wet_road_ssr and wet_f > 0.05 and not _wet_mats.is_empty()
	for wt: Dictionary in _wet_mats:
		var wmt: StandardMaterial3D = wt["mat"] as StandardMaterial3D
		if is_instance_valid(wmt):
			# Asfalto só levemente úmido à noite (pedido do criador: bem leve, sem espelho).
			wmt.roughness = lerpf(float(wt["rough"]), 0.66, wet_f)
			wmt.metallic_specular = lerpf(0.4, 0.5, wet_f)

	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("strength", lerpf(0.34, 0.22, day_f))

	for m: StandardMaterial3D in _night_lamp_mats:
		if is_instance_valid(m):
			m.emission_energy_multiplier = lerpf(0.32, 3.6, street_strength)

	for wm: Dictionary in _night_window_mats:
		var wmat: StandardMaterial3D = wm["mat"] as StandardMaterial3D
		if is_instance_valid(wmat):
			wmat.emission_energy_multiplier = lerpf(float(wm["day"]), float(wm["night"]), street_strength)

	if _cloud_3d_mat != null:
		var top_day := Color(1.0, 0.985, 0.955, 1.0)
		var bot_day := Color(0.80, 0.87, 0.96, 1.0)
		var top_sunset := Color(1.0, 0.86, 0.68, 1.0)
		var bot_sunset := Color(0.76, 0.50, 0.64, 1.0)
		var top_night := Color(0.11, 0.14, 0.25, 1.0)
		var bot_night := Color(0.035, 0.045, 0.095, 1.0)
		var top_col3d: Color = top_night.lerp(top_day, day_f).lerp(top_sunset, sunset_f * 0.9)
		var bot_col3d: Color = bot_night.lerp(bot_day, day_f).lerp(bot_sunset, sunset_f * 0.9)
		_cloud_3d_mat.set_shader_parameter("top_color", top_col3d)
		_cloud_3d_mat.set_shader_parameter("bottom_color", bot_col3d)


func _build_sun_shafts() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var shader := Shader.new()
	shader.code = SUN_SHAFTS_SHADER_CODE
	_sun_shafts_mat = ShaderMaterial.new()
	_sun_shafts_mat.shader = shader
	_sun_shafts_mat.render_priority = 100
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var mi := MeshInstance3D.new()
	mi.name = "SunShaftsPost"
	mi.mesh = quad
	mi.material_override = _sun_shafts_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	mi.custom_aabb = AABB(Vector3(-100000.0, -100000.0, -100000.0), Vector3(200000.0, 200000.0, 200000.0))
	add_child(mi)


func _update_sun_shafts() -> void:
	if _sun_shafts_mat == null or _sun == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		_sun_shafts_mat.set_shader_parameter("strength", 0.0)
		return
	var to_sun: Vector3 = _sun.global_transform.basis.z.normalized()
	var sun_point: Vector3 = cam.global_position + to_sun * 500.0
	if to_sun.y < 0.0 or cam.is_position_behind(sun_point):
		_sun_shafts_mat.set_shader_parameter("strength", 0.0)
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var suv: Vector2 = cam.unproject_position(sun_point) / vp_size
	var facing: float = (-cam.global_transform.basis.z).dot(to_sun)
	var strength: float = smoothstep(0.25, 0.85, facing) * smoothstep(0.0, 0.08, to_sun.y) * clampf(_day_f, 0.0, 1.0)
	_sun_shafts_mat.set_shader_parameter("sun_uv", suv)
	_sun_shafts_mat.set_shader_parameter("strength", strength)
	_sun_shafts_mat.set_shader_parameter("aspect", vp_size.x / maxf(vp_size.y, 1.0))
	_sun_shafts_mat.set_shader_parameter("sun_color", _sun.light_color)

