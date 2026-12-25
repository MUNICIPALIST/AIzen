shader_type canvas_item;
// Вид в окуляр ×4, ×6 и ×8. Внутри чёткая картинка, у края она чуть расходится
// на цвета, как в настоящей линзе. Снаружи корпус прицела и размытый мир.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float aspect = 1.78;
uniform float power = 0.0;
uniform float pixel = 0.001;
// 0 — шеврон ×4, 1 — тонкая сетка с точками ×6, 2 — «ёлка» ×8.
uniform int kind = 0;
uniform vec2 shift = vec2(0.0);

const float RADIUS = 0.44;

float seg(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return smoothstep(w * 0.5 + pixel * 0.7, w * 0.5 - pixel * 0.3, length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)));
}

float spot(vec2 p, float r) {
	return smoothstep(r + pixel * 0.7, r - pixel * 0.5, length(p));
}

// x — чёрные линии, y — подсвеченная часть.
vec2 reticle(vec2 p) {
	vec2 q = vec2(abs(p.x), p.y);
	float thin = max(1.3 * pixel, 0.0011);
	float black = 0.0;
	float lit = 0.0;
	if (kind == 0) {
		lit = max(seg(q, vec2(0.0), vec2(0.017, 0.021), thin * 2.2), 0.0);
		black = max(black, seg(p, vec2(0.0, 0.034), vec2(0.0, 0.2), thin));
		for (int i = 0; i < 5; i++) {
			float y = 0.05 + float(i) * 0.03;
			black = max(black, seg(q, vec2(0.0, y), vec2(0.021 - float(i) * 0.0032, y), thin * 1.2));
		}
		black = max(black, seg(q, vec2(0.075, 0.0), vec2(0.2, 0.0), thin));
		for (int i = 0; i < 4; i++) {
			float x = 0.085 + float(i) * 0.03;
			black = max(black, seg(q, vec2(x, -0.006), vec2(x, 0.006), thin));
		}
		black = max(black, seg(q, vec2(0.21, 0.0), vec2(RADIUS, 0.0), 0.006));
		black = max(black, seg(p, vec2(0.0, 0.21), vec2(0.0, RADIUS), 0.006));
	} else {
		float cell = kind == 1 ? 0.034 : 0.026;
		float far = kind == 1 ? 0.24 : 0.3;
		lit = spot(p, kind == 1 ? 0.0026 : 0.0018);
		black = max(black, seg(q, vec2(0.009, 0.0), vec2(far, 0.0), thin));
		black = max(black, seg(vec2(p.x, abs(p.y)), vec2(0.0, 0.009), vec2(0.0, kind == 1 ? far : 0.12), thin));
		black = max(black, seg(p, vec2(0.0, 0.1), vec2(0.0, far), thin));
		black = max(black, seg(q, vec2(far + 0.01, 0.0), vec2(RADIUS, 0.0), 0.005));
		black = max(black, seg(p, vec2(0.0, far + 0.01), vec2(0.0, RADIUS), 0.005));
		float n = clamp(round(q.x / cell), 1.0, floor(far / cell));
		float m = clamp(round(abs(p.y) / cell), 1.0, floor((p.y > 0.0 ? far : 0.11) / cell));
		if (kind == 1) {
			// Точки через равные промежутки, как у армейских прицелов.
			black = max(black, spot(q - vec2(n * cell, 0.0), 0.0033));
			black = max(black, spot(vec2(p.x, abs(p.y) - m * cell), 0.0033));
		} else {
			float tall = mod(n, 5.0) < 0.5 ? 0.009 : 0.005;
			black = max(black, seg(q, vec2(n * cell, -tall), vec2(n * cell, tall), thin));
			float wide = mod(m, 5.0) < 0.5 ? 0.009 : 0.005;
			black = max(black, seg(vec2(q.x, abs(p.y)), vec2(0.0, m * cell), vec2(wide, m * cell), thin));
			// Ветки «ёлки»: чем дальше цель, тем ниже и тем больше снос.
			if (p.y > cell * 1.5) {
				float reach = floor(m * 0.8);
				float k = clamp(round(q.x / cell), 0.0, reach);
				black = max(black, spot(vec2(q.x - k * cell, p.y - m * cell), 0.0017));
			}
		}
	}
	return vec2(black, lit);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float d = length(p);
	vec2 out_way = d > 0.0 ? p / d : vec2(0.0);
	float inside = smoothstep(RADIUS + pixel, RADIUS - pixel, d);

	// Линза: к краю картинка растянута и делится на цвета.
	float bend = pow(clamp(d / RADIUS, 0.0, 1.0), 6.0);
	vec2 push = -out_way * bend * 0.018 / vec2(aspect, 1.0);
	vec3 view = vec3(
		textureLod(screen, SCREEN_UV + push * 1.25, bend * 1.6).r,
		textureLod(screen, SCREEN_UV + push, bend * 1.6).g,
		textureLod(screen, SCREEN_UV + push * 0.75, bend * 1.6).b);
	// Глаз сместился — тень наползает с этой стороны.
	float shade = smoothstep(RADIUS * 1.03, RADIUS * 0.8, length(p - shift));
	view *= mix(0.02, 1.0, shade * shade);
	view *= vec3(0.985, 1.0, 0.97);
	// Блик просветления по верхнему краю.
	view += vec3(0.12, 0.2, 0.32) * smoothstep(0.02, 0.0, abs(d - RADIUS * 0.975)) * smoothstep(-0.2, -1.0, p.y / max(d, 0.001)) * 0.35;
	vec2 mark = reticle(p) * step(d, RADIUS);
	view = mix(view, vec3(0.01), mark.x * 0.9);
	view = mix(view, vec3(1.0, 0.13, 0.06), mark.y);
	view += vec3(1.0, 0.1, 0.03) * exp(-d * 130.0) * 0.22;

	// Снаружи: размытый мир и чёрный корпус с тонким светом на кромке.
	vec3 blur = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785;
		blur += textureLod(screen, SCREEN_UV + vec2(cos(a) / aspect, sin(a)) * 0.022, 4.0).rgb;
	}
	blur *= 0.125 * 0.32 * smoothstep(1.05, 0.5, d);
	float wall = smoothstep(RADIUS + 0.085, RADIUS + 0.06, d);
	float lit = 0.5 - 0.5 * out_way.y;
	vec3 metal = vec3(0.016, 0.017, 0.019) + vec3(0.05, 0.055, 0.062) * lit * lit * (smoothstep(0.012, 0.0, abs(d - RADIUS - 0.052)) + 0.5 * smoothstep(0.004, 0.0, abs(d - RADIUS - 0.012)));
	metal *= smoothstep(-0.005, 0.02, d - RADIUS) * 0.8 + 0.2;
	vec3 body = mix(blur, metal, wall);
	COLOR = vec4(mix(body, view, inside), power);
}
