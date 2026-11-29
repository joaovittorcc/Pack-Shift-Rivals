shader_type spatial;

uniform vec4 timber : source_color = vec4(0.63, 0.38, 0.22, 1.0);
uniform float finish = 0.65;
uniform bool floorboards = false;
varying vec3 model_position;
varying vec3 model_normal;

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 blend = f * f * (3.0 - 2.0 * f);
	vec4 lattice = vec4(
		dot(i, vec2(47.3, 89.7)),
		dot(i + vec2(1.0, 0.0), vec2(47.3, 89.7)),
		dot(i + vec2(0.0, 1.0), vec2(47.3, 89.7)),
		dot(i + vec2(1.0, 1.0), vec2(47.3, 89.7))
	);
	vec4 value = fract(sin(lattice) * 43758.5453);
	return mix(mix(value.x, value.y, blend.x), mix(value.z, value.w, blend.x), blend.y);
}

void vertex() {
	model_position = VERTEX;
	model_normal = NORMAL;
}

void fragment() {
	vec2 grain = model_position.xz;
	if (!floorboards) {
		vec3 direction = abs(normalize(model_normal));
		grain = direction.y > 0.65 ? model_position.zx :
			vec2(model_position.y, direction.x > direction.z ? model_position.z : model_position.x);
	}
	float broad = noise2d(grain * vec2(19.0, 1.7));
	float fine = noise2d(grain * vec2(117.0, 11.0));
	float amount = (broad - 0.5) * 0.24 + (fine - 0.5) * 0.12;
	float visible_grain = 1.0 - smoothstep(0.009, 0.036, fwidth(grain.x));
	ALBEDO = timber.rgb * (1.0 + amount * visible_grain);
	ROUGHNESS = finish + (broad - 0.5) * 0.06;
	SPECULAR = 0.24;
}
