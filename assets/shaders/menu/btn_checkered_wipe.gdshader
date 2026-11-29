shader_type canvas_item;

// Preenchimento interno dos botões pixel art com separação estrita de estados:
// - Normal: marrom café escuro ocioso
// - Hover / Foco: leve aumento de luminosidade (NÃO roda a bandeira quadriculada, NÃO fica vermelho!)
// - Clique / Confirmação: faixa de bandeira quadriculada percorre esquerda -> direita (280-380 ms)
//   revelando o estado vermelho vibrante, com breve brilho dourado na confirmação.
// - Desabilitado: tom escuro dessaturado

uniform float hover_glow : hint_range(0.0, 1.0) = 0.0;
uniform float wipe_progress : hint_range(0.0, 1.0) = 0.0;
uniform float band_width : hint_range(0.05, 0.45) = 0.28;
uniform float flash_gold : hint_range(0.0, 1.0) = 0.0;
uniform float disabled_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec2 rect_size = vec2(320.0, 60.0);

void fragment() {
	vec2 uv = UV;

	// Normal: marrom escuro rico
	vec3 brown_top = vec3(0.286, 0.176, 0.165);
	vec3 brown_bot = vec3(0.172, 0.098, 0.098);
	vec3 col_normal = mix(brown_top, brown_bot, uv.y);

	// Hover / foco: leve elevação de brilho quente sem alterar a cor para vermelho
	vec3 hover_lift = vec3(0.075, 0.055, 0.042) * hover_glow;
	col_normal += hover_lift;

	// Confirmado: vermelho vibrante revelado pela passagem da bandeira quadriculada
	vec3 red_top = vec3(0.875, 0.220, 0.169);
	vec3 red_bot = vec3(0.605, 0.098, 0.078);
	vec3 col_confirmed = mix(red_top, red_bot, uv.y);

	// Desabilitado
	vec3 dis_top = vec3(0.185, 0.153, 0.161);
	vec3 dis_bot = vec3(0.110, 0.090, 0.098);
	vec3 col_disabled = mix(dis_top, dis_bot, uv.y);

	// Varredura da bandeira quadriculada da esquerda para a direita (exclusiva da confirmação!)
	float slant = (0.5 - uv.y) * 0.07;
	float head = mix(-band_width, 1.0 + band_width, wipe_progress);
	float x_pos = uv.x + slant;

	float revealed = smoothstep(head - band_width * 0.45 + 0.015, head - band_width * 0.45 - 0.015, x_pos);
	vec3 base_col = mix(col_normal, col_confirmed, revealed);

	float in_band = step(head - band_width * 0.5, x_pos) * step(x_pos, head + band_width * 0.5);
	float transit_alpha = smoothstep(0.0, 0.05, wipe_progress) * smoothstep(1.0, 0.95, wipe_progress);

	if (in_band * transit_alpha > 0.01 && disabled_mix < 0.5) {
		float cell = 10.0;
		vec2 px = uv * rect_size;
		float cx = floor((px.x - wipe_progress * 32.0 + px.y * 0.16) / cell);
		float cy = floor(px.y / cell);
		float checker = mod(cx + cy, 2.0);
		vec3 chk_light = vec3(0.985, 0.945, 0.855);
		vec3 chk_dark = vec3(0.095, 0.060, 0.075);
		vec3 checker_col = mix(chk_dark, chk_light, checker);
		float edge_dist = abs(x_pos - (head + band_width * 0.46));
		float gold_trim = smoothstep(0.025, 0.0, edge_dist);
		checker_col = mix(checker_col, vec3(1.0, 0.84, 0.36), gold_trim);
		base_col = mix(base_col, checker_col, in_band * transit_alpha * 0.95);
	}

	// Leve chanfro interno superior e inferior
	float top_hi = step(uv.y, 0.09);
	float bot_sh = step(0.90, uv.y);
	base_col += vec3(0.10, 0.08, 0.05) * top_hi;
	base_col -= vec3(0.08, 0.05, 0.05) * bot_sh;

	// Brilho dourado breve na confirmação
	if (flash_gold > 0.001) {
		float sheen = exp(-pow(uv.x - (1.0 - flash_gold), 2.0) * 14.0);
		base_col = mix(base_col, vec3(1.0, 0.88, 0.45), clamp(flash_gold * 0.38 + sheen * flash_gold * 0.50, 0.0, 0.82));
	}

	base_col = mix(base_col, col_disabled, disabled_mix);
	COLOR = vec4(base_col, 1.0);
}
