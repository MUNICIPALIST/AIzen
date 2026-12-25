shader_type spatial;
// Самый лёгкий материал: один ровный цвет, свет считается по вершинам.
// Ни текстур, ни теней: справится и процессор без видеокарты.
render_mode unshaded, shadows_disabled, fog_disabled, specular_disabled;

uniform vec4 color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 shine : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Угол обзора пушки в руках. Ноль — как у камеры.
uniform float fov = 0.0;

varying flat vec3 look;

void vertex() {
	vec3 side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	look = color.rgb * (0.5 + 0.22 * side.y + 0.3 * max(dot(side, vec3(0.45, 0.6, 0.66)), 0.0)) + shine.rgb;
	if (fov > 0.0) {
		float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
		float size = sign(PROJECTION_MATRIX[1][1]) / tan(radians(fov) * 0.5);
		PROJECTION_MATRIX[1][1] = size;
		PROJECTION_MATRIX[0][0] = size / aspect;
		Z_CLIP_SCALE = 0.3;
	}
}

void fragment() {
	ALBEDO = look;
}
