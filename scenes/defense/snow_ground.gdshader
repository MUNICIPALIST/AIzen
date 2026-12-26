// Земля карты: снег, песок, грязь или асфальт, а на дорогах виден бетон.
// Где дороги, говорит картинка lanes: белое — расчищено.
shader_type spatial;
#include "map_style.gdshaderinc"

uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Снежное поле с высоты: крупные пятна и заструги.
uniform sampler2D snow_field : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Красный — тени в порах, зелёный — шероховатость, синий — высота.
uniform sampler2D road_arh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lanes : filter_linear, repeat_disable;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
// Прямоугольник карты в мире: левый верхний угол и размер.
uniform vec4 area = vec4(-36.5, -52.5, 73.0, 105.0);
// Разметка вокруг реактора: радиус кольца, ноль — без разметки.
uniform float ring = 0.0;
// До какого расстояния от базы идут колеи и стрелки.
uniform float road_end = 41.0;
// Сколько на дорогах замёрзших луж: зависит от качества картинки.
uniform float wet : hint_range(0.0, 1.0) = 0.5;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

float spark(vec2 p) {
	vec2 cell = floor(p);
	vec3 h = fract(sin(vec3(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)), dot(cell, vec2(419.2, 371.9)))) * 43758.5453);
	return step(0.985, h.x) * smoothstep(0.35, 0.05, length(fract(p) - 0.25 - h.yz * 0.5));
}

void fragment() {
	vec2 p = world_point.xz;
	float part = style_part(p);
	vec4 cover = mix(style_cover_a, style_cover_b, part);
	vec4 earth = mix(style_ground_a, style_ground_b, part);
	vec4 extra = mix(style_extra_a, style_extra_b, part);
	vec4 veins = mix(style_glow_a, style_glow_b, part);
	float sand = mix(style_stone_a.a, style_stone_b.a, part);
	float lane = texture(lanes, (p - area.xy) / area.zw).r;
	float broad = texture(noise_texture, p * 0.021 + 0.3).r;
	float middle = texture(noise_texture, p * 0.09).r;
	float small = texture(noise_texture, p * 0.41).r;
	float patches = middle * 0.65 + small * 0.35;
	// Свой грунт есть у всех стилей, кроме снега: у снега искры, extra.g.
	float soil = 1.0 - extra.g;
	vec4 dust = vec4(0.0);
	vec4 relief = vec4(0.5, 0.5, 0.9, 1.0);
	if (soil > 0.01) {
		style_soil(p, part, dust, relief);
		// Крупные пятна: где-то суше и светлее, где-то темнее.
		dust.rgb *= mix(vec3(0.66, 0.68, 0.7), vec3(1.18, 1.14, 1.08), smoothstep(0.28, 0.72, broad * 0.7 + middle * 0.3));
	}
	float bare = lane * 0.75 + (patches - 0.5) * 1.1 + 0.08;
	// Снег держится в ямках бетона, а с бугорков его сдувает.
	vec3 arh = texture(road_arh, p / 5.0).rgb;
	float road = smoothstep(0.47, 0.56, bare + (arh.b - 0.5) * 0.16 + earth.a * 1.6 - (dust.a - 0.45) * 0.3 * soil);
	// Между бетоном и чистым снегом — серая каша, раскатанная машинами.
	float slush = smoothstep(0.2, 0.5, bare) * (1.0 - road);

	// Наметённые гребни: свет ложится на них полосами.
	float wave = p.x * 0.55 + p.y * 1.5 + middle * 9.0 + broad * 14.0;
	float drift = sin(wave) * 0.5 + 0.5;
	vec2 slope = vec2(0.34, 0.94) * cos(wave) * 0.2 * (1.0 - road) * (1.0 - slush) * (1.0 - soil * 0.75);

	// Песок: крупные гребни пологие, по ним мелкая рябь от ветра.
	float ripple = p.x * 5.2 + p.y * 9.4 + middle * 24.0 + small * 5.0;
	slope = slope * (1.0 + sand * 0.4) + vec2(0.48, 0.87) * cos(ripple) * 0.2 * sand * (1.0 - road) * (1.0 - soil * 0.7) * (1.0 - smoothstep(16.0, 45.0, length(VERTEX)));

	// Два размера вместе прячут повторы рисунка.
	vec3 snow = mix(texture(snow_albedo, p / 5.0).rgb, texture(snow_albedo, p / 17.0).rgb, 0.4);
	snow *= 0.82 + 0.36 * texture(snow_field, p / 31.0).g;
	vec3 shade = mix(vec3(0.74, 0.84, 1.02), vec3(1.0, 1.03, 1.08), smoothstep(0.25, 0.7, broad * 0.55 + drift * 0.45));
	snow *= mix(shade, vec3(dot(shade, vec3(0.33))) * vec3(1.0, 0.94, 0.88), sand) * cover.rgb;
	// Где покрова мало, видна земля: камешки, комья, тёмные сырые пятна.
	vec3 dirt_a = texture(road_albedo, p / 2.7).rgb;
	vec3 dirt = earth.rgb * (0.45 + dot(dirt_a, vec3(0.5, 0.9, 0.2))) * mix(0.62, 1.25, smoothstep(0.3, 0.68, broad * 0.5 + small * 0.5));
	float bald = (1.0 - smoothstep(cover.a - 0.09, cover.a + 0.07, 1.0 - clamp((patches - 0.3) * 2.5, 0.0, 1.0) - (dirt_a.g - 0.3) * 0.25)) ;
	bald = (1.0 - bald) * step(cover.a, 0.98) * (1.0 - road);
	snow = mix(snow, dirt, bald);
	snow = mix(snow, earth.rgb * (0.7 + small * 0.6), slush * 0.8);

	// Под колёсами земля утоптана и темнее.
	snow = mix(snow, dust.rgb * mix(1.0, 0.74, slush), soil);
	bald *= 1.0 - soil;

	// Колеи: машины ездят по дорогам от базы к воротам.
	float rut = 0.0;
	if (ring > 0.0) {
		float r0 = length(p);
		float a0 = atan(p.y, p.x);
		float across = (fract(a0 / 1.0471976) - 0.5) * 1.0471976 * r0 + sin(r0 * 0.21) * 0.35;
		float wheel = smoothstep(0.24, 0.17, abs(abs(across) - 1.35));
		float tread = smoothstep(0.2, 0.5, abs(fract(r0 * 3.2 + abs(fract(across * 4.0) - 0.5)) - 0.5));
		rut = wheel * smoothstep(ring + 1.0, ring + 4.0, r0) * smoothstep(road_end, road_end - 5.0, r0) * smoothstep(0.3, 0.55, broad * 0.4 + patches * 0.6 + 0.1);
		snow = mix(snow, mix(earth.rgb * 0.9, dust.rgb * 0.6, soil) * (0.75 + tread * 0.5), rut * 0.7);
	}
	vec3 stone = texture(road_albedo, p / 5.0).rgb;
	vec3 asphalt = mix(vec3(dot(stone, vec3(0.3, 0.6, 0.1))), stone, 0.4) * mix(vec3(0.62, 0.66, 0.74), vec3(1.25, 1.28, 1.34), smoothstep(0.3, 0.7, broad));
	asphalt *= extra.b;
	// Песок наметает и на дороги.
	asphalt = mix(asphalt, mix(cover.rgb * 0.62, dust.rgb, soil), sand * smoothstep(0.42, 0.66, small * 0.5 + broad * 0.5) * 0.75);
	// Влажные следы шин на бетоне.
	asphalt *= 1.0 - rut * 0.35;
	// Стыки плит и тёмные пятна масла.
	vec2 slab = abs(fract(p / 4.0) - 0.5);
	float joint = smoothstep(0.488, 0.496, max(slab.x, slab.y));
	asphalt *= 1.0 - joint * 0.65;
	asphalt *= mix(1.0, 0.45, smoothstep(0.66, 0.74, texture(noise_texture, p * 0.17 + 0.61).r));
	if (ring > 0.0) {
		float r = length(p);
		float angle = atan(p.y, p.x);
		float worn = smoothstep(0.32, 0.5, small * 0.6 + arh.g * 0.4);
		// Предупреждающее кольцо: косые жёлтые полосы.
		float band = step(abs(r - ring), 0.42);
		float hatch = step(0.5, fract(angle * ring * 0.8 + r * 0.9));
		asphalt = mix(asphalt, mix(vec3(0.03), vec3(0.72, 0.42, 0.05), hatch), band * worn * 0.85);
		// Стрелки к воротам на шести дорогах.
		float turn = (fract(angle / 1.0471976) - 0.5) * 1.0471976 * r;
		float along = fract(r / 7.0) * 7.0 - 2.0;
		float arrow = step(abs(turn), 0.95) * step(abs(along - abs(turn) * 0.9), 0.24) * step(ring + 3.0, r) * step(r, road_end - 3.0);
		asphalt = mix(asphalt, vec3(0.62, 0.64, 0.66), arrow * worn * 0.7);
	}

	ALBEDO = mix(snow, asphalt, road) * mix(crisp(road_albedo, p * 0.93, length(VERTEX) * 1.3), 1.0, soil * (1.0 - road));
	vec3 normal = mix(mix(texture(snow_normal, p / 5.0).rgb, vec3(relief.xy, 1.0), soil), texture(road_normal, p / 5.0).rgb, road);
	normal = mix(normal, texture(road_normal, p / 2.7).rgb, bald);
	normal.xy += slope;
	// Местами на бетоне лёд, он блестит.
	float puddle = wet * extra.r;
	float ice = smoothstep(0.6 - puddle * 0.1, 0.65 - puddle * 0.1, middle * 0.85 + small * 0.15) * road * step(0.01, extra.r);
	// Дождь: лужи растут, вода собирается в ямках бетона и в колеях.
	float close = 1.0 - smoothstep(14.0, 30.0, length(VERTEX));
	float film = 0.0;
	if (style_wet > 0.01) {
		float low = middle * 0.7 + small * 0.2 + (0.5 - arh.b) * 0.22 + rut * 0.1 + joint * road * 0.05;
		float edge = 0.62 - style_wet * 0.13;
		ice = max(ice, smoothstep(edge, edge + 0.05, low) * style_wet * (1.0 - sand));
		film = style_wet * (1.0 - ice);
	}
	// Лёд ровный: неровности бетона под ним не видны, а сам он темнее.
	normal = mix(normal, vec3(0.5, 0.5, 1.0), max(ice * 0.95, film * 0.35 * road));
	if (style_rain > 0.01 && close > 0.0) {
		// Круги от капель: в лужах чёткие, на мокром бетоне едва видны.
		vec2 rings = rain_rings(p) * close;
		normal.xy += vec2(rings.x, -rings.y) * (ice * 0.3 + film * 0.07);
	}
	ALBEDO *= mix(vec3(1.0), vec3(0.5, 0.56, 0.62), ice);
	ALBEDO *= 1.0 - film * 0.38;
	AO = mix(mix(1.0, relief.a, soil), arh.r, road * (1.0 - ice));
	AO = mix(AO, 1.0, ice);
	AO_LIGHT_AFFECT = 0.4 * soil;
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = 1.3;
	// Мокрый асфальт блестит и между лужами.
	ROUGHNESS = mix(mix(mix(mix(0.82, 0.45, slush * (1.0 - sand)), relief.b, soil), arh.g * (1.0 - earth.a * 0.45), road), 0.06, ice);
	ROUGHNESS = mix(ROUGHNESS, mix(0.42, 0.2 + arh.g * 0.16, road), film);
	SPECULAR = mix(0.4, 0.55, max(ice, film) * style_wet);
	// Искры на чистом снегу, только вблизи.
	float near = 1.0 - smoothstep(6.0, 20.0, length(VERTEX));
	EMISSION = vec3(0.8, 0.9, 1.0) * spark(p * 26.0 + floor(VIEW.xz * 3.0)) * near * (1.0 - road) * (1.0 - slush) * (1.0 - bald) * 0.8 * extra.g;
	if (veins.a > 0.01) {
		vec2 crack = style_cracks(noise_texture, p) * (1.0 - road * 0.9) * veins.a;
		// Вокруг трещины спёкшаяся тёмная корка.
		ALBEDO *= 1.0 - crack.y * 0.75;
		EMISSION += veins.rgb * (crack.x * 3.2 + crack.y * crack.y * 0.35);
	}
	EMISSION += style_rim(p);
}
