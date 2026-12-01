shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Vento suave para vegetação texturizada (KayKit / MegaKit): mantém a textura original,
// recorte de folhas (alpha scissor), tinta para casar com a paleta e balanço só na copa.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform vec3 backlight_color : source_color = vec3(0.22, 0.30, 0.08);
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.22;

uniform float sway_strength : hint_range(0.0, 0.5) = 0.08;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.35;
uniform float height_start : hint_range(0.0, 8.0) = 1.8;
uniform float height_range : hint_range(0.1, 10.0) = 3.0;
uniform float color_variation : hint_range(0.0, 0.25) = 0.06;

varying float v_inst_var;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	v_inst_var = hash12(inst_pos.xz) - 0.5;
	float h_mask = clamp((VERTEX.y - height_start) / max(height_range, 0.05), 0.0, 1.0);
	h_mask = h_mask * h_mask * (3.0 - 2.0 * h_mask);
	float phase = dot(inst_pos.xz, vec2(0.19, 0.13)) + v_inst_var * 4.5;
	float t = TIME * sway_speed;
	float gust = 0.72 + 0.28 * sin(TIME * 0.42 + dot(inst_pos.xz, vec2(0.11, 0.08)));
	float sx = (sin(t + phase + VERTEX.y * 0.6) + 0.35 * sin(t * 2.1 + phase * 1.4 + VERTEX.z)) * sway_strength * gust;
	float sz = (cos(t * 0.85 + phase * 1.1 + VERTEX.x * 0.8) + 0.3 * cos(t * 1.9 - phase)) * sway_strength * 0.7 * gust;
	VERTEX.x += sx * h_mask;
	VERTEX.z += sz * h_mask;
}

void fragment() {
	vec4 c = use_texture ? texture(albedo_tex, UV) : vec4(1.0);
	if (alpha_cut > 0.0 && c.a < alpha_cut) {
		discard;
	}
	vec3 shift = vec3(1.0 + v_inst_var * color_variation * 1.4, 1.0 + v_inst_var * color_variation * 0.9, 1.0 - v_inst_var * color_variation * 0.8);
	ALBEDO = clamp(c.rgb * tint.rgb * shift, vec3(0.0), vec3(1.0));
	ROUGHNESS = roughness;
	SPECULAR = 0.2;
	BACKLIGHT = backlight_color * backlight_strength;
}
