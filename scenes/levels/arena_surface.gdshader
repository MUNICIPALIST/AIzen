// Пол и стены арены. Текстура ложится по положению в мире, поэтому блоки
// можно двигать и растягивать, а рисунок не исказится.
// Для каждой точки выбираем одну сторону (верх, бок или торец). Это дешевле,
// чем смешивать все три, как делает обычный triplanar.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Красный — тени в щелях, зелёный — шероховатость, синий — металл.
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
// Размер одного повтора рисунка в метрах.
uniform float tile_size = 4.0;

varying vec2 surface_uv;

void vertex() {
	vec3 point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / tile_size;
	vec3 normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 side = abs(normal);
	vec3 tangent;
	vec3 binormal;
	if (side.y > 0.6) {
		surface_uv = point.xz;
		tangent = vec3(1.0, 0.0, 0.0);
		binormal = vec3(0.0, 0.0, -1.0);
	} else if (side.x > side.z) {
		surface_uv = vec2(-point.z * sign(normal.x), -point.y);
		tangent = vec3(0.0, 0.0, -sign(normal.x));
		binormal = vec3(0.0, 1.0, 0.0);
	} else {
		surface_uv = vec2(point.x * sign(normal.z), -point.y);
		tangent = vec3(sign(normal.z), 0.0, 0.0);
		binormal = vec3(0.0, 1.0, 0.0);
	}
	mat3 to_local = inverse(mat3(MODEL_MATRIX));
	TANGENT = normalize(to_local * tangent);
	BINORMAL = normalize(to_local * binormal);
}

void fragment() {
	vec3 orm = texture(orm_texture, surface_uv).rgb;
	ALBEDO = texture(albedo_texture, surface_uv).rgb * tint;
	NORMAL_MAP = texture(normal_texture, surface_uv).rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b * 0.5;
}
