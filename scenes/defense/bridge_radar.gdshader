shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 points[40];
uniform int count = 0;

float ring(float r, float at) {
	return smoothstep(0.014, 0.0, abs(r - at));
}

void fragment() {
	// Плашка шире, чем выше: круг радара в середине, по бокам шкалы.
	vec2 p = (UV - 0.5) * vec2(2.0 * 1.5 / 0.62, 2.0);
	float r = length(p);
	float inside = step(r, 0.97);
	float light = ring(r, 0.95) + ring(r, 0.62) * 0.5 + ring(r, 0.3) * 0.5;
	light += inside * (smoothstep(0.008, 0.0, abs(p.x)) + smoothstep(0.008, 0.0, abs(p.y))) * 0.25;
	// Бегущий луч.
	float turn = fract((atan(p.y, p.x) / TAU) - TIME * 0.35);
	light += inside * pow(turn, 6.0) * 0.45;
	// Вид командира смотрит вверх.
	float cone = step(abs(atan(p.x, -p.y)), 0.6) * inside * 0.12;
	vec3 color = vec3(0.15, 0.65, 1.0) * (light + cone + 0.05);
	for (int i = 0; i < count; i++) {
		float dot_size = 0.03 * points[i].z;
		color += vec3(1.0, 0.22, 0.08) * smoothstep(dot_size, dot_size * 0.4, length(p - points[i].xy)) * inside * 1.6;
	}
	float bars = step(1.15, abs(p.x)) * step(abs(p.x), 2.3) * step(0.35, fract(p.y * 5.0));
	float amount = fract(sin(floor(p.y * 5.0) * 12.9 + sign(p.x) * 3.1) * 43.7 + sin(TIME * 0.7 + floor(p.y * 5.0)) * 0.12);
	color += vec3(0.1, 0.45, 0.7) * bars * step((abs(p.x) - 1.15) / 1.15, amount) * 0.7 * step(abs(p.y), 0.9);
	color *= 0.9 + 0.1 * sin(UV.y * 220.0);
	ALBEDO = color * 0.9;
}
