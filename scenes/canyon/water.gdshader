// Вода плотины. mode 0 — падающая струя, 1 — пена внизу, 2 — озеро.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://scenes/defense/map_style.gdshaderinc"

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int mode = 0;
uniform float speed = 1.0;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (mode == 2) {
		vec2 p = world_point.xz * 0.11;
		vec3 wave = texture(wave_normal, p + TIME * vec2(0.012, 0.008)).xyz + texture(wave_normal, p * 2.7 - TIME * vec2(0.02, -0.013)).xyz - 1.0;
		vec3 normal = normalize(vec3(wave.x * 0.22, 1.0, wave.y * 0.22));
		NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
		ALBEDO = vec3(0.012, 0.045, 0.05);
		ROUGHNESS = 0.06;
		SPECULAR = 0.6;
	} else {
		// Струи тянутся вниз: рисунок сжат поперёк и бежит вдоль.
		vec2 flow = mode == 0 ? vec2(UV.x * 1.7, UV.y * 0.42 - TIME * 0.55 * speed) : UV * 1.3 + vec2(sin(TIME * 0.7), cos(TIME * 0.9)) * 0.05;
		float near = texture(noise_texture, flow).g;
		float thin = texture(noise_texture, flow * vec2(3.1, 1.6) - vec2(0.0, TIME * 0.35 * speed * float(mode == 0))).b;
		float foam = smoothstep(0.25, 0.85, near * 0.6 + thin * 0.65);
		ALBEDO = mix(vec3(0.2, 0.32, 0.35), vec3(0.88, 0.94, 0.96), foam);
		ALPHA = clamp(0.5 + foam * 0.5, 0.0, 1.0);
		ROUGHNESS = 0.35;
		SPECULAR = 0.5;
		BACKLIGHT = vec3(0.15, 0.2, 0.22);
	}
}
