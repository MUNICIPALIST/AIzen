// Скалы каньона. Форма лежит в самой сетке, тень и рёбра — в цвете вершин,
// а камень ложится по миру с трёх сторон, крупно и мелко сразу.
shader_type spatial;
#include "res://scenes/defense/map_style.gdshaderinc"

uniform sampler2D detail_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_arh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(0.95, 0.99, 1.05);
uniform float detail_size = 3.2;
uniform float snow : hint_range(0.0, 1.0) = 1.0;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float part = style_part(world_point.xz);
	vec4 style = mix(style_cover_a, style_cover_b, part);
	vec4 stone = mix(style_stone_a, style_stone_b, part);
	vec3 form = normalize(NORMAL);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(form, 0.0)).xyz);
	float shade = COLOR.r;
	float ridge = COLOR.g;

	// Три стороны света: у каждой свой вес, стык короткий и потому незаметен.
	vec3 weight = pow(abs(up), vec3(6.0));
	weight /= weight.x + weight.y + weight.z;
	vec3 p = world_point / detail_size;
	vec3 fine = texture(detail_albedo, p.zy).rgb * weight.x + texture(detail_albedo, p.xz).rgb * weight.y + texture(detail_albedo, p.xy).rgb * weight.z;
	vec3 arh = texture(detail_arh, p.zy).rgb * weight.x + texture(detail_arh, p.xz).rgb * weight.y + texture(detail_arh, p.xy).rgb * weight.z;
	vec2 nx = texture(detail_normal, p.zy).xy * 2.0 - 1.0;
	vec2 ny = texture(detail_normal, p.xz).xy * 2.0 - 1.0;
	vec2 nz = texture(detail_normal, p.xy).xy * 2.0 - 1.0;
	// Те же складки камня, но в пять раз крупнее: издали стена не гладкая.
	vec3 far = p * 0.19;
	vec2 bx = texture(detail_normal, far.zy).xy * 2.0 - 1.0;
	vec2 by = texture(detail_normal, far.xz).xy * 2.0 - 1.0;
	vec2 bz = texture(detail_normal, far.xy).xy * 2.0 - 1.0;
	nx += bx * 1.3;
	ny += by * 0.8;
	nz += bz * 1.3;
	float broad = texture(detail_arh, far.zy).b * weight.x + texture(detail_arh, far.xz).b * weight.y + texture(detail_arh, far.xy).b * weight.z;
	float light = dot(fine, vec3(0.35, 0.5, 0.15));

	// Камень: серый с оттенком стиля, крупные пятна выветривания, светлые рёбра.
	float spots = texture(snow_normal, world_point.xz * 0.031 + world_point.y * 0.043).x;
	vec3 color = mix(vec3(light), fine, 0.3) * 1.0 * tint * stone.rgb;
	color *= mix(0.72, 1.22, smoothstep(0.3, 0.7, spots));
	color *= crisp(detail_albedo, (weight.y > 0.5 ? p.xz : weight.x > weight.z ? p.zy : p.xy) * 3.7, length(VERTEX));
	// Слои породы идут по высоте, в пустыне они ярче.
	// Толщина у слоёв разная, а тянутся они неровно: ровные полосы выглядят нарисованными.
	float along = (world_point.x + world_point.z) * 0.0021;
	float layer = world_point.y * 0.017 + (spots - 0.5) * 0.045;
	float band = texture(snow_normal, vec2(along, layer)).x * 0.6 + texture(snow_normal, vec2(along * 2.7 + 0.4, layer * 3.7)).y * 0.4;
	band = smoothstep(0.38, 0.62, band);
	color *= mix(vec3(1.0), mix(vec3(0.68, 0.56, 0.5), vec3(1.22, 1.13, 1.0), band), 0.12 + stone.a * 0.6);
	// В трещинах темнее, на открытых рёбрах светлее.
	color *= mix(0.42, 1.1, smoothstep(0.1, 0.9, shade)) * mix(0.72, 1.22, broad) * mix(0.8, 1.25, ridge);
	// Подтёки: дождь смывает пыль вниз.
	color *= 1.0 - 0.22 * (1.0 - abs(up.y)) * smoothstep(0.52, 0.66, texture(snow_normal, vec2(world_point.x + world_point.z, world_point.y * 0.12) * 0.23).y);

	// Снег, песок или мох лежат на уступах рваным краем.
	vec3 lumps = texture(snow_normal, world_point.xz * 0.21 + world_point.y * 0.07).xyz * 2.0 - 1.0;
	float height = up.y + lumps.x * 0.5 + (arh.b - 0.5) * 0.4 - (1.0 - shade) * 0.15;
	float cover = smoothstep(0.66, 0.82, height - (1.0 - style.a) * 0.75) * snow;
	vec3 white = texture(snow_albedo, world_point.xz / 5.0).rgb * vec3(0.96, 1.02, 1.12) * style.rgb;
	float own_soil = 1.0 - mix(style_extra_a.g, style_extra_b.g, part);
	white = own_soil > 0.5 ? style_ledge(world_point.xz, part) : white;
	white *= 0.82 + 0.3 * light;

	float rough = clamp(0.62 + arh.g * 0.35, 0.3, 1.0);
	rain_wet(world_point, up.y, 1.0, color, rough);
	ALBEDO = mix(color, white, cover);
	vec3 side = sign(up);
	vec3 push = vec3(0.0, nx.y, nx.x) * weight.x + vec3(ny.x, 0.0, -ny.y) * weight.y + vec3(nz.x, nz.y, 0.0) * weight.z;
	vec3 world_normal = normalize(up + push * mix(0.75, 0.25, cover));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	AO = mix(shade * mix(1.0, arh.r, 0.6), 1.0, cover * 0.5);
	AO_LIGHT_AFFECT = 0.45;
	// Подножие подсвечено лавой или грибницей.
	vec4 veins = mix(style_glow_a, style_glow_b, part);
	EMISSION = veins.rgb * veins.a * smoothstep(1.3, 0.0, world_point.y + lumps.x) * (0.25 + light) * 0.3 * snow;
	ROUGHNESS = mix(rough, 0.82, cover);
	SPECULAR = 0.35;
}
