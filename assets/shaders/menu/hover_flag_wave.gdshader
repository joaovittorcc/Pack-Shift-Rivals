shader_type canvas_item;

// Ondulação discreta na parte do tecido da pequena bandeirinha quadriculada de hover (mastro à esquerda fixo!)

uniform float wave_strength : hint_range(0.0, 1.0) = 1.0;
uniform float time_sec = 0.0;

void fragment() {
	vec2 uv = UV;
	// Mastro fica em x < 0.24; tecido ondula suavemente para x > 0.24
	float cloth = smoothstep(0.22, 0.42, uv.x);
	float wave = sin(uv.x * 11.0 - time_sec * 7.5) * 0.055 * cloth * wave_strength;
	uv.y += wave;
	vec4 col = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	// Sutil sombreado de dobra acompanhando a onda
	col.rgb *= (1.0 + wave * 1.4);
	COLOR = col;
}
