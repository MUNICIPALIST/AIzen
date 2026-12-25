// Рекламный экран: бегущие полосы, знаки и помехи. Слов на нём нет.
shader_type spatial;
render_mode unshaded;

varying vec3 local;
varying vec3 side;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.103));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	local = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = vec2(dot(local, normalize(vec3(side.z, 0.0001, -side.x))), local.y);
	float seed = floor(MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 1.3) + step(4.0, local.y) * 3.0;
	float page = floor(TIME / 5.0 + hash(vec2(seed, 1.0)));
	vec3 one = mix(vec3(0.05, 0.7, 1.0), vec3(1.0, 0.12, 0.5), step(0.5, hash(vec2(seed, page))));
	vec3 two = mix(vec3(1.0, 0.65, 0.1), vec3(0.3, 1.0, 0.6), step(0.5, hash(vec2(page, seed + 2.0))));
	// Знаки из квадратиков, как незнакомые буквы.
	vec2 grid = uv * 5.0 + vec2(TIME * 0.6, 0.0);
	float row = floor(uv.y * 5.0 / 5.0);
	float mark = step(0.5, hash(floor(grid) + page)) * step(0.2, fract(grid.y / 5.0)) * step(0.18, fract(grid.x / 4.0));
	float big = smoothstep(0.75, 0.7, abs(fract(uv.x * 0.32 + hash(vec2(page, row))) - 0.5) * 2.0);
	vec3 color = mix(one * 0.14, one, big * 0.55) + two * mark * 0.8;
	color *= 0.75 + 0.25 * sin(local.y * 60.0) ;
	color *= 0.9 + 0.1 * step(0.03, hash(vec2(floor(TIME * 14.0), seed)));
	ALBEDO = color * 1.5;
}
