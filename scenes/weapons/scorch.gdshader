shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Подпалина от лазера: тёмное пятно, середина светится и остывает.

instance uniform float heat = 0.0;
instance uniform float fade = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angle = atan(p.y, p.x);
	float r = length(p) * (1.0 + 0.12 * sin(angle * 7.0) + 0.08 * sin(angle * 13.0 + 1.0));
	float dark = 1.0 - smoothstep(0.25, 1.0, r);
	float hot = (1.0 - smoothstep(0.0, 0.42, r)) * heat;
	ALBEDO = mix(vec3(0.02, 0.018, 0.02), vec3(4.0, 1.5, 0.35), hot);
	ALPHA = clamp(max(dark * 0.8, hot), 0.0, 1.0) * fade;
}
