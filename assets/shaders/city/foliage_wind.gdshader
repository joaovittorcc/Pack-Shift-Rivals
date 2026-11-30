shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo_color : source_color = vec4(0.12, 0.28, 0.06, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.86;
uniform float specular_amt : hint_range(0.0, 1.0) = 0.22;
uniform vec3 backlight_color : source_color = vec3(0.20, 0.28, 0.08);
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.26;

uniform float sway_strength : hint_range(0.0, 0.5) = 0.09;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.45;
uniform float height_start : hint_range(0.0, 4.0) = 0.15;
uniform float height_range : hint_range(0.1, 6.0) = 2.6;
uniform float gust_scale : hint_range(0.01, 1.0) = 0.11;
uniform float color_variation : hint_range(0.0, 0.25) = 0.07;

varying float v_inst_var;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	v_inst_var = hash12(inst_pos.xz) - 0.5;

	// Peso suave pela altura local (base fica presa ao solo/tronco/vaso, copa e pontas balançam)
	float h_mask = clamp((VERTEX.y - height_start) / max(height_range, 0.05), 0.0, 1.0);
	h_mask = h_mask * h_mask * (3.0 - 2.0 * h_mask);

	// Fase única por instância + variação espacial suave para malhas mescladas (ex.: Praça V4)
	vec2 world_xz = inst_pos.xz + VERTEX.xz * 0.25;
	float phase = dot(world_xz, vec2(0.19, 0.13)) + v_inst_var * 4.5;
	float t = TIME * sway_speed;
	float gust = 0.72 + 0.28 * sin(TIME * 0.42 + dot(world_xz, vec2(gust_scale, gust_scale * 0.7)));

	float sway_x = (sin(t + phase + VERTEX.y * 0.9) + 0.35 * sin(t * 2.1 + phase * 1.4 + VERTEX.z * 1.6)) * sway_strength * gust;
	float sway_z = (cos(t * 0.85 + phase * 1.1 + VERTEX.x * 1.2) + 0.30 * cos(t * 1.9 - phase + VERTEX.y * 1.1)) * sway_strength * 0.72 * gust;

	VERTEX.x += sway_x * h_mask;
	VERTEX.z += sway_z * h_mask;
	VERTEX.y -= abs(sway_x + sway_z) * 0.08 * h_mask;
}

void fragment() {
	// Leve variação quente/fria por instância para quebrar repetição do MultiMesh
	vec3 warm_shift = vec3(1.0 + v_inst_var * color_variation * 1.4,
	                       1.0 + v_inst_var * color_variation * 0.9,
	                       1.0 - v_inst_var * color_variation * 0.8);
	ALBEDO = clamp(albedo_color.rgb * warm_shift, vec3(0.0), vec3(1.0));
	ROUGHNESS = roughness;
	SPECULAR = specular_amt;
	METALLIC = 0.0;
	BACKLIGHT = backlight_color * backlight_strength;
}
