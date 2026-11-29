class_name DayNightSkyController
extends Node3D

## Sistema de Céu Vivo e Ciclo Contínuo Dia/Noite para a Cidade V3.
## - Céu azul vibrante com nuvens brancas estilizadas em movimento contínuo (Sky Shader FBM).
## - Transição suave: Manhã -> Meio-Dia -> Pôr do Sol -> Noite Estrelada com Lua.
## - Acende automaticamente os postes/vitrines e luzes quentes da rua ao anoitecer.

const DAY_DURATION_SECONDS: float = 300.0 # 5 minutos = ciclo completo de 24h

const SKY_SHADER_CODE: String = """
shader_type sky;

uniform vec3 day_top_color : source_color = vec3(0.15, 0.39, 0.77);
uniform vec3 day_horizon_color : source_color = vec3(0.47, 0.68, 0.87);
uniform vec3 sunset_top_color : source_color = vec3(0.16, 0.22, 0.58);
uniform vec3 sunset_horizon_color : source_color = vec3(1.0, 0.44, 0.16);
uniform vec3 night_top_color : source_color = vec3(0.012, 0.024, 0.085);
uniform vec3 night_horizon_color : source_color = vec3(0.05, 0.095, 0.22);
uniform vec3 ground_color : source_color = vec3(0.2, 0.36, 0.18);

uniform float day_factor : hint_range(0.0, 1.0) = 1.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_time = 0.0;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.47;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += amp * noise2d(p);
		p = rot * p * 2.02 + vec2(11.3, 7.1);
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	float horizon_curve = pow(1.0 - up, 2.0);

	// Gradiente base: azul bem vivo de dia -> dourado/laranja no pôr do sol -> índigo à noite
	vec3 top_col = mix(night_top_color, day_top_color, day_factor);
	top_col = mix(top_col, sunset_top_color, sunset_factor * 0.85);

	vec3 hor_col = mix(night_horizon_color, day_horizon_color, day_factor);
	hor_col = mix(hor_col, sunset_horizon_color, sunset_factor);

	vec3 col = mix(top_col, hor_col, horizon_curve);

	// Sol e brilho solar (alinhado com LIGHT0_DIRECTION)
	if (LIGHT0_ENABLED) {
		float sun_dot = max(dot(dir, LIGHT0_DIRECTION), 0.0);
		float sun_disc = smoothstep(0.9982, 0.9994, sun_dot);
		float sun_halo = pow(sun_dot, 16.0) * (0.28 + sunset_factor * 0.55);
		vec3 sun_col = mix(vec3(1.0, 0.97, 0.85), vec3(1.0, 0.54, 0.2), sunset_factor);
		col += sun_col * (sun_halo + sun_disc * 2.2) * (1.0 - night_factor * 0.95);
	}

	// Lua e estrelas cintilantes à noite
	if (night_factor > 0.05 && dir.y > 0.02) {
		vec3 moon_dir = normalize(vec3(0.42, 0.52, -0.74));
		float moon_dot = max(dot(dir, moon_dir), 0.0);
		float moon_disc = smoothstep(0.9985, 0.9993, moon_dot);
		float moon_glow = pow(moon_dot, 36.0) * 0.32;
		col += vec3(0.88, 0.94, 1.0) * (moon_disc * 1.8 + moon_glow) * night_factor;

		vec2 s_grid = dir.xz / (dir.y + 0.32) * 90.0;
		vec2 star_cell = floor(s_grid);
		vec2 star_local = fract(s_grid) - vec2(0.5);
		float star_rnd = hash21(star_cell);
		if (star_rnd > 0.985 && night_factor > 0.35) {
			float dot_shape = smoothstep(0.22, 0.04, length(star_local));
			float twinkle = 0.65 + 0.35 * sin(cloud_time * 3.8 + star_rnd * 140.0);
			float star_vis = smoothstep(0.35, 0.78, night_factor) * smoothstep(0.06, 0.28, dir.y);
			col += vec3(0.95, 0.98, 1.0) * dot_shape * twinkle * 1.6 * star_vis;
		}
	}

	// Nuvens cartunescas pesadas, volumosas e bem baixas no horizonte
	if (dir.y > 0.002) {
		vec2 cloud_uv = dir.xz / (dir.y + 0.11);
		vec2 drift_a = vec2(cloud_time * 0.018, cloud_time * 0.006);
		vec2 drift_b = vec2(cloud_time * 0.030, -cloud_time * 0.005);

		float n1 = fbm(cloud_uv * 0.92 + drift_a);
		float n2 = fbm(cloud_uv * 1.95 - drift_b);
		float n3 = fbm(cloud_uv * 3.4 + drift_a * 1.4);
		float cloud_val = n1 * 0.54 + n2 * 0.32 + n3 * 0.14;

		// Camada extra baixa na linha do horizonte para enquadrar os prédios
		float low_band = smoothstep(0.24, 0.02, dir.y) * 0.09;
		float thresh = (1.0 - cloud_coverage) - low_band;
		// Borda cartunesca marcada (sem ficar borrada demais)
		float cloud_mask = smoothstep(thresh + 0.015, thresh + 0.044, cloud_val);
		float horizon_fade = smoothstep(0.002, 0.042, dir.y);
		cloud_mask *= horizon_fade;

		// Topo branco cremoso + barriga azulada/violeta bem estilizada
		float rim_highlight = smoothstep(thresh + 0.04, thresh + 0.14, n1 * 0.68 + dir.y * 0.34);
		vec3 day_cloud_lit = vec3(1.0, 1.0, 1.0);
		vec3 day_cloud_shade = vec3(0.68, 0.83, 0.99);
		vec3 sunset_cloud_lit = vec3(1.0, 0.86, 0.56);
		vec3 sunset_cloud_shade = vec3(0.68, 0.38, 0.56);
		vec3 night_cloud = vec3(0.09, 0.14, 0.28);

		vec3 c_lit = mix(night_cloud * 1.38, day_cloud_lit, day_factor);
		c_lit = mix(c_lit, sunset_cloud_lit, sunset_factor);
		vec3 c_shade = mix(night_cloud * 0.84, day_cloud_shade, day_factor);
		c_shade = mix(c_shade, sunset_cloud_shade, sunset_factor);

		vec3 cloud_col = mix(c_shade, c_lit, rim_highlight);
		col = mix(col, cloud_col, cloud_mask * 0.98);
	} else {
		vec3 gcol = mix(ground_color * 0.2, ground_color, day_factor);
		col = mix(hor_col, gcol, clamp(-dir.y * 5.0, 0.0, 1.0));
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
var _cloud_clusters: Array[Dictionary] = []
var _cloud_3d_mat: ShaderMaterial
var _cloud_clock: float = 0.0


func _ready() -> void:
	_build_sky_and_sun()
	_build_3d_cartoon_clouds()
	_apply_time_of_day()


func _process(delta: float) -> void:
	_cloud_clock += delta
	for cl: Dictionary in _cloud_clusters:
		var node: Node3D = cl["node"] as Node3D
		if is_instance_valid(node):
			node.position.x += float(cl["speed"]) * delta
			if node.position.x > 210.0:
				node.position.x = -210.0
	if not cycle_paused:
		var next_time: float = time_of_day + (24.0 / DAY_DURATION_SECONDS) * delta
		if next_time >= 24.0:
			day_index += int(floor(next_time / 24.0))
		time_of_day = fposmod(next_time, 24.0)
	_apply_time_of_day()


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


func register_night_emissive_material(mat: StandardMaterial3D) -> void:
	if mat != null and not _night_lamp_mats.has(mat):
		_night_lamp_mats.append(mat)


func _build_sky_and_sun() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "DynamicSunLight"
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.4
	_sun.shadow_bias = 0.065
	_sun.directional_shadow_max_distance = 105.0
	_sun.directional_shadow_split_1 = 0.07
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
	_env.ambient_light_color = Color(0.58, 0.66, 0.78, 1.0)
	_env.ambient_light_energy = 0.52
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.88
	_env.ssao_enabled = true
	_env.ssao_radius = 0.82
	_env.ssao_intensity = 1.68
	_env.ssao_light_affect = 0.15
	_env.ssil_enabled = false
	_env.glow_enabled = true
	_env.glow_intensity = 0.34
	_env.glow_bloom = 0.06
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.0
	_env.adjustment_contrast = 1.06
	_env.adjustment_saturation = 1.05
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.0
	_env.fog_density = 0.0008

	_world_env = WorldEnvironment.new()
	_world_env.name = "DynamicWorldEnvironment"
	_world_env.environment = _env
	add_child(_world_env)


func _build_3d_cartoon_clouds() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cloud_root := Node3D.new()
	cloud_root.name = "LowCartoonClouds3D"
	add_child(cloud_root)

	var sh := Shader.new()
	sh.code = CLOUD_3D_SHADER_CODE
	_cloud_3d_mat = ShaderMaterial.new()
	_cloud_3d_mat.shader = sh

	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 1.65
	puff_mesh.radial_segments = 16
	puff_mesh.rings = 8

	var rng := RandomNumberGenerator.new()
	rng.seed = 4042
	for c_idx: int in range(34):
		var cluster := Node3D.new()
		cluster.name = "CartoonCloud_%02d" % c_idx
		# Nuvens cartunescas fofas, pesadas e baixas pairando sobre os quarteirões
		var cx: float = rng.randf_range(-195.0, 195.0)
		var cz: float = rng.randf_range(-185.0, 185.0)
		var cy: float = rng.randf_range(29.0, 48.0)
		cluster.position = Vector3(cx, cy, cz)
		cluster.rotation.y = rng.randf_range(-0.45, 0.45)
		cloud_root.add_child(cluster)

		var puff_count: int = rng.randi_range(6, 10)
		var spread: float = rng.randf_range(9.0, 16.0)
		for p_i: int in range(puff_count):
			var puff := MeshInstance3D.new()
			puff.mesh = puff_mesh
			puff.material_override = _cloud_3d_mat
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var t_idx: float = float(p_i) / float(puff_count - 1)
			var px: float = (t_idx - 0.5) * spread * 1.45 + rng.randf_range(-1.8, 1.8)
			var pz: float = rng.randf_range(-spread * 0.36, spread * 0.36)
			var py: float = (1.0 - absf(t_idx - 0.5) * 1.65) * 2.8 + rng.randf_range(-0.5, 1.0)
			var r_scale: float = rng.randf_range(4.8, 8.2) * (1.18 if (p_i >= 2 and p_i <= puff_count - 3) else 0.82)
			puff.position = Vector3(px, py, pz)
			puff.scale = Vector3(r_scale * 1.18, r_scale * 0.94, r_scale)
			cluster.add_child(puff)

		_cloud_clusters.append({
			"node": cluster,
			"speed": rng.randf_range(1.1, 2.3),
		})


func _apply_time_of_day() -> void:
	if _sun == null or _env == null:
		return

	# Ângulo do sol: 6h nasce (0 rad), 12h pino (PI/2), 18h se põe (PI), 0h meia-noite (-PI/2)
	var sun_angle_rad: float = ((time_of_day - 6.0) / 24.0) * TAU
	var sun_height: float = sin(sun_angle_rad) # -1 (meia-noite) .. +1 (meio-dia)

	var day_f: float = smoothstep(-0.12, 0.25, sun_height)
	var night_f: float = 1.0 - smoothstep(-0.18, 0.14, sun_height)
	var sunset_f: float = clampf(1.0 - absf(sun_height - 0.06) / 0.26, 0.0, 1.0)

	# Rotaciona o DirectionalLight3D no céu (à noite age como luz suave da lua!)
	if sun_height >= -0.05:
		var pitch_deg: float = -clampf(rad_to_deg(asin(clampf(sun_height, 0.04, 1.0))) * 0.75, 6.0, 65.0)
		var yaw_deg: float = lerpf(158.0, 304.0, clampf((time_of_day - 6.0) / 12.0, 0.0, 1.0))
		_sun.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
		var day_col := Color(1.0, 0.95, 0.86, 1.0)
		var sunset_col := Color(1.0, 0.62, 0.32, 1.0)
		_sun.light_color = day_col.lerp(sunset_col, sunset_f * 0.85)
		_sun.light_energy = lerpf(0.32, 1.26, day_f) * (1.0 - sunset_f * 0.16)
	else:
		# Luz suave prateada/azulada da lua para nunca ficar breu total
		_sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
		_sun.light_color = Color(0.54, 0.68, 0.96, 1.0)
		_sun.light_energy = 0.28

	# Ambiente + Neblina acompanham o horário (sem estourar o branco do chão!)
	var amb_day := Color(0.66, 0.72, 0.82, 1.0)
	var amb_sunset := Color(0.76, 0.5, 0.36, 1.0)
	var amb_night := Color(0.16, 0.22, 0.38, 1.0)
	_env.ambient_light_color = amb_night.lerp(amb_day, day_f).lerp(amb_sunset, sunset_f * 0.8)
	_env.ambient_light_energy = lerpf(0.42, 0.44, day_f)
	_env.tonemap_exposure = lerpf(0.86, 0.88, day_f)
	var fog_day := Color(0.42, 0.72, 0.98, 1.0)
	var fog_sunset := Color(0.95, 0.58, 0.36, 1.0)
	var fog_night := Color(0.05, 0.09, 0.2, 1.0)
	_env.fog_light_color = fog_night.lerp(fog_day, day_f).lerp(fog_sunset, sunset_f * 0.75)

	# Atualiza uniforms do shader do céu + nuvens em movimento
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("day_factor", day_f)
		_sky_mat.set_shader_parameter("sunset_factor", sunset_f)
		_sky_mat.set_shader_parameter("night_factor", night_f)
		_sky_mat.set_shader_parameter("cloud_time", _cloud_clock)

	# Acende suavemente os postes de rua e materiais emissivos ao anoitecer
	var street_strength: float = smoothstep(0.18, 0.65, night_f + sunset_f * 0.35)
	for l: OmniLight3D in _night_lights:
		if is_instance_valid(l):
			l.light_energy = street_strength * 2.6
			l.visible = street_strength > 0.02

	for m: StandardMaterial3D in _night_lamp_mats:
		if is_instance_valid(m):
			m.emission_energy_multiplier = lerpf(0.35, 3.2, street_strength)

	if _cloud_3d_mat != null:
		var top_day := Color(1.0, 1.0, 1.0, 1.0)
		var bot_day := Color(0.75, 0.88, 1.0, 1.0)
		var top_sunset := Color(1.0, 0.88, 0.62, 1.0)
		var bot_sunset := Color(0.70, 0.42, 0.60, 1.0)
		var top_night := Color(0.28, 0.36, 0.60, 1.0)
		var bot_night := Color(0.14, 0.19, 0.36, 1.0)
		var top_col3d: Color = top_night.lerp(top_day, day_f).lerp(top_sunset, sunset_f * 0.9)
		var bot_col3d: Color = bot_night.lerp(bot_day, day_f).lerp(bot_sunset, sunset_f * 0.9)
		_cloud_3d_mat.set_shader_parameter("top_color", top_col3d)
		_cloud_3d_mat.set_shader_parameter("bottom_color", bot_col3d)
