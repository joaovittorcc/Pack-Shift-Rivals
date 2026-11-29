shader_type spatial;
render_mode specular_disabled;

uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec3 art = texture(artwork, UV).rgb;
	// A madeira fica iluminada pela cena. Só as áreas claras da arte recebem emissão.
	float luminance = dot(art, vec3(0.2126, 0.7152, 0.0722));
	float lettering = smoothstep(0.23, 0.61, luminance);
	ALBEDO = art * mix(vec3(0.56, 0.50, 0.48), vec3(0.89, 0.81, 0.70), lettering);
	ROUGHNESS = 0.87;
	EMISSION = art * lettering * 0.24;
}
