shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float seed = 0.0;
uniform float heat = 0.0;
uniform float fade = 1.0;

float noise(float a) {
	return sin(a * 3.0 + seed) * 0.5 + sin(a * 7.0 + seed * 2.3) * 0.3 + sin(a * 13.0 + seed * 4.1) * 0.2;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float r = length(p) * (1.0 + noise(a) * 0.16);
	float hole = 1.0 - smoothstep(0.35, 0.62, r);
	float rays = (1.0 - smoothstep(0.4, 0.98, r)) * (0.5 + 0.5 * noise(a * 2.0));
	ALBEDO = mix(vec3(0.09, 0.08, 0.09), vec3(0.02), hole);
	EMISSION = vec3(1.0, 0.25, 0.04) * heat * (1.0 - smoothstep(0.0, 0.4, r)) * 2.0;
	ROUGHNESS = 1.0;
	ALPHA = clamp(hole * 0.85 + rays * 0.45, 0.0, 0.9) * fade;
}
