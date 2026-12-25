// Морозный рассвет: тёплая полоса у горизонта, горы, облака и бледная планета.
shader_type sky;

uniform vec3 zenith : source_color = vec3(0.12, 0.24, 0.46);
uniform vec3 middle : source_color = vec3(0.42, 0.56, 0.74);
uniform vec3 glow : source_color = vec3(1.0, 0.62, 0.38);
uniform vec3 clouds : source_color = vec3(0.82, 0.86, 0.94);
uniform vec3 mountains : source_color = vec3(0.36, 0.46, 0.62);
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
	color += LIGHT0_COLOR * pow(max(dot(d, LIGHT0_DIRECTION), 0.0), 900.0) * 6.0;
	color += glow * pow(max(dot(d, LIGHT0_DIRECTION), 0.0), 12.0) * 0.35;

	if (d.y > 0.02) {
		vec2 c = d.xz / (d.y + 0.12);
		float cloud = smoothstep(0.48, 0.78, fbm(c * 1.1 + TIME * 0.004));
		color = mix(color, mix(clouds, glow * 1.15, exp(-h * 4.0) * 0.6), cloud * 0.6 * smoothstep(0.02, 0.2, d.y));
	}

	// Три ряда гор: дальние тонут в дымке, на ближних виден снег и скалы.
	if (d.y < 0.24) {
		float angle = atan(d.z, d.x);
		vec2 ring = vec2(cos(angle), sin(angle));
		for (int i = 0; i < 3; i++) {
			float row = float(i);
			float top = 0.05 - row * 0.014 + (0.15 - row * 0.025) * peaks(ring * (3.2 + row * 2.3) + row * 13.7);
			float mask = smoothstep(top + 0.0025, top, d.y);
			if (mask <= 0.0) {
				continue;
			}
			// Склон светлый с той стороны, где солнце: сравниваем высоту рядом.
			vec2 aside = vec2(cos(angle + 0.012), sin(angle + 0.012));
			float next = 0.05 - row * 0.014 + (0.15 - row * 0.025) * peaks(aside * (3.2 + row * 2.3) + row * 13.7);
			float grain = peaks(vec2(angle * 26.0 + row * 5.0, d.y * 55.0 + peaks(ring * 9.0) * 3.0));
			float lit = clamp(0.5 + (top - next) * 12.0 * sign(dot(LIGHT0_DIRECTION.xz, vec2(-ring.y, ring.x))) + (grain - 0.5) * 1.5, 0.0, 1.0);
			float bare = smoothstep(0.5, 0.72, grain + (top - d.y) * 2.2);
			vec3 white = mix(mountains * 0.72, mix(clouds, LIGHT0_COLOR, 0.25) * 0.95, lit);
			vec3 slope = mix(white, mountains * (0.3 + 0.35 * lit), bare * 0.75);
			float haze = 0.72 - row * 0.2 + smoothstep(0.06, 0.0, d.y) * 0.25;
			color = mix(color, mix(slope, mix(middle, glow, 0.3 * to_sun), clamp(haze, 0.0, 1.0)), mask);
		}
	}
	COLOR = color;
}
