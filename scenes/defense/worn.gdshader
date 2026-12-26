// Настоящий крашеный металл: сколы, царапины, потёки грязи, швы и винты.
// Снизу к предмету прибит снег, сверху он лежит шапкой.
// Рисунок ложится по положению в мире, поэтому годится только для неподвижного.
shader_type spatial;
#include "map_style.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.6);
uniform float metal = 0.1;
uniform float roughness = 0.6;
// Насколько вещь потрёпана.
uniform float wear : hint_range(0.0, 1.5) = 1.0;
uniform float tile_size = 2.4;
// Насколько вещь меняет цвет вместе со стилем карты.
uniform float repaint_share = 0.0;
uniform float snow : hint_range(0.0, 1.0) = 1.0;
// Красный — сколы, зелёный — грязь, синий — оттенок листа.
uniform sampler2D mask_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec2 surface_uv;
varying vec3 world_point;
varying float height;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world_point.y - MODEL_MATRIX[3].y;
	// Сдвиг по месту: соседние одинаковые вещи потёрты по-разному.
	vec3 point = (world_point - MODEL_MATRIX[3].xyz + fract(MODEL_MATRIX[3].xyz * 0.37) * 3.0) / tile_size;
	vec3 normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 side = abs(normal);
	vec3 tangent;
	vec3 binormal = vec3(0.0, 1.0, 0.0);
	if (side.y > 0.7) {
		surface_uv = point.xz;
		tangent = vec3(1.0, 0.0, 0.0);
		binormal = vec3(0.0, 0.0, -1.0);
	} else {
		// Вдоль стены. Угол округлён до 15 градусов, иначе на скруглённых
		// краях рисунок вытягивается в полосы.
		float turn = round(atan(normal.z, normal.x) / 0.2617994) * 0.2617994;
		tangent = vec3(sin(turn), 0.0, -cos(turn));
		surface_uv = vec2(dot(point, tangent), -point.y);
	}
	mat3 to_local = inverse(mat3(MODEL_MATRIX));
	TANGENT = normalize(to_local * tangent);
	BINORMAL = normalize(to_local * binormal);
}

void fragment() {
	vec3 mask = texture(mask_texture, surface_uv).rgb;
	float chips = smoothstep(0.25, 0.75, mask.r * wear);
	// У земли грязнее.
	float dirt = clamp(mask.g * wear + smoothstep(0.7, 0.0, height) * 0.45 * (0.4 + mask.b), 0.0, 1.0);
	float part = style_part(world_point.xz);
	vec4 style = mix(style_cover_a, style_cover_b, part);
	vec4 repaint = mix(style_paint_a, style_paint_b, part);
	vec3 own = mix(tint, repaint.rgb * (0.35 + dot(tint, vec3(0.6))), repaint.a * repaint_share);
	vec3 paint = own * (0.78 + 0.44 * mask.b);
	vec3 color = mix(paint, vec3(0.2, 0.17, 0.15) * (0.6 + tint * 0.6), dirt * 0.62);
	// Кромка скола ржавая, в середине голый металл.
	float rust = chips * (1.0 - smoothstep(0.75, 1.0, mask.r));
	color *= grit(surface_uv * tile_size, length(VERTEX));
	color = mix(color, vec3(0.3, 0.31, 0.33), chips);
	color = mix(color, vec3(0.27, 0.13, 0.06), rust * 0.75);
	float rough = mix(roughness + dirt * 0.3, 0.42, chips) + (mask.b - 0.5) * 0.16;
	float metallic = mix(metal, 0.85, chips * (1.0 - rust));

	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float uneven = texture(snow_normal, world_point.xz * 0.23 + world_point.y * 0.11).x;
	float cap = smoothstep(0.62, 0.8, world_normal.y + (uneven - 0.5) * 0.7 - (1.0 - style.a) * 0.6);
	// Намело неровно: где-то по щиколотку, где-то ничего.
	float bank = texture(mask_texture, (world_point.xz + world_point.zx * 0.31) * 0.13).b;
	float crumbs = texture(snow_normal, vec2(world_point.x + world_point.z, world_point.y * 1.3) * 0.9).x;
	float foot = smoothstep(0.05, -0.03, height - (bank - 0.38) * 0.42 + (crumbs - 0.5) * 0.09);
	float cover = max(cap, foot * 0.9 * smoothstep(0.05, 0.5, style.a)) * snow;

	rain_wet(world_point, world_normal.y, 1.0, color, rough);
	vec3 mound = vec3(0.8, 0.86, 0.95) * style.rgb;
	if (cover > 0.01 && mix(style_extra_a.g, style_extra_b.g, part) < 0.5) {
		mound = style_ledge(world_point.xz, part) * 0.9;
	}
	ALBEDO = mix(color, mound, cover);
	ROUGHNESS = clamp(mix(rough, 0.8, cover), 0.05, 1.0);
	METALLIC = metallic * (1.0 - cover);
	SPECULAR = 0.45;
	NORMAL_MAP = mix(texture(normal_texture, surface_uv).rgb, texture(snow_normal, world_point.xz * 0.4).rgb, cover);
	NORMAL_MAP_DEPTH = 0.8;
}
