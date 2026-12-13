shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 silhouette_color : source_color = vec4(0.61, 0.87, 0.95, 0.85);

void fragment() {
	float occluder_depth = texture(scene_depth, SCREEN_UV).r;
	if (occluder_depth <= FRAGCOORD.z + 0.00055) {
		discard;
	}
	ALBEDO = silhouette_color.rgb;
	ALPHA = silhouette_color.a;
}
