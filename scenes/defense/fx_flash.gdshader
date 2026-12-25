shader_type spatial;
// Вспышка: ослепительная середина и лучи во все стороны.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.7, 0.35, 1.0);
uniform float power = 9.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle.xyz += vec3(VERTEX.xy * size, size * 0.25);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = (INV_VIEW_MATRIX * middle).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rays = pow(abs(sin(a * 3.5 + seed) * sin(a * 5.0 - seed * 1.7)), 2.0);
	float shine = exp(-r * r * 22.0) + exp(-r * 6.0) * rays * 0.8;
	ALBEDO = color.rgb * power * shine * fade * smoothstep(1.0, 0.55, r);
}
