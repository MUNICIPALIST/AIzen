// Волна из шлюза. Картинка flow хранит, сколько метров воде бежать до каждой
// клетки каньона, поэтому край волны сам огибает скалы.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D flow : filter_linear, repeat_disable;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float front = -10.0;
uniform float drain = 0.0;

varying vec3 world_point;
varying float behind;

float get_height(vec2 p) {
	float s = front - texture(flow, (p + 128.0) / 256.0).r * 255.0;
	float rough = textureLod(noise_texture, p * 0.011 + TIME * 0.02, 0.0).r - 0.5;
	s += rough * 16.0;
	float crest = smoothstep(-1.0, 4.0, s) * (0.9 + 2.3 * exp(-max(s - 4.0, 0.0) / 12.0));
	float chop = (textureLod(noise_texture, p * 0.02 - TIME * vec2(0.03, 0.05), 0.0).g - 0.5) * 1.6 * smoothstep(0.0, 4.0, s);
	return mix(crest + chop, -0.6, smoothstep(0.0, 1.0, drain)) - 0.25;
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y = get_height(world_point.xz);
	float side = get_height(world_point.xz + vec2(1.5, 0.0));
	float deep = get_height(world_point.xz + vec2(0.0, 1.5));
	NORMAL = normalize(vec3(VERTEX.y - side, 1.5, VERTEX.y - deep));
	behind = front - texture(flow, (world_point.xz + 128.0) / 256.0).r * 255.0;
	world_point.y = VERTEX.y;
}

void fragment() {
	if (world_point.y < -0.05) {
		discard;
	}
	vec2 p = world_point.xz;
	vec3 wave = texture(wave_normal, p * 0.16 + TIME * vec2(0.05, 0.11)).xyz + texture(wave_normal, p * 0.41 - TIME * vec2(0.09, 0.03)).xyz - 1.0;
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(wave.x, 0.0, wave.y) * 0.55);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float web = texture(noise_texture, p * 0.035 + vec2(0.0, TIME * 0.05)).b * 0.75 + texture(noise_texture, p * 0.09 - TIME * vec2(0.02, 0.06)).b * 0.5;
	float patches = texture(noise_texture, p * 0.008 + TIME * 0.01).r;
	float foam = smoothstep(0.42, 0.95, web + (patches - 0.55) * 1.1 + 1.1 * exp(-max(behind - 1.0, 0.0) / 7.0));
	// Вода мутная: несёт песок и глину со дна.
	ALBEDO = mix(vec3(0.075, 0.07, 0.045), vec3(0.74, 0.74, 0.68), foam);
	ROUGHNESS = mix(0.08, 0.6, foam);
	SPECULAR = 0.55;
	ALPHA = clamp((world_point.y + 0.05) * 2.2, 0.0, 1.0) * mix(0.9, 0.98, foam);
}
