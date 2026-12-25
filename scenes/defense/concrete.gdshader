// Старый бетон: крупные пятна, потёки сверху вниз, грязь и сырость у земли.
// Рисунок ложится по положению в мире, поэтому блоки можно двигать и тянуть.
shader_type spatial;
#include "map_style.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Красный — тени в щелях, зелёный — шероховатость, синий — высота.
uniform sampler2D arh_texture : filter_linear_mipmap_anisotropic, repeat_enable;
// Зелёный — грязь, синий — оттенок.
uniform sampler2D mask_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float tile_size = 3.0;

varying vec2 surface_uv;
varying vec3 world_point;
varying float is_wall;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, -1.0);
	is_wall = 0.0;
	surface_uv = world_point.xz;
	if (abs(normal.y) < 0.6) {
		// Вдоль самой стены, как бы она ни была повёрнута.
		tangent = normalize(vec3(normal.z, 0.0, -normal.x));
		binormal = vec3(0.0, 1.0, 0.0);
		surface_uv = vec2(dot(world_point, tangent), -world_point.y);
		is_wall = 1.0;
	}
	mat3 to_local = inverse(mat3(MODEL_MATRIX));
	TANGENT = normalize(to_local * tangent);
	BINORMAL = normalize(to_local * binormal);
}

void fragment() {
	vec2 uv = surface_uv / tile_size;
	vec3 arh = texture(arh_texture, uv).rgb;
	vec3 color = texture(albedo_texture, uv).rgb;
	// Своего цвета у бетона почти нет: оттенок задаём сами.
	color = mix(vec3(dot(color, vec3(0.3, 0.6, 0.1))), color, 0.35) * tint;
	color *= grit(surface_uv, length(VERTEX));
	vec3 broad = texture(mask_texture, surface_uv * 0.071 + 0.2).rgb;
	color *= 0.72 + 0.56 * broad.b;
	// Потёки: пятна, вытянутые по высоте.
	float streak = texture(mask_texture, vec2(surface_uv.x * 0.62, surface_uv.y * 0.045)).g;
	streak = smoothstep(0.25, 0.8, streak) * is_wall;
	color *= mix(vec3(1.0), vec3(0.5, 0.49, 0.47), streak * 0.75);
	float damp = smoothstep(0.75, 0.05, world_point.y + (broad.g - 0.5) * 0.7) * is_wall;
	color *= mix(vec3(1.0), vec3(0.45, 0.46, 0.5), damp * 0.8);
	vec4 repaint = mix(style_paint_a, style_paint_b, style_part(world_point.xz));
	color *= mix(vec3(1.0), repaint.rgb * 1.9, repaint.a * 0.8);
	float rough = arh.g - damp * 0.3;
	rain_wet(world_point, 1.0 - is_wall, 1.0, color, rough);
	ALBEDO = color;
	NORMAL_MAP = texture(normal_texture, uv).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	AO = arh.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	SPECULAR = 0.4;
}
