shader_type spatial;
// Ударная волна: воздух на расширяющемся шаре преломляет то, что за ним.
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
instance uniform float fade = 1.0;

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5) * smoothstep(0.02, 0.2, abs(dot(NORMAL, VIEW)));
	ALBEDO = textureLod(screen, SCREEN_UV - NORMAL.xy * rim * 0.09 * fade, 0.0).rgb * (1.0 + rim * 0.25 * fade);
	ALPHA = smoothstep(0.0, 0.15, rim * fade);
}
