shader_type spatial;
render_mode cull_disabled;

uniform vec4 tint : source_color;
uniform vec3 view_start;
uniform vec3 view_end;
uniform float opening = 0.0;
varying vec3 world_point;
#include "res://hub/bunker_cutaway.gdshaderinc"

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cutaway_hides(world_point)) { discard; }
	vec3 ray = view_end - view_start;
	float progress = clamp(dot(world_point - view_start, ray) / max(dot(ray, ray), 0.01), 0.0, 1.0);
	float distance_to_view = length(world_point - (view_start + ray * progress));
	if (progress > 0.05 && distance_to_view < opening) { discard; }
	ALBEDO = tint.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
}




