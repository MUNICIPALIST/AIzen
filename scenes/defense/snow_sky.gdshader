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

	// Два ряда гор.
	float angle = atan(d.z, d.x);
	vec2 ring = vec2(cos(angle), sin(angle));
	float far = 0.05 + 0.15 * fbm(ring * 5.0 + 7.0);
	float near = 0.02 + 0.12 * fbm(ring * 9.0 + 31.0);
	color = mix(color, mix(mountains, middle, 0.45), smoothstep(far + 0.004, far, d.y));
	float ridge = fbm(vec2(angle * 14.0, d.y * 30.0));
	color = mix(color, mix(mountains * 0.75, clouds * 1.05, smoothstep(0.45, 0.6, ridge)), smoothstep(near + 0.003, near, d.y) * 0.8);
	COLOR = color;
}
