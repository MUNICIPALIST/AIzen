// Стиль карты: снег, военная база, пустыня или город. Числа одни на все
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
// Свечение: цвет и сила неоновых полос.
global uniform vec4 style_glow_a;
global uniform vec4 style_glow_b;
// Лужи, искры на снегу, яркость дорог.
global uniform vec4 style_extra_a;
global uniform vec4 style_extra_b;
global uniform float style_front;

float style_edge(vec2 p) {
	float ragged = sin(p.x * 0.9 + sin(p.y * 0.7) * 2.0) * 0.8 + sin(p.y * 1.7 + p.x * 0.6) * 0.5;
	return style_front - length(p) + ragged;
}

// 0 — ещё прежний стиль, 1 — уже новый.
float style_part(vec2 p) {
	return smoothstep(-1.2, 1.2, style_edge(p));
}

// Светящаяся кромка круга.
vec3 style_rim(vec2 p) {
	float edge = style_edge(p);
	return style_glow_b.rgb * (smoothstep(1.6, 0.0, abs(edge)) * 1.5 + smoothstep(0.3, 0.0, abs(edge)) * 5.0) * step(0.5, style_front) * smoothstep(150.0, 115.0, style_front);
}
