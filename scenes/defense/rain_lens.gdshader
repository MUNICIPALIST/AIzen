// Капли на стекле камеры. Каждая искажает картинку за собой, как линза.
// Середина экрана всегда чистая: целиться капли не мешают.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7778;

vec3 hash3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.103, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// Сдвиг картинки внутри капли и сама капля в z.
vec3 drops(vec2 uv, float cells, float share) {
	vec2 grid = uv * cells;
	vec2 cell = floor(grid);
	vec3 n = hash3(cell + cells);
	float beat = TIME * (0.09 + n.x * 0.1) + n.y * 9.0;
	vec3 m = hash3(cell + floor(beat) * 7.0 + cells * 3.0);
	float age = fract(beat);
	if (m.z > share) {
		return vec3(0.0);
	}
	vec2 centre = 0.3 + 0.4 * m.xy;
	// Крупная капля сначала держится, потом стекает.
	centre.y += smoothstep(0.55, 1.0, age) * 0.22;
	vec2 to = (fract(grid) - centre) * vec2(1.0, 0.82);
	float size = (0.07 + 0.13 * n.z) * smoothstep(0.0, 0.03, age) * smoothstep(1.0, 0.6, age);
	float inside = smoothstep(size, size * 0.72, length(to));
	return vec3(to / max(size, 0.001) * inside, inside);
}

void fragment() {
	vec2 centre = (SCREEN_UV - 0.5) * vec2(aspect, 1.0);
	float edge = smoothstep(0.24, 0.62, length(centre));
	if (edge * amount < 0.01) {
		discard;
	}
	vec2 uv = SCREEN_UV * vec2(aspect, 1.0);
	vec3 a = drops(uv, 7.0, 0.42 * amount * edge);
	vec3 b = drops(uv + 0.37, 17.0, 0.4 * amount * edge);
	vec3 sum = a.z > 0.01 ? a : b;
	if (sum.z < 0.01) {
		discard;
	}
	vec3 seen = textureLod(screen_texture, SCREEN_UV - sum.xy * vec2(0.035, 0.06), 0.0).rgb;
	// Верх капли темнее, снизу блик.
	seen *= 0.92 + 0.22 * sum.y;
	seen += smoothstep(0.5, 0.75, dot(sum.xy, vec2(-0.55, -0.75))) * 0.1;
	COLOR = vec4(seen, sum.z * edge * 0.9);
}
