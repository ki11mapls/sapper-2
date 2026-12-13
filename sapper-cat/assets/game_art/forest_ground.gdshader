shader_type spatial;
render_mode diffuse_burley;

uniform vec4 trail_color : source_color = vec4(0.455, 0.425, 0.383, 1.0);
uniform vec4 forest_color : source_color = vec4(0.307, 0.349, 0.292, 1.0);
uniform float trail_half_width = 2.6;
uniform float shoulder_start_z;
uniform float road_edge_z;
uniform float road_width;
uniform int segment_count;
uniform vec4 trail_segments[64];
varying vec3 ground_position;

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float ground_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 point = ground_position.xz;
	float nearest = 1000.0;
	for (int index = 0; index < segment_count; index++) {
		vec4 segment = trail_segments[index];
		if (point.y < min(segment.y, segment.w) - 2.0 || point.y > max(segment.y, segment.w) + 2.0) {
			continue;
		}
		vec2 along = segment.zw - segment.xy;
		vec2 offset = point - segment.xy;
		float fraction = clamp(dot(offset, along) / dot(along, along), 0.0, 1.0);
		vec2 distance_vector = offset - along * fraction;
		nearest = min(nearest, dot(distance_vector, distance_vector));
	}
	float edge = sqrt(nearest) - trail_half_width;
	edge += (ground_noise(point * 1.2) - 0.5) * 0.40;
	float forest_weight = smoothstep(-0.16, 0.24, edge);
	float litter = ground_noise(point * 1.4);
	float broad_patches = ground_noise(point * 0.38);
	float lowland = smoothstep(-2.0, 0.7, ground_position.y);
	vec3 forest = forest_color.rgb * (0.65 + 0.16 * lowland + 0.25 * broad_patches + 0.20 * litter);
	vec3 face = normalize(cross(dFdx(ground_position), dFdy(ground_position)));
	float rock = 1.0 - smoothstep(0.55, 0.81, abs(face.y));
	float layers = ground_noise(vec2(ground_position.x * 0.45 + ground_position.z * 0.45, ground_position.y * 3.6));
	forest = mix(forest, vec3(0.14 + 0.10 * layers), rock * 0.85);

	vec2 grid = point / 4.0;
	vec2 derivative = max(fwidth(grid), vec2(0.0001));
	vec2 grid_distance = abs(fract(grid - 0.5) - 0.5) / derivative;
	float line = 1.0 - min(min(grid_distance.x, grid_distance.y), 1.0);
	vec3 trail = trail_color.rgb * mix(0.91, 1.08, broad_patches);
	vec3 terrain_color = mix(trail, forest, forest_weight) + vec3(line * 0.016 * (1.0 - rock));
	float gravel_noise = ground_noise(point * 34.0);
	float shoulder = smoothstep(shoulder_start_z - 0.38, shoulder_start_z + 0.36, point.y);
	shoulder *= 1.0 - smoothstep(road_edge_z + road_width + 0.9, road_edge_z + road_width + 2.0, point.y);
	float gravel = 0.30 + 0.075 * gravel_noise + broad_patches * 0.04;
	terrain_color = mix(terrain_color, vec3(gravel) * vec3(1.055, 1.0, 0.937), shoulder);
	float road_pos = point.y - road_edge_z;
	float road = smoothstep(0.0, 0.15, road_pos) * (1.0 - smoothstep(road_width, road_width + 0.15, road_pos));
	float edge_band = max(1.0 - smoothstep(0.1, 0.24, abs(road_pos - 0.30)),
			1.0 - smoothstep(0.1, 0.24, abs(road_pos - road_width + 0.30)));
	vec3 asphalt = vec3(0.15 + gravel_noise * 0.036 + broad_patches * 0.027 + edge_band * 0.12);
	ALBEDO = mix(terrain_color, asphalt, road);
	ROUGHNESS = 1.0;
}
