shader_type canvas_item;
// Мир теряет цвет и темнеет к краям, края чуть красные.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float power = 0.0;

void fragment() {
	vec3 world = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float gray = dot(world, vec3(0.3, 0.59, 0.11));
	vec3 color = mix(world, vec3(gray) * vec3(0.8, 0.72, 0.74), power * 0.85);
	float edge = smoothstep(0.25, 0.85, length((UV - 0.5) * vec2(1.15, 1.0)));
	color *= 1.0 - power * (0.18 + edge * 0.72);
	color += vec3(0.28, 0.0, 0.01) * edge * power;
	COLOR = vec4(color, 1.0);
}
