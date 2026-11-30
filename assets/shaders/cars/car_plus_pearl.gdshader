shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Acabamento especial perolado/metálico com verniz clearcoat e micro-brilho para miniaturas "+" (G6).
uniform vec4 base_color : source_color = vec4(0.18, 0.30, 0.62, 1.0);
uniform vec4 pearl_color : source_color = vec4(0.45, 0.92, 0.95, 1.0);
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.76;
uniform float base_roughness : hint_range(0.05, 0.6) = 0.17;
uniform float pearl_strength : hint_range(0.0, 1.0) = 0.58;
uniform float shimmer_speed : hint_range(0.0, 3.0) = 0.95;

varying vec3 v_local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.35);

	// Reflexo iridescente suave variando com ângulo de visão + passagem acetinada de brilho
	float sweep = 0.5 + 0.5 * sin(v_local_pos.z * 2.0 - v_local_pos.x * 1.3 - TIME * shimmer_speed);
	float pearl_mix = clamp(fresnel * pearl_strength + sweep * 0.16 * fresnel, 0.0, 0.86);

	// Micro-flocos metálicos bem finos e arredondados (acabamento automotivo colecionável)
	vec3 flake_uv = v_local_pos * 185.0;
	vec3 flake_cell = floor(flake_uv);
	vec3 flake_local = fract(flake_uv) - 0.5;
	float flake_dot = smoothstep(0.42, 0.12, length(flake_local));
	float flake_seed = hash31(flake_cell);
	float flake = smoothstep(0.86, 0.99, flake_seed) * flake_dot * (0.25 + 0.75 * (1.0 - ndotv));

	// Faixa central dupla sutil acetinada (identidade de edição especial "+")
	float stripe_mask = smoothstep(0.18, 0.15, abs(v_local_pos.x)) * smoothstep(0.025, 0.045, abs(v_local_pos.x));
	float roof_mask = smoothstep(0.28, 0.42, v_local_pos.y);
	float accent_stripe = stripe_mask * roof_mask * 0.24;

	vec3 iridescent_tint = mix(pearl_color.rgb, vec3(1.0, 0.97, 0.88), 0.20);
	vec3 col = mix(base_color.rgb, iridescent_tint, pearl_mix);
	col = mix(col, iridescent_tint, accent_stripe);
	col += iridescent_tint * flake * 0.16;

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	METALLIC = clamp(metallic_amount + accent_stripe * 0.18, 0.0, 0.95);
	ROUGHNESS = clamp(base_roughness - flake * 0.04 - accent_stripe * 0.03, 0.08, 0.34);
	SPECULAR = 0.74;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.06;
	EMISSION = iridescent_tint * (fresnel * 0.14 + flake * 0.06 + accent_stripe * 0.10);
}
