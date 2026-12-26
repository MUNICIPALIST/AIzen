// Сугроб: тот же снег, что на земле, рисунок по положению в мире.
shader_type spatial;
#include "map_style.gdshaderinc"

uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_point;
varying vec3 tint;

void vertex() {
	// Где снега нет, сугроб сжимается в точку и не рисуется.
	vec4 style = mix(style_cover_a, style_cover_b, style_part(MODEL_MATRIX[3].xz));
	VERTEX *= smoothstep(0.1, 0.8, style.a);
	tint = style.rgb;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_point.xz;
	vec2 bump = texture(snow_normal, p / 5.0).xy * 2.0 - 1.0;
	vec3 normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(normal + vec3(bump.x, 0.0, -bump.y)), 0.0)).xyz);
	ALBEDO = texture(snow_albedo, p / 5.0).rgb * vec3(0.98, 1.03, 1.08) * tint;
	float place = style_part(world_point.xz);
	bool is_soil = mix(style_extra_a.g, style_extra_b.g, place) < 0.5;
	if (is_soil) {
		ALBEDO = style_ledge(p, place);
	}
	ROUGHNESS = 0.82;
	SPECULAR = 0.35;
	// Край тает на земле неровной кромкой.
	ALPHA = smoothstep(0.0, 0.05, world_point.y - texture(snow_normal, p * 0.7).x * 0.05 + 0.01);
}
