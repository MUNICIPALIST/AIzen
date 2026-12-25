shader_type spatial;
// Стекло прицела до ×3. Метка настоящего коллиматора нарисована не на стекле,
// а «в бесконечности»: она стоит на цели, даже если окно чуть сдвинулось.
// Угол от оси прицела считаем прямо здесь, поэтому края окна её обрезают.
render_mode blend_premul_alpha, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec2 window = vec2(0.05, 0.04);
uniform float corner = 0.01;
// −1 — без метки: окуляр сильной оптики, пока в него не смотрят. 0 — точка, 1 — кольцо с точкой, 2 — точка с рисками, 3 — шеврон с поправками.
uniform int kind = 0;
uniform vec3 color : source_color = vec3(1.0, 0.07, 0.03);
uniform float power = 5.0;
// 0 — метка в середине стекла, 1 — смотрим через прицел.
uniform float through = 0.0;
uniform float relief = 0.17;
uniform vec3 coat : source_color = vec3(0.35, 0.55, 0.75);

// Угол обзора, с которым нарисована пушка в руках.
uniform float fov = 62.0;

varying vec3 spot;
varying flat vec3 eye;

void vertex() {
	spot = VERTEX;
	eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float size = sign(PROJECTION_MATRIX[1][1]) / tan(radians(fov) * 0.5);
	PROJECTION_MATRIX[1][1] = size;
	PROJECTION_MATRIX[0][0] = size / aspect;
	Z_CLIP_SCALE = 0.3;
}

float disc(vec2 p, float r, float px) { return smoothstep(r + px, r - px, length(p)); }
float ring(vec2 p, float r, float w, float px) { return smoothstep(w + px, w - px, abs(length(p) - r)); }
float bar(vec2 p, vec2 half_size, float px) { vec2 d = smoothstep(half_size + px, half_size - px, abs(p)); return d.x * d.y; }

float get_mark(vec2 p, float px) {
	float m = 0.0;
	if (kind < 0) {
		return 0.0;
	}
	if (kind == 0) {
		m = disc(p, 0.0034, px);
	} else if (kind == 1) {
		m = max(disc(p, 0.0022, px), ring(p, 0.037, 0.0011, px));
		m = max(m, bar(vec2(p.x, abs(p.y) - 0.0405), vec2(0.0011, 0.0045), px));
		m = max(m, bar(vec2(abs(p.x) - 0.0405, p.y), vec2(0.0045, 0.0011), px));
	} else if (kind == 2) {
		m = max(disc(p, 0.0028, px), bar(vec2(abs(p.x) - 0.034, p.y), vec2(0.016, 0.0008), px));
		m = max(m, bar(p + vec2(0.0, 0.034), vec2(0.0008, 0.016), px));
	} else {
		// Шеврон: вершина — точка попадания, ниже риски для дальних целей.
		float arm = abs(p.y + abs(p.x) * 1.25);
		m = smoothstep(0.0022 + px, 0.0022 - px, arm) * step(abs(p.x), 0.0105);
		for (int i = 0; i < 4; i++) {
			float drop = 0.026 + float(i) * 0.0145;
			m = max(m, bar(p + vec2(0.0, drop), vec2(0.0095 - float(i) * 0.0017, 0.0008), px));
		}
		m = max(m, bar(p + vec2(0.0, 0.05), vec2(0.0007, 0.032), px));
	}
	return m;
}

void fragment() {
	vec2 edge = abs(spot.xy) - window * 0.5 + corner;
	float inside = -(length(max(edge, vec2(0.0))) + min(max(edge.x, edge.y), 0.0) - corner);
	float px_glass = fwidth(inside);
	float mask = smoothstep(0.0, px_glass * 1.5, inside);
	vec3 way = spot - eye;
	vec2 far = way.xy / max(-way.z, 0.001);
	vec2 p = mix(spot.xy / relief, far, through);
	float px = max(length(fwidth(p)) * 0.6, 0.00005);
	float mark = get_mark(p, px);
	// Мягкое сияние вокруг: светодиод отражается в стекле.
	float halo = exp(-length(p) * 190.0) * 0.12 * step(0.0, float(kind));
	// Просветление: по краю стекло темнее и отливает.
	float rim = smoothstep(window.y * 0.16, 0.0, inside);
	float sheen = smoothstep(0.35, 0.0, abs(dot(spot.xy / window, vec2(0.55, 0.83)) - 0.22)) * mix(0.05, 0.018, through);
	float dark = rim * 0.3 + (kind < 0 ? 0.55 : 0.03);
	if (kind < 0) {
		// Окуляр издалека: тёмное стекло с сине-фиолетовым отливом.
		sheen += 0.05 * smoothstep(0.9, 0.0, length(spot.xy / window - vec2(-0.12, 0.18)) * 2.0);
	}
	ALBEDO = (coat * (rim * 0.05 + sheen + 0.008) + color * power * (mark + halo)) * mask;
	ALPHA = clamp(dark + mark * 0.85, 0.0, 1.0) * mask;
}
