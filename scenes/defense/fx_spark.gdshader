shader_type spatial;
// Искра: светящийся штрих вдоль полёта. Летит, остывает и гаснет.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 hot : source_color = vec4(1.0, 0.8, 0.45, 1.0);
uniform vec4 cool : source_color = vec4(1.0, 0.22, 0.03, 1.0);
uniform float power = 7.0;

varying float age;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	// Штрих лежит вдоль полёта и всегда повёрнут к камере широкой стороной.
	vec3 along = MODEL_MATRIX[1].xyz;
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(along, CAMERA_POSITION_WORLD - middle) + vec3(0.00001)) * length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	// К концу жизни штрих короче: искра уже почти стоит.
	VERTEX = middle + side * VERTEX.x + along * VERTEX.y * mix(1.0, 0.25, age);
}

void fragment() {
	float line = smoothstep(1.0, 0.0, abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = mix(hot.rgb, cool.rgb, age) * power * line * smoothstep(1.0, 0.6, age) * COLOR.a;
}
