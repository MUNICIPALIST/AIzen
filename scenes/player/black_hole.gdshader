shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// Чёрный шар, вокруг которого закручивается свет и гнётся картинка.

uniform sampler2D screen : hint_screen_texture, filter_linear;

void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float core = 1.0 - smoothstep(0.42, 0.5, edge);
	float ring = smoothstep(0.42, 0.52, edge) * (1.0 - smoothstep(0.52, 0.72, edge));
	float angle = atan(NORMAL.y, NORMAL.x);
	float swirl = 0.65 + 0.35 * sin(angle * 5.0 + TIME * 9.0 + edge * 18.0);
	vec2 bend = NORMAL.xy * vec2(-1.0, 1.0) * (1.0 - edge) * 0.09;
	vec3 back = texture(screen, SCREEN_UV + bend).rgb;
	ALBEDO = mix(back, vec3(0.0), core) + vec3(0.75, 0.35, 1.0) * ring * swirl * 3.0;
	ALPHA = 1.0 - smoothstep(0.85, 1.0, edge);
}
