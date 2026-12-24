// Поле внутри портала: закрученная энергия, ярче к краям.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

instance uniform float power = 1.0;

float wave(vec2 p) {
	return sin(p.x * 3.0 + sin(p.y * 2.3 + TIME * 1.3)) * 0.5 + 0.5;
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float a = atan(p.y, p.x);
	float swirl = wave(vec2(a * 2.0 + r * 7.0 - TIME * 2.2, r * 9.0 + TIME * 1.6));
	swirl *= wave(vec2(a * 3.0 - r * 11.0 - TIME * 1.1, r * 5.0));
	float rim = smoothstep(0.55, 1.0, r);
	float glow = swirl * 0.9 + rim * 1.6 + 0.12;
	ALBEDO = mix(vec3(0.5, 0.01, 0.02), vec3(1.0, 0.32, 0.1), clamp(glow, 0.0, 1.0)) * (0.5 + glow * 2.2);
	ALPHA = clamp((0.45 + glow) * power, 0.0, 0.96);
}
