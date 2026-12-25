shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float fade = 1.0;

void fragment() {
	float up = 1.0 - UV.y * 2.0;
	float wave = 0.75 + 0.25 * sin(UV.x * 180.0 + TIME * 30.0);
	float body = pow(clamp(1.0 - abs(up), 0.0, 1.0), 0.6) * wave;
	ALBEDO = mix(vec3(1.0, 0.15, 0.03), vec3(1.0, 0.75, 0.35), body) * body * 2.2;
	ALPHA = fade * body;
}
