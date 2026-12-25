// Лёд: тёмная глубина, белые трещины внутри и яркая кромка.
shader_type spatial;

uniform vec3 deep : source_color = vec3(0.02, 0.13, 0.24);
uniform vec3 shallow : source_color = vec3(0.3, 0.68, 0.9);
uniform float glow = 0.5;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;

varying vec3 world_point;
varying vec3 local_view;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float vein(vec3 p) {
	float a = texture(noise_texture, p.xy * 0.22 + p.z * 0.13).r;
	float b = texture(noise_texture, p.zy * 0.31 - p.x * 0.09).r;
	return smoothstep(0.035, 0.0, abs(a - b));
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_point);
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float rim = pow(1.0 - max(dot(normal, to_eye), 0.0), 2.5);
	// Трещины на поверхности и в глубине: вторые смещаются, когда идёшь мимо.
	float near = vein(world_point);
	float inner = vein(world_point - to_eye * 0.5 + 3.7);
	float cloud = texture(noise_texture, (world_point.xz + world_point.y) * 0.17).r;
	vec3 color = mix(deep, shallow, cloud * 0.55 + rim * 0.6);
	color += vec3(0.45, 0.6, 0.7) * (near * 0.8 + inner * 0.35);
	float frost = smoothstep(0.35, 0.8, normal.y + (cloud - 0.5) * 0.8);
	ALBEDO = mix(color, vec3(0.82, 0.88, 0.96), frost);
	ROUGHNESS = mix(0.08 + near * 0.4, 0.8, frost);
	SPECULAR = 0.8;
	EMISSION = shallow * (rim * 0.7 + inner * 0.5 + 0.1) * glow * (1.0 - frost);
}
