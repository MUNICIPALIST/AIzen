// Снег поверх любого предмета: ложится только на то, что смотрит вверх.
// Надевается как material_overlay, сам предмет не меняется.
shader_type spatial;
render_mode depth_draw_never;

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float patches = texture(noise_texture, world_point.xz * 0.11).r * 0.6 + texture(noise_texture, world_point.xz * 0.53 + world_point.y * 0.2).r * 0.4;
	float cover = smoothstep(0.5, 0.72, up + (patches - 0.5) * 0.9);
	ALBEDO = vec3(0.86, 0.91, 0.98);
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
	ALPHA = cover * amount;
}
