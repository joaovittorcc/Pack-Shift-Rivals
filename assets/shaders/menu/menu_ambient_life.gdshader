shader_type canvas_item;

// Vida ambiente 2.5D do Rivals Café sem deformar rostos ou mãos:
// - R: Treinador (micro-respiração stop-motion 10 fps)
// - G: Vendedora Turbo Pro (micro-pose stop-motion 10 fps)
// - B: Plantas/heras suspensas e primeiro plano (balanço orgânico leve)
// - A: NPCs de fundo (micro-reação stop-motion 10 fps)
// + Reflexo holográfico na carta da vendedora via holo_mask

uniform sampler2D motion_mask : hint_default_black;
uniform sampler2D holo_mask : hint_default_black;
uniform float anim_enabled = 1.0;
uniform float time_sec = 0.0;

void fragment() {
	vec2 uv = UV;
	vec4 m = texture(motion_mask, uv);

	if (anim_enabled > 0.5) {
		// Tempo quantizado em 10 fps para estilo stop-motion sutil nos personagens (2 poses discretas)
		float t_step = floor(time_sec * 10.0) / 10.0;

		// Treinador: respiração / postura confiante bem discreta (~1.4 px vertical)
		float trainer_phase = sin(t_step * 2.1);
		float trainer_pose = smoothstep(-0.35, 0.35, trainer_phase) * 2.0 - 1.0;
		uv.y += m.r * trainer_pose * 0.0014;

		// Vendedora Turbo Pro: micro-balanço vertical/lateral suave (~1.2 px)
		float seller_phase = sin(t_step * 2.5 + 1.3);
		float seller_pose = smoothstep(-0.3, 0.3, seller_phase) * 2.0 - 1.0;
		uv.y += m.g * seller_pose * 0.0012;
		uv.x += m.g * seller_pose * 0.0005;

		// NPCs de fundo: reação discreta em 10 fps
		float npc_pose = sin(t_step * 1.9 + 2.4);
		uv.y += m.a * npc_pose * 0.0009;

		// Plantas e heras: balanço fluido contínuo de brisa leve
		float sway = sin(time_sec * 1.45 + uv.x * 7.5 + uv.y * 3.0);
		uv.x += m.b * sway * 0.0016;
		uv.y += m.b * cos(time_sec * 1.15 + uv.x * 5.0) * 0.0007;
	}

	vec4 col = texture(TEXTURE, clamp(uv, vec2(0.001), vec2(0.999)));

	// Brilho holográfico deslizante sobre a carta roxa segurada pela vendedora Turbo Pro
	float hmask = texture(holo_mask, uv).r;
	if (hmask > 0.05) {
		float sweep_t = anim_enabled > 0.5 ? time_sec * 1.35 : 0.4;
		float diag = (uv.x - 0.75) * 9.0 + (uv.y - 0.33) * 7.0;
		float band = exp(-pow(fract(diag * 0.32 - sweep_t * 0.28) - 0.5, 2.0) * 34.0);
		vec3 rainbow = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + diag * 3.2 + sweep_t * 1.8);
		col.rgb += (rainbow * 0.48 + vec3(0.55, 0.45, 0.85) * 0.28) * band * hmask * 0.85;
	}

	// Pulso bem sutil e acolhedor das luminárias quentes do café
	if (anim_enabled > 0.5) {
		float warmth = 1.0 + 0.012 * sin(time_sec * 1.1);
		col.rgb *= vec3(warmth, 1.0 + (warmth - 1.0) * 0.7, 1.0);
	}

	COLOR = col;
}
