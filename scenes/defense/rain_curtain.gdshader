// Дождь вдалеке: косые нити на стенках широкой трубы вокруг камеры.
// Порывы ветра бегут по ним волнами. Дома и скалы ближе трубы её закрывают.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, unshaded;

uniform vec3 color : source_color = vec3(0.6, 0.7, 0.9);
uniform float amount = 0.0;
uniform float columns = 260.0;
uniform float rows = 5.0;
uniform float speed = 2.6;
uniform float slant = 0.03;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.103));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float threads(vec2 uv, float seed) {
	float column = floor(uv.x);
	float n = hash(vec2(mod(column, 4096.0), seed));
	float fall = uv.y - TIME * speed * (0.8 + n * 0.5) + n * 17.0;
	float cell = hash(vec2(column + 3.0, floor(fall) + seed));
	float part = fract(fall);
	float across = 1.0 - abs(fract(uv.x) * 2.0 - 1.0);
	return step(0.45, cell) * smoothstep(0.0, 0.5, part) * smoothstep(1.0, 0.9, part) * across * (0.4 + cell * 0.6);
}

void fragment() {
	vec2 uv = vec2((UV.x + UV.y * slant) * columns, UV.y * rows);
	float shape = threads(uv, 1.0) + threads(uv * vec2(1.7, 1.3) + 9.0, 5.0) * 0.7;
	float turn = UV.x * 6.2831853;
	float gust = 0.6 + 0.4 * sin(turn * 3.0 + TIME * 0.7 + sin(turn * 2.0 - TIME * 0.4) * 1.5);
	ALBEDO = color;
	ALPHA = shape * gust * amount * smoothstep(0.02, 0.25, UV.y) * smoothstep(0.98, 0.7, UV.y);
}
