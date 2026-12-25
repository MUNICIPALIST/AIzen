// Брызги от капли: крошечная корона, пять капелек разлетаются и падают.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

varying flat float age;
varying flat float luck;
varying float away;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	luck = fract(MODEL_MATRIX[3].x * 7.31 + MODEL_MATRIX[3].z * 3.17);
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - centre + vec3(0.001)));
	float size = 0.8 + luck * 0.9;
	vec3 point = centre + side * VERTEX.x * size + vec3(0.0, (VERTEX.y + 0.07) * size, 0.0);
	// Брызги на крыше над головой не видны: потолок тоньше шага капли.
	if (centre.y > CAMERA_POSITION_WORLD.y + 0.1) {
		point = centre;
	}
	away = length(CAMERA_POSITION_WORLD - centre);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(point, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float shape = 0.0;
	for (int i = 0; i < 5; i++) {
		float n = fract(luck * 13.7 + float(i) * 0.618);
		vec2 drop = vec2((float(i) - 2.0) * 0.36 * age + (n - 0.5) * 0.2, 0.06 + (2.2 + n * 1.3) * age - 3.2 * age * age);
		shape += smoothstep(0.1, 0.02, length((p - drop) * vec2(1.0, 0.72)));
	}
	// Сам всплеск у земли.
	shape += smoothstep(0.12, 0.0, abs(length(p * vec2(1.0, 3.2)) - age * 0.8)) * (1.0 - age) * 0.7;
	ALBEDO = vec3(0.8, 0.88, 1.0);
	NORMAL = VIEW;
	ROUGHNESS = 1.0;
	ALPHA = min(shape, 1.0) * (1.0 - age * age) * 0.95 * smoothstep(0.4, 1.2, away) * smoothstep(17.0, 9.0, away);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.35 + 0.8 * pow(max(dot(-VIEW, LIGHT), 0.0), 4.0));
}
