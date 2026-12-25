// Лава: чёрная корка, под ней течёт огонь.
shader_type spatial;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_point.xz + world_point.y * vec2(0.4, 0.9);
	float slow = texture(noise_texture, p * 0.13 - vec2(0.0, TIME * 0.012)).r;
	float fast = texture(noise_texture, p * 0.4 + slow * 0.4 + vec2(TIME * 0.02, 0.0)).r;
	float heat = smoothstep(0.3, 0.62, slow * 0.5 + fast * 0.5);
	ALBEDO = vec3(0.03, 0.02, 0.018);
	ROUGHNESS = 0.8;
	EMISSION = mix(vec3(0.5, 0.03, 0.0), vec3(1.0, 0.42, 0.06), heat) * (0.25 + heat * 2.6);
}
