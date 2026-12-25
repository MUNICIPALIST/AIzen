shader_type spatial;
// Самый лёгкий материал, но с дырами: для разрушенных зданий.
render_mode unshaded, shadows_disabled, fog_disabled, specular_disabled, cull_disabled;
#include "res://scenes/buildings/ruin.gdshaderinc"

uniform vec4 color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 shine : source_color = vec4(0.0, 0.0, 0.0, 1.0);

varying flat vec3 look;
varying vec3 world_point;

void vertex() {
	vec3 side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	look = color.rgb * (0.5 + 0.22 * side.y + 0.3 * max(dot(side, vec3(0.45, 0.6, 0.66)), 0.0)) + shine.rgb;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ruin = get_ruin(world_point);
	if (ruin > 0.5) {
		discard;
	}
	ALBEDO = look * (1.0 - 0.7 * smoothstep(0.1, 0.4, ruin));
}
