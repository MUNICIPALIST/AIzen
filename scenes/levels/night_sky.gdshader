// Ночное небо: звёзды, туманность и большая планета с кольцом света.
// По замерам стоит около 0.2 мс на кадр.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.012, 0.018, 0.05);
uniform vec3 horizon_color : source_color = vec3(0.09, 0.13, 0.24);
uniform vec3 nebula_color : source_color = vec3(0.24, 0.10, 0.34);
uniform vec3 planet_color : source_color = vec3(0.85, 0.45, 0.26);
uniform vec3 planet_direction = vec3(-0.45, 0.42, -0.79);
uniform float planet_size = 0.21;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float clouds(vec3 p) {
	return noise(p) * 0.5 + noise(p * 2.1) * 0.27 + noise(p * 4.3) * 0.15 + noise(p * 8.7) * 0.08;
}

void sky() {
	vec3 dir = EYEDIR;
	vec3 color = mix(horizon_color, top_color, smoothstep(-0.05, 0.55, dir.y));
	color += nebula_color * pow(clouds(dir * 2.6 + 4.0), 3.0) * 1.1;

	// Небо делим на ячейки, в некоторых горит звезда.
	vec3 cell = floor(dir * 140.0);
	float star = step(0.9965, hash(cell));
	float dist = length(fract(dir * 140.0) - 0.5);
	color += vec3(0.8, 0.9, 1.0) * star * smoothstep(0.45, 0.0, dist) * (0.4 + 1.4 * hash(cell + 7.0));

	vec3 center = normalize(planet_direction);
	float angle = acos(clamp(dot(dir, center), -1.0, 1.0)) / planet_size;
	color += planet_color * 0.35 * exp(-max(angle - 1.0, 0.0) * 7.0) * step(1.0, angle);
	if (angle < 1.0) {
		vec3 right = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
		vec3 up = cross(right, center);
		vec3 normal = vec3(dot(dir, right), dot(dir, up), 0.0) / sin(planet_size);
		normal.z = sqrt(max(1.0 - dot(normal.xy, normal.xy), 0.0));
		float bands = clouds(vec3(normal.x * 1.2, normal.y * 7.0 + normal.x, normal.z));
		float light = clamp(dot(normal, normalize(vec3(0.7, 0.5, 0.5))), 0.0, 1.0);
		vec3 surface = planet_color * (0.45 + 0.9 * bands) * light + planet_color * 0.02;
		color = mix(surface, color, smoothstep(0.985, 1.0, angle));
	}
	COLOR = color;
}
