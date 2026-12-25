// Небо: полоса у горизонта, облака, планета, а внизу горы, столовые скалы
// пустыни или ночной город. Одно плавно переходит в другое.
shader_type sky;

uniform vec3 zenith : source_color = vec3(0.12, 0.24, 0.46);
uniform vec3 middle : source_color = vec3(0.42, 0.56, 0.74);
uniform vec3 glow : source_color = vec3(1.0, 0.62, 0.38);
uniform vec3 clouds : source_color = vec3(0.82, 0.86, 0.94);
uniform vec3 mountains : source_color = vec3(0.36, 0.46, 0.62);
// Сколько на горизонте пустыни, города и дыма войны.
uniform float mesas = 0.0;
uniform float city = 0.0;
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

// Высота горизонта: острые горы, плоские скалы или крыши домов.
float skyline(vec2 ring, float angle, float row) {
	float top = 0.05 - row * 0.014 + (0.15 - row * 0.025) * peaks(ring * (3.2 + row * 2.3) + row * 13.7);
	if (mesas > 0.0) {
		float n = noise(ring * (5.0 + row * 3.0) + row * 9.1);
		float flat_top = 0.035 + smoothstep(0.52, 0.58, n) * (0.1 - row * 0.02) + smoothstep(0.7, 0.73, n) * 0.035 + noise(ring * 40.0) * 0.008;
		top = mix(top, flat_top, mesas);
	}
	if (city > 0.0) {
		float cell = floor(angle * (22.0 + row * 9.0) + row * 5.0);
		float tall = hash(vec2(cell, row + 3.0));
		top = mix(top, 0.05 + tall * tall * (0.21 - row * 0.045) + noise(ring * 3.0 + row) * 0.05, city);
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
		color = mix(color, face, lit * smoothstep(1.0, 0.97, r) * 0.55);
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
			slope = mix(slope, mountains * (0.55 + 0.35 * lit + 0.25 * sin(d.y * 240.0 + grain * 3.0)), mesas);
			if (city > 0.0) {
				vec2 grid = vec2(angle * (22.0 + row * 9.0) * 7.0, d.y * (230.0 - row * 30.0));
				vec2 pane = abs(fract(grid) - 0.5);
				float on = step(0.62, hash(floor(grid) + row * 31.0)) * step(max(pane.x, pane.y), 0.32);
				vec3 lamp = mix(vec3(1.0, 0.62, 0.3), vec3(0.35, 0.75, 1.0), step(0.7, hash(floor(grid * 0.15) + 5.0)));
				slope = mix(slope, mountains * 0.22 + lamp * on * (0.55 + row * 0.35), city);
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
