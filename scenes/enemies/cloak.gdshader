shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
// Маскировка фантома: сквозь него видно мир, но картинка чуть плывёт.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float wave = sin(VERTEX.y * 28.0 + TIME * 7.0) * 0.004;
	vec2 shift = NORMAL.xy * 0.022 + vec2(wave, 0.0);
	vec3 behind = textureLod(screen, SCREEN_UV + shift, 1.0).rgb;
	ALBEDO = behind * 0.9 + vec3(0.32, 0.12, 0.75) * edge * (0.35 + 0.15 * sin(TIME * 5.0));
}
