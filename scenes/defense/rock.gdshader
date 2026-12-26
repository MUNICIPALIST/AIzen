// Скала: своя текстура модели, поверх неё мелкие трещины и сразу снег.
// Без мелких трещин большая скала вблизи выглядит размытой.
shader_type spatial;
#include "map_style.gdshaderinc"
// У моделей скал часть граней вывернута, рисуем обе стороны.
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(0.92, 0.98, 1.08);
uniform float detail_size = 3.5;
uniform float snow : hint_range(0.0, 1.0) = 1.0;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float part = style_part(world_point.xz);
	vec4 style = mix(style_cover_a, style_cover_b, part);
	vec4 stone = mix(style_stone_a, style_stone_b, part);
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 side = abs(world_normal);
	// Самая близкая сторона: одной выборки хватает, стык прячут трещины.
	vec2 uv = side.y > max(side.x, side.z) ? world_point.xz : side.x > side.z ? world_point.zy : world_point.xy;
	uv /= detail_size;
	vec3 base = texture(albedo_texture, UV).rgb;
	vec3 fine = texture(detail_albedo, uv).rgb;
	float light = dot(fine, vec3(0.35, 0.5, 0.15));
	// Холодный серый камень вместо рыжего.
	vec3 color = mix(vec3(dot(base, vec3(0.3, 0.6, 0.1))), base, 0.4) * tint * stone.rgb;
	// В пустыне скалы слоистые: полосы идут по высоте.
	float layer = world_point.y * 1.7 + texture(snow_normal, world_point.xz * 0.02).x * 3.0;
	color *= mix(vec3(1.0), mix(vec3(0.62, 0.5, 0.45), vec3(1.25, 1.15, 1.0), smoothstep(0.25, 0.75, sin(layer * 2.1) * 0.3 + sin(layer * 5.3) * 0.2 + 0.5)), stone.a * 0.8);
	color *= clamp(0.35 + light * 4.2, 0.35, 1.6);
	color *= crisp(detail_albedo, uv * 3.9, length(VERTEX));
	color *= 0.8 + 0.4 * texture(snow_normal, world_point.xz * 0.03 + world_point.y * 0.05).x;
	vec3 arm = texture(arm_texture, UV).rgb;

	vec2 crack = texture(detail_normal, uv).xy * 2.0 - 1.0;
	vec3 own = texture(normal_texture, UV).rgb;
	own.xy = clamp(own.xy + crack * 0.42, 0.0, 1.0);

	// Снег лежит на уступах, в трещинах его больше.
	vec3 lumps = texture(snow_normal, world_point.xz * 0.19 + world_point.y * 0.07).xyz * 2.0 - 1.0;
	float height = world_normal.y + (own.y - 0.5) * 0.55;
	float cover = smoothstep(0.42, 0.56, height + lumps.x * 0.35 - light * 0.25 - (1.0 - style.a) * 0.75) * snow;
	vec3 white = texture(snow_albedo, world_point.xz / 5.0).rgb * vec3(0.96, 1.02, 1.12) * style.rgb;
	float own_soil = 1.0 - mix(style_extra_a.g, style_extra_b.g, part);
	white = own_soil > 0.5 ? style_ledge(world_point.xz, part) : white;

	float rough = clamp(arm.g * 0.95, 0.3, 1.0);
	rain_wet(world_point, world_normal.y, 1.0, color, rough);
	ALBEDO = mix(color, white, cover);
	own.xy = mix(own.xy, texture(snow_normal, world_point.xz / 3.0).xy, cover * 0.8);
	NORMAL_MAP = own;
	NORMAL_MAP_DEPTH = 1.35;
	AO = mix(arm.r, 1.0, cover * 0.6);
	AO_LIGHT_AFFECT = 0.5;
	// Подножие подсвечено лавой или грибницей.
	vec4 veins = mix(style_glow_a, style_glow_b, part);
	EMISSION = veins.rgb * veins.a * smoothstep(1.3, 0.0, world_point.y + lumps.x) * (0.25 + light) * 0.3 * snow;
	ROUGHNESS = mix(rough, 0.8, cover);
	SPECULAR = 0.35;
}
