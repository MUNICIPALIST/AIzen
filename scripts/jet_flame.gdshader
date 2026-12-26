shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Струя двигателя: у сопла яркая, к концу тает. Края мягкие, внутри бегут
// волны, поэтому конуса не видно. half_length — половина длины сетки.

uniform vec3 tint : source_color = vec3(0.25, 0.6, 1.0);
uniform float power = 3.0;
uniform float half_length = 0.5;

varying float along;

void vertex() {
	along = clamp(VERTEX.y / half_length * 0.5 + 0.5, 0.0, 1.0);
	// Струя дрожит, у сопла меньше, к концу сильнее.
	float shake = sin(TIME * 47.0 + along * 11.0) * 0.5 + sin(TIME * 31.0 + VERTEX.x * 40.0) * 0.5;
	VERTEX.xz *= 1.0 + shake * 0.13 * along;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fade = pow(1.0 - along, 1.7) * smoothstep(0.0, 0.05, along + 0.03);
	float waves = 0.72 + 0.28 * sin(along * 26.0 - TIME * 38.0);
	float body = pow(facing, 1.6) * fade * waves;
	// Середина почти белая, края цветные.
	vec3 hot = mix(tint, vec3(1.0), pow(facing, 5.0) * (1.0 - along) * 0.85);
	ALBEDO = hot * power;
	ALPHA = clamp(body, 0.0, 1.0);
}
