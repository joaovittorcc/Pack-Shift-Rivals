shader_type canvas_item;

// Transição global de tela cheia Street Rivals com bandeira quadriculada esquerda -> direita (~450 ms).

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float reverse_reveal = 0.0;
uniform vec2 screen_size = vec2(1280.0, 720.0);

void fragment() {
	vec2 uv = UV;
	float slant = (0.5 - uv.y) * 0.12;
	float band = 0.25;
	float head = mix(-band, 1.0 + band, progress);
	float x_pos = uv.x + slant;

	float cell = 28.0;
	vec2 px = uv * screen_size;
	float cx = floor((px.x - progress * 90.0 + px.y * 0.16) / cell);
	float cy = floor(px.y / cell);
	float checker = mod(cx + cy, 2.0);

	vec3 col_light = vec3(0.965, 0.945, 0.90);
	vec3 col_dark = vec3(0.05, 0.055, 0.072);
	vec3 col_solid = vec3(0.048, 0.052, 0.068);
	vec3 col_red = vec3(0.88, 0.13, 0.16);

	float alpha = 0.0;
	vec3 rgb = col_solid;

	if (reverse_reveal < 0.5) {
		float covered = smoothstep(head + 0.01, head - 0.01, x_pos);
		float in_flag = smoothstep(head - band - 0.01, head - band + 0.01, x_pos) * covered;
		float red_edge = exp(-pow((x_pos - head) * 42.0, 2.0)) * step(0.01, progress) * step(progress, 0.99);
		rgb = mix(col_solid, mix(col_dark, col_light, checker), in_flag);
		rgb = mix(rgb, col_red, red_edge);
		alpha = covered;
	} else {
		float still_covered = smoothstep(head - 0.01, head + 0.01, x_pos);
		float in_flag = smoothstep(head + band + 0.01, head + band - 0.01, x_pos) * still_covered;
		float red_edge = exp(-pow((x_pos - head) * 42.0, 2.0)) * step(0.01, progress) * step(progress, 0.99);
		rgb = mix(col_solid, mix(col_dark, col_light, checker), in_flag);
		rgb = mix(rgb, col_red, red_edge);
		alpha = still_covered;
	}

	COLOR = vec4(rgb, alpha);
}
