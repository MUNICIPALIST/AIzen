// Края экрана краснеют от раны. Когда здоровья мало — бьётся пульс.
shader_type canvas_item;

// Доля потерянного здоровья, когда его уже опасно мало: 0 — всё в порядке.
uniform float danger : hint_range(0.0, 1.0) = 0.0;

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = pow(clamp(length(p * vec2(0.82, 0.9)) * 0.84, 0.0, 1.0), 4.5);
	edge *= 0.85 + 0.3 * noise(UV * vec2(48.0, 27.0));
	// Два толчка подряд, как у сердца.
	float beat = pow(max(sin(TIME * 6.0), 0.0), 6.0) + 0.6 * pow(max(sin(TIME * 6.0 - 0.9), 0.0), 6.0);
	float power = COLOR.a * 1.1 + danger * (0.35 + 0.35 * beat);
	COLOR = vec4(mix(vec3(0.75, 0.02, 0.02), vec3(0.3, 0.0, 0.0), edge), clamp(edge * power, 0.0, 0.92));
}
