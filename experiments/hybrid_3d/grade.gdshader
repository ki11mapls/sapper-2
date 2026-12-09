shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform bool enabled = true;
uniform bool night = true;
void fragment() {
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	if (enabled) {
		float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
		vec3 shadows = night ? vec3(0.73, 0.87, 1.01) : vec3(0.91, 0.97, 0.91);
		color *= mix(shadows, vec3(1.06, 1.02, 0.91), smoothstep(0.08, 0.60, luma));
		vec2 pixel = floor(FRAGCOORD.xy);
		float dither = mod(pixel.x + mod(pixel.y, 2.0), 2.0) * 0.35;
		color = floor(max(color, vec3(0.0)) * 40.0 + dither) / 40.0;
		vec2 uv = SCREEN_UV - 0.5;
		float vignette = smoothstep(0.25, 0.72, length(uv * vec2(1.05, 1.0)));
		color *= 1.0 - vignette * 0.34;
	}
	COLOR = vec4(color, 1.0);
}
