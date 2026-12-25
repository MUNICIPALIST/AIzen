
#ifdef RUINED
#include "res://scenes/buildings/ruin.gdshaderinc"
varying vec3 world_point;
#endif

uniform vec3 color : source_color = vec3(0.2, 0.8, 1.0);
// 0 — монитор, 1 — карта на стене, 2 — жидкость.
uniform int kind = 0;
uniform float power = 1.6;

varying vec3 own_point;
varying vec3 own_normal;

void vertex() {
	own_point = VERTEX;
	own_normal = NORMAL;
#ifdef RUINED
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
#ifdef RUINED
	if (get_ruin(world_point) > 0.45) {
		discard;
	}
#endif
	vec2 p = abs(own_normal.x) > 0.5 ? own_point.zy : abs(own_normal.y) > 0.5 ? own_point.xz : own_point.xy;
	vec3 shine = vec3(0.0);
	if (kind == 0) {
		// Строчки текста разной длины, у каждого экрана свои.
		vec2 cell = vec2(p.x * 34.0, p.y * 34.0);
		float row = floor(cell.y + floor(TIME * 0.7));
		float screen = floor(p.x * 1.6);
		float text = step(0.45, hash(vec2(floor(cell.x), row) + screen)) * step(fract(cell.x * 0.21 + hash(vec2(row, screen)) * 3.0), 0.75) * step(0.35, fract(cell.y));
		shine = color * (0.1 + text * 0.9);
	} else if (kind == 1) {
		// Карта района: сетка, круги и мигающие точки.
		vec2 grid = abs(fract(p * 1.6) - 0.5);
		float lines = smoothstep(0.47, 0.5, max(grid.x, grid.y)) * 0.35;
		float r = length(p - vec2(3.4, 3.6));
		float rings = smoothstep(0.03, 0.0, abs(fract(r * 0.9 - TIME * 0.12) - 0.5) - 0.015) * smoothstep(3.2, 0.4, r);
		vec2 cell = floor(p * 3.2);
		float dot_part = smoothstep(0.18, 0.1, length(fract(p * 3.2) - 0.5)) * step(0.86, hash(cell)) * (0.6 + 0.4 * sin(TIME * 3.0 + hash(cell) * 20.0));
		shine = color * (0.07 + lines + rings * 0.5) + mix(color, vec3(1.0, 0.3, 0.1), step(0.95, hash(cell))) * dot_part * 1.6;
	} else if (kind == 3) {
		// Просто лампа.
		shine = color;
	} else if (kind == 4) {
		// Голограмма: тусклая.
		shine = color * 0.2;
	} else {
		// Пузырьки поднимаются вдоль бака.
		vec2 q = vec2(atan(own_normal.z, own_normal.x) * 2.2, own_point.y * 2.4 - TIME * 0.6);
		vec2 cell = floor(q);
		float bubble = smoothstep(0.16, 0.08, length(fract(q) - 0.3 - 0.4 * hash(cell))) * step(0.55, hash(cell + 3.0));
		float edge = 1.0 - abs(dot(NORMAL, VIEW));
		shine = color * (0.35 + 0.25 * sin(own_point.y * 3.0 + TIME) * 0.5 + bubble * 1.2 + pow(edge, 3.0) * 0.8);
	}
	ALBEDO = color * 0.05;
	ROUGHNESS = 0.12;
	EMISSION = shine * power;
}
