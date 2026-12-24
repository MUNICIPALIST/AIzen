// Полоска здоровья над мобом: всегда повёрнута к камере.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

instance uniform float part : hint_range(0.0, 1.0) = 1.0;
instance uniform vec3 tint : source_color = vec3(1.0, 0.3, 0.2);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 edge = min(UV, 1.0 - UV) * vec2(8.0, 1.0);
	float inside = step(0.18, min(edge.x, edge.y));
	ALBEDO = mix(vec3(0.02), mix(vec3(0.12), tint, step(UV.x, part)), inside);
	ALPHA = 0.85;
}
