// Земля снежной базы: снег, а на дорогах сквозь него виден бетон.
// Где дороги, говорит картинка lanes: белое — расчищено.
shader_type spatial;

uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lanes : filter_linear, repeat_disable;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
// Прямоугольник карты в мире: левый верхний угол и размер.
uniform vec4 area = vec4(-36.5, -52.5, 73.0, 105.0);

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world_point.xz;
	float road = texture(lanes, (p - area.xy) / area.zw).r;
	float patches = texture(noise_texture, p * 0.09).r * 0.65 + texture(noise_texture, p * 0.41).r * 0.35;
	road = smoothstep(0.42, 0.62, road * 0.75 + (patches - 0.5) * 1.1 + 0.08);
	// Два размера вместе прячут повторы рисунка.
	vec3 snow = mix(texture(snow_albedo, p / 5.0).rgb, texture(snow_albedo, p / 17.0).rgb, 0.4) * vec3(0.98, 1.03, 1.12);
	vec3 asphalt = texture(road_albedo, p / 6.0).rgb * vec3(0.55, 0.6, 0.68);
	vec3 orm = texture(road_orm, p / 6.0).rgb;
	ALBEDO = mix(snow, asphalt, road);
	NORMAL_MAP = mix(texture(snow_normal, p / 5.0).rgb, texture(road_normal, p / 6.0).rgb, road);
	NORMAL_MAP_DEPTH = 1.2;
	// Местами на бетоне лёд, он блестит.
	float ice = smoothstep(0.52, 0.62, patches) * road;
	ROUGHNESS = mix(mix(0.8, orm.g, road), 0.12, ice);
	SPECULAR = 0.4;
}
