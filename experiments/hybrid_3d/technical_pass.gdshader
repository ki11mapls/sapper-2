shader_type spatial;
render_mode unshaded, fog_disabled;

uniform int bake_pass = 3;
uniform float bake_far = 100.0;
uniform float emission_mask = 0.0;
varying highp float view_depth;

void vertex() {
	view_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	if (bake_pass == 2) {
		ALBEDO = normalize(mat3(INV_VIEW_MATRIX) * NORMAL) * 0.5 + 0.5;
	} else if (bake_pass == 3) {
		highp float depth = clamp(view_depth / bake_far, 0.0, 0.999999);
		// Keep data away from black/white color conversions, with wide bins
		// that tolerate framebuffer/PNG rounding. Precision at far=100: 3 mm.
		highp float packed = floor(depth * 32767.0 + 0.5);
		highp vec3 digits = vec3(floor(packed / 1024.0), mod(floor(packed / 32.0), 32.0), mod(packed, 32.0));
		ALBEDO = (digits + 16.0) / 63.0;
	} else {
		ALBEDO = vec3(emission_mask);
	}
}
