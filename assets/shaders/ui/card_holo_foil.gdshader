shader_type canvas_item;

// Lightweight animated holographic & championship gold foil sheen for Epic, Legendary, and '+' cards.
uniform int foil_mode : hint_range(0, 3) = 0; // 0=off, 1=epico, 2=lendario, 3=plus_holo
uniform float intensity : hint_range(0.0, 1.0) = 0.38;
uniform float speed : hint_range(0.0, 3.0) = 0.62;
uniform float phase_offset = 0.0;
uniform float tilt_offset = 0.0;

vec3 rainbow_prism(float t) {
	vec3 a = vec3(0.55, 0.55, 0.58);
	vec3 b = vec3(0.45, 0.45, 0.42);
	vec3 c = vec3(1.0, 1.0, 1.0);
	vec3 d = vec3(0.05, 0.35, 0.68);
	return a + b * cos(6.28318 * (c * t + d));
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a < 0.01 || foil_mode == 0) {
		COLOR = base;
	} else {
		float t = TIME * speed + phase_offset;
		// Diagonal sheen coordinate
		float diag = UV.x * 0.78 + UV.y * 0.52 + tilt_offset * 0.25;
		float sweep_pos = fract(t * 0.26) * 2.4 - 0.7;
		float band_main = exp(-pow((diag - sweep_pos) * 7.5, 2.0));
		float band_sub = exp(-pow((diag - (sweep_pos - 0.24)) * 13.0, 2.0)) * 0.55;
		float sweep = clamp(band_main + band_sub, 0.0, 1.0);

		// Stronger foil brilliance along metallic card frame border; gentler over text zones so readability stays 100% crisp
		float edge_x = min(UV.x, 1.0 - UV.x);
		float edge_y = min(UV.y, 1.0 - UV.y);
		float border_weight = 1.0 - smoothstep(0.035, 0.11, min(edge_x, edge_y));
		float art_zone = step(0.11, UV.y) * (1.0 - step(0.62, UV.y));
		float mask = clamp(border_weight * 1.15 + art_zone * 0.42 + 0.16, 0.0, 1.0);

		vec3 sheen_col = vec3(1.0);
		if (foil_mode == 1) {
			// Epico: iridescent amethyst, magenta & electric cyan holo
			vec3 holo = mix(vec3(0.84, 0.42, 1.0), vec3(0.38, 0.94, 1.0), 0.5 + 0.5 * sin(diag * 7.0 - t * 2.2));
			sheen_col = mix(holo, vec3(1.0, 0.92, 1.0), band_main * 0.5);
		} else if (foil_mode == 2) {
			// Lendario: radiant solar gold + champagne prismatic glints
			vec3 gold = mix(vec3(1.0, 0.80, 0.22), vec3(1.0, 0.98, 0.82), 0.5 + 0.5 * sin(diag * 8.0 + t * 2.6));
			vec3 prism = rainbow_prism(diag * 1.4 - t * 0.35);
			sheen_col = mix(gold, prism, 0.26);
		} else {
			// Plus Edition: pearlescent rainbow prism foil
			vec3 prism = rainbow_prism(diag * 1.65 - t * 0.42);
			sheen_col = mix(prism, vec3(1.0, 0.96, 0.86), 0.35);
		}

		// Subtle sparkling glint micro-highlights on border for epic/legendary
		float sparkle_wave = sin(UV.x * 42.0 + t * 2.4) * sin(UV.y * 58.0 - t * 1.9);
		float sparkle = smoothstep(0.92, 1.0, sparkle_wave) * border_weight * 0.55;

		vec3 lit = base.rgb + sheen_col * (sweep * intensity * mask + sparkle * intensity);
		COLOR = vec4(lit, base.a);
	}
}
