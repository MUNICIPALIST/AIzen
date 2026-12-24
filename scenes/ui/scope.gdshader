shader_type canvas_item;
// Вид в окуляр ×4 и ×8: чёрный тубус, мягкая тень по краю и сетка.

uniform float aspect = 1.78;
uniform float power = 0.0;
uniform float pixel = 0.001;
uniform bool is_sniper = false;
uniform vec2 shift = vec2(0.0);

float line(float distance_to_line, float width) {
	return 1.0 - smoothstep(width * 0.5, width * 0.5 + pixel, abs(distance_to_line));
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float d = length(p);
	float radius = 0.46;
	float tube = smoothstep(radius - pixel, radius + pixel, d);
	// Глаз чуть сместился — тень наползает с той стороны, как в настоящей оптике.
	float shade = smoothstep(radius * 0.74, radius * 1.02, length(p - shift)) * 0.9;
	float rim = smoothstep(0.012, 0.0, abs(d - radius)) * 0.35;

	float mark = 0.0;
	float gap = is_sniper ? 0.012 : 0.02;
	float thin = is_sniper ? 1.6 * pixel : 2.2 * pixel;
	float far = is_sniper ? 0.2 : 0.13;
	// Тонкие линии у центра, толстые дальше.
	mark = max(mark, line(p.y, thin) * step(gap, abs(p.x)));
	mark = max(mark, line(p.x, thin) * step(gap, abs(p.y)));
	mark = max(mark, line(p.y, 7.0 * pixel) * step(far, abs(p.x)));
	mark = max(mark, line(p.x, 7.0 * pixel) * step(far, p.y));
	// Деления: по ним удобно брать упреждение.
	float step_size = is_sniper ? 0.028 : 0.032;
	vec2 cell = abs(fract(p / step_size + 0.5) - 0.5) * step_size;
	float tick = is_sniper ? 0.006 : 0.009;
	mark = max(mark, (1.0 - smoothstep(pixel, 2.0 * pixel, cell.x)) * step(abs(p.y), tick) * step(gap, abs(p.x)) * step(abs(p.x), far));
	mark = max(mark, (1.0 - smoothstep(pixel, 2.0 * pixel, cell.y)) * step(abs(p.x), tick) * step(gap, p.y) * step(p.y, far));
	float dot_mark = 1.0 - smoothstep(2.0 * pixel, 3.5 * pixel, d);

	vec3 color = vec3(0.0);
	float alpha = max(tube, shade);
	color = mix(color, vec3(0.25, 0.6, 0.8), rim * (1.0 - tube));
	alpha = max(alpha, mark * 0.92 * (1.0 - tube));
	color = mix(color, vec3(1.0, 0.15, 0.1), dot_mark);
	alpha = max(alpha, dot_mark);
	COLOR = vec4(color, alpha * power);
}
