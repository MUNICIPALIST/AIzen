// Шейдер — маленькая программа для видеокарты, которая решает, какого цвета
// каждая точка поверхности. Этот рисует сетку с шагом 1 метр.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.45, 0.46, 0.48);
uniform vec3 line_color : source_color = vec3(0.25, 0.26, 0.28);
uniform float cell_size = 1.0;
uniform float line_width = 0.03;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float grid(vec2 uv) {
	vec2 cell = uv / cell_size;
	// Расстояние до ближайшей линии сетки по каждой оси.
	vec2 distance_to_line = abs(fract(cell - 0.5) - 0.5);
	// Вдалеке размываем линии, чтобы они не рябили.
	vec2 blur = fwidth(cell);
	vec2 lines = 1.0 - smoothstep(vec2(line_width) - blur, vec2(line_width) + blur, distance_to_line);
	// Совсем далеко линии тоньше пикселя, поэтому гасим их.
	lines *= 1.0 - smoothstep(0.3, 1.0, blur);
	return max(lines.x, lines.y);
}

void fragment() {
	// Выбираем плоскость сетки по тому, куда смотрит поверхность.
	vec3 facing = abs(world_normal);
	vec2 uv = world_position.xz;
	if (facing.x > facing.y && facing.x > facing.z) {
		uv = world_position.zy;
	} else if (facing.z > facing.y) {
		uv = world_position.xy;
	}
	ALBEDO = mix(base_color, line_color, grid(uv));
	ROUGHNESS = 0.9;
}
