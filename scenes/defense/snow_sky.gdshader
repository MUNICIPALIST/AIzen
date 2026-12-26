// Небо: полоса у горизонта, облака, планета, а внизу горы, столовые скалы
// пустыни, вулканы или чужие луны. Одно плавно переходит в другое.
shader_type sky;

uniform vec3 zenith : source_color = vec3(0.12, 0.24, 0.46);
uniform vec3 middle : source_color = vec3(0.42, 0.56, 0.74);
uniform vec3 glow : source_color = vec3(1.0, 0.62, 0.38);
uniform vec3 clouds : source_color = vec3(0.82, 0.86, 0.94);
uniform vec3 mountains : source_color = vec3(0.36, 0.46, 0.62);
// Сколько на горизонте пустыни, чужих лун, лавы и дыма.
uniform float mesas = 0.0;
uniform float alien = 0.0;
uniform float lava = 0.0;
uniform float smoke = 0.0;
// Вспышка молнии, её направление и рисунок, см. rain.gd.
uniform float lightning = 0.0;
uniform vec2 bolt = vec2(0.0);
uniform vec3 planet_direction = vec3(0.5, 0.4, -0.76);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.103));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.07) * 0.26 + noise(p * 4.3) * 0.15 + noise(p * 8.9) * 0.09;
}

// Острые гребни вместо круглых холмов.
float peaks(vec2 p) {
	float sum = 0.0;
	float size = 0.55;
	for (int i = 0; i < 4; i++) {
		sum += (1.0 - abs(noise(p) * 2.0 - 1.0)) * size;
		p = p * 2.13 + 7.1;
		size *= 0.48;
	}
	return sum;
}

// Высота горизонта: острые горы, плоские скалы или конусы вулканов.
float skyline(vec2 ring, float angle, float row) {
	float top = 0.05 - row * 0.014 + (0.15 - row * 0.025) * peaks(ring * (3.2 + row * 2.3) + row * 13.7);
	if (mesas > 0.0) {
		float n = noise(ring * (5.0 + row * 3.0) + row * 9.1);
		float flat_top = 0.035 + smoothstep(0.52, 0.58, n) * (0.1 - row * 0.02) + smoothstep(0.7, 0.73, n) * 0.035 + noise(ring * 40.0) * 0.008;
		top = mix(top, flat_top, mesas);
	}
	if (lava > 0.0) {
		// Конусы вулканов со срезанной верхушкой.
		float cell = angle * (1.3 + row * 0.5) + row * 2.1;
		float middle_of = fract(cell) - 0.5;
		float tall = 0.12 + hash(vec2(floor(cell), row)) * 0.1;
		float cone = min(tall - abs(middle_of) * (0.5 - row * 0.1), tall * 0.86) - row * 0.02 + noise(ring * 60.0) * 0.008;
		top = mix(top, max(cone, 0.03 + noise(ring * 9.0) * 0.03), lava);
	}
	return top;
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	float to_sun = max(dot(normalize(vec3(d.x, 0.0, d.z) + 0.0001), normalize(vec3(LIGHT0_DIRECTION.x, 0.0, LIGHT0_DIRECTION.z))), 0.0);
	vec3 color = mix(middle, zenith, smoothstep(0.05, 0.6, h));
	color = mix(color, glow, exp(-h * 7.0) * (0.25 + 0.75 * to_sun * to_sun));

	// Планета проступает сквозь дымку.
	vec3 pd = normalize(planet_direction);
	float r = acos(clamp(dot(d, pd), -1.0, 1.0)) / 0.2;
	if (r < 1.0) {
		vec3 n = normalize(d - pd * dot(d, pd) + vec3(0.0001));
		float lit = clamp(dot(n * r, LIGHT0_DIRECTION) + 0.45, 0.0, 1.0);
		vec3 face = vec3(0.72, 0.8, 0.95) * (0.75 + 0.25 * noise(vec2(d.y * 40.0, 3.0)));
		color = mix(color, face, lit * smoothstep(1.0, 0.97, r) * 0.55 * (1.0 - alien));
	}
	if (alien > 0.0) {
		// Огромная планета с кольцом, малая луна и сияние.
		vec3 giant = pd;
		vec3 side = normalize(cross(giant, vec3(0.25, 1.0, 0.1)));
		vec3 top_of = cross(side, giant);
		vec2 q = vec2(dot(d, side), dot(d, top_of)) / 0.3;
		if (dot(d, giant) > 0.0) {
			float far = length(q);
			vec3 n = vec3(q, sqrt(max(1.0 - far * far, 0.0)));
			float lit = clamp(dot(n, normalize(vec3(0.7, 0.45, 0.5))) + 0.15, 0.0, 1.0);
			vec3 face = mix(vec3(0.85, 0.5, 0.62), vec3(0.45, 0.72, 0.85), smoothstep(0.3, 0.7, noise(vec2(q.y * 9.0 + q.x * 1.2, 2.0) + noise(q * 5.0) * 0.4)));
			color = mix(color, mix(color, face * (0.2 + 0.8 * lit), 0.3 + lit * 0.6), smoothstep(1.0, 0.985, far) * alien);
			vec2 e = vec2(q.x * 0.98 + q.y * 0.2, (q.y - q.x * 0.2) * 4.6);
			float disc = length(e);
			float band = smoothstep(1.35, 1.42, disc) * smoothstep(2.15, 2.05, disc) * (0.55 + 0.45 * sin(disc * 34.0));
			float behind = step(0.0, q.y - q.x * 0.2) * smoothstep(1.02, 0.98, far);
			color = mix(color, vec3(0.95, 0.85, 0.9), band * (1.0 - behind) * 0.5 * alien);
		}
		float moon = acos(clamp(dot(d, normalize(vec3(0.75, 0.5, -0.3))), -1.0, 1.0)) / 0.055;
		color = mix(color, vec3(0.7, 0.95, 0.9), smoothstep(1.0, 0.93, moon) * 0.6 * alien);
		float veil = fbm(vec2(atan(d.z, d.x) * 3.0, TIME * 0.03 + d.y * 1.5));
		float stripe = pow(0.5 + 0.5 * sin(atan(d.z, d.x) * 22.0 + veil * 14.0), 3.0);
		color += mix(vec3(0.1, 0.9, 0.6), vec3(0.6, 0.25, 0.9), smoothstep(0.2, 0.6, d.y)) * stripe * smoothstep(0.45, 0.7, veil) * smoothstep(0.1, 0.3, d.y) * smoothstep(0.8, 0.4, d.y) * 0.35 * alien;
	}
	// Солнце: небольшой диск и мягкий ореол. Ярче белого почти не бывает,
	// иначе свечение заливает пол-экрана.
	float to_disc = max(dot(d, LIGHT0_DIRECTION), 0.0);
	vec3 sun_color = LIGHT0_COLOR / max(max(LIGHT0_COLOR.r, LIGHT0_COLOR.g), max(LIGHT0_COLOR.b, 0.001));
	color += sun_color * (smoothstep(0.99972, 0.99984, to_disc) * 1.5 + pow(to_disc, 1400.0) * 0.45);
	color += glow * pow(to_disc, 24.0) * 0.12;

	if (d.y > 0.02) {
		vec2 c = d.xz / (d.y + 0.12);
		float cloud = smoothstep(0.48, 0.78, fbm(c * 1.1 + TIME * 0.004));
		color = mix(color, mix(clouds, glow * 1.15, exp(-h * 4.0) * 0.6), cloud * 0.6 * smoothstep(0.02, 0.2, d.y));
	}

	if (lightning > 0.01) {
		// Облака светятся изнутри, до земли бьёт изломанная нить.
		float turn = atan(d.z, d.x) - bolt.x;
		turn -= 6.2831853 * round(turn / 6.2831853);
		float puff = fbm(d.xz / (max(d.y, 0.0) + 0.2) * 2.0 + bolt.y);
		color += vec3(0.5, 0.6, 1.0) * lightning * (0.12 + puff * 0.75 * exp(-turn * turn * 1.6)) * smoothstep(-0.05, 0.25, d.y);
		if (d.y > 0.0 && d.y < 0.55) {
			float bend = (noise(vec2(d.y * 15.0, bolt.y)) - 0.5) * 0.2 + (noise(vec2(d.y * 60.0, bolt.y + 5.0)) - 0.5) * 0.05;
			float off = abs(turn - bend * smoothstep(0.55, 0.3, d.y));
			float twig = abs(turn - bend - (0.32 - d.y) * 0.55 * step(d.y, 0.32));
			color += vec3(0.8, 0.88, 1.0) * lightning * (smoothstep(0.006, 0.001, off) * 3.0 + exp(-off * 60.0) * 0.5 + smoothstep(0.004, 0.001, twig) * step(0.14, d.y) * step(d.y, 0.32) * 1.4);
		}
	}

	// Три ряда гор: дальние тонут в дымке, на ближних виден снег и скалы.
	if (d.y < 0.24) {
		float angle = atan(d.z, d.x);
		vec2 ring = vec2(cos(angle), sin(angle));
		for (int i = 0; i < 3; i++) {
			float row = float(i);
			float top = skyline(ring, angle, row);
			float mask = smoothstep(top + 0.0025, top, d.y);
			if (mask <= 0.0) {
				continue;
			}
			// Склон светлый с той стороны, где солнце: сравниваем высоту рядом.
			vec2 aside = vec2(cos(angle + 0.012), sin(angle + 0.012));
			float next = skyline(aside, angle + 0.012, row);
			float grain = peaks(vec2(angle * 26.0 + row * 5.0, d.y * 55.0 + peaks(ring * 9.0) * 3.0));
			float lit = clamp(0.5 + (top - next) * 12.0 * sign(dot(LIGHT0_DIRECTION.xz, vec2(-ring.y, ring.x))) + (grain - 0.5) * 1.5, 0.0, 1.0);
			float bare = smoothstep(0.5, 0.72, grain + (top - d.y) * 2.2);
			vec3 white = mix(mountains * 0.72, mix(clouds, LIGHT0_COLOR, 0.25) * 0.95, lit);
			vec3 slope = mix(white, mountains * (0.3 + 0.35 * lit), bare * 0.75);
			// Слои песчаника.
			slope = mix(slope, mountains * (0.55 + 0.35 * lit + 0.7 * (noise(vec2(d.y * 95.0 + grain * 1.2 + row * 17.0, angle * 5.0)) * 0.65 + noise(vec2(d.y * 230.0 + grain, angle * 9.0)) * 0.35 - 0.5) * smoothstep(-0.02, 0.03, d.y)), mesas);
			if (lava > 0.0) {
				// Потоки лавы стекают от верхушки.
				float flow = abs(noise(vec2(angle * (30.0 + row * 9.0), d.y * 24.0 + row * 7.0)) - 0.5);
				float hot = smoothstep(0.045, 0.0, flow) * smoothstep(0.05, 0.14, d.y) + smoothstep(0.012, 0.0, top - d.y) * smoothstep(0.1, 0.13, top);
				slope = mix(slope, mountains * 0.35 + vec3(1.0, 0.3, 0.05) * hot * 1.5, lava);
			}
			float haze = 0.72 - row * 0.2 + smoothstep(0.06, 0.0, d.y) * 0.25;
			color = mix(color, mix(slope, mix(middle, glow, 0.3 * to_sun), clamp(haze, 0.0, 1.0)), mask);
		}
	}
	if (smoke > 0.0 && d.y > 0.0 && d.y < 0.6) {
		// Столбы дыма над горами и отсветы дальних взрывов.
		float angle = atan(d.z, d.x);
		for (int i = 0; i < 4; i++) {
			float lean = d.y * 0.35 + (fbm(vec2(d.y * 9.0 - TIME * 0.05, float(i) * 7.0)) - 0.5) * 0.25;
			float away = abs(angle - (-2.6 + float(i) * 1.55 + lean));
			float wide = 0.025 + d.y * 0.32;
			float puff = fbm(vec2(angle * 16.0 - d.y * 5.0, d.y * 14.0 - TIME * 0.08));
			color = mix(color, middle * 0.22, smoothstep(wide, 0.0, away) * smoothstep(0.28, 0.6, puff + 0.12) * smoothstep(0.6, 0.12, d.y) * 0.85 * smoke);
			float beat = floor(TIME * 0.45 + float(i) * 0.31);
			float flash = step(0.72, hash(vec2(beat, float(i)))) * exp(-fract(TIME * 0.45 + float(i) * 0.31) * 7.0);
			color += vec3(1.0, 0.45, 0.15) * flash * exp(-away * 7.0 - d.y * 11.0) * 0.9 * smoke;
		}
	}
	COLOR = color;
}
