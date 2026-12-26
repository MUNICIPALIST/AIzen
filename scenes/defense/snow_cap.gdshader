// Снег поверх любого предмета: ложится только на то, что смотрит вверх.
// Надевается как material_overlay, сам предмет не меняется.
shader_type spatial;
render_mode depth_draw_never;
#include "map_style.gdshaderinc"

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float patches = texture(noise_texture, world_point.xz * 0.11).r * 0.6 + texture(noise_texture, world_point.xz * 0.53 + world_point.y * 0.2).r * 0.4;
	float edge = normal.y + (patches - 0.5) * 0.9;
	vec4 style = mix(style_cover_a, style_cover_b, style_part(world_point.xz));
	float cover = smoothstep(0.52, 0.66, edge - (1.0 - style.a) * 0.95);
	// Неровности снега: рисунок смотрит вверх, поэтому прибавляем его к миру.
	vec2 bump = texture(snow_normal, world_point.xz / 3.0).xy * 2.0 - 1.0;
	vec2 waves = vec2(patches - texture(noise_texture, world_point.xz * 0.11 + vec2(0.012, 0.0)).r, patches - texture(noise_texture, world_point.xz * 0.11 + vec2(0.0, 0.012)).r);
	normal = normalize(normal + vec3(bump.x, 0.0, -bump.y) * 0.9 + vec3(waves.x, 0.0, waves.y) * 0.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	vec3 snow = texture(snow_albedo, world_point.xz / 5.0).rgb * vec3(0.96, 1.02, 1.12) * style.rgb;
	float place = style_part(world_point.xz);
	bool is_soil = mix(style_extra_a.g, style_extra_b.g, place) < 0.5;
	snow = is_soil ? style_ledge(world_point.xz, place) : snow;
	// Тонкий снег у края темнее и голубее.
	ALBEDO = snow * mix(vec3(0.62, 0.7, 0.82), vec3(1.0), smoothstep(0.55, 0.85, edge));
	ROUGHNESS = 0.78;
	SPECULAR = 0.35;
	ALPHA = cover * amount;
}
