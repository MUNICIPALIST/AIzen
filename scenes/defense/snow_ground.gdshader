// Земля снежной базы: снег, а на дорогах сквозь него виден бетон.
// Где дороги, говорит картинка lanes: белое — расчищено.
shader_type spatial;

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
	float lane = texture(lanes, (p - area.xy) / area.zw).r;
	float broad = texture(noise_texture, p * 0.021 + 0.3).r;
	float middle = texture(noise_texture, p * 0.09).r;
	float small = texture(noise_texture, p * 0.41).r;
	float patches = middle * 0.65 + small * 0.35;
	float bare = lane * 0.75 + (patches - 0.5) * 1.1 + 0.08;
	// Снег держится в ямках бетона, а с бугорков его сдувает.
	vec3 arh = texture(road_arh, p / 5.0).rgb;
	float road = smoothstep(0.47, 0.56, bare + (arh.b - 0.5) * 0.16);
	// Между бетоном и чистым снегом — серая каша, раскатанная машинами.
	float slush = smoothstep(0.2, 0.5, bare) * (1.0 - road);

	// Наметённые гребни: свет ложится на них полосами.
	float wave = p.x * 0.55 + p.y * 1.5 + middle * 9.0 + broad * 14.0;
	float drift = sin(wave) * 0.5 + 0.5;
	vec2 slope = vec2(0.34, 0.94) * cos(wave) * 0.2 * (1.0 - road) * (1.0 - slush);

	// Два размера вместе прячут повторы рисунка.
	vec3 snow = mix(texture(snow_albedo, p / 5.0).rgb, texture(snow_albedo, p / 17.0).rgb, 0.4);
	snow *= 0.82 + 0.36 * texture(snow_field, p / 31.0).g;
	snow *= mix(vec3(0.74, 0.84, 1.02), vec3(1.0, 1.03, 1.08), smoothstep(0.25, 0.7, broad * 0.55 + drift * 0.45));
	snow = mix(snow, vec3(0.33, 0.35, 0.38) * (0.7 + small * 0.6), slush * 0.8);

	// Колеи: машины ездят по дорогам от базы к воротам.
	float rut = 0.0;
	if (ring > 0.0) {
		float r0 = length(p);
		float a0 = atan(p.y, p.x);
		float across = (fract(a0 / 1.0471976) - 0.5) * 1.0471976 * r0 + sin(r0 * 0.21) * 0.35;
		float wheel = smoothstep(0.24, 0.17, abs(abs(across) - 1.35));
		float tread = smoothstep(0.2, 0.5, abs(fract(r0 * 3.2 + abs(fract(across * 4.0) - 0.5)) - 0.5));
		rut = wheel * smoothstep(ring + 1.0, ring + 4.0, r0) * smoothstep(41.0, 36.0, r0) * smoothstep(0.3, 0.55, broad * 0.4 + patches * 0.6 + 0.1);
		snow = mix(snow, vec3(0.3, 0.33, 0.38) * (0.75 + tread * 0.5), rut * 0.7);
	}
	vec3 stone = texture(road_albedo, p / 5.0).rgb;
	vec3 asphalt = mix(vec3(dot(stone, vec3(0.3, 0.6, 0.1))), stone, 0.4) * mix(vec3(0.62, 0.66, 0.74), vec3(1.25, 1.28, 1.34), smoothstep(0.3, 0.7, broad));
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
		float arrow = step(abs(turn), 0.95) * step(abs(along - abs(turn) * 0.9), 0.24) * step(ring + 3.0, r) * step(r, 38.0);
		asphalt = mix(asphalt, vec3(0.62, 0.64, 0.66), arrow * worn * 0.7);
	}

	ALBEDO = mix(snow, asphalt, road);
	vec3 normal = mix(texture(snow_normal, p / 5.0).rgb, texture(road_normal, p / 5.0).rgb, road);
	normal.xy += slope;
	// Местами на бетоне лёд, он блестит.
	float ice = smoothstep(0.6 - wet * 0.1, 0.65 - wet * 0.1, middle * 0.85 + small * 0.15) * road;
	// Лёд ровный: неровности бетона под ним не видны, а сам он темнее.
	normal = mix(normal, vec3(0.5, 0.5, 1.0), ice * 0.9);
	ALBEDO *= mix(vec3(1.0), vec3(0.5, 0.56, 0.62), ice);
	AO = mix(1.0, arh.r, road * (1.0 - ice));
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = mix(mix(mix(0.82, 0.45, slush), arh.g, road), 0.06, ice);
	SPECULAR = 0.4;
	// Искры на чистом снегу, только вблизи.
	float near = 1.0 - smoothstep(6.0, 20.0, length(VERTEX));
	EMISSION = vec3(0.8, 0.9, 1.0) * spark(p * 26.0 + floor(VIEW.xz * 3.0)) * near * (1.0 - road) * (1.0 - slush) * 0.8;
}
