uniform bool cutaway = false;
uniform mat4 cutaway_world_to_bunker;
uniform vec3 cutaway_view_direction;
uniform vec4 cutaway_room;
uniform vec4 cutaway_passage;
uniform float cutaway_floor;

bool cutaway_hits_box(vec3 point, vec3 ray, vec3 lower, vec3 upper) {
	vec3 safe_ray = mix(ray, vec3(0.00001), lessThan(abs(ray), vec3(0.00001)));
	vec3 a = (lower - point) / safe_ray;
	vec3 b = (upper - point) / safe_ray;
	vec3 near_hit = min(a, b);
	vec3 far_hit = max(a, b);
	return max(max(near_hit.x, near_hit.y), max(near_hit.z, 0.0))
		<= min(min(far_hit.x, far_hit.y), far_hit.z);
}

bool cutaway_hits_floor(vec2 point, vec4 bounds) {
	return all(greaterThanEqual(point, bounds.xy)) && all(lessThanEqual(point, bounds.zw));
}

bool cutaway_hides(vec3 sample_position) {
	if (!cutaway) {
		return false;
	}
	vec3 point = (cutaway_world_to_bunker * vec4(sample_position, 1.0)).xyz;
	vec3 ray = (cutaway_world_to_bunker * vec4(cutaway_view_direction, 0.0)).xyz;
	float to_floor = (cutaway_floor + 0.012 - point.y) / ray.y;
	if (to_floor >= 0.0) {
		vec2 floor_point = (point + ray * to_floor).xz;
		if (cutaway_hits_floor(floor_point, cutaway_room) || cutaway_hits_floor(floor_point, cutaway_passage)) {
			return true;
		}
	}
	// Include the faces that remain visible after the camera-side walls and roof are hidden.
	float wall_top = cutaway_floor + 2.96;
	return cutaway_hits_box(point, ray,
			vec3(cutaway_room.x, cutaway_floor, cutaway_room.y),
			vec3(cutaway_room.x + 0.25, wall_top, cutaway_room.w))
		|| cutaway_hits_box(point, ray,
			vec3(cutaway_room.x, cutaway_floor, cutaway_room.y),
			vec3(cutaway_room.z, wall_top, cutaway_room.y + 0.18))
		|| cutaway_hits_box(point, ray,
			vec3(cutaway_passage.x, cutaway_floor, cutaway_passage.y),
			vec3(cutaway_passage.x + 0.28, cutaway_floor + 2.7, cutaway_passage.w));
}

