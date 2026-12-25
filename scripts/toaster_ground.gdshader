shader_type spatial;
// Земля для самых слабых компьютеров: цвет стиля и дороги, больше ничего.
render_mode unshaded, shadows_disabled, fog_disabled, specular_disabled;

uniform sampler2D lanes : filter_linear, repeat_disable;
uniform vec4 area = vec4(-120.0, -120.0, 240.0, 240.0);
uniform vec4 open : source_color = vec4(0.8);
uniform vec4 road : source_color = vec4(0.3);

varying vec2 place;

void vertex() {
	place = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - area.xy) / area.zw;
}

void fragment() {
	ALBEDO = mix(open.rgb, road.rgb, step(0.45, texture(lanes, place).r));
}
