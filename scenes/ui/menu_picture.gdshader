shader_type canvas_item;
// Фон главного меню: краски приглушены, чтобы белый текст был главным.

uniform float color_share : hint_range(0.0, 1.0) = 0.42;

void fragment() {
	vec3 picture = COLOR.rgb;
	float grey = dot(picture, vec3(0.3, 0.59, 0.11));
	COLOR.rgb = mix(vec3(grey), picture, color_share) * 0.92;
}
