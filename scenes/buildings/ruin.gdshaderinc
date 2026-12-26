// Дыры в разрушенных стенах. Что сломано, хранит объёмная картинка:
// 1 — куска нет, около 0.3 — треснул. Край рваный из-за шума.
uniform sampler3D ruin_map : filter_linear, repeat_disable;
uniform mat4 ruin_frame;
uniform vec3 ruin_origin;
uniform vec3 ruin_size = vec3(1.0);

// На целых числах: процессор считает то же самое в BuildingRuin.is_hole,
// чтобы пули пролетали ровно там, где видна дыра.
float ruin_hash(vec3 p) {
	uvec3 cell = uvec3(ivec3(p));
	uint n = cell.x * 73856093u ^ cell.y * 19349663u ^ cell.z * 83492791u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	return float((n ^ (n >> 16u)) & 0xFFFFu) / 65535.0;
}

float ruin_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(ruin_hash(i), ruin_hash(i + vec3(1, 0, 0)), f.x), mix(ruin_hash(i + vec3(0, 1, 0)), ruin_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(ruin_hash(i + vec3(0, 0, 1)), ruin_hash(i + vec3(1, 0, 1)), f.x), mix(ruin_hash(i + vec3(0, 1, 1)), ruin_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Больше 0.5 — здесь дыра. От 0.2 до 0.5 — обгорелый край.
float get_ruin(vec3 world) {
	vec3 own = (ruin_frame * vec4(world, 1.0)).xyz;
	float whole = texture(ruin_map, (own - ruin_origin) / ruin_size).r;
	return whole <= 0.01 ? 0.0 : whole + (ruin_noise(world * 3.1) * 0.65 + ruin_noise(world * 9.0) * 0.35 - 0.5) * 0.42;
}
