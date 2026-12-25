// Стена городского дома: бетон между рядами окон, часть окон горит.
// Рисунок ложится по положению в мире, дом можно тянуть и поворачивать.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_texture : filter_linear_mipmap, repeat_enable;
uniform vec2 pane = vec2(1.3, 2.1);

varying vec3 world_point;
varying vec2 surface_uv;
varying float is_wall;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.103));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	is_wall = step(abs(normal.y), 0.6);
	vec3 along = normalize(vec3(normal.z, 0.0001, -normal.x));
	surface_uv = mix(world_point.xz, vec2(dot(world_point - MODEL_MATRIX[3].xyz, along), world_point.y), is_wall);
}

void fragment() {
	vec2 uv = surface_uv;
	vec3 wall = texture(albedo_texture, uv / 4.0).rgb;
	float stain = texture(mask_texture, vec2(uv.x * 0.3, uv.y * 0.04)).g;
	wall = vec3(dot(wall, vec3(0.33))) * vec3(0.36, 0.4, 0.48) * mix(1.0, 0.45, smoothstep(0.3, 0.8, stain));
	vec2 grid = uv / pane;
	vec2 cell = floor(grid);
	vec2 inside = abs(fract(grid) - 0.5);
	float soft = clamp(max(fwidth(grid.x), fwidth(grid.y)), 0.01, 0.5);
	float glass = smoothstep(0.36 + soft, 0.36, inside.x) * smoothstep(0.3 + soft, 0.3, inside.y) * is_wall * step(1.0, cell.y);
	// Светятся целые квартиры и этажи, а не отдельные стёкла вразброс.
	float home = hash(floor(cell * vec2(0.5, 1.0)) + floor(MODEL_MATRIX[3].xz));
	float floor_on = hash(vec2(cell.y, floor(MODEL_MATRIX[3].x) + 3.0));
	float lit = step(0.72, home) + step(0.88, floor_on);
	vec3 warm = mix(vec3(1.0, 0.55, 0.22), vec3(0.4, 0.75, 1.0), step(0.6, hash(cell.yy + 7.0 + floor(MODEL_MATRIX[3].zz))));
	// Внутри комнаты светлее у потолка, у некоторых окон шторы.
	float room = mix(0.35, 1.0, fract(grid.y)) * mix(1.0, 0.35, step(0.5, hash(cell + 11.0)) * step(0.5, fract(grid.x * 2.0)));
	ALBEDO = mix(wall, vec3(0.012, 0.016, 0.024), glass);
	EMISSION = warm * min(lit, 1.0) * glass * room * 1.7;
	ROUGHNESS = mix(0.75, 0.12, glass);
	METALLIC = glass * 0.4;
	SPECULAR = 0.5;
}
