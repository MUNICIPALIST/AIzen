// Листва, хвоя, трава: качается на ветру, просвечивает на солнце,
// и у каждого дерева свой оттенок. Стволы сюда не входят.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
#include "map_style.gdshaderinc"

uniform vec3 dark : source_color = vec3(0.03, 0.09, 0.02);
uniform vec3 light : source_color = vec3(0.16, 0.3, 0.05);
// Насколько далеко качается верхушка, метров на метр высоты.
uniform float sway = 0.02;
// До какой высоты растение темнеет к земле.
uniform float tall = 8.0;
// Собственное свечение кончиков: у чужой планеты.
uniform vec3 glow : source_color = vec3(0.0);
// Плоская карточка превращается в веточку: сколько на ней иголок и какой
// они толщины. Ноль — рисуем карточку целиком.
uniform float rows = 0.0;
uniform float fill = 0.45;

varying float shade;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = max(VERTEX.y, 0.0);
	float beat = TIME * 1.3 + place.x * 0.25 + place.z * 0.2;
	VERTEX.x += (sin(beat) + 0.4 * sin(beat * 2.7 + VERTEX.y * 2.0)) * sway * up;
	VERTEX.z += cos(beat * 0.8) * sway * up * 0.7;
	// Лист плоский, а крона круглая: свет считаем по кроне.
	NORMAL = normalize(mix(NORMAL, normalize(vec3(VERTEX.x, 0.6 + tall * 0.05, VERTEX.z)), 0.65));
	shade = clamp(up / tall, 0.0, 1.0) * 0.6 + rain_hash(floor(place.xz * 0.6)).x * 0.25 + rain_hash(VERTEX.xz * 9.0 + VERTEX.y).y * 0.3;
}

void fragment() {
	if (rows > 0.0) {
		float v = abs(UV.y * 2.0 - 1.0);
		float line = UV.x * rows - v * rows * 0.22;
		// Вдали иголки мельче точки экрана: там ветка сплошная, но реже.
		float far = clamp(fwidth(line) * 1.6, 0.0, 1.0);
		float needle = step(abs(fract(line) - 0.5) * 2.0, mix(fill * (1.15 - v * 0.6), 0.8, far));
		float outline = sin(clamp(UV.x * 0.92 + 0.08, 0.0, 1.0) * 3.1416) * 0.98;
		if (v > outline || (needle < 0.5 && v > 0.07)) {
			discard;
		}
	}
	ALBEDO = mix(dark, light, clamp(shade, 0.0, 1.0)) * (1.0 - style_wet * 0.3);
	ROUGHNESS = mix(0.75, 0.4, style_wet);
	SPECULAR = 0.25;
	BACKLIGHT = light * 0.45;
	EMISSION = glow * shade * shade;
}
