shader_type spatial;
// Костюм бойца. Один шейдер на всех: цвета выбирает игрок, а где плита, где
// ткань и где свет, хранит карта mask_map:
//   красный — материал (0 ткань, 0.25 стекло, 0.5 металл, 1 плита),
//   зелёный — 0.5 цветная вставка, 1 свет,
//   синий — тени в щелях, альфа — кромки (потёртости) и впадины (грязь).

uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_map : filter_linear_mipmap_anisotropic;
uniform vec3 main_color : source_color = vec3(0.42, 0.45, 0.5);
uniform vec3 trim_color : source_color = vec3(0.16, 0.17, 0.2);
uniform vec3 cloth_color : source_color = vec3(0.035, 0.038, 0.045);
uniform vec3 glow_color : source_color = vec3(0.1, 0.75, 1.0);
uniform float glow_power = 2.6;
// 0 — ровная краска, 1 — цифровой камуфляж, 2 — соты, 3 — тигровые полосы.
uniform int pattern = 0;
uniform float wear = 1.0;
// Подсветка силуэта: в меню и чтобы боец не терялся в темноте.
uniform float rim = 0.12;
// Покупки: ступени брони (плёнка из сот) и скорости (свет на сапогах), регенерация.
uniform float armor = 0.0;
uniform float speed = 0.0;
uniform float regen = 0.0;
// Угол обзора рук от первого лица. Ноль — как у камеры.
uniform float fov = 0.0;
// Нашивка со знаком игры: на спине (высота, ширина) и на плечах (от середины тела, ширина). Ноль — нет.
uniform sampler2D emblem : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 patch_back = vec2(0.0);
uniform vec2 patch_arm = vec2(0.0);

// Место точки на бойце, стоящем с разведёнными руками: рисунок не ползёт при ходьбе.
varying vec3 own;

void vertex() {
	own = CUSTOM0.xyz;
	if (fov > 0.0) {
		float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
		float size = sign(PROJECTION_MATRIX[1][1]) / tan(radians(fov) * 0.5);
		PROJECTION_MATRIX[1][1] = size;
		PROJECTION_MATRIX[0][0] = size / aspect;
		Z_CLIP_SCALE = 0.3;
	}
}

float hash(vec3 p) {
	uvec3 c = uvec3(ivec3(floor(p)) + 4096);
	uint n = c.x * 73856093u ^ c.y * 19349663u ^ c.z * 83492791u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	return float((n ^ (n >> 16u)) & 0xFFFFu) / 65535.0;
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float hexes(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	return 0.5 - max(q.x, dot(q, vec2(0.5, 0.8660254)));
}

// Знак в прямоугольнике: at — место от его середины, вверх — плюс, width — ширина.
float stamp(vec2 at, float width) {
	vec2 place = at / vec2(width, -width * 1.25) + 0.5;
	return place.x > 0.0 && place.x < 1.0 && place.y > 0.0 && place.y < 1.0 ? texture(emblem, place).a : 0.0;
}

void fragment() {
	vec4 mask = texture(mask_map, UV);
	float plate = smoothstep(0.68, 0.86, mask.r);
	float metal = smoothstep(0.32, 0.44, mask.r) * (1.0 - plate);
	float glass = 1.0 - smoothstep(0.05, 0.09, abs(mask.r - 0.25));
	float cloth = (1.0 - plate) * (1.0 - metal) * (1.0 - glass);
	float light = smoothstep(0.7, 0.88, mask.g);
	float accent = smoothstep(0.2, 0.38, mask.g) * (1.0 - light);
	float grain = noise(own * 90.0) * 0.6 + noise(own * 260.0) * 0.4;
	float spots = noise(own * 17.0);
	// Сколы идут пятнами, а не ровной белой каймой по каждому краю.
	float chips = smoothstep(0.42, 0.68, noise(own * 34.0) * 0.6 + spots * 0.4);
	float worn = smoothstep(0.66, 0.86, mask.a + (grain - 0.5) * 0.42) * (0.18 + 0.82 * chips) * wear;
	// Грязь в щелях и подтёками вниз, а сапоги в пыли.
	float streaks = noise(vec3(own.x * 60.0, own.y * 5.0, own.z * 60.0));
	float dirt = smoothstep(0.5, 0.3, mask.a) * 0.7 + smoothstep(0.55, 0.95, streaks) * 0.22 + smoothstep(0.55, 0.85, spots) * 0.12;
	float dust = smoothstep(0.42, 0.0, own.y) * (0.35 + 0.65 * noise(own * 24.0));

	vec3 paint = main_color;
	if (pattern == 1) {
		vec3 cell = floor(own * 62.0) / 62.0;
		float n = noise(cell * 13.0) * 0.65 + noise(cell * 31.0) * 0.35;
		paint = n > 0.58 ? main_color * 0.45 : n < 0.40 ? mix(main_color, trim_color, 0.7) : main_color;
	} else if (pattern == 2) {
		vec2 flat_place = vec2(abs(NORMAL.x) > 2.0 ? own.z : own.x + own.z, own.y) * 34.0;
		float width = fwidth(flat_place.x) + fwidth(flat_place.y);
		float line = 1.0 - smoothstep(0.03, 0.05 + width * 0.5, hexes(flat_place));
		paint = mix(main_color, main_color * 0.42, line * (1.0 - smoothstep(0.5, 1.4, width)));
		paint = mix(paint, trim_color, 0.5 * smoothstep(0.52, 0.6, noise(own * 6.0)));
	} else if (pattern == 3) {
		float wave = sin((own.y * 1.5 + abs(own.x) * 0.9 + own.z * 0.5) * 42.0 + noise(own * 9.0) * 7.0);
		paint = mix(main_color, main_color * 0.22, smoothstep(0.28, 0.42, wave));
	}
	paint = mix(paint, trim_color, accent);

	// Нашивка: краска по трафарету, стёртая там же, где и плита.
	float sign_here = 0.0;
	if (patch_back.y > 0.0 && own.z < -0.06) {
		sign_here = stamp(vec2(-own.x, own.y - patch_back.x), patch_back.y);
	}
	if (patch_arm.y > 0.0 && own.y > 1.38 && abs(own.x) > 0.15) {
		// Рука опущена: наружу смотрит то, что у стоящего с разведёнными руками сверху.
		sign_here = max(sign_here, stamp(vec2(-(own.z + 0.052) * sign(own.x), patch_arm.x - abs(own.x)), patch_arm.y));
	}
	sign_here *= 1.0 - 0.75 * smoothstep(0.45, 0.75, noise(own * 120.0) * 0.5 + chips * 0.5) * wear;

	// Плетение ткани видно только вблизи.
	vec3 thread = own * 520.0;
	float close = 1.0 - smoothstep(0.5, 1.6, length(fwidth(thread)));
	float weave = sin(thread.x + thread.y) * sin(thread.y - thread.z) * close;

	// Каждая плита чуть своего тона, как из разных партий.
	float tone = 0.86 + 0.28 * noise(own * vec3(9.0, 6.0, 9.0));
	vec3 color = paint * tone * (0.92 + grain * 0.16) * plate;
	color += mix(vec3(0.075, 0.078, 0.085), trim_color, accent * 0.8) * metal * (0.8 + grain * 0.4);
	color += mix(cloth_color * (0.8 + 0.5 * spots), trim_color * 0.6, accent) * cloth * (1.0 + weave * 0.45);
	color += vec3(0.008, 0.009, 0.012) * glass;
	color = mix(color, dot(main_color, vec3(0.3, 0.6, 0.1)) > 0.45 ? vec3(0.03) : vec3(0.74), sign_here * (1.0 - light) * (1.0 - glass) * 0.92);
	// Под краской сначала тёмная грунтовка, потом голый металл.
	color = mix(color, vec3(0.11, 0.10, 0.095), smoothstep(0.0, 0.35, worn) * plate * 0.55);
	color = mix(color, vec3(0.40, 0.395, 0.39), smoothstep(0.35, 0.9, worn) * (plate * 0.9 + metal * 0.5));
	color *= 1.0 - dirt * (plate + metal) * 0.7;
	color = mix(color, vec3(0.20, 0.175, 0.145), dust * 0.2 * (1.0 - light));
	color = mix(color, glow_color * 0.12, light);

	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ALBEDO = color;
	METALLIC = mix(plate * 0.35 * (1.0 - sign_here) + metal * 0.8, 0.95, smoothstep(0.35, 0.9, worn) * (plate + metal)) * (1.0 - light) * (1.0 - dust * 0.6);
	float rough = plate * (0.40 + grain * 0.12 + streaks * 0.10 + dirt * 0.3) + metal * (0.34 + grain * 0.22) + cloth * (0.82 - weave * 0.08) + glass * 0.05;
	rough = mix(rough, 0.9, dust * 0.35 * (1.0 - glass));
	ROUGHNESS = mix(rough, 0.09, light);
	SPECULAR = 0.5;
	AO = mask.b;
	AO_LIGHT_AFFECT = 0.35;
	RIM = rim;
	RIM_TINT = 0.4;
	vec3 shine = glow_color * light * glow_power * (0.2 + 1.25 * pow(1.0 - facing, 1.3)) * (0.35 + 0.65 * mask.b);
	if (armor > 0.0) {
		// Соты видны по краю силуэта, а волна света проходит снизу вверх.
		float cells = 1.0 - smoothstep(0.02, 0.09, hexes(vec2(own.x + own.z, own.y) * 26.0));
		float wave = smoothstep(0.86, 1.0, sin(own.y * 4.0 - TIME * 1.6));
		shine += glow_color * (0.12 + cells * 0.7) * (pow(1.0 - facing, 2.0) + wave * 0.35) * armor * 0.3;
	}
	// Ступень скорости — ещё одно кольцо на голени.
	float ring = 1.0 - smoothstep(0.007, 0.011, abs(own.y - 0.16));
	ring = max(ring, step(1.5, speed) * (1.0 - smoothstep(0.007, 0.011, abs(own.y - 0.20))));
	ring = max(ring, step(2.5, speed) * (1.0 - smoothstep(0.007, 0.011, abs(own.y - 0.24))));
	shine += glow_color * ring * step(0.5, speed) * 2.0;
	// Регенерация бьётся, как сердце, посреди груди.
	float heart = 1.0 - smoothstep(0.02, 0.034, length(own.xy - vec2(0.0, 1.24)));
	shine += vec3(0.1, 1.0, 0.35) * heart * regen * (1.0 + sin(TIME * 4.0) * 0.5);
	EMISSION = shine;
}
