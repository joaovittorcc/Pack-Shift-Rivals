shader_type canvas_item;

// Preenchimento interno Street Rivals dos botões do Menu Principal:
// - Normal: carbono escuro metálico
// - Hover / Foco: leve elevação de brilho frio/metálico (SEM wipe, SEM vermelho!)
// - Clique / Confirmação: faixa quadriculada esquerda -> direita revelando vermelho corrida + brilho dourado
// - Desabilitado: grafite apagado

uniform float hover_glow : hint_range(0.0, 1.0) = 0.0;
uniform float wipe_progress : hint_range(0.0, 1.0) = 0.0;
uniform float band_width : hint_range(0.05, 0.45) = 0.28;
uniform float flash_gold : hint_range(0.0, 1.0) = 0.0;
uniform float disabled_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec2 rect_size = vec2(320.0, 60.0);

void fragment() {
	vec2 uv = UV;

	// Normal: carbono escuro Street Rivals
	vec3 dark_top = vec3(0.145, 0.158, 0.196);
	vec3 dark_bot = vec3(0.052, 0.056, 0.074);
	vec3 col_normal = mix(dark_top, dark_bot, uv.y);

	// Brilho sutil em diagonal
	float diag_sheen = smoothstep(0.10, 0.26, uv.x + uv.y * 0.25) * smoothstep(0.46, 0.28, uv.x + uv.y * 0.25);
	col_normal += vec3(0.035, 0.038, 0.048) * diag_sheen;

	// Hover / foco: leve elevação metálica clara (mantém escuro, sem ficar vermelho)
	vec3 hover_lift = vec3(0.085, 0.088, 0.105) * hover_glow;
	col_normal += hover_lift;

	// Confirmado: vermelho corrida vibrante revelado pelo wipe quadriculado
	vec3 red_top = vec3(0.91, 0.145, 0.175);
	vec3 red_bot = vec3(0.56, 0.055, 0.082);
	vec3 col_confirmed = mix(red_top, red_bot, uv.y);

	// Desabilitado
	vec3 dis_top = vec3(0.125, 0.132, 0.152);
	vec3 dis_bot = vec3(0.072, 0.076, 0.090);
	vec3 col_disabled = mix(dis_top, dis_bot, uv.y);

	// Varredura da bandeira quadriculada esquerda -> direita (exclusiva da confirmação)
	float slant = (0.5 - uv.y) * 0.09;
	float head = mix(-band_width, 1.0 + band_width, wipe_progress);
	float x_pos = uv.x + slant;

	float revealed = smoothstep(head - band_width * 0.45 + 0.015, head - band_width * 0.45 - 0.015, x_pos);
	vec3 base_col = mix(col_normal, col_confirmed, revealed);

	float in_band = step(head - band_width * 0.5, x_pos) * step(x_pos, head + band_width * 0.5);
	float transit_alpha = smoothstep(0.0, 0.05, wipe_progress) * smoothstep(1.0, 0.95, wipe_progress);

	if (in_band * transit_alpha > 0.01 && disabled_mix < 0.5) {
		float cell = 10.0;
		vec2 px = uv * rect_size;
		float cx = floor((px.x - wipe_progress * 32.0 + px.y * 0.18) / cell);
		float cy = floor(px.y / cell);
		float checker = mod(cx + cy, 2.0);
		vec3 chk_light = vec3(0.97, 0.95, 0.91);
		vec3 chk_dark = vec3(0.055, 0.06, 0.078);
		vec3 checker_col = mix(chk_dark, chk_light, checker);
		float edge_dist = abs(x_pos - (head + band_width * 0.46));
		float gold_trim = smoothstep(0.025, 0.0, edge_dist);
		checker_col = mix(checker_col, vec3(1.0, 0.80, 0.16), gold_trim);
		base_col = mix(base_col, checker_col, in_band * transit_alpha * 0.96);
	}

	// Chanfro sutil superior/inferior
	float top_hi = step(uv.y, 0.09);
	float bot_sh = step(0.90, uv.y);
	base_col += vec3(0.08, 0.085, 0.10) * top_hi;
	base_col -= vec3(0.05, 0.05, 0.06) * bot_sh;

	// Brilho dourado breve na confirmação
	if (flash_gold > 0.001) {
		float sheen = exp(-pow(uv.x - (1.0 - flash_gold), 2.0) * 14.0);
		base_col = mix(base_col, vec3(1.0, 0.86, 0.35), clamp(flash_gold * 0.35 + sheen * flash_gold * 0.48, 0.0, 0.80));
	}

	base_col = mix(base_col, col_disabled, disabled_mix);
	COLOR = vec4(base_col, 1.0);
}
