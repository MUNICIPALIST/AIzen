shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Купол: светится у края, по нему идут соты, от попадания бежит волна.

uniform vec3 color : source_color = vec3(0.3, 0.75, 1.0);
uniform float cells = 7.0;
uniform float strength = 1.0;
uniform float charge = 1.0;
uniform float hit_time = 10.0;
uniform vec3 hit_point = vec3(0.0, 1.0, 0.0);
uniform sampler2D depth_map : hint_depth_texture, filter_nearest;

varying vec3 place;

void vertex() {
	place = VERTEX;
}

float hex_edge(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 center = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - center.xy * s, p - (center.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	return 0.5 - max(dot(q, s * 0.5), q.x);
}

void fragment() {
	// Донышко полушария не нужно: оно рябит на земле.
	if (place.y < 0.004) {
		discard;
	}
	vec3 n = normalize(place);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	// Соты натянуты по широте и долготе.
	vec2 grid = vec2(atan(n.x, n.z) * cells * 0.62, asin(clamp(n.y, -1.0, 1.0)) * cells);
	float line = 1.0 - smoothstep(0.0, 0.07, hex_edge(grid));
	float pulse = 0.6 + 0.4 * sin(TIME * 1.7 + n.y * 9.0);
	float ring = abs(distance(n, normalize(hit_point)) - hit_time * 1.8);
	float hit = (1.0 - smoothstep(0.0, 0.22, ring)) * exp(-hit_time * 3.5);
	float ground = (1.0 - smoothstep(0.0, 0.08, n.y)) * 0.6;
	// Там, где купол касается предметов, видна светлая полоса.
	float depth = texture(depth_map, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float touch = 1.0 - smoothstep(0.0, 0.5, abs(view.z / view.w - VERTEX.z));
	vec3 tone = mix(vec3(1.0, 0.25, 0.15), color, smoothstep(0.0, 0.45, charge));
	float glow = rim * 0.55 + line * 0.13 * pulse * (0.4 + rim) + hit * 1.6 * (0.4 + line) + ground * 0.4 + touch * 0.5;
	ALBEDO = tone * glow;
	ALPHA = clamp(strength, 0.0, 1.0);
}
