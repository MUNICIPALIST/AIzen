#include "res://scenes/defense/map_style.gdshaderinc"
#ifdef RUINED
#include "res://scenes/buildings/ruin.gdshaderinc"
#endif

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Красный — тени в щелях, зелёный — шероховатость, синий — металл.
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable;
// Зелёный — грязь, синий — оттенок.
uniform sampler2D mask_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec2 tile_size = vec2(3.0);
uniform vec3 tint : source_color = vec3(1.0);
// Сколько своего цвета остаётся у снимка.
uniform float own_color = 1.0;
uniform float metal = 1.0;
// Металл поверх снимка: для крашеных вещей.
uniform float shine = 0.0;
uniform float dirt = 0.6;
// Насколько снаружи здание перекрашивает стиль карты.
uniform float repaint_share = 0.0;
// Крашеная полоса по низу стены: цвет и высота.
uniform vec4 band = vec4(0.0);
// Жёлто-чёрная кайма вокруг свободного прохода.
uniform float stripes = 0.0;
// Половина ширины, высота потолка и половина глубины: внутри снега нет.
uniform vec3 room = vec3(1000.0);

varying vec3 own_point;
varying vec3 own_normal;
varying vec3 world_point;

void vertex() {
	own_point = VERTEX;
	own_normal = NORMAL;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
	if (abs(NORMAL.y) < 0.6) {
		TANGENT = abs(NORMAL.x) > abs(NORMAL.z) ? vec3(0.0, 0.0, -sign(NORMAL.x)) : vec3(sign(NORMAL.z), 0.0, 0.0);
		BINORMAL = vec3(0.0, 1.0, 0.0);
	}
}

void fragment() {
#ifdef RUINED
	float ruin = get_ruin(world_point);
	if (ruin > 0.5) {
		discard;
	}
#endif
	vec3 side = abs(own_normal);
	float is_wall = step(side.y, 0.6);
	vec2 place = side.y >= 0.6 ? own_point.xz : side.x > side.z ? vec2(-sign(own_normal.x) * own_point.z, -own_point.y) : vec2(sign(own_normal.z) * own_point.x, -own_point.y);
	vec2 uv = place / tile_size;
	vec3 orm = texture(orm_texture, uv).rgb;
	vec3 color = texture(albedo_texture, uv).rgb;
	color = mix(vec3(dot(color, vec3(0.3, 0.6, 0.1))), color, own_color) * tint;
	color *= grit(place, length(VERTEX));
	bool is_inside = abs(own_point.x) < room.x && abs(own_point.z) < room.z && own_point.y < room.y;
	float outside = is_inside ? 0.0 : 1.0;

	vec3 broad = texture(mask_texture, place * 0.09 + 0.3).rgb;
	vec3 fine = texture(mask_texture, place * 0.37).rgb;
	if (band.a > 0.0) {
		// Краска стёрта неровно, поверх неё тонкая линия.
		float worn = smoothstep(0.05, 0.3, fine.b * 0.6 + broad.b * 0.4);
		float low = step(own_point.y - floor(own_point.y / 3.2) * 3.2, band.a);
		float line = step(abs(own_point.y - floor(own_point.y / 3.2) * 3.2 - band.a - 0.06), 0.025);
		color = mix(color, color * band.rgb * 1.6, max(low, line) * is_wall * worn);
	}
	if (stripes > 0.0) {
		vec2 edge = room.xz * 0.0 + abs(own_point.xz);
		float border = step(abs(edge.x - 4.0), 0.13);
		float hatch = step(0.5, fract((own_point.x + own_point.z) * 0.9));
		color = mix(color, mix(vec3(0.02), vec3(0.6, 0.34, 0.03), hatch), border * smoothstep(0.2, 0.5, fine.b + 0.15) * 0.9);
	}
	// Крупные пятна прячут повторы, у пола и по углам грязнее.
	color *= mix(1.0, 0.7 + 0.6 * broad.b, 0.55);
	float streak = smoothstep(0.35, 0.85, texture(mask_texture, vec2(place.x * 0.5, place.y * 0.05)).g) * is_wall;
	float foot = smoothstep(0.6, 0.0, own_point.y + (fine.g - 0.4) * 0.5) * is_wall;
	float grime = clamp(broad.g * 0.5 + streak * (0.4 + outside * 0.5) + foot * 0.5, 0.0, 1.0) * dirt;
	color = mix(color, color * vec3(0.42, 0.38, 0.34), grime);
	float metallic = max(orm.b * metal, shine);
	float rough = clamp(orm.g + grime * 0.25 + (broad.b - 0.5) * 0.15, 0.08, 1.0);

	float part = style_part(world_point.xz);
	vec4 repaint = mix(style_paint_a, style_paint_b, part);
	float light = dot(color, vec3(0.3, 0.6, 0.1));
	color = mix(color, repaint.rgb * (0.25 + light * 1.7), repaint.a * repaint_share * outside);
	vec4 cover_look = mix(style_cover_a, style_cover_b, part);
	float uneven = texture(snow_normal, world_point.xz * 0.23).x;
	float cap = smoothstep(0.62, 0.8, own_normal.y + (uneven - 0.5) * 0.7 - (1.0 - cover_look.a) * 0.6) * outside;
	float bank = smoothstep(0.08, -0.04, own_point.y - (broad.b - 0.3) * 0.5) * is_wall * outside * smoothstep(0.05, 0.5, cover_look.a);
	float cover = max(cap, bank);

	rain_wet(world_point, own_normal.y, outside, color, rough);
	vec3 mound = vec3(0.8, 0.86, 0.95) * cover_look.rgb;
	if (cover > 0.01 && mix(style_extra_a.g, style_extra_b.g, part) < 0.5) {
		mound = style_ledge(world_point.xz, part);
	}
	ALBEDO = mix(color, mound, cover);
	METALLIC = metallic * (1.0 - cover);
	ROUGHNESS = mix(rough, 0.8, cover);
	SPECULAR = 0.45;
	AO = mix(orm.r, 1.0, cover);
	AO_LIGHT_AFFECT = 0.4;
	NORMAL_MAP = mix(texture(normal_texture, uv).rgb, texture(snow_normal, world_point.xz * 0.4).rgb, cover);
	NORMAL_MAP_DEPTH = 1.2;
	EMISSION = style_rim(world_point.xz) * outside;
#ifdef RUINED
	// Излом бетона и копоть вокруг дыры. Изнанка стены — сплошной излом.
	float burnt = FRONT_FACING ? smoothstep(0.08, 0.42, ruin) : 1.0;
	float grain = ruin_noise(world_point * 14.0);
	ALBEDO = mix(ALBEDO, vec3(0.12, 0.11, 0.1) * (0.35 + grain * 1.1), burnt * 0.92);
	ROUGHNESS = mix(ROUGHNESS, 0.95, burnt);
	METALLIC *= 1.0 - burnt;
	EMISSION *= 1.0 - burnt;
#endif
}
