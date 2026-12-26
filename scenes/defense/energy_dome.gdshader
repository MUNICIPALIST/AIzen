shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Купол: светится у края, по нему идут соты, от попадания бежит волна.

uniform vec3 color : source_color = vec3(0.3, 0.75, 1.0);
uniform float strength = 1.0;
uniform float charge = 1.0;
uniform float hit_time = 10.0;
uniform vec3 hit_point = vec3(0.0, 1.0, 0.0);
// Где шар срезает земля: 0 — посередине, -0.6 — намного ниже.
uniform float low = 0.0;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest;

varying vec3 place;
varying vec3 corner;

void vertex() {
	place = VERTEX;
	corner = COLOR.rgb;
}

void fragment() {
	// То, что под землёй, не нужно: оно рябит на ней.
	if (place.y < low + 0.004) {
		discard;
	}
	vec3 n = normalize(place);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	// Граница соты там, где два самых близких угла треугольника одинаково далеко.
	float most = max(corner.r, max(corner.g, corner.b));
	float least = min(corner.r, min(corner.g, corner.b));
	float edge = most - (1.0 - most - least);
	float soft = fwidth(edge);
	float line = 1.0 - smoothstep(0.035, 0.05 + soft * 1.5, edge);
	float pulse = 0.6 + 0.4 * sin(TIME * 1.7 + n.y * 9.0);
	float ring = abs(distance(n, normalize(hit_point)) - hit_time * 1.8);
	float hit = (1.0 - smoothstep(0.0, 0.22, ring)) * exp(-hit_time * 3.5);
	float ground = (1.0 - smoothstep(0.0, 0.08, n.y - low)) * 0.6;
	// Там, где купол касается предметов, видна светлая полоса.
	float depth = texture(depth_map, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float touch = 1.0 - smoothstep(0.0, 0.5, abs(view.z / view.w - VERTEX.z));
	vec3 tone = mix(vec3(1.0, 0.25, 0.15), color, smoothstep(0.0, 0.45, charge));
	float glow = rim * 0.55 + line * 0.13 * pulse * (0.4 + rim) + hit * 1.6 * (0.4 + line) + ground * 0.4 + touch * 0.5;
	ALBEDO = tone * glow;
	ALPHA = clamp(strength, 0.0, 1.0);
}
