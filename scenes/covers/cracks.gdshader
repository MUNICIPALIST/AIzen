shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// Трещины и копоть поверх побитого укрытия. Рисунок привязан к миру.
varying vec3 place;
varying vec3 side;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = place * 1.7;
	vec3 cell = floor(p);
	float near1 = 9.0;
	float near2 = 9.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 c = vec3(float(x), float(y), float(z));
		float d = length(c + hash3(cell + c) - fract(p));
		if (d < near1) { near2 = near1; near1 = d; } else if (d < near2) { near2 = d; }
	}
	float crack = 1.0 - smoothstep(0.015, 0.05, near2 - near1);
	ALBEDO = vec3(0.02);
	ROUGHNESS = 1.0;
	ALPHA = max(crack * 0.92, smoothstep(0.5, 1.0, near1) * 0.5 + 0.12);
}
