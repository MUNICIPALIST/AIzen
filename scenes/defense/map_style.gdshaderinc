// Стиль карты: снег, военная база, пустыня, лес, вулкан
// или чужая планета. Числа одни на все
// материалы, их меняет map_style.gd. Набор a — прежний стиль, b — новый.
// Новый расходится от середины карты кругом, style_front — радиус круга.

// Чем припорошены вещи: цвет и сколько его.
global uniform vec4 style_cover_a;
global uniform vec4 style_cover_b;
// Цвет скал и сила песчаной ряби.
global uniform vec4 style_stone_a;
global uniform vec4 style_stone_b;
// Голая земля и доля замощённого.
global uniform vec4 style_ground_a;
global uniform vec4 style_ground_b;
// Краска построек и насколько она меняет свой цвет.
global uniform vec4 style_paint_a;
global uniform vec4 style_paint_b;
// Свечение: цвет кристаллов и трещин в земле, четвёртое число — сила трещин.
global uniform vec4 style_glow_a;
global uniform vec4 style_glow_b;
// Лужи, искры на снегу, яркость дорог.
global uniform vec4 style_extra_a;
global uniform vec4 style_extra_b;
// Грунт стиля: снимок (в четвёртом числе высота) и рельеф: наклон, шероховатость,
// тени. Плитка 4 на 4 метра, делает её deploy/soil/soil.py. У снега своего нет.
global uniform sampler2D style_soil_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform sampler2D style_soil_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform sampler2D style_relief_a : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform sampler2D style_relief_b : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float style_front;
// Насколько карта промокла и сильно ли льёт прямо сейчас, см. rain.gd.
global uniform float style_wet;
global uniform float style_rain;

float style_edge(vec2 p) {
	float ragged = sin(p.x * 0.9 + sin(p.y * 0.7) * 2.0) * 0.8 + sin(p.y * 1.7 + p.x * 0.6) * 0.5;
	return style_front - length(p) + ragged;
}

// 0 — ещё прежний стиль, 1 — уже новый.
float style_part(vec2 p) {
	return smoothstep(-1.2, 1.2, style_edge(p));
}

// Светящиеся трещины: лава вулкана или нити грибницы. p — метры, x — сама
// трещина, y — отсвет вокруг.
vec2 style_cracks(sampler2D image, vec2 p) {
	float wide = textureLod(image, p * 0.045 + 0.13, 1.0).r;
	float fine = textureLod(image, p * 0.17 + wide * 0.25, 1.0).r;
	float away = abs(wide + (fine - 0.5) * 0.4 - 0.5);
	float beat = 0.75 + 0.25 * sin(TIME * 0.9 + wide * 20.0);
	// Трещины собраны в поля, между ними чистая земля.
	float field = smoothstep(0.46, 0.6, textureLod(image, p * 0.013 + 0.4, 0.0).r);
	return field * vec2(smoothstep(0.022, 0.004, away) * beat, smoothstep(0.09, 0.0, away));
}

// Светящаяся кромка круга.
vec3 style_rim(vec2 p) {
	float edge = style_edge(p);
	return style_glow_b.rgb * (smoothstep(1.6, 0.0, abs(edge)) * 1.5 + smoothstep(0.3, 0.0, abs(edge)) * 5.0) * step(0.5, style_front) * smoothstep(200.0, 178.0, style_front);
}

vec3 rain_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.103, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// Круги от капель: наклон воды в точке. p — метры.
vec2 rain_rings(vec2 p) {
	vec2 slope = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		vec2 grid = p * (2.5 + float(i) * 0.95) + float(i) * 5.3;
		vec2 cell = floor(grid);
		float beat = TIME * (1.15 + float(i) * 0.2) + rain_hash(cell).x * 7.0;
		vec3 n = rain_hash(cell + floor(beat) * 3.7);
		float age = fract(beat);
		vec2 to = fract(grid) - 0.32 - n.xy * 0.36;
		float r = length(to);
		float wave = (r - age * 0.34) * 34.0;
		slope += to / max(r, 0.01) * sin(wave) * exp(-wave * wave * 0.09) * (1.0 - age) * (1.0 - age) * smoothstep(0.38, 0.28, r) * step(n.z, 0.35 + style_rain * 0.65);
	}
	return slope * smoothstep(0.0, 0.15, style_rain);
}

// Вода стекает по стене струйками. p.x — вдоль стены, p.y — вверх, метры.
float rain_runs(vec2 p) {
	float side = p.x * 7.0 + sin(p.y * 3.1 + floor(p.x * 7.0)) * 0.22;
	vec3 n = rain_hash(vec2(floor(side), 4.0));
	float fall = fract(p.y * (0.22 + n.x * 0.2) + TIME * (0.16 + n.y * 0.3) + n.z);
	return smoothstep(0.5, 0.15, abs(fract(side) - 0.5)) * smoothstep(0.0, 0.08, fall) * smoothstep(0.75, 0.08, fall) * step(0.45, n.z);
}

// Мокрая вещь темнее и блестит. up — насколько поверхность смотрит вверх.
void rain_wet(vec3 point, float up, float outside, inout vec3 color, inout float rough) {
	if (style_wet < 0.01) {
		return;
	}
	float wet = style_wet * outside * smoothstep(-0.7, 0.1, up);
	float runs = up < 0.6 ? rain_runs(vec2(point.x + point.z, point.y)) * style_rain : 0.0;
	color *= mix(1.0, 0.62 - runs * 0.12, wet);
	rough = mix(rough, mix(0.34, 0.14, smoothstep(0.5, 0.9, up)) - runs * 0.2 + rough * 0.12, wet * 0.85);
}

// Мелкий рисунок вблизи: снимок ещё раз, но в несколько раз мельче. Без него
// стена в метре от глаз выглядит размытой. away — расстояние до камеры.
float crisp(sampler2D image, vec2 uv, float away) {
	float near = 1.0 - smoothstep(6.0, 18.0, away);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	if (near <= 0.0) {
		return 1.0;
	}
	vec3 weight = vec3(0.3, 0.6, 0.1);
	float sharp = dot(textureGrad(image, uv, dx, dy).rgb, weight);
	float soft = dot(textureLod(image, uv, 7.0).rgb, weight);
	return mix(1.0, clamp(sharp / max(soft, 0.02), 0.4, 1.8), near * 0.6);
}

float grain_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rain_hash(cell).x, rain_hash(cell + vec2(1.0, 0.0)).x, f.x), mix(rain_hash(cell + vec2(0.0, 1.0)).x, rain_hash(cell + vec2(1.0, 1.0)).x, f.x), f.y);
}

// То же для металла и бетона со швами: зерно и царапины без рисунка плит. p — метры.
float grit(vec2 p, float away) {
	float near = 1.0 - smoothstep(4.0, 11.0, away);
	if (near <= 0.0) {
		return 1.0;
	}
	float speck = grain_noise(p * 95.0) * 0.6 + grain_noise(p * 37.0) * 0.4;
	float scratch = smoothstep(0.72, 0.95, grain_noise(vec2(p.x * 6.0 + p.y * 2.0, p.y * 140.0 - p.x * 45.0)));
	return 1.0 + near * ((speck - 0.5) * 0.3 + scratch * 0.12);
}

// Грунт в точке. Второй снимок повёрнут и крупнее, они сменяют друг друга
// пятнами: поэтому повторов плитки не видно. p — метры.
void style_soil(vec2 p, float part, out vec4 color, out vec4 relief) {
	vec2 near = p / 4.0;
	vec2 wide = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) / 5.6 + 0.37;
	vec2 dx = dFdx(near);
	vec2 dy = dFdy(near);
	vec2 wx = dFdx(wide);
	vec2 wy = dFdy(wide);
	vec4 one;
	vec4 two;
	vec4 slope;
	vec4 turned;
	if (part < 0.5) {
		one = textureGrad(style_soil_a, near, dx, dy);
		two = textureGrad(style_soil_a, wide, wx, wy);
		slope = textureGrad(style_relief_a, near, dx, dy);
		turned = textureGrad(style_relief_a, wide, wx, wy);
	} else {
		one = textureGrad(style_soil_b, near, dx, dy);
		two = textureGrad(style_soil_b, wide, wx, wy);
		slope = textureGrad(style_relief_b, near, dx, dy);
		turned = textureGrad(style_relief_b, wide, wx, wy);
	}
	// Выше тот, у кого в этом месте камень или комок: стык идёт по ним.
	float mask = grain_noise(p * 0.16) * 0.7 + grain_noise(p * 0.47 + 9.0) * 0.3;
	float blend = smoothstep(-0.09, 0.09, (mask - 0.5) * 1.5 + (two.a - one.a) * 0.45);
	vec2 back = turned.xy * 2.0 - 1.0;
	turned.xy = vec2(back.x * 0.8 - back.y * 0.6, back.x * 0.6 + back.y * 0.8) * 0.5 + 0.5;
	color = mix(one, two, blend);
	relief = mix(slope, turned, blend);
}

// То же для уступов скал: одного снимка хватает.
vec3 style_ledge(vec2 p, float part) {
	vec2 uv = p / 4.0;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	return part < 0.5 ? textureGrad(style_soil_a, uv, dx, dy).rgb : textureGrad(style_soil_b, uv, dx, dy).rgb;
}
