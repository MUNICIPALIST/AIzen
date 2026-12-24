// Круг дальности на земле: лёгкая заливка и яркий край.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled, blend_mix;

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.25);

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float width = max(fwidth(r) * 3.0, 0.008);
	float edge = smoothstep(1.0 - width * 2.0, 1.0 - width, r) * (1.0 - smoothstep(1.0 - width * 0.5, 1.0, r));
	float pulse = 0.5 + 0.5 * sin(TIME * 2.0 - r * 14.0);
	ALBEDO = color;
	ALPHA = (edge * 0.9 + 0.05 + 0.04 * pulse * r) * step(r, 1.0);
}
