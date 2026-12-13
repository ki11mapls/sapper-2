shader_type spatial;

#include "res://hub/bunker_cutaway.gdshaderinc"

uniform bool subsoil = false;
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!subsoil && cutaway_hides(world_point)) { discard; }
	vec2 grid_pos = world_point.xz / 4.0;
	vec2 derivative = max(fwidth(grid_pos), vec2(0.0001));
	vec2 cells = abs(fract(grid_pos - 0.5) - 0.5) / derivative;
	float line = 1.0 - min(min(cells.x, cells.y), 1.0);
	vec3 ground = vec3(0.397, 0.423, 0.374) + vec3(line * 0.035);
	ALBEDO = subsoil ? vec3(0.222, 0.202, 0.183) : ground;
	EMISSION = vec3(subsoil ? 0.045 : 0.0);
	ROUGHNESS = 1.0;
}



