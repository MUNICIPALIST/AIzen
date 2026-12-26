shader_type spatial;
// Клуб дыма, огня или пыли. На картинке puffs.png шестнадцать разных клубов:
// красный и зелёный — наклон поверхности, синий — где горячее, прозрачность — плотность.
// Огонь прибавляет свет, дым его закрывает, поэтому смешивание особое (premul).
render_mode blend_premul_alpha, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://scenes/defense/map_style.gdshaderinc"

uniform sampler2D puffs : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// Во сколько раз огонь ярче белого и за какую долю жизни он гаснет. 0 — только дым.
uniform float fire = 0.0;
uniform float burn = 0.4;
// Цвет огня: горячий и остывающий.
uniform vec4 hot : source_color = vec4(1.0, 0.72, 0.32, 1.0);
uniform vec4 cool : source_color = vec4(1.0, 0.16, 0.02, 1.0);
uniform vec4 smoke : source_color = vec4(0.09, 0.085, 0.08, 1.0);
// 1 — цвет пыли берём у земли этой карты.
uniform float use_ground = 0.0;
uniform float density = 1.0;
uniform float turn = 1.0;
// Мягкость края: у огня края резкие, у пыли расплываются.
uniform float soft = 0.45;

varying float age;
varying flat float cell;
varying flat vec4 paint;
varying flat vec2 spin;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	cell = floor(fract(INSTANCE_CUSTOM.z) * 15.99);
	paint = COLOR;
	float size = length(MODEL_MATRIX[0].xyz);
	float angle = INSTANCE_CUSTOM.x + (fract(cell * 0.37) - 0.5) * age * 2.0 * turn;
	spin = vec2(cos(angle), sin(angle));
	vec2 corner = mat2(vec2(spin.x, spin.y), vec2(-spin.y, spin.x)) * VERTEX.xy * size;
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle.xy += corner;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = (INV_VIEW_MATRIX * middle).xyz;
}

void fragment() {
	vec2 uv = clamp(UV, vec2(0.01), vec2(0.99));
	vec4 puff = texture(puffs, (vec2(mod(cell, 4.0), floor(cell / 4.0)) + uv) * 0.25);
	// Со временем клуб не просто бледнеет, а рвётся: тонкие места исчезают первыми.
	float worn = smoothstep(0.25, 1.0, age) * 0.75;
	float body = smoothstep(worn, worn + soft, puff.a * mix(1.0, smoothstep(1.0, 0.25, length(UV * 2.0 - 1.0)), clamp(soft - 0.45, 0.0, 1.0))) * density * paint.a;
	// Не режем клуб о землю и стены.
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	body *= smoothstep(0.0, 0.9, VERTEX.z - behind.z / behind.w);
	// Вплотную к глазам клуб почти прозрачный: иначе он закрывает весь экран.
	body *= smoothstep(0.4, 5.0, -VERTEX.z);
	// Когда огонь погас, дым редеет, а не висит чёрной стеной.
	body *= 1.0 - 0.5 * step(0.001, fire) * smoothstep(burn * 0.6, 1.0, age);
	if (body < 0.004) {
		discard;
	}
	vec2 slope = puff.rg * 2.0 - 1.0;
	slope = mat2(vec2(spin.x, spin.y), vec2(-spin.y, spin.x)) * vec2(slope.x, -slope.y);
	vec3 up = (VIEW_MATRIX * vec4(0.35, 0.9, 0.25, 0.0)).xyz;
	float light = 0.42 + 0.75 * max(dot(vec3(slope * 0.8, sqrt(max(1.0 - dot(slope, slope), 0.0))), up), 0.0);
	vec3 ground = mix(style_ground_b.rgb, style_cover_b.rgb, clamp(style_cover_b.a, 0.0, 1.0) * 0.8) * 0.75;
	vec3 look = mix(smoke.rgb, ground, use_ground) * paint.rgb * light;
	// Жар: сначала горит весь клуб, потом только щели между завитками.
	float heat = clamp((1.0 - age / burn) * 1.5 - 0.75 + puff.b, 0.0, 1.0) * step(0.001, fire) * smoothstep(burn * 1.15, burn * 0.7, age);
	vec3 flame = mix(cool.rgb * 0.7, hot.rgb * 1.6, heat * heat) * heat * heat * fire;
	ALBEDO = look * body * (1.0 - heat * 0.7) + flame * body;
	ALPHA = clamp(body * mix(1.0, 0.75, heat), 0.0, 1.0);
}
