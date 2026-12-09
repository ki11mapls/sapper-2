shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D color_pass : source_color, filter_nearest, repeat_disable;
uniform sampler2D depth_pass : filter_nearest, repeat_disable;
uniform sampler2D emission_pass : filter_nearest, repeat_disable;
uniform sampler2D lighting_pass : filter_nearest, repeat_disable;
uniform mat4 bake_transform;
uniform vec2 coverage = vec2(60.0, 45.0);
uniform float bake_far = 100.0;
uniform float window_emission = 1.0;
uniform bool unlit_art = false;
uniform bool depth_rgb5 = false;

void fragment() {
	vec4 color = texture(color_pass, UV);
	if (color.a < 0.5) { discard; }
	vec3 encoded = texture(depth_pass, UV).rgb;
	float distance = dot(encoded, vec3(1.0, 1.0/255.0, 1.0/65025.0)) * bake_far;
	if (depth_rgb5) {
		vec3 digits = clamp(floor(encoded * 63.0 + 0.5) - 16.0, vec3(0.0), vec3(31.0));
		distance = dot(digits, vec3(1024.0, 32.0, 1.0)) / 32767.0 * bake_far;
	}
	vec3 baked_view = vec3((UV.x - 0.5) * coverage.x, (0.5 - UV.y) * coverage.y, -distance);
	vec3 world = (bake_transform * vec4(baked_view, 1.0)).xyz;
	vec3 view = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * vec4(view, 1.0);
	// Compatibility uses OpenGL NDC [-1, 1]. Forward+/Mobile use [0, 1].
	DEPTH = clip.z / clip.w;
	if (CURRENT_RENDERER == RENDERER_COMPATIBILITY) { DEPTH = DEPTH * 0.5 + 0.5; }
	// The proxy geometry generates this dynamic pass, including real shadow maps.
	vec3 illumination = texture(lighting_pass, SCREEN_UV).rgb * 4.0;
	vec3 result = color.rgb * illumination;
	result += color.rgb * texture(emission_pass, UV).r * window_emission;
	ALBEDO = unlit_art ? color.rgb : result;
}
