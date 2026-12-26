shader_type spatial;
render_mode cull_disabled;
// Знамя базы: чёрная ткань со знаком и полосой цвета команды. Висит на
// перекладине, поэтому верх неподвижен, а низ колышется сильнее всего.

uniform sampler2D emblem : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 team_color : source_color = vec3(0.3, 0.7, 1.0);
uniform vec2 size = vec2(1.5, 3.7);

varying float fold;

float wave(vec2 place, float shift) {
	float low = smoothstep(0.0, 1.0, place.y);
	return low * (sin(place.y * 5.0 - TIME * 2.3 + shift) * 0.13 + sin(place.x * 5.5 + place.y * 3.0 - TIME * 3.1 + shift) * 0.06
		+ sin(TIME * 0.7 + shift) * 0.12);
}

void vertex() {
	float shift = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 0.4;
	fold = wave(UV, shift);
	float side = (wave(UV + vec2(0.02, 0.0), shift) - fold) / (0.02 * size.x);
	float down = (wave(UV + vec2(0.0, 0.02), shift) - fold) / (0.02 * size.y);
	VERTEX.z += fold;
	NORMAL = normalize(vec3(-side, down, 1.0));
}

void fragment() {
	// С изнанки знак тоже не должен быть зеркальным.
	vec2 place = vec2(FRONT_FACING ? UV.x : 1.0 - UV.x, UV.y) * size;
	// Низ срезан под углом букв названия, рядом — два разреза от когтей.
	float cut = place.x * 0.42;
	float edge = size.y - 0.66 + cut;
	float tear = min(abs(place.x - 0.98 - (size.y - place.y) * 0.42) - 0.045 * smoothstep(size.y - 1.15, size.y - 0.4, place.y),
		abs(place.x - 0.62 - (size.y - place.y) * 0.42) - 0.035 * smoothstep(size.y - 0.95, size.y - 0.4, place.y));
	if (place.y > edge || (tear < 0.0 && place.y > size.y - 1.15)) {
		discard;
	}
	const float WIDTH = 1.12;
	vec2 at = (place - vec2((size.x - WIDTH) * 0.5, 0.42)) / vec2(WIDTH, WIDTH * 1.25);
	float sign_here = at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0 ? texture(emblem, at).a : 0.0;
	float band = step(edge - 0.62, place.y) * step(place.y, edge - 0.34);
	float hem = step(min(min(place.x, size.x - place.x), place.y), 0.045);
	// Плетение видно вблизи, дальше сливается в ровный цвет.
	vec2 thread = place * 420.0;
	float weave = sin(thread.x) * sin(thread.y) * (1.0 - smoothstep(0.5, 2.0, length(fwidth(thread))));
	vec3 color = vec3(0.022, 0.023, 0.026);
	color = mix(color, team_color * 0.6, max(band, hem));
	color = mix(color, vec3(0.82), sign_here);
	ALBEDO = color * (1.0 + weave * 0.2);
	ROUGHNESS = 0.86;
	SPECULAR = 0.25;
	// Днём ткань просвечивает, ночью полоса чуть светится: свою базу видно издалека.
	BACKLIGHT = color * 0.35;
	EMISSION = team_color * band * 0.35 + vec3(0.06) * sign_here;
}
