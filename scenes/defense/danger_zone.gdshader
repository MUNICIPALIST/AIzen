shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float fill = 0.0;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.9, 0.94, d) * (1.0 - smoothstep(0.98, 1.0, d));
	float inside = 1.0 - smoothstep(fill - 0.03, fill, d);
	ALBEDO = vec3(1.0, 0.16, 0.08) * (ring * 2.2 + inside * 0.55);
	ALPHA = 1.0 - smoothstep(0.98, 1.0, d);
}
