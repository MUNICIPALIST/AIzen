// Лёд: тёмный в глубине, светлый по краям, внутри видны трещины и пузыри.
// Трещины сдвигаются вслед за взглядом, поэтому кажутся внутри кристалла.
shader_type spatial;
#include "map_style.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.03, 0.24, 0.42);
uniform vec3 pale : source_color = vec3(0.55, 0.82, 0.95);
uniform float glow = 0.6;
uniform sampler2D detail_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : filter_linear_mipmap, repeat_enable;

varying vec3 world_point;
varying float height;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world_point.y;
}

void fragment() {
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 side = abs(normal);
	float facing = clamp(dot(normal, look), 0.0, 1.0);
	// Три слоя в глубину.
	float veins = 0.0;
	for (int i = 0; i < 3; i++) {
		float depth = 0.12 + float(i) * 0.22;
		vec3 inside = world_point - look * depth / max(facing, 0.35);
		vec2 uv = side.x > side.z ? inside.zy : inside.xy;
		float light = texture(detail_albedo, uv * 0.19 + float(i) * 0.37).g;
		veins += smoothstep(0.24, 0.42, light) * (0.42 - float(i) * 0.1);
	}
	vec2 flat_uv = side.x > side.z ? world_point.zy : world_point.xy;
	vec2 bump = texture(detail_normal, flat_uv * 0.23).xy * 2.0 - 1.0;
	vec3 bent = normalize(normal + vec3(bump.x, bump.y, bump.x) * 0.1);
	float rim = pow(1.0 - facing, 2.5);
	// Кристаллы берут цвет свечения своего стиля.
	float part = style_part(world_point.xz);
	vec3 hue = mix(style_glow_a.rgb, style_glow_b.rgb, part);
	vec3 dark = mix(deep, hue * 0.3, 0.85);
	vec3 light_side = mix(pale, mix(hue, vec3(1.0), 0.45), 0.85);
	// Ночью, рядом с неоном, кристалл темнее: иначе он слепит.
	light_side *= mix(1.0, 0.45, mix(style_glow_a.a, style_glow_b.a, part));
	vec4 style = mix(style_cover_a, style_cover_b, part);
	vec3 color = mix(dark, light_side, clamp(veins * 0.55 + rim * 0.75, 0.0, 1.0));
	// Иней снизу и на верхних гранях.
	float frost = texture(snow_normal, world_point.xz * 0.4 + world_point.y * 0.3).x;
	float cover = max(smoothstep(0.55, 0.15, height + (frost - 0.5) * 1.2), smoothstep(0.45, 0.75, normal.y + (frost - 0.5))) * smoothstep(0.05, 0.8, style.a);
	ALBEDO = mix(color, vec3(0.8, 0.87, 0.95) * style.rgb, cover);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	ROUGHNESS = mix(0.09 + veins * 0.18, 0.8, cover);
	SPECULAR = 0.6;
	EMISSION = (dark * 1.3 + light_side * (veins * 0.3 + rim * 0.5)) * glow * (1.0 - cover) * mix(1.0, 0.3, mix(style_glow_a.a, style_glow_b.a, part));
}
