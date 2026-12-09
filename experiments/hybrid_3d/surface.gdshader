shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 base_color : source_color = vec4(0.25, 0.25, 0.18, 1.0);
uniform vec4 detail_color : source_color = vec4(0.35, 0.32, 0.23, 1.0);
uniform float density = 20.0;
uniform int material_kind = 0;
uniform int bake_pass = 0;
uniform bool vertex_colors = false;
uniform float emission_mask = 0.0;
uniform float bake_far = 100.0;
varying vec3 world_position;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cell = floor(world_position * density);
	float grain = floor(hash(cell) * 4.0) / 3.0;
	float broad = hash(floor(world_position * 2.5));
	float amount = grain * 0.16 + broad * 0.14;
	if (material_kind == 1) {
		// Long timber grain, with irregular dark seams.
		float seam = step(0.90, fract(world_position.x * 4.0));
		amount = grain * 0.3 + hash(vec3(floor(cell.x / 2.0), 0.0, floor(cell.z / 12.0))) * 0.35;
		amount *= 1.0 - seam * 0.85;
	}
	if (material_kind == 2) {
		// Rust islands and short vertical streaks.
		amount = step(0.80, hash(floor(world_position * 11.0))) * 0.30 + grain * 0.14;
	}
	if (material_kind == 3) {
		float row = floor(world_position.y * 6.0);
		float mortar = max(step(0.91, fract(world_position.y * 6.0)), step(0.95, fract((world_position.x + world_position.z) * 2.6 + row * 0.5)));
		amount = mix(grain * 0.5, 0.04, mortar);
	}
	if (material_kind == 4) {
		// Birch bark: pale trunk with broken horizontal dark marks.
		amount = step(0.75, hash(vec3(floor(cell.x / 3.0), floor(cell.y / 1.5), floor(cell.z / 3.0))));
	}
	vec3 color = mix(base_color.rgb, detail_color.rgb, amount);
	if (vertex_colors) { color *= COLOR.rgb; }
	ALBEDO = color;
	ROUGHNESS = 0.96;
	if (bake_pass > 0) {
		ALBEDO = vec3(0.0);
		if (bake_pass == 1) { EMISSION = color; }
		if (bake_pass == 2) { EMISSION = normalize(mat3(INV_VIEW_MATRIX) * NORMAL) * 0.5 + 0.5; }
		if (bake_pass == 3) {
			float depth = clamp(-VERTEX.z / bake_far, 0.0, 0.999999);
			vec3 encoded = fract(depth * vec3(1.0, 255.0, 65025.0));
			encoded -= encoded.yzz * vec3(1.0/255.0, 1.0/255.0, 0.0);
			EMISSION = encoded;
		}
		if (bake_pass == 4) { EMISSION = vec3(emission_mask); }
	}
}
