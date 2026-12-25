shader_type spatial;
// Краска поверх металла. Щели остаются тёмными, а на сколах виден металл.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 color_c : source_color;
uniform int pattern = 0;
uniform float paint_metallic = 0.15;
uniform float paint_roughness = 0.5;
uniform float glow = 0.0;
// Угол обзора пушки в руках. Ноль — как у камеры.
uniform float fov = 0.0;

varying vec3 place;
varying vec3 side;

void vertex() {
	place = VERTEX;
	side = abs(NORMAL);
	if (fov > 0.0) {
		float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
		float size = sign(PROJECTION_MATRIX[1][1]) / tan(radians(fov) * 0.5);
		PROJECTION_MATRIX[1][1] = size;
		PROJECTION_MATRIX[0][0] = size / aspect;
		// Пушка не протыкает стену, к которой подошли вплотную.
		Z_CLIP_SCALE = 0.3;
	}
}

float random(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(random(cell), random(cell + vec3(1, 0, 0)), random(cell + vec3(0, 1, 0)), random(cell + vec3(1, 1, 0)));
	vec4 b = vec4(random(cell + vec3(0, 0, 1)), random(cell + vec3(1, 0, 1)), random(cell + vec3(0, 1, 1)), random(cell + vec3(1, 1, 1)));
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}

// Плоские координаты с той стороны, откуда смотрим.
vec2 flat_place() {
	if (side.x > side.y && side.x > side.z) {
		return place.zy;
	}
	return side.y > side.z ? place.zx : place.xy;
}

float hex_edge(vec2 p) {
	vec2 step_size = vec2(1.0, 1.732);
	vec2 a = mod(p, step_size) - step_size * 0.5;
	vec2 b = mod(p + step_size * 0.5, step_size) - step_size * 0.5;
	vec2 q = abs(dot(a, a) < dot(b, b) ? a : b);
	return max(dot(q, vec2(0.5, 0.866)), q.x);
}

void fragment() {
	vec3 metal = texture(albedo_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	float light = dot(metal, vec3(0.3, 0.6, 0.1));
	vec3 color = color_a;
	float shine = 0.0;
	vec2 p = flat_place();
	if (pattern == 1) {
		float big = noise(place * 17.0) * 0.65 + noise(place * 41.0) * 0.35;
		float small = noise(place * 23.0 + 40.0) * 0.65 + noise(place * 55.0) * 0.35;
		color = mix(color, color_c, smoothstep(0.54, 0.56, small));
		color = mix(color, color_b, smoothstep(0.55, 0.57, big));
	} else if (pattern == 2) {
		float line = fract((p.x + p.y * 0.7) * 5.0);
		color = mix(color, color_c, step(0.52, line) * step(line, 0.86));
		float bright = step(0.6, line) * step(line, 0.78);
		color = mix(color, color_b, bright);
		shine = bright;
	} else if (pattern == 3) {
		float edge = smoothstep(0.42, 0.47, hex_edge(p * 34.0));
		vec3 neon = mix(color_b, color_c, smoothstep(-0.5, 0.05, place.z));
		color = mix(color, neon, edge);
		shine = edge;
	} else if (pattern == 4) {
		vec2 weave = p * 110.0;
		float cell = mod(floor(weave.x) + floor(weave.y), 2.0);
		float thread = cell > 0.5 ? abs(fract(weave.x) - 0.5) : abs(fract(weave.y) - 0.5);
		color = mix(color_b, color_a, smoothstep(0.1, 0.5, thread));
		color = mix(color, color_c, step(abs(fract(p.x * 3.0) - 0.5), 0.035));
	}
	// Щели и сколы: краска стёрта там, где металл светлее всего.
	float worn = smoothstep(0.42, 0.7, light + noise(place * 90.0) * 0.12);
	float cover = smoothstep(0.012, 0.05, light) * (1.0 - worn);
	float shade = clamp(0.62 + light * 2.2, 0.55, 1.15) * mix(0.55, 1.0, orm.r);
	ALBEDO = mix(metal, color * shade, cover);
	AO = orm.r;
	ROUGHNESS = mix(orm.g, clamp(paint_roughness + (orm.g - 0.5) * 0.35, 0.08, 1.0), cover);
	METALLIC = mix(orm.b, paint_metallic, cover);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	EMISSION = color * shine * glow * cover;
}
