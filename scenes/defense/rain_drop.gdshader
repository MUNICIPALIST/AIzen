// Капля в полёте: тонкая светящаяся чёрточка. Рядом с фонарём, выстрелом
// или взрывом капли загораются его цветом, особенно против света.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

uniform float strength = 0.62;

varying float thin;
varying float away;

void vertex() {
	away = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	// Вдали капля тоньше точки экрана и мерцала бы: делаем её шире, но бледнее.
	thin = max(1.0, away * 0.085);
	VERTEX.x *= thin;
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.45, UV.y);
	ALBEDO = vec3(0.78, 0.86, 1.0);
	NORMAL = VIEW;
	ROUGHNESS = 1.0;
	ALPHA = across * across * along * strength / sqrt(thin) * smoothstep(0.5, 2.2, away) * smoothstep(17.0, 11.0, away);
}

void light() {
	float behind = pow(max(dot(-VIEW, LIGHT), 0.0), 5.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.16 + behind * 0.9);
}
