shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D sprite_texture : source_color, filter_nearest, repeat_disable;
uniform vec4 upper_light : source_color = vec4(1.0);
uniform vec4 lower_light : source_color = vec4(1.0);
void fragment() {
	vec4 pixel = texture(sprite_texture, UV);
	if (pixel.a < 0.5) { discard; }
	// Preserve the drawn detail and use light sampled in the actual 3D level.
	ALBEDO = pixel.rgb * mix(upper_light.rgb, lower_light.rgb, smoothstep(0.15, 0.95, UV.y));
}
